//
//  AIResumeCoordinator.swift
//  KnowledgeBase
//
//  spec 111 — iOS の AI 利用制限 (rate limit) で止まった整理を、アプリが前面に戻ったら続きから再開する。
//
//  AIAvailabilityMonitor は「AI が使えるか」の遷移しか見ないため、利用制限 (使えるが断られる) では動かない。
//  BGTask にも頼らない (裏での AI 利用こそが制限される)。
//

import Foundation
import SwiftData
import os

/// 利用制限でトピック作り (概念階層の抽出) ができなかった記事 ID の控え。
/// @Model に列を足さず UserDefaults に置く (同期不要・消えても再抽出で復元できる)。
final class PendingConceptIngestStore {
    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "spec111_pendingConceptIngest") {
        self.defaults = defaults
        self.key = key
    }

    var ids: [UUID] {
        (defaults.stringArray(forKey: key) ?? []).compactMap(UUID.init(uuidString:))
    }

    func add(_ id: UUID) {
        guard !ids.contains(id) else { return }
        defaults.set((ids + [id]).map(\.uuidString), forKey: key)
    }

    func remove(_ id: UUID) {
        defaults.set(ids.filter { $0 != id }.map(\.uuidString), forKey: key)
    }
}

/// 2.1 以前で「途中までで完了扱い」になった記事の、一度きりの読み直し待ち行列。
final class IncompleteArticleQueue {
    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "spec111_incompleteArticles") {
        self.defaults = defaults
        self.key = key
    }

    /// nil = まだ一度も調べていない。
    var ids: [UUID]? {
        defaults.stringArray(forKey: key).map { $0.compactMap(UUID.init(uuidString:)) }
    }

    func set(_ ids: [UUID]) { defaults.set(ids.map(\.uuidString), forKey: key) }
    func remove(_ id: UUID) { set((ids ?? []).filter { $0 != id }) }

    /// 読み直す価値がある記事か。完了扱いでも、読めていない部分が目立つものだけを選ぶ
    /// (内容の都合で 1 か所だけ断られた記事を、長い時間をかけて読み直さない)。
    static func isIncomplete(_ knowledge: ExtractedKnowledge) -> Bool {
        let total = knowledge.chunkTotalCount
        let missing = total - knowledge.chunkProcessedCount
        switch knowledge.status {
        case .succeeded:
            return total > 1 && missing * 5 >= total
        case .partiallySucceeded:
            // 単発 (total == 1) の「一部成功」は、要点や人名が無い短い記事の正常な結果。
            return total > 1 && missing > 0
        case .failed:
            let reason = (knowledge.failureReason ?? "").lowercased()
            return reason.contains("chunk 失敗") || reason.contains("rate limit") || reason.contains("ratelimited")
        case .pending, .extracting, .skipped:
            return false  // 通常の backfill が拾う
        }
    }
}

@MainActor
final class AIResumeCoordinator {
    private let logger = Logger(subsystem: "app.KnowledgeTree", category: "ai-resume")

    private let context: ModelContext
    private let knowledgeService: KnowledgeExtractionServiceProtocol
    private let conceptSynthesisService: ConceptSynthesisServiceProtocol
    private let recoveryRunner: AIRecoveryRunnerProtocol?
    private let pendingIngest: PendingConceptIngestStore
    private let incompleteQueue: IncompleteArticleQueue
    private let isAppActive: @MainActor () -> Bool
    private let sleep: @MainActor (Double) async -> Void

    /// 前面にいるのに制限された場合の待ち時間 (秒)。使い切ったら次に前面へ戻るまで待つ。
    static let retryDelays: [Double] = [60, 180, 600]
    /// 1 回の再開で読み直す過去記事の上限 (長い記事は 1 本で数分かかる)。
    static let maxRepairsPerRun = 3
    /// 要更新トピックを処理する反復上限 (1 回で最大 5 件)。
    static let maxConceptRounds = 10

    private(set) var isPaused = false
    private var isRunning = false
    private var retryIndex = 0
    private var retryTask: Task<Void, Never>?

    init(
        context: ModelContext,
        knowledgeService: KnowledgeExtractionServiceProtocol,
        conceptSynthesisService: ConceptSynthesisServiceProtocol,
        recoveryRunner: AIRecoveryRunnerProtocol?,
        pendingIngest: PendingConceptIngestStore = PendingConceptIngestStore(),
        incompleteQueue: IncompleteArticleQueue = IncompleteArticleQueue(),
        isAppActive: @escaping @MainActor () -> Bool,
        sleep: @escaping @MainActor (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }
    ) {
        self.context = context
        self.knowledgeService = knowledgeService
        self.conceptSynthesisService = conceptSynthesisService
        self.recoveryRunner = recoveryRunner
        self.pendingIngest = pendingIngest
        self.incompleteQueue = incompleteQueue
        self.isAppActive = isAppActive
        self.sleep = sleep
    }

    /// 利用制限に当たった (AIUsageLimit.onLimit から)。
    func noteLimited() {
        isPaused = true
        // 実行中なら、終わったところで予約する。
        if !isRunning { scheduleRetryIfActive() }
    }

    /// アプリが前面に戻った。止まっている整理があれば続きから。
    func appDidBecomeActive() {
        guard isPaused else { return }
        retryIndex = 0
        retryTask?.cancel()
        retryTask = Task { await resume() }
    }

    /// 止まっている仕事を、記事 → トピック → 過去記事の読み直し の順で進める。
    /// 途中でまた制限されたら、そこで止まる。
    func resume() async {
        guard !isRunning else { return }
        isRunning = true
        isPaused = false
        logger.notice("ai resume: started")

        await knowledgeService.backfillAll()
        if !isPaused { await ingestPending() }
        if !isPaused { await refreshStaleConcepts() }
        if !isPaused { await recoveryRunner?.runIfNeeded() }
        if !isPaused { await repairIncompleteArticles() }

        isRunning = false
        logger.notice("ai resume: finished (paused again: \(self.isPaused))")
        if isPaused {
            scheduleRetryIfActive()
        } else {
            retryIndex = 0
        }
    }

    private func scheduleRetryIfActive() {
        guard isAppActive(), retryIndex < Self.retryDelays.count else { return }
        let delay = Self.retryDelays[retryIndex]
        retryIndex += 1
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            await self?.sleep(delay)
            guard !Task.isCancelled, let self, self.isPaused, self.isAppActive() else { return }
            // resume 自身が次の予約でこの Task を cancel しないよう、別 Task で走らせる。
            Task { await self.resume() }
        }
    }

    private func ingestPending() async {
        for id in pendingIngest.ids {
            if isPaused { return }
            // 先に外す。また制限されたら ingestArticle が自分で控え直す。
            pendingIngest.remove(id)
            guard let article = fetchArticle(id) else { continue }
            await conceptSynthesisService.ingestArticle(article)
        }
    }

    private func refreshStaleConcepts() async {
        var remaining = staleConceptCount()
        var rounds = 0
        while remaining > 0, rounds < Self.maxConceptRounds, !isPaused {
            await conceptSynthesisService.resynthesizeAllStale()
            rounds += 1
            let now = staleConceptCount()
            if now >= remaining { return }
            remaining = now
        }
    }

    private func repairIncompleteArticles() async {
        if incompleteQueue.ids == nil {
            let all = (try? context.fetch(FetchDescriptor<ExtractedKnowledge>())) ?? []
            let targets = all
                .filter(IncompleteArticleQueue.isIncomplete)
                .compactMap(\.article)
                .sorted { $0.savedAt > $1.savedAt }
            incompleteQueue.set(targets.map(\.id))
            logger.notice("ai resume: \(targets.count) incomplete article(s) queued for one-time repair")
        }
        for id in (incompleteQueue.ids ?? []).prefix(Self.maxRepairsPerRun) {
            if isPaused { return }
            guard let article = fetchArticle(id) else {
                incompleteQueue.remove(id)
                continue
            }
            // false = また制限された。控えに残し、次回は読めた所の続きから。
            guard await knowledgeService.retryIncomplete(article: article) else { return }
            incompleteQueue.remove(id)
        }
    }

    private func fetchArticle(_ id: UUID) -> Article? {
        var descriptor = FetchDescriptor<Article>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func staleConceptCount() -> Int {
        (try? context.fetchCount(FetchDescriptor<ConceptPage>(predicate: #Predicate { $0.isStale == true }))) ?? 0
    }
}

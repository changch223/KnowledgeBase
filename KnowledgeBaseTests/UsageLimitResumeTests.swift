//
//  UsageLimitResumeTests.swift
//  KnowledgeBaseTests
//
//  spec 111 — AI の利用制限で止まった整理が、読めた所を残して止まり、続きから再開すること。
//

import Testing
import Foundation
import SwiftData
@testable import KnowledgeBase

/// 実機 (2026-12-25) のログと同じ文面になるエラー。
private struct DeviceRateLimitError: Error, CustomStringConvertible {
    var description: String {
        "Request has been rate limited. Please try again later.\n\nIf you are using streaming responses in a background request, consider using non-streaming requests in background activities to reduce the likelihood of rate limiting."
    }
}

private struct OtherError: Error, CustomStringConvertible {
    let description: String
}

@MainActor
private final class CountingConceptService: ConceptSynthesisServiceProtocol {
    var ingested: [UUID] = []
    var resynthesizeCalls = 0
    func processNewArticle(article: Article) async {}
    func ingestArticle(_ article: Article) async { ingested.append(article.id); await onIngest?() }
    func processConceptHierarchy(article: Article, hierarchy: ConceptHierarchyOutput) async {}
    func resynthesize(_ conceptPage: ConceptPage) async {}
    var onIngest: (() async -> Void)?
    func resynthesizeAllStale() async { resynthesizeCalls += 1 }
    func backfillFromExistingArticles() async {}
}

@MainActor
private final class ScriptedKnowledgeService: KnowledgeExtractionServiceProtocol {
    var backfills = 0
    var retried: [UUID] = []
    var retryResult = true
    var onBackfill: (() -> Void)?
    func extract(article: Article) async {}
    func backfillAll() async { backfills += 1; onBackfill?() }
    func cancelAll() {}
    func cancelInFlight(article: Article) async {}
    func retryIncomplete(article: Article) async -> Bool { retried.append(article.id); return retryResult }
}

@Suite(.serialized)
@MainActor
struct UsageLimitResumeTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: SharedSchema.all, configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    private func defaults() -> UserDefaults { UserDefaults(suiteName: "spec111-\(UUID().uuidString)")! }

    private func article(_ context: ModelContext, chars: Int, url: String = "https://example.com/long") -> Article {
        let article = Article(url: url, title: "長い記事")
        context.insert(article)
        let body = ArticleBody(article: article, status: .succeeded, extractedText: String(repeating: "日本語の本文です。", count: chars / 9))
        context.insert(body)
        article.body = body
        return article
    }

    private func service(
        _ context: ModelContext, _ session: MockLanguageModelSession, concept: ConceptSynthesisServiceProtocol? = nil
    ) -> DefaultKnowledgeExtractionService {
        DefaultKnowledgeExtractionService(
            extractor: KnowledgeExtractor(session: session),
            store: SwiftDataArticleKnowledgeStore(context: context),
            availabilityChecker: MockAvailabilityChecker(),
            chunkProgressStore: SwiftDataChunkProgressStore(context: context),
            conceptSynthesisService: concept
        )
    }

    private var okChunk: Result<ChunkKnowledgeOutput, Error> {
        let f = ExtractedKnowledgeOutput.fixture()
        return .success(ChunkKnowledgeOutput(essence: f.essence, keyFacts: f.keyFacts, entities: f.entities))
    }

    // MARK: 判定

    @Test func detectsDeviceWordingAndCaseName() {
        #expect(AIUsageLimit.isRateLimited(DeviceRateLimitError()))
        #expect(AIUsageLimit.isRateLimited(OtherError(description: "rateLimited(Context(debugDescription: \"x\"))")))
        let wrapped = NSError(domain: "X", code: 1, userInfo: [NSUnderlyingErrorKey: DeviceRateLimitError()])
        #expect(AIUsageLimit.isRateLimited(wrapped))
        #expect(!FoundationModelGate.isRetryable(DeviceRateLimitError()))
    }

    @Test func doesNotMistakeGeneratedTextForLimit() {
        let error = OtherError(description: "decodingFailure(Context(debugDescription: \"Text: API is rate limited\"))")
        #expect(!AIUsageLimit.isRateLimited(error))
        #expect(FoundationModelGate.isRetryable(OtherError(description: "exceededContextWindowSize(...)")))
    }

    @Test func gateDoesNotRepeatLimitedCall() async {
        var calls = 0
        _ = try? await FoundationModelGate.run { () async throws -> Int in calls += 1; throw DeviceRateLimitError() }
        #expect(calls == 1)
    }

    // MARK: 記事の抽出

    @Test func stopsAtLimitedChunkKeepsProgressAndResumes() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        let concept = CountingConceptService()
        session.chunkResultQueue = [okChunk, okChunk, .failure(DeviceRateLimitError())]
        let sut = service(context, session, concept: concept)
        let target = article(context, chars: 6000)

        await sut.extract(article: target)

        #expect(session.chunkCallCount == 3)               // 残りを呼ばない
        #expect(session.callCount == 0)                    // まとめも呼ばない
        #expect(target.extractedKnowledge?.status == .pending)
        #expect(target.extractedKnowledge?.chunkProgress?.count == 2)
        for _ in 0..<5 { await Task.yield() }
        #expect(concept.ingested.isEmpty)                  // 途中の内容でトピックを作らない

        await sut.backfillAll()

        let knowledge = try #require(target.extractedKnowledge)
        #expect(knowledge.status == .succeeded)
        #expect(knowledge.chunkProcessedCount == knowledge.chunkTotalCount)
        // 全 chunk 数 + 失敗した 1 回だけ = 読めた 2 つは読み直していない
        #expect(session.chunkCallCount == knowledge.chunkTotalCount - 1 + 1)
        #expect(knowledge.chunkProgress?.isEmpty == true)
    }

    @Test func limitDuringFinalSummaryKeepsAllChunks() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextChunkResult = okChunk
        session.nextResult = .failure(DeviceRateLimitError())
        let sut = service(context, session)
        let target = article(context, chars: 6000)

        await sut.extract(article: target)
        #expect(target.extractedKnowledge?.status == .pending)
        let chunks = session.chunkCallCount
        #expect(target.extractedKnowledge?.chunkProgress?.count == chunks)

        session.nextResult = .success(.fixture())
        await sut.extract(article: target)
        #expect(target.extractedKnowledge?.status == .succeeded)
        #expect(session.chunkCallCount == chunks)          // chunk は 1 つも読み直さない
    }

    @Test func limitDuringLayeredSummaryKeepsAllChunks() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextChunkResult = okChunk
        session.nextResult = .failure(DeviceRateLimitError())
        let sut = service(context, session)
        let target = article(context, chars: 25000)

        await sut.extract(article: target)
        #expect(session.chunkCallCount > 10)
        #expect(session.callCount == 1)                    // 中間まとめも 1 回で止まる
        #expect(target.extractedKnowledge?.status == .pending)
        #expect(target.extractedKnowledge?.chunkProgress?.count == session.chunkCallCount)
    }

    @Test func singleShotLimitIsPendingNotFailed() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextResult = .failure(DeviceRateLimitError())
        let target = article(context, chars: 270)
        await service(context, session).extract(article: target)
        #expect(target.extractedKnowledge?.status == .pending)
    }

    @Test func backfillStopsAtFirstLimitedArticle() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextResult = .failure(DeviceRateLimitError())
        for i in 0..<3 { _ = article(context, chars: 270, url: "https://example.com/\(i)") }
        try context.save()
        await service(context, session).backfillAll()
        #expect(session.callCount == 1)
    }

    @Test func retryKeepsOldContentWhileLimited() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        let sut = service(context, session)
        let target = article(context, chars: 6000)
        let old = ExtractedKnowledge(article: target, status: .partiallySucceeded, essence: "前の一言",
                                     chunkProcessedCount: 2, chunkTotalCount: 9)
        context.insert(old)
        target.extractedKnowledge = old
        session.chunkResultQueue = [okChunk, .failure(DeviceRateLimitError())]

        #expect(await sut.retryIncomplete(article: target) == false)
        #expect(old.status == .partiallySucceeded)
        #expect(old.essence == "前の一言")
        #expect(old.chunkProgress?.count == 1)

        #expect(await sut.retryIncomplete(article: target) == true)
        #expect(old.status == .succeeded)
        #expect(old.essence != "前の一言")
    }

    // MARK: トピック

    @Test func limitedSynthesisKeepsGoodSummaryAndStopsBatch() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextConceptSynthesisResult = .failure(DeviceRateLimitError())
        let sut = FoundationModelsConceptSynthesisService(
            session: session, availability: MockAvailabilityChecker(),
            fallback: FallbackConceptSynthesisService(context: context),
            context: context, pendingIngestStore: PendingConceptIngestStore(defaults: defaults())
        )
        var pages: [ConceptPage] = []
        for i in 0..<2 {
            let source = article(context, chars: 270, url: "https://example.com/c\(i)")
            let page = ConceptPage(name: "トピック\(i)", categoryRaw: "テクノロジー")
            context.insert(page)
            page.summary = "良いまとめ"
            page.crossSourceInsights = ["良い要点"]
            page.isStale = true
            page.relatedArticles = [source]
            pages.append(page)
        }
        await sut.resynthesizeAllStale()
        #expect(session.conceptSynthesisCallCount == 1)
        for page in pages {
            #expect(page.summary == "良いまとめ")
            #expect(page.crossSourceInsights == ["良い要点"])
            #expect(page.isStale)
        }
    }

    // MARK: 再開役

    @Test func resumesOnlyWhenPausedAndRunsPendingIngest() async throws {
        let context = try makeContext()
        let knowledge = ScriptedKnowledgeService()
        let concept = CountingConceptService()
        let pending = PendingConceptIngestStore(defaults: defaults())
        let target = article(context, chars: 270)
        pending.add(target.id)
        let sut = AIResumeCoordinator(
            context: context, knowledgeService: knowledge, conceptSynthesisService: concept, recoveryRunner: nil,
            pendingIngest: pending, incompleteQueue: IncompleteArticleQueue(defaults: defaults()),
            isAppActive: { false }
        )
        sut.appDidBecomeActive()
        for _ in 0..<20 { await Task.yield() }
        #expect(knowledge.backfills == 0)

        sut.noteLimited()
        sut.appDidBecomeActive()
        for _ in 0..<200 where concept.ingested.isEmpty { await Task.yield() }
        #expect(knowledge.backfills == 1)
        #expect(concept.ingested == [target.id])
        #expect(pending.ids.isEmpty)
    }

    @Test func limitedWhileActiveRetriesABoundedNumberOfTimes() async throws {
        let context = try makeContext()
        let knowledge = ScriptedKnowledgeService()
        var waits: [Double] = []
        let sut = AIResumeCoordinator(
            context: context, knowledgeService: knowledge, conceptSynthesisService: CountingConceptService(),
            recoveryRunner: nil, pendingIngest: PendingConceptIngestStore(defaults: defaults()),
            incompleteQueue: IncompleteArticleQueue(defaults: defaults()),
            isAppActive: { true }, sleep: { waits.append($0) }
        )
        knowledge.onBackfill = { [weak sut] in sut?.noteLimited() }
        sut.noteLimited()
        for _ in 0..<500 { await Task.yield() }
        #expect(waits == AIResumeCoordinator.retryDelays)
        #expect(knowledge.backfills == AIResumeCoordinator.retryDelays.count)
        #expect(sut.isPaused)
    }

    @Test func repairsOldIncompleteArticlesOnce() async throws {
        let context = try makeContext()
        let knowledge = ScriptedKnowledgeService()
        let broken = article(context, chars: 6000)
        let k = ExtractedKnowledge(article: broken, status: .partiallySucceeded, chunkProcessedCount: 13, chunkTotalCount: 34)
        context.insert(k); broken.extractedKnowledge = k
        let fine = article(context, chars: 270, url: "https://example.com/fine")
        let f = ExtractedKnowledge(article: fine, status: .partiallySucceeded)
        context.insert(f); fine.extractedKnowledge = f
        try context.save()
        let queue = IncompleteArticleQueue(defaults: defaults())
        let sut = AIResumeCoordinator(
            context: context, knowledgeService: knowledge, conceptSynthesisService: CountingConceptService(),
            recoveryRunner: nil, pendingIngest: PendingConceptIngestStore(defaults: defaults()),
            incompleteQueue: queue, isAppActive: { false }
        )
        knowledge.retryResult = false
        await sut.resume()
        #expect(queue.ids == [broken.id])                  // 中断したら控えに残る
        knowledge.retryResult = true
        await sut.resume()
        await sut.resume()
        #expect(knowledge.retried == [broken.id, broken.id])
        #expect(queue.ids == [])
    }

    // MARK: 検証で見つかった取りこぼし

    private func coordinator(
        _ context: ModelContext, _ knowledge: ScriptedKnowledgeService, _ concept: CountingConceptService,
        pending: PendingConceptIngestStore, queue: IncompleteArticleQueue,
        available: @escaping @MainActor () -> Bool = { true }, active: Bool = false,
        sleep: @escaping @MainActor (Double) async -> Void = { _ in }
    ) -> AIResumeCoordinator {
        AIResumeCoordinator(
            context: context, knowledgeService: knowledge, conceptSynthesisService: concept, recoveryRunner: nil,
            pendingIngest: pending, incompleteQueue: queue, isAIAvailable: available,
            isAppActive: { active }, sleep: sleep
        )
    }

    /// 1 回の停止で何度知らせが来ても、待ち時間の枠は 1 つしか使わない。
    @Test func manyNotesUseOneRetrySlot() async throws {
        let context = try makeContext()
        var waits: [Double] = []
        let sut = coordinator(
            context, ScriptedKnowledgeService(), CountingConceptService(),
            pending: PendingConceptIngestStore(defaults: defaults()), queue: IncompleteArticleQueue(defaults: defaults()),
            active: true, sleep: { waits.append($0); try? await Task.sleep(for: .seconds(30)) }
        )
        for _ in 0..<4 { sut.noteLimited() }
        for _ in 0..<50 { await Task.yield() }
        #expect(waits == [60])
    }

    /// 実行中に前面へ戻っても、走っている仕事を取り消さず、終わってからもう一度進める。
    @Test func foregroundDuringRunNeverCancelsIt() async throws {
        let context = try makeContext()
        let knowledge = ScriptedKnowledgeService()
        let concept = CountingConceptService()
        let pending = PendingConceptIngestStore(defaults: defaults())
        let target = article(context, chars: 270)
        pending.add(target.id)
        let sut = coordinator(context, knowledge, concept, pending: pending, queue: IncompleteArticleQueue(defaults: defaults()))
        var wasCancelled = false
        concept.onIngest = { [weak sut] in
            guard concept.ingested.count == 1 else { return }
            sut?.noteLimited()
            sut?.appDidBecomeActive()
            await Task.yield()
            wasCancelled = Task.isCancelled
        }
        sut.noteLimited()
        sut.appDidBecomeActive()
        for _ in 0..<500 where !pending.ids.isEmpty { await Task.yield() }
        #expect(!wasCancelled)
        #expect(knowledge.backfills == 2)
        #expect(concept.ingested == [target.id, target.id])   // 途中で止まった記事は控えに残り、やり直された
        #expect(pending.ids.isEmpty)
    }

    /// AI が使えない間は、控えも読み直し待ちも消費しない。
    @Test func nothingIsConsumedWhileAIUnavailable() async throws {
        let context = try makeContext()
        let knowledge = ScriptedKnowledgeService()
        let concept = CountingConceptService()
        let pending = PendingConceptIngestStore(defaults: defaults())
        let queue = IncompleteArticleQueue(defaults: defaults())
        let target = article(context, chars: 270)
        pending.add(target.id); queue.set([target.id])
        var available = false
        let sut = coordinator(context, knowledge, concept, pending: pending, queue: queue, available: { available })
        await sut.resume()
        #expect(knowledge.backfills == 0 && concept.ingested.isEmpty)
        #expect(pending.ids == [target.id] && queue.ids == [target.id])
        available = true
        await sut.resume()
        #expect(pending.ids.isEmpty && queue.ids == [])
    }

    @Test func retryReportsUnfinishedWhenAIUnavailable() async throws {
        let context = try makeContext()
        let checker = MockAvailabilityChecker()
        checker.isAvailable = false
        let sut = DefaultKnowledgeExtractionService(
            extractor: KnowledgeExtractor(session: MockLanguageModelSession()),
            store: SwiftDataArticleKnowledgeStore(context: context), availabilityChecker: checker,
            chunkProgressStore: SwiftDataChunkProgressStore(context: context)
        )
        let target = article(context, chars: 6000)
        let old = ExtractedKnowledge(article: target, status: .partiallySucceeded, chunkProcessedCount: 2, chunkTotalCount: 9)
        context.insert(old); target.extractedKnowledge = old
        #expect(await sut.retryIncomplete(article: target) == false)
        #expect(old.status == .partiallySucceeded)
    }

    @Test func retryDoesNotReplaceWithWorseResult() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.chunkResultQueue = [okChunk]
        session.nextChunkResult = .failure(OtherError(description: "refusal(...)"))
        let sut = service(context, session)
        let target = article(context, chars: 6000)
        let old = ExtractedKnowledge(article: target, status: .partiallySucceeded, essence: "前の一言",
                                     chunkProcessedCount: 5, chunkTotalCount: 9)
        context.insert(old); target.extractedKnowledge = old
        #expect(await sut.retryIncomplete(article: target) == true)
        #expect(old.essence == "前の一言")
        #expect(old.chunkProgress?.isEmpty == true)
    }

    /// 記事 3 件以上のトピックは記事ごとの要約を経由する。そこで制限されても、良いまとめを残す。
    @Test func limitedLayeredTopicKeepsGoodSummary() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextConceptSummaryChunkResult = .failure(DeviceRateLimitError())
        session.nextConceptSynthesisResult = .success(ConceptSynthesisOutput(summary: "欠けた材料のまとめ。", crossSourceInsights: ["x"]))
        let sut = FoundationModelsConceptSynthesisService(
            session: session, availability: MockAvailabilityChecker(),
            fallback: FallbackConceptSynthesisService(context: context),
            context: context, pendingIngestStore: PendingConceptIngestStore(defaults: defaults())
        )
        let page = ConceptPage(name: "トピック", categoryRaw: "テクノロジー")
        context.insert(page)
        page.summary = "良いまとめ"
        page.isStale = true
        page.relatedArticles = (0..<4).map { article(context, chars: 270, url: "https://example.com/h\($0)") }
        await sut.resynthesizeAllStale()
        #expect(session.conceptSummaryChunkCallCount == 1)
        #expect(session.conceptSynthesisCallCount == 0)
        #expect(page.summary == "良いまとめ")
        #expect(page.isStale)
    }

    /// 取り消し (前面/背面の切り替えなど) も、簡易版で上書きする理由にしない。
    @Test func cancelledSynthesisKeepsGoodSummary() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextConceptSynthesisResult = .failure(CancellationError())
        let sut = FoundationModelsConceptSynthesisService(
            session: session, availability: MockAvailabilityChecker(),
            fallback: FallbackConceptSynthesisService(context: context),
            context: context, pendingIngestStore: PendingConceptIngestStore(defaults: defaults())
        )
        let page = ConceptPage(name: "トピック", categoryRaw: "テクノロジー")
        context.insert(page)
        page.summary = "良いまとめ"
        page.relatedArticles = [article(context, chars: 270)]
        await sut.resynthesize(page)
        #expect(page.summary == "良いまとめ")
        #expect(page.isStale)
    }

    /// 未分類のタグだけに届き、「その他」と判定されても次の再開で分類し直さない。制限されたら未分類のまま残す。
    @Test func classifiesOnlyUnclassifiedTagsOnce() async throws {
        let context = try makeContext()
        for i in 0..<20 { context.insert(Tag(name: "既存\(i)", categoryRaw: "その他")) }
        let fresh = Tag(name: "新しい"), odd = Tag(name: "不明")
        context.insert(fresh); context.insert(odd)
        try context.save()
        let classifier = CountingClassifier()
        let engine = DefaultLintEngine(context: context, categoryClassifier: classifier, loopMarker: InMemoryLintLoopMarker())

        classifier.limited = true
        await engine.classifyUnclassifiedTags(max: 15)
        #expect(classifier.names.count == 1)
        #expect(fresh.categoryRaw == nil && odd.categoryRaw == nil)

        classifier.limited = false; classifier.names = []
        await engine.classifyUnclassifiedTags(max: 15)
        await engine.classifyUnclassifiedTags(max: 15)
        #expect(Set(classifier.names) == ["新しい", "不明"] && classifier.names.count == 2)
        #expect(fresh.categoryRaw == "テクノロジー" && odd.categoryRaw == "その他")
    }

    /// 階層が保存できた記事は、続くまとめで制限されても階層からやり直さない。
    @Test func savedHierarchyIsNotQueuedAgain() async throws {
        let context = try makeContext()
        let session = MockLanguageModelSession()
        session.nextConceptHierarchyResult = .success(ConceptHierarchyOutput(broadConcept: "生成AI", specificConcepts: ["RAG"]))
        session.nextConceptSynthesisResult = .failure(DeviceRateLimitError())
        let pending = PendingConceptIngestStore(defaults: defaults())
        let sut = FoundationModelsConceptSynthesisService(
            session: session, availability: MockAvailabilityChecker(),
            fallback: FallbackConceptSynthesisService(context: context), context: context, pendingIngestStore: pending
        )
        let target = article(context, chars: 270)
        pending.add(target.id)
        await sut.ingestArticle(target)
        #expect(pending.ids.isEmpty)
        #expect(try context.fetch(FetchDescriptor<ConceptPage>()).contains { $0.isStale })

        session.nextConceptHierarchyResult = .failure(DeviceRateLimitError())
        await sut.ingestArticle(target)
        #expect(pending.ids == [target.id])
    }
}

@MainActor
private final class CountingClassifier: AutoCategoryClassifier {
    var names: [String] = []
    var limited = false
    func classifyDetailed(tagName: String, context: String?, examples: [CategoryFewShot]) async -> CategoryClassification {
        names.append(tagName)
        if limited { return CategoryClassification(category: "その他", confidence: .low, isDeferred: true) }
        return CategoryClassification(category: tagName == "新しい" ? "テクノロジー" : "その他", confidence: .high)
    }
}

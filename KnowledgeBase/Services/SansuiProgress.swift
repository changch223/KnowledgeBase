//
//  SansuiProgress.swift
//  KnowledgeBase
//
//  spec 109 — 山の濃さ (0〜5) の記録。
//  - 初めて思い出せたらすぐ +1。以後は前回濃くなってから時間をおいて思い出せたときだけ +1。
//  - 減点はない。
//  - 既存の recordUnderstood は updatedAt を変え、関連トピックにも波及するため使わない
//    (フィードの並びと、答えていない山が動いてしまう)。
//

import Foundation
import SwiftData

@MainActor
final class SansuiProgress {
    enum Outcome: Equatable {
        case rose(from: Int, to: Int)
        case kept      // 覚えていたが、前回から間もない
        case maxed
        case missed
    }

    nonisolated static let maxLevel = 5
    nonisolated static let restInterval: TimeInterval = 20 * 60 * 60
    /// 見本は最初の数分で変化を見せたいので、ここまでは間をおかずに濃くなる。
    nonisolated static let sampleFreeLevel = 3

    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func record(question: QuizQuestion, correct: Bool, context: ModelContext, now: Date = .now) -> Outcome {
        guard correct else { return .missed }
        if question.topicID.hasPrefix(StarterPack.topicIDPrefix) {
            return recordSample(question.topicID, now: now)
        }
        guard let id = UUID(uuidString: question.topicID),
              let page = try? context.fetch(FetchDescriptor<ConceptPage>(predicate: #Predicate { $0.id == id })).first
        else { return .kept }
        let from = page.userUnderstanding
        guard from < Self.maxLevel else { return .maxed }
        if let last = lastRise(of: id, context: context), now.timeIntervalSince(last) < Self.restInterval {
            return .kept
        }
        page.userUnderstanding = from + 1
        context.insert(UnderstandingInteraction(kind: .conceptPage, targetID: id, action: .recalled, occurredAt: now))
        do { try context.save() } catch { AppErrorReporter.shared.report(error, operation: "sansui.record") }
        return .rose(from: from, to: from + 1)
    }

    private func lastRise(of id: UUID, context: ModelContext) -> Date? {
        let raw = UnderstandingInteraction.Action.recalled.rawValue
        var d = FetchDescriptor<UnderstandingInteraction>(
            predicate: #Predicate { $0.targetID == id && $0.action == raw },
            sortBy: [SortDescriptor(\.occurredAt, order: .reverse)])
        d.fetchLimit = 1
        return try? context.fetch(d).first?.occurredAt
    }

    // MARK: 見本

    private func levelKey(_ id: String) -> String { "sansui.level.\(id)" }
    private func riseKey(_ id: String) -> String { "sansui.rise.\(id)" }
    private static let hiddenKey = "sansui.samplesHidden"
    private static let reviewKey = "sansui.reviewAsked"

    func sampleLevel(_ topicID: String) -> Int {
        min(Self.maxLevel, max(0, defaults.integer(forKey: levelKey(topicID))))
    }

    private func recordSample(_ id: String, now: Date) -> Outcome {
        let from = sampleLevel(id)
        guard from < Self.maxLevel else { return .maxed }
        if from >= Self.sampleFreeLevel, let last = defaults.object(forKey: riseKey(id)) as? Date,
           now.timeIntervalSince(last) < Self.restInterval { return .kept }
        defaults.set(from + 1, forKey: levelKey(id))
        defaults.set(now, forKey: riseKey(id))
        return .rose(from: from, to: from + 1)
    }

    var samplesHidden: Bool {
        get { defaults.bool(forKey: Self.hiddenKey) }
        set { defaults.set(newValue, forKey: Self.hiddenKey) }
    }

    /// 自分の山が初めて描き上がったとき、一度だけ評価をお願いする。
    func shouldAskReview(after outcome: Outcome, topicID: String) -> Bool {
        guard case .rose(_, Self.maxLevel) = outcome else { return false }
        return !topicID.hasPrefix(StarterPack.topicIDPrefix) && !defaults.bool(forKey: Self.reviewKey)
    }

    /// 実際に依頼を出すときに呼ぶ (結果画面の前に閉じた場合は、次の機会に回す)。
    func markReviewAsked() { defaults.set(true, forKey: Self.reviewKey) }
}

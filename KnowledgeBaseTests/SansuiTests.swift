//
//  SansuiTests.swift
//  KnowledgeBaseTests
//
//  spec 109 — 山水クイズ: 作問の安全条件 / 濃さの記録 / 同梱見本 / 共有画像。
//

import Testing
import Foundation
import SwiftData
import UIKit
@testable import KnowledgeBase

@MainActor
@Suite(.serialized)
struct SansuiTests {
    private static let shared: ModelContainer = try! ModelContainer(
        for: SharedSchema.all, configurations: ModelConfiguration(isStoredInMemoryOnly: true))

    private func cleanContext() throws -> ModelContext {
        let c = Self.shared.mainContext
        for x in try c.fetch(FetchDescriptor<ConceptPage>()) { c.delete(x) }
        for x in try c.fetch(FetchDescriptor<Article>()) { c.delete(x) }
        for x in try c.fetch(FetchDescriptor<UnderstandingInteraction>()) { c.delete(x) }
        try c.save()
        return c
    }

    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "sansui.test.\(UUID().uuidString)")!
    }

    private func topic(
        _ id: String, _ name: String, _ category: String, insight: String, title: String, essence: String = "",
        related: Set<String> = [], articles: Set<UUID> = [], level: Int = 0
    ) -> QuizTopic {
        QuizTopic(id: id, name: name, category: category,
                  insights: [QuizInsight(text: insight, source: QuizSource(articleID: articles.first ?? UUID(), title: title, essence: essence))],
                  articleIDs: articles, relatedIDs: related, level: level)
    }

    private var world: [QuizTopic] {
        [
            topic("a", "睡眠と休養", "健康", insight: "就寝90分前の入浴は体温の変化を通じて寝つきを助ける", title: "入浴と寝つきの関係",
                  essence: "就寝前の入浴は体温の変化で寝つきを助ける", articles: [UUID()]),
            topic("b", "家計と投資", "経済", insight: "通信費や保険などの固定費から見直すと続きやすい", title: "家計の見直し方",
                  essence: "固定費から見直すと続きやすい", articles: [UUID()]),
            topic("c", "家ごはん", "生活", insight: "昆布やきのこのうま味で減塩でも満足感が出る", title: "減塩レシピのこつ",
                  essence: "昆布やきのこのうま味で減塩でも満足", articles: [UUID()]),
        ]
    }

    // MARK: 作問

    @Test func roundProducesThreeValidQuestionsForManySeeds() {
        for seed in 0..<300 as Range<UInt64> {
            var rng = SeededRandom(seed)
            let qs = SansuiQuiz.round(topics: world, using: &rng)
            #expect(qs.count == 3)
            for q in qs {
                #expect(q.options.count == 3)
                #expect(Set(q.options).count == 3)
                let t = world.first { $0.id == q.topicID }!
                switch q.kind {
                case .cloze:
                    #expect(q.prompt.contains(SansuiQuiz.blank))
                    #expect(q.options[q.correctIndex] == "90")
                case .article: #expect(q.options[q.correctIndex] == q.source.title)
                case .topic: #expect(q.options[q.correctIndex] == t.name)
                }
            }
        }
    }

    @Test func relatedOrArticleSharingTopicsAreNeverDistractors() {
        let shared = UUID()
        let main = topic("a", "生成AI", "技術", insight: "例を一つ添えると回答の形式がそろいやすい", title: "例の添え方", related: ["child"], articles: [shared])
        let child = topic("child", "プロンプト", "技術", insight: "x", title: "x")
        let sharing = topic("s", "文章術", "学習", insight: "y", title: "y", articles: [shared])
        let sibling = topic("sib", "画像生成", "技術", insight: "z", title: "z", related: ["a"])
        let ok = topic("ok", "睡眠", "健康", insight: "w", title: "w")
        let ids = SansuiQuiz.unrelated(to: main, in: [main, child, sharing, sibling, ok]).map(\.id)
        #expect(Array(ids) == ["ok"])
        var sample = ok
        sample.isSample = true
        #expect(SansuiQuiz.unrelated(to: main, in: [main, sample]).isEmpty)
    }

    @Test func topicQuestionIsSkippedWhenInsightContainsItsName() {
        var w = world
        w[0] = topic("a", "睡眠", "健康", insight: "睡眠の質は就寝前の入浴で上がりやすい", title: "入浴")
        var rng = SeededRandom(1)
        #expect(SansuiQuiz.question(.topic, topic: w[0], insight: w[0].insights[0], world: w, using: &rng) == nil)
    }

    @Test func articleQuestionNeedsStrongSourceMatch() {
        let weak = topic("a", "睡眠と休養", "健康", insight: "就寝前の入浴は寝つきを助ける", title: "全く別の内容", essence: "株価と為替の話")
        var rng = SeededRandom(1)
        #expect(SansuiQuiz.question(.article, topic: weak, insight: weak.insights[0], world: [weak] + world.dropFirst(), using: &rng) == nil)
    }

    /// レビュー指摘: 言い換え・同じ分野の語が並んで正解が 2 つになる問題を出さない。
    @Test func neverOffersSameCategoryTopicsOrWordSwaps() {
        let ai = topic("a", "生成AI", "技術", insight: "文章の要約や下書きを短い時間で作れる", title: "x")
        let ml = topic("b", "機械学習", "技術", insight: "データから規則を見つける方法である", title: "y")
        let dl = topic("c", "深層学習", "技術", insight: "多層のネットワークで特徴をとらえる", title: "z")
        var rng = SeededRandom(1)
        #expect(SansuiQuiz.question(.topic, topic: ai, insight: ai.insights[0], world: [ai, ml, dl], using: &rng) == nil)
        #expect(SansuiQuiz.question(.cloze, topic: ai, insight: ai.insights[0], world: [ai, ml, dl], using: &rng) == nil)
    }

    @Test func numberClozeSkipsAmbiguousNumbers() {
        #expect(SansuiQuiz.numberCloze("就寝90分前の入浴がよい")?.wrong == ["45", "180"])
        #expect(SansuiQuiz.numberCloze("正答率は80%に上がった")?.wrong == ["40", "20"])
        for bad in ["2024年に始まった制度", "1.5倍に増えた", "GPT4が登場した", "7〜8時間眠る", "3つと12個ある", "数字のない文", "1日8000歩以上歩くとよい", "Walk at least 30 minutes a day", "締切は12月である", "予算は5千円とする"] {
            #expect(SansuiQuiz.numberCloze(bad) == nil, "\(bad)")
        }
        #expect(SansuiQuiz.numberCloze("A bath 90 minutes before bed helps")?.answer == "90")
    }

    @Test func overlapSeparatesRelatedFromUnrelatedInEnglish() {
        let insight = "A warm bath before bed helps you fall asleep faster"
        #expect(SansuiQuiz.overlap(insight, "Why a bath helps you fall asleep. Warm water before bed lowers body temperature") >= 0.35)
        #expect(SansuiQuiz.overlap(insight, "Start your budget review with fixed costs such as phone plans and insurance") < 0.175)
    }

    @Test func urlTitlesAreRecognised() {
        for u in ["https://example.com/a", "example.com", "news.example.co.jp/x"] { #expect(SansuiQuiz.isURLLike(u)) }
        for t in ["Swift 6.2 released", "睡眠の話", "Node.js入門", "iOS 26"] { #expect(!SansuiQuiz.isURLLike(t), "\(t)") }
    }

    @Test func largeLibraryBuildsQuickly() {
        let many = (0..<500).map { i in
            QuizTopic(id: "\(i)", name: "トピック\(i)", category: "分野\(i % 9)", insights: (0..<5).map { j in
                QuizInsight(text: "話題\(i)の要点その\(j)は毎日の記録を続けて習慣を変えていくこと", source: QuizSource(
                    articleID: UUID(), title: "記事\(i)-\(j)", essence: String(repeating: "毎日の記録を続けて習慣を変える。", count: 12)))
            })
        }
        let start = ContinuousClock.now
        var rng = SeededRandom(1)
        _ = SansuiQuiz.round(topics: many, using: &rng)
        #expect(ContinuousClock.now - start < .seconds(3))
    }

    @Test func maskKeepsLatinWordBoundaries() {
        #expect(SansuiQuiz.mask("AI", in: "They said AI helps teams") == "They said ◯◯◯ helps teams")
        #expect(SansuiQuiz.mask("AI", in: "They maintain the garden") == nil)
        #expect(SansuiQuiz.mask("AI", in: "生成AIは文章を作る道具です") == "生成◯◯◯は文章を作る道具です")
    }

    @Test func fullyPaintedMountainsComeLast() {
        var w = world
        w[0].level = 5; w[1].level = 5
        for seed in 0..<20 as Range<UInt64> {
            var rng = SeededRandom(seed)
            #expect(SansuiQuiz.round(topics: w, count: 1, using: &rng).first?.topicID == "c")
        }
    }

    @Test func emptyWorldGivesNoQuestions() {
        var rng = SeededRandom(1)
        #expect(SansuiQuiz.round(topics: [], using: &rng).isEmpty)
    }

    // MARK: SwiftData からの変換

    @Test func excludesHiddenDegradedAndSourcelessPages() throws {
        let c = try cleanContext()
        let a = Article(url: "https://example.com/1", title: "入浴と寝つき"); c.insert(a)
        func page(_ n: String, source: String? = nil, hidden: Bool = false, noAI: Bool = false) {
            let p = ConceptPage(name: n, categoryRaw: "健康", crossSourceInsights: ["就寝前の入浴は寝つきを助ける"],
                                insightSourceArticleIDs: source.map { [$0] } ?? [], isHidden: hidden, synthesizedWithoutAI: noAI)
            c.insert(p); p.relatedArticles = [a]
        }
        page("良い", source: a.id.uuidString)
        page("非表示", source: a.id.uuidString, hidden: true)
        page("AIなし", source: a.id.uuidString, noAI: true)
        page("出典なし")
        page("消えた出典", source: UUID().uuidString)
        try c.save()
        #expect(SansuiQuizSource.topics(from: try c.fetch(FetchDescriptor<ConceptPage>())).map(\.name) == ["良い"])
    }

    // MARK: 濃さ

    private func q(_ id: String) -> QuizQuestion {
        QuizQuestion(id: UUID(), kind: .topic, topicID: id, topicName: "t", insight: "i", prompt: "i",
                     options: ["a", "b", "c"], correctIndex: 0, source: QuizSource(articleID: nil, title: "s", essence: ""))
    }

    @Test func risesOnceThenNeedsRestAndNeverTouchesOrderingOrNeighbours() throws {
        let c = try cleanContext()
        let old = Date(timeIntervalSince1970: 1_000_000)
        let neighbour = ConceptPage(name: "隣", categoryRaw: "", updatedAt: old); c.insert(neighbour)
        let p = ConceptPage(name: "主", categoryRaw: "", relatedConceptIDs: [neighbour.id], updatedAt: old); c.insert(p)
        try c.save()
        let s = SansuiProgress(defaults: freshDefaults())
        let t0 = Date(timeIntervalSince1970: 2_000_000)
        let question = q(p.id.uuidString)
        #expect(s.record(question: question, correct: false, context: c, now: t0) == .missed)
        #expect(p.userUnderstanding == 0)
        #expect(s.record(question: question, correct: true, context: c, now: t0) == .rose(from: 0, to: 1))
        #expect(s.record(question: question, correct: true, context: c, now: t0 + 3600) == .kept)
        #expect(s.record(question: question, correct: true, context: c, now: t0 + 21 * 3600) == .rose(from: 1, to: 2))
        #expect(p.updatedAt == old)
        #expect(neighbour.userUnderstanding == 0)
        #expect(neighbour.updatedAt == old)
        p.userUnderstanding = 5
        #expect(s.record(question: question, correct: true, context: c, now: t0 + 99 * 3600) == .maxed)
    }

    @Test func sampleRisesFreelyAtFirstAndIsNotStoredInSwiftData() throws {
        let c = try cleanContext()
        let s = SansuiProgress(defaults: freshDefaults())
        let now = Date(timeIntervalSince1970: 2_000_000)
        for i in 0..<3 { #expect(s.record(question: q("starter.sleep"), correct: true, context: c, now: now) == .rose(from: i, to: i + 1)) }
        #expect(s.record(question: q("starter.sleep"), correct: true, context: c, now: now) == .kept)
        #expect(try c.fetchCount(FetchDescriptor<UnderstandingInteraction>()) == 0)
        #expect(try c.fetchCount(FetchDescriptor<ConceptPage>()) == 0)
    }

    @Test func reviewIsAskedOnceAndOnlyForOwnFinishedMountain() {
        let s = SansuiProgress(defaults: freshDefaults())
        #expect(!s.shouldAskReview(after: .rose(from: 3, to: 4), topicID: "x"))
        #expect(!s.shouldAskReview(after: .rose(from: 4, to: 5), topicID: "starter.ai"))
        #expect(s.shouldAskReview(after: .rose(from: 4, to: 5), topicID: "x"))
        #expect(s.shouldAskReview(after: .rose(from: 4, to: 5), topicID: "y"))   // まだ依頼していない
        s.markReviewAsked()
        #expect(!s.shouldAskReview(after: .rose(from: 4, to: 5), topicID: "y"))
    }

    // MARK: 見本

    @Test func starterPacksArePlayableInEveryLanguage() {
        for lang in PipelineLanguage.allCases {
            let packs = StarterPacks.packs(for: lang.rawValue)
            #expect(packs.map(\.id) == ["sleep", "money", "ai"])
            for pack in packs {
                let topics = SansuiQuizSource.topics(from: [pack], levels: { _ in 0 })
                var rng = SeededRandom(3)
                let qs = SansuiQuiz.round(topics: topics, using: &rng)
                #expect(qs.count == 3, "\(lang.rawValue) \(pack.id)")
                #expect(qs.allSatisfy { $0.kind == .cloze && !$0.source.essence.isEmpty })
            }
        }
    }

    // MARK: 絵

    @Test func slotsAreStableWhenLevelsChange() {
        let a = (0..<5).map { SansuiMountain(id: "m\($0)", name: "n", level: 0, articleCount: 2) }
        let b = (0..<5).map { SansuiMountain(id: "m\($0)", name: "n", level: 5, articleCount: 2) }
        #expect(SansuiLandscape.slots(a).map(\.x) == SansuiLandscape.slots(b).map(\.x))
        #expect(SeededRandomProbe.first("m0") == SeededRandomProbe.first("m0"))
    }

    @Test func shareImageHidesNamesUntilChosen() throws {
        let m = [SansuiMountain(id: "a", name: "とても秘密の話題", level: 3, articleCount: 4),
                 SansuiMountain(id: "b", name: "家計", level: 5, articleCount: 2)]
        let none = try #require(SansuiShareSheet.render(mountains: m, named: []))
        let renamed = try #require(SansuiShareSheet.render(mountains: m.map { SansuiMountain(id: $0.id, name: "別名", level: $0.level, articleCount: $0.articleCount) }, named: []))
        let named = try #require(SansuiShareSheet.render(mountains: m, named: ["a"]))
        #expect(none.size.width * none.scale == 1200)
        #expect(none.pngData() == renamed.pngData())   // 名前は画像に影響しない
        #expect(none.pngData() != named.pngData())
    }
}

private enum SeededRandomProbe {
    static func first(_ s: String) -> UInt64 { var r = SeededRandom(s); return r.next() }
}

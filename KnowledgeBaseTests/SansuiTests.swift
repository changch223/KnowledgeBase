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

    private func topic(_ id: String, _ name: String, _ insights: [String], level: Int = 0) -> QuizTopic {
        QuizTopic(id: id, name: name, insights: insights.map {
            QuizInsight(text: $0, source: QuizSource(articleID: UUID(), title: name, essence: "")) }, level: level)
    }

    private var world: [QuizTopic] {
        [topic("a", "睡眠と休養", ["就寝90分前の入浴は体温の変化を通じて寝つきを助ける"]),
         topic("b", "家計と投資", ["通信費や保険などの固定費から見直すと続きやすい"]),
         topic("c", "家ごはん", ["昆布やきのこのうま味で減塩でも満足感が出る"])]
    }

    // MARK: 出題

    @Test func roundTakesOneFromEachMountain() {
        for seed in 0..<50 as Range<UInt64> {
            var rng = SeededRandom(seed)
            #expect(Set(SansuiQuiz.round(topics: world, using: &rng).map(\.topicID)) == ["a", "b", "c"])
        }
    }

    /// 以前は出題できなかった「1 分野・1 トピックだけ」でも遊べる。
    @Test func oneTopicIsEnoughAndDuplicatesAreSkipped() {
        var rng = SeededRandom(1)
        let one = topic("a", "睡眠", ["就寝前の入浴は寝つきを助ける", "就寝前の入浴は寝つきを助ける", "起きる時刻をそろえると眠りが整う", "短い"])
        #expect(SansuiQuiz.round(topics: [one], using: &rng).count == 2)
    }

    /// 見本と混ざるうちも、自分のトピックから必ず 1 問は出る。
    @Test func ownTopicIsAlwaysAsked() {
        let samples = world.map { QuizTopic(id: "s" + $0.id, name: $0.name, insights: $0.insights, isSample: true) }
        let own = topic("me", "半導体", ["先端半導体の製造は台湾に集中している"])
        for seed in 0..<50 as Range<UInt64> {
            var rng = SeededRandom(seed)
            #expect(SansuiQuiz.round(topics: samples + [own], focus: ["sa", "sb", "sc", "me"], using: &rng).contains { $0.topicID == "me" })
        }
    }

    @Test func preparedQuestionsComeFirst() {
        for seed in 0..<20 as Range<UInt64> {
            var rng = SeededRandom(seed)
            let r = SansuiQuiz.round(topics: world, isReady: { $0.text.contains("昆布") }, using: &rng)
            #expect(r.first?.topicID == "c")
        }
    }

    @Test func completionShowsPartAndHidesTheRest() {
        for t in ["就寝90分前の入浴は、体温の変化を通じて寝つきを助ける", "例を1つ添えるだけで出力の形式や口調が安定する",
                  "A bath 90 minutes before bed eases you into deeper sleep", "先从固定支出开始整理，效果更持久",
                  "먼저 고정비부터 점검하면 효과가 오래간다", "ああああああああああああ", "It costs 1,000 yen a month in total", "It costs $1,234,567.89 in total"] {
            let f = SansuiQuiz.completionFace(t)
            let q = f.question.replacingOccurrences(of: " …", with: ""), a = f.answer.replacingOccurrences(of: "… ", with: "")
            #expect(f.style == .complete && !q.isEmpty && !a.isEmpty)
            #expect((q + a).filter { !$0.isWhitespace } == t.filter { !$0.isWhitespace })
            #expect(!t.contains("1,234") || a.contains("$1,234,567.89"))
            #expect(!t.contains("1,000") || q.contains("1,000") || a.contains("1,000"))
        }
        #expect(SansuiQuiz.completionFace("就寝90分前の入浴は、体温の変化を通じて寝つきを助ける").question == "就寝90分前の入浴は、 …")
    }

    // MARK: AI の問いの点検

    @Test func parsesGoodQuestionsAndRejectsBadOnes() {
        let i = "就寝90分前の入浴は体温の変化を通じて寝つきを助ける"
        #expect(SansuiQuiz.parse("Q: 寝つきを助けるには、いつ入浴する？\nA: 就寝90分前", insight: i) == QuizFace(question: "寝つきを助けるには、いつ入浴する？", answer: i))
        #expect(SansuiQuiz.parse("**Q：** 入浴が寝つきを助けるのはなぜ？\n\n**A：** 体温の変化", insight: i)?.answer == i)
        #expect(SansuiQuiz.parse("Q: 就寝90分前の入浴は、体温の変化を通じて寝つきを助ける？\nA: はい", insight: i) == nil)   // 要点を言い尽くしている
        #expect(SansuiQuiz.parse("Q: 日本の首都はどこですか？\nA: 東京", insight: i) == nil)                          // 別の話
        #expect(SansuiQuiz.parse("Q: 就寝30分前の入浴は何を助ける？\nA: 寝つき", insight: i) == nil)                  // 要点にない数
        #expect(SansuiQuiz.parse("Q: 入浴は寝つきを助けます\nA: 寝つき", insight: i) == nil)                          // 問いになっていない
        #expect(SansuiQuiz.parse("すみません、作れません", insight: i) == nil)
        #expect(SansuiQuiz.parse("Q: When should you take a bath?\nA: 90 minutes before bed",
                                 insight: "A bath 90 minutes before bed helps you sleep") != nil)
        // 見出しが訳されたり、改行の位置が違ったりしても読める
        for raw in ["問題: 寝つきを助けるには、いつ入浴する？\n答え: 就寝90分前", "q1: 寝つきを助けるには、いつ入浴する？ a1: 就寝90分前",
                    "Q:\n寝つきを助けるには、いつ入浴する？\n\nA:\n「就寝90分前」", "Frage: 寝つきを助けるには、いつ入浴する？\nAntwort: 就寝90分前",
                    "Here is the question:\n\nQ: 寝つきを助けるには、いつ入浴する？\nA: 就寝90分前", "Sure! Here is one: \nA: 就寝90分前\nQ: 寝つきを助けるには、いつ入浴する？",
                    "作りました：\n\nA:\n就寝90分前\nQ: 寝つきを助けるには、いつ入浴する？",
                    "K: 例\nA: 例\nQ: 頼みごとに1つ添えるものは？\n\nK: 就寝90分前の入浴\nA: 就寝90分前\nQ: 寝つきを助けるには、いつ入浴する？",
                    "P: 寝つきを助けるには、いつ入浴する？\nR: 就寝90分前",
                    "Question : 寝つきを助けるには、いつ入浴する？\nRéponse : 就寝90分前", "Domanda: 寝つきを助けるには、いつ入浴する？\nRisposta: 就寝90分前",
                    "Risposta:\n就寝90分前\nDomanda:\n寝つきを助けるには、いつ入浴する？", "Pergunta: 寝つきを助けるには、いつ入浴する？ Resposta: 就寝90分前"] {
            #expect(SansuiQuiz.parse(raw, insight: i) == QuizFace(question: "寝つきを助けるには、いつ入浴する？", answer: i), "\(raw)")
        }
        // 文中の「D :」は見出しではない。見出しの前後が改行しない空白でも読める
        let bone = "La vitamine D aide à fixer le calcium dans les os"
        #expect(SansuiQuiz.parse("Q\u{00A0}: Selon l'article sur la vitamine D : quel minéral se fixe dans les os ?\nR\u{202F}: La vitamine D : calcium", insight: bone)?.question
                == "Selon l'article sur la vitamine D : quel minéral se fixe dans les os ?")
        #expect(SansuiQuiz.parse("Q: 学びは何から始めるとよい？\nA: 「守」から始める", insight: "学びは「守」から始めるとよく身につく") != nil)
        #expect(SansuiQuiz.parse("A: 就寝90分前\nQ: 寝つきを助けるには、いつ入浴する？", insight: i) != nil)   // 順番は逆でもよい
    }

    /// 人が書いた良い問いは、どの言語でも点検を通る (漢字の「什」「一」を数と取り違えない)。
    @Test func humanWrittenQuestionsPassInEveryLanguage() {
        for lang in PipelineLanguage.allCases {
            for item in StarterPacks.packs(for: lang.rawValue).flatMap(\.items) {
                #expect(SansuiQuiz.parse("A: \(item.answer)\nQ: \(item.question)", insight: item.insight) != nil, "\(lang) \(item.question)")
                #expect(SansuiQuiz.parse("Q: \(item.question)", insight: item.insight, examples: [item.question]) == nil)
            }
        }
        // 暴走した出力で固まらない
        let t = Date.now
        _ = SansuiQuiz.parse(String(repeating: "* ", count: 8000), insight: "起きる時刻をそろえる")
        #expect(Date.now.timeIntervalSince(t) < 2)
    }

    /// AI がどんな答えを書いても、見せるのは自分の要点。
    @Test func answerIsAlwaysTheKeyPointItself() {
        for (q, a, i) in [("How long before bed should you bathe?", "30 minutes", "A bath 90 minutes before bed helps you sleep"),
                          ("What happens when you drink coffee?", "You sleep better", "Coffee does not help sleep"),
                          ("家計簿は、どの要素を優先するべき？", "細かさ", "家計簿は、細かさより続けやすさを優先する")] {
            #expect(SansuiQuiz.parse("A: \(a)\nQ: \(q)", insight: i) == QuizFace(question: q, answer: i))
        }
    }

    private struct Available: AvailabilityChecker { let isAvailable: Bool }
    private func item(_ text: String) -> QuizItem {
        QuizItem(id: UUID(), topicID: "a", topicName: "睡眠", insight: QuizInsight(text: text, source: QuizSource(articleID: nil, title: "t", essence: "")))
    }

    @Test func makerAsksAIOnceThenRemembers() async {
        let d = freshDefaults(), mock = MockLanguageModelSession()
        mock.nextTutorReplyResult = .success("Q: 寝つきを助けるには、いつ入浴する？\nA: 就寝90分前")
        let x = item("就寝90分前の入浴は寝つきを助ける")
        let m = QuizFaceMaker(session: mock, availability: Available(isAvailable: true), language: .ja, defaults: d)
        #expect(await m.make(x)?.answer == x.insight.text)
        #expect(await m.make(x)?.answer == x.insight.text)
        #expect(mock.tutorReplyCallCount == 1)
        #expect(QuizFaceMaker(session: mock, availability: Available(isAvailable: false), language: .ja, defaults: d).ready(x.insight) != nil)
        // 同時に頼んでも 1 回だけ
        let y = item("起きる時刻をそろえると、寝つきを助けるには十分なことがある")
        async let a = m.make(y), b = m.make(y)
        _ = await (a, b)
        #expect(mock.tutorReplyCallCount <= 3)
        // 言語を変えたら使い回さない
        #expect(QuizFaceMaker(session: mock, availability: Available(isAvailable: false), language: .en, defaults: d).ready(x.insight) == nil)
    }

    @Test func makerGivesUpQuietly() async {
        let mock = MockLanguageModelSession()
        mock.nextTutorReplyResult = .success("わかりません")
        let x = item("就寝90分前の入浴は寝つきを助ける")
        #expect(await QuizFaceMaker(session: mock, availability: Available(isAvailable: true), language: .ja, defaults: freshDefaults()).make(x) == nil)
        #expect(await QuizFaceMaker(session: mock, availability: Available(isAvailable: false), language: .ja, defaults: freshDefaults()).make(x) == nil)
        #expect(mock.tutorReplyCallCount == 2)   // 1 回だけ作り直す
    }

    /// 作れなかった要点はしばらく試さない。消えた要点の問いは残さない。
    @Test func makerRemembersFailuresAndPrunes() async {
        let d = freshDefaults(), mock = MockLanguageModelSession(), x = item("就寝90分前の入浴は寝つきを助ける")
        mock.nextTutorReplyResult = .success("わかりません")
        let m = QuizFaceMaker(session: mock, availability: Available(isAvailable: true), language: .ja, defaults: d)
        _ = await m.make(x); _ = await m.make(x)
        #expect(mock.tutorReplyCallCount == 2 && !m.canMake(x.insight))
        #expect(m.canMake(x.insight, now: .now.addingTimeInterval(8 * 86400)))
        m.keepOnly([])
        #expect(m.canMake(x.insight))
        // 一時的な失敗は覚えない
        struct Busy: Error {}
        mock.nextTutorReplyResult = .failure(Busy())
        _ = await m.make(x)
        #expect(m.canMake(x.insight))
    }

    // MARK: 霧

    @Test func everyStrokeCountsOnTallCards() {
        let size = CGSize(width: 340, height: 900)
        for y in stride(from: 5.0, to: 895, by: 5) {
            var g = MistGrid()
            for x in stride(from: 0.0, through: 340, by: 10) { g.wipe(at: CGPoint(x: x, y: y), radius: 29, in: size) }
            #expect(!g.wiped.isEmpty, "\(y)")
        }
    }

    @Test func mistClearsAfterEnoughWiping() {
        var g = MistGrid()
        let size = CGSize(width: 340, height: 180)
        g.wipe(at: CGPoint(x: 170, y: 90), radius: 29, in: size)
        #expect(!g.isClear && g.ratio > 0)
        for y in [50.0, 130.0] { for x in stride(from: 0.0, through: 340, by: 10) { g.wipe(at: CGPoint(x: x, y: y), radius: 29, in: size) } }
        #expect(g.isClear)
    }

    @Test func urlTitlesAreRecognised() {
        for u in ["https://example.com/a", "example.com", "news.example.co.jp/x"] { #expect(SansuiQuiz.isURLLike(u)) }
        for t in ["Swift 6.2 released", "睡眠の話", "Node.js入門", "iOS 26"] { #expect(!SansuiQuiz.isURLLike(t), "\(t)") }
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

    private func q(_ id: String) -> QuizItem {
        QuizItem(id: UUID(), topicID: id, topicName: "t", insight: QuizInsight(text: "i", source: QuizSource(articleID: nil, title: "s", essence: "")))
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
        #expect(s.record(question: question, recalled: false, context: c, now: t0) == .missed)
        #expect(p.userUnderstanding == 0)
        #expect(s.record(question: question, recalled: true, context: c, now: t0) == .rose(from: 0, to: 1))
        #expect(s.record(question: question, recalled: true, context: c, now: t0 + 3600) == .kept)
        #expect(s.record(question: question, recalled: true, context: c, now: t0 + 21 * 3600) == .rose(from: 1, to: 2))
        #expect(p.updatedAt == old)
        #expect(neighbour.userUnderstanding == 0)
        #expect(neighbour.updatedAt == old)
        p.userUnderstanding = 5
        #expect(s.record(question: question, recalled: true, context: c, now: t0 + 99 * 3600) == .maxed)
    }

    @Test func sampleRisesFreelyAtFirstAndIsNotStoredInSwiftData() throws {
        let c = try cleanContext()
        let s = SansuiProgress(defaults: freshDefaults())
        let now = Date(timeIntervalSince1970: 2_000_000)
        for i in 0..<3 { #expect(s.record(question: q("starter.sleep"), recalled: true, context: c, now: now) == .rose(from: i, to: i + 1)) }
        #expect(s.record(question: q("starter.sleep"), recalled: true, context: c, now: now) == .kept)
        #expect(try c.fetchCount(FetchDescriptor<UnderstandingInteraction>()) == 0)
        #expect(try c.fetchCount(FetchDescriptor<ConceptPage>()) == 0)
    }

    // MARK: 見本

    @Test func starterPacksArePlayableInEveryLanguage() throws {
        for lang in PipelineLanguage.allCases {
            let packs = StarterPacks.packs(for: lang.rawValue)
            #expect(packs.map(\.id) == ["sleep", "money", "ai"])
            for pack in packs {
                let topics = SansuiQuizSource.topics(from: [pack], levels: { _ in 0 })
                var rng = SeededRandom(3)
                let qs = SansuiQuiz.round(topics: topics, using: &rng)
                #expect(qs.count == 3, "\(lang.rawValue) \(pack.id)")
                for x in qs {
                    let f = try #require(x.insight.curated)
                    #expect(!f.question.localizedCaseInsensitiveContains(f.answer) && !x.insight.source.essence.isEmpty)
                }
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

//
//  SansuiQuiz.swift
//  KnowledgeBase
//
//  spec 109 → 110 — 山水の 3 問。
//  「どの記事 / どの山の話か」(置き場所) ではなく、要点の中身を問う。
//  選択肢は出さない: 頭の中で答え、霧を払って確かめ、思い出せたかを自分で選ぶ。
//  (選択肢がないので「正解が 2 つある」問題も起こらない)
//

import CryptoKit
import Foundation
import NaturalLanguage
import SwiftData

// MARK: - 入力 (SwiftData から切り離した値)

nonisolated struct QuizSource: Equatable, Sendable {
    let articleID: UUID?
    let title: String
    let essence: String
}

nonisolated struct QuizInsight: Equatable, Sendable {
    let text: String
    let source: QuizSource
    /// 見本だけが持つ、人が書いた問い。
    var curated: QuizFace? = nil
}

nonisolated struct QuizTopic: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let insights: [QuizInsight]
    var articleCount: Int = 1
    var level: Int = 0
    var isSample: Bool = false
}

// MARK: - 出力

/// 画面に出す問いと、霧の下の答え。
nonisolated struct QuizFace: Codable, Equatable, Sendable {
    enum Style: String, Codable, Sendable {
        case ask        // ふつうの問い
        case complete   // 要点の前半だけを見せ、続きを思い出す (AI が使えないとき)
    }
    var style: Style = .ask
    let question: String
    /// AI が作った問いでは、要点そのもの (AI の書いた答えは見せない)。
    let answer: String
}

nonisolated struct QuizItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let topicID: String
    let topicName: String
    let insight: QuizInsight
}

// MARK: - Builder

nonisolated enum SansuiQuiz {
    static let questionsPerRound = 3
    static let maxInsightLength = 160

    static func isAskable(_ text: String) -> Bool {
        let n = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        return n >= 8 && n <= maxInsightLength
    }

    /// 1 回分 (最大 3 問)。`focus` = ホームの絵に出ている山。育てている山が描き上がるよう、3 問中 2 問はここから。
    /// `isReady` = 問いがもう用意できている要点。先に出して、待ち時間に残りを作る。
    static func round<R: RandomNumberGenerator>(
        topics: [QuizTopic],
        focus: Set<String> = [],
        count: Int = questionsPerRound,
        isReady: (QuizInsight) -> Bool = { $0.curated != nil },
        using rng: inout R
    ) -> [QuizItem] {
        // まだ濃くなりきっていない山を先に。同じ条件の中は毎回混ぜる。
        let mixed = topics.shuffled(using: &rng)
        let growing = mixed.filter { $0.level < 5 }
        // 見本と混ざるうちは、自分のトピックを先に (自分の問いが 1 つも出ない回を作らない)
        let near = growing.filter { focus.contains($0.id) && !$0.isSample } + growing.filter { focus.contains($0.id) && $0.isSample }
        let far = growing.filter { !focus.contains($0.id) }
        let ordered = near.prefix(2) + far.prefix(1) + near.dropFirst(2) + far.dropFirst(1)
            + mixed.filter { $0.level >= 5 }
        var pools = ordered.map { t in (topic: t, insights: t.insights.filter { isAskable($0.text) }.shuffled(using: &rng)) }
        var result: [QuizItem] = []

        // トピックを順番に回り、1 周で 1 問ずつ取る (同じ山に偏らない)。
        while result.count < count, pools.contains(where: { !$0.insights.isEmpty }) {
            for i in pools.indices where result.count < count && !pools[i].insights.isEmpty {
                let insight = pools[i].insights.removeFirst()
                guard !result.contains(where: { $0.insight.text == insight.text }) else { continue }
                result.append(QuizItem(id: UUID(), topicID: pools[i].topic.id, topicName: pools[i].topic.name, insight: insight))
            }
        }
        return result.filter { isReady($0.insight) } + result.filter { !isReady($0.insight) }
    }

    // MARK: AI を使わない問い

    /// 要点の前半を見せ、続きを思い出してもらう。どの言語・どの要点でも作れる。
    static func completionFace(_ raw: String) -> QuizFace {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let cut = splitPoint(text)
        return QuizFace(style: .complete,
                        question: text[..<cut].trimmingCharacters(in: .whitespaces) + " …",
                        answer: "… " + text[cut...].trimmingCharacters(in: .whitespaces))
    }

    /// 真ん中に近い読点、なければ真ん中に近い語の切れ目。
    private static func splitPoint(_ text: String) -> String.Index {
        let n = text.count
        func nearest(_ xs: [String.Index], within r: ClosedRange<Double>) -> String.Index? {
            xs.map { (i: $0, p: Double(text.distance(from: text.startIndex, to: $0)) / Double(max(n, 1))) }
                .filter { r.contains($0.p) }
                .min { abs($0.p - 0.45) < abs($1.p - 0.45) }?.i
        }
        let commas = text.indices.filter { "、，,：:；;".contains(text[$0]) }.map { text.index(after: $0) }
            // 1,000 や 9:41 の途中では切らない
            .filter { $0 == text.endIndex || !text[$0].isNumber }
        if let i = nearest(commas, within: 0.25...0.7) { return i }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        let words = tokenizer.tokens(for: text.startIndex..<text.endIndex).map(\.lowerBound)
            // 数や記号のすぐ後 (2030 | 年、$ | 100) では切らない
            .filter { i in
                guard let prev = text[..<i].last(where: { !$0.isWhitespace }) else { return false }
                return prev.isLetter || "、，,。".contains(prev)
            }
        return nearest(words, within: 0.2...0.8) ?? nearest(words, within: 0.05...0.95) ?? text.index(text.startIndex, offsetBy: n / 2)
    }

    // MARK: AI が作った問いの点検

    /// 「Q: … / A: …」を読み取り、答えが漏れている問い・要点にない答えは捨てる。
    /// AI の答えは点検にだけ使う (要点からの抜き出しで、問いに漏れていないこと)。
    /// 画面に出す答えは要点そのものなので、AI が答えを間違えて見せることはない。
    static func parse(_ raw: String, insight: String) -> QuizFace? {
        // 見出しは言語によって訳されることがある。順番はどちらでもよい。
        guard let rawQ = field(/(?:Question|Pregunta|Frage|問題|问题|問い|질문|문제|Q|P|F)/, in: raw),
              let rawA = field(/(?:Answer|Respuesta|Antwort|答え|答案|回答|정답|답|答|A|R)/, in: raw) else { return nil }
        let q = unquoted(rawQ), a = unquoted(rawA).trimmingCharacters(in: CharacterSet(charactersIn: "。．. "))
        // 要点のほとんどを抜き出しただけの答えは、問いになっていない
        guard (6...120).contains(q.count), (1...80).contains(a.count), a.count * 10 <= insight.count * 7,
              !contains(q, a), !contains(q, insight), isExcerpt(a, of: insight) else { return nil }
        return QuizFace(question: q, answer: insight)
    }

    /// 「見出し: 中身」の中身 (次の見出しか行末まで)。
    private static func field(_ label: Regex<Substring>, in raw: String) -> String? {
        // 「A:」だけの行は次の行とつなぎ、1 行に詰まった見出しは行を分ける (前置きの文とはつながない)
        let text = raw.replacing(/(^|\n)([\s*#\-]*(?:Question|Pregunta|Frage|Answer|Respuesta|Antwort|問題|问题|問い|질문|문제|答え|答案|回答|정답|답|答|[QAPFR])\s*\d*[\s*]*[:：])[ *]*\n+\s*/.ignoresCase(), with: { "\($0.1)\($0.2) " })
            .replacing(/[ *　]+([QAPFR]\s*\d*\s*\**\s*[:：])/.ignoresCase(), with: { "\n\($0.1)" })
        for line in text.split(whereSeparator: \.isNewline) {
            guard let i = line.firstIndex(where: { $0 == ":" || $0 == "：" }) else { continue }
            let head = line[..<i].filter { !" *#-　".contains($0) && !$0.isNumber }
            let value = line[line.index(after: i)...].trimmingCharacters(in: CharacterSet(charactersIn: " *　"))
            if !value.isEmpty, (try? label.ignoresCase().wholeMatch(in: String(head))) != nil { return value }
        }
        return nil
    }

    /// 両端が対になっている引用符だけを外す。
    private static func unquoted(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: CharacterSet(charactersIn: " *　\n\t"))
        for (open, close) in [("「", "」"), ("\"", "\""), ("“", "”"), ("『", "』"), ("«", "»"), ("„", "“")]
        where s.count > 2 && s.hasPrefix(open) && s.hasSuffix(close) {
            let inner = s.dropFirst().dropLast()
            if !inner.contains(open), !inner.contains(close) { s = String(inner) }
        }
        return s
    }

    /// 答えの各部分 (読点などで区切った単位) が要点にそのまま現れ、数も同じ形で現れるか。
    static func isExcerpt(_ answer: String, of insight: String) -> Bool {
        guard numbers(answer).isSubset(of: numbers(insight)) else { return false }
        // 「1,000」の途中では区切らない
        let parts = answer.replacing(/(\d),(\d)/) { "\($0.1)\($0.2)" }
            .split(whereSeparator: { "、，,・;；。/".contains($0) }).map(String.init).filter { !normalized($0).isEmpty }
        let whole = insight.replacing(/(\d),(\d)/) { "\($0.1)\($0.2)" }
        return !parts.isEmpty && parts.allSatisfy { contains(whole, $0) }
    }

    // MARK: 共通

    /// 小数・範囲・符号・% を保った数の集まり。「1〜2」と「12」、「1.5%」と「15%」を区別する。
    private static func numbers(_ s: String) -> Set<String> {
        let t = s.folding(options: .widthInsensitive, locale: nil)
        return Set(t.matches(of: /[\-−]?\d+(?:[.,]\d+)*(?:\s?[~〜～–\-]\s?\d+(?:[.,]\d+)*)?\s?%?/).map {
            String($0.0).filter { !$0.isWhitespace }.replacing(/[~〜～–−]/, with: "-")
        })
    }

    /// 比べるための形: 記号は空白に、かな漢字のまわりの空白は詰める。
    private static func normalized(_ s: String) -> [Character] {
        let folded = s.folding(options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive], locale: nil)
        var out: [Character] = []
        for c in folded {
            if c.isLetter || c.isNumber || c == "%" {
                if out.last == " ", out.count > 1, !(isWordLatin(c) && isWordLatin(out[out.count - 2])) { out.removeLast() }
                out.append(c)
            } else if !out.isEmpty, out.last != " " { out.append(" ") }
        }
        if out.last == " " { out.removeLast() }
        return out
    }
    /// 欧文と数は語の途中では一致とみなさない (rat と Rationale、9 と 90)。
    private static func contains(_ text: String, _ part: String) -> Bool {
        let t = normalized(text), p = normalized(part)
        guard !p.isEmpty, t.count >= p.count else { return false }
        return (0...(t.count - p.count)).contains { i in
            guard t[i] == p[0], Array(t[i..<(i + p.count)]) == p else { return false }
            if i > 0, isWordLatin(p[0]), isWordLatin(t[i - 1]) { return false }
            let end = i + p.count
            return !(end < t.count && isWordLatin(p[p.count - 1]) && isWordLatin(t[end]))
        }
    }
    private static func isWordLatin(_ c: Character) -> Bool {
        guard let u = c.unicodeScalars.first else { return false }
        return u.value < 0x250 && (c.isLetter || c.isNumber)
    }

    /// 題名の代わりに URL やホスト名が入っている記事を見分ける。
    static func isURLLike(_ s: String) -> Bool {
        s.contains("://") || (!s.contains(where: \.isWhitespace) && s.wholeMatch(of: /[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)+(\/.*)?/) != nil)
    }
}

// MARK: - 問いを作る (端末内 AI)

/// 要点 1 つから問いを 1 つ作り、覚えておく。作れなければ nil (呼び出し側は completionFace に切り替える)。
@MainActor
final class QuizFaceMaker {
    /// 画面を閉じても作り続けるので、保存が上書きし合わないよう 1 つを共有する。
    static let shared = QuizFaceMaker()

    nonisolated static let maxStored = 200
    private static let key = "sansui.faces.v1"

    /// face が nil = この要点からは作れなかった (しばらく試さない)。
    private struct Entry: Codable { let key: String; let face: QuizFace?; let at: Date }
    nonisolated static let retryAfter: TimeInterval = 7 * 86400

    private let session: LanguageModelSessionProtocol
    private let availability: AvailabilityChecker
    private let language: PipelineLanguage
    private let defaults: UserDefaults
    private var entries: [Entry]
    private var running: [String: Task<QuizFace?, Never>] = [:]
    /// 見本 3 パックから 1 つずつ。
    private lazy var examples = StarterPacks.packs(for: language.rawValue).compactMap(\.items.first)

    init(session: LanguageModelSessionProtocol? = nil,
         availability: AvailabilityChecker? = nil,
         language: PipelineLanguage? = nil,
         defaults: UserDefaults = .standard) {
        self.session = session ?? FoundationModelLanguageModelSession()
        self.availability = availability ?? SystemLanguageModelAvailabilityChecker()
        self.language = language ?? .current
        self.defaults = defaults
        entries = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
    }

    var canGenerate: Bool {
        #if DEBUG
        if ScreenshotDemo.isEnabled { return false }
        #endif
        return availability.isAvailable
    }

    /// 要点の本文は残さない。
    private func key(_ insight: QuizInsight) -> String {
        SHA256.hash(data: Data((language.rawValue + "|" + insight.text).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// もう用意できている問い (見本 or 前に作ったもの)。
    func ready(_ insight: QuizInsight) -> QuizFace? {
        if let c = insight.curated { return c }
        #if DEBUG
        if ScreenshotDemo.isEnabled { return DemoTexts.quizFace(for: insight.text, language: language) }
        #endif
        let k = key(insight)
        return entries.first { $0.key == k }?.face
    }

    /// 待てば AI の問いができる見込みがあるか。
    func canMake(_ insight: QuizInsight, now: Date = .now) -> Bool {
        guard canGenerate else { return false }
        let k = key(insight)
        guard let e = entries.first(where: { $0.key == k }) else { return true }
        return e.face == nil && now.timeIntervalSince(e.at) >= Self.retryAfter
    }

    func make(_ item: QuizItem, now: Date = .now) async -> QuizFace? {
        if let f = ready(item.insight) { return f }
        guard canMake(item.insight, now: now) else { return nil }
        // 同じ要点を重ねて作らない
        let k = key(item.insight)
        if let task = running[k] { return await task.value }
        let task = Task { await generate(item, key: k, now: now) }
        running[k] = task
        defer { running[k] = nil }
        return await task.value
    }

    private func generate(_ item: QuizItem, key k: String, now: Date) async -> QuizFace? {
        await AIPriorityCoordinator.shared.waitWhileChatActive()
        let prompt = Self.prompt(topic: item.topicName, insight: item.insight, examples: examples, language: language)
        var face: QuizFace?
        for _ in 0..<2 where face == nil {   // 点検に落ちたら 1 回だけ作り直す
            do {
                face = SansuiQuiz.parse(try await session.generateTutorReply(prompt: prompt), insight: item.insight.text)
            } catch {
                // 混雑などの一時的な失敗は覚えない。内容や言語を理由に断られたものは覚える。
                let reason = String(describing: error)
                guard ["guardrailViolation", "unsupportedLanguage", "refusal"].contains(where: reason.hasPrefix) else { return nil }
                break
            }
        }
        entries.removeAll { $0.key == k }
        entries.append(Entry(key: k, face: face, at: now))
        if entries.count > Self.maxStored { entries.removeFirst(entries.count - Self.maxStored) }
        save()
        return face
    }

    /// 消えた記事・トピックの問いを片づける。
    func keepOnly(_ insights: [QuizInsight]) {
        guard !entries.isEmpty else { return }
        let alive = Set(insights.map(key))
        let kept = entries.filter { alive.contains($0.key) }
        guard kept.count != entries.count else { return }
        entries = kept
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: Self.key) }
    }

    /// 先に答え (要点の抜き出し) を選ばせ、それを尋ねる問いを書かせる。
    /// 小さいモデルは例に強く引かれるので、人が書いた見本 (生成言語と同じ言語) を例に使う。
    static func prompt(topic: String, insight: QuizInsight, examples: [StarterPack.Item], language: PipelineLanguage) -> String {
        let shots = examples.map { "K: \($0.insight)\nA: \($0.answer)\nQ: \($0.question)" }.joined(separator: "\n\n")
        if PromptLocalizer.usesJapaneseInstructions(language) {
            return """
            K (要点) を読んだ人が、中身を思い出すための問題を作ります。
            A: K のいちばん大事な語句を、K からそのまま短く抜き出す (2〜15 字くらい。文の全体は抜き出さない)。
            Q: 答えがちょうど A になる、短い疑問文。K を見なくても意味が通じるように書き、A のことばは入れない。

            \(shots)

            話題: \(topic)
            K: \(insight.text)

            この K について、A: と Q: の 2 行だけを出力してください。
            """
        }
        return """
        \(PromptLocalizer.outputLanguageHeaderGeneral(language))

        You write a question that helps someone recall a key point (K) they read.
        A: the most important phrase of K, copied word for word from K (1 to 6 words, never the whole sentence).
        Q: a short question whose answer is exactly A. It must make sense without seeing K, and must not contain the words of A.

        \(shots)

        Topic: \(topic)
        K: \(insight.text)

        For this K, output only two lines, "A:" and "Q:". Do not translate the labels.
        \(PromptLocalizer.outputLanguageFooter(language))
        """
    }
}

// MARK: - SwiftData → 値

@MainActor
enum SansuiQuizSource {
    /// 出題できるトピックだけを値に変換する。非表示・AI なしの代替生成・要点なしは除く。
    static func topics(from pages: [ConceptPage]) -> [QuizTopic] {
        pages.compactMap { page in
            guard isPlayable(page) else { return nil }
            let articles = page.relatedArticles ?? []
            let byID = Dictionary(articles.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
            let insights: [QuizInsight] = zip(page.crossSourceInsights, page.insightSourceArticleIDs).compactMap { text, id in
                guard SansuiQuiz.isAskable(text), let article = byID[id] else { return nil }
                return QuizInsight(text: text, source: QuizSource(
                    articleID: article.id, title: displayTitle(article), essence: article.extractedKnowledge?.essence ?? ""))
            }
            return QuizTopic(id: page.id.uuidString, name: page.name, insights: insights,
                             articleCount: max(articles.count, 1), level: page.userUnderstanding)
        }
    }

    /// 山として見せてよいトピック = 出題できるトピック (出典の記事が残っている要点が 1 つ以上ある)。
    static func isPlayable(_ page: ConceptPage) -> Bool {
        guard !page.isHidden, !page.synthesizedWithoutAI, !page.crossSourceInsights.isEmpty else { return false }
        let ids = Set((page.relatedArticles ?? []).map(\.id.uuidString))
        return zip(page.crossSourceInsights, page.insightSourceArticleIDs).contains {
            SansuiQuiz.isAskable($0) && ids.contains($1)
        }
    }

    /// 一覧 (ArticleRow) と同じ決め方: 保存時の題名 → ページの題名。
    static func displayTitle(_ article: Article) -> String {
        var raw = article.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty || SansuiQuiz.isURLLike(raw),
           let canonical = article.enrichment?.canonicalTitle, !canonical.isEmpty { raw = canonical }
        return TitleCleaner.clean(raw, host: TitleCleaner.webHost(of: article.url))
    }

    static func topics(from packs: [StarterPack], levels: (String) -> Int) -> [QuizTopic] {
        packs.map { pack in
            QuizTopic(
                id: pack.topicID, name: pack.name,
                insights: pack.items.map {
                    QuizInsight(text: $0.insight,
                                source: QuizSource(articleID: nil, title: $0.title, essence: $0.note),
                                curated: QuizFace(question: $0.question, answer: $0.answer))
                },
                articleCount: pack.items.count, level: levels(pack.topicID), isSample: true
            )
        }
    }
}

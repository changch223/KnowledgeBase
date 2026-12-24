//
//  SansuiQuiz.swift
//  KnowledgeBase
//
//  spec 109 — 保存済みの要点と出典から、AI を呼ばずにクイズを組み立てる純関数。
//  「正解が 2 つになり得る問題は出さない」ことを最優先にし、条件を満たさなければ別形式か出題なしにする。
//

import Foundation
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
    /// 見本だけが持つ、人が用意した穴埋め。
    var curatedAnswer: String? = nil
    var curatedWrong: [String] = []
}

nonisolated struct QuizTopic: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    var aliases: [String] = []
    var category: String = ""
    let insights: [QuizInsight]
    var articleIDs: Set<UUID> = []
    /// 親子・関連トピック。意味が近く「別の正解」になり得るので誤答に使わない。
    var relatedIDs: Set<String> = []
    var level: Int = 0
    var isSample: Bool = false

    var allNames: [String] { [name] + aliases }
}

// MARK: - 出力

nonisolated struct QuizQuestion: Identifiable, Equatable, Sendable {
    enum Kind: String, CaseIterable, Sendable { case cloze, article, topic }

    let id: UUID
    let kind: Kind
    let topicID: String
    let topicName: String
    let insight: String
    /// 画面に出す文 (穴埋めなら答えを伏せたもの)。
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let source: QuizSource
}

// MARK: - Builder

nonisolated enum SansuiQuiz {
    static let questionsPerRound = 3
    static let blank = "◯◯◯"
    static let maxInsightLength = 160
    /// 要点と出典記事の要約が重なる割合の下限 (出典は推定なので、弱い対応は出題しない)。
    static let minSourceOverlap = 0.35

    /// 1 回分 (最大 3 問)。`focus` = ホームの絵に出ている山。育てている山が描き上がるよう、3 問中 2 問はここから。
    static func round<R: RandomNumberGenerator>(
        topics: [QuizTopic],
        focus: Set<String> = [],
        count: Int = questionsPerRound,
        using rng: inout R
    ) -> [QuizQuestion] {
        // まだ濃くなりきっていない山を先に。同じ条件の中は毎回混ぜる。
        let mixed = topics.shuffled(using: &rng)
        let growing = mixed.filter { $0.level < 5 }
        let near = growing.filter { focus.contains($0.id) }
        let far = growing.filter { !focus.contains($0.id) }
        let ordered = near.prefix(2) + far.prefix(1) + near.dropFirst(2) + far.dropFirst(1)
            + mixed.filter { $0.level >= 5 }
        var pools = ordered.map { t in (topic: t, insights: t.insights.shuffled(using: &rng)) }
        let world = topics
        var result: [QuizQuestion] = []
        var lastKind: QuizQuestion.Kind?

        // トピックを順番に回り、1 周で 1 問ずつ取る (同じ山に偏らない)。
        while result.count < count, pools.contains(where: { !$0.insights.isEmpty }) {
            for i in pools.indices where result.count < count && !pools[i].insights.isEmpty {
                let insight = pools[i].insights.removeFirst()
                guard !result.contains(where: { $0.insight == insight.text }) else { continue }
                var kinds = QuizQuestion.Kind.allCases.shuffled(using: &rng)
                if let lastKind, let k = kinds.firstIndex(of: lastKind) { kinds.append(kinds.remove(at: k)) }
                if insight.curatedAnswer != nil { kinds = [.cloze] }
                for kind in kinds {
                    if let q = question(kind, topic: pools[i].topic, insight: insight, world: world, using: &rng) {
                        result.append(q)
                        lastKind = kind
                        break
                    }
                }
            }
        }
        return result
    }

    static func question<R: RandomNumberGenerator>(
        _ kind: QuizQuestion.Kind,
        topic: QuizTopic,
        insight: QuizInsight,
        world: [QuizTopic],
        using rng: inout R
    ) -> QuizQuestion? {
        let text = insight.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 8, text.count <= maxInsightLength, !insight.source.title.isEmpty else { return nil }

        let prompt: String
        let answer: String
        let picked: [String]?
        switch kind {
        case .cloze:
            if let curated = insight.curatedAnswer {
                guard let masked = mask(curated, in: text) else { return nil }
                prompt = masked; answer = curated
                picked = distinct(insight.curatedWrong, excluding: curated)
            } else {
                // 自分の記事からは数字だけを隠す。ことばを隠すと、誤答が言い換え (米国 / アメリカ) や
                // 入れ替えても成り立つ語になり、正解が 2 つになり得るため。
                guard let n = numberCloze(text) else { return nil }
                prompt = n.prompt; answer = n.answer; picked = n.wrong
            }
        case .article:
            let title = insight.source.title
            guard !isURLLike(title), !contains(text, title), !contains(title, text),
                  overlap(text, title + " " + insight.source.essence) >= minSourceOverlap else { return nil }
            prompt = text; answer = title
            picked = distinct(
                unrelated(to: topic, in: world.shuffled(using: &rng)).lazy.flatMap(\.insights).map(\.source)
                    .filter { s in
                        if let id = s.articleID, topic.articleIDs.contains(id) { return false }
                        // 誤答の記事にも同じ話が載っていそうなら使わない (要約がなく確かめられない記事も)
                        guard !s.essence.isEmpty else { return false }
                        return !isURLLike(s.title) && overlap(text, s.title + " " + s.essence) < minSourceOverlap / 2
                    }
                    .map(\.title),
                excluding: title)
        case .topic:
            guard !topic.category.isEmpty, !topic.allNames.contains(where: { contains(text, $0) }) else { return nil }
            prompt = text; answer = topic.name
            // 同じ分野だと「生成AI」と「機械学習」のようにどちらでも正しい組が並ぶので、分野の違うトピックだけ。
            picked = distinct(
                unrelated(to: topic, in: world.shuffled(using: &rng))
                    .filter { o in !o.category.isEmpty && o.category != topic.category
                        && !o.allNames.contains { contains(text, $0) } }
                    .map(\.name),
                excluding: topic.name)
        }

        guard let picked else { return nil }
        let options = ([answer] + picked).shuffled(using: &rng)
        guard let correct = options.firstIndex(of: answer) else { return nil }
        return QuizQuestion(
            id: UUID(), kind: kind, topicID: topic.id, topicName: topic.name, insight: text,
            prompt: prompt, options: options, correctIndex: correct, source: insight.source
        )
    }

    // MARK: 穴埋め

    /// 文中にただ 1 つだけある数を隠す。年号・小数・型番 (GPT4 など) は対象外。
    /// 「以上・まで」などが付く文は、別の数でも成り立つので出題しない。
    private static let boundWords = [
        "以上", "以下", "以内", "未満", "超", "まで", "至少", "至多", "最多", "最少", "不到", "超过",
        "이상", "이하", "이내", "미만", "까지", "최대", "최소",
        "at least", "at most", "up to", "more than", "less than", "over ", "under ", "within", "no more", "minimum", "maximum",
        "al menos", "como mínimo", "como máximo", "hasta", "más de", "menos de",
        "mindestens", "höchstens", "maximal", "bis zu", "mehr als", "weniger als", "über ", "unter ",
    ]

    static func numberCloze(_ text: String) -> (prompt: String, answer: String, wrong: [String])? {
        let lower = text.lowercased()
        guard !boundWords.contains(where: { lower.contains($0) }) else { return nil }
        let matches = text.matches(of: /[0-9]+/)
        guard matches.count == 1, let m = matches.first, let value = Int(m.output),
              value >= 4, value <= 100_000, !(1500...2100).contains(value) else { return nil }
        let before = m.range.lowerBound > text.startIndex ? text[text.index(before: m.range.lowerBound)] : nil
        let rest = text[m.range.upperBound...]
        if let before, isWordLatin(before) || ".,:/-−–〜~第$".contains(before) { return nil }
        if let after = rest.first {
            if ".,:/-−–〜~×".contains(after) { // 文末のピリオドは可
                let next = rest.dropFirst().first
                guard after == "." || after == ",", next == nil || next == " " else { return nil }
            } else if isWordLatin(after) { return nil }
        }
        // 12月・7時・5千円 は、倍や半分にすると見ただけで外せる
        if let u = rest.first, "月时時千百万萬億亿천만억".contains(u), !rest.hasPrefix("時間"), !rest.hasPrefix("时间") { return nil }
        let percent = rest.first == "%" || rest.first == "％" || rest.hasPrefix(" %")
        let wrong = percent && value * 2 > 100 ? [value / 2, value / 4] : [value / 2, value * 2]
        guard wrong.allSatisfy({ $0 > 0 }) else { return nil }
        return (text.replacingCharacters(in: m.range, with: blank), String(m.output), wrong.map(String.init))
    }

    /// 語を伏せる。見つからない・文のほとんどが消える場合は nil。欧文は単語の途中では一致させない。
    static func mask(_ term: String, in text: String) -> String? {
        var out = text
        var found = false
        var from = out.startIndex
        while let r = out.range(of: term, options: [.caseInsensitive, .widthInsensitive], range: from..<out.endIndex) {
            let offset: Int
            if isWholeWord(r, in: out, term: term) {
                let start = out.distance(from: out.startIndex, to: r.lowerBound)
                out.replaceSubrange(r, with: blank)
                offset = start + blank.count
                found = true
            } else {
                offset = out.distance(from: out.startIndex, to: r.upperBound)
            }
            from = out.index(out.startIndex, offsetBy: offset)
        }
        guard found, out.replacingOccurrences(of: blank, with: "").count >= 6 else { return nil }
        return out
    }

    private static func isWholeWord(_ r: Range<String.Index>, in text: String, term: String) -> Bool {
        func blocks(_ inner: Character?, _ outer: Character?) -> Bool {
            guard let inner, let outer else { return false }
            return isWordLatin(inner) && isWordLatin(outer)
        }
        let before = r.lowerBound > text.startIndex ? text[text.index(before: r.lowerBound)] : nil
        let after = r.upperBound < text.endIndex ? text[r.upperBound] : nil
        return !blocks(term.first, before) && !blocks(term.last, after)
    }

    // MARK: 共通

    /// 親子・兄弟・関連・同じ記事を持つトピックを除いた、誤答に使ってよいトピック。
    /// 2 つ見つかれば十分なので lazy (数百トピックでも全件は調べない)。
    static func unrelated(to topic: QuizTopic, in world: [QuizTopic]) -> LazyFilterSequence<[QuizTopic]> {
        world.lazy.filter { o in
            o.id != topic.id
                // 見本 (「お金」など) は自分のトピック (「家計と投資」) と意味が重なり得る
                && !o.isSample
                && !topic.relatedIDs.contains(o.id)
                && !o.relatedIDs.contains(topic.id)
                && topic.articleIDs.isDisjoint(with: o.articleIDs)
                && !topic.allNames.contains { a in o.allNames.contains { overlaps(a, $0) } }
        }
    }

    /// 互いにも答えとも重ならない誤答を 2 つ。足りなければ nil。
    private static func distinct(_ raw: some Sequence<String>, excluding answer: String) -> [String]? {
        var out: [String] = []
        for r in raw {
            let s = r.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !s.isEmpty, normalized(s) != normalized(answer),
                  !out.contains(where: { normalized($0) == normalized(s) }) else { continue }
            out.append(s)
            if out.count == 2 { return out }
        }
        return nil
    }

    private static func normalized(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive], locale: nil)
            .filter { !$0.isWhitespace }
    }
    private static func contains(_ text: String, _ part: String) -> Bool {
        let p = normalized(part)
        return !p.isEmpty && normalized(text).contains(p)
    }
    private static func overlaps(_ a: String, _ b: String) -> Bool { contains(a, b) || contains(b, a) }
    private static func isWordLatin(_ c: Character) -> Bool {
        guard let u = c.unicodeScalars.first else { return false }
        return u.value < 0x250 && (c.isLetter || c.isNumber)
    }

    /// 題名の代わりに URL やホスト名が入っている記事は、選択肢に出さない。
    static func isURLLike(_ s: String) -> Bool {
        s.contains("://") || (!s.contains(where: \.isWhitespace) && s.wholeMatch(of: /[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)+(\/.*)?/) != nil)
    }

    /// a の内容のうち b にも現れる割合。日本語・中国語・韓国語は 2 文字ずつ、欧文は単語 (先頭 6 文字) で比べる
    /// (欧文を 2 文字ずつ比べると、無関係な文でも 4 割ほど重なってしまう)。
    static func overlap(_ a: String, _ b: String) -> Double {
        func grams(_ s: String) -> Set<String> {
            let folded = s.folding(options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive], locale: nil)
            var out = Set<String>(), word: [Character] = [], run: [Character] = []
            func endWord() { if word.count >= 4 { out.insert(String(word.prefix(6))) }; word = [] }
            func endRun() {
                if run.count >= 2 { for i in 0..<(run.count - 1) { out.insert(String(run[i...i + 1])) } }
                run = []
            }
            for c in folded {
                if isWordLatin(c) { endRun(); word.append(c) }
                else if c.isLetter || c.isNumber { endWord(); run.append(c) }
                else { endWord(); if !c.isWhitespace { endRun() } }
            }
            endWord(); endRun()
            return out
        }
        let x = grams(a)
        guard !x.isEmpty else { return 0 }
        return Double(x.intersection(grams(b)).count) / Double(x.count)
    }
}

// MARK: - SwiftData → 値

@MainActor
enum SansuiQuizSource {
    /// 出題できるトピックだけを値に変換する。非表示・AI なしの代替生成・要点なしは除く。
    static func topics(from pages: [ConceptPage]) -> [QuizTopic] {
        let other = CategorySeed.otherCategory.name   // 「その他」は何でも入るので分野とみなさない
        let visible = pages.filter { !$0.isHidden }
        let childrenOf = Dictionary(grouping: visible.filter { $0.parentConceptID != nil }) { $0.parentConceptID! }
        return visible.compactMap { page in
            guard isPlayable(page) else { return nil }
            let articles = page.relatedArticles ?? []
            let byID = Dictionary(articles.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
            let insights: [QuizInsight] = page.crossSourceInsights.enumerated().compactMap { i, text in
                guard i < page.insightSourceArticleIDs.count,
                      let article = byID[page.insightSourceArticleIDs[i]] else { return nil }
                return QuizInsight(text: text, source: QuizSource(
                    articleID: article.id, title: displayTitle(article), essence: article.extractedKnowledge?.essence ?? ""))
            }
            guard !insights.isEmpty else { return nil }

            var related = Set(page.relatedConceptIDs.map(\.uuidString))
            if let parent = page.parentConceptID {
                related.insert(parent.uuidString)
                (childrenOf[parent] ?? []).forEach { related.insert($0.id.uuidString) }
            }
            (childrenOf[page.id] ?? []).forEach { related.insert($0.id.uuidString) }
            related.remove(page.id.uuidString)

            return QuizTopic(
                id: page.id.uuidString, name: page.name, aliases: page.nameAliases, category: page.categoryRaw == other ? "" : page.categoryRaw,
                insights: insights, articleIDs: Set(articles.map(\.id)), relatedIDs: related,
                level: page.userUnderstanding
            )
        }
    }

    /// 山として見せてよいトピック = 出題できるトピック (出典の記事が残っている要点が 1 つ以上ある)。
    static func isPlayable(_ page: ConceptPage) -> Bool {
        guard !page.isHidden, !page.synthesizedWithoutAI, !page.crossSourceInsights.isEmpty else { return false }
        let ids = Set((page.relatedArticles ?? []).map(\.id.uuidString))
        return zip(page.crossSourceInsights, page.insightSourceArticleIDs).contains {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && ids.contains($1)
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
                id: pack.topicID, name: pack.name, category: pack.topicID,
                insights: pack.items.map {
                    QuizInsight(
                        text: $0.insight,
                        source: QuizSource(articleID: nil, title: $0.title, essence: $0.note),
                        curatedAnswer: $0.answer, curatedWrong: $0.wrong)
                },
                level: levels(pack.topicID), isSample: true
            )
        }
    }
}

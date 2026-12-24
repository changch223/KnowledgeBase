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
    /// 人名・モノの名前・タグ。穴埋めの候補。
    var terms: Set<String> = []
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

    /// 1 回分 (最大 3 問)。
    static func round<R: RandomNumberGenerator>(
        topics: [QuizTopic],
        count: Int = questionsPerRound,
        using rng: inout R
    ) -> [QuizQuestion] {
        // まだ濃くなりきっていない山を先に。同じ濃さの中は毎回混ぜる。
        let ordered = topics.shuffled(using: &rng).sorted { ($0.level >= 5 ? 1 : 0) < ($1.level >= 5 ? 1 : 0) }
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
        let wrong: [String]
        switch kind {
        case .cloze:
            if let curated = insight.curatedAnswer {
                guard let masked = mask(curated, in: text) else { return nil }
                prompt = masked; answer = curated; wrong = insight.curatedWrong
            } else {
                guard let c = cloze(topic: topic, text: text, world: world, using: &rng) else { return nil }
                prompt = c.prompt; answer = c.answer; wrong = c.wrong
            }
        case .article:
            guard let w = articleDistractors(topic: topic, insight: insight, text: text, world: world, using: &rng) else { return nil }
            prompt = text; answer = insight.source.title; wrong = w
        case .topic:
            guard !topic.allNames.contains(where: { contains(text, $0) }) else { return nil }
            let others = unrelated(to: topic, in: world)
                .filter { o in !o.allNames.contains { contains(text, $0) || overlaps($0, topic.name) } }
                // 分野が違うトピックを優先 (紛らわしさを減らす)
                .shuffled(using: &rng)
                .sorted { ($0.category != topic.category ? 0 : 1) < ($1.category != topic.category ? 0 : 1) }
            prompt = text; answer = topic.name; wrong = others.map(\.name)
        }

        guard let picked = distinct(wrong, excluding: answer) else { return nil }
        let options = ([answer] + picked).shuffled(using: &rng)
        guard let correct = options.firstIndex(of: answer) else { return nil }
        return QuizQuestion(
            id: UUID(), kind: kind, topicID: topic.id, topicName: topic.name, insight: text,
            prompt: prompt, options: options, correctIndex: correct, source: insight.source
        )
    }

    // MARK: 穴埋め

    private static func cloze<R: RandomNumberGenerator>(
        topic: QuizTopic, text: String, world: [QuizTopic], using rng: inout R
    ) -> (prompt: String, answer: String, wrong: [String])? {
        // トピック名そのものは手がかりが強すぎるので隠さない。長い語を優先。
        let candidates = topic.terms
            .filter { $0.count >= 2 && $0.count <= 24 && !overlaps($0, topic.name) }
            .sorted { ($0.count, $0) > ($1.count, $1) }
        for term in candidates {
            guard let masked = mask(term, in: text) else { continue }
            let pool = unrelated(to: topic, in: world)
                .shuffled(using: &rng)
                .sorted { ($0.category == topic.category ? 0 : 1) < ($1.category == topic.category ? 0 : 1) }
                .flatMap { $0.terms.sorted() }
                .filter { w in
                    w.count >= 2 && w.count <= max(6, term.count * 5 / 2)
                        && !contains(text, w)
                        && !topic.terms.contains { overlaps($0, w) }
                        && isLatin(w) == isLatin(term)
                }
            if let wrong = distinct(pool, excluding: term) { return (masked, term, wrong) }
        }
        return nil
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

    // MARK: どの記事

    private static func articleDistractors<R: RandomNumberGenerator>(
        topic: QuizTopic, insight: QuizInsight, text: String, world: [QuizTopic], using rng: inout R
    ) -> [String]? {
        let title = insight.source.title
        guard !contains(text, title), !contains(title, text),
              overlap(text, insight.source.title + insight.source.essence) >= minSourceOverlap else { return nil }
        let sources = unrelated(to: topic, in: world).flatMap(\.insights).map(\.source)
            .filter { s in
                if let id = s.articleID, topic.articleIDs.contains(id) { return false }
                // 誤答の記事にも同じ話が載っていそうなら使わない
                return overlap(text, s.title + s.essence) < minSourceOverlap / 2
            }
        return sources.map(\.title).shuffled(using: &rng)
    }

    // MARK: 共通

    /// 親子・関連・同じ記事を持つトピックを除いた、誤答に使ってよいトピック。
    static func unrelated(to topic: QuizTopic, in world: [QuizTopic]) -> [QuizTopic] {
        world.filter { o in
            o.id != topic.id
                // 見本 (「お金」など) は自分のトピック (「家計と投資」) と意味が重なり得る
                && !o.isSample
                && !topic.relatedIDs.contains(o.id)
                && !o.relatedIDs.contains(topic.id)
                && topic.relatedIDs.isDisjoint(with: o.relatedIDs)
                && topic.articleIDs.isDisjoint(with: o.articleIDs)
                && !topic.allNames.contains { a in o.allNames.contains { overlaps(a, $0) } }
        }
    }

    /// 互いにも答えとも重ならない誤答を 2 つ。足りなければ nil。
    private static func distinct(_ raw: [String], excluding answer: String) -> [String]? {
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
    private static func isLatin(_ s: String) -> Bool { s.contains(where: isWordLatin) }

    /// a の文字 bigram のうち b にも現れる割合。
    static func overlap(_ a: String, _ b: String) -> Double {
        func grams(_ s: String) -> Set<String> {
            let c = Array(normalized(s).filter { $0.isLetter || $0.isNumber })
            guard c.count >= 2 else { return [] }
            return Set((0..<(c.count - 1)).map { String(c[$0...$0 + 1]) })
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
        let visible = pages.filter { !$0.isHidden }
        let childrenOf = Dictionary(grouping: visible.filter { $0.parentConceptID != nil }) { $0.parentConceptID! }
        return visible.compactMap { page in
            guard isPlayable(page) else { return nil }
            let articles = page.relatedArticles ?? []
            let byID = Dictionary(articles.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
            let insights: [QuizInsight] = page.crossSourceInsights.enumerated().compactMap { i, text in
                guard i < page.insightSourceArticleIDs.count,
                      let article = byID[page.insightSourceArticleIDs[i]] else { return nil }
                let title = TitleCleaner.clean(article.title, host: TitleCleaner.webHost(of: article.url))
                return QuizInsight(text: text, source: QuizSource(
                    articleID: article.id, title: title, essence: article.extractedKnowledge?.essence ?? ""))
            }
            guard !insights.isEmpty else { return nil }

            var related = Set(page.relatedConceptIDs.map(\.uuidString))
            if let parent = page.parentConceptID {
                related.insert(parent.uuidString)
                (childrenOf[parent] ?? []).forEach { related.insert($0.id.uuidString) }
            }
            (childrenOf[page.id] ?? []).forEach { related.insert($0.id.uuidString) }
            related.remove(page.id.uuidString)

            var terms = Set<String>()
            for a in articles {
                (a.extractedKnowledge?.entities ?? []).forEach { terms.insert($0.name) }
                (a.tags ?? []).forEach { terms.insert($0.name) }
            }
            return QuizTopic(
                id: page.id.uuidString, name: page.name, aliases: page.nameAliases, category: page.categoryRaw,
                insights: insights, articleIDs: Set(articles.map(\.id)), relatedIDs: related,
                terms: terms, level: page.userUnderstanding
            )
        }
    }

    /// 山として見せてよいトピック (要点があり、AI が作ったもの)。
    static func isPlayable(_ page: ConceptPage) -> Bool {
        !page.isHidden && !page.synthesizedWithoutAI
            && page.crossSourceInsights.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            && !(page.relatedArticles ?? []).isEmpty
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
                terms: Set(pack.items.map(\.answer)),
                level: levels(pack.topicID), isSample: true
            )
        }
    }
}

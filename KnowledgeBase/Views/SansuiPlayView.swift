//
//  SansuiPlayView.swift
//  KnowledgeBase
//
//  spec 109 — 山水 + 3 問クイズ。答えると山が濃くなり、必ず出典を見せる。間違えても減らない。
//

import SwiftUI
import SwiftData
import StoreKit

/// 遊ぶための一式 (画面を開いた時点の値)。
struct SansuiSession: Identifiable {
    let id = UUID()
    var mountains: [SansuiMountain]
    let topics: [QuizTopic]

    /// 自分のトピックから組み立てる。少ないうちは見本も一緒に出す。
    @MainActor
    static func make(pages: [ConceptPage], progress: SansuiProgress, maxMountains: Int = 5) -> SansuiSession {
        let samples = SansuiQuizSource.topics(
            from: StarterPacks.packs(for: PipelineLanguage.current.rawValue), levels: progress.sampleLevel)
        let own = SansuiQuizSource.topics(from: pages)
        // 自分のトピックだけで 3 問作れるようになるまで、見本も一緒に出す。
        var probe = SeededRandom(1)
        let showSamples = !progress.samplesHidden
            && SansuiQuiz.round(topics: own, using: &probe).count < SansuiQuiz.questionsPerRound
        return SansuiSession(
            mountains: mountains(pages: pages, progress: progress, limit: maxMountains),
            topics: own + (showSamples ? samples : []))
    }

    /// 見本 1 パックだけで始める (初回体験)。
    @MainActor
    static func starter(_ pack: StarterPack, progress: SansuiProgress) -> SansuiSession {
        let all = StarterPacks.packs(for: PipelineLanguage.current.rawValue)
        return SansuiSession(
            mountains: all.map { sampleMountain($0, progress) },
            topics: SansuiQuizSource.topics(from: [pack], levels: progress.sampleLevel))
    }

    @MainActor
    static func mountains(pages: [ConceptPage], progress: SansuiProgress, limit: Int = 5) -> [SansuiMountain] {
        let own = pages.filter(SansuiQuizSource.isPlayable)
        // 子を束ねる大きなトピック (書架) は要点を持たず、子がそれぞれの山になる。
        var result = own
            .map { (page: $0, count: ($0.relatedArticles ?? []).count) }
            .sorted {
                if $0.page.isFollowing != $1.page.isFollowing { return $0.page.isFollowing }
                // 育てている途中の山を優先 (描き上がった山は枠を占有しない)
                let a = (1..<5).contains($0.page.userUnderstanding), b = (1..<5).contains($1.page.userUnderstanding)
                if a != b { return a }
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.page.id.uuidString < $1.page.id.uuidString
            }
            .prefix(limit)
            .map { SansuiMountain(id: $0.page.id.uuidString, name: $0.page.name, level: $0.page.userUnderstanding, articleCount: $0.count) }
        if own.count < 3, !progress.samplesHidden {
            result += StarterPacks.packs(for: PipelineLanguage.current.rawValue)
                .prefix(limit - result.count).map { sampleMountain($0, progress) }
        }
        return result
    }

    @MainActor
    private static func sampleMountain(_ pack: StarterPack, _ progress: SansuiProgress) -> SansuiMountain {
        SansuiMountain(id: pack.topicID, name: pack.name, level: progress.sampleLevel(pack.topicID),
                       articleCount: pack.items.count, isSample: true)
    }
}

struct SansuiPlayView: View {
    let session: SansuiSession
    /// 初回体験では「おわる」の代わりに次の案内へ進む。
    var finishKey: LocalizedStringKey = "sansui.finish"
    var allowsShare = true
    var seed: UInt64? = nil
    let onFinish: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme

    @State private var mountains: [SansuiMountain] = []
    /// 遊んでいる間の濃さ (絵から外れた山の分も覚えておく)。
    @State private var levels: [String: Int] = [:]
    @State private var questions: [QuizQuestion] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var outcome: SansuiProgress.Outcome?
    @State private var correctCount = 0
    @State private var askReview = false
    @State private var showShare = false
    @State private var previewArticle: Article?
    @State private var loaded = false
    @AccessibilityFocusState private var resultFocused: Bool

    private let progress = SansuiProgress()

    /// 「どの山の話？」は、答えるまで山の名前を伏せる (絵が答えになってしまうため)。
    private var hidesNames: Bool { question?.kind == .topic && chosen == nil }

    private var question: QuizQuestion? { index < questions.count ? questions[index] : nil }

    var body: some View {
        VStack(spacing: 0) {
            SansuiLandscape(mountains: mountains, namedIDs: hidesNames ? [] : nil)
                .frame(height: verticalSize == .compact ? 120 : (typeSize.isAccessibilitySize ? 220 : 270))
                .background(SansuiPalette.color(SansuiPalette.of(scheme).skyTop), ignoresSafeAreaEdges: .top)
                .overlay(alignment: .topTrailing) { closeButton }

            ScrollView {
                Group {
                    if let question {
                        questionView(question)
                    } else if loaded {
                        questions.isEmpty ? AnyView(emptyView) : AnyView(doneView)
                    }
                }
                .padding(DS.Spacing.xxxl)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .background(DS.Color.washiBackground)
        .onAppear {
            guard !loaded else { return }
            start(session.topics)
            #if DEBUG
            // ストア用の撮影: 正解して山が濃くなったところを見せる
            if ScreenshotDemo.isEnabled, ScreenshotDemo.screen == .quiz, let q = question { answer(q, q.correctIndex) }
            #endif
        }
        .sheet(isPresented: $showShare) { SansuiShareSheet(mountains: mountains) }
        .sheet(item: $previewArticle) { article in
            CitationPreviewSheet(article: article, onOpen: webURL(of: article).map { url in { previewArticle = nil; openURL(url) } })
                .presentationDetents([.medium, .large])
        }
    }

    private var closeButton: some View {
        Button(action: onFinish) {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(DS.Color.sumiInk)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: 44, height: 44)
                .background(.thinMaterial, in: Circle())
        }
        .padding(DS.Spacing.xl)
        .accessibilityLabel(Text("common.close"))
        .accessibilityIdentifier("sansui.close")
    }

    // MARK: 問題

    private func questionView(_ q: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            HStack {
                Text(kindKey(q.kind))
                Spacer()
                Text(verbatim: "\(index + 1) / \(questions.count)").monospacedDigit()
            }
            .font(.subheadline)
            .foregroundStyle(DS.Color.sumiMid)

            Text(q.prompt)
                .font(.title3.weight(.semibold))
                .fontDesign(.serif)
                .foregroundStyle(DS.Color.sumiInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Text(q.prompt.replacingOccurrences(of: SansuiQuiz.blank, with: " " + String(localized: "sansui.a11y.blank") + " ")))
                .accessibilityIdentifier("sansui.prompt")

            VStack(spacing: DS.Spacing.lg) {
                ForEach(q.options.indices, id: \.self) { i in optionButton(q, i) }
            }
            if let outcome { resultView(q, outcome) }
        }
        .id(q.id)
    }

    private func optionButton(_ q: QuizQuestion, _ i: Int) -> some View {
        let isAnswer = chosen != nil && i == q.correctIndex
        let isMiss = chosen == i && i != q.correctIndex
        return Button { answer(q, i) } label: {
            HStack(spacing: DS.Spacing.lg) {
                Text(q.options[i])
                    .strikethrough(isMiss)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isAnswer { Image(systemName: "checkmark").accessibilityLabel(Text("sansui.a11y.correct")) }
                if isMiss { Image(systemName: "xmark").accessibilityLabel(Text("sansui.a11y.wrong")) }
            }
            .font(.body.weight(isAnswer ? .semibold : .regular))
            .foregroundStyle(isAnswer ? DS.Color.washiCard : (isMiss ? DS.Color.sumiMid : DS.Color.sumiInk))
            .padding(.horizontal, DS.Spacing.xxl)
            .padding(.vertical, DS.Spacing.xl)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(isAnswer ? DS.Color.actionBlue : DS.Color.washiCard, in: RoundedRectangle(cornerRadius: DS.Radius.chip, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.chip, style: .continuous).stroke(DS.Color.sumiRule, lineWidth: isAnswer ? 0 : 1))
        }
        .buttonStyle(.plain)
        .allowsHitTesting(chosen == nil)
        .accessibilityIdentifier("sansui.option.\(i)")
    }

    private func resultView(_ q: QuizQuestion, _ outcome: SansuiProgress.Outcome) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            Text(resultText(q, outcome))
                .font(.body.weight(.medium))
                .foregroundStyle(DS.Color.sumiInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused($resultFocused)
                .accessibilityIdentifier("sansui.result")
            sourceView(q)
            primaryButton(index + 1 < questions.count ? "sansui.next" : "sansui.seeResult", id: "sansui.next", action: advance)
        }
        .padding(.top, DS.Spacing.sm)
    }

    @ViewBuilder
    private func sourceView(_ q: QuizQuestion) -> some View {
        if let id = q.source.articleID {
            Button {
                previewArticle = try? modelContext.fetch(FetchDescriptor<Article>(predicate: #Predicate { $0.id == id })).first
            } label: { sourceLabel(q, tint: DS.Color.actionBlue) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sansui.source")
        } else {
            sourceLabel(q, tint: DS.Color.sumiInk)   // 見本は開く先がない
        }
    }

    private func sourceLabel(_ q: QuizQuestion, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(String(format: String(localized: "ConceptPage.insight.source %@"), q.source.title))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(tint)
            if !q.source.essence.isEmpty {
                Text(q.source.essence).font(.subheadline).foregroundStyle(DS.Color.sumiMid)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func webURL(of article: Article) -> URL? {
        guard let url = URL(string: article.url), url.scheme == "https" || url.scheme == "http" else { return nil }
        return url
    }

    // MARK: 終わり

    private var doneView: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
            Text(correctCount > 0
                 ? String(format: String(localized: "sansui.done.title"), correctCount)
                 : String(localized: "sansui.done.zero"))
                .font(.title2.weight(.semibold)).fontDesign(.serif)
                .foregroundStyle(DS.Color.sumiInk)
                .accessibilityIdentifier("sansui.done")
            Text("sansui.done.body").foregroundStyle(DS.Color.sumiMid)
            primaryButton(finishKey, id: "sansui.finish", action: onFinish)
            if allowsShare {
                secondaryButton("sansui.again", id: "sansui.again") { start(currentTopics()) }
                secondaryButton("sansui.share.title", id: "sansui.share") { showShare = true }
            }
        }
        .onAppear {
            guard askReview else { return }
            askReview = false
            progress.markReviewAsked()
            requestReview()
        }
    }

    private var emptyView: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
            Text("sansui.empty").foregroundStyle(DS.Color.sumiMid)
            primaryButton(finishKey, id: "sansui.finish", action: onFinish)
        }
    }

    private func primaryButton(_ key: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(key).font(.body.weight(.semibold))
                .foregroundStyle(DS.Color.washiCard)
                .padding(.vertical, DS.Spacing.lg)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(DS.Color.sumiInk, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func secondaryButton(_ key: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(key).font(.body.weight(.medium))
                .foregroundStyle(DS.Color.sumiInk)
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay(Capsule().stroke(DS.Color.sumiRule, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: 動き

    private func start(_ topics: [QuizTopic]) {
        if !loaded {
            mountains = session.mountains
            levels = Dictionary(session.topics.map { ($0.id, $0.level) }, uniquingKeysWith: { a, _ in a })
        }
        var rng = seed.map { SeededRandom($0) } ?? SeededRandom(UInt64.random(in: .min ... .max))
        questions = SansuiQuiz.round(topics: topics, focus: Set(session.mountains.map(\.id)), using: &rng)
        // 出題するトピックの山は必ず絵に入れる (答えたのに何も変わらない、を防ぐ)
        for q in questions where !mountains.contains(where: { $0.id == q.topicID }) {
            guard let t = topics.first(where: { $0.id == q.topicID }) else { continue }
            let asked = Set(questions.map(\.topicID))
            if mountains.count >= 5, let drop = mountains.lastIndex(where: { !asked.contains($0.id) }) { mountains.remove(at: drop) }
            mountains.append(SansuiMountain(id: t.id, name: t.name, level: levels[t.id] ?? t.level, articleCount: max(t.articleIDs.count, 1), isSample: t.isSample))
        }
        index = 0; chosen = nil; outcome = nil; correctCount = 0; loaded = true
    }

    /// 遊んだ分の濃さを反映した出題元 (もう 3 問)。
    private func currentTopics() -> [QuizTopic] {
        session.topics.map { t in
            var t = t
            t.level = levels[t.id] ?? t.level
            return t
        }
    }

    private func answer(_ q: QuizQuestion, _ i: Int) {
        guard chosen == nil else { return }
        let correct = i == q.correctIndex
        let result = progress.record(question: q, correct: correct, context: modelContext)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { chosen = i; outcome = result }
        if correct { correctCount += 1 }
        if case .rose(_, let to) = result { levels[q.topicID] = to }
        if case .rose(_, let to) = result, let m = mountains.firstIndex(where: { $0.id == q.topicID }) {
            let old = mountains[m]
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.0)) {
                mountains[m] = SansuiMountain(id: old.id, name: old.name, level: to, articleCount: old.articleCount, isSample: old.isSample)
            }
        }
        if progress.shouldAskReview(after: result, topicID: q.topicID) { askReview = true }
        UINotificationFeedbackGenerator().notificationOccurred(correct ? .success : .warning)
        // 結果が画面に現れてから読み上げ位置を移す
        Task { try? await Task.sleep(for: .milliseconds(400)); resultFocused = true }
    }

    private func advance() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { index += 1; chosen = nil; outcome = nil }
    }

    private func kindKey(_ k: QuizQuestion.Kind) -> LocalizedStringKey {
        switch k {
        case .cloze: return "sansui.type.cloze"
        case .article: return "sansui.type.article"
        case .topic: return "sansui.type.topic"
        }
    }

    private func resultText(_ q: QuizQuestion, _ o: SansuiProgress.Outcome) -> String {
        switch o {
        case .rose: return String(format: String(localized: "sansui.result.rose"), q.topicName)
        case .kept: return String(format: String(localized: "sansui.result.kept"), q.topicName)
        case .maxed: return String(format: String(localized: "sansui.result.maxed"), q.topicName)
        case .missed: return String(localized: "sansui.result.missed")
        }
    }
}

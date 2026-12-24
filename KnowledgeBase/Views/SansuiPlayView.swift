//
//  SansuiPlayView.swift
//  KnowledgeBase
//
//  spec 109 — 山水 + 3 問。頭の中で答え、霧を払って確かめる。思い出せると山が濃くなり、忘れていても減らない。
//

import SwiftUI
import SwiftData
import StoreKit

/// 遊ぶための一式 (画面を開いた時点の値)。
struct SansuiSession: Identifiable {
    let id = UUID()
    var mountains: [SansuiMountain]
    let topics: [QuizTopic]
    /// 自分のトピックがこの数になるまで、見本も一緒に出す。
    private static let ownTopicsWithoutSamples = 3

    /// 自分のトピックから組み立てる。少ないうちは見本も一緒に出す。
    @MainActor
    static func make(pages: [ConceptPage], progress: SansuiProgress, maxMountains: Int = 5) -> SansuiSession {
        let samples = SansuiQuizSource.topics(
            from: StarterPacks.packs(for: PipelineLanguage.current.rawValue), levels: progress.sampleLevel)
        let own = SansuiQuizSource.topics(from: pages)
        // 絵に見本の山が出ている間は、見本からも出題する。
        let showSamples = own.count < ownTopicsWithoutSamples && !progress.samplesHidden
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
        if own.count < ownTopicsWithoutSamples, !progress.samplesHidden {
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
    @State private var questions: [QuizItem] = []
    /// 用意できた問い。AI で作る分は遊びながら順に入る。
    @State private var faces: [UUID: QuizFace] = [:]
    @State private var index = 0
    @State private var revealed = false
    @State private var outcome: SansuiProgress.Outcome?
    @State private var correctCount = 0
    @State private var askReview = false
    @State private var showShare = false
    @State private var previewArticle: Article?
    @State private var loaded = false
    @State private var revealedAt = Date.distantPast
    @State private var deadline = Date.distantPast
    @AccessibilityFocusState private var promptFocused: Bool
    @AccessibilityFocusState private var answerFocused: Bool
    @AccessibilityFocusState private var resultFocused: Bool

    private let progress = SansuiProgress()

    private let maker = QuizFaceMaker.shared
    /// AI の問いを待つ上限 (3 問の合計)。過ぎたら「この続きは？」に切り替える。
    private static let patience: TimeInterval = 5

    private var question: QuizItem? { index < questions.count ? questions[index] : nil }

    var body: some View {
        VStack(spacing: 0) {
            SansuiLandscape(mountains: mountains)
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
        }
        .task(id: question?.id) { await settle() }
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

    private func questionView(_ q: QuizItem) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            HStack {
                Text(faces[q.id]?.style == .complete ? "sansui.complete.label" : "sansui.ask.label")
                Spacer()
                Text(verbatim: "\(index + 1) / \(questions.count)").monospacedDigit()
            }
            .font(.subheadline)
            .foregroundStyle(DS.Color.sumiMid)

            if let face = faces[q.id] {
                Text(face.question)
                    .font(.title3.weight(.semibold))
                    .fontDesign(.serif)
                    .foregroundStyle(DS.Color.sumiInk)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityFocused($promptFocused)
                    .accessibilityIdentifier("sansui.prompt")
                    .task { try? await Task.sleep(for: .milliseconds(400)); promptFocused = true }
                answerCard(q, face)
                if let outcome {
                    resultView(q, outcome)
                } else if revealed {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: DS.Spacing.lg)) : AnyLayout(HStackLayout(spacing: DS.Spacing.lg))
                    layout {
                        secondaryButton("sansui.notYet", id: "sansui.notYet") { record(q, recalled: false) }
                        primaryButton("sansui.recalled", id: "sansui.recalled") { record(q, recalled: true) }
                    }
                } else {
                    secondaryButton("sansui.reveal", id: "sansui.reveal", action: reveal)
                }
            } else {
                HStack(spacing: DS.Spacing.lg) {
                    ProgressView()
                    Text("sansui.thinking").foregroundStyle(DS.Color.sumiMid)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
                .accessibilityElement(children: .combine)
            }
        }
        .id(q.id)
    }

    /// 答え・もとの要点・出典。霧が晴れるまでは見えず、読み上げもされない。
    private func answerCard(_ q: QuizItem, _ face: QuizFace) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            Text(face.answer)
                .font(face.answer == q.insight.text ? .body.weight(.semibold) : .title3.weight(.semibold))
                .foregroundStyle(face.answer == q.insight.text ? DS.Color.sumiInk : DS.Color.actionBlue)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused($answerFocused)
                .accessibilityIdentifier("sansui.answer")
            if face.answer != q.insight.text {
                Text(q.insight.text)
                    .foregroundStyle(DS.Color.sumiInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            sourceView(q)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .padding(DS.Spacing.xxl)
        .background(DS.Color.washiCard)
        .accessibilityHidden(!revealed)
        .overlay {
            if !revealed { MistCover(onClear: reveal).transition(.opacity) }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous).stroke(DS.Color.sumiRule, lineWidth: 1))
    }

    private func resultView(_ q: QuizItem, _ outcome: SansuiProgress.Outcome) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xl) {
            Text(resultText(q, outcome))
                .font(.body.weight(.medium))
                .foregroundStyle(DS.Color.sumiInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused($resultFocused)
                .accessibilityIdentifier("sansui.result")
            primaryButton(index + 1 < questions.count ? "sansui.next" : "sansui.seeResult", id: "sansui.next", action: advance)
        }
    }

    @ViewBuilder
    private func sourceView(_ q: QuizItem) -> some View {
        if let id = q.insight.source.articleID {
            Button {
                previewArticle = try? modelContext.fetch(FetchDescriptor<Article>(predicate: #Predicate { $0.id == id })).first
            } label: { sourceLabel(q, tint: DS.Color.actionBlue) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sansui.source")
        } else {
            sourceLabel(q, tint: DS.Color.sumiInk)   // 見本は開く先がない
        }
    }

    private func sourceLabel(_ q: QuizItem, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(String(format: String(localized: "ConceptPage.insight.source %@"), q.insight.source.title))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(tint)
            if q.insight.source.articleID == nil, !q.insight.source.essence.isEmpty {
                Text(q.insight.source.essence).font(.subheadline).foregroundStyle(DS.Color.sumiMid)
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
                .padding(.vertical, DS.Spacing.lg)
                .frame(maxWidth: .infinity, minHeight: 52)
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
        // ホームから遊ぶときは自分の全トピックがそろっている (初回体験は見本 1 つだけなので片づけない)
        if allowsShare { maker.keepOnly(topics.flatMap(\.insights)) }
        var rng = seed.map { SeededRandom($0) } ?? SeededRandom(UInt64.random(in: .min ... .max))
        questions = SansuiQuiz.round(topics: topics, focus: Set(session.mountains.map(\.id)),
                                     isReady: { maker.ready($0) != nil }, using: &rng)
        faces = [:]
        for q in questions { faces[q.id] = maker.ready(q.insight) ?? (maker.canMake(q.insight) ? nil : SansuiQuiz.completionFace(q.insight.text)) }
        // 出題するトピックの山は必ず絵に入れる (答えたのに何も変わらない、を防ぐ)
        for q in questions where !mountains.contains(where: { $0.id == q.topicID }) {
            guard let t = topics.first(where: { $0.id == q.topicID }) else { continue }
            let asked = Set(questions.map(\.topicID))
            if mountains.count >= 5, let drop = mountains.lastIndex(where: { !asked.contains($0.id) }) { mountains.remove(at: drop) }
            mountains.append(SansuiMountain(id: t.id, name: t.name, level: levels[t.id] ?? t.level, articleCount: t.articleCount, isSample: t.isSample))
        }
        index = 0; revealed = false; outcome = nil; correctCount = 0; loaded = true
        deadline = .now.addingTimeInterval(Self.patience)
        prepare()
    }

    /// 遊んだ分の濃さを反映した出題元 (もう 3 問)。
    private func currentTopics() -> [QuizTopic] {
        session.topics.map { t in
            var t = t
            t.level = levels[t.id] ?? t.level
            return t
        }
    }

    /// まだない問いを順に作る。閉じても最後まで作り、次に遊ぶときのために覚えておく (最大 3 回)。
    private func prepare() {
        let pending = questions.filter { faces[$0.id] == nil }
        guard !pending.isEmpty else { return }
        Task {
            for q in pending {
                let made = await maker.make(q)
                // もう見せている問いは差し替えない
                if faces[q.id] == nil { faces[q.id] = made ?? SansuiQuiz.completionFace(q.insight.text) }
            }
        }
    }

    /// 待つのは 1 回の遊びで合計 5 秒まで。できていなければ AI なしの問いで進める。
    private func settle() async {
        guard let q = question, faces[q.id] == nil else { return }
        try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
        guard !Task.isCancelled, faces[q.id] == nil else { return }
        faces[q.id] = SansuiQuiz.completionFace(q.insight.text)
    }

    private func reveal() {
        guard !revealed else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45)) { revealed = true }
        revealedAt = .now
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        Task { try? await Task.sleep(for: .milliseconds(500)); answerFocused = true }
    }

    private func record(_ q: QuizItem, recalled: Bool) {
        // 「答えを見る」の二度押しで記録しない (同じ位置にボタンが出る)
        guard outcome == nil, Date.now.timeIntervalSince(revealedAt) > 0.6 else { return }
        let result = progress.record(question: q, recalled: recalled, context: modelContext)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { outcome = result }
        if recalled { correctCount += 1 }
        if case .rose(_, let to) = result { levels[q.topicID] = to }
        if case .rose(_, let to) = result, let m = mountains.firstIndex(where: { $0.id == q.topicID }) {
            let old = mountains[m]
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.0)) {
                mountains[m] = SansuiMountain(id: old.id, name: old.name, level: to, articleCount: old.articleCount, isSample: old.isSample)
            }
        }
        if progress.shouldAskReview(after: result, topicID: q.topicID) { askReview = true }
        if recalled { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        // 結果が画面に現れてから読み上げ位置を移す
        Task { try? await Task.sleep(for: .milliseconds(400)); resultFocused = true }
    }

    private func advance() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { index += 1; revealed = false; outcome = nil }
    }

    private func resultText(_ q: QuizItem, _ o: SansuiProgress.Outcome) -> String {
        switch o {
        case .rose: return String(format: String(localized: "sansui.result.rose"), q.topicName)
        case .kept: return String(format: String(localized: "sansui.result.kept"), q.topicName)
        case .maxed: return String(format: String(localized: "sansui.result.maxed"), q.topicName)
        case .missed: return String(localized: "sansui.result.missed")
        }
    }
}

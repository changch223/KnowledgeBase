//
//  SansuiCard.swift
//  KnowledgeBase
//
//  spec 109 — ナレッジ画面の一番上に置く「わたしの山水」。
//

import SwiftUI

struct SansuiCard: View {
    let pages: [ConceptPage]
    /// 上に出す画面。出すのは `sansuiPresentation` (スクロールの外)。
    @Binding var session: SansuiSession?
    @Binding var shared: SansuiSharedPicture?
    @State private var mountains: [SansuiMountain] = []
    private let progress = SansuiProgress()

    private var onlySamples: Bool { mountains.allSatisfy(\.isSample) }
    /// 表示に効く値だけを見張る (濃さ・記事数・要点の有無・固定)。
    private var signature: [String] {
        pages.map { "\($0.id)\($0.userUnderstanding)\($0.crossSourceInsights.count)\($0.isFollowing)\(($0.relatedArticles ?? []).count)\($0.synthesizedWithoutAI)\($0.updatedAt.timeIntervalSince1970)" }
    }

    var body: some View {
        VStack(spacing: 0) {
            if !mountains.isEmpty { card }
        }
        .task(id: signature) { reload() }
        // 遊び終えたら、濃くなった山を反映する。
        .onChange(of: session == nil) { _, closed in if closed { reload() } }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            SansuiLandscape(mountains: mountains)
                .frame(height: 200)
                .contentShape(Rectangle())
                .onTapGesture(perform: play)

            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text("sansui.card.title")
                            .font(.title3.weight(.semibold)).fontDesign(.serif)
                            .foregroundStyle(DS.Color.sumiInk)
                        Text(onlySamples ? "sansui.card.sample" : "sansui.card.subtitle")
                            .font(.subheadline)
                            .foregroundStyle(DS.Color.sumiMid)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: DS.Spacing.lg)
                    menu
                }
                Button(action: play) {
                    Text("sansui.card.play")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(DS.Color.washiCard)
                        .padding(.vertical, DS.Spacing.lg)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(DS.Color.sumiInk, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sansui.card.play")
            }
            .padding(DS.Spacing.xxl)
        }
        .background(DS.Color.washiCard)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous).stroke(DS.Color.sumiRule, lineWidth: 0.5))
        .padding(.horizontal, DS.Spacing.xxl)
    }

    private var menu: some View {
        Menu {
            Button { shared = SansuiSharedPicture(mountains: mountains) } label: { Label("sansui.share.title", systemImage: "square.and.arrow.up") }
            if mountains.contains(where: \.isSample) {
                Button { progress.samplesHidden = true; reload() } label: { Label("sansui.menu.removeSample", systemImage: "eye.slash") }
            }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(DS.Color.sumiInk)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("sansui.menu.label"))
        .accessibilityIdentifier("sansui.card.menu")
    }

    private func reload() {
        mountains = SansuiSession.mountains(pages: pages, progress: progress)
        #if DEBUG
        if ScreenshotDemo.isEnabled, ScreenshotDemo.screen == .quiz, session == nil { play() }
        #endif
    }

    private func play() { session = SansuiSession.make(pages: pages, progress: progress) }
}

/// 共有する絵の中身 (メニューを押した時点の値)。
struct SansuiSharedPicture: Identifiable {
    let id = UUID()
    let mountains: [SansuiMountain]
}

extension View {
    /// クイズと共有の画面を出す。必ず NavigationStack の外側に付けること。
    /// iOS 26.4 では、タブの中のスクロールの中から出した画面に、さらに別の画面 (絵の共有・出典) を重ねると、
    /// 下の画面が作り直される。クイズが 1 問目に戻り、重ねた画面も閉じてしまう。
    func sansuiPresentation(session: Binding<SansuiSession?>, shared: Binding<SansuiSharedPicture?>) -> some View {
        fullScreenCover(item: session) { s in
            SansuiPlayView(session: s, seed: sansuiDemoSeed) { session.wrappedValue = nil }
        }
        .sheet(item: shared) { SansuiShareSheet(mountains: $0.mountains) }
    }
}

private var sansuiDemoSeed: UInt64? {
    #if DEBUG
    if ScreenshotDemo.isEnabled { return ScreenshotDemo.quizSeed }
    #endif
    return nil
}

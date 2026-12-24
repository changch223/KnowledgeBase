//
//  OnboardingView.swift
//  KnowledgeBase
//
//  spec 049 → spec 109 — 初回起動。説明を読ませる代わりに、見本で 3 問遊んでもらう。
//    1. 気になるものを 1 つ選ぶ → 2. 3 問遊ぶ (山が濃くなる) → 3. 自分の記事を保存する案内
//  見本は AI を使わないので、Apple Intelligence 非対応の端末でも最後まで遊べる。
//  完了後 UserDefaults `iKnow_onboarding_v1_done` を true (key は既存ユーザー互換のため不変)。
//

import SwiftUI

struct OnboardingView: View {
    @Binding var isPresented: Bool

    private enum Step { case pick, play, save }
    @State private var step: Step = .pick
    @State private var session: SansuiSession?
    private let progress = SansuiProgress()
    private let packs = StarterPacks.packs(for: PipelineLanguage.current.rawValue)

    var body: some View {
        Group {
            switch step {
            case .pick: pickPage
            case .play:
                if let session {
                    SansuiPlayView(session: session, finishKey: "onboarding.next", allowsShare: false) { step = .save }
                }
            case .save: savePage
            }
        }
        .background(DS.Color.washiBackground)
    }

    private var pickPage: some View {
        page(title: "onboarding.pick.title", message: "onboarding.pick.body") {
            ForEach(packs) { pack in
                Button {
                    session = .starter(pack, progress: progress)
                    step = .play
                } label: {
                    HStack(spacing: DS.Spacing.xl) {
                        Image(systemName: pack.symbolName).frame(width: 28)
                        Text(pack.name).font(.title3.weight(.semibold)).fontDesign(.serif)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DS.Color.sumiLight)
                    }
                    .foregroundStyle(DS.Color.sumiInk)
                    .padding(.horizontal, DS.Spacing.xxxl)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .dsCardBackground()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("onboarding.pack.\(pack.id)")
            }
            Button("onboarding.skip", action: finish)
                .foregroundStyle(DS.Color.sumiMid)
                .frame(maxWidth: .infinity, minHeight: 48)
                .accessibilityIdentifier("onboarding.skip")
        }
    }

    private var savePage: some View {
        page(title: "onboarding.save.title", message: "onboarding.save.body") {
            row("square.and.arrow.up", "firstSave.share")
            row("plus.circle", "firstSave.plus")
            Button(action: finish) {
                Text("onboarding.start")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(DS.Color.washiCard)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(DS.Color.sumiInk, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, DS.Spacing.xl)
            .accessibilityIdentifier("onboarding.start")
        }
    }

    private func row(_ icon: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xl) {
            Image(systemName: icon).frame(width: 28)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(DS.Color.sumiInk)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func page<Content: View>(
        title: LocalizedStringKey, message: LocalizedStringKey, @ViewBuilder content: () -> Content
    ) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
                SansuiLandscape(mountains: SansuiSession.mountains(pages: [], progress: progress), namedIDs: [], moonY: 0.36)
                    .frame(height: 260)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
                    Text(title)
                        .font(.largeTitle.weight(.semibold)).fontDesign(.serif)
                        .foregroundStyle(DS.Color.sumiInk)
                        .accessibilityAddTraits(.isHeader)
                    Text(message).foregroundStyle(DS.Color.sumiMid)
                    content()
                }
                .padding(.horizontal, DS.Spacing.section)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, DS.Spacing.section)
        }
        .ignoresSafeArea(edges: .top)
    }

    private func finish() {
        OnboardingFlagStore.shared.markCompleted()
        withAnimation { isPresented = false }
    }
}

// MARK: - OnboardingFlagStore

/// spec 049: onboarding 完了 flag を UserDefaults に永続化。
@MainActor
final class OnboardingFlagStore {
    static let shared = OnboardingFlagStore()
    private let key = "iKnow_onboarding_v1_done"
    private let defaults = UserDefaults.standard

    private init() {}

    var hasCompleted: Bool {
        defaults.bool(forKey: key)
    }

    func markCompleted() {
        defaults.set(true, forKey: key)
    }

    /// テスト / debug 用 reset。
    func reset() {
        defaults.removeObject(forKey: key)
    }
}

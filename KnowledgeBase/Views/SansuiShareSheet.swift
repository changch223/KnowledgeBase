//
//  SansuiShareSheet.swift
//  KnowledgeBase
//
//  spec 109 — 山水を 1 枚の画像にして共有する。
//  関心事 (健康・お金など) がうっかり伝わらないよう、トピック名は初期状態では入れない。
//

import SwiftUI

struct SansuiShareSheet: View {
    let mountains: [SansuiMountain]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @State private var named: Set<String> = []
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SansuiPoster(mountains: mountains, named: named)
                        .frame(width: 300, height: 400)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Spacing.xl)
                        .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(mountains) { m in
                        Toggle(m.name, isOn: Binding(
                            get: { named.contains(m.id) },
                            set: { if $0 { named.insert(m.id) } else { named.remove(m.id) } }))
                    }
                } header: {
                    Text("sansui.share.names")
                } footer: {
                    Text("sansui.share.note")
                }
            }
            .scrollContentBackground(.hidden)
            .background(DS.Color.washiBackground)
            .navigationTitle("sansui.share.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("common.close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if let image {
                        ShareLink(item: Image(uiImage: image), message: Text(verbatim: AppStoreLink.page.absoluteString), preview: SharePreview(Text("sansui.card.title"), image: Image(uiImage: image)))
                            .accessibilityIdentifier("sansui.share.send")
                    }
                }
            }
        }
        .task(id: named) { image = Self.render(mountains: mountains, named: named) }
    }

    static func render(mountains: [SansuiMountain], named: Set<String>) -> UIImage? {
        let renderer = ImageRenderer(content: SansuiPoster(mountains: mountains, named: named).frame(width: 300, height: 400))
        renderer.scale = 4   // 1200 × 1600
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

/// 共有する絵。端末の表示設定に関わらず、いつも昼の絵にする。
struct SansuiPoster: View {
    let mountains: [SansuiMountain]
    let named: Set<String>

    var body: some View {
        VStack(spacing: 0) {
            SansuiLandscape(mountains: mountains, namedIDs: named)
                .overlay(alignment: .topLeading) {
                    Text("sansui.card.title")
                        .font(.system(size: 24, weight: .semibold, design: .serif))
                        .padding(22)
                }
            HStack(spacing: 14) {
                if let code = AppStoreLink.qrCode {
                    Image(uiImage: code)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 66, height: 66)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("sansui.share.caption").font(.system(size: 13, weight: .semibold))
                    Text("sansui.share.scan").font(.system(size: 11))
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .foregroundStyle(Color(red: 26/255, green: 24/255, blue: 21/255))
        .background(Color(red: 247/255, green: 245/255, blue: 240/255))
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
    }
}

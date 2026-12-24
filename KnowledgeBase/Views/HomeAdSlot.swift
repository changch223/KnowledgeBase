//
//  HomeAdSlot.swift
//  KnowledgeBase
//
//  spec 111 — ホームの広告枠。広告が届くまで (届かなければずっと) 高さ 0。
//

import SwiftUI
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

struct HomeAdSlot: View {
    /// 直前のカードとの間隔。広告が無いときに余白だけ残さないよう、枠の内側に持つ。
    let topSpacing: CGFloat
    @State private var ads = AdsManager.shared
    @State private var width: CGFloat = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if ads.isEnabled {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 0)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
                        width = newWidth
                        Task { await ads.loadHomeBanner(width: newWidth) }
                    }
                    // 許可の確認や広告が途中で終わっていたら、前面に戻ったときにやり直す (読み込み済みなら何もしない)。
                    .onChange(of: scenePhase) { _, phase in
                        guard phase == .active else { return }
                        Task { await ads.loadHomeBanner(width: width) }
                    }
                #if canImport(GoogleMobileAds)
                if ads.homeBannerHeight > 0, let banner = ads.homeBanner {
                    Text("ads.label")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, topSpacing)
                    BannerContainer(banner: banner)
                        .frame(maxWidth: .infinity)
                        .frame(height: ads.homeBannerHeight)
                        .accessibilityIdentifier("ads.home")
                }
                #endif
            }
            .padding(.horizontal, DS.Spacing.xxl)
        }
    }
}

#if canImport(GoogleMobileAds)
/// AdsManager が持つ 1 つの BannerView を載せるだけ (スクロールで作り直して広告を読み直さない)。
private struct BannerContainer: UIViewRepresentable {
    let banner: BannerView

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        attach(to: view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        if banner.superview !== view { attach(to: view) }
    }

    private func attach(to view: UIView) {
        banner.removeFromSuperview()
        banner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(banner)
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            banner.topAnchor.constraint(equalTo: view.topAnchor),
        ])
    }
}
#endif

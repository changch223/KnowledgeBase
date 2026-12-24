//
//  AdsManager.swift
//  KnowledgeBase
//
//  spec 111 — AdMob バナーの管理。ホームの 1 枠だけ。
//
//  守ること:
//  - 記事・URL・タグ・トピック・質問は、広告の要求に一切渡さない (request に keywords / contentURL を付けない)。
//  - パーソナライズしない。追跡の許可 (ATT) も求めない。広告用の独自 ID と位置情報の収集は切る。
//  - 同意が必要な地域では、同意の確認 (UMP) が済むまで SDK を起動しない。
//

import Foundation
import Observation
import SwiftUI
import os
#if canImport(GoogleMobileAds)
import GoogleMobileAds
import UserMessagingPlatform
import UIKit
#endif

@MainActor
@Observable
final class AdsManager: NSObject {
    static let shared = AdsManager()

    /// 広告が届いて表示できる高さ (0 = 何も表示しない)。
    private(set) var homeBannerHeight: CGFloat = 0
    /// 同意内容を変更する入口を設定に出す必要があるか。
    private(set) var needsPrivacyOptions = false

    /// 一覧の流れを大きく崩さない上限。
    static let maxBannerHeight: CGFloat = 120

    @ObservationIgnored private let configuration = AdConfiguration.fromBundle()
    @ObservationIgnored private let logger = Logger(subsystem: "app.KnowledgeTree", category: "ads")

    var isEnabled: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return false }
        if ScreenshotDemo.isEnabled { return UserDefaults.standard.bool(forKey: "showTestAds") }
        return configuration.canServe(isDebugBuild: true)
        #else
        return configuration.canServe(isDebugBuild: false)
        #endif
    }

    #if canImport(GoogleMobileAds)
    @ObservationIgnored private(set) var homeBanner: BannerView?
    @ObservationIgnored private var loadedWidth: CGFloat = 0
    @ObservationIgnored private var nextAttemptAt = Date.distantPast
    /// 広告が無い・同意を確認できないとき、枠が画面に入り直すたびに要求しないための間隔。
    private static let retryInterval: TimeInterval = 60
    @ObservationIgnored private var preparation: Task<Bool, Never>?

    /// 枠が画面に入ったときに呼ぶ。同じ幅なら読み直さない (スクロールで何度も呼ばれるため)。
    func loadHomeBanner(width: CGFloat) async {
        guard isEnabled, width >= 200, abs(width - loadedWidth) > 1, Date() >= nextAttemptAt else { return }
        guard await prepare() else {
            nextAttemptAt = Date().addingTimeInterval(Self.retryInterval)
            return
        }
        guard abs(width - loadedWidth) > 1, let root = Self.rootViewController else { return }
        loadedWidth = width

        let banner = homeBanner ?? BannerView()
        banner.adUnitID = configuration.homeBannerID
        banner.adSize = inlineAdaptiveBanner(width: width, maxHeight: Self.maxBannerHeight)
        banner.rootViewController = root
        banner.delegate = self
        homeBanner = banner
        banner.load(Self.makeRequest())
    }

    /// 広告の要求。利用者の内容は何も載せない。
    static func makeRequest() -> Request {
        let request = Request()
        let extras = Extras()
        extras.additionalParameters = ["npa": "1"]
        request.register(extras)
        return request
    }

    /// 設定を開いたときに呼ぶ。広告枠をまだ見ていなくても、同意を変える入口を出せるようにする
    /// (同意の状態は起動ごとに問い合わせが必要)。ここではフォームも広告も出さない。
    func refreshPrivacyOptions() async {
        guard isEnabled else { return }
        try? await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
        needsPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    func presentPrivacyOptions() async {
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: nil)
        } catch {
            logger.error("privacy options failed: \(error.localizedDescription, privacy: .public)")
        }
        needsPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    /// 同意の確認 → SDK 起動。成功するまでは次の表示機会にやり直す。
    private func prepare() async -> Bool {
        if let preparation { return await preparation.value }
        let task = Task { await self.gatherConsentAndStart() }
        preparation = task
        let ready = await task.value
        if !ready { preparation = nil }
        return ready
    }

    private func gatherConsentAndStart() async -> Bool {
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            // 通信できない等。前回までに得た同意の範囲で canRequestAds が決まる。
            logger.notice("consent update failed: \(error.localizedDescription, privacy: .public)")
        }
        needsPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        guard ConsentInformation.shared.canRequestAds else { return false }

        let request = MobileAds.shared.requestConfiguration
        request.maxAdContentRating = .general
        request.publisherPrivacyPersonalizationState = .disabled
        request.setPublisherFirstPartyIDEnabled(false)
        request.coarseLocationCollectionEnabled = false
        MobileAds.shared.isApplicationMuted = true
        await MobileAds.shared.start()
        return true
    }

    private static var rootViewController: UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .keyWindow?.rootViewController
    }
    #else
    func loadHomeBanner(width: CGFloat) async {}
    func presentPrivacyOptions() async {}
    func refreshPrivacyOptions() async {}
    #endif
}

#if canImport(GoogleMobileAds)
extension AdsManager: BannerViewDelegate {
    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        homeBannerHeight = bannerView.adSize.size.height
        logger.notice("banner loaded height=\(bannerView.adSize.size.height)")
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        // 表示中の広告の自動更新だけが失敗したときは、今の広告を残す (一覧を跳ねさせない)。
        if homeBannerHeight == 0 {
            loadedWidth = 0
            nextAttemptAt = Date().addingTimeInterval(Self.retryInterval)
        }
        logger.notice("banner not available: \(error.localizedDescription, privacy: .public)")
    }
}
#endif

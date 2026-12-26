//
//  AdsManager.swift
//  KnowledgeBase
//
//  spec 111 — AdMob バナーの管理。ホームの 1 枠だけ。
//
//  守ること:
//  - 記事・URL・タグ・トピック・質問は、広告の要求に一切渡さない (request に keywords / contentURL を付けない)。
//  - 追跡の許可 (ATT) を求め、許可されたときだけ興味に合わせた広告を要求する。広告用の独自 ID と位置情報の収集は常に切る。
//  - 同意が必要な地域での同意 (UMP) → 追跡の許可 (ATT) → SDK の起動、の順。どちらも済むまで SDK を起動しない。
//

import Foundation
import Observation
import SwiftUI
import os
#if canImport(GoogleMobileAds)
import GoogleMobileAds
import UserMessagingPlatform
import AppTrackingTransparency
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
        banner.load(Self.makeRequest(trackingAllowed: Self.isTrackingAllowed))
    }

    /// 広告の要求。利用者の内容は何も載せない。
    static func makeRequest(trackingAllowed: Bool) -> Request {
        let request = Request()
        guard !trackingAllowed else { return request }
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

    static var isTrackingAllowed: Bool {
        ATTrackingManager.trackingAuthorizationStatus == .authorized
    }

    /// 追跡の許可を 1 回だけ求める (回答済みなら画面は出ない)。画面テストでは出さない。
    /// 戻り値 false = まだ答えていない (前面でないと、画面を出さずに未回答で返ることがある)。
    private func requestTrackingPermission() async -> Bool {
        #if DEBUG
        if ScreenshotDemo.isEnabled, !UserDefaults.standard.bool(forKey: "askTracking") { return true }
        #endif
        let wasPending = ATTrackingManager.trackingAuthorizationStatus == .notDetermined
        let answered = await ATTrackingManager.requestTrackingAuthorization() != .notDetermined
        // spec 112: 同じ日に評価のお願いを重ねない。
        if wasPending, answered { ReviewPrompt.shared.noteTrackingAsked() }
        return answered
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
        guard await gatherConsent() else { return false }
        // 未回答のままなら SDK を起動せず、次の表示機会に聞き直す。
        guard await requestTrackingPermission() else { return false }

        let request = MobileAds.shared.requestConfiguration
        request.maxAdContentRating = .general
        request.publisherPrivacyPersonalizationState = Self.isTrackingAllowed ? .default : .disabled
        request.setPublisherFirstPartyIDEnabled(false)
        request.coarseLocationCollectionEnabled = false
        MobileAds.shared.isApplicationMuted = true
        await MobileAds.shared.start()
        return true
    }

    /// 同意が必要な地域では確認画面を出し、広告を要求してよいかを返す。
    private func gatherConsent() async -> Bool {
        #if DEBUG
        // テスト用アプリ ID には Google の見本メッセージが付いてくる。撮影・画面テストでは同意の確認ごと省く。
        if ScreenshotDemo.isEnabled { return true }
        #endif
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            // 通信できない等。前回までに得た同意の範囲で canRequestAds が決まる。
            logger.notice("consent update failed: \(error.localizedDescription, privacy: .public)")
        }
        needsPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        return ConsentInformation.shared.canRequestAds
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

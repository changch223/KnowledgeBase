//
//  AdConfigurationTests.swift
//  KnowledgeBaseTests
//
//  spec 111 — 配信版にテスト広告を出さない / 広告の要求に利用者の内容を載せない / 出す場所。
//

import Testing
import Foundation
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif
@testable import KnowledgeBase

@MainActor
struct AdConfigurationTests {
    private let test = AdConfiguration(
        appID: "ca-app-pub-3940256099942544~1458002511", homeBannerID: "ca-app-pub-3940256099942544/2435281174"
    )
    private let real = AdConfiguration(
        appID: "ca-app-pub-1234567890123456~1234567890", homeBannerID: "ca-app-pub-1234567890123456/1234567890"
    )

    @Test func testIDsNeverServeInRelease() {
        #expect(test.canServe(isDebugBuild: true))
        #expect(!test.canServe(isDebugBuild: false))
        #expect(real.canServe(isDebugBuild: false))
        // 片方だけ本番に替え忘れた場合も出さない
        #expect(!AdConfiguration(appID: real.appID, homeBannerID: test.homeBannerID).canServe(isDebugBuild: false))
    }

    @Test func malformedIDsNeverServe() {
        #expect(!AdConfiguration(appID: "", homeBannerID: "").canServe(isDebugBuild: true))
        // アプリ ID と広告枠 ID の取り違え
        #expect(!AdConfiguration(appID: real.homeBannerID, homeBannerID: real.appID).canServe(isDebugBuild: false))
    }

    @Test func bundleHasWellFormedIDs() {
        #expect(AdConfiguration.fromBundle().isWellFormed)
    }

    @Test func slotAppearsOnceAndNotForNewUsers() {
        #expect(!AdConfiguration.showsHomeSlot(afterTopicAt: 1, topicCount: 2))
        let shown = (0..<20).filter { AdConfiguration.showsHomeSlot(afterTopicAt: $0, topicCount: 20) }
        #expect(shown == [2])
    }

    @Test func disabledWhileTesting() {
        #expect(!AdsManager.shared.isEnabled)
    }

    #if canImport(GoogleMobileAds)
    @Test func requestCarriesNoUserContent() {
        let request = AdsManager.makeRequest()
        #expect(request.contentURL == nil)
        #expect((request.keywords ?? []).isEmpty)
        let extras = request.adNetworkExtras(for: Extras.self) as? Extras
        #expect(extras?.additionalParameters?.count == 1)
        #expect(extras?.additionalParameters?["npa"] as? String == "1")
    }
    #endif
}

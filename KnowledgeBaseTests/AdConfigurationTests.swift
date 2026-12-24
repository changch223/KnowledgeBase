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
        func slots(_ count: Int) -> [Int] {
            (0..<max(count, 1)).filter { AdConfiguration.showsHomeSlot(afterTopicAt: $0, topicCount: count) }
        }
        #expect(slots(0).isEmpty)
        #expect(slots(1) == [0])
        #expect(slots(2) == [1])
        #expect(slots(3) == [2])
        #expect(slots(20) == [2])
    }

    @Test func disabledWhileTesting() {
        #expect(!AdsManager.shared.isEnabled)
    }

    #if canImport(GoogleMobileAds)
    @Test func requestCarriesNoUserContent() {
        for allowed in [true, false] {
            let request = AdsManager.makeRequest(trackingAllowed: allowed)
            #expect(request.contentURL == nil)
            #expect((request.keywords ?? []).isEmpty)
        }
        #expect(AdsManager.makeRequest(trackingAllowed: true).adNetworkExtras(for: Extras.self) == nil)
        let extras = AdsManager.makeRequest(trackingAllowed: false).adNetworkExtras(for: Extras.self) as? Extras
        #expect(extras?.additionalParameters?.count == 1)
        #expect(extras?.additionalParameters?["npa"] as? String == "1")
    }
    #endif
}

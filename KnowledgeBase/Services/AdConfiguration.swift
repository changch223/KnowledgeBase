//
//  AdConfiguration.swift
//  KnowledgeBase
//
//  spec 111 — 広告 (AdMob) の ID と、出してよいかの判断。SDK に依存しない純粋な値型 (テスト可)。
//

import Foundation

struct AdConfiguration: Equatable, Sendable {
    let appID: String
    let homeBannerID: String

    /// Google が公開しているテスト用の発行元 ID。
    static let testPublisher = "ca-app-pub-3940256099942544"

    var usesTestIDs: Bool {
        appID.hasPrefix(Self.testPublisher) || homeBannerID.hasPrefix(Self.testPublisher)
    }

    var isWellFormed: Bool {
        appID.wholeMatch(of: /ca-app-pub-[0-9]{16}~[0-9]{10}/) != nil
            && homeBannerID.wholeMatch(of: /ca-app-pub-[0-9]{16}\/[0-9]{10}/) != nil
    }

    /// 配信版にテスト広告を出さない。本番 ID が入るまでは、配信版では SDK も起動しない。
    func canServe(isDebugBuild: Bool) -> Bool {
        isWellFormed && (isDebugBuild || !usesTestIDs)
    }

    /// ID は Info.plist 経由でビルド設定 (ADMOB_APP_ID / ADMOB_HOME_BANNER_ID) から入る。
    static func fromBundle(_ bundle: Bundle = .main) -> AdConfiguration {
        func value(_ key: String) -> String { bundle.object(forInfoDictionaryKey: key) as? String ?? "" }
        return AdConfiguration(appID: value("GADApplicationIdentifier"), homeBannerID: value("AdMobHomeBannerID"))
    }

    /// 3 つ目のトピックの後ろ (足りなければ最後のトピックの後ろ) に 1 枠だけ出す。
    /// トピックがまだ無い、初めて使う人には出さない。
    static let homeSlotAfterTopicCount = 3

    static func showsHomeSlot(afterTopicAt index: Int, topicCount: Int) -> Bool {
        topicCount > 0 && index == min(topicCount, homeSlotAfterTopicCount) - 1
    }
}

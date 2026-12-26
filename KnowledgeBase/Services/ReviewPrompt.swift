//
//  ReviewPrompt.swift
//  KnowledgeBase
//
//  spec 112 — App Store の評価をお願いしてよいかの判定と記録を 1 か所にまとめる。
//
//  守ること (App Review Guidelines 3 / 3.2.2(x) / 5.6.1 / 5.6.3):
//  - お願いは iPhone 標準の画面だけ。独自の「満足ですか？」で人を振り分けない。
//  - 特典を付けない。評価しないと使えない機能を作らない。
//  - ボタンの操作からは呼ばない (画面が出ないことがあるため)。設定の行は App Store のページを開く。
//

import Foundation
import SwiftData
import SwiftUI
import StoreKit
import UIKit
#if canImport(GoogleMobileAds)
import AppTrackingTransparency
#endif

@MainActor
final class ReviewPrompt {
    static let shared = ReviewPrompt()

    /// 記事数以外の条件をまとめたもの (純粋な値。テストで直接作る)。
    struct Facts: Equatable {
        var activeDays: Int
        var lastAskedAt: Date?
        var lastAskedVersion: String?
        /// この時刻までは静かにしておく (失敗や利用制限の直後)。
        var quietUntil: Date?
        var trackingAskedAt: Date?
    }

    nonisolated static let minimumDays = 3
    nonisolated static let minimumArticles = 5
    /// App Store 側の上限 (365 日に 3 回) を超えない間隔 (0・125・250・375 日目)。
    nonisolated static let askInterval: TimeInterval = 125 * 24 * 60 * 60
    /// 本人に見えた失敗のあと。
    nonisolated static let failureQuiet: TimeInterval = 24 * 60 * 60
    /// 裏の整理が iOS の利用制限で休んだあと。自動で再開し本人には見えないので短くする
    /// (保存してすぐ別のアプリへ移るだけで起きるため、長くするとよく使う人ほど出なくなる)。
    nonisolated static let pauseQuiet: TimeInterval = 60 * 60

    nonisolated static func allows(_ facts: Facts, version: String, now: Date, calendar: Calendar = .current) -> Bool {
        guard facts.activeDays >= minimumDays else { return false }
        if let asked = facts.lastAskedAt, now.timeIntervalSince(asked) < askInterval { return false }
        if facts.lastAskedVersion == version { return false }
        if let quiet = facts.quietUntil, now < quiet { return false }
        if let tracking = facts.trackingAskedAt, calendar.isDate(tracking, inSameDayAs: now) { return false }
        return true
    }

    private enum Key {
        static let activeDays = "review.activeDays"
        static let lastActiveDay = "review.lastActiveDay"
        static let lastAskedAt = "review.lastAskedAt"
        static let lastAskedVersion = "review.lastAskedVersion"
        static let quietUntil = "review.quietUntil"
        static let trackingAskedAt = "review.trackingAskedAt"
        /// 2.1〜2.2 の「一度お願いした」印。日付が無い。
        static let legacyAsked = "sansui.reviewAsked"
    }

    private let defaults: UserDefaults
    private let version: String

    init(defaults: UserDefaults = .standard,
         version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") {
        self.defaults = defaults
        self.version = version
    }

    var facts: Facts {
        Facts(activeDays: defaults.integer(forKey: Key.activeDays),
              lastAskedAt: defaults.object(forKey: Key.lastAskedAt) as? Date,
              lastAskedVersion: defaults.string(forKey: Key.lastAskedVersion),
              quietUntil: defaults.object(forKey: Key.quietUntil) as? Date,
              trackingAskedAt: defaults.object(forKey: Key.trackingAskedAt) as? Date)
    }

    // MARK: 記録

    /// アプリが前面に来たときに呼ぶ。同じ日は 1 回だけ数える。
    func noteActive(now: Date = .now, calendar: Calendar = .current) {
        if defaults.bool(forKey: Key.legacyAsked) {
            // いつお願いしたか分からないので、今お願いしたものとして間隔をあける。
            if defaults.object(forKey: Key.lastAskedAt) == nil { defaults.set(now, forKey: Key.lastAskedAt) }
            defaults.removeObject(forKey: Key.legacyAsked)
        }
        if let last = defaults.object(forKey: Key.lastActiveDay) as? Date, calendar.isDate(last, inSameDayAs: now) { return }
        defaults.set(now, forKey: Key.lastActiveDay)
        defaults.set(defaults.integer(forKey: Key.activeDays) + 1, forKey: Key.activeDays)
    }

    /// 操作や AI の回答の失敗が本人に見えたとき。
    func noteFailure(now: Date = .now) { stayQuiet(until: now.addingTimeInterval(Self.failureQuiet)) }

    /// 裏の整理が利用制限で休んだとき。
    func notePause(now: Date = .now) { stayQuiet(until: now.addingTimeInterval(Self.pauseQuiet)) }

    private func stayQuiet(until date: Date) {
        if let current = facts.quietUntil, current >= date { return }
        defaults.set(date, forKey: Key.quietUntil)
    }

    /// 追跡の許可 (ATT) に答えてもらったとき。
    func noteTrackingAsked(now: Date = .now) { defaults.set(now, forKey: Key.trackingAskedAt) }

    // MARK: 判定

    /// お願いしてよければ、お願いしたことを記録して true。呼んだ側はすぐに requestReview() を呼ぶ。
    func claim(context: ModelContext, now: Date = .now) -> Bool {
        guard Self.allows(facts, version: version, now: now),
              organizedArticleCount(context) >= Self.minimumArticles else { return false }
        defaults.set(now, forKey: Key.lastAskedAt)
        defaults.set(version, forKey: Key.lastAskedVersion)
        return true
    }

    private func organizedArticleCount(_ context: ModelContext) -> Int {
        let done = ExtractionStatus.succeeded.rawValue
        let partly = ExtractionStatus.partiallySucceeded.rawValue
        var d = FetchDescriptor<ExtractedKnowledge>(predicate: #Predicate { $0.statusRaw == done || $0.statusRaw == partly })
        d.fetchLimit = Self.minimumArticles
        return (try? context.fetchCount(d)) ?? 0
    }

    /// 自動テストと撮影では出さない (Debug ビルドは毎回画面が出るため)。
    static var isSuppressed: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return true }
        if ScreenshotDemo.isEnabled { return !UserDefaults.standard.bool(forKey: "askReviewInDemo") }
        #endif
        return false
    }

    /// ホームの広告枠が、このあと追跡の許可を聞く可能性があるか。
    static var trackingQuestionPending: Bool {
        #if canImport(GoogleMobileAds)
        return AdsManager.shared.isEnabled && ATTrackingManager.trackingAuthorizationStatus == .notDetermined
        #else
        return false
        #endif
    }
}

// MARK: - 画面側

/// 「役に立った」と感じる区切りで `moment` を true にすると、少し待ってから、まだその画面にいればお願いする。
private struct ReviewMomentModifier: ViewModifier {
    @Binding var moment: Bool
    /// モーダルの中の画面 (クイズの結果) か。false なら、何かが上に出ているときは見送る。
    let insideModal: Bool
    let isCalm: () -> Bool

    @Environment(\.requestReview) private var requestReview
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content.task(id: moment) {
            guard moment else { return }
            // 取り消されたときは印に触らない (現れた直後は、作り直された次の待機がこの印を使う)。
            guard (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
            moment = false
            // 前面かどうかは今の値を見る (environment の値は待つ前のもの)。裏では画面が出ないのに記録だけ残る。
            guard !ReviewPrompt.isSuppressed,
                  UIApplication.shared.applicationState == .active, isCalm(),
                  insideModal || !Self.isSomethingPresented,
                  ReviewPrompt.shared.claim(context: modelContext) else { return }
            requestReview()
        }
        // 待っている間に画面を離れたら、次に戻ったときに出さない。
        .onDisappear { moment = false }
    }

    private static var isSomethingPresented: Bool {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController?.presentedViewController }
            // 検索欄が有効なまま会話に進むと残ることがある。何かが上に出ているわけではない。
            .contains { !($0 is UISearchController) || $0.presentedViewController != nil }
    }
}

extension View {
    func reviewMoment(_ moment: Binding<Bool>, insideModal: Bool = false, isCalm: @escaping () -> Bool) -> some View {
        modifier(ReviewMomentModifier(moment: moment, insideModal: insideModal, isCalm: isCalm))
    }
}

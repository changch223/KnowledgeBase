//
//  ReviewPromptTests.swift
//  KnowledgeBaseTests
//
//  spec 112 — 評価のお願いの条件と、共有する絵の二次元コード。
//

import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import KnowledgeBase

@MainActor
@Suite(.serialized)
struct ReviewPromptTests {
    private static let container = try! ModelContainer(
        for: SharedSchema.all, configurations: [ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)])
    private let day: TimeInterval = 86_400
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }

    private func defaults() -> UserDefaults {
        let name = "review-tests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    private func context(done: Int, partly: Int = 0, pending: Int = 0) throws -> ModelContext {
        let c = Self.container.mainContext
        for a in try c.fetch(FetchDescriptor<Article>()) { c.delete(a) }
        for k in try c.fetch(FetchDescriptor<ExtractedKnowledge>()) { c.delete(k) }
        let all = Array(repeating: ExtractionStatus.succeeded, count: done)
            + Array(repeating: .partiallySucceeded, count: partly) + Array(repeating: .pending, count: pending)
        for (i, status) in all.enumerated() {
            let a = Article(url: "https://example.com/\(i)", title: "t\(i)")
            c.insert(a)
            c.insert(ExtractedKnowledge(article: a, status: status))
        }
        try c.save()
        return c
    }

    private func facts(days: Int = 3) -> ReviewPrompt.Facts { .init(activeDays: days) }

    private func allows(_ f: ReviewPrompt.Facts) -> Bool {
        ReviewPrompt.allows(f, version: "2.3", now: now, calendar: utc)
    }

    @Test func waitsForThirdDay() {
        #expect(!allows(facts(days: 2)))
        #expect(allows(facts(days: 3)))
    }

    @Test func keepsIntervalAndAsksOncePerVersion() {
        var f = facts(); f.lastAskedVersion = "2.2"
        f.lastAskedAt = now.addingTimeInterval(-124 * day)
        #expect(!allows(f))
        f.lastAskedAt = now.addingTimeInterval(-126 * day)
        #expect(allows(f))
        f.lastAskedVersion = "2.3"
        #expect(!allows(f))
    }

    @Test func staysQuietAfterTroubleOrTrackingQuestion() {
        var f = facts(); f.quietUntil = now.addingTimeInterval(60)
        #expect(!allows(f))
        f.quietUntil = now.addingTimeInterval(-60)
        #expect(allows(f))
        f.trackingAskedAt = now.addingTimeInterval(-60)
        #expect(!allows(f))
        f.trackingAskedAt = now.addingTimeInterval(-day)
        #expect(allows(f))
    }

    @Test func visibleFailureKeepsQuietLongerThanBackgroundPause() {
        let r = ReviewPrompt(defaults: defaults(), version: "2.3")
        r.notePause(now: now)
        #expect(r.facts.quietUntil == now.addingTimeInterval(3600))
        r.noteFailure(now: now)
        r.notePause(now: now.addingTimeInterval(60))   // 短い方で縮めない
        #expect(r.facts.quietUntil == now.addingTimeInterval(day))
    }

    @Test func countsEachCalendarDayOnce() {
        let r = ReviewPrompt(defaults: defaults(), version: "2.3")
        r.noteActive(now: now, calendar: utc)
        r.noteActive(now: now.addingTimeInterval(60), calendar: utc)
        #expect(r.facts.activeDays == 1)
        r.noteActive(now: now.addingTimeInterval(day), calendar: utc)
        r.noteActive(now: now.addingTimeInterval(5 * day), calendar: utc)
        #expect(r.facts.activeDays == 3)
    }

    @Test func someoneAskedByOlderVersionWaitsAgain() throws {
        let d = defaults()
        d.set(true, forKey: "sansui.reviewAsked")
        d.set(9, forKey: "review.activeDays")
        let r = ReviewPrompt(defaults: d, version: "2.3")
        r.noteActive(now: now)
        let c = try context(done: 5)
        #expect(!r.claim(context: c, now: now.addingTimeInterval(30 * day)))
        #expect(r.claim(context: c, now: now.addingTimeInterval(126 * day)))
        // 印は一度だけ引き継ぐ
        r.noteActive(now: now.addingTimeInterval(200 * day))
        #expect(r.facts.lastAskedAt == now.addingTimeInterval(126 * day))
    }

    @Test func needsFiveOrganizedArticlesAndRecordsTheAsk() throws {
        let d = defaults(); d.set(3, forKey: "review.activeDays")
        let r = ReviewPrompt(defaults: d, version: "2.3")
        #expect(!r.claim(context: try context(done: 4, pending: 3), now: now))
        #expect(r.facts.lastAskedAt == nil)   // 断ったときは記録しない
        let c = try context(done: 3, partly: 2)
        #expect(r.claim(context: c, now: now))
        #expect(!r.claim(context: c, now: now))
    }

    @Test func sharedPictureCodeOpensTheAppStorePage() throws {
        let mountains = [SansuiMountain(id: "a", name: "睡眠", level: 3, articleCount: 4)]
        let image = try #require(SansuiShareSheet.render(mountains: mountains, named: []))
        #expect(image.size == CGSize(width: 300, height: 400))
        // 縮小して送られても読めること
        for width in [1200.0, 600.0] {
            let size = CGSize(width: width, height: width * 4 / 3)
            let format = UIGraphicsImageRendererFormat(); format.scale = 1
            let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            let detector = try #require(CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
            let found = detector.features(in: CIImage(cgImage: try #require(small.cgImage))).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
            #expect(found == [AppStoreLink.page.absoluteString])
        }
    }
}

//
//  AdsUITests.swift
//  KnowledgeBaseUITests
//
//  spec 111 — ホームの広告枠。テスト広告は通信が要るため、届かない環境では skip。
//

import XCTest

final class AdsUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    private func launch(showAds: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-screenshotDemo", "YES", "-screenshotScreen", "home",
            "-showTestAds", showAds ? "YES" : "NO", "-AppleLanguages", "(ja)",
        ]
        app.launch()
        XCTAssertTrue(app.buttons["sansui.card.play"].waitForExistence(timeout: 30))
        return app
    }

    @MainActor
    func testTestAdAppearsOnceInHome() throws {
        let app = launch(showAds: true)
        let slot = app.descendants(matching: .any).matching(identifier: "ads.home")
        let screen = app.windows.firstMatch.frame
        func isOnScreen() -> Bool {
            slot.firstMatch.exists && slot.firstMatch.frame.maxY < screen.height - 120
        }
        for _ in 0..<10 where !isOnScreen() {
            app.swipeUp(velocity: .slow)
            _ = slot.firstMatch.waitForExistence(timeout: 3)
        }
        sleep(1)  // スクロールが止まってから撮る
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "ads-home"
        shot.lifetime = .keepAlways
        add(shot)
        try XCTSkipUnless(slot.firstMatch.exists, "テスト広告が届かなかった (通信環境)")
        XCTAssertTrue(isOnScreen(), "広告枠までスクロールできない")
        XCTAssertTrue(app.staticTexts["広告"].exists)
        XCTAssertEqual(slot.count, 1)
        XCTAssertLessThanOrEqual(slot.firstMatch.frame.height, 121)
    }

    @MainActor
    func testNoAdInScreenshotsAndNoEmptySlot() throws {
        let app = launch(showAds: false)
        for _ in 0..<4 { app.swipeUp() }
        XCTAssertFalse(app.descendants(matching: .any)["ads.home"].exists)
        XCTAssertFalse(app.staticTexts["広告"].exists)
    }
}

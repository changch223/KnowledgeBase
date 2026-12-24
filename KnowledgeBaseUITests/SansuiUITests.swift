//
//  SansuiUITests.swift
//  KnowledgeBaseUITests
//
//  spec 109 — 初回体験 (選ぶ → 3 問 → 保存の案内) と、ホームからのクイズ・共有。
//

import XCTest

final class SansuiUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    private func keep(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    /// 1 番目の選択肢で 3 問答える (正誤は問わない)。
    @MainActor
    private func playRound(_ app: XCUIApplication, shots: Bool = false) {
        for n in 0..<3 {
            let option = app.buttons["sansui.option.0"]
            XCTAssertTrue(option.waitForExistence(timeout: 20), "\(n + 1) 問目が出ない")
            option.tap()
            XCTAssertTrue(app.descendants(matching: .any)["sansui.result"].waitForExistence(timeout: 20))
            if shots, n == 0 { sleep(2); keep("answer") }
            let next = app.buttons["sansui.next"]
            if !next.isHittable { app.swipeUp() }
            next.tap()
        }
        XCTAssertTrue(app.descendants(matching: .any)["sansui.done"].waitForExistence(timeout: 20))
    }

    @MainActor
    func testFirstRunPlaysSampleThenReachesHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-iKnow_onboarding_v1_done", "NO", "-AppleLanguages", "(ja)"]
        app.launch()
        let pack = app.buttons["onboarding.pack.sleep"]
        XCTAssertTrue(pack.waitForExistence(timeout: 30))
        keep("onboarding")
        pack.tap()
        playRound(app, shots: true)
        keep("done")
        app.buttons["sansui.finish"].tap()
        let start = app.buttons["onboarding.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        keep("save")
        start.tap()
        XCTAssertTrue(app.tabBars.buttons["tab.knowledgeClip"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["sansui.card.play"].waitForExistence(timeout: 20))
        keep("firstHome")
    }

    @MainActor
    func testFirstRunCanBeSkipped() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-iKnow_onboarding_v1_done", "NO"]
        app.launch()
        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 30))
        if !skip.isHittable { app.swipeUp() }
        skip.tap()
        XCTAssertTrue(app.buttons["sansui.card.play"].waitForExistence(timeout: 20))
    }

    @MainActor
    func testPlayWithOwnTopicsThenShare() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotDemo", "YES", "-screenshotScreen", "home", "-AppleLanguages", "(ja)"]
        app.launch()
        let play = app.buttons["sansui.card.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 30))
        play.tap()
        playRound(app)
        app.buttons["sansui.share"].tap()
        XCTAssertTrue(app.buttons["sansui.share.send"].waitForExistence(timeout: 20))
        sleep(1)
        keep("share")
    }
}

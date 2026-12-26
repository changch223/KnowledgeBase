//
//  SansuiUITests.swift
//  KnowledgeBaseUITests
//
//  spec 109 — 初回体験 (選ぶ → 3 問 → 保存の案内) と、ホームからのクイズ・共有。
//

import XCTest

final class SansuiUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait   // 起動テスト (LaunchTests) は横向きのまま終わることがある
    }

    @MainActor
    private func keep(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    /// 高負荷のシミュレータはタップを取りこぼすことがあるので 1 回だけ押し直し、記録に残す。
    @MainActor
    private func tap(_ button: XCUIElement, until next: XCUIElement) {
        button.tap()
        if next.waitForExistence(timeout: 10) { return }
        print("RETAP \(button)")
        if button.exists { button.tap() }
        XCTAssertTrue(next.waitForExistence(timeout: 20), "\(next) へ進まない")
    }

    /// 1 問目は指で霧を払い、残りは「答えを見る」で進める。
    @MainActor
    private func playRound(_ app: XCUIApplication, shots: Bool = false) {
        for n in 0..<3 {
            let show = app.buttons["sansui.reveal"]
            XCTAssertTrue(show.waitForExistence(timeout: 20), "\(n + 1) 問目が出ない")
            if shots, n == 0 { keep("mist") }
            if n == 0 {
                // 霧は「答えを見る」のすぐ上にある
                for dy in [-150.0, -100, -55] {
                    let a = show.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0)).withOffset(CGVector(dx: 0, dy: dy))
                    let b = show.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0)).withOffset(CGVector(dx: 0, dy: dy))
                    a.press(forDuration: 0.05, thenDragTo: b)
                    if shots, dy == -150 { keep("wiping") }
                    if !show.exists { break }
                }
            } else {
                show.tap()
            }
            let ok = app.buttons["sansui.recalled"]
            XCTAssertTrue(ok.waitForExistence(timeout: 20), "霧が晴れない")
            if !ok.isHittable { app.swipeUp() }
            sleep(1)   // 開いた直後のタップは二度押しとして無視される
            tap(ok, until: app.descendants(matching: .any)["sansui.result"])
            if shots, n == 0 { sleep(2); keep("answer") }
            let next = app.buttons["sansui.next"]
            if !next.isHittable { app.swipeUp() }
            tap(next, until: n < 2 ? show : app.descendants(matching: .any)["sansui.done"])
        }
    }

    @MainActor
    func testFirstRunPlaysSampleThenReachesHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-iKnow_onboarding_v1_done", "NO", "-AppleLanguages", "(ja)"]
        app.launch()
        let pack = app.buttons["onboarding.pack.sleep"]
        XCTAssertTrue(pack.waitForExistence(timeout: 30))
        sleep(2)   // 全画面表示の途中のタップは iOS に無視される
        keep("onboarding")
        pack.tap()
        playRound(app, shots: true)
        keep("done")
        app.buttons["sansui.finish"].tap()
        let start = app.buttons["onboarding.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        keep("save")
        start.tap()
        XCTAssertTrue(app.tabBars.buttons.firstMatch.waitForExistence(timeout: 20))   // 全画面表示の裏で作られたタブには identifier が付かないことがある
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

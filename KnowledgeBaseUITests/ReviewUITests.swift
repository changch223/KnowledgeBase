//
//  ReviewUITests.swift
//  KnowledgeBaseUITests
//
//  spec 112 — 評価のお願いの出方、設定の入口、共有する絵。
//

import XCTest

final class ReviewUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait   // 起動テスト (LaunchTests) は横向きのまま終わることがある
    }

    /// 端末に残った記録に左右されないよう、判定に使う値をすべて起動引数で上書きする (日付でない値 = 記録なし)。
    private func ready(days: Int) -> [String] {
        ["-askReviewInDemo", "YES", "-review.activeDays", "\(days)", "-review.lastAskedVersion", "0",
         "-review.lastAskedAt", "none", "-review.quietUntil", "none", "-review.trackingAskedAt", "none", "-sansui.reviewAsked", "NO"]
    }

    @MainActor
    private func launch(_ extra: [String] = [], screen: String = "home", language: String = "ja") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotDemo", "YES", "-screenshotScreen", screen, "-AppleLanguages", "(\(language))"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func keep(_ name: String, _ app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func playQuiz(_ app: XCUIApplication, recalled: Bool) {
        let play = app.buttons["sansui.card.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 30))
        play.tap()
        for _ in 0..<3 {
            let reveal = app.buttons["sansui.reveal"]
            XCTAssertTrue(reveal.waitForExistence(timeout: 20))
            reveal.tap()
            let answer = app.buttons[recalled ? "sansui.recalled" : "sansui.notYet"]
            XCTAssertTrue(answer.waitForExistence(timeout: 10))
            if !answer.isHittable { app.swipeUp() }
            sleep(1)
            answer.tap()
            let next = app.buttons["sansui.next"]
            XCTAssertTrue(next.waitForExistence(timeout: 10))
            if !next.isHittable { app.swipeUp() }
            next.tap()
        }
        XCTAssertTrue(app.staticTexts["sansui.done"].waitForExistence(timeout: 10))
    }

    /// 標準の評価画面は別プロセスが出す。アプリのボタンが押せなくなったかで見分ける。
    @MainActor
    private func isCovered(_ app: XCUIApplication, watching id: String = "sansui.finish") -> Bool {
        for _ in 0..<8 {
            if !app.buttons[id].firstMatch.isHittable { return true }
            sleep(1)
        }
        return false
    }

    @MainActor
    func testAsksAfterGoodQuiz() throws {
        let app = launch(ready(days: 3))
        playQuiz(app, recalled: true)
        let asked = isCovered(app)
        keep("review-asked", app)
        XCTAssertTrue(asked)
    }

    @MainActor
    func testStaysQuietAfterHardQuizAndOnFirstDays() throws {
        var app = launch(ready(days: 3))
        playQuiz(app, recalled: false)
        XCTAssertFalse(isCovered(app))
        app.terminate()
        app = launch(ready(days: 2))
        playQuiz(app, recalled: true)
        XCTAssertFalse(isCovered(app))
    }

    @MainActor
    func testSettingsHasBothEntries() throws {
        let app = launch(language: "de")
        let menu = app.descendants(matching: .any)["toolbar.avatar"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 30))
        menu.tap()
        let review = app.descendants(matching: .any)["settings.review"].firstMatch
        for _ in 0..<8 where !review.exists || !review.isHittable { app.swipeUp() }
        XCTAssertTrue(review.isHittable)
        XCTAssertTrue(app.descendants(matching: .any)["settings.support"].firstMatch.exists)
        keep("settings-de", app)
    }

    @MainActor
    func testSharedPicture() throws {
        for language in ["ja", "de", "es", "fr", "it", "pt-BR"] {
            let app = launch(language: language)
            playQuiz(app, recalled: true)
            app.buttons["sansui.share"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["sansui.share.send"].firstMatch.waitForExistence(timeout: 10))
            sleep(1)
            keep("share-\(language)", app)
            app.terminate()
        }
    }

    /// トピックを読んでホームに戻ったとき。すぐ戻ったときは出ない。
    @MainActor
    func testAsksOnlyAfterReadingTopic() throws {
        let app = launch(ready(days: 3))
        XCTAssertTrue(app.buttons["sansui.card.play"].waitForExistence(timeout: 30))
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'conceptSummaryCard_'")).firstMatch
        for _ in 0..<6 where !card.exists || !card.isHittable { app.swipeUp(velocity: .slow) }
        let back = app.navigationBars.buttons.firstMatch
        let detail = app.descendants(matching: .any)["conceptPageDetail_root"].firstMatch
        let plus = "toolbar.addArticle"

        card.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        back.tap()
        XCTAssertTrue(app.buttons[plus].firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(isCovered(app, watching: plus))

        card.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        sleep(18)
        back.tap()
        sleep(1)
        let asked = isCovered(app, watching: plus)
        keep("review-topic", app)
        XCTAssertTrue(asked)
    }

    /// AI の答えから出典を開き、読んで戻ったとき。
    @MainActor
    func testAsksAfterReadingSource() throws {
        let app = launch(ready(days: 3), screen: "chat")
        let cited = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '[1]'")).firstMatch
        XCTAssertTrue(cited.waitForExistence(timeout: 30))
        if !cited.isHittable { app.swipeUp() }
        cited.tap()
        let open = app.buttons["記事を開く"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        sleep(13)
        let back = app.navigationBars.buttons.firstMatch
        back.tap()
        sleep(1)
        let asked = isCovered(app, watching: "BackButton")
        keep("review-source", app)
        XCTAssertTrue(asked)
    }
}

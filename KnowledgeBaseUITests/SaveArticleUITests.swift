//
//  SaveArticleUITests.swift
//  KnowledgeTreeUITests
//
//  spec 001 / アプリ本体側の主要 UI フローの smoke test。
//
//  Share Extension 経由の保存フロー、複数記事の seed が必要なテスト
//  (一覧表示確認・行タップで SVC 表示・スワイプ削除) は launch argument
//  ベースの seed 機構が要追加。本 spec の MVP 範囲では quickstart.md の
//  手動検証で User Story 1〜3 を担保する。
//

import XCTest

final class SaveArticleUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAppLaunchesAndShowsEmptyOrList() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-iKnow_onboarding_v1_done", "YES"]  // 初回体験で覆われないようにする
        app.launch()

        let library = app.tabBars.buttons["tab.library"]   // 起動時の画面はナレッジ (spec 104)
        XCTAssertTrue(library.waitForExistence(timeout: 20))
        library.tap()

        let emptyState = app.descendants(matching: .any)["articleListEmpty"]
        let listRow = app.buttons["articleListRow"]

        let emptyVisible = emptyState.waitForExistence(timeout: 20)
        let listVisible = listRow.exists

        XCTAssertTrue(
            emptyVisible || listVisible,
            "起動後に空状態 (articleListEmpty) または記事一覧 (articleListRow) のいずれかが表示されること"
        )
    }
}

//
//  DuoBookUITests.swift
//  DuoBookUITests
//
//  Created by Evans Lo on 2026-12-09.
//

import XCTest

final class DuoBookUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testLaunchStartsLocked() throws {
        let app = XCUIApplication()
        app.launch()

        let unlock = app.buttons["ledger.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 15))
        for _ in 0..<3 where !unlock.isHittable { app.swipeUp() }
        XCTAssertTrue(unlock.isHittable)
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .textClipped])
        XCTAssertFalse(app.buttons["workspace.create"].exists)
        XCTAssertFalse(app.buttons["workspace.settings"].exists)
    }

    @MainActor
    func testTraditionalChineseFirstRunAndReports() throws {
        let app = XCUIApplication()
        app.launchEnvironment["DUOBOOK_TEST_STORE"] = UUID().uuidString
        app.launchArguments += ["-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_TW"]
        app.launch()

        let unlock = app.buttons["ledger.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 15))
        XCTAssertEqual(unlock.label, "解鎖")
        unlock.tap()
        let create = app.buttons["workspace.create"]
        XCTAssertTrue(create.waitForExistence(timeout: 10))
        XCTAssertEqual(create.label, "建立帳本")
        create.tap()

        let reportsTab = workspaceTab("財務報表", in: app)
        XCTAssertTrue(reportsTab.waitForExistence(timeout: 12))
        selectWorkspaceTab("財務報表", in: app)
        let report = app.buttons["report.balanceSheet"]
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        XCTAssertEqual(report.label, "資產負債表")
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .textClipped])
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}

extension DuoBookUITests {
    @MainActor
    func testBackgroundLocksEvenWhenRestoreSheetIsOpen() {
        let app = XCUIApplication()
        app.launchEnvironment["DUOBOOK_TEST_STORE"] = UUID().uuidString
        app.launch()

        let unlock = app.buttons["ledger.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 15))
        unlock.tap()
        let settings = app.buttons["workspace.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let restore = app.buttons["recovery.restore"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        restore.tap()
        XCTAssertTrue(app.buttons["recovery.choose"].waitForExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        _ = app.wait(for: .runningBackground, timeout: 5)
        app.activate()
        XCTAssertTrue(unlock.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["recovery.choose"].exists)
        unlock.tap()
        XCTAssertTrue(app.buttons["recovery.choose"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testWorkspaceNavigationAndReopen() {
        let app = XCUIApplication()
        app.launchEnvironment["DUOBOOK_TEST_STORE"] = UUID().uuidString
        app.launch()

        let unlock = app.buttons["ledger.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["workspace.create"].exists)
        unlock.tap()
        let create = app.buttons["workspace.create"]
        XCTAssertTrue(create.waitForExistence(timeout: 15))
        create.tap()
        let accounts = workspaceTab("Accounts", in: app)
        guard accounts.waitForExistence(timeout: 12) else {
            XCTFail("Accounts tab unavailable. \(app.debugDescription)")
            return
        }
        selectWorkspaceTab("Accounts", in: app)
        XCTAssertTrue(app.staticTexts["Wallet"].exists)
        app.buttons["accounts.add"].tap()
        let name = app.textFields["account.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Travel")
        app.buttons["account.save"].tap()
        XCTAssertTrue(app.staticTexts["Travel"].waitForExistence(timeout: 5))

        selectWorkspaceTab("Transactions", in: app)
        app.buttons["transactions.add"].tap()
        app.buttons["entry.journal"].tap()
        let memo = app.textFields["entry.memo"]
        XCTAssertTrue(memo.waitForExistence(timeout: 5))
        memo.tap()
        memo.typeText("Remember this")
        let saveDraft = app.buttons["entry.saveDraft"]
        for _ in 0..<5 where !saveDraft.isHittable { app.swipeUp() }
        XCTAssertTrue(saveDraft.isHittable)
        saveDraft.tap()
        XCTAssertTrue(app.buttons["Remember this"].waitForExistence(timeout: 5))

        selectWorkspaceTab("Reports", in: app)
        XCTAssertTrue(app.buttons["report.balanceSheet"].waitForExistence(timeout: 5))
        app.buttons["report.balanceSheet"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["report.totalAssets"].waitForExistence(timeout: 5))

        app.terminate()
        app.launch()
        XCTAssertTrue(unlock.waitForExistence(timeout: 10))
        XCTAssertFalse(workspaceTab("Accounts", in: app).exists)
        unlock.tap()
        XCTAssertTrue(workspaceTab("Accounts", in: app).waitForExistence(timeout: 10))
        selectWorkspaceTab("Accounts", in: app)
        XCTAssertTrue(app.staticTexts["Travel"].waitForExistence(timeout: 5))
        selectWorkspaceTab("Transactions", in: app)
        XCTAssertTrue(app.buttons["Remember this"].waitForExistence(timeout: 5))
        let planning = workspaceTab("Planning", in: app)
        XCTAssertTrue(planning.waitForExistence(timeout: 5))
        selectWorkspaceTab("Planning", in: app)
        XCTAssertTrue(app.buttons["Stocks and ETFs"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Recurring Transactions"].exists)

        selectWorkspaceTab("Home", in: app)
        let settings = app.buttons["workspace.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let importFile = app.buttons["portability.import"]
        XCTAssertTrue(importFile.waitForExistence(timeout: 5))
        importFile.tap()
        XCTAssertTrue(app.buttons["Choose CSV or TSV"].waitForExistence(timeout: 5))
        app.buttons["settings.back"].tap()

        app.buttons["portability.reconcile"].tap()
        XCTAssertTrue(app.buttons["Complete Reconciliation"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Complete Reconciliation"].isEnabled)
        app.buttons["settings.back"].tap()

        let exportPDF = app.buttons["portability.reportExport"]
        for _ in 0..<4 where !exportPDF.isHittable { app.swipeUp() }
        XCTAssertTrue(exportPDF.isHittable)
        exportPDF.tap()
        XCTAssertTrue(app.buttons["Authenticate and Export PDF"].waitForExistence(timeout: 5))
    }
}

private extension DuoBookUITests {
    @MainActor
    func selectWorkspaceTab(_ title: String, in app: XCUIApplication) {
        let tab = workspaceTab(title, in: app)
        let pages = title == "Home" ? ["Previous Page", "Next Page"] : ["Next Page", "Previous Page"]
        for page in pages {
            let pager = app.buttons[page].firstMatch
            if pager.exists && pager.isHittable && (!tab.exists || pager.frame.intersects(tab.frame)) {
                pager.tap()
                break
            }
        }
        tab.tap()
    }

    @MainActor
    func workspaceTab(_ title: String, in app: XCUIApplication) -> XCUIElement {
        // Compact tabs and the iPad's floating tabs expose different container roles.
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
    }
}

import XCTest

@MainActor
final class SearchTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-QuadroUITesting"]
        app.launch()
        app.activate()
        let board = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Test board")).firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        board.click()
    }

    // R38: ⌘F focuses search; typing shows only matching cards and a count; clearing restores them.
    func testSearchShowsOnlyMatchesWithACountAndClearingRestoresAll() {
        XCTAssertTrue(app.staticTexts["Card A"].waitForExistence(timeout: 5))
        app.typeKey("f", modifierFlags: .command)
        Thread.sleep(forTimeInterval: 0.5)
        app.typeText("Card B")
        XCTAssertTrue(app.staticTexts["1 match"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Card B"].exists)
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.staticTexts["Card A"])
        wait(for: [gone], timeout: 5)
        app.buttons["Clear search"].click()
        XCTAssertTrue(app.staticTexts["Card A"].waitForExistence(timeout: 5))
    }

    // R45: a search with no matches says so.
    func testSearchWithNoMatchesShowsAnEmptyState() {
        XCTAssertTrue(app.staticTexts["Card A"].waitForExistence(timeout: 5))
        app.typeKey("f", modifierFlags: .command)
        Thread.sleep(forTimeInterval: 0.5)
        app.typeText("zzzz")
        XCTAssertTrue(app.staticTexts["No matching cards"].waitForExistence(timeout: 5))
    }
}

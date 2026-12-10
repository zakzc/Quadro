import XCTest

@MainActor
final class CardDetailUITests: XCTestCase {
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

    // R32, R35: the panel opens on double-click; a checklist item shows as progress on the card.
    func testDetailPanelOpensAndAChecklistItemShowsProgressOnTheCard() {
        let card = app.staticTexts["Card A"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.doubleClick()
        XCTAssertTrue(app.staticTexts["Card details"].waitForExistence(timeout: 5))
        let field = app.textFields["Add an item"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        field.typeText("Buy milk")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any)["Buy milk"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Done"].click()
        let cardElement = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Card A")).firstMatch
        let shown = expectation(for: NSPredicate(format: "value CONTAINS %@", "checklist 0 of 1 done"), evaluatedWith: cardElement)
        wait(for: [shown], timeout: 5)
    }
}

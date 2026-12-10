import XCTest

@MainActor
final class DoneCollapseTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-QuadroUITesting"]
        app.launch()
        app.activate()
        let board = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Chores board")).firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        board.click()
    }

    private func list(_ title: String) -> XCUIElement {
        app.groups.matching(NSPredicate(format: "label BEGINSWITH %@", "List \(title),")).firstMatch
    }

    private func waitForLabel(_ title: String, _ label: String) {
        wait(for: [expectation(for: NSPredicate(format: "label == %@", label), evaluatedWith: list(title))], timeout: 5)
    }

    // R19: a To Do board shows Todo, Doing and Done in order.
    func testToDoBoardShowsTheThreeFixedLists() {
        XCTAssertTrue(list("Todo").waitForExistence(timeout: 5))
        XCTAssertLessThan(list("Todo").frame.minX, list("Doing").frame.minX)
        XCTAssertLessThan(list("Doing").frame.minX, list("Done").frame.minX)
        XCTAssertFalse(app.buttons["Add a list"].exists)
    }

    // R20: collapsing Done shrinks it and widens the others; expanding restores it.
    func testCollapsingDoneShrinksItAndFreesWidth() {
        XCTAssertTrue(list("Done").waitForExistence(timeout: 5))
        let fullWidth = list("Done").frame.width
        let todoWidth = list("Todo").frame.width
        app.buttons["Collapse Done"].click()
        waitForLabel("Done", "List Done, 1 cards, collapsed")
        XCTAssertLessThan(list("Done").frame.width, 80)
        let widened = NSPredicate { _, _ in self.list("Todo").frame.width > todoWidth + 20 }
        wait(for: [expectation(for: widened, evaluatedWith: nil)], timeout: 5)
        app.buttons["Expand Done"].click()
        waitForLabel("Done", "List Done, 1 cards")
        XCTAssertEqual(list("Done").frame.width, fullWidth, accuracy: 2)
    }

    // R21: dropping a card on the collapsed strip moves it to Done.
    func testDroppingACardOnTheCollapsedStripMovesItToDone() {
        XCTAssertTrue(list("Done").waitForExistence(timeout: 5))
        app.buttons["Collapse Done"].click()
        waitForLabel("Done", "List Done, 1 cards, collapsed")
        app.staticTexts["Task 1"].click(forDuration: 0.3, thenDragTo: list("Done"))
        waitForLabel("Done", "List Done, 2 cards, collapsed")
        waitForLabel("Todo", "List Todo, 1 cards")
    }
}

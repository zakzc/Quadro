import XCTest

@MainActor
final class DragTests: XCTestCase {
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

    private func list(_ title: String) -> XCUIElement {
        app.groups.matching(NSPredicate(format: "label BEGINSWITH %@", "List \(title),")).firstMatch
    }

    // R14: dragging a card to another list moves it there.
    func testDraggingACardToAnotherListMovesIt() {
        XCTAssertTrue(list("Todo").waitForExistence(timeout: 5))
        XCTAssertEqual(list("Todo").label, "List Todo, 3 cards")
        let card = app.staticTexts["Card A"]
        let target = list("Doing")
        card.click(forDuration: 0.3, thenDragTo: target)
        XCTAssertTrue(NSPredicate(format: "label == %@", "List Doing, 1 cards")
            .evaluate(with: list("Doing")) || list("Doing").waitForExistence(timeout: 2))
        let moved = expectation(for: NSPredicate(format: "label == %@", "List Doing, 1 cards"), evaluatedWith: list("Doing"))
        wait(for: [moved], timeout: 5)
        XCTAssertEqual(list("Todo").label, "List Todo, 2 cards")
    }

    // R14: dragging a list header reorders the lists.
    func testDraggingAListHeaderReordersLists() {
        let todo = app.staticTexts["Todo"], doing = app.staticTexts["Doing"], done = app.staticTexts["Done"]
        XCTAssertTrue(todo.waitForExistence(timeout: 5))
        XCTAssertLessThan(todo.frame.minX, doing.frame.minX)
        todo.click(forDuration: 0.3, thenDragTo: done)
        let reordered = NSPredicate { _, _ in
            // The dragged list collapses, so dropping on the Done title lands after Done.
            doing.frame.minX < done.frame.minX && done.frame.minX < todo.frame.minX
        }
        wait(for: [expectation(for: reordered, evaluatedWith: nil)], timeout: 5)
    }

    // A card dropped anywhere over a list, even its footer, goes into that list.
    func testDroppingACardOnAListFooterMovesItThere() {
        XCTAssertTrue(list("Todo").waitForExistence(timeout: 5))
        // The header's menu button lies outside the card area but inside the list.
        let footer = app.buttons.matching(NSPredicate(format: "label == %@", "Add a card")).element(boundBy: 1)
        app.staticTexts["Card A"].click(forDuration: 0.3, thenDragTo: footer)
        let moved = expectation(for: NSPredicate(format: "label == %@", "List Doing, 1 cards"), evaluatedWith: list("Doing"))
        wait(for: [moved], timeout: 5)
        XCTAssertEqual(list("Todo").label, "List Todo, 2 cards")
    }
}

import XCTest

@MainActor
final class KeyboardTests: XCTestCase {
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

    private func waitForLabel(_ title: String, _ label: String) {
        wait(for: [expectation(for: NSPredicate(format: "label == %@", label), evaluatedWith: list(title))], timeout: 5)
    }

    // R31: Delete removes the selected card, and ⌘Z brings it back (R30).
    func testDeleteRemovesTheSelectedCardAndUndoRestoresIt() {
        XCTAssertTrue(list("Todo").waitForExistence(timeout: 5))
        app.staticTexts["Card A"].click()
        app.typeKey(.delete, modifierFlags: [])
        waitForLabel("Todo", "List Todo, 2 cards")
        app.typeKey("z", modifierFlags: .command)
        waitForLabel("Todo", "List Todo, 3 cards")
    }

    // R31: ⌥→ moves the selected card to the next list.
    func testOptionRightMovesTheSelectedCardToTheNextList() {
        XCTAssertTrue(list("Todo").waitForExistence(timeout: 5))
        app.staticTexts["Card A"].click()
        app.typeKey(.rightArrow, modifierFlags: .option)
        waitForLabel("Doing", "List Doing, 1 cards")
        waitForLabel("Todo", "List Todo, 2 cards")
    }

    // R31: ⌘N opens a composer, and Return adds the card.
    func testCommandNAddsACard() {
        XCTAssertTrue(list("Todo").waitForExistence(timeout: 5))
        app.staticTexts["Card A"].click()
        app.typeKey("n", modifierFlags: .command)
        XCTAssertTrue(app.textFields["Card text"].waitForExistence(timeout: 5))
        // Let focus settle on the new field; typing during the handoff drops characters.
        Thread.sleep(forTimeInterval: 0.7)
        app.typeText("Typed card")
        app.typeKey(.return, modifierFlags: [])
        waitForLabel("Todo", "List Todo, 4 cards")
    }
}

extension KeyboardTests {
    // R31: every card is labelled and says its place in the list for VoiceOver.
    func testCardsAreLabelledWithTheirPosition() {
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Card B")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertEqual(card.value as? String, "2 of 3")
    }
}

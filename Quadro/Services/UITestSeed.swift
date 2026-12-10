import Foundation
import SwiftData

/// Sample boards for UI tests (launch argument `-QuadroUITesting`).
enum UITestSeed {
    /// Adds a board "Test board" with lists Todo, Doing and Done and a few cards.
    @MainActor static func populate(_ library: AppLibrary) {
        do {
            let board = try library.store.createBoard(name: "Test board")
            let editor = BoardEditor(board: board, context: library.container.mainContext)
            let todo = try editor.addList(title: "Todo")
            _ = try editor.addList(title: "Doing")
            _ = try editor.addList(title: "Done")
            try editor.addCard(text: "Card A", to: todo)
            try editor.addCard(text: "Card B", to: todo)
            try editor.addCard(text: "Card C", to: todo)
        } catch {
            assertionFailure("UI test seed failed: \(error.localizedDescription)")
        }
    }
}

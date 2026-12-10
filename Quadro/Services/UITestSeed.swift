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
            let chores = try library.store.createBoard(name: "Chores board", mode: .todo)
            let choresEditor = BoardEditor(board: chores, context: library.container.mainContext)
            try choresEditor.addCard(text: "Task 1", to: chores.sortedLists[0])
            try choresEditor.addCard(text: "Task 2", to: chores.sortedLists[0])
            try choresEditor.addCard(text: "Task 3", to: chores.sortedLists[2])
        } catch {
            assertionFailure("UI test seed failed: \(error.localizedDescription)")
        }
    }
}

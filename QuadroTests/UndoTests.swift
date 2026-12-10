import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct UndoTests {
    private func makeEditor() throws -> (board: Board, editor: BoardEditor, plain: BoardEditor, undo: UndoManager, errors: ErrorLog) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Test")
        let undo = UndoManager()
        undo.groupsByEvent = false
        let errors = ErrorLog()
        // `plain` makes changes that are not undoable steps (test setup).
        let plain = BoardEditor(board: board, context: env.container.mainContext, clock: { env.clock.now })
        var editor = plain
        editor.undoManager = undo
        editor.onUndoFailure = { errors.messages.append($0.localizedDescription) }
        return (board, editor, plain, undo, errors)
    }

    /// Runs `change` as one undoable step, as one user action would.
    private func step(_ undo: UndoManager, _ change: () throws -> Void) rethrows {
        undo.beginUndoGrouping()
        try change()
        undo.endUndoGrouping()
    }

    // R30
    @Test func undoRemovesAnAddedCardAndRedoBringsItBack() throws {
        let (board, editor, plain, undo, _) = try makeEditor()
        let list = try plain.addList(title: "A")
                try step(undo) { try editor.addCard(text: "Hello", to: list) }
        #expect(list.cards.count == 1)
        undo.undo()
        #expect(board.sortedLists[0].cards.isEmpty)
        #expect(undo.canRedo)
        undo.redo()
        #expect(board.sortedLists[0].sortedCards.map(\.text) == ["Hello"])
    }

    @Test func undoRestoresADeletedListWithItsCards() throws {
        let (board, editor, plain, undo, _) = try makeEditor()
        let list = try plain.addList(title: "A")
        try plain.addCard(text: "One", to: list)
        try plain.addCard(text: "Two", to: list)
                try step(undo) { try editor.apply(.removeList(id: list.id)) }
        #expect(board.lists.isEmpty)
        undo.undo()
        #expect(board.sortedLists[0].sortedCards.map(\.text) == ["One", "Two"])
    }

    @Test func undoMovesACardBack() throws {
        let (board, editor, plain, undo, _) = try makeEditor()
        let first = try plain.addList(title: "A")
        let second = try plain.addList(title: "B")
        let card = try plain.addCard(text: "X", to: first)
                try step(undo) { try editor.apply(.moveCard(id: card.id, toListID: second.id, at: 0)) }
        #expect(board.sortedLists[1].cards.count == 1)
        undo.undo()
        #expect(board.sortedLists[0].cards.count == 1)
        #expect(board.sortedLists[1].cards.isEmpty)
    }

    @Test func undoReversesSeveralStepsInOrder() throws {
        let (board, editor, plain, undo, _) = try makeEditor()
        let list = try plain.addList(title: "A")
                try step(undo) { try editor.addCard(text: "One", to: list) }
        try step(undo) { try editor.addCard(text: "Two", to: list) }
        undo.undo()
        #expect(board.sortedLists[0].sortedCards.map(\.text) == ["One"])
        undo.undo()
        #expect(board.sortedLists[0].cards.isEmpty)
        #expect(!undo.canUndo)
    }

    @Test func undoOfAnEditRestoresTheOldText() throws {
        let (board, editor, plain, undo, _) = try makeEditor()
        let list = try plain.addList(title: "A")
        let card = try plain.addCard(text: "Old", to: list)
                try step(undo) { try editor.apply(.editCard(id: card.id, text: "New", imageFileName: nil)) }
        undo.undo()
        #expect(board.sortedLists[0].sortedCards[0].text == "Old")
    }

    @Test func aFailedUndoIsReportedNotIgnored() throws {
        let (board, editor, plain, undo, errors) = try makeEditor()
        let list = try plain.addList(title: "A")
        let card = try plain.addCard(text: "X", to: list)
                try step(undo) { try editor.apply(.editCard(id: card.id, text: "Y", imageFileName: nil)) }
        // The card disappears behind the history's back, so its undo cannot apply.
        try plain.apply(.removeCard(id: card.id))
        undo.undo()
        #expect(errors.messages.count == 1)
        #expect(board.sortedLists[0].cards.isEmpty)
    }
}

/// Collects errors reported by undo handlers.
final class ErrorLog {
    var messages: [String] = []
}

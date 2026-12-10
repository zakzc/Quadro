import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct BoardOperationTests {
    private func makeEditor() throws -> (env: TestEnvironment, board: Board, editor: BoardEditor) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Test")
        let editor = BoardEditor(board: board, context: env.container.mainContext, clock: { env.clock.now })
        return (env, board, editor)
    }

    // R6
    @Test func addListAppendsAtTheEnd() throws {
        let (_, board, editor) = try makeEditor()
        _ = try editor.addList(title: "A")
        _ = try editor.addList(title: "B")
        #expect(board.sortedLists.map(\.title) == ["A", "B"])
        #expect(board.sortedLists.map(\.position) == [0, 1])
    }

    @Test func inverseOfAddListRemovesIt() throws {
        let (_, board, editor) = try makeEditor()
        let list = try editor.addList(title: "A")
        _ = try editor.apply(.removeList(id: list.id))
        #expect(board.sortedLists.isEmpty)
    }

    // R7
    @Test func renameListChangesTitleAndInverseRestoresIt() throws {
        let (_, board, editor) = try makeEditor()
        let list = try editor.addList(title: "Old")
        let inverse = try editor.apply(.renameList(id: list.id, title: "New"))
        #expect(board.sortedLists[0].title == "New")
        _ = try editor.apply(inverse)
        #expect(board.sortedLists[0].title == "Old")
    }

    @Test func renameListToBlankIsRejectedAndKeepsTitle() throws {
        let (_, board, editor) = try makeEditor()
        let list = try editor.addList(title: "Keep")
        #expect(throws: BoardEditorError.emptyTitle) {
            try editor.apply(.renameList(id: list.id, title: "   "))
        }
        #expect(board.sortedLists[0].title == "Keep")
    }

    @Test func removeListInverseRestoresListWithItsCardsInOrder() throws {
        let (_, board, editor) = try makeEditor()
        _ = try editor.addList(title: "First")
        let list = try editor.addList(title: "Second")
        let one = try editor.addCard(text: "one", to: list)
        let two = try editor.addCard(text: "two", to: list)
        let inverse = try editor.apply(.removeList(id: list.id))
        #expect(board.sortedLists.map(\.title) == ["First"])
        _ = try editor.apply(inverse)
        #expect(board.sortedLists.map(\.title) == ["First", "Second"])
        let restored = board.sortedLists[1]
        #expect(restored.id == list.id)
        #expect(restored.sortedCards.map(\.id) == [one.id, two.id])
        #expect(restored.sortedCards.map(\.text) == ["one", "two"])
    }

    // R8
    @Test func addCardAppendsWithTrimmedText() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        _ = try editor.addCard(text: "  first ", to: list)
        _ = try editor.addCard(text: "second", to: list)
        #expect(list.sortedCards.map(\.text) == ["first", "second"])
        #expect(list.sortedCards.map(\.position) == [0, 1])
    }

    // R12
    @Test func cardWithoutTextAndImageIsDiscarded() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        #expect(throws: BoardEditorError.emptyCard) {
            try editor.addCard(text: "   ", to: list)
        }
        #expect(list.cards.isEmpty)
    }

    @Test func editingACardToEmptyRemovesItAndInverseRestoresIt() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        let card = try editor.addCard(text: "keep me", to: list)
        let inverse = try editor.apply(.editCard(id: card.id, text: "  ", imageFileName: nil))
        #expect(list.cards.isEmpty)
        _ = try editor.apply(inverse)
        #expect(list.sortedCards.map(\.text) == ["keep me"])
        #expect(list.sortedCards[0].id == card.id)
    }

    @Test func editingACardWithAnImageButNoTextKeepsIt() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        let card = try editor.addCard(text: "x", to: list)
        _ = try editor.apply(.editCard(id: card.id, text: "", imageFileName: "pic.png"))
        #expect(list.sortedCards.count == 1)
        #expect(list.sortedCards[0].imageFileName == "pic.png")
    }

    // R13
    @Test func removeCardInverseRestoresItAtTheSamePosition() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        let a = try editor.addCard(text: "a", to: list)
        let b = try editor.addCard(text: "b", to: list)
        let c = try editor.addCard(text: "c", to: list)
        let inverse = try editor.apply(.removeCard(id: b.id))
        #expect(list.sortedCards.map(\.text) == ["a", "c"])
        #expect(list.sortedCards.map(\.position) == [0, 1])
        _ = try editor.apply(inverse)
        #expect(list.sortedCards.map(\.id) == [a.id, b.id, c.id])
        #expect(list.sortedCards.map(\.position) == [0, 1, 2])
    }

    @Test func operationOnMissingTargetThrowsNamedError() throws {
        let (_, _, editor) = try makeEditor()
        let missing = UUID()
        #expect(throws: BoardEditorError.cardNotFound(missing)) {
            try editor.apply(.removeCard(id: missing))
        }
        #expect(throws: BoardEditorError.listNotFound(missing)) {
            try editor.apply(.removeList(id: missing))
        }
    }
}

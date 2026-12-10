import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct CardMovementTests {
    /// A board with lists A (cards a1, a2, a3), B (b1) and C (empty).
    private func makeBoard() throws -> (board: Board, editor: BoardEditor, cards: [String: Card]) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Test")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let a = try editor.addList(title: "A"), b = try editor.addList(title: "B")
        _ = try editor.addList(title: "C")
        var cards: [String: Card] = [:]
        for text in ["a1", "a2", "a3"] { cards[text] = try editor.addCard(text: text, to: a) }
        cards["b1"] = try editor.addCard(text: "b1", to: b)
        return (board, editor, cards)
    }

    private func id(_ cards: [String: Card], _ name: String) throws -> UUID {
        try #require(cards[name]).id
    }

    // R31
    @Test func upMovesOneStepTowardTheTopOfItsList() throws {
        let (board, editor, cards) = try makeBoard()
        let operation = try #require(CardMovement.operation(moving: try id(cards, "a2"), .up, on: board))
        try editor.apply(operation)
        #expect(board.sortedLists[0].sortedCards.map(\.text) == ["a2", "a1", "a3"])
    }

    @Test func downMovesOneStepTowardTheBottomOfItsList() throws {
        let (board, editor, cards) = try makeBoard()
        let operation = try #require(CardMovement.operation(moving: try id(cards, "a2"), .down, on: board))
        try editor.apply(operation)
        #expect(board.sortedLists[0].sortedCards.map(\.text) == ["a1", "a3", "a2"])
    }

    @Test func upOnTheFirstAndDownOnTheLastCardDoNothing() throws {
        let (board, _, cards) = try makeBoard()
        #expect(CardMovement.operation(moving: (try id(cards, "a1")), .up, on: board) == nil)
        #expect(CardMovement.operation(moving: (try id(cards, "a3")), .down, on: board) == nil)
    }

    @Test func rightMovesToTheNextListKeepingItsIndex() throws {
        let (board, editor, cards) = try makeBoard()
        let operation = try #require(CardMovement.operation(moving: try id(cards, "a3"), .right, on: board))
        try editor.apply(operation)
        // Index 2 does not exist in B (one card), so the card goes to the end.
        #expect(board.sortedLists[1].sortedCards.map(\.text) == ["b1", "a3"])
        #expect(board.sortedLists[0].sortedCards.map(\.text) == ["a1", "a2"])
    }

    @Test func leftMovesToThePreviousListAndIntoAnEmptyListWorks() throws {
        let (board, editor, cards) = try makeBoard()
        let right = try #require(CardMovement.operation(moving: try id(cards, "b1"), .right, on: board))
        try editor.apply(right)
        #expect(board.sortedLists[2].sortedCards.map(\.text) == ["b1"])
        let left = try #require(CardMovement.operation(moving: try id(cards, "b1"), .left, on: board))
        try editor.apply(left)
        #expect(board.sortedLists[1].sortedCards.map(\.text) == ["b1"])
    }

    @Test func leftFromTheFirstListAndRightFromTheLastDoNothing() throws {
        let (board, editor, cards) = try makeBoard()
        #expect(CardMovement.operation(moving: (try id(cards, "a1")), .left, on: board) == nil)
        let toC = try #require(CardMovement.operation(moving: try id(cards, "b1"), .right, on: board))
        try editor.apply(toC)
        #expect(CardMovement.operation(moving: (try id(cards, "b1")), .right, on: board) == nil)
    }

    @Test func anUnknownCardGivesNoOperation() throws {
        let (board, _, _) = try makeBoard()
        #expect(CardMovement.operation(moving: UUID(), .up, on: board) == nil)
    }
}

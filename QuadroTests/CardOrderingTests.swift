import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct CardOrderingTests {
    private func makeEditor() throws -> (env: TestEnvironment, board: Board, editor: BoardEditor) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard()
        return (env, board, BoardEditor(board: board, context: env.container.mainContext))
    }

    // MARK: pure geometry

    @Test func insertionIndexCountsMidpointsAbovePointer() {
        #expect(CardOrdering.insertionIndex(pointer: 0, midpoints: [20, 70, 120]) == 0)
        #expect(CardOrdering.insertionIndex(pointer: 45, midpoints: [20, 70, 120]) == 1)
        #expect(CardOrdering.insertionIndex(pointer: 200, midpoints: [20, 70, 120]) == 3)
        #expect(CardOrdering.insertionIndex(pointer: 50, midpoints: []) == 0)
    }

    @Test func placeholderShiftIsRemovedFromCardsBelowIt() {
        let frames = [CGRect(x: 0, y: 0, width: 10, height: 40), CGRect(x: 0, y: 90, width: 10, height: 40)]
        // A 50-point placeholder sits between the two cards, so the second one is displaced by 50.
        let midpoints = CardOrdering.midpoints(of: frames, axis: .vertical, placeholderIndex: 1, placeholderSize: 50)
        #expect(midpoints == [20, 60])
        #expect(CardOrdering.midpoints(of: frames, axis: .vertical, placeholderIndex: nil, placeholderSize: 0) == [20, 110])
    }

    // MARK: moving cards and lists

    @Test func moveCardWithinListAndInverseRestoresOrder() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        let a = try editor.addCard(text: "a", to: list)
        _ = try editor.addCard(text: "b", to: list)
        _ = try editor.addCard(text: "c", to: list)
        let inverse = try editor.apply(.moveCard(id: a.id, toListID: list.id, at: 2))
        #expect(list.sortedCards.map(\.text) == ["b", "c", "a"])
        #expect(list.sortedCards.map(\.position) == [0, 1, 2])
        try editor.apply(inverse)
        #expect(list.sortedCards.map(\.text) == ["a", "b", "c"])
    }

    @Test func moveCardAcrossListsRenumbersBothAndInverseRestores() throws {
        let (_, _, editor) = try makeEditor()
        let first = try editor.addList(title: "First")
        let second = try editor.addList(title: "Second")
        _ = try editor.addCard(text: "a", to: first)
        let b = try editor.addCard(text: "b", to: first)
        _ = try editor.addCard(text: "c", to: first)
        _ = try editor.addCard(text: "x", to: second)
        let inverse = try editor.apply(.moveCard(id: b.id, toListID: second.id, at: 0))
        #expect(first.sortedCards.map(\.text) == ["a", "c"])
        #expect(first.sortedCards.map(\.position) == [0, 1])
        #expect(second.sortedCards.map(\.text) == ["b", "x"])
        #expect(second.sortedCards.map(\.position) == [0, 1])
        #expect(b.list?.id == second.id)
        try editor.apply(inverse)
        #expect(first.sortedCards.map(\.text) == ["a", "b", "c"])
        #expect(second.sortedCards.map(\.text) == ["x"])
    }

    @Test func moveCardIndexBeyondTheEndIsClampedToTheEnd() throws {
        let (_, _, editor) = try makeEditor()
        let first = try editor.addList(title: "First")
        let second = try editor.addList(title: "Second")
        let a = try editor.addCard(text: "a", to: first)
        _ = try editor.addCard(text: "x", to: second)
        try editor.apply(.moveCard(id: a.id, toListID: second.id, at: 99))
        #expect(second.sortedCards.map(\.text) == ["x", "a"])
    }

    @Test func moveCardToMissingListFailsAndChangesNothing() throws {
        let (_, _, editor) = try makeEditor()
        let list = try editor.addList(title: "L")
        let a = try editor.addCard(text: "a", to: list)
        let missing = UUID()
        #expect(throws: BoardEditorError.listNotFound(missing)) {
            try editor.apply(.moveCard(id: a.id, toListID: missing, at: 0))
        }
        #expect(list.sortedCards.map(\.text) == ["a"])
    }

    @Test func moveListReordersAndInverseRestores() throws {
        let (_, board, editor) = try makeEditor()
        let a = try editor.addList(title: "A")
        _ = try editor.addList(title: "B")
        _ = try editor.addList(title: "C")
        let inverse = try editor.apply(.moveList(id: a.id, to: 2))
        #expect(board.sortedLists.map(\.title) == ["B", "C", "A"])
        #expect(board.sortedLists.map(\.position) == [0, 1, 2])
        try editor.apply(inverse)
        #expect(board.sortedLists.map(\.title) == ["A", "B", "C"])
    }

    // MARK: drag state (R14, R17, R18)

    @Test func droppingACardOverAListProducesAMoveToThePlaceholderIndex() {
        let controller = DragController()
        let card = UUID(), list = UUID()
        controller.begin(.card(card))
        controller.hoverCard(listID: list, index: 1)
        #expect(controller.cardTarget == DragController.CardTarget(listID: list, index: 1))
        #expect(controller.drop() == .moveCard(id: card, toListID: list, at: 1))
        #expect(!controller.isDragging)
        #expect(controller.cardTarget == nil)
    }

    @Test func droppingOutsideAnyListChangesNothing() {
        let controller = DragController()
        controller.begin(.card(UUID()))
        controller.hoverCard(listID: UUID(), index: 0)
        controller.leaveCardTarget()
        #expect(controller.drop() == nil)
        #expect(!controller.isDragging)
    }

    @Test func cancelClearsTheDragWithoutAnOperation() {
        let controller = DragController()
        controller.begin(.card(UUID()))
        controller.hoverCard(listID: UUID(), index: 0)
        controller.cancel()
        #expect(!controller.isDragging)
        #expect(controller.cardTarget == nil)
        #expect(controller.drop() == nil)
    }

    @Test func droppingAListProducesAMoveList() {
        let controller = DragController()
        let list = UUID()
        controller.begin(.list(list))
        controller.hoverList(index: 2)
        #expect(controller.drop() == .moveList(id: list, to: 2))
    }

    @Test func hoveringWithTheWrongKindOfItemIsIgnored() {
        let controller = DragController()
        controller.begin(.list(UUID()))
        controller.hoverCard(listID: UUID(), index: 0)
        #expect(controller.cardTarget == nil)
    }

    // MARK: auto-scroll (R16)

    @Test func autoScrollVelocityPointsTowardTheNearEdgeAndGrowsCloserToIt() {
        let edge = AutoScroll(threshold: 50, maxSpeed: 20)
        #expect(edge.velocity(pointer: 500, lower: 0, upper: 1000) == 0)
        #expect(edge.velocity(pointer: 25, lower: 0, upper: 1000) < 0)
        #expect(edge.velocity(pointer: 975, lower: 0, upper: 1000) > 0)
        #expect(edge.velocity(pointer: 10, lower: 0, upper: 1000) < edge.velocity(pointer: 40, lower: 0, upper: 1000))
        #expect(edge.velocity(pointer: -500, lower: 0, upper: 1000) == -20)
        #expect(edge.velocity(pointer: 5000, lower: 0, upper: 1000) == 20)
    }
}

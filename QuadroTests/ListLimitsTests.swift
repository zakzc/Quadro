import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct ListLimitsTests {
    private func makeList() throws -> (env: TestEnvironment, board: Board, editor: BoardEditor, list: BoardList) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "B")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        return (env, board, editor, try editor.addList(title: "Doing"))
    }

    // R39
    @Test func aListWithoutALimitShowsNoLimitText() throws {
        let (_, _, editor, list) = try makeList()
        try editor.addCard(text: "a", to: list)
        #expect(list.wipText == nil && !list.isOverWipLimit)
    }

    @Test func aLimitShowsCountOverLimit() throws {
        let (_, _, editor, list) = try makeList()
        try editor.apply(.setWipLimit(id: list.id, limit: 2))
        try editor.addCard(text: "a", to: list)
        #expect(list.wipText == "1/2" && !list.isOverWipLimit)
    }

    @Test func exceedingTheLimitMarksTheListButNeverBlocksAddingOrDropping() throws {
        let (_, board, editor, list) = try makeList()
        let other = try editor.addList(title: "Other")
        let moved = try editor.addCard(text: "m", to: other)
        try editor.apply(.setWipLimit(id: list.id, limit: 1))
        try editor.addCard(text: "a", to: list)
        try editor.addCard(text: "b", to: list)
        try editor.apply(.moveCard(id: moved.id, toListID: list.id, at: 0))
        #expect(list.cardCount == 3 && list.isOverWipLimit && list.wipText == "3/1")
        #expect(board.sortedLists.count == 2)
    }

    @Test func aLimitBelowOneIsRejectedAndTheOldValueKept() throws {
        let (_, _, editor, list) = try makeList()
        try editor.apply(.setWipLimit(id: list.id, limit: 3))
        #expect(throws: BoardEditorError.invalidLimit(0)) { try editor.apply(.setWipLimit(id: list.id, limit: 0)) }
        #expect(list.wipLimit == 3)
    }

    @Test func removingTheLimitAndUndoingBothWork() throws {
        let (_, _, editor, list) = try makeList()
        try editor.apply(.setWipLimit(id: list.id, limit: 3))
        let inverse = try editor.apply(.setWipLimit(id: list.id, limit: nil))
        #expect(list.wipLimit == nil)
        try editor.apply(inverse)
        #expect(list.wipLimit == 3)
    }

    @Test func archivedCardsDoNotCountTowardsTheLimit() throws {
        let (_, _, editor, list) = try makeList()
        try editor.apply(.setWipLimit(id: list.id, limit: 1))
        let first = try editor.addCard(text: "a", to: list)
        try editor.addCard(text: "b", to: list)
        #expect(list.isOverWipLimit)
        try editor.apply(.archiveCard(id: first.id))
        #expect(!list.isOverWipLimit)
    }

    // R41
    @Test func collapsingAKanbanListPersistsAndRestores() throws {
        let (env, board, editor, list) = try makeList()
        try editor.setCollapsed(list, true)
        #expect(try env.store.activeBoards().first?.sortedLists.first?.isCollapsed == true)
        try editor.setCollapsed(list, false)
        #expect(!board.sortedLists[0].isCollapsed)
    }

    // R46
    @Test func theCardCountIgnoresArchivedCards() throws {
        let (_, _, editor, list) = try makeList()
        let card = try editor.addCard(text: "a", to: list)
        try editor.addCard(text: "b", to: list)
        #expect(list.cardCount == 2)
        try editor.apply(.archiveCard(id: card.id))
        #expect(list.cardCount == 1)
    }

    @Test func duplicatingABoardKeepsLimitsAndCollapsedLists() throws {
        let (env, board, editor, list) = try makeList()
        try editor.apply(.setWipLimit(id: list.id, limit: 4))
        try editor.setCollapsed(list, true)
        let copy = try env.store.duplicate(board)
        #expect(copy.sortedLists[0].wipLimit == 4 && copy.sortedLists[0].isCollapsed)
    }
}

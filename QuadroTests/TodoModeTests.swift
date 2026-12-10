import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct TodoModeTests {
    // R19
    @Test func aTodoBoardStartsWithTodoDoingAndDoneInOrder() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Chores", mode: .todo)
        #expect(board.mode == .todo)
        #expect(board.sortedLists.map(\.title) == ["Todo", "Doing", "Done"])
        #expect(board.sortedLists.map(\.kind) == [.todo, .doing, .done])
        #expect(board.sortedLists.map(\.position) == [0, 1, 2])
    }

    @Test func aKanbanBoardStartsWithNoLists() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Free")
        #expect(board.mode == .freeLists)
        #expect(board.lists.isEmpty)
    }

    @Test func theTodoListsAreSavedAndSurviveARefetch() throws {
        let env = try TestEnvironment()
        try env.store.createBoard(name: "Chores", mode: .todo)
        let fetched = try env.store.activeBoards()
        #expect(fetched.first?.sortedLists.map(\.title) == ["Todo", "Doing", "Done"])
    }

    // R19: the three lists are fixed
    @Test func aTodoBoardRejectsAddingRenamingRemovingAndMovingLists() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Chores", mode: .todo)
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let doing = board.sortedLists[1]
        #expect(throws: BoardEditorError.fixedLists) { try editor.addList(title: "Extra") }
        #expect(throws: BoardEditorError.fixedLists) { try editor.apply(.renameList(id: doing.id, title: "WIP")) }
        #expect(throws: BoardEditorError.fixedLists) { try editor.apply(.removeList(id: doing.id)) }
        #expect(throws: BoardEditorError.fixedLists) { try editor.apply(.moveList(id: doing.id, to: 0)) }
        #expect(board.sortedLists.map(\.title) == ["Todo", "Doing", "Done"])
    }

    @Test func cardsStillMoveBetweenTheFixedLists() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Chores", mode: .todo)
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let card = try editor.addCard(text: "Task", to: board.sortedLists[0])
        try editor.apply(.moveCard(id: card.id, toListID: board.sortedLists[2].id, at: 0))
        #expect(board.sortedLists[2].cards.count == 1)
    }

    // R22
    @Test func duplicatingATodoBoardKeepsItsTypeAndListKinds() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Chores", mode: .todo)
        let copy = try env.store.duplicate(board)
        #expect(copy.mode == .todo)
        #expect(copy.sortedLists.map(\.kind) == [.todo, .doing, .done])
    }

    // R20
    @Test func doneStartsExpandedAndTheCollapsedStatePersists() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Chores", mode: .todo)
        #expect(!board.isDoneCollapsed)
        try env.store.setDoneCollapsed(board, true)
        let fetched = try #require(env.store.activeBoards().first)
        #expect(fetched.isDoneCollapsed)
        try env.store.setDoneCollapsed(board, false)
        #expect(!board.isDoneCollapsed)
    }

    // R21: the count of Done stays right whether or not it is collapsed.
    @Test func movingACardIntoDoneIncrementsItsCount() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Chores", mode: .todo)
        try env.store.setDoneCollapsed(board, true)
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let card = try editor.addCard(text: "Task", to: board.sortedLists[0])
        let done = board.sortedLists[2]
        try editor.apply(.moveCard(id: card.id, toListID: done.id, at: done.cards.count))
        #expect(done.cards.count == 1)
    }
}

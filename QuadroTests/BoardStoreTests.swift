import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct BoardStoreTests {
    // R1
    @Test func createBoardUsesDefaultName() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard()
        #expect(board.name == "Untitled board")
        #expect(board.mode == .freeLists)
        #expect(try env.store.activeBoards().count == 1)
    }

    @Test func createBoardKeepsGivenNameTrimmed() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "  Roadmap  ")
        #expect(board.name == "Roadmap")
    }

    // R2
    @Test func renameChangesNameAndBlankNameIsRejected() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "A")
        try env.store.rename(board, to: "B")
        #expect(board.name == "B")
        try env.store.rename(board, to: "   ")
        #expect(board.name == "B")
    }

    @Test func favoriteToggles() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard()
        try env.store.setFavorite(board, true)
        #expect(board.isFavorite)
        try env.store.setFavorite(board, false)
        #expect(!board.isFavorite)
    }

    @Test func duplicateCopiesListsAndCardsAndMode() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "Plan")
        let list = BoardList(title: "Todo", position: 0)
        list.board = board
        let card = Card(text: "Write spec", position: 0)
        card.list = list
        env.container.mainContext.insert(list)
        env.container.mainContext.insert(card)
        let copy = try env.store.duplicate(board)
        #expect(copy.id != board.id)
        #expect(copy.name == "Plan copy")
        #expect(copy.mode == board.mode)
        #expect(copy.sortedLists.map(\.title) == ["Todo"])
        #expect(copy.sortedLists[0].sortedCards.map(\.text) == ["Write spec"])
        #expect(copy.sortedLists[0].id != list.id)
        #expect(board.sortedLists[0].sortedCards.count == 1)
    }

    @Test func deleteMovesToRecentlyDeletedAndRestoreBringsBack() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard()
        try env.store.moveToTrash(board)
        #expect(try env.store.activeBoards().isEmpty)
        #expect(try env.store.trashedBoards().count == 1)
        try env.store.restore(board)
        #expect(try env.store.activeBoards().count == 1)
        #expect(try env.store.trashedBoards().isEmpty)
    }

    @Test func trashedBoardsArePurgedAfterThirtyDays() throws {
        let env = try TestEnvironment()
        let kept = try env.store.createBoard(name: "kept")
        let old = try env.store.createBoard(name: "old")
        try env.store.moveToTrash(old)
        env.clock.advance(days: 29)
        #expect(try env.store.purgeExpired() == 0)
        env.clock.advance(days: 2)
        #expect(try env.store.purgeExpired() == 1)
        #expect(try env.store.trashedBoards().isEmpty)
        #expect(try env.store.activeBoards().map(\.id) == [kept.id])
    }

    @Test func deletePermanentlyRemovesBoardWithItsListsAndCards() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard()
        let list = BoardList(title: "L", position: 0)
        list.board = board
        env.container.mainContext.insert(list)
        try env.store.deletePermanently(board)
        #expect(try env.store.trashedBoards().isEmpty)
        #expect(try env.store.activeBoards().isEmpty)
        let lists = try env.container.mainContext.fetch(FetchDescriptor<BoardList>())
        #expect(lists.isEmpty)
    }

    // R3
    @Test func emptyLibraryHasNoBoards() throws {
        let env = try TestEnvironment()
        #expect(try env.store.activeBoards().isEmpty)
    }

    @Test func favoritesComeFirstThenMostRecentlyUpdated() throws {
        let env = try TestEnvironment()
        let first = try env.store.createBoard(name: "first")
        env.clock.advance(days: 1)
        let second = try env.store.createBoard(name: "second")
        env.clock.advance(days: 1)
        let third = try env.store.createBoard(name: "third")
        try env.store.setFavorite(first, true)
        #expect(try env.store.activeBoards().map(\.id) == [first.id, third.id, second.id])
    }
}

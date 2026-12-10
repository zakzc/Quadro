import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct ArchiveDuplicateTests {
    private func makeBoard() throws -> (board: Board, editor: BoardEditor, list: BoardList, cards: [Card]) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "B")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let list = try editor.addList(title: "A")
        let cards = try ["one", "two", "three"].map { try editor.addCard(text: $0, to: list) }
        return (board, editor, list, cards)
    }

    // R40
    @Test func anArchivedCardLeavesTheBoardAndRestoreReturnsItToItsPlace() throws {
        let (_, editor, list, cards) = try makeBoard()
        let inverse = try editor.apply(.archiveCard(id: cards[1].id))
        #expect(list.sortedCards.map(\.text) == ["one", "three"])
        #expect(list.sortedCards.map(\.position) == [0, 1])
        try editor.apply(inverse)
        #expect(list.sortedCards.map(\.text) == ["one", "two", "three"])
    }

    @Test func anArchivedCardStaysInTheLibraryUntilDeletedForGood() throws {
        let (_, editor, list, cards) = try makeBoard()
        try editor.apply(.archiveCard(id: cards[0].id))
        #expect(list.cards.count == 3 && list.cardCount == 2)
        try editor.apply(.removeCard(id: cards[0].id))
        #expect(list.cards.count == 2)
    }

    @Test func archivingAListTakesItsCardsAndRestoreBringsThemBack() throws {
        let (board, editor, list, _) = try makeBoard()
        let second = try editor.addList(title: "B")
        let inverse = try editor.apply(.archiveList(id: list.id))
        #expect(board.sortedLists.map(\.title) == ["B"])
        #expect(board.archivedLists.map(\.title) == ["A"])
        #expect(BoardStats(board: board, now: .now).total == 0)
        try editor.apply(inverse)
        #expect(board.sortedLists.map(\.title) == ["A", "B"])
        #expect(list.cardCount == 3)
        #expect(second.position == 1)
    }

    @Test func archivedItemsSurviveARefetch() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "B")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let list = try editor.addList(title: "A")
        let card = try editor.addCard(text: "x", to: list)
        try editor.apply(.archiveCard(id: card.id))
        let fetched = try #require(env.store.activeBoards().first)
        #expect(fetched.sortedLists[0].cardCount == 0 && fetched.sortedLists[0].cards.count == 1)
    }

    @Test func aTodoBoardCannotArchiveItsFixedLists() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "T", mode: .todo)
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        #expect(throws: BoardEditorError.fixedLists) { try editor.apply(.archiveList(id: board.sortedLists[0].id)) }
    }

    // R42
    @Test func duplicatingACardInsertsACopyRightAfterItWithEverything() throws {
        let (board, editor, list, cards) = try makeBoard()
        let labelID = UUID()
        try editor.apply(.addLabel(LabelSnapshot(id: labelID, name: "L", colorName: "red")))
        var details = CardDetails()
        details.notes = "n"; details.isCover = true; details.colorName = "blue"; details.labelIDs = [labelID]
        details.dueDate = Date(timeIntervalSince1970: 1_800_000_000)
        details.checklist = [ChecklistEntry(text: "step", isDone: true)]
        try editor.apply(.setCardDetails(id: cards[0].id, details))
        try editor.apply(.editCard(id: cards[0].id, text: "one", imageFileName: "pic.png"))
        let copy = try editor.duplicateCard(cards[0].id)
        #expect(list.sortedCards.map(\.text) == ["one", "one", "two", "three"])
        #expect(list.sortedCards[1].id == copy.id && copy.id != cards[0].id)
        #expect(copy.imageFileName == "pic.png")
        let copied = BoardEditor.details(of: copy)
        #expect(copied.notes == "n" && copied.isCover && copied.colorName == "blue" && copied.labelIDs == [labelID])
        #expect(copied.checklist.map(\.text) == ["step"] && copied.checklist[0].id != details.checklist[0].id)
        #expect(copied.checklist[0].isDone)
        #expect(board.labels.count == 1)
    }

    @Test func undoingADuplicateRemovesTheCopy() throws {
        let (_, editor, list, cards) = try makeBoard()
        let undo = UndoManager()
        undo.groupsByEvent = false
        var tracked = editor
        tracked.undoManager = undo
        undo.beginUndoGrouping()
        _ = try tracked.duplicateCard(cards[2].id)
        undo.endUndoGrouping()
        undo.undo()
        #expect(list.sortedCards.map(\.text) == ["one", "two", "three"])
    }

    @Test func duplicatingAListInsertsACopyAfterItWithItsCards() throws {
        let (board, editor, list, _) = try makeBoard()
        _ = try editor.addList(title: "Z")
        try editor.apply(.setWipLimit(id: list.id, limit: 5))
        let copy = try editor.duplicateList(list.id)
        #expect(board.sortedLists.map(\.title) == ["A", "A copy", "Z"])
        #expect(copy.sortedCards.map(\.text) == ["one", "two", "three"])
        #expect(copy.wipLimit == 5)
        #expect(Set(copy.cards.map(\.id)).isDisjoint(with: Set(list.cards.map(\.id))))
    }

    @Test func aTodoBoardCannotDuplicateItsLists() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "T", mode: .todo)
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        #expect(throws: BoardEditorError.fixedLists) { try editor.duplicateList(board.sortedLists[0].id) }
    }

    @Test func duplicatingAMissingCardIsReported() throws {
        let (_, editor, _, _) = try makeBoard()
        let id = UUID()
        #expect(throws: BoardEditorError.cardNotFound(id)) { try editor.duplicateCard(id) }
    }
}

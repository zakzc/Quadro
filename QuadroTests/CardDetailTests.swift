import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct CardDetailTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let yesterday = Date(timeIntervalSince1970: 1_800_000_000 - 86_400)
    private let tomorrow = Date(timeIntervalSince1970: 1_800_000_000 + 86_400)

    private func makeKanban() throws -> (board: Board, editor: BoardEditor, card: Card) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "K")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let list = try editor.addList(title: "A")
        return (board, editor, try editor.addCard(text: "Card", to: list))
    }

    private func makeTodo() throws -> (board: Board, editor: BoardEditor, card: Card) {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "T", mode: .todo)
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        return (board, editor, try editor.addCard(text: "Card", to: board.sortedLists[0]))
    }

    // R33
    @Test func aLabelIsDefinedOnTheBoardAndReusedByManyCards() throws {
        let (board, editor, card) = try makeKanban()
        let other = try editor.addCard(text: "Other", to: board.sortedLists[0])
        let id = UUID()
        try editor.apply(.addLabel(LabelSnapshot(id: id, name: "Bug", colorName: "red")))
        for target in [card, other] {
            var details = CardDetails(); details.labelIDs = [id]
            try editor.apply(.setCardDetails(id: target.id, details))
        }
        #expect(board.labels.count == 1)
        #expect(card.labels.map(\.name) == ["Bug"] && other.labels.map(\.name) == ["Bug"])
    }

    @Test func deletingALabelRemovesItFromEveryCardAndUndoBringsItBack() throws {
        let (board, editor, card) = try makeKanban()
        let id = UUID()
        try editor.apply(.addLabel(LabelSnapshot(id: id, name: "Bug", colorName: "red")))
        var details = CardDetails(); details.labelIDs = [id]
        try editor.apply(.setCardDetails(id: card.id, details))
        let inverse = try editor.apply(.removeLabel(id: id))
        #expect(board.labels.isEmpty && card.labels.isEmpty)
        try editor.apply(inverse)
        #expect(card.labels.map(\.id) == [id])
    }

    @Test func aLabelNeedsAKnownColorButNotAName() throws {
        let (board, editor, _) = try makeKanban()
        try editor.apply(.addLabel(LabelSnapshot(id: UUID(), name: "", colorName: "green")))
        #expect(board.labels.first?.name == "")
        #expect(throws: BoardEditorError.invalidColor("plaid")) {
            try editor.apply(.addLabel(LabelSnapshot(id: UUID(), name: "x", colorName: "plaid")))
        }
    }

    @Test func everyLabelColorHasItsOwnSymbolSoColorIsNotTheOnlyCue() {
        #expect(Set(TagColor.allCases.map(\.symbol)).count == 8)
    }

    // R34
    @Test func aPastDueDateIsOverdueOnAKanbanBoardWhateverTheList() throws {
        let (_, editor, card) = try makeKanban()
        var details = CardDetails(); details.dueDate = yesterday
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.dueState(now: now) == .overdue)
        details.dueDate = tomorrow
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.dueState(now: now) == .upcoming)
    }

    @Test func aCardWithoutADueDateHasNoDueState() throws {
        let (_, _, card) = try makeKanban()
        #expect(card.dueState(now: now) == .none)
    }

    @Test func onATodoBoardOverdueAppliesInTodoAndDoingButNotInDone() throws {
        let (board, editor, card) = try makeTodo()
        var details = CardDetails(); details.dueDate = yesterday
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.dueState(now: now) == .overdue)
        try editor.apply(.moveCard(id: card.id, toListID: board.sortedLists[1].id, at: 0))
        #expect(card.dueState(now: now) == .overdue)
        try editor.apply(.moveCard(id: card.id, toListID: board.sortedLists[2].id, at: 0))
        #expect(card.dueState(now: now) == .upcoming)
        try editor.apply(.moveCard(id: card.id, toListID: board.sortedLists[0].id, at: 0))
        #expect(card.dueState(now: now) == .overdue)
    }

    // R35
    @Test func checklistProgressCountsCheckedItemsAndCompletesWhenAllAreChecked() throws {
        let (_, editor, card) = try makeKanban()
        var details = CardDetails()
        details.checklist = [ChecklistEntry(text: "a"), ChecklistEntry(text: "b", isDone: true)]
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.checklistProgress.done == 1 && card.checklistProgress.total == 2)
        #expect(!card.isChecklistComplete)
        details.checklist[0].isDone = true
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.isChecklistComplete)
    }

    @Test func anEmptyChecklistIsNotComplete() throws {
        let (_, _, card) = try makeKanban()
        #expect(!card.isChecklistComplete)
    }

    // R36
    @Test func theCoverFlagIsKeptAndCleared() throws {
        let (_, editor, card) = try makeKanban()
        var details = CardDetails(); details.isCover = true
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.isCover)
        details.isCover = false
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(!card.isCover)
    }

    // R37
    @Test func blankChecklistItemsAreIgnoredAndInvalidDatesAndColorsKeepThePreviousValue() throws {
        let (_, editor, card) = try makeKanban()
        var good = CardDetails()
        good.dueDate = tomorrow; good.colorName = "blue"
        good.checklist = [ChecklistEntry(text: "keep")]
        try editor.apply(.setCardDetails(id: card.id, good))
        var bad = good
        bad.dueDate = Date(timeIntervalSince1970: -5_000_000_000)
        bad.colorName = "plaid"
        bad.checklist.append(ChecklistEntry(text: "   "))
        try editor.apply(.setCardDetails(id: card.id, bad))
        #expect(card.dueDate == tomorrow)
        #expect(card.colorName == "blue")
        #expect(card.sortedChecklist.map(\.text) == ["keep"])
    }

    // R30 and R32: details survive undo and delete/restore
    @Test func theInverseOfSettingDetailsRestoresThePreviousOnes() throws {
        let (_, editor, card) = try makeKanban()
        var details = CardDetails(); details.notes = "Hello"; details.colorName = "red"
        let inverse = try editor.apply(.setCardDetails(id: card.id, details))
        #expect(card.notes == "Hello")
        try editor.apply(inverse)
        #expect(card.notes == "" && card.colorName == nil)
    }

    @Test func deletingACardAndUndoingRestoresAllItsDetails() throws {
        let (board, editor, card) = try makeKanban()
        let labelID = UUID()
        try editor.apply(.addLabel(LabelSnapshot(id: labelID, name: "L", colorName: "teal")))
        var details = CardDetails()
        details.notes = "n"; details.dueDate = tomorrow; details.isCover = true; details.colorName = "pink"
        details.labelIDs = [labelID]; details.checklist = [ChecklistEntry(text: "x", isDone: true)]
        try editor.apply(.setCardDetails(id: card.id, details))
        let inverse = try editor.apply(.removeCard(id: card.id))
        try editor.apply(inverse)
        let restored = try #require(board.sortedLists[0].sortedCards.first)
        #expect(BoardEditor.details(of: restored) == details)
    }

    // R47
    @Test(arguments: Palette.allCases, TagColor.allCases)
    func cardTextKeepsAtLeast4Point5ToOneOnATintedCard(palette: Palette, color: TagColor) {
        let look = CardAppearance.make(colorName: color.rawValue, palette: palette, isGray: false)
        #expect(Palette.contrast(look.textHex, look.backgroundHex) >= 4.5)
        #expect(look.backgroundHex != palette.cardHex)
    }

    @Test func aCardWithoutAColorUsesThePaletteCardSurface() {
        let look = CardAppearance.make(colorName: nil, palette: .sepia, isGray: false)
        #expect(look.backgroundHex == Palette.sepia.cardHex)
    }

    // R48
    @Test(arguments: Palette.allCases, TagColor.allCases)
    func aGrayCardHasEqualRedGreenAndBlueAndKeepsContrast(palette: Palette, color: TagColor) {
        let look = CardAppearance.make(colorName: color.rawValue, palette: palette, isGray: true)
        #expect((look.backgroundHex >> 16) & 0xFF == (look.backgroundHex >> 8) & 0xFF)
        #expect((look.backgroundHex >> 8) & 0xFF == look.backgroundHex & 0xFF)
        #expect(Palette.contrast(look.textHex, look.backgroundHex) >= 4.5)
    }

    @Test func movingACardIntoAndOutOfDoneChangesOnlyHowItIsShown() throws {
        let (board, editor, card) = try makeTodo()
        var details = CardDetails(); details.colorName = "green"
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(!card.isInDoneOfTodoBoard)
        try editor.apply(.moveCard(id: card.id, toListID: board.sortedLists[2].id, at: 0))
        #expect(card.isInDoneOfTodoBoard)
        #expect(card.colorName == "green")
        try editor.apply(.moveCard(id: card.id, toListID: board.sortedLists[0].id, at: 0))
        #expect(!card.isInDoneOfTodoBoard)
        #expect(card.colorName == "green")
    }

    @Test func aDoneListOnAKanbanBoardIsNotGray() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "K")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let done = try editor.addList(title: "Done", kind: .done)
        let card = try editor.addCard(text: "x", to: done)
        #expect(!card.isInDoneOfTodoBoard)
    }
}

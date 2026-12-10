import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct SearchFilterTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// A board with cards: "Café menu" (notes "Brunch"), "Invoice" (checklist "Send PDF"), "Late" (overdue), "Soon" (due in 2 days).
    private func makeBoard() throws -> (board: Board, editor: BoardEditor, cards: [String: Card]) {
        let env = try TestEnvironment(now: now)
        let board = try env.store.createBoard(name: "B")
        let editor = BoardEditor(board: board, context: env.container.mainContext)
        let list = try editor.addList(title: "A")
        var cards: [String: Card] = [:]
        for text in ["Café menu", "Invoice", "Late", "Soon"] { cards[text] = try editor.addCard(text: text, to: list) }
        func set(_ name: String, _ change: (inout CardDetails) -> Void) throws {
            guard let card = cards[name] else { return }
            var details = BoardEditor.details(of: card)
            change(&details)
            try editor.apply(.setCardDetails(id: card.id, details))
        }
        try set("Café menu") { $0.notes = "Brunch plan" }
        try set("Invoice") { $0.checklist = [ChecklistEntry(text: "Send PDF")] }
        try set("Late") { $0.dueDate = Date(timeIntervalSince1970: 1_800_000_000 - 86_400) }
        try set("Soon") { $0.dueDate = Date(timeIntervalSince1970: 1_800_000_000 + 2 * 86_400) }
        return (board, editor, cards)
    }

    private func matches(_ filter: CardFilter, in board: Board) -> [String] {
        board.sortedLists.flatMap(\.sortedCards).filter { filter.matches($0, now: now) }.map(\.text)
    }

    // R38
    @Test func anEmptyFilterMatchesEveryCardAndIsNotActive() throws {
        let (board, _, _) = try makeBoard()
        #expect(!CardFilter().isActive)
        #expect(matches(CardFilter(), in: board).count == 4)
    }

    @Test func searchMatchesTitleDescriptionAndChecklistText() throws {
        let (board, _, _) = try makeBoard()
        #expect(matches(CardFilter(query: "invoice"), in: board) == ["Invoice"])
        #expect(matches(CardFilter(query: "brunch"), in: board) == ["Café menu"])
        #expect(matches(CardFilter(query: "pdf"), in: board) == ["Invoice"])
    }

    @Test func searchIgnoresCaseAndDiacritics() throws {
        let (board, _, _) = try makeBoard()
        #expect(matches(CardFilter(query: "CAFE"), in: board) == ["Café menu"])
        #expect(matches(CardFilter(query: "café"), in: board) == ["Café menu"])
    }

    @Test func aQueryWithOnlySpacesMatchesEverything() throws {
        let (board, _, _) = try makeBoard()
        #expect(matches(CardFilter(query: "   "), in: board).count == 4)
    }

    @Test func labelFilterShowsOnlyCardsWithThatLabel() throws {
        let (board, editor, cards) = try makeBoard()
        let id = UUID()
        try editor.apply(.addLabel(LabelSnapshot(id: id, name: "Bug", colorName: "red")))
        let card = try #require(cards["Late"])
        var details = BoardEditor.details(of: card); details.labelIDs = [id]
        try editor.apply(.setCardDetails(id: card.id, details))
        #expect(matches(CardFilter(labelIDs: [id]), in: board) == ["Late"])
    }

    @Test func dueFiltersFindOverdueAndDueThisWeek() throws {
        let (board, _, _) = try makeBoard()
        #expect(matches(CardFilter(due: .overdue), in: board) == ["Late"])
        #expect(matches(CardFilter(due: .thisWeek), in: board) == ["Soon"])
    }

    @Test func filtersCombine() throws {
        let (board, _, _) = try makeBoard()
        #expect(matches(CardFilter(query: "soon", due: .thisWeek), in: board) == ["Soon"])
        #expect(matches(CardFilter(query: "late", due: .thisWeek), in: board).isEmpty)
    }

    @Test func archivedCardsAreNotCounted() throws {
        let (board, editor, cards) = try makeBoard()
        try editor.apply(.archiveCard(id: try #require(cards["Late"]).id))
        #expect(CardFilter(query: "late").matchCount(in: board, now: now) == 0)
        #expect(CardFilter(query: "e").matchCount(in: board, now: now) == 2)
    }

    // R46
    @Test func boardStatsCountTotalOverdueAndArchived() throws {
        let (board, editor, cards) = try makeBoard()
        let stats = BoardStats(board: board, now: now)
        #expect(stats.total == 4 && stats.overdue == 1 && stats.archived == 0)
        try editor.apply(.archiveCard(id: try #require(cards["Invoice"]).id))
        let after = BoardStats(board: board, now: now)
        #expect(after.total == 3 && after.archived == 1)
    }
}

import Foundation

/// A due-date filter on the board.
enum DueFilter: Equatable, CaseIterable {
    case overdue
    /// Due from now until seven days ahead.
    case thisWeek

    var title: String {
        switch self {
        case .overdue: "Overdue"
        case .thisWeek: "Due this week"
        }
    }
}

/// What the search field and filters show on a board (spec R38). A card must pass every active part.
struct CardFilter: Equatable {
    var query = ""
    /// A card passes when it carries any of these labels; empty means no label filter.
    var labelIDs: Set<UUID> = []
    var due: DueFilter?

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isActive: Bool { !trimmedQuery.isEmpty || !labelIDs.isEmpty || due != nil }

    func matches(_ card: Card, now: Date) -> Bool {
        guard isActive else { return true }
        if !trimmedQuery.isEmpty, !textMatches(card) { return false }
        if !labelIDs.isEmpty, !card.labels.contains(where: { labelIDs.contains($0.id) }) { return false }
        if let due, !dueMatches(card, due, now: now) { return false }
        return true
    }

    /// How many cards on the visible lists pass the filter.
    func matchCount(in board: Board, now: Date) -> Int {
        board.sortedLists.reduce(0) { $0 + $1.sortedCards.filter { matches($0, now: now) }.count }
    }

    /// Case- and diacritic-insensitive search of the title, description and checklist text.
    private func textMatches(_ card: Card) -> Bool {
        let haystacks = [card.text, card.notes] + card.checklistItems.map(\.text)
        return haystacks.contains {
            $0.range(of: trimmedQuery, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    private func dueMatches(_ card: Card, _ filter: DueFilter, now: Date) -> Bool {
        guard let date = card.dueDate else { return false }
        switch filter {
        case .overdue:
            return card.dueState(now: now) == .overdue
        case .thisWeek:
            return card.dueState(now: now) != .overdue && date >= now && date < now.addingTimeInterval(7 * 86_400)
        }
    }
}

/// The counts shown in the board toolbar (spec R46).
struct BoardStats: Equatable {
    let total: Int
    let overdue: Int
    let archived: Int

    init(board: Board, now: Date) {
        let visible = board.sortedLists.flatMap(\.sortedCards)
        total = visible.count
        overdue = visible.filter { $0.dueState(now: now) == .overdue }.count
        let archivedCards = board.sortedLists.flatMap(\.cards).filter(\.isArchived).count
        archived = archivedCards + board.archivedLists.count
    }
}

extension BoardList {
    /// "n/limit" when the list has a work-in-progress limit (spec R39).
    var wipText: String? { wipLimit.map { "\(cardCount)/\($0)" } }

    var isOverWipLimit: Bool {
        guard let wipLimit else { return false }
        return cardCount > wipLimit
    }
}

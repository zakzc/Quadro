import Foundation

/// A direction for moving a card with the keyboard (⌥ + arrow).
enum MoveDirection: Equatable {
    case up, down, left, right
}

/// Turns a keyboard move into a `BoardOperation` (spec R31).
enum CardMovement {
    /// The move of card `id` one step in `direction`, or `nil` when it is already at that edge
    /// or the card is not on the board. Left and right keep the card's index, clamped to the end.
    static func operation(moving id: UUID, _ direction: MoveDirection, on board: Board) -> BoardOperation? {
        let lists = board.sortedLists
        guard let listIndex = lists.firstIndex(where: { $0.cards.contains { $0.id == id } }) else { return nil }
        let list = lists[listIndex]
        let cards = list.sortedCards
        guard let cardIndex = cards.firstIndex(where: { $0.id == id }) else { return nil }
        switch direction {
        case .up:
            return cardIndex > 0 ? .moveCard(id: id, toListID: list.id, at: cardIndex - 1) : nil
        case .down:
            return cardIndex < cards.count - 1 ? .moveCard(id: id, toListID: list.id, at: cardIndex + 1) : nil
        case .left:
            return listIndex > 0 ? move(id, to: lists[listIndex - 1], keeping: cardIndex) : nil
        case .right:
            return listIndex < lists.count - 1 ? move(id, to: lists[listIndex + 1], keeping: cardIndex) : nil
        }
    }

    private static func move(_ id: UUID, to list: BoardList, keeping index: Int) -> BoardOperation {
        .moveCard(id: id, toListID: list.id, at: min(index, list.cards.count))
    }
}

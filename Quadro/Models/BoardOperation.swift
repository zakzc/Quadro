import Foundation

/// The saved state of a card, enough to bring it back exactly (same id, text, image).
struct CardSnapshot: Equatable {
    let id: UUID
    let text: String
    let imageFileName: String?
    let createdAt: Date
}

/// The saved state of a list with its cards in order.
struct ListSnapshot: Equatable {
    let id: UUID
    let title: String
    let kind: ListKind
    let cards: [CardSnapshot]
}

/// One change to a board. `BoardEditor.apply` performs it and returns its exact inverse,
/// so undo and redo are the same machinery (as in Disegno's `ModelOperation`).
enum BoardOperation: Equatable {
    case addList(ListSnapshot, at: Int)
    case removeList(id: UUID)
    case renameList(id: UUID, title: String)
    case addCard(CardSnapshot, listID: UUID, at: Int)
    case removeCard(id: UUID)
    case editCard(id: UUID, text: String, imageFileName: String?)
    /// `at` is the card's index in the destination list once it has left its old place.
    case moveCard(id: UUID, toListID: UUID, at: Int)
    /// `to` is the list's index among the board's lists once it has left its old place.
    case moveList(id: UUID, to: Int)
}

/// Why a board change could not be made.
enum BoardEditorError: LocalizedError, Equatable {
    case emptyTitle
    case emptyCard
    case listNotFound(UUID)
    case cardNotFound(UUID)

    var errorDescription: String? {
        switch self {
        case .emptyTitle: "A list needs a title."
        case .emptyCard: "A card needs text or an image."
        case .listNotFound(let id): "The list \(id.uuidString) no longer exists on this board."
        case .cardNotFound(let id): "The card \(id.uuidString) no longer exists on this board."
        }
    }
}

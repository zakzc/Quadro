import Foundation

/// The saved state of a card, enough to bring it back exactly (same id, text, image).
struct CardSnapshot: Equatable {
    let id: UUID
    let text: String
    let imageFileName: String?
    let createdAt: Date
    var details = CardDetails()
}

/// The saved state of a label, with the cards that carry it.
struct LabelSnapshot: Equatable {
    let id: UUID
    let name: String
    let colorName: String
    var cardIDs: [UUID] = []
}

/// The saved state of a list with its cards in order.
struct ListSnapshot: Equatable {
    let id: UUID
    let title: String
    let kind: ListKind
    let cards: [CardSnapshot]
    var wipLimit: Int?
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
    /// Replaces a card's description, due date, cover, color, labels and checklist.
    case setCardDetails(id: UUID, CardDetails)
    case addLabel(LabelSnapshot)
    case removeLabel(id: UUID)
    case editLabel(id: UUID, name: String, colorName: String)
    /// Hides a card in the Archive; its inverse is `restoreCard`.
    case archiveCard(id: UUID)
    /// Brings an archived card back at `at` among its list's cards.
    case restoreCard(id: UUID, at: Int)
    case archiveList(id: UUID)
    case restoreList(id: UUID, at: Int)
    /// Sets or clears (`nil`) a list's work-in-progress limit.
    case setWipLimit(id: UUID, limit: Int?)
    /// Sets the board's palette; `nil` follows the Mac's appearance.
    case setPalette(Palette?)
}

extension BoardOperation {
    /// True for operations that add, remove, rename or reorder lists.
    var changesLists: Bool {
        switch self {
        case .addList, .removeList, .renameList, .moveList: true
        case .archiveList, .restoreList: true
        case .addCard, .removeCard, .editCard, .moveCard, .setPalette, .setCardDetails, .addLabel, .removeLabel, .editLabel,
             .archiveCard, .restoreCard, .setWipLimit: false
        }
    }
}

/// Why a board change could not be made.
enum BoardEditorError: LocalizedError, Equatable {
    case emptyTitle
    case emptyCard
    case fixedLists
    case labelNotFound(UUID)
    case invalidColor(String)
    case invalidLimit(Int)
    case listNotFound(UUID)
    case cardNotFound(UUID)

    var errorDescription: String? {
        switch self {
        case .emptyTitle: "A list needs a title."
        case .emptyCard: "A card needs text or an image."
        case .labelNotFound(let id): "The label \(id.uuidString) no longer exists on this board."
        case .invalidColor(let name): "\"\(name)\" is not one of the available colors."
        case .invalidLimit(let limit): "A list limit must be at least 1 (got \(limit))."
        case .fixedLists: "A To Do board always has the lists Todo, Doing and Done; they cannot be added, renamed, moved or removed."
        case .listNotFound(let id): "The list \(id.uuidString) no longer exists on this board."
        case .cardNotFound(let id): "The card \(id.uuidString) no longer exists on this board."
        }
    }
}

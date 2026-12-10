import Foundation
import SwiftData

/// A Kanban board in the library.
@Model
final class Board {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var updatedAt: Date
    var isFavorite: Bool
    /// Set when the board is in Recently Deleted; `nil` for active boards.
    var deletedAt: Date?
    /// Raw value of `BoardMode`; read it through `mode`.
    var modeRaw: String
    /// Whether the Done list of a To Do board is shrunk to a strip (spec R20).
    var isDoneCollapsed: Bool = false
    /// Raw value of `Palette`; `nil` follows the Mac's appearance. Read it through `palette`.
    var paletteRaw: String?
    /// File name of the board's background picture in the `BackgroundImageService`, if it has one.
    var backgroundImageFileName: String?
    @Relationship(deleteRule: .cascade, inverse: \BoardList.board) var lists: [BoardList] = []

    init(id: UUID = UUID(), name: String, mode: BoardMode = .freeLists, now: Date = Date()) {
        self.id = id
        self.name = name
        self.createdAt = now
        self.updatedAt = now
        self.isFavorite = false
        self.modeRaw = mode.rawValue
    }

    /// The board type; an unreadable stored value reads as `BoardMode.fallback`.
    var mode: BoardMode {
        get { BoardMode(rawValue: modeRaw) ?? .fallback }
        set { modeRaw = newValue.rawValue }
    }

    /// The chosen palette; `nil` (or an unknown stored value) follows the Mac's appearance.
    var palette: Palette? {
        get { paletteRaw.flatMap(Palette.init(rawValue:)) }
        set { paletteRaw = newValue?.rawValue }
    }

    /// True when `modeRaw` holds a value this version does not know.
    var hasUnknownMode: Bool { BoardMode(rawValue: modeRaw) == nil }

    /// Lists in display order.
    var sortedLists: [BoardList] { lists.sorted { $0.position < $1.position } }
}

/// A column ("section") of a board.
@Model
final class BoardList {
    @Attribute(.unique) var id: UUID
    var title: String
    var position: Int
    /// Raw value of `ListKind`; read it through `kind`.
    var kindRaw: String
    var board: Board?
    @Relationship(deleteRule: .cascade, inverse: \Card.list) var cards: [Card] = []

    init(id: UUID = UUID(), title: String, position: Int, kind: ListKind = .custom) {
        self.id = id
        self.title = title
        self.position = position
        self.kindRaw = kind.rawValue
    }

    /// The list role; an unreadable stored value reads as `ListKind.fallback`.
    var kind: ListKind {
        get { ListKind(rawValue: kindRaw) ?? .fallback }
        set { kindRaw = newValue.rawValue }
    }

    /// Cards in display order.
    var sortedCards: [Card] { cards.sorted { $0.position < $1.position } }
}

/// A card in a list.
@Model
final class Card {
    @Attribute(.unique) var id: UUID
    var text: String
    var position: Int
    var createdAt: Date
    /// File name of the card's image in the `ImageStore`, if it has one.
    var imageFileName: String?
    var list: BoardList?

    init(id: UUID = UUID(), text: String, position: Int, now: Date = Date()) {
        self.id = id
        self.text = text
        self.position = position
        self.createdAt = now
    }
}

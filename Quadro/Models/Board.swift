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
    /// Labels defined on this board; cards reuse them (spec R33).
    @Relationship(deleteRule: .cascade, inverse: \BoardLabel.board) var labels: [BoardLabel] = []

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

    /// Lists in display order, archived ones left out.
    var sortedLists: [BoardList] { lists.filter { !$0.isArchived }.sorted { $0.position < $1.position } }

    /// Lists that were archived, in position order.
    var archivedLists: [BoardList] { lists.filter(\.isArchived).sorted { $0.position < $1.position } }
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
    /// Work-in-progress limit; `nil` for none (spec R39).
    var wipLimit: Int?
    /// Whether the list is shrunk to a strip (spec R41).
    var isCollapsed: Bool = false
    var isArchived: Bool = false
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

    /// Cards in display order, archived ones left out.
    var sortedCards: [Card] { cards.filter { !$0.isArchived }.sorted { $0.position < $1.position } }

    /// Number of cards shown (archived ones left out).
    var cardCount: Int { cards.filter { !$0.isArchived }.count }

    /// Every card including archived ones, in position order.
    var allCardsSorted: [Card] { cards.sorted { $0.position < $1.position } }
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
    /// Description shown in the detail panel.
    var notes: String = ""
    var dueDate: Date?
    /// Show the card's image as a cover at the top (spec R36).
    var isCover: Bool = false
    /// Raw value of a `TagColor`; `nil` for no color (spec R47).
    var colorName: String?
    var isArchived: Bool = false
    var labels: [BoardLabel] = []
    @Relationship(deleteRule: .cascade, inverse: \ChecklistItem.card) var checklistItems: [ChecklistItem] = []

    init(id: UUID = UUID(), text: String, position: Int, now: Date = Date()) {
        self.id = id
        self.text = text
        self.position = position
        self.createdAt = now
    }
}

/// A label defined on a board and attached to any of its cards. Deleting it detaches it everywhere.
@Model
final class BoardLabel {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorName: String
    var board: Board?
    @Relationship(inverse: \Card.labels) var cards: [Card] = []

    init(id: UUID = UUID(), name: String, colorName: String) {
        self.id = id
        self.name = name
        self.colorName = colorName
    }

    var color: TagColor { TagColor(rawValue: colorName) ?? .blue }
}

/// One checklist line of a card.
@Model
final class ChecklistItem {
    @Attribute(.unique) var id: UUID
    var text: String
    var isDone: Bool
    var position: Int
    var card: Card?

    init(id: UUID = UUID(), text: String, isDone: Bool, position: Int) {
        self.id = id
        self.text = text
        self.isDone = isDone
        self.position = position
    }
}

extension Card {
    /// Checklist lines in order.
    var sortedChecklist: [ChecklistItem] { checklistItems.sorted { $0.position < $1.position } }

    /// Done and total checklist lines, for "2/3" (spec R35).
    var checklistProgress: (done: Int, total: Int) {
        (checklistItems.filter(\.isDone).count, checklistItems.count)
    }

    /// True once every line of a non-empty checklist is checked.
    var isChecklistComplete: Bool {
        let progress = checklistProgress
        return progress.total > 0 && progress.done == progress.total
    }

    /// Whether the card sits in the Done list of a To Do board (shown gray, never overdue; spec R48).
    var isInDoneOfTodoBoard: Bool {
        list?.kind == .done && list?.board?.mode == .todo
    }

    func dueState(now: Date) -> DueState {
        DueState.of(dueDate: dueDate, now: now, isInDoneOfTodoBoard: isInDoneOfTodoBoard)
    }
}

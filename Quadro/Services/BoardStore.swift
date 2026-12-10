import Foundation
import SwiftData

/// A failure of a library operation, with the operation named.
struct BoardStoreError: LocalizedError {
    let operation: String
    let underlying: Error

    var errorDescription: String? {
        "Could not \(operation): \(underlying.localizedDescription). Your last change may not be saved."
    }
}

/// Library operations on boards (create, rename, favorite, duplicate, Recently Deleted).
/// Every operation saves immediately, so a forced quit loses nothing (spec R4).
@MainActor
final class BoardStore {
    static let defaultBoardName = "Untitled board"
    static let retentionDays = 30

    private let context: ModelContext
    private let clock: () -> Date
    private var problemsByBoard: [UUID: String] = [:]

    init(context: ModelContext, clock: @escaping () -> Date = Date.init) {
        self.context = context
        self.clock = clock
    }

    /// Messages about damaged records found while loading, each naming the board.
    var problems: [String] { problemsByBoard.values.sorted() }

    /// Creates and saves a board; a blank name becomes the default name.
    @discardableResult
    func createBoard(name: String? = nil, mode: BoardMode = .freeLists, listsFromMode: Bool = true) throws -> Board {
        let board = Board(name: Self.cleaned(name) ?? Self.defaultBoardName, mode: mode, now: clock())
        context.insert(board)
        if mode == .todo, listsFromMode {
            for (index, kind) in BoardMode.todoListKinds.enumerated() {
                let list = BoardList(title: kind.defaultTitle, position: index, kind: kind)
                list.board = board
                context.insert(list)
            }
        }
        try save(operation: "create the board")
        return board
    }

    // MARK: - Used by `BoardImporter`

    /// Adds labels to `board`; returns them by the key they had in the file.
    func insertLabels(_ labels: [(key: String, name: String, color: String)], into board: Board) -> [String: BoardLabel] {
        var result: [String: BoardLabel] = [:]
        for entry in labels {
            let label = BoardLabel(name: entry.name, colorName: TagColor(rawValue: entry.color) != nil ? entry.color : TagColor.blue.rawValue)
            context.insert(label)
            label.board = board
            result[entry.key] = label
        }
        return result
    }

    func insert(_ list: BoardList, into board: Board) {
        context.insert(list)
        list.board = board
    }

    /// Adds a card from an exported entry to `list`.
    func insert(_ entry: BoardFile.CardEntry, imageFileName: String?, position: Int, into list: BoardList, labels: [String: BoardLabel]) {
        let text = entry.text.isEmpty && imageFileName == nil && entry.image != nil ? "Missing image: \(entry.image ?? "")" : entry.text
        let card = Card(text: text, position: position, now: clock())
        card.imageFileName = imageFileName
        card.notes = entry.notes
        card.dueDate = entry.dueDate
        card.isCover = entry.isCover
        card.colorName = entry.color.flatMap { TagColor(rawValue: $0) != nil ? $0 : nil }
        card.isArchived = entry.isArchived
        context.insert(card)
        card.list = list
        card.labels = entry.labels.compactMap { labels[$0] }
        for (index, line) in entry.checklist.enumerated() where !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let item = ChecklistItem(text: line.text, isDone: line.isDone, position: index)
            context.insert(item)
            item.card = card
        }
    }

    /// Collapses or expands the Done list of a To Do board; the choice is kept per board.
    func setDoneCollapsed(_ board: Board, _ isCollapsed: Bool) throws {
        board.isDoneCollapsed = isCollapsed
        try save(operation: "change the Done list of \"\(board.name)\"")
    }

    /// Renames a board; a blank name is ignored.
    func rename(_ board: Board, to name: String) throws {
        guard let cleanName = Self.cleaned(name) else { return }
        board.name = cleanName
        board.updatedAt = clock()
        try save(operation: "rename the board \"\(cleanName)\"")
    }

    /// Marks or unmarks a board as favorite.
    func setFavorite(_ board: Board, _ isFavorite: Bool) throws {
        board.isFavorite = isFavorite
        try save(operation: "change the favorite of \"\(board.name)\"")
    }

    /// Sets or removes the board's background picture and deletes the copy it replaces (spec R28).
    func setBackgroundImage(_ board: Board, fileName: String?, service: BackgroundImageService) throws {
        let previous = board.backgroundImageFileName
        board.backgroundImageFileName = fileName
        board.updatedAt = clock()
        try save(operation: "change the background of \"\(board.name)\"")
        if let previous, previous != fileName { service.remove(fileName: previous) }
    }

    /// Copies a board with its lists and cards; the copy keeps the type and is not a favorite.
    @discardableResult
    func duplicate(_ board: Board) throws -> Board {
        let copy = Board(name: "\(board.name) copy", mode: board.mode, now: clock())
        copy.isDoneCollapsed = board.isDoneCollapsed
        copy.paletteRaw = board.paletteRaw
        context.insert(copy)
        var labelCopies: [UUID: BoardLabel] = [:]
        for label in board.labels {
            let labelCopy = BoardLabel(name: label.name, colorName: label.colorName)
            labelCopy.board = copy
            context.insert(labelCopy)
            labelCopies[label.id] = labelCopy
        }
        for list in board.lists.sorted(by: { $0.position < $1.position }) {
            let listCopy = BoardList(title: list.title, position: list.position, kind: list.kind)
            listCopy.wipLimit = list.wipLimit
            listCopy.isCollapsed = list.isCollapsed
            listCopy.isArchived = list.isArchived
            listCopy.board = copy
            context.insert(listCopy)
            for card in list.allCardsSorted {
                let cardCopy = Card(text: card.text, position: card.position, now: card.createdAt)
                cardCopy.imageFileName = card.imageFileName
                cardCopy.notes = card.notes
                cardCopy.dueDate = card.dueDate
                cardCopy.isCover = card.isCover
                cardCopy.colorName = card.colorName
                cardCopy.isArchived = card.isArchived
                cardCopy.list = listCopy
                context.insert(cardCopy)
                cardCopy.labels = card.labels.compactMap { labelCopies[$0.id] }
                for item in card.sortedChecklist {
                    let itemCopy = ChecklistItem(text: item.text, isDone: item.isDone, position: item.position)
                    context.insert(itemCopy)
                    itemCopy.card = cardCopy
                }
            }
        }
        try save(operation: "duplicate the board \"\(board.name)\"")
        return copy
    }

    /// Moves a board to Recently Deleted.
    func moveToTrash(_ board: Board) throws {
        board.deletedAt = clock()
        try save(operation: "delete the board \"\(board.name)\"")
    }

    /// Brings a board back from Recently Deleted.
    func restore(_ board: Board) throws {
        board.deletedAt = nil
        board.updatedAt = clock()
        try save(operation: "restore the board \"\(board.name)\"")
    }

    /// Removes a board, its lists and its cards for good.
    func deletePermanently(_ board: Board) throws {
        let name = board.name
        context.delete(board)
        try save(operation: "permanently delete the board \"\(name)\"")
    }

    /// Permanently removes boards deleted more than `retentionDays` ago; returns how many.
    @discardableResult
    func purgeExpired() throws -> Int {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -Self.retentionDays, to: clock()) else {
            return 0
        }
        let expired = try trashedBoards().filter { ($0.deletedAt ?? .distantFuture) <= cutoff }
        for board in expired { context.delete(board) }
        if !expired.isEmpty { try save(operation: "empty Recently Deleted") }
        return expired.count
    }

    /// Active boards: favorites first, then most recently updated.
    func activeBoards() throws -> [Board] {
        let boards = try fetch(#Predicate<Board> { $0.deletedAt == nil })
        return boards.sorted {
            if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
            return $0.updatedAt > $1.updatedAt
        }
    }

    /// Boards in Recently Deleted, most recently deleted first.
    func trashedBoards() throws -> [Board] {
        let boards = try fetch(#Predicate<Board> { $0.deletedAt != nil })
        return boards.sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    /// Saves pending changes, naming `operation` if it fails.
    func save(operation: String = "save the library") throws {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            throw BoardStoreError(operation: operation, underlying: error)
        }
    }

    private func fetch(_ predicate: Predicate<Board>) throws -> [Board] {
        let boards: [Board]
        do {
            boards = try context.fetch(FetchDescriptor<Board>(predicate: predicate))
        } catch {
            throw BoardStoreError(operation: "load the boards", underlying: error)
        }
        for board in boards { record(board) }
        return boards
    }

    /// Notes damaged fields of a loaded board; the board itself stays usable with fallbacks.
    private func record(_ board: Board) {
        if board.hasUnknownMode {
            problemsByBoard[board.id] = "Board \"\(board.name)\" has an unknown type (\"\(board.modeRaw)\") and is shown as a Kanban board."
        } else {
            problemsByBoard[board.id] = nil
        }
    }

    private static func cleaned(_ name: String?) -> String? {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

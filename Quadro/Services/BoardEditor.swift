import Foundation
import SwiftData

/// Applies `BoardOperation`s to one board and saves after each. Views, keyboard commands and
/// undo all go through it, so they share the same rules.
@MainActor
struct BoardEditor {
    let board: Board
    let context: ModelContext
    var clock: () -> Date = Date.init
    /// When set, every applied operation registers its inverse here, so ⌘Z and ⇧⌘Z work (spec R30).
    var undoManager: UndoManager?
    /// Told when an undo or redo cannot be applied; it never fails silently.
    var onUndoFailure: (Error) -> Void = { _ in }

    /// Performs `operation` and returns its inverse. Every operation checks its inputs before it
    /// changes anything, so a rejected one leaves the board unchanged. (`ModelContext.rollback`
    /// is not used: it invalidates the model objects that views still hold.)
    @discardableResult
    func apply(_ operation: BoardOperation) throws -> BoardOperation {
        let inverse = try perform(operation)
        board.updatedAt = clock()
        do {
            try context.save()
        } catch {
            throw BoardStoreError(operation: "save the change to \"\(board.name)\"", underlying: error)
        }
        registerUndo(inverse)
        return inverse
    }

    /// Registers `inverse` with the undo manager. While the manager is undoing, the same call
    /// records the redo, so undo and redo share this one path.
    private func registerUndo(_ inverse: BoardOperation) {
        guard let undoManager else { return }
        let step = UndoStep(editor: self, operation: inverse)
        undoManager.registerUndo(withTarget: board) { _ in
            MainActor.assumeIsolated { step.run() }
        }
    }

    /// An inverse operation waiting in the undo manager. The manager runs it on the main thread.
    private struct UndoStep: @unchecked Sendable {
        let editor: BoardEditor
        let operation: BoardOperation

        @MainActor func run() {
            do {
                try editor.apply(operation)
            } catch {
                editor.onUndoFailure(error)
            }
        }
    }

    /// Adds a list at the end of the board.
    @discardableResult
    func addList(title: String, kind: ListKind = .custom) throws -> BoardList {
        let snapshot = ListSnapshot(id: UUID(), title: title, kind: kind, cards: [])
        try apply(.addList(snapshot, at: board.lists.count))
        return try list(snapshot.id)
    }

    /// Adds a card at the end of `list`; throws `emptyCard` when it has no text and no image.
    @discardableResult
    func addCard(text: String, imageFileName: String? = nil, to list: BoardList) throws -> Card {
        let snapshot = CardSnapshot(id: UUID(), text: text, imageFileName: imageFileName, createdAt: clock())
        try apply(.addCard(snapshot, listID: list.id, at: list.cards.count))
        return try card(snapshot.id)
    }

    // MARK: - Performing operations

    private func perform(_ operation: BoardOperation) throws -> BoardOperation {
        if board.mode == .todo, operation.changesLists { throw BoardEditorError.fixedLists }
        switch operation {
        case .addList(let snapshot, let index):
            return try addList(snapshot, at: index)
        case .removeList(let id):
            return try removeList(id)
        case .renameList(let id, let title):
            return try renameList(id, to: title)
        case .addCard(let snapshot, let listID, let index):
            return try addCard(snapshot, listID: listID, at: index)
        case .removeCard(let id):
            return try removeCard(id)
        case .editCard(let id, let text, let imageFileName):
            return try editCard(id, text: text, imageFileName: imageFileName)
        case .moveCard(let id, let listID, let index):
            return try moveCard(id, toListID: listID, at: index)
        case .moveList(let id, let index):
            return try moveList(id, to: index)
        case .setPalette(let palette):
            let previous = board.palette
            board.palette = palette
            return .setPalette(previous)
        }
    }

    private func addList(_ snapshot: ListSnapshot, at index: Int) throws -> BoardOperation {
        guard let title = Self.cleaned(snapshot.title) else { throw BoardEditorError.emptyTitle }
        let list = BoardList(id: snapshot.id, title: title, position: index, kind: snapshot.kind)
        context.insert(list)
        let others = board.sortedLists
        list.board = board
        var ordered = others
        ordered.insert(list, at: min(max(index, 0), ordered.count))
        Self.renumber(ordered)
        for (cardIndex, saved) in snapshot.cards.enumerated() {
            let card = Card(id: saved.id, text: saved.text, position: cardIndex, now: saved.createdAt)
            card.imageFileName = saved.imageFileName
            context.insert(card)
            card.list = list
        }
        return .removeList(id: snapshot.id)
    }

    private func removeList(_ id: UUID) throws -> BoardOperation {
        let target = try list(id)
        let ordered = board.sortedLists
        let index = ordered.firstIndex { $0.id == id } ?? ordered.count
        let snapshot = Self.snapshot(of: target)
        let remaining = ordered.filter { $0.id != id }
        context.delete(target)
        Self.renumber(remaining)
        return .addList(snapshot, at: index)
    }

    private func renameList(_ id: UUID, to title: String) throws -> BoardOperation {
        let target = try list(id)
        guard let newTitle = Self.cleaned(title) else { throw BoardEditorError.emptyTitle }
        let previous = target.title
        target.title = newTitle
        return .renameList(id: id, title: previous)
    }

    private func addCard(_ snapshot: CardSnapshot, listID: UUID, at index: Int) throws -> BoardOperation {
        let target = try list(listID)
        let text = Self.cleaned(snapshot.text) ?? ""
        guard !text.isEmpty || snapshot.imageFileName != nil else { throw BoardEditorError.emptyCard }
        let card = Card(id: snapshot.id, text: text, position: index, now: snapshot.createdAt)
        card.imageFileName = snapshot.imageFileName
        context.insert(card)
        let others = target.sortedCards
        card.list = target
        var ordered = others
        ordered.insert(card, at: min(max(index, 0), ordered.count))
        Self.renumber(ordered)
        return .removeCard(id: snapshot.id)
    }

    private func removeCard(_ id: UUID) throws -> BoardOperation {
        let target = try card(id)
        guard let owner = target.list else { throw BoardEditorError.cardNotFound(id) }
        let ordered = owner.sortedCards
        let index = ordered.firstIndex { $0.id == id } ?? ordered.count
        let snapshot = Self.snapshot(of: target)
        let remaining = ordered.filter { $0.id != id }
        context.delete(target)
        Self.renumber(remaining)
        return .addCard(snapshot, listID: owner.id, at: index)
    }

    /// Edits a card; one left with no text and no image is removed (spec R12).
    private func editCard(_ id: UUID, text: String, imageFileName: String?) throws -> BoardOperation {
        let target = try card(id)
        let newText = Self.cleaned(text) ?? ""
        if newText.isEmpty && imageFileName == nil {
            return try removeCard(id)
        }
        let inverse = BoardOperation.editCard(id: id, text: target.text, imageFileName: target.imageFileName)
        target.text = newText
        target.imageFileName = imageFileName
        return inverse
    }

    /// Moves a card within its list or to another list, renumbering both.
    private func moveCard(_ id: UUID, toListID: UUID, at index: Int) throws -> BoardOperation {
        let target = try card(id)
        let destination = try list(toListID)
        guard let source = target.list else { throw BoardEditorError.cardNotFound(id) }
        let sourceCards = source.sortedCards
        let sourceIndex = sourceCards.firstIndex { $0.id == id } ?? sourceCards.count
        var remainingSource = sourceCards.filter { $0.id != id }
        if source.id == destination.id {
            remainingSource.insert(target, at: min(max(index, 0), remainingSource.count))
            Self.renumber(remainingSource)
        } else {
            var destinationCards = destination.sortedCards
            destinationCards.insert(target, at: min(max(index, 0), destinationCards.count))
            target.list = destination
            Self.renumber(remainingSource)
            Self.renumber(destinationCards)
        }
        return .moveCard(id: id, toListID: source.id, at: sourceIndex)
    }

    /// Moves a list to a new place among the board's lists.
    private func moveList(_ id: UUID, to index: Int) throws -> BoardOperation {
        let target = try list(id)
        let ordered = board.sortedLists
        let oldIndex = ordered.firstIndex { $0.id == id } ?? ordered.count
        var reordered = ordered.filter { $0.id != id }
        reordered.insert(target, at: min(max(index, 0), reordered.count))
        Self.renumber(reordered)
        return .moveList(id: id, to: oldIndex)
    }

    // MARK: - Lookup and helpers

    private func list(_ id: UUID) throws -> BoardList {
        guard let found = board.lists.first(where: { $0.id == id }) else { throw BoardEditorError.listNotFound(id) }
        return found
    }

    private func card(_ id: UUID) throws -> Card {
        for list in board.lists {
            if let found = list.cards.first(where: { $0.id == id }) { return found }
        }
        throw BoardEditorError.cardNotFound(id)
    }

    private static func snapshot(of card: Card) -> CardSnapshot {
        CardSnapshot(id: card.id, text: card.text, imageFileName: card.imageFileName, createdAt: card.createdAt)
    }

    private static func snapshot(of list: BoardList) -> ListSnapshot {
        ListSnapshot(id: list.id, title: list.title, kind: list.kind, cards: list.sortedCards.map(snapshot(of:)))
    }

    private static func renumber(_ lists: [BoardList]) {
        for (index, list) in lists.enumerated() { list.position = index }
    }

    private static func renumber(_ cards: [Card]) {
        for (index, card) in cards.enumerated() { card.position = index }
    }

    private static func cleaned(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

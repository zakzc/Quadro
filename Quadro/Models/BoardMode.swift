import Foundation

/// The type of a board, chosen when it is created and never changed (spec R22).
enum BoardMode: String, CaseIterable, Sendable {
    /// Free lists: a generic Kanban board.
    case freeLists
    /// Three fixed lists: Todo, Doing and Done.
    case todo

    /// The mode used when a stored value is unreadable.
    static let fallback: BoardMode = .freeLists

    /// The fixed lists of a To Do board, in order.
    static let todoListKinds: [ListKind] = [.todo, .doing, .done]
}

/// The role of a list on its board.
enum ListKind: String, CaseIterable, Sendable {
    case custom, todo, doing, done

    /// The kind used when a stored value is unreadable.
    static let fallback: ListKind = .custom

    /// The title a fixed list gets when its board is created.
    var defaultTitle: String {
        switch self {
        case .custom: "New list"
        case .todo: "Todo"
        case .doing: "Doing"
        case .done: "Done"
        }
    }
}

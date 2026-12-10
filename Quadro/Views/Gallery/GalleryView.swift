import AppKit
import SwiftData
import SwiftUI

/// The board library: favorites first, an empty state, and Recently Deleted (spec R1–R3).
struct GalleryView: View {
    let open: (Board) -> Void

    @Environment(AppLibrary.self) private var library
    @Query(filter: #Predicate<Board> { $0.deletedAt == nil }) private var boards: [Board]
    @Query(filter: #Predicate<Board> { $0.deletedAt != nil }) private var trashedBoards: [Board]
    @State private var errorMessage: String?
    @State private var renaming: Board?
    @State private var renameText = ""
    @State private var showsTrash = false

    private let columns = [GridItem(.adaptive(minimum: 200, maximum: 280), spacing: 16)]

    var body: some View {
        content
            .navigationTitle("Quadro")
            .toolbar {
                ToolbarItem {
                    Button("Recently Deleted", systemImage: "trash") { showsTrash.toggle() }
                        .disabled(trashedBoards.isEmpty)
                }
                ToolbarItem {
                    Button("Import board…", systemImage: "square.and.arrow.down", action: importBoard)
                }
                ToolbarItem {
                    newBoardMenu
                }
            }
            .sheet(isPresented: $showsTrash) {
                TrashView(boards: sortedTrash, perform: perform)
            }
            .alert("Rename board", isPresented: renameBinding) {
                TextField("Name", text: $renameText)
                Button("Rename", action: commitRename)
                Button("Cancel", role: .cancel) { renaming = nil }
            }
            .alert("Something went wrong", isPresented: errorBinding) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
    }

    /// The type is chosen here and fixed for the life of the board (spec R22).
    private var newBoardMenu: some View {
        Menu("New board", systemImage: "plus") {
            Button("Kanban board") { createBoard(mode: .freeLists) }
            Button("To Do board") { createBoard(mode: .todo) }
        }
    }

    @ViewBuilder private var content: some View {
        if boards.isEmpty {
            ContentUnavailableView {
                Label("No boards yet", systemImage: "rectangle.split.3x1")
            } description: {
                Text("Create a board to start organizing cards.")
            } actions: {
                newBoardMenu.menuStyle(.borderedButton)
            }
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(sortedBoards) { board in
                        BoardTile(board: board)
                            .onTapGesture { open(board) }
                            .contextMenu { menu(for: board) }
                            .accessibilityAddTraits(.isButton)
                    }
                }
                .padding(20)
            }
        }
    }

    @ViewBuilder private func menu(for board: Board) -> some View {
        Button("Open") { open(board) }
        Button("Rename…") { renameText = board.name; renaming = board }
        Button(board.isFavorite ? "Remove from favorites" : "Add to favorites") {
            perform { try library.store.setFavorite(board, !board.isFavorite) }
        }
        Button("Duplicate") { perform { try library.store.duplicate(board) } }
        Divider()
        Button("Delete", role: .destructive) { perform { try library.store.moveToTrash(board) } }
    }

    /// Favorites first, then most recently updated (same order as `BoardStore.activeBoards`).
    private var sortedBoards: [Board] {
        boards.sorted {
            if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
            return $0.updatedAt > $1.updatedAt
        }
    }

    private var sortedTrash: [Board] {
        trashedBoards.sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    private func createBoard(mode: BoardMode) {
        perform { open(try library.store.createBoard(mode: mode)) }
    }

    /// Asks for an exported board folder and creates a new board from it (spec R43, R44).
    private func importBoard() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a board folder exported by Quadro (a .quadro folder)."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        perform {
            let didStart = url.startAccessingSecurityScopedResource()
            defer { if didStart { url.stopAccessingSecurityScopedResource() } }
            let result = try BoardImporter(store: library.store, imageStore: .standard).importBoard(from: url)
            if !result.missingImages.isEmpty {
                errorMessage = "Imported \"\(result.board.name)\", but these images were missing and were left out: "
                    + result.missingImages.joined(separator: ", ")
            }
            open(result.board)
        }
    }

    private func commitRename() {
        guard let board = renaming else { return }
        renaming = nil
        perform { try library.store.rename(board, to: renameText) }
    }

    /// Runs a library operation and shows its error, if any.
    private func perform(_ operation: () throws -> Void) {
        do {
            try operation()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var renameBinding: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }
}

/// A board in the gallery grid.
private struct BoardTile: View {
    let board: Board

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(board.name).font(.headline).lineLimit(2)
                Spacer()
                if board.isFavorite {
                    Image(systemName: "star.fill").foregroundStyle(.yellow).accessibilityLabel("Favorite")
                }
            }
            Spacer()
            Text("\(board.lists.count) lists · \(cardCount) cards")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(height: 110)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }

    private var cardCount: Int { board.lists.reduce(0) { $0 + $1.cards.count } }
}

/// Recently Deleted: restore or delete for good (spec R2).
private struct TrashView: View {
    let boards: [Board]
    let perform: (() throws -> Void) -> Void

    @Environment(AppLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(boards) { board in
                HStack {
                    VStack(alignment: .leading) {
                        Text(board.name)
                        if let deletedAt = board.deletedAt {
                            Text("Deleted \(deletedAt.formatted(date: .abbreviated, time: .omitted)); removed after \(BoardStore.retentionDays) days")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Restore") { perform { try library.store.restore(board) } }
                    Button("Delete forever", role: .destructive) {
                        perform { try library.store.deletePermanently(board) }
                    }
                }
            }
            .navigationTitle("Recently Deleted")
            .toolbar { ToolbarItem { Button("Done") { dismiss() } } }
            .overlay {
                if boards.isEmpty { ContentUnavailableView("Nothing deleted", systemImage: "trash") }
            }
        }
        .frame(minWidth: 520, minHeight: 360)
    }
}

import SwiftUI

/// The Archive of a board: archived lists and cards that can be restored or deleted for good (spec R40).
struct ArchiveView: View {
    let board: Board
    let editor: BoardEditor
    let report: (Error) -> Void
    let close: () -> Void

    @State private var pendingDelete: PendingDelete?

    private enum PendingDelete: Identifiable {
        case card(Card)
        case list(BoardList)

        var id: UUID {
            switch self {
            case .card(let card): card.id
            case .list(let list): list.id
            }
        }

        var name: String {
            switch self {
            case .card(let card): card.text.isEmpty ? "this card" : "\"\(card.text)\""
            case .list(let list): "the list \"\(list.title)\" and its cards"
            }
        }
    }

    private var archivedCards: [(card: Card, list: BoardList)] {
        board.sortedLists.flatMap { list in list.cards.filter(\.isArchived).map { ($0, list) } }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Archive").font(.headline)
                Spacer()
                Button("Done", action: close).keyboardShortcut(.defaultAction)
            }
            .padding(12)
            Divider()
            if board.archivedLists.isEmpty && archivedCards.isEmpty {
                ContentUnavailableView("Nothing archived", systemImage: "archivebox",
                                       description: Text("Archived cards and lists show up here."))
            } else {
                List {
                    if !board.archivedLists.isEmpty {
                        Section("Lists") {
                            ForEach(board.archivedLists, id: \.id) { list in
                                row(title: list.title, detail: "\(list.cards.count) cards",
                                    restore: { restoreList(list) }, delete: { pendingDelete = .list(list) })
                            }
                        }
                    }
                    if !archivedCards.isEmpty {
                        Section("Cards") {
                            ForEach(archivedCards, id: \.card.id) { entry in
                                row(title: entry.card.text.isEmpty ? "Card with image" : entry.card.text, detail: "in \(entry.list.title)",
                                    restore: { restoreCard(entry.card, in: entry.list) }, delete: { pendingDelete = .card(entry.card) })
                            }
                        }
                    }
                }
            }
        }
        .frame(width: 440, height: 420)
        .confirmationDialog(
            "Delete \(pendingDelete?.name ?? "") for good?", isPresented: Binding(
                get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete permanently", role: .destructive, action: confirmDelete)
        } message: {
            Text("This cannot be undone from the Archive.")
        }
    }

    private func row(title: String, detail: String, restore: @escaping () -> Void, delete: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title).lineLimit(2)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Restore", action: restore)
            Button("Delete", role: .destructive, action: delete)
        }
    }

    private func restoreCard(_ card: Card, in list: BoardList) {
        apply(.restoreCard(id: card.id, at: list.cardCount))
    }

    private func restoreList(_ list: BoardList) {
        apply(.restoreList(id: list.id, at: board.sortedLists.count))
    }

    private func confirmDelete() {
        guard let pending = pendingDelete else { return }
        pendingDelete = nil
        switch pending {
        case .card(let card): apply(.removeCard(id: card.id))
        case .list(let list): apply(.removeList(id: list.id))
        }
    }

    private func apply(_ operation: BoardOperation) {
        do {
            try editor.apply(operation)
        } catch {
            report(error)
        }
    }
}

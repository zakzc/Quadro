import SwiftData
import SwiftUI

/// An open board: its lists side by side, scrolling horizontally (spec R6–R13).
struct BoardView: View {
    let board: Board
    let close: () -> Void

    @Environment(\.modelContext) private var context
    @State private var editingListID: UUID?
    @State private var errorMessage: String?

    private var editor: BoardEditor { BoardEditor(board: board, context: context) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(board.sortedLists) { list in
                        ListColumnView(
                            list: list, editor: editor, editingListID: $editingListID, report: report)
                    }
                    addListButton
                }
                .padding(16)
            }
        }
        .alert("Something went wrong", isPresented: errorBinding) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack {
            Button("Boards", systemImage: "chevron.left", action: close)
            Text(board.name).font(.title2.bold())
            Spacer()
        }
        .padding(12)
    }

    private var addListButton: some View {
        Button(action: addList) {
            Label("Add a list", systemImage: "plus")
                .frame(width: 280, alignment: .leading)
                .padding(12)
        }
        .buttonStyle(.plain)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func addList() {
        do {
            editingListID = try editor.addList(title: "New list").id
        } catch {
            report(error)
        }
    }

    private func report(_ error: Error) {
        errorMessage = error.localizedDescription
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }
}

import SwiftUI

/// One list: editable title, its cards, and a composer to add cards (spec R6–R8).
struct ListColumnView: View {
    let list: BoardList
    let editor: BoardEditor
    @Binding var editingListID: UUID?
    let report: (Error) -> Void

    @State private var titleText = ""
    @State private var isAddingCard = false
    @State private var newCardText = ""
    @State private var confirmsDelete = false
    @FocusState private var titleFocused: Bool
    @FocusState private var composerFocused: Bool

    static let width: CGFloat = 280

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(list.sortedCards) { card in
                        CardView(card: card, editor: editor, report: report)
                    }
                }
            }
            .scrollIndicators(.hidden)
            footer
        }
        .padding(10)
        .frame(width: Self.width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        .confirmationDialog(
            "Delete \"\(list.title)\" and its \(list.cards.count) cards?",
            isPresented: $confirmsDelete, titleVisibility: .visible
        ) {
            Button("Delete list", role: .destructive, action: deleteList)
        } message: {
            Text("You can undo this with ⌘Z.")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("List \(list.title), \(list.cards.count) cards")
    }

    // MARK: - Header

    @ViewBuilder private var header: some View {
        HStack {
            if editingListID == list.id {
                TextField("List title", text: $titleText)
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocused)
                    .onSubmit(commitTitle)
                    .onExitCommand { editingListID = nil }
                    .onAppear {
                        titleText = list.title
                        titleFocused = true
                    }
            } else {
                Text(list.title)
                    .font(.headline)
                    .lineLimit(2)
                    .onTapGesture(count: 2) { editingListID = list.id }
                Spacer()
                Menu {
                    Button("Rename") { editingListID = list.id }
                    Button("Delete list", role: .destructive, action: requestDelete)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("List actions")
            }
        }
    }

    private func commitTitle() {
        editingListID = nil
        do {
            try editor.apply(.renameList(id: list.id, title: titleText))
        } catch BoardEditorError.emptyTitle {
            // A blank title keeps the previous one.
        } catch {
            report(error)
        }
    }

    private func requestDelete() {
        if list.cards.isEmpty {
            deleteList()
        } else {
            confirmsDelete = true
        }
    }

    private func deleteList() {
        do {
            try editor.apply(.removeList(id: list.id))
        } catch {
            report(error)
        }
    }

    // MARK: - Footer

    @ViewBuilder private var footer: some View {
        if isAddingCard {
            TextField("Card text", text: $newCardText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...6)
                .focused($composerFocused)
                .onSubmit(addCard)
                .onExitCommand(perform: stopAddingCard)
        } else {
            Button {
                isAddingCard = true
                composerFocused = true
            } label: {
                Label("Add a card", systemImage: "plus").frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 4)
        }
    }

    /// Adds the typed card and keeps the composer open for the next one.
    private func addCard() {
        defer { composerFocused = true }
        do {
            try editor.addCard(text: newCardText, to: list)
            newCardText = ""
        } catch BoardEditorError.emptyCard {
            stopAddingCard()
        } catch {
            report(error)
        }
    }

    private func stopAddingCard() {
        isAddingCard = false
        newCardText = ""
    }
}

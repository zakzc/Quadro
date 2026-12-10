import AppKit
import SwiftUI

/// The detail panel of a card: title, description, labels, due date, checklist, cover and color
/// (spec R32–R37, R47). Every change goes through the board's editor, so it can be undone.
struct CardDetailView: View {
    let card: Card
    let board: Board
    let editor: BoardEditor
    let report: (Error) -> Void
    let close: () -> Void

    @Environment(\.imageStore) private var imageStore
    @State private var title = ""
    @State private var notes = ""
    @State private var newLabelName = ""
    @State private var newLabelColor = TagColor.blue
    @State private var newItemText = ""
    @State private var showsImagePicker = false
    @FocusState private var notesFocused: Bool

    private var details: CardDetails { BoardEditor.details(of: card) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Card details").font(.headline)
                Spacer()
                Button("Done", action: close).keyboardShortcut(.defaultAction)
            }
            .padding(12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    titleSection
                    notesSection
                    labelsSection
                    dueSection
                    checklistSection
                    coverSection
                    colorSection
                }
                .padding(16)
            }
        }
        .frame(width: 460, height: 620)
        .onAppear {
            title = card.text
            notes = card.notes
        }
        .onDisappear(perform: commitText)
        .fileImporter(isPresented: $showsImagePicker, allowedContentTypes: ImageStore.supportedTypes) { result in
            switch result {
            case .success(let url): setImage { try imageStore.add(contentsOf: url) }
            case .failure(let error): report(error)
            }
        }
    }

    // MARK: - Sections

    private var titleSection: some View {
        section("Title") {
            TextField("Card title", text: $title)
                .textFieldStyle(.roundedBorder)
                .onSubmit(commitText)
        }
    }

    private var notesSection: some View {
        section("Description") {
            TextEditor(text: $notes)
                .font(.body)
                .frame(minHeight: 80)
                .focused($notesFocused)
                .border(Color.secondary.opacity(0.3))
                .onChange(of: notesFocused) { if !notesFocused { commitText() } }
        }
    }

    private var labelsSection: some View {
        section("Labels") {
            ForEach(board.labels.sorted { $0.name < $1.name }, id: \.id) { label in
                HStack {
                    Button {
                        toggle(label)
                    } label: {
                        Image(systemName: details.labelIDs.contains(label.id) ? "checkmark.square.fill" : "square")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(details.labelIDs.contains(label.id) ? "Remove label \(label.name)" : "Add label \(label.name)")
                    Image(systemName: label.color.symbol).foregroundStyle(Color(hex: label.color.hex))
                    Text(label.name.isEmpty ? label.color.title : label.name)
                    Spacer()
                    Button("Delete label", systemImage: "trash") { apply(.removeLabel(id: label.id)) }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            HStack {
                TextField("New label (name optional)", text: $newLabelName).textFieldStyle(.roundedBorder)
                Picker("Color", selection: $newLabelColor) {
                    ForEach(TagColor.allCases) { color in
                        Label(color.title, systemImage: color.symbol).tag(color)
                    }
                }
                .labelsHidden().frame(width: 110)
                Button("Add", action: addLabel)
            }
        }
    }

    private var dueSection: some View {
        section("Due date") {
            HStack {
                Toggle("Has due date", isOn: Binding(
                    get: { card.dueDate != nil },
                    set: { isOn in update { $0.dueDate = isOn ? Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400) : nil } }))
                if let due = card.dueDate {
                    DatePicker("Due", selection: Binding(get: { due }, set: { value in update { $0.dueDate = value } }),
                               displayedComponents: .date)
                        .labelsHidden()
                }
            }
        }
    }

    private var checklistSection: some View {
        section("Checklist") {
            ForEach(card.sortedChecklist, id: \.id) { item in
                HStack {
                    Toggle(isOn: Binding(
                        get: { item.isDone },
                        set: { value in updateItem(item.id) { $0.isDone = value } })
                    ) { Text(item.text) }
                    Spacer()
                    Button("Delete item", systemImage: "xmark") { update { $0.checklist.removeAll { $0.id == item.id } } }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            TextField("Add an item", text: $newItemText)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addItem)
        }
    }

    private var coverSection: some View {
        section("Image and cover") {
            HStack {
                Button(card.imageFileName == nil ? "Add image…" : "Replace image…") { showsImagePicker = true }
                if card.imageFileName != nil {
                    Button("Remove image") { apply(.editCard(id: card.id, text: card.text, imageFileName: nil)) }
                }
            }
            Toggle("Use the image as cover", isOn: Binding(
                get: { card.isCover }, set: { value in update { $0.isCover = value } }))
                .disabled(card.imageFileName == nil)
        }
    }

    private var colorSection: some View {
        section("Card color") {
            HStack(spacing: 8) {
                swatch(nil)
                ForEach(TagColor.allCases) { swatch($0) }
            }
        }
    }

    private func swatch(_ color: TagColor?) -> some View {
        let selected = card.colorName == color?.rawValue
        return Button {
            update { $0.colorName = color?.rawValue }
        } label: {
            ZStack {
                Circle().fill(color.map { Color(hex: $0.hex) } ?? Color.clear)
                Circle().strokeBorder(Color.secondary, lineWidth: selected ? 3 : 1)
                if color == nil { Image(systemName: "slash.circle").foregroundStyle(.secondary) }
            }
            .frame(width: 26, height: 26)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(color.map { "Card color \($0.title)" } ?? "No card color")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.bold()).foregroundStyle(.secondary)
            content()
        }
    }

    // MARK: - Changes

    /// Saves the title and description; an emptied title keeps the previous one (spec R37).
    private func commitText() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, trimmed != card.text, card.isValid {
            apply(.editCard(id: card.id, text: trimmed, imageFileName: card.imageFileName))
        } else if trimmed.isEmpty {
            title = card.text
        }
        if notes != card.notes { update { $0.notes = notes } }
    }

    private func update(_ change: (inout CardDetails) -> Void) {
        var next = details
        change(&next)
        apply(.setCardDetails(id: card.id, next))
    }

    private func updateItem(_ id: UUID, _ change: (inout ChecklistEntry) -> Void) {
        update { details in
            guard let index = details.checklist.firstIndex(where: { $0.id == id }) else { return }
            change(&details.checklist[index])
        }
    }

    private func toggle(_ label: BoardLabel) {
        update { details in
            if details.labelIDs.contains(label.id) {
                details.labelIDs.removeAll { $0 == label.id }
            } else {
                details.labelIDs.append(label.id)
            }
        }
    }

    private func addLabel() {
        let snapshot = LabelSnapshot(id: UUID(), name: newLabelName, colorName: newLabelColor.rawValue)
        apply(.addLabel(snapshot))
        newLabelName = ""
    }

    private func addItem() {
        let text = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        newItemText = ""
        guard !text.isEmpty else { return }
        update { $0.checklist.append(ChecklistEntry(text: text)) }
    }

    private func setImage(_ store: () throws -> String) {
        do {
            let fileName = try store()
            try editor.apply(.editCard(id: card.id, text: card.text, imageFileName: fileName))
        } catch {
            report(error)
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

private extension Card {
    /// False once the card has been deleted (for example by undo while the panel is open).
    var isValid: Bool { list != nil }
}

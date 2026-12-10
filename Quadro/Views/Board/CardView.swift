import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A card: text with clickable links and an optional image (spec R9–R13).
struct CardView: View {
    let card: Card
    let editor: BoardEditor
    let report: (Error) -> Void

    @Environment(\.imageStore) private var imageStore
    @Environment(BoardInteraction.self) private var interaction
    @Environment(\.boardPalette) private var palette
    @State private var isEditing = false
    @State private var draftText = ""
    @State private var image: NSImage?
    @State private var showsImagePicker = false
    @FocusState private var editorFocused: Bool
    /// Keyboard focus is what makes a card the target of Return, Delete and ⌥ + arrow.
    @FocusState private var isFocused: Bool

    private var appearance: CardAppearance {
        CardAppearance.make(colorName: card.colorName, palette: palette, isGray: card.isInDoneOfTodoBoard)
    }

    var body: some View {
        let look = appearance
        VStack(alignment: .leading, spacing: 8) {
            if let image, card.isCover {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 96)
                    .clipped()
                    .grayscale(look.isGray ? 1 : 0)
                    .accessibilityLabel("Card cover")
            } else if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .grayscale(look.isGray ? 1 : 0)
                    .accessibilityLabel("Card image")
            }
            if isEditing {
                TextField("Card text", text: $draftText, axis: .vertical)
                    .lineLimit(1...10)
                    .focused($editorFocused)
                    .onSubmit(commitEdit)
                    .onExitCommand { isEditing = false }
                    .onAppear {
                        draftText = card.text
                        editorFocused = true
                    }
            } else if !card.text.isEmpty {
                Text(LinkDetector.attributedText(card.text))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.disabled)
            }
            CardChips(card: card, isGray: look.isGray)
        }
        .font(.system(size: 14))
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
        .padding(.top, image != nil && card.isCover ? 0 : 14)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Color(hex: look.textHex))
        .background(Color(hex: look.backgroundHex), in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            if interaction.selectedCardID == card.id {
                RoundedRectangle(cornerRadius: 8).strokeBorder(Color(hex: palette.inkHex), lineWidth: 2)
            }
        }
        .onTapGesture(count: 2) { interaction.detailCardID = card.id }
        .onTapGesture { interaction.selectedCardID = card.id }
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(phases: [.down, .repeat], action: handleKey)
        .onChange(of: isFocused) { if isFocused { interaction.selectedCardID = card.id } }
        .onChange(of: interaction.selectedCardID) { if interaction.selectedCardID == card.id { isFocused = true } }
        .contextMenu { menu }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            setImage { try imageStore.add(contentsOf: url) }
            return true
        }
        .fileImporter(isPresented: $showsImagePicker, allowedContentTypes: ImageStore.supportedTypes) { result in
            switch result {
            case .success(let url): setImage { try imageStore.add(contentsOf: url) }
            case .failure(let error): report(error)
            }
        }
        .task(id: card.imageFileName) { await loadImage() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(card.text.isEmpty ? "Card with image" : card.text)
        .accessibilityAddTraits(interaction.selectedCardID == card.id ? .isSelected : [])
        .accessibilityValue(positionDescription)
        .accessibilityAction(named: "Edit") { isEditing = true }
        .accessibilityAction(named: "Delete") { apply(.removeCard(id: card.id)) }
        .accessibilityActions { moveActions }
    }

    /// "2 of 5" within its list, for VoiceOver.
    private var positionDescription: String {
        guard let list = card.list, let index = list.sortedCards.firstIndex(where: { $0.id == card.id }) else { return "" }
        var parts = ["\(index + 1) of \(list.cardCount)"]
        if !card.labels.isEmpty { parts.append("labels " + card.labels.map { $0.name.isEmpty ? $0.color.title : $0.name }.sorted().joined(separator: ", ")) }
        if let due = card.dueDate {
            let date = due.formatted(date: .abbreviated, time: .omitted)
            parts.append(card.dueState(now: Date()) == .overdue ? "overdue, due \(date)" : "due \(date)")
        }
        let progress = card.checklistProgress
        if progress.total > 0 { parts.append("checklist \(progress.done) of \(progress.total) done") }
        return parts.joined(separator: ", ")
    }

    /// Move actions for VoiceOver users, offered only where the move is possible (spec R31).
    @ViewBuilder private var moveActions: some View {
        ForEach(Self.moves, id: \.name) { move in
            if let board = card.list?.board, let operation = CardMovement.operation(moving: card.id, move.direction, on: board) {
                Button(move.name) { apply(operation) }
            }
        }
    }

    private static let moves: [(name: String, direction: MoveDirection)] = [
        ("Move up", .up), ("Move down", .down), ("Move to previous list", .left), ("Move to next list", .right),
    ]

    @ViewBuilder private var menu: some View {
        Button("Details…") { interaction.detailCardID = card.id }
        Button("Edit text") { isEditing = true }
        Button("Add image…") { showsImagePicker = true }
        Button("Paste image") { setImage { try imageStore.add(data: try Self.pasteboardImageData(), originalName: "Pasted image") } }
            .disabled(!Self.pasteboardHasImage)
        if card.imageFileName != nil {
            Button("Remove image") { apply(.editCard(id: card.id, text: card.text, imageFileName: nil)) }
        }
        Button("Duplicate") { run { try editor.duplicateCard(card.id) } }
        Button("Archive") { apply(.archiveCard(id: card.id)) }
        Divider()
        Button("Delete card", role: .destructive) { apply(.removeCard(id: card.id)) }
    }

    /// Return edits, Delete removes and ⌥ + arrow moves this card (spec R31). Only while the card
    /// itself has focus, so typing in a text field is never taken for a command.
    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        guard isFocused, !isEditing else { return .ignored }
        let modifiers = press.modifiers.intersection([.command, .option, .control, .shift])
        if modifiers.isEmpty {
            if press.key == .return {
                isEditing = true
                return .handled
            }
            guard Self.isDeleteKey(press) else { return .ignored }
            interaction.selectedCardID = nil
            apply(.removeCard(id: card.id))
            return .handled
        }
        guard modifiers == .option, let direction = Self.direction(of: press.key), let board = card.list?.board else {
            return .ignored
        }
        if let operation = CardMovement.operation(moving: card.id, direction, on: board) { apply(operation) }
        return .handled
    }

    /// Backspace and forward delete; the key code differs between keyboards and test drivers.
    private static func isDeleteKey(_ press: KeyPress) -> Bool {
        press.key == .delete || press.key == .deleteForward || press.characters == "\u{8}" || press.characters == "\u{7F}"
    }

    private static func direction(of key: KeyEquivalent) -> MoveDirection? {
        switch key {
        case .upArrow: .up
        case .downArrow: .down
        case .leftArrow: .left
        case .rightArrow: .right
        default: nil
        }
    }

    private func commitEdit() {
        isEditing = false
        apply(.editCard(id: card.id, text: draftText, imageFileName: card.imageFileName))
    }

    /// Stores a new image for this card; a rejected file is reported and the card stays unchanged.
    private func setImage(_ store: () throws -> String) {
        do {
            let fileName = try store()
            try editor.apply(.editCard(id: card.id, text: card.text, imageFileName: fileName))
        } catch {
            report(error)
        }
    }

    private func run(_ change: () throws -> some Any) {
        do {
            _ = try change()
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

    private func loadImage() async {
        guard let fileName = card.imageFileName else {
            image = nil
            return
        }
        let store = imageStore
        let cgImage = await Task.detached { store.thumbnail(fileName: fileName, maxPixelSize: 720) }.value
        guard let cgImage else {
            image = nil
            return
        }
        image = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width / 2, height: cgImage.height / 2))
    }

    // MARK: - Pasteboard

    private static var pasteboardHasImage: Bool {
        NSPasteboard.general.canReadObject(forClasses: [NSImage.self], options: nil)
    }

    /// PNG data of the image on the general pasteboard.
    private static func pasteboardImageData() throws -> Data {
        let board = NSPasteboard.general
        if let png = board.data(forType: .png) { return png }
        if let tiff = board.data(forType: .tiff),
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            return png
        }
        throw ImageStoreError.unreadable(name: "Pasted image")
    }
}

private struct ImageStoreKey: EnvironmentKey {
    static let defaultValue = ImageStore.standard
}

extension EnvironmentValues {
    /// Where card images are stored.
    var imageStore: ImageStore {
        get { self[ImageStoreKey.self] }
        set { self[ImageStoreKey.self] = newValue }
    }
}

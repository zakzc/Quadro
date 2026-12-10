import SwiftUI

/// One list: editable title, its cards, and a composer to add cards (spec R6–R8).
struct ListColumnView: View {
    let list: BoardList
    let editor: BoardEditor
    @Binding var editingListID: UUID?
    let report: (Error) -> Void
    /// Set on the Done list of a To Do board: shrinks it to a strip (spec R20).
    var collapse: (() -> Void)?

    @State private var titleText = ""
    @State private var isAddingCard = false
    @State private var newCardText = ""
    @State private var confirmsDelete = false
    @State private var showsLimitAlert = false
    @State private var limitText = ""
    @State private var cardFrames: [UUID: CGRect] = [:]
    /// Where the card area sits inside the column, to tell "above the cards" from "below" for drops on the header or footer.
    @State private var cardAreaFrame = CGRect.zero
    @State private var cardScrollOffset: CGFloat = 0
    @State private var cardScroll = ScrollPosition()
    @FocusState private var titleFocused: Bool
    @FocusState private var composerFocused: Bool
    @Environment(DragController.self) private var controller
    @Environment(BoardInteraction.self) private var interaction
    @Environment(\.boardPalette) private var palette
    @Environment(\.boardHasImage) private var hasImage

    static let width: CGFloat = 300
    /// Narrowest a fixed list gets when it shares the board's width.
    static let minFlexibleWidth: CGFloat = 220
    /// Space below each card; part of the card's slot so the placeholder can match it exactly.
    private static let cardGap: CGFloat = 8
    /// To Do boards have three fixed lists that share the board's width.
    private var isFixed: Bool { list.board?.mode == .todo }
    private var contentSpace: String { "cards-\(list.id.uuidString)" }
    private var columnSpace: String { "column-\(list.id.uuidString)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            ScrollView {
                cardStack
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(columnSpace)) } action: { cardAreaFrame = $0 }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { _, new in cardScrollOffset = new }
            .scrollPosition($cardScroll)
            .scrollIndicators(.hidden)
            .dragAutoScroll(axis: .vertical, isActive: isCardDragActive, controller: controller, position: $cardScroll)
            footer
        }
        .padding(10)
        .frame(minWidth: isFixed ? Self.minFlexibleWidth : Self.width, maxWidth: isFixed ? .infinity : Self.width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(palette.listSurface(overImage: hasImage), in: RoundedRectangle(cornerRadius: 12))
        .confirmationDialog(
            "Delete \"\(list.title)\" and its \(list.cardCount) cards?",
            isPresented: $confirmsDelete, titleVisibility: .visible
        ) {
            Button("Delete list", role: .destructive, action: deleteList)
        } message: {
            Text("You can undo this with ⌘Z.")
        }
        .onChange(of: interaction.composerRequestListID) {
            guard interaction.composerRequestListID == list.id else { return }
            interaction.composerRequestListID = nil
            isAddingCard = true
            composerFocused = true
        }
        .coordinateSpace(.named(columnSpace))
        .overlay {
            // While a card is dragged, one invisible target covers the whole list, so the card goes
            // to this list wherever the pointer is over it (a scroll view alone only covers its content).
            if isCardDragActive {
                Color.clear
                    .contentShape(Rectangle())
                    .onDrop(of: [.cardDrag], delegate: CardDropDelegate(
                        listID: list.id,
                        controller: controller,
                        insertionIndex: { columnInsertionIndex(at: $0) },
                        apply: { operation in perform(operation) }))
            }
        }
        .accessibilityElement(children: .contain)
        .alert("Work-in-progress limit", isPresented: $showsLimitAlert) {
            TextField("Maximum cards", text: $limitText)
            Button("Set limit", action: commitLimit)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The list is marked when it holds more cards. Adding and dropping are never blocked.")
        }
        .accessibilityLabel("List \(list.title), \(list.cardCount) cards")
        .accessibilityActions { listActions }
    }

    // MARK: - Header

    @ViewBuilder private var header: some View {
        if isFixed {
            headerContent
        } else {
            draggableHeader
        }
    }

    private var draggableHeader: some View {
        headerContent
            .onDrag {
                controller.begin(.list(list.id), size: CGSize(width: Self.width + BoardView.columnGap, height: 0))
                controller.startWatchingMouse()
                return NSItemProvider.list(list.id)
            } preview: {
                Text(list.title).font(.headline).padding(10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            }
    }

    @ViewBuilder private var headerContent: some View {
        HStack {
            if isFixed {
                Text(list.title).font(.headline)
                statusBadges
                Spacer()
                limitMenu
                if let collapse {
                    Button(action: collapse) { Image(systemName: "chevron.right.2") }
                        .buttonStyle(.borderless)
                        .help("Collapse Done")
                        .accessibilityLabel("Collapse Done")
                }
            } else if editingListID == list.id {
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
                statusBadges
                Spacer()
                Menu {
                    Button("Rename") { editingListID = list.id }
                    Button("Collapse") { setCollapsed(true) }
                    limitButtons
                    Button("Duplicate list") { run { try editor.duplicateList(list.id) } }
                    Button("Archive list") { run { try editor.apply(.archiveList(id: list.id)) } }
                    Divider()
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

    /// The card count and, with a limit, "n/limit" marked with an icon and text when exceeded (spec R39, R46).
    @ViewBuilder private var statusBadges: some View {
        Text("\(list.cardCount)")
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        if let wip = list.wipText {
            Label(list.isOverWipLimit ? "\(wip) over limit" : wip,
                  systemImage: list.isOverWipLimit ? "exclamationmark.triangle.fill" : "gauge.with.dots.needle.33percent")
                .font(.caption)
                .foregroundStyle(list.isOverWipLimit ? Color.red : Color.secondary)
        }
    }

    @ViewBuilder private var limitButtons: some View {
        Button("Set limit…") {
            limitText = list.wipLimit.map(String.init) ?? ""
            showsLimitAlert = true
        }
        if list.wipLimit != nil {
            Button("Remove limit") { run { try editor.apply(.setWipLimit(id: list.id, limit: nil)) } }
        }
    }

    /// The limit menu of a fixed list (To Do boards allow limits but no other list changes).
    private var limitMenu: some View {
        Menu { limitButtons } label: { Image(systemName: "ellipsis") }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("List actions")
    }

    private func commitLimit() {
        let trimmed = limitText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let limit = Int(trimmed), limit >= 1 else {
            report(BoardEditorError.invalidLimit(Int(trimmed) ?? 0))
            return
        }
        run { try editor.apply(.setWipLimit(id: list.id, limit: limit)) }
    }

    private func setCollapsed(_ isCollapsed: Bool) {
        run { try editor.setCollapsed(list, isCollapsed) }
    }

    /// Runs a change and reports its error instead of ignoring it.
    private func run(_ change: () throws -> some Any) {
        do {
            _ = try change()
        } catch {
            report(error)
        }
    }

    /// Move, rename and delete for VoiceOver; fixed lists of a To Do board offer none.
    @ViewBuilder private var listActions: some View {
        if !isFixed, let board = list.board {
            let lists = board.sortedLists
            let index = lists.firstIndex { $0.id == list.id } ?? 0
            if index > 0 { Button("Move list left") { moveList(to: index - 1) } }
            if index < lists.count - 1 { Button("Move list right") { moveList(to: index + 1) } }
            Button("Rename") { editingListID = list.id }
            Button("Delete list", action: requestDelete)
        }
    }

    private func moveList(to index: Int) {
        do {
            try editor.apply(.moveList(id: list.id, to: index))
        } catch {
            report(error)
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
        if list.cardCount == 0 {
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
                .onAppear { composerFocused = true }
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

// MARK: - Cards and drag

extension ListColumnView {
    private enum Row: Identifiable {
        case card(Card)
        case placeholder

        var id: String {
            switch self {
            case .card(let card): card.id.uuidString
            case .placeholder: "placeholder"
            }
        }
    }

    /// True while a card is dragged, so this list may scroll toward its edges.
    private var isCardDragActive: Bool {
        if case .card = controller.item { return true }
        return false
    }

    /// The index at which the placeholder shows in this list, among the cards that are not dragged.
    private var placeholderIndex: Int? {
        guard let target = controller.cardTarget, target.listID == list.id else { return nil }
        return target.index
    }

    /// The cards that pass the board's search and filters.
    private var visibleCards: [Card] {
        let filter = interaction.filter
        guard filter.isActive else { return list.sortedCards }
        let now = Date()
        return list.sortedCards.filter { filter.matches($0, now: now) }
    }

    private var cardsExcludingDragged: [Card] {
        visibleCards.filter { !controller.isDragging(card: $0.id) }
    }

    /// Every card in order, with the placeholder inserted where the dragged card would land.
    /// The dragged card keeps its place in the list (collapsed) so its drag source stays alive.
    private var rows: [Row] {
        var result: [Row] = []
        var shown = 0
        for card in visibleCards {
            if controller.isDragging(card: card.id) {
                result.append(.card(card))
                continue
            }
            if placeholderIndex == shown { result.append(.placeholder) }
            result.append(.card(card))
            shown += 1
        }
        if let index = placeholderIndex, index >= shown { result.append(.placeholder) }
        return result
    }

    private var cardStack: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                switch row {
                case .card(let card):
                    cardSlot(card)
                case .placeholder:
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .frame(height: max(24, controller.draggedSize.height - Self.cardGap))
                        .padding(.bottom, Self.cardGap)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical, alignment: .top)
        .overlay(alignment: .top) {
            if list.cardCount == 0 && controller.cardTarget?.listID != list.id {
                Text("Add a card").font(.callout).foregroundStyle(.secondary).padding(.top, 8)
            }
        }
        .animation(.snappy(duration: 0.18), value: controller.cardTarget)
        .coordinateSpace(.named(contentSpace))

    }

    /// A card with its drag source. While a search or filter is active the visible cards are not the
    /// whole list, so dragging is off.
    @ViewBuilder private func cardSlot(_ card: Card) -> some View {
        let isDragged = controller.isDragging(card: card.id)
        let space = contentSpace
        let slot = CardView(card: card, editor: editor, report: report)
            .padding(.bottom, Self.cardGap)
            .frame(height: isDragged ? 0 : nil, alignment: .top)
            .clipped()
            .opacity(isDragged ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { cardFrames[card.id] = $0 }
        if interaction.filter.isActive {
            slot
        } else {
            slot.onDrag {
                let size = cardFrames[card.id]?.size ?? CGSize(width: Self.width, height: 48)
                controller.begin(.card(card.id), size: size)
                controller.startWatchingMouse()
                return NSItemProvider.card(card.id)
            } preview: {
                CardDragPreview(card: card)
            }
        }
    }

    /// Where the dragged card would be inserted among this list's other cards for a pointer position.
    private func insertionIndex(at point: CGPoint) -> Int {
        let frames = cardsExcludingDragged.compactMap { cardFrames[$0.id] }
        let midpoints = CardOrdering.midpoints(
            of: frames, axis: .vertical,
            placeholderIndex: placeholderIndex, placeholderSize: controller.draggedSize.height)
        return CardOrdering.insertionIndex(pointer: point.y, midpoints: midpoints)
    }

    /// Where a card dropped at `point` (in the column) goes: the top above the card area, the end below
    /// it, and inside it the place under the pointer, allowing for how far the cards are scrolled.
    private func columnInsertionIndex(at point: CGPoint) -> Int {
        if point.y < cardAreaFrame.minY { return 0 }
        if point.y > cardAreaFrame.maxY { return cardsExcludingDragged.count }
        return insertionIndex(at: CGPoint(x: point.x, y: point.y - cardAreaFrame.minY + cardScrollOffset))
    }

    private func perform(_ operation: BoardOperation) {
        do {
            try editor.apply(operation)
        } catch {
            report(error)
        }
    }
}

/// The picture that follows the pointer while a card is dragged.
private struct CardDragPreview: View {
    let card: Card

    var body: some View {
        Text(card.text.isEmpty ? "Image" : card.text)
            .lineLimit(4)
            .padding(10)
            .frame(width: ListColumnView.width - 20, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

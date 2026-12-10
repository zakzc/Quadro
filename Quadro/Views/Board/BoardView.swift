import AppKit
import SwiftData
import SwiftUI

/// An open board: its lists side by side, scrolling horizontally (spec R6–R13).
struct BoardView: View {
    let board: Board
    let close: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(AppLibrary.self) private var library
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.undoManager) private var undoManager
    @State private var interaction = BoardInteraction()
    @State private var backgroundImage: NSImage?
    @State private var showsBackgroundPicker = false
    @State private var editingListID: UUID?
    @State private var errorMessage: String?
    @State private var controller = DragController()
    @State private var boardScroll = ScrollPosition()
    @State private var listFrames: [UUID: CGRect] = [:]

    /// Space to the right of each list column; part of the column's slot like the card gap.
    static let columnGap: CGFloat = 12
    private static let boardSpace = "board"

    private var editor: BoardEditor {
        var editor = BoardEditor(board: board, context: context)
        editor.undoManager = undoManager
        editor.onUndoFailure = { report($0) }
        return editor
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if board.mode == .todo {
                todoColumns
            } else {
                kanbanColumns
            }
        }
        .foregroundStyle(Color(hex: palette.cardTextHex))
        .background { backgroundView }
        .environment(\.boardHasImage, backgroundImage != nil)
        .sheet(isPresented: Binding(get: { detailCard != nil }, set: { if !$0 { interaction.detailCardID = nil } })) {
            if let detailCard {
                CardDetailView(card: detailCard, board: board, editor: editor, report: report) {
                    interaction.detailCardID = nil
                }
                .environment(\.boardPalette, palette)
            }
        }
        .task(id: board.backgroundImageFileName) { await loadBackground() }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            setBackground(from: url)
            return true
        }
        .fileImporter(isPresented: $showsBackgroundPicker, allowedContentTypes: BackgroundImageService.supportedTypes) { result in
            switch result {
            case .success(let url): setBackground(from: url)
            case .failure(let error): report(error)
            }
        }
        .environment(\.colorScheme, palette.isDark ? .dark : .light)
        .environment(\.boardPalette, palette)
        .environment(controller)
        .environment(interaction)
        .focusedSceneValue(\.newCardAction, newCard)
        .onDisappear { undoManager?.removeAllActions() }
        .alert("Something went wrong", isPresented: errorBinding) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var detailCard: Card? {
        guard let id = interaction.detailCardID else { return nil }
        return board.lists.lazy.flatMap(\.cards).first { $0.id == id }
    }

    private var palette: Palette { Palette.resolved(board.palette, systemIsDark: systemScheme == .dark) }

    private var kanbanColumns: some View {
        ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(rows) { row in
                        switch row {
                        case .list(let list):
                            columnSlot(list)
                        case .placeholder:
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                                .frame(width: ListColumnView.width)
                                .padding(.trailing, Self.columnGap)
                                .accessibilityHidden(true)
                        }
                    }
                    addListButton
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .animation(.snappy(duration: 0.2), value: controller.listTarget)
                .coordinateSpace(.named(Self.boardSpace))
                .onDrop(of: [.listDrag], delegate: ListDropDelegate(
                    controller: controller,
                    insertionIndex: { listInsertionIndex(at: $0) },
                    apply: { operation in perform(operation) }))
                .padding(16)
            }
        .scrollPosition($boardScroll)
        .dragAutoScroll(axis: .horizontal, isActive: controller.isDragging, controller: controller, position: $boardScroll)
    }

    /// A To Do board: Todo and Doing share the width; Done is a full column or a narrow strip (R19–R21).
    private var todoColumns: some View {
        HStack(alignment: .top, spacing: Self.columnGap) {
            ForEach(board.sortedLists) { list in
                if list.kind == .done && board.isDoneCollapsed {
                    DoneStripView(list: list, expand: { setDoneCollapsed(false) }, apply: perform)
                } else {
                    ListColumnView(
                        list: list, editor: editor, editingListID: $editingListID, report: report,
                        collapse: list.kind == .done ? { setDoneCollapsed(true) } : nil)
                }
            }
        }
        .animation(.snappy(duration: 0.25), value: board.isDoneCollapsed)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Background

    @ViewBuilder private var backgroundView: some View {
        ZStack {
            Color(hex: palette.backgroundHex)
            if let backgroundImage {
                Image(nsImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            }
        }
        .clipped()
        .ignoresSafeArea()
    }

    /// Picking a palette replaces any background picture and deletes its stored copy (spec R28).
    private func choosePalette(_ palette: Palette?) {
        if board.backgroundImageFileName != nil { setBackgroundImage(nil) }
        perform(.setPalette(palette))
    }

    /// Copies the picked or dropped file into the library and shows it; a rejected file leaves the background as it was.
    private func setBackground(from url: URL) {
        let service = BackgroundImageService.standard
        do {
            let fileName = try service.add(contentsOf: url)
            do {
                try library.store.setBackgroundImage(board, fileName: fileName, service: service)
            } catch {
                service.remove(fileName: fileName)
                throw error
            }
        } catch {
            report(error)
        }
    }

    private func setBackgroundImage(_ fileName: String?) {
        do {
            try library.store.setBackgroundImage(board, fileName: fileName, service: .standard)
        } catch {
            report(error)
        }
    }

    private func loadBackground() async {
        guard let fileName = board.backgroundImageFileName else {
            backgroundImage = nil
            return
        }
        let url = BackgroundImageService.standard.url(for: fileName)
        let image = await Task.detached { NSImage(contentsOf: url) }.value
        if image == nil { report(BackgroundImageError.image(.unreadable(name: fileName))) }
        backgroundImage = image
    }

    private func setDoneCollapsed(_ isCollapsed: Bool) {
        do {
            try library.store.setDoneCollapsed(board, isCollapsed)
        } catch {
            report(error)
        }
    }

    private enum Row: Identifiable {
        case list(BoardList)
        case placeholder

        var id: String {
            switch self {
            case .list(let list): list.id.uuidString
            case .placeholder: "placeholder"
            }
        }
    }

    /// Lists in order with the placeholder where a dragged list would land. The dragged list keeps
    /// its place (collapsed) so its drag source stays alive.
    private var rows: [Row] {
        var result: [Row] = []
        var shown = 0
        let target = controller.listTarget
        for list in board.sortedLists {
            if controller.isDragging(list: list.id) {
                result.append(.list(list))
                continue
            }
            if target == shown { result.append(.placeholder) }
            result.append(.list(list))
            shown += 1
        }
        if let target, target >= shown { result.append(.placeholder) }
        return result
    }

    private func columnSlot(_ list: BoardList) -> some View {
        let isDragged = controller.isDragging(list: list.id)
        let space = Self.boardSpace
        return ListColumnView(list: list, editor: editor, editingListID: $editingListID, report: report)
            .padding(.trailing, Self.columnGap)
            .frame(width: isDragged ? 0 : nil, alignment: .leading)
            .clipped()
            .opacity(isDragged ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { listFrames[list.id] = $0 }
    }

    /// Where a dragged list would be inserted among the other lists for a pointer position.
    private func listInsertionIndex(at point: CGPoint) -> Int {
        let frames = board.sortedLists.filter { !controller.isDragging(list: $0.id) }.compactMap { listFrames[$0.id] }
        let midpoints = CardOrdering.midpoints(
            of: frames, axis: .horizontal,
            placeholderIndex: controller.listTarget, placeholderSize: controller.draggedSize.width)
        return CardOrdering.insertionIndex(pointer: point.x, midpoints: midpoints)
    }

    // MARK: - Keyboard (spec R31)

    /// ⌘N: opens the card composer in the selected card's list, or in the first list.
    private func newCard() {
        let selected = board.sortedLists.first { list in list.cards.contains { $0.id == interaction.selectedCardID } }
        guard let list = selected ?? board.sortedLists.first else { return }
        interaction.composerRequestListID = list.id
    }

    private func perform(_ operation: BoardOperation) {
        do {
            try editor.apply(operation)
        } catch {
            report(error)
        }
    }

    private var header: some View {
        HStack {
            Button("Boards", systemImage: "chevron.left", action: close)
            Text(board.name).font(.title2.bold())
            Spacer()
            PalettePicker(
                current: board.palette, hasImage: board.backgroundImageFileName != nil,
                choose: choosePalette, chooseImage: { showsBackgroundPicker = true },
                removeImage: { setBackgroundImage(nil) })
        }
        .padding(12)
    }

    private var addListButton: some View {
        Button(action: addList) {
            Label("Add a list", systemImage: "plus")
                .frame(width: ListColumnView.width - 24, alignment: .leading)
                .padding(12)
        }
        .buttonStyle(.plain)
        .background(palette.listSurface(overImage: backgroundImage != nil), in: RoundedRectangle(cornerRadius: 12))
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

private struct NewCardActionKey: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    /// Opens a card composer on the open board (⌘N).
    var newCardAction: (() -> Void)? {
        get { self[NewCardActionKey.self] }
        set { self[NewCardActionKey.self] = newValue }
    }
}

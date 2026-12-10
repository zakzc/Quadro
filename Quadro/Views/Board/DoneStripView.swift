import SwiftUI

/// A collapsed list (the Done list of a To Do board, or any Kanban list): a narrow strip with the title and card count.
/// It still accepts dropped cards (spec R20, R21).
struct DoneStripView: View {
    let list: BoardList
    let expand: () -> Void
    let apply: (BoardOperation) -> Void

    @Environment(DragController.self) private var controller
    @Environment(\.boardPalette) private var palette
    @Environment(\.boardHasImage) private var hasImage

    static let width: CGFloat = 56

    private var isDropTarget: Bool { controller.cardTarget?.listID == list.id }

    var body: some View {
        VStack(spacing: 10) {
            Button(action: expand) { Image(systemName: "chevron.left.2") }
                .buttonStyle(.borderless)
                .help("Expand \(list.title)")
                .accessibilityLabel("Expand \(list.title)")
            Text("\(list.cardCount)")
                .font(.headline.monospacedDigit())
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(.quaternary, in: Capsule())
            Text(list.title)
                .font(.headline)
                .fixedSize()
                .rotationEffect(.degrees(90))
                .frame(width: 20, height: 80)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .frame(width: Self.width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(palette.listSurface(overImage: hasImage), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            if isDropTarget {
                RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: palette.inkHex), lineWidth: 2)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onDrop(of: [.cardDrag], delegate: CardDropDelegate(
            listID: list.id, controller: controller,
            insertionIndex: { _ in list.cardCount }, apply: apply))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("List \(list.title), \(list.cardCount) cards, collapsed")
    }
}

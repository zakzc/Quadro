import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Providers for in-app drags. Cards and lists use different types so a drop target only
/// receives the kind of item it handles.
extension NSItemProvider {
    static func card(_ id: UUID) -> NSItemProvider {
        NSItemProvider(object: id.uuidString as NSString)
    }

    static func list(_ id: UUID) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.json.identifier, visibility: .ownProcess) { done in
            done(Data(id.uuidString.utf8), nil)
            return nil
        }
        return provider
    }
}

extension UTType {
    /// Type of the drag items for cards.
    static let cardDrag = UTType.utf8PlainText
    /// Type of the drag items for lists.
    static let listDrag = UTType.json
}

/// Receives card drags over one list: shows the placeholder while hovering and applies the move on drop.
struct CardDropDelegate: DropDelegate {
    let listID: UUID
    let controller: DragController
    /// The insertion index among the list's other cards for a pointer position.
    let insertionIndex: (CGPoint) -> Int
    let apply: (BoardOperation) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        if case .card = controller.item { return true }
        return false
    }

    func dropEntered(info: DropInfo) {
        controller.hoverCard(listID: listID, index: insertionIndex(info.location))
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        controller.hoverCard(listID: listID, index: insertionIndex(info.location))
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if controller.cardTarget?.listID == listID { controller.leaveCardTarget() }
    }

    func performDrop(info: DropInfo) -> Bool {
        // Place the card for the exact drop position: the last hover may have been cleared by the
        // exit of an overlapping drop target.
        controller.hoverCard(listID: listID, index: insertionIndex(info.location))
        guard let operation = controller.drop() else { return false }
        apply(operation)
        return true
    }
}

/// Receives list drags over the board: shows the placeholder column and applies the reorder.
struct ListDropDelegate: DropDelegate {
    let controller: DragController
    let insertionIndex: (CGPoint) -> Int
    let apply: (BoardOperation) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        if case .list = controller.item { return true }
        return false
    }

    func dropEntered(info: DropInfo) {
        controller.hoverList(index: insertionIndex(info.location))
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        controller.hoverList(index: insertionIndex(info.location))
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        controller.leaveListTarget()
    }

    func performDrop(info: DropInfo) -> Bool {
        guard let operation = controller.drop() else { return false }
        apply(operation)
        return true
    }
}

/// Scrolls a scroll view while a drag is near its edge (spec R16).
struct DragAutoScroll: ViewModifier {
    let axis: Axis
    /// Whether the current drag should scroll this view.
    let isActive: Bool
    let controller: DragController
    @Binding var position: ScrollPosition

    private struct Metrics: Equatable {
        var offset: CGFloat = 0
        var content: CGFloat = 0
        var container: CGFloat = 0
    }

    @State private var metrics = Metrics()
    @State private var frame = CGRect.zero

    private let autoScroll = AutoScroll(threshold: 60, maxSpeed: 14)

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Metrics.self) { geometry in
                if axis == .horizontal {
                    Metrics(offset: geometry.contentOffset.x, content: geometry.contentSize.width, container: geometry.containerSize.width)
                } else {
                    Metrics(offset: geometry.contentOffset.y, content: geometry.contentSize.height, container: geometry.containerSize.height)
                }
            } action: { _, new in
                metrics = new
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .task(id: isActive) {
                guard isActive else { return }
                while !Task.isCancelled {
                    step()
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
    }

    /// One scroll tick toward the edge the pointer is near, if it is over this view.
    private func step() {
        guard let pointer = controller.pointer, frame.contains(pointer) else { return }
        let along = axis == .horizontal ? pointer.x : pointer.y
        let lower = axis == .horizontal ? frame.minX : frame.minY
        let upper = axis == .horizontal ? frame.maxX : frame.maxY
        let velocity = autoScroll.velocity(pointer: along, lower: lower, upper: upper)
        guard velocity != 0 else { return }
        let maxOffset = max(0, metrics.content - metrics.container)
        let target = min(max(0, metrics.offset + velocity), maxOffset)
        guard target != metrics.offset else { return }
        if axis == .horizontal {
            position.scrollTo(x: target)
        } else {
            position.scrollTo(y: target)
        }
    }
}

extension View {
    /// Auto-scroll for drags; see `DragAutoScroll`.
    func dragAutoScroll(
        axis: Axis, isActive: Bool, controller: DragController, position: Binding<ScrollPosition>
    ) -> some View {
        modifier(DragAutoScroll(axis: axis, isActive: isActive, controller: controller, position: position))
    }
}

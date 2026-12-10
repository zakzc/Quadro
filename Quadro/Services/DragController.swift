import AppKit
import Foundation
import Observation

/// What is being dragged.
enum DragItem: Equatable {
    case card(UUID)
    case list(UUID)
}

/// The state of one drag on a board: what is dragged and where it would land.
/// Views feed it hover positions; a drop turns it into a `BoardOperation`.
@MainActor
@Observable
final class DragController {
    /// Where a card would land: a list and the index among that list's other cards.
    struct CardTarget: Equatable {
        let listID: UUID
        let index: Int
    }

    private(set) var item: DragItem?
    private(set) var cardTarget: CardTarget?
    private(set) var listTarget: Int?
    /// Pointer position in window coordinates (top-left origin), updated while dragging.
    private(set) var pointer: CGPoint?
    /// Size of the dragged card or list, used for the placeholder.
    private(set) var draggedSize: CGSize = .zero

    private var watcher: Task<Void, Never>?

    /// Whether to end a drag when the mouse button is up. UI tests post synthetic mouse events that
    /// do not set the button state, so they turn this off.
    nonisolated(unsafe) static var watchesMouseButton = true

    var isDragging: Bool { item != nil }

    func isDragging(card id: UUID) -> Bool { item == .card(id) }
    func isDragging(list id: UUID) -> Bool { item == .list(id) }

    /// Starts a drag. Also starts watching the mouse so a drag that ends without a drop
    /// (Esc, or released outside every list) is cleaned up (spec R17, R18).
    func begin(_ newItem: DragItem, size: CGSize = .zero) {
        cancel()
        item = newItem
        draggedSize = size
    }

    func hoverCard(listID: UUID, index: Int) {
        guard case .card = item else { return }
        cardTarget = CardTarget(listID: listID, index: max(0, index))
    }

    func hoverList(index: Int) {
        guard case .list = item else { return }
        listTarget = max(0, index)
    }

    func leaveCardTarget() { cardTarget = nil }

    func leaveListTarget() { listTarget = nil }

    func updatePointer(_ point: CGPoint) { pointer = point }

    /// Ends the drag and returns the change to apply, or `nil` when nothing should change.
    func drop() -> BoardOperation? {
        defer { reset() }
        switch item {
        case .card(let id):
            guard let target = cardTarget else { return nil }
            return .moveCard(id: id, toListID: target.listID, at: target.index)
        case .list(let id):
            guard let index = listTarget else { return nil }
            return .moveList(id: id, to: index)
        case nil:
            return nil
        }
    }

    /// Ends the drag without changing anything; the dragged item returns to its place.
    func cancel() { reset() }

    /// Polls the mouse button: SwiftUI reports no end for drags that do not drop on a target.
    func startWatchingMouse() {
        guard Self.watchesMouseButton else { return }
        watcher?.cancel()
        watcher = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            while !Task.isCancelled {
                if NSEvent.pressedMouseButtons & 1 == 0 {
                    self?.cancel()
                    return
                }
                if let window = NSApp.keyWindow, let view = window.contentView {
                    let point = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
                    let y = view.isFlipped ? point.y : view.bounds.height - point.y
                    self?.updatePointer(CGPoint(x: point.x, y: y))
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func reset() {
        watcher?.cancel()
        watcher = nil
        item = nil
        cardTarget = nil
        listTarget = nil
        pointer = nil
        draggedSize = .zero
    }
}

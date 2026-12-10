import CoreGraphics
import Foundation

enum LayoutAxis {
    case horizontal, vertical
}

/// Pure geometry for drag and drop: where a dragged item would be inserted.
enum CardOrdering {
    /// The number of `midpoints` the pointer has passed: the insertion index among the items.
    static func insertionIndex(pointer: CGFloat, midpoints: [CGFloat]) -> Int {
        midpoints.filter { $0 < pointer }.count
    }

    /// Midpoints of `frames` along `axis`, as they would be without the placeholder: items at or
    /// after `placeholderIndex` are displaced by `placeholderSize`. Without this correction the
    /// insertion index would flip back and forth as the placeholder moves the items.
    static func midpoints(
        of frames: [CGRect], axis: LayoutAxis, placeholderIndex: Int?, placeholderSize: CGFloat
    ) -> [CGFloat] {
        frames.enumerated().map { index, frame in
            let mid = axis == .vertical ? frame.midY : frame.midX
            guard let placeholderIndex, index >= placeholderIndex else { return mid }
            return mid - placeholderSize
        }
    }
}

/// How fast to scroll while the pointer is near an edge of a scroll area (spec R16).
struct AutoScroll {
    /// Distance from an edge inside which scrolling starts.
    let threshold: CGFloat
    /// Points per tick at the edge or beyond it.
    let maxSpeed: CGFloat

    /// Negative toward the lower edge, positive toward the upper edge, zero in the middle.
    func velocity(pointer: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        guard threshold > 0 else { return 0 }
        if pointer < lower + threshold {
            let depth = min(1, (lower + threshold - pointer) / threshold)
            return -maxSpeed * depth
        }
        if pointer > upper - threshold {
            let depth = min(1, (pointer - (upper - threshold)) / threshold)
            return maxSpeed * depth
        }
        return 0
    }
}

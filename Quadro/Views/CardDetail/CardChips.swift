import SwiftUI

/// The small badges under a card's text: labels, due date, checklist progress and a notes mark
/// (spec R33–R35). Each badge carries text or a shape, never color alone. Grayscale on Done cards (R48).
struct CardChips: View {
    let card: Card
    let isGray: Bool
    var now: Date = Date()

    var body: some View {
        let state = card.dueState(now: now)
        let hasChips = !card.labels.isEmpty || card.dueDate != nil || !card.checklistItems.isEmpty || !card.notes.isEmpty
        if hasChips {
            FlowLayout(spacing: 4) {
                ForEach(card.labels.sorted { $0.name < $1.name }, id: \.id) { label in
                    chip(label.name.isEmpty ? label.color.title : label.name, symbol: label.color.symbol,
                         tint: Color(hex: label.color.hex))
                }
                if let due = card.dueDate {
                    let date = due.formatted(date: .abbreviated, time: .omitted)
                    if state == .overdue {
                        chip("Overdue · \(date)", symbol: "exclamationmark.triangle.fill", tint: .red)
                    } else {
                        chip(date, symbol: "calendar", tint: .secondary)
                    }
                }
                if !card.checklistItems.isEmpty {
                    let progress = card.checklistProgress
                    chip("\(progress.done)/\(progress.total)",
                         symbol: card.isChecklistComplete ? "checkmark.circle.fill" : "checklist",
                         tint: card.isChecklistComplete ? .green : .secondary)
                }
                if !card.notes.isEmpty {
                    chip("Notes", symbol: "text.alignleft", tint: .secondary)
                }
            }
            .grayscale(isGray ? 1 : 0)
        }
    }

    private func chip(_ text: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(text)
        }
        .font(.caption)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(tint.opacity(0.2), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

/// Lays children out left to right and wraps to a new line when the row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowHeight), origins)
    }
}

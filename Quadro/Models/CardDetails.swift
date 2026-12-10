import Foundation

/// One of the eight colors for labels and cards. Each has its own symbol so a label is never
/// told apart by color alone (spec R33).
enum TagColor: String, CaseIterable, Identifiable, Sendable {
    case red, orange, yellow, green, teal, blue, purple, pink

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// Base color as 0xRRGGBB.
    var hex: UInt32 {
        switch self {
        case .red: 0xE5484D
        case .orange: 0xF76B15
        case .yellow: 0xF5C400
        case .green: 0x30A46C
        case .teal: 0x12A594
        case .blue: 0x3E63DD
        case .purple: 0x8E4EC6
        case .pink: 0xD6409F
        }
    }

    /// SF Symbol shown on label chips next to the name.
    var symbol: String {
        switch self {
        case .red: "circle.fill"
        case .orange: "square.fill"
        case .yellow: "triangle.fill"
        case .green: "diamond.fill"
        case .teal: "hexagon.fill"
        case .blue: "star.fill"
        case .purple: "heart.fill"
        case .pink: "moon.fill"
        }
    }
}

/// One checklist line as the editor sees it.
struct ChecklistEntry: Equatable, Identifiable {
    var id = UUID()
    var text: String
    var isDone = false
}

/// Everything on a card beyond its title and image: the unit of change for the detail panel.
struct CardDetails: Equatable {
    var notes = ""
    var dueDate: Date?
    /// Show the card's image as a cover at the top.
    var isCover = false
    /// Raw value of a `TagColor`, or `nil` for no color.
    var colorName: String?
    var labelIDs: [UUID] = []
    var checklist: [ChecklistEntry] = []

    /// Earliest and latest due dates accepted; anything else is treated as invalid (spec R37).
    static let validDates: ClosedRange<Date> = Date(timeIntervalSince1970: 0)...Date(timeIntervalSince1970: 7_258_118_400)

    /// This value with invalid parts replaced by those of `previous`: blank checklist lines are
    /// dropped, an out-of-range due date and an unknown color keep the previous value (spec R37).
    func sanitized(keeping previous: CardDetails) -> CardDetails {
        var result = self
        if let date = dueDate, !Self.validDates.contains(date) { result.dueDate = previous.dueDate }
        if let name = colorName, TagColor(rawValue: name) == nil { result.colorName = previous.colorName }
        result.checklist = checklist.compactMap { entry in
            let text = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : ChecklistEntry(id: entry.id, text: text, isDone: entry.isDone)
        }
        return result
    }
}

/// How a card's due date reads.
enum DueState: Equatable {
    case none
    case upcoming
    case overdue

    /// A past due date is overdue unless the card is in the Done list of a To Do board; Kanban
    /// boards have no completion state, so there it is always overdue (spec R34, R48).
    static func of(dueDate: Date?, now: Date, isInDoneOfTodoBoard: Bool) -> DueState {
        guard let dueDate else { return .none }
        if isInDoneOfTodoBoard { return .upcoming }
        return dueDate < now ? .overdue : .upcoming
    }
}

/// The colors a card is drawn with (spec R47, R48).
struct CardAppearance: Equatable {
    let backgroundHex: UInt32
    let textHex: UInt32
    let isGray: Bool

    /// How much of the card color is mixed into the card surface.
    static let tintStrength = 0.28

    /// The surface and text of a card: its color tinted into the palette's card surface, or all
    /// gray when `isGray` (a card in Done on a To Do board).
    static func make(colorName: String?, palette: Palette, isGray: Bool) -> CardAppearance {
        var background = palette.cardHex
        if let colorName, let color = TagColor(rawValue: colorName) {
            background = mix(palette.cardHex, color.hex, amount: tintStrength)
        }
        if isGray { background = gray(of: background) }
        return CardAppearance(backgroundHex: background, textHex: palette.cardTextHex, isGray: isGray)
    }

    private static func mix(_ base: UInt32, _ tint: UInt32, amount: Double) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let a = Double((base >> shift) & 0xFF), b = Double((tint >> shift) & 0xFF)
            return UInt32((a + (b - a) * amount).rounded())
        }
        return channel(16) << 16 | channel(8) << 8 | channel(0)
    }

    private static func gray(of hex: UInt32) -> UInt32 {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        let value = UInt32((0.299 * r + 0.587 * g + 0.114 * b).rounded())
        return value << 16 | value << 8 | value
    }
}

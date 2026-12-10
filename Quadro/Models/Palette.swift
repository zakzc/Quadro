import Foundation

/// The four board palettes. Background and ink are the colors of Disegno's `CanvasBackground`
/// (themselves Sereia's); the list, card and card-text colors are chosen here so card text keeps
/// a contrast of at least 4.5 : 1 (spec R23).
enum Palette: String, CaseIterable, Identifiable, Sendable {
    case dark, light, solarized, sepia

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dark: "Dark"
        case .light: "Light"
        case .solarized: "Solarized"
        case .sepia: "Sepia"
        }
    }

    /// Dark palettes get the dark variant of system controls.
    var isDark: Bool { self == .dark || self == .solarized }

    /// Board background as 0xRRGGBB.
    var backgroundHex: UInt32 {
        switch self {
        case .dark: 0x1E1E1E
        case .light: 0xF5F5F5
        case .solarized: 0x002B36
        case .sepia: 0xD8C3A0
        }
    }

    /// Ink (accents, selection, icons) as 0xRRGGBB.
    var inkHex: UInt32 {
        switch self {
        case .dark: 0xBDBDBD
        case .light: 0x4A4A4A
        case .solarized: 0x859900
        case .sepia: 0x9C2F2F
        }
    }

    /// List surface.
    var listHex: UInt32 {
        switch self {
        case .dark: 0x262626
        case .light: 0xE6E6E6
        case .solarized: 0x00212B
        case .sepia: 0xC8B089
        }
    }

    /// Card surface.
    var cardHex: UInt32 {
        switch self {
        case .dark: 0x2B2B2B
        case .light: 0xFFFFFF
        case .solarized: 0x073642
        case .sepia: 0xF3E9D6
        }
    }

    /// Text on cards and on list surfaces.
    var cardTextHex: UInt32 {
        switch self {
        case .dark: 0xEDEDED
        case .light: 0x1F1F1F
        case .solarized: 0xEEE8D5
        case .sepia: 0x3B2A1A
        }
    }

    /// The palette to show: the board's choice, or Dark/Light following the Mac (spec R24).
    static func resolved(_ chosen: Palette?, systemIsDark: Bool) -> Palette {
        chosen ?? (systemIsDark ? .dark : .light)
    }

    /// WCAG contrast ratio between two colors.
    static func contrast(_ first: UInt32, _ second: UInt32) -> Double {
        let a = luminance(first), b = luminance(second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private static func luminance(_ hex: UInt32) -> Double {
        func channel(_ value: UInt32) -> Double {
            let srgb = Double(value) / 255
            return srgb <= 0.03928 ? srgb / 12.92 : pow((srgb + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel((hex >> 16) & 0xFF) + 0.7152 * channel((hex >> 8) & 0xFF) + 0.0722 * channel(hex & 0xFF)
    }
}

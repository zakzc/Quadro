import SwiftUI

extension Color {
    /// A color from 0xRRGGBB.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

private struct BoardPaletteKey: EnvironmentKey {
    static let defaultValue = Palette.dark
}

extension EnvironmentValues {
    /// The palette the open board is drawn with.
    var boardPalette: Palette {
        get { self[BoardPaletteKey.self] }
        set { self[BoardPaletteKey.self] = newValue }
    }
}

/// The menu that sets a board's palette (spec R23, R24).
struct PalettePicker: View {
    let current: Palette?
    let choose: (Palette?) -> Void

    var body: some View {
        Menu("Palette", systemImage: "paintpalette") {
            Picker("Palette", selection: Binding(get: { current }, set: choose)) {
                Text("Match system").tag(Palette?.none)
                Divider()
                ForEach(Palette.allCases) { palette in
                    Text(palette.title).tag(Palette?.some(palette))
                }
            }
            .pickerStyle(.inline)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Palette")
    }
}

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

private struct BoardHasImageKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True when the board shows a background picture; list surfaces turn translucent (spec R25).
    var boardHasImage: Bool {
        get { self[BoardHasImageKey.self] }
        set { self[BoardHasImageKey.self] = newValue }
    }
}

extension Palette {
    /// The list surface color; see-through over a picture so the picture still shows. Dark palettes
    /// are 15% more transparent than light ones, because a dark surface hides a picture most.
    func listSurface(overImage: Bool) -> Color {
        Color(hex: listHex).opacity(overImage ? (isDark ? 0.75 : 0.88) : 1)
    }
}

/// The menu that sets a board's palette or background picture (spec R23–R25, R28).
struct PalettePicker: View {
    let current: Palette?
    let hasImage: Bool
    let choose: (Palette?) -> Void
    let chooseImage: () -> Void
    let removeImage: () -> Void

    var body: some View {
        Menu("Background", systemImage: "paintpalette") {
            Picker("Palette", selection: Binding(get: { hasImage ? nil : current }, set: choose)) {
                Text("Match system").tag(Palette?.none)
                Divider()
                ForEach(Palette.allCases) { palette in
                    Text(palette.title).tag(Palette?.some(palette))
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Image from file…", action: chooseImage)
            if hasImage { Button("Remove image", action: removeImage) }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Background")
    }
}

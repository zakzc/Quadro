import SwiftData
import SwiftUI

/// App entry point.
@main
struct QuadroApp: App {
    @State private var library = QuadroApp.makeLibrary()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .modelContainer(library.container)
        }
        .commands {
            CommandGroup(replacing: .newItem) { NewCardCommand() }
            CommandGroup(after: .textEditing) { FindCardsCommand() }
        }
    }

    /// The real library, or an in-memory one with sample data when launched by UI tests.
    @MainActor private static func makeLibrary() -> AppLibrary {
        guard CommandLine.arguments.contains("-QuadroUITesting") else { return AppLibrary() }
        DragController.watchesMouseButton = false
        let library = AppLibrary(location: .inMemory)
        UITestSeed.populate(library)
        return library
    }
}

/// The "New Card" menu item (⌘N); it acts on the open board and is disabled in the gallery.
private struct NewCardCommand: View {
    @FocusedValue(\.newCardAction) private var newCard

    var body: some View {
        Button("New Card") { newCard?() }
            .keyboardShortcut("n")
            .disabled(newCard == nil)
    }
}

/// The "Find Cards" menu item (⌘F); it focuses the board's search field.
private struct FindCardsCommand: View {
    @FocusedValue(\.findAction) private var find

    var body: some View {
        Button("Find Cards") { find?() }
            .keyboardShortcut("f")
            .disabled(find == nil)
    }
}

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

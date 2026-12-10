import SwiftData
import SwiftUI

/// App entry point.
@main
struct QuadroApp: App {
    @State private var library = AppLibrary()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .modelContainer(library.container)
        }
    }
}

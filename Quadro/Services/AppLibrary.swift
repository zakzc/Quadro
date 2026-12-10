import Foundation
import Observation
import SwiftData

/// The open library: the container, the store, and any message to show at startup.
@MainActor
@Observable
final class AppLibrary {
    let container: ModelContainer
    let store: BoardStore
    /// Set when the library on disk could not be opened or cleaned up; shown to the user.
    private(set) var startupMessage: String?

    init(location: QuadroSchema.Location = .standard) {
        var message: String?
        let opened: ModelContainer
        switch QuadroSchema.openContainer(location: location) {
        case .success(let container):
            opened = container
        case .failure(let failure):
            message = failure.message
            do {
                opened = try QuadroSchema.makeContainer(location: .inMemory)
            } catch {
                fatalError("Quadro cannot create even a temporary library: \(error.localizedDescription)")
            }
        }
        container = opened
        store = BoardStore(context: opened.mainContext)
        do {
            try store.purgeExpired()
        } catch {
            message = message ?? error.localizedDescription
        }
        startupMessage = message
    }

    /// Hides the startup message once the user has seen it.
    func dismissStartupMessage() { startupMessage = nil }
}

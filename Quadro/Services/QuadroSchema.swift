import Foundation
import SwiftData

/// Why the store could not be opened, in words the user can act on.
struct StoreOpenFailure: Error, Equatable {
    let message: String
}

/// The SwiftData schema and the one place that builds containers.
enum QuadroSchema {
    enum Location {
        case inMemory
        case file(URL)
        /// The app's default store in its container.
        case standard
    }

    static let storeName = "Quadro"

    /// Builds a container for the model types at `location`.
    static func makeContainer(location: Location) throws -> ModelContainer {
        let schema = Schema([Board.self, BoardList.self, Card.self, BoardLabel.self, ChecklistItem.self])
        let configuration: ModelConfiguration
        switch location {
        case .inMemory:
            configuration = ModelConfiguration(storeName, schema: schema, isStoredInMemoryOnly: true)
        case .file(let url):
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: schema, url: url)
        case .standard:
            configuration = ModelConfiguration(storeName, schema: schema)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    /// Like `makeContainer`, but reports failure as a message naming the store file.
    static func openContainer(location: Location) -> Result<ModelContainer, StoreOpenFailure> {
        do {
            return .success(try makeContainer(location: location))
        } catch {
            let name: String
            switch location {
            case .file(let url): name = url.lastPathComponent
            case .standard, .inMemory: name = storeName
            }
            let message = "The library file \"\(name)\" could not be opened (\(error.localizedDescription)). "
                + "Quadro is using a temporary library; your boards on disk were not changed."
            return .failure(StoreOpenFailure(message: message))
        }
    }
}

import Foundation
import SwiftData
@testable import Quadro

/// A store on an in-memory container, with a controllable clock. Keeps the container alive.
@MainActor
struct TestEnvironment {
    let container: ModelContainer
    let store: BoardStore
    let clock: TestClock

    init(now: Date = Date(timeIntervalSince1970: 1_800_000_000)) throws {
        let clock = TestClock(now: now)
        let container = try QuadroSchema.makeContainer(location: .inMemory)
        self.container = container
        self.clock = clock
        self.store = BoardStore(context: container.mainContext, clock: { clock.now })
    }
}

/// A mutable clock for tests.
final class TestClock: @unchecked Sendable {
    var now: Date
    init(now: Date) { self.now = now }
    func advance(days: Int) { now = now.addingTimeInterval(Double(days) * 86_400) }
}

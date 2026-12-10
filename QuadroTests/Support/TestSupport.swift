import Foundation
import SwiftData
@testable import Quadro

/// A store on an in-memory container, with a controllable clock. Keeps the container alive.
@MainActor
struct TestEnvironment {
    let container: ModelContainer
    let store: BoardStore
    let clock: TestClock

    /// A `ModelContext` does not keep its container alive, and tests often drop the environment
    /// after taking the board or editor. Keeping every container until the process ends avoids
    /// "model instance was destroyed" crashes.
    private static var retainedContainers: [ModelContainer] = []

    init(now: Date = Date(timeIntervalSince1970: 1_800_000_000)) throws {
        let clock = TestClock(now: now)
        let container = try QuadroSchema.makeContainer(location: .inMemory)
        Self.retainedContainers.append(container)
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

// MARK: - Image fixtures

import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Encodes a solid-color image of `type` (PNG, JPEG, HEIC or GIF) for tests; `nil` if the system cannot encode it.
func makeImageData(type: UTType, width: Int = 40, height: Int = 20) -> Data? {
    guard let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { return nil }
    context.setFillColor(red: 0.2, green: 0.5, blue: 0.8, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    guard let image = context.makeImage() else { return nil }
    let output = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return output as Data
}

import CoreGraphics
import Foundation
import ImageIO
import SwiftData
import Testing
import UniformTypeIdentifiers
@testable import Quadro

@MainActor
@Suite struct BackgroundImageServiceTests {
    private func makeService() -> BackgroundImageService {
        BackgroundImageService(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent("quadro-bg-\(UUID().uuidString)", isDirectory: true))
    }

    private func pixelSize(of url: URL) throws -> (width: Int, height: Int) {
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        return (properties[kCGImagePropertyPixelWidth] as? Int ?? 0, properties[kCGImagePropertyPixelHeight] as? Int ?? 0)
    }

    private func writeTemp(_ data: Data, name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
        try data.write(to: url)
        return url
    }

    // R26
    @Test(arguments: [UTType.png, .jpeg])
    func aChosenImageIsCopiedIntoTheLibraryAndTheOriginalIsUntouched(type: UTType) throws {
        let service = makeService()
        let data = try #require(makeImageData(type: type))
        let original = try writeTemp(data, name: "photo.\(type.preferredFilenameExtension ?? "img")")
        let fileName = try service.add(contentsOf: original)
        #expect(FileManager.default.fileExists(atPath: service.url(for: fileName).path))
        #expect(service.url(for: fileName) != original)
        #expect(try Data(contentsOf: original) == data)
    }

    @Test func heicIsAccepted() throws {
        guard let data = makeImageData(type: .heic) else { return }
        let service = makeService()
        let fileName = try service.add(data: data, originalName: "photo.heic")
        #expect(FileManager.default.fileExists(atPath: service.url(for: fileName).path))
    }

    // R26
    @Test func aLargeImageIsDownscaledToAtMost3840OnTheLongEdge() throws {
        let service = makeService()
        let data = try #require(makeImageData(type: .png, width: 5000, height: 100))
        let fileName = try service.add(data: data, originalName: "wide.png")
        let size = try pixelSize(of: service.url(for: fileName))
        #expect(size.width == 3840)
        #expect(size.height <= 100)
    }

    @Test func aSmallImageIsNotUpscaled() throws {
        let service = makeService()
        let data = try #require(makeImageData(type: .png, width: 40, height: 20))
        let fileName = try service.add(data: data, originalName: "small.png")
        let size = try pixelSize(of: service.url(for: fileName))
        #expect(size.width == 40 && size.height == 20)
    }

    // R27
    @Test func aGifIsRejectedNamingTheFile() throws {
        let service = makeService()
        let data = try #require(makeImageData(type: .gif))
        #expect {
            try service.add(data: data, originalName: "loop.gif")
        } throws: { error in
            error.localizedDescription.contains("loop.gif") && error.localizedDescription.contains("PNG, JPEG or HEIC")
        }
        #expect(service.storedFileNames().isEmpty)
    }

    @Test func aCorruptFileIsRejectedAndNothingIsStored() throws {
        let service = makeService()
        #expect {
            try service.add(data: Data("not an image".utf8), originalName: "broken.jpg")
        } throws: { error in error.localizedDescription.contains("broken.jpg") }
        #expect(service.storedFileNames().isEmpty)
    }

    @Test func aFileOver20MegabytesIsRejectedNamingTheFileAndSize() throws {
        let service = makeService()
        let big = Data(count: ImageStore.maxBytes + 1)
        #expect {
            try service.add(data: big, originalName: "huge.png")
        } throws: { error in
            error.localizedDescription.contains("huge.png") && error.localizedDescription.contains("20 MB")
        }
    }

    @Test func aMissingFileIsReportedNotIgnored() throws {
        let service = makeService()
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("nope-\(UUID().uuidString).png")
        #expect {
            try service.add(contentsOf: missing)
        } throws: { error in error.localizedDescription.contains(missing.lastPathComponent) }
    }

    // R25, R28
    @Test func theBoardKeepsItsImageUntilItIsRemovedWhichDeletesTheCopy() throws {
        let env = try TestEnvironment()
        let service = makeService()
        let board = try env.store.createBoard(name: "A")
        let first = try service.add(data: try #require(makeImageData(type: .png)), originalName: "a.png")
        try env.store.setBackgroundImage(board, fileName: first, service: service)
        #expect(try env.store.activeBoards().first?.backgroundImageFileName == first)
        // Replacing the image deletes the previous copy.
        let second = try service.add(data: try #require(makeImageData(type: .png)), originalName: "b.png")
        try env.store.setBackgroundImage(board, fileName: second, service: service)
        #expect(!FileManager.default.fileExists(atPath: service.url(for: first).path))
        try env.store.setBackgroundImage(board, fileName: nil, service: service)
        #expect(board.backgroundImageFileName == nil)
        #expect(service.storedFileNames().isEmpty)
    }

    @Test func removingTheImageOfABoardWithoutOneIsHarmless() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "A")
        try env.store.setBackgroundImage(board, fileName: nil, service: makeService())
        #expect(board.backgroundImageFileName == nil)
    }
}

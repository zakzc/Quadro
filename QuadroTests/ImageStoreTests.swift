import CoreGraphics
import Foundation
import Testing
import UniformTypeIdentifiers
@testable import Quadro

@Suite struct ImageStoreTests {
    private func makeStore() -> (ImageStore, URL) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("quadro-images-\(UUID().uuidString)", isDirectory: true)
        return (ImageStore(directory: directory), directory)
    }

    // R10
    @Test(arguments: [UTType.png, .jpeg, .heic, .gif])
    func acceptsSupportedFormats(type: UTType) throws {
        guard let data = makeImageData(type: type) else {
            Issue.record("This system cannot encode \(type.identifier); fixture unavailable")
            return
        }
        let (store, directory) = makeStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileName = try store.add(data: data, originalName: "photo")
        #expect(FileManager.default.fileExists(atPath: store.url(for: fileName).path))
        #expect(store.url(for: fileName).pathExtension == type.preferredFilenameExtension)
    }

    // R11
    @Test func rejectsUnsupportedFormatNamingTheFile() throws {
        let (store, directory) = makeStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tiff = makeImageData(type: .tiff) ?? Data("not an image".utf8)
        do {
            _ = try store.add(data: tiff, originalName: "scan.tiff")
            Issue.record("Expected a rejection")
        } catch let error as ImageStoreError {
            #expect(error.localizedDescription.contains("scan.tiff"))
            #expect(error.localizedDescription.contains("PNG"))
        }
        let stored = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        #expect(stored.isEmpty)
    }

    @Test func rejectsCorruptData() throws {
        let (store, directory) = makeStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(throws: ImageStoreError.self) {
            try store.add(data: Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x01]), originalName: "broken.png")
        }
    }

    @Test func rejectsFilesOverTwentyMegabytes() throws {
        let (store, directory) = makeStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let big = Data(count: ImageStore.maxBytes + 1)
        do {
            _ = try store.add(data: big, originalName: "huge.png")
            Issue.record("Expected a rejection")
        } catch let error as ImageStoreError {
            #expect(error.localizedDescription.contains("huge.png"))
            #expect(error.localizedDescription.contains("20 MB"))
        }
    }

    @Test func removeDeletesTheStoredFile() throws {
        let (store, directory) = makeStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let data = try #require(makeImageData(type: .png))
        let fileName = try store.add(data: data, originalName: nil)
        store.remove(fileName: fileName)
        #expect(!FileManager.default.fileExists(atPath: store.url(for: fileName).path))
    }

    @Test func thumbnailIsScaledDownKeepingAspectRatio() throws {
        let (store, directory) = makeStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let data = try #require(makeImageData(type: .png, width: 400, height: 200))
        let fileName = try store.add(data: data, originalName: nil)
        let thumbnail = try #require(store.thumbnail(fileName: fileName, maxPixelSize: 100))
        #expect(thumbnail.width == 100)
        #expect(thumbnail.height == 50)
    }
}

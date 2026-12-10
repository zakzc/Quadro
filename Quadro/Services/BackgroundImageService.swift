import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Why a background image could not be used; the board keeps its current background.
enum BackgroundImageError: LocalizedError {
    case unsupportedFormat(name: String)
    case image(ImageStoreError)

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let name):
            "\"\(name)\" is not a supported background. Use PNG, JPEG or HEIC."
        case .image(let error):
            error.errorDescription
        }
    }
}

/// Copies a chosen picture into the app container for use as a board background (spec R26, R27).
/// The original is read once and never referenced again.
struct BackgroundImageService {
    static let maxLongEdge = 3840
    static let supportedTypes: [UTType] = [.png, .jpeg, .heic]

    let directory: URL

    /// The service in the app's Application Support folder.
    static var standard: BackgroundImageService {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return BackgroundImageService(directory: base.appendingPathComponent("Quadro/Backgrounds", isDirectory: true))
    }

    /// Reads a file the user picked or dropped (it may need security-scoped access) and stores a copy.
    func add(contentsOf url: URL) throws -> String {
        let name = url.lastPathComponent
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > ImageStore.maxBytes {
            throw BackgroundImageError.image(.tooLarge(name: name, bytes: size))
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw BackgroundImageError.image(.unreadable(name: name))
        }
        return try add(data: data, originalName: name)
    }

    /// Validates `data`, downscales it so its long edge is at most `maxLongEdge`, and stores it.
    /// Returns the stored file name.
    func add(data: Data, originalName: String) throws -> String {
        let source: CGImageSource
        let type: UTType
        do {
            (source, type) = try ImageStore.validate(data: data, name: originalName, allowing: Self.supportedTypes)
        } catch ImageStoreError.unsupportedFormat(let name) {
            throw BackgroundImageError.unsupportedFormat(name: name)
        } catch let error as ImageStoreError {
            throw BackgroundImageError.image(error)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.maxLongEdge,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw BackgroundImageError.image(.unreadable(name: originalName))
        }
        let outputType: UTType = type.conforms(to: .png) ? .png : .jpeg
        let fileName = UUID().uuidString + "." + (outputType.preferredFilenameExtension ?? "img")
        let encoded = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(encoded, outputType.identifier as CFString, 1, nil) else {
            throw BackgroundImageError.image(.writeFailed(name: originalName, reason: "the image could not be encoded"))
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw BackgroundImageError.image(.writeFailed(name: originalName, reason: "the image could not be encoded"))
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try (encoded as Data).write(to: url(for: fileName), options: .atomic)
        } catch {
            throw BackgroundImageError.image(.writeFailed(name: originalName, reason: error.localizedDescription))
        }
        return fileName
    }

    /// Where a stored background lives.
    func url(for fileName: String) -> URL { directory.appendingPathComponent(fileName) }

    /// Deletes a stored background; a file that is already gone is not an error.
    func remove(fileName: String) {
        do {
            try FileManager.default.removeItem(at: url(for: fileName))
        } catch CocoaError.fileNoSuchFile {
            return
        } catch {
            NSLog("Quadro: could not delete background \(fileName): \(error.localizedDescription)")
        }
    }

    /// Names of the files currently stored.
    func storedFileNames() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    }
}

import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Why an image could not be added, naming the file and what to do.
enum ImageStoreError: LocalizedError {
    case tooLarge(name: String, bytes: Int)
    case unsupportedFormat(name: String)
    case unreadable(name: String)
    case writeFailed(name: String, reason: String)

    var errorDescription: String? {
        switch self {
        case .tooLarge(let name, let bytes):
            let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
            return "\"\(name)\" is too large (\(size)). Images can be at most 20 MB."
        case .unsupportedFormat(let name):
            return "\"\(name)\" is not a supported image. Use PNG, JPEG, HEIC or GIF."
        case .unreadable(let name):
            return "\"\(name)\" could not be read as an image; the file may be damaged."
        case .writeFailed(let name, let reason):
            return "Could not save \"\(name)\" in the Quadro library: \(reason)"
        }
    }
}

/// Keeps card images as files in the app container (never inside the database).
struct ImageStore {
    static let maxBytes = 20 * 1024 * 1024
    static let supportedTypes: [UTType] = [.png, .jpeg, .heic, .gif]

    let directory: URL

    /// The store in the app's Application Support folder.
    static var standard: ImageStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return ImageStore(directory: base.appendingPathComponent("Quadro/Images", isDirectory: true))
    }

    /// Validates `data` as a supported image and stores a copy; returns the stored file name.
    func add(data: Data, originalName: String?) throws -> String {
        let name = originalName ?? "image"
        let (_, type) = try Self.validate(data: data, name: name, allowing: Self.supportedTypes)
        let fileName = UUID().uuidString + "." + (type.preferredFilenameExtension ?? "img")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url(for: fileName), options: .atomic)
        } catch {
            throw ImageStoreError.writeFailed(name: name, reason: error.localizedDescription)
        }
        return fileName
    }

    /// Checks that `data` is small enough and decodes as one of `allowed`; returns its source and type.
    /// Shared with `BackgroundImageService`.
    static func validate(data: Data, name: String, allowing allowed: [UTType]) throws -> (CGImageSource, UTType) {
        guard data.count <= maxBytes else { throw ImageStoreError.tooLarge(name: name, bytes: data.count) }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let typeIdentifier = CGImageSourceGetType(source),
              let type = UTType(typeIdentifier as String),
              allowed.contains(where: { type.conforms(to: $0) })
        else { throw ImageStoreError.unsupportedFormat(name: name) }
        guard CGImageSourceCreateImageAtIndex(source, 0, nil) != nil else {
            throw ImageStoreError.unreadable(name: name)
        }
        return (source, type)
    }

    /// Reads a file the user picked or dropped (it may need security-scoped access) and adds it.
    func add(contentsOf url: URL) throws -> String {
        let name = url.lastPathComponent
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > Self.maxBytes {
            throw ImageStoreError.tooLarge(name: name, bytes: size)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ImageStoreError.unreadable(name: name)
        }
        return try add(data: data, originalName: name)
    }

    /// Where a stored image lives.
    func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    /// Deletes a stored image; a file that is already gone is not an error.
    func remove(fileName: String) {
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    /// A downscaled copy no larger than `maxPixelSize` on its long edge, or `nil` if unreadable.
    func thumbnail(fileName: String, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url(for: fileName) as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

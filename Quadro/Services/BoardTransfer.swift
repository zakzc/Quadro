import Foundation
import SwiftData

/// Why a board could not be exported or imported, naming the file and what to do.
struct BoardTransferError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// The JSON written to `board.json` (spec R43). `version` lets later versions change the format.
struct BoardFile: Codable, Equatable {
    static let currentVersion = 1

    struct Label: Codable, Equatable { var key: String; var name: String; var color: String }
    struct ChecklistLine: Codable, Equatable { var text: String; var isDone: Bool }
    struct CardEntry: Codable, Equatable {
        var text: String
        var notes: String
        var dueDate: Date?
        var isCover: Bool
        var color: String?
        var isArchived: Bool
        var image: String?
        var labels: [String]
        var checklist: [ChecklistLine]
    }
    struct ListEntry: Codable, Equatable {
        var title: String
        var kind: String
        var wipLimit: Int?
        var isCollapsed: Bool
        var isArchived: Bool
        var cards: [CardEntry]
    }

    var version: Int
    var name: String
    var mode: String
    var palette: String?
    var isDoneCollapsed: Bool
    var labels: [Label]
    var lists: [ListEntry]
}

/// Writes a board as a folder: `board.json` plus an `Images` folder with the card images.
struct BoardExporter {
    let imageStore: ImageStore

    func export(_ board: Board, to folder: URL) throws {
        let labelKeys = Dictionary(uniqueKeysWithValues: board.labels.map { ($0.id, $0.id.uuidString) })
        let lists = board.lists.sorted { $0.position < $1.position }.map { list in
            BoardFile.ListEntry(
                title: list.title, kind: list.kind.rawValue, wipLimit: list.wipLimit, isCollapsed: list.isCollapsed,
                isArchived: list.isArchived,
                cards: list.allCardsSorted.map { card in
                    BoardFile.CardEntry(
                        text: card.text, notes: card.notes, dueDate: card.dueDate, isCover: card.isCover,
                        color: card.colorName, isArchived: card.isArchived, image: card.imageFileName,
                        labels: card.labels.compactMap { labelKeys[$0.id] },
                        checklist: card.sortedChecklist.map { BoardFile.ChecklistLine(text: $0.text, isDone: $0.isDone) })
                })
        }
        let file = BoardFile(
            version: BoardFile.currentVersion, name: board.name, mode: board.mode.rawValue, palette: board.paletteRaw,
            isDoneCollapsed: board.isDoneCollapsed,
            labels: board.labels.map { BoardFile.Label(key: $0.id.uuidString, name: $0.name, color: $0.colorName) },
            lists: lists)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: folder.path) { try fileManager.removeItem(at: folder) }
            let imagesFolder = folder.appendingPathComponent("Images", isDirectory: true)
            try fileManager.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
            try encoder.encode(file).write(to: folder.appendingPathComponent("board.json"), options: .atomic)
            for name in Set(lists.flatMap(\.cards).compactMap(\.image)) {
                let source = imageStore.url(for: name)
                guard fileManager.fileExists(atPath: source.path) else { continue }
                try fileManager.copyItem(at: source, to: imagesFolder.appendingPathComponent(name))
            }
        } catch {
            throw BoardTransferError(message: "Could not export \"\(board.name)\" to \(folder.lastPathComponent): \(error.localizedDescription)")
        }
    }
}

/// Creates a new board from an exported folder. Nothing is created when the file is invalid.
@MainActor
struct BoardImporter {
    let store: BoardStore
    let imageStore: ImageStore

    struct Result {
        let board: Board
        /// Image names the file referred to that were missing or unusable; those cards were imported without them.
        let missingImages: [String]
    }

    func importBoard(from folder: URL) throws -> Result {
        let file = try readFile(in: folder)
        guard file.version == BoardFile.currentVersion else {
            throw BoardTransferError(message: "\(folder.lastPathComponent) was written by an unsupported version of Quadro (file version \(file.version); this app reads version \(BoardFile.currentVersion)). Nothing was imported.")
        }
        guard let mode = BoardMode(rawValue: file.mode) else {
            throw BoardTransferError(message: "board.json in \(folder.lastPathComponent) has an unknown board type \"\(file.mode)\". Nothing was imported.")
        }
        let board = try store.createBoard(name: file.name, mode: mode, listsFromMode: false)
        board.paletteRaw = file.palette.flatMap { Palette(rawValue: $0)?.rawValue }
        board.isDoneCollapsed = file.isDoneCollapsed
        var missing: [String] = []
        let labels = store.insertLabels(file.labels.map { ($0.key, $0.name, $0.color) }, into: board)
        for (index, entry) in file.lists.enumerated() {
            let list = BoardList(title: entry.title, position: index, kind: ListKind(rawValue: entry.kind) ?? .custom)
            list.wipLimit = entry.wipLimit.flatMap { $0 >= 1 ? $0 : nil }
            list.isCollapsed = entry.isCollapsed
            list.isArchived = entry.isArchived
            store.insert(list, into: board)
            for (cardIndex, card) in entry.cards.enumerated() {
                let imageName = importImage(card.image, folder: folder, missing: &missing)
                store.insert(card, imageFileName: imageName, position: cardIndex, into: list, labels: labels)
            }
        }
        try store.save(operation: "import the board \"\(file.name)\"")
        return Result(board: board, missingImages: missing)
    }

    private func readFile(in folder: URL) throws -> BoardFile {
        let url = folder.appendingPathComponent("board.json")
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw BoardTransferError(message: "Could not read board.json in \(folder.lastPathComponent): \(error.localizedDescription). Choose a folder exported by Quadro.")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(BoardFile.self, from: data)
        } catch {
            throw BoardTransferError(message: "board.json in \(folder.lastPathComponent) is not a valid Quadro board file (\(error.localizedDescription)). Nothing was imported.")
        }
    }

    /// Copies an exported image into the image store; returns its new name, or `nil` (recording it
    /// in `missing`) when it is absent, unsafe or not a valid image. Only plain file names are followed.
    private func importImage(_ name: String?, folder: URL, missing: inout [String]) -> String? {
        guard let name else { return nil }
        guard name == (name as NSString).lastPathComponent, !name.isEmpty, name != "..", name != "." else {
            missing.append(name)
            return nil
        }
        let source = folder.appendingPathComponent("Images", isDirectory: true).appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: source.path), let stored = try? imageStore.add(contentsOf: source) else {
            missing.append(name)
            return nil
        }
        return stored
    }
}

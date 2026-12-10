import Foundation
import SwiftData
import Testing
import UniformTypeIdentifiers
@testable import Quadro

@MainActor
@Suite struct BoardExportImportTests {
    private struct Fixture {
        let env: TestEnvironment
        let images: ImageStore
        let folder: URL
    }

    private func makeFixture() throws -> Fixture {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("quadro-xfer-\(UUID().uuidString)", isDirectory: true)
        return Fixture(
            env: try TestEnvironment(),
            images: ImageStore(directory: root.appendingPathComponent("images", isDirectory: true)),
            folder: root.appendingPathComponent("Export.quadro", isDirectory: true))
    }

    /// A board with labels, checklist, color, image, palette, limit and an archived card.
    private func makeRichBoard(_ f: Fixture) throws -> Board {
        let board = try f.env.store.createBoard(name: "Rich", mode: .freeLists)
        let editor = BoardEditor(board: board, context: f.env.container.mainContext)
        let first = try editor.addList(title: "First")
        let second = try editor.addList(title: "Second")
        try editor.apply(.setWipLimit(id: first.id, limit: 3))
        try editor.apply(.setPalette(.sepia))
        let labelID = UUID()
        try editor.apply(.addLabel(LabelSnapshot(id: labelID, name: "Bug", colorName: "red")))
        let image = try f.images.add(data: try #require(makeImageData(type: .png)), originalName: "p.png")
        let card = try editor.addCard(text: "Card", imageFileName: image, to: first)
        var details = CardDetails()
        details.notes = "notes"; details.colorName = "teal"; details.isCover = true; details.labelIDs = [labelID]
        details.dueDate = Date(timeIntervalSince1970: 1_800_000_000)
        details.checklist = [ChecklistEntry(text: "a", isDone: true), ChecklistEntry(text: "b")]
        try editor.apply(.setCardDetails(id: card.id, details))
        let hidden = try editor.addCard(text: "Hidden", to: second)
        try editor.apply(.archiveCard(id: hidden.id))
        return board
    }

    // R43
    @Test func exportingAndImportingRoundTripsEverything() throws {
        let f = try makeFixture()
        let board = try makeRichBoard(f)
        try BoardExporter(imageStore: f.images).export(board, to: f.folder)
        let result = try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        let copy = result.board
        #expect(result.missingImages.isEmpty)
        #expect(copy.id != board.id)
        #expect(copy.name == "Rich" && copy.mode == .freeLists && copy.palette == .sepia)
        #expect(copy.sortedLists.map(\.title) == ["First", "Second"])
        #expect(copy.sortedLists[0].wipLimit == 3)
        #expect(copy.labels.map(\.name) == ["Bug"])
        let card = try #require(copy.sortedLists[0].sortedCards.first)
        let original = try #require(board.sortedLists[0].sortedCards.first)
        var expected = BoardEditor.details(of: original)
        var actual = BoardEditor.details(of: card)
        expected.labelIDs = []; actual.labelIDs = []
        expected.checklist = expected.checklist.map { ChecklistEntry(id: .init(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID(), text: $0.text, isDone: $0.isDone) }
        actual.checklist = actual.checklist.map { ChecklistEntry(id: .init(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID(), text: $0.text, isDone: $0.isDone) }
        #expect(actual == expected)
        #expect(card.labels.map(\.name) == ["Bug"])
        let imageName = try #require(card.imageFileName)
        #expect(FileManager.default.fileExists(atPath: f.images.url(for: imageName).path))
        #expect(copy.sortedLists[1].cards.count == 1 && copy.sortedLists[1].cards[0].isArchived)
    }

    @Test func aTodoBoardRoundTripsWithItsTypeAndCollapsedDone() throws {
        let f = try makeFixture()
        let board = try f.env.store.createBoard(name: "T", mode: .todo)
        try f.env.store.setDoneCollapsed(board, true)
        try BoardExporter(imageStore: f.images).export(board, to: f.folder)
        let copy = try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder).board
        #expect(copy.mode == .todo && copy.isDoneCollapsed)
        #expect(copy.sortedLists.map(\.kind) == [.todo, .doing, .done])
    }

    @Test func importingNeverTouchesTheOriginalBoard() throws {
        let f = try makeFixture()
        let board = try makeRichBoard(f)
        try BoardExporter(imageStore: f.images).export(board, to: f.folder)
        _ = try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        #expect(try f.env.store.activeBoards().count == 2)
        #expect(board.sortedLists[0].cardCount == 1)
    }

    // R44
    @Test func aFileThatIsNotQuadroJSONCreatesNothing() throws {
        let f = try makeFixture()
        try FileManager.default.createDirectory(at: f.folder, withIntermediateDirectories: true)
        try Data("{ not json".utf8).write(to: f.folder.appendingPathComponent("board.json"))
        #expect {
            try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        } throws: { error in error.localizedDescription.contains("board.json") }
        #expect(try f.env.store.activeBoards().isEmpty)
    }

    @Test func aMissingBoardFileIsReported() throws {
        let f = try makeFixture()
        try FileManager.default.createDirectory(at: f.folder, withIntermediateDirectories: true)
        #expect(throws: BoardTransferError.self) {
            try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        }
        #expect(try f.env.store.activeBoards().isEmpty)
    }

    @Test func anUnsupportedVersionCreatesNothingAndSaysWhichVersion() throws {
        let f = try makeFixture()
        let board = try makeRichBoard(f)
        try BoardExporter(imageStore: f.images).export(board, to: f.folder)
        let url = f.folder.appendingPathComponent("board.json")
        var text = try String(contentsOf: url, encoding: .utf8)
        text = text.replacingOccurrences(of: "\"version\" : 1", with: "\"version\" : 99")
        try text.write(to: url, atomically: true, encoding: .utf8)
        let before = try f.env.store.activeBoards().count
        #expect {
            try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        } throws: { error in error.localizedDescription.contains("99") }
        #expect(try f.env.store.activeBoards().count == before)
    }

    @Test func missingImagesAreReportedAndTheRestIsImported() throws {
        let f = try makeFixture()
        let board = try makeRichBoard(f)
        try BoardExporter(imageStore: f.images).export(board, to: f.folder)
        let imagesFolder = f.folder.appendingPathComponent("Images", isDirectory: true)
        for file in try FileManager.default.contentsOfDirectory(atPath: imagesFolder.path) {
            try FileManager.default.removeItem(at: imagesFolder.appendingPathComponent(file))
        }
        let result = try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        #expect(result.missingImages.count == 1)
        #expect(result.board.sortedLists[0].sortedCards.first?.imageFileName == nil)
        #expect(result.board.sortedLists[0].sortedCards.first?.text == "Card")
    }

    @Test func imageNamesWithPathPartsAreNeverFollowed() throws {
        let f = try makeFixture()
        let board = try makeRichBoard(f)
        try BoardExporter(imageStore: f.images).export(board, to: f.folder)
        let url = f.folder.appendingPathComponent("board.json")
        var text = try String(contentsOf: url, encoding: .utf8)
        let name = try #require(board.sortedLists[0].sortedCards.first?.imageFileName)
        text = text.replacingOccurrences(of: name, with: "../../etc/hosts")
        try text.write(to: url, atomically: true, encoding: .utf8)
        let result = try BoardImporter(store: f.env.store, imageStore: f.images).importBoard(from: f.folder)
        #expect(result.missingImages == ["../../etc/hosts"])
        #expect(result.board.sortedLists[0].sortedCards.first?.imageFileName == nil)
    }
}

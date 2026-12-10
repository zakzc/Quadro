import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct PersistenceTests {
    private func temporaryStoreURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("quadro-test-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("Quadro.store")
    }

    // R4
    @Test func boardsListsAndCardsSurviveReopeningTheStore() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var boardID: UUID
        do {
            let container = try QuadroSchema.makeContainer(location: .file(url))
            let store = BoardStore(context: container.mainContext)
            let board = try store.createBoard(name: "Persisted")
            let list = BoardList(title: "Doing", position: 0)
            list.board = board
            container.mainContext.insert(list)
            let card = Card(text: "Card", position: 0)
            card.list = list
            container.mainContext.insert(card)
            try store.save()
            boardID = board.id
        }
        let reopened = try QuadroSchema.makeContainer(location: .file(url))
        let store = BoardStore(context: reopened.mainContext)
        let boards = try store.activeBoards()
        #expect(boards.map(\.id) == [boardID])
        #expect(boards[0].sortedLists.map(\.title) == ["Doing"])
        #expect(boards[0].sortedLists[0].sortedCards.map(\.text) == ["Card"])
    }

    @Test func everyStoreOperationSavesImmediately() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let container = try QuadroSchema.makeContainer(location: .file(url))
        let store = BoardStore(context: container.mainContext)
        _ = try store.createBoard(name: "Saved without explicit save")
        let other = ModelContext(try QuadroSchema.makeContainer(location: .file(url)))
        #expect(try other.fetch(FetchDescriptor<Board>()).count == 1)
    }

    // R5
    @Test func unreadableStoreFileIsReportedWithItsPath() throws {
        let url = temporaryStoreURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try Data("this is not a database".utf8).write(to: url)
        let result = QuadroSchema.openContainer(location: .file(url))
        guard case .failure(let failure) = result else {
            Issue.record("Expected a failure for a damaged store file")
            return
        }
        #expect(failure.message.contains(url.lastPathComponent))
    }

    @Test func damagedRecordIsReportedByNameAndOtherBoardsStayUsable() throws {
        let env = try TestEnvironment()
        let good = try env.store.createBoard(name: "Good")
        let damaged = try env.store.createBoard(name: "Damaged")
        damaged.modeRaw = "garbage"
        let boards = try env.store.activeBoards()
        #expect(boards.count == 2)
        #expect(boards.first { $0.id == damaged.id }?.mode == .freeLists)
        #expect(env.store.problems.contains { $0.contains("Damaged") })
        #expect(!env.store.problems.contains { $0.contains("Good") })
        #expect(good.mode == .freeLists)
    }
}

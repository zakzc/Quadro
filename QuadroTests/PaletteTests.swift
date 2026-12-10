import Foundation
import SwiftData
import Testing
@testable import Quadro

@MainActor
@Suite struct PaletteTests {
    // R23: background and ink equal Disegno's CanvasBackground.
    @Test func backgroundAndInkMatchDisegno() {
        #expect(Palette.dark.backgroundHex == 0x1E1E1E && Palette.dark.inkHex == 0xBDBDBD)
        #expect(Palette.light.backgroundHex == 0xF5F5F5 && Palette.light.inkHex == 0x4A4A4A)
        #expect(Palette.solarized.backgroundHex == 0x002B36 && Palette.solarized.inkHex == 0x859900)
        #expect(Palette.sepia.backgroundHex == 0xD8C3A0 && Palette.sepia.inkHex == 0x9C2F2F)
    }

    // R23
    @Test(arguments: Palette.allCases)
    func cardTextHasAtLeast4Point5ToOneOnItsCard(palette: Palette) {
        #expect(Palette.contrast(palette.cardTextHex, palette.cardHex) >= 4.5)
    }

    @Test(arguments: Palette.allCases)
    func listTitlesHaveAtLeast4Point5ToOneOnTheListSurface(palette: Palette) {
        #expect(Palette.contrast(palette.cardTextHex, palette.listHex) >= 4.5)
    }

    @Test(arguments: Palette.allCases)
    func inkHasAtLeast3ToOneOnTheBackground(palette: Palette) {
        #expect(Palette.contrast(palette.inkHex, palette.backgroundHex) >= 3)
    }

    @Test(arguments: Palette.allCases)
    func cardsAreDistinctFromTheListSurface(palette: Palette) {
        #expect(palette.cardHex != palette.listHex)
    }

    @Test func darkAndSolarizedAreDarkPalettes() {
        #expect(Palette.dark.isDark && Palette.solarized.isDark)
        #expect(!Palette.light.isDark && !Palette.sepia.isDark)
    }

    // R24
    @Test func withoutAChoiceTheBoardFollowsTheMacAppearance() {
        #expect(Palette.resolved(nil, systemIsDark: true) == .dark)
        #expect(Palette.resolved(nil, systemIsDark: false) == .light)
        #expect(Palette.resolved(.sepia, systemIsDark: true) == .sepia)
    }

    @Test func aNewBoardHasNoPalette() throws {
        let env = try TestEnvironment()
        #expect(try env.store.createBoard(name: "B").palette == nil)
    }

    // R23, R30
    @Test func thePaletteChoiceIsPerBoardAndUndoable() throws {
        let env = try TestEnvironment()
        let first = try env.store.createBoard(name: "A")
        let second = try env.store.createBoard(name: "B")
        let editor = BoardEditor(board: first, context: env.container.mainContext)
        let inverse = try editor.apply(.setPalette(.sepia))
        #expect(first.palette == .sepia)
        #expect(second.palette == nil)
        try editor.apply(inverse)
        #expect(first.palette == nil)
    }

    @Test func thePaletteSurvivesARefetchAndAnUnknownStoredValueReadsAsNone() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "A")
        try BoardEditor(board: board, context: env.container.mainContext).apply(.setPalette(.solarized))
        #expect(try env.store.activeBoards().first?.palette == .solarized)
        board.paletteRaw = "neon"
        #expect(board.palette == nil)
    }

    @Test func todoBoardsCanChangePalette() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "T", mode: .todo)
        try BoardEditor(board: board, context: env.container.mainContext).apply(.setPalette(.light))
        #expect(board.palette == .light)
    }

    @Test func duplicatingABoardKeepsItsPalette() throws {
        let env = try TestEnvironment()
        let board = try env.store.createBoard(name: "A")
        try BoardEditor(board: board, context: env.container.mainContext).apply(.setPalette(.sepia))
        #expect(try env.store.duplicate(board).palette == .sepia)
    }
}

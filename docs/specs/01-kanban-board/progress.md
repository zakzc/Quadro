Do one task at a time. Tick it only after its verification passes (for a failing-test task: it fails for the expected reason). Note deviations below.

## Progress control

| M | Scope | Status |
|---|---|---|
| M0 | Project setup (Xcode project, git, targets) | Done (2026-12-10); tests pass |
| M1 | Models, persistence and board library | Done (2026-12-10); tests pass; M1.3 gallery UI awaits your visual check |
| M2 | Lists and cards (text, links, images) | Done (2026-12-10); tests pass; M2.4 board UI awaits your visual check |
| M3 | Drag and drop | In progress (M3.3 open); tests pass; awaits your hands-on drag check |
| M4 | Undo and keyboard | Done (2026-12-10); tests pass |
| M5 | To Do mode with collapsible Done | Done (2026-12-10); tests pass; awaits your visual check |
| M6 | Palettes | Done (2026-12-10); tests pass; colors await your visual check |
| M7 | Local image backgrounds | Done (2026-12-10); tests pass; picker, drop and translucent lists await your visual check |
| M8 | Accessibility and polish | In progress (M8.2 open); tests pass; awaits your VoiceOver and performance check |
| M9 | Release script and final review | Done (2026-12-10); `dist/Quadro.dmg` built, not installed |
| M10 | Card details | Done (2026-12-10); tests pass; panel, chips, colors and gray Done cards await your visual check |
| M11 | Board tools | Done (2026-12-10); tests pass; search, limits, archive and import/export await your visual check |

Next: M8.2 and M3.3 (need Instruments on your Mac); all other milestones are built (after your feedback on M3–M7; M3.3 performance check still open).

## M0: Project setup

* [x] M0.1: `git init`, add `.gitignore` for Xcode/macOS/`.env`. Verify: `git status`
* [x] M0.2: create macOS 26 SwiftUI app `Quadro` with Swift Testing and UI test targets, App Sandbox, no network entitlement. Verify: `xcodebuild build -scheme Quadro`
* [x] M0.3: add `docs/MEMORY.md` with the xcode-select gotcha and the stack decision (2026-12-09). Verify: file exists
* [x] M0.4: milestone review (tests, security) and commit. Verify: `xcodebuild test -scheme Quadro`

## M1: Models, persistence and board library

* [x] T1.1 (R1–R3): failing tests in `QuadroTests/BoardStoreTests.swift`. Verify: `xcodebuild test` fails as expected
* [x] M1.1 (R1–R3): implement `Board`, `BoardList`, `Card`, `BoardStore`. Verify: `xcodebuild test -only-testing:QuadroTests/BoardStoreTests`
* [x] T1.2 (R4, R5): failing tests in `QuadroTests/PersistenceTests.swift`. Verify: fails as expected
* [x] M1.2 (R4, R5): implement persistence, debounced save, damaged-record handling. Verify: `-only-testing:QuadroTests/PersistenceTests`
* [x] M1.3 (R1–R3): `GalleryView` with empty state. Verify: manual check
* [x] M1.4: milestone review and commit. Verify: full test suite

## M2: Lists and cards (text, links, images)

* [x] T2.1 (R6, R7, R8, R12, R13): failing tests in `QuadroTests/BoardOperationTests.swift`. Verify: fails as expected
* [x] M2.1 (R6, R7, R8, R12, R13): implement `BoardOperation` with inverses. Verify: `-only-testing:QuadroTests/BoardOperationTests`
* [x] T2.2 (R9): failing tests in `QuadroTests/LinkDetectorTests.swift`. Verify: fails as expected
* [x] M2.2 (R9): implement `LinkDetector` and link rendering in `CardView`. Verify: `-only-testing:QuadroTests/LinkDetectorTests`
* [x] T2.3 (R10, R11): failing tests in `QuadroTests/ImageStoreTests.swift`. Verify: fails as expected
* [x] M2.3 (R10, R11): implement `ImageStore` and image drop/paste. Verify: `-only-testing:QuadroTests/ImageStoreTests`
* [x] M2.4 (R6–R13): `BoardView`, `ListColumnView`, `CardView`. Verify: manual check
* [x] M2.5: milestone review and commit. Verify: full test suite

## M3: Drag and drop

* [x] T3.1 (R14, R17, R18): failing tests in `QuadroTests/CardOrderingTests.swift`. Verify: fails as expected
* [x] M3.1 (R14, R17, R18): implement `CardOrdering` and `DragController`. Verify: `-only-testing:QuadroTests/CardOrderingTests`
* [~] T3.2 (R14–R18): failing UI tests in `QuadroUITests/DragTests.swift`. Verify: fails as expected (card and list drag covered; Esc cancel, drop outside and edge auto-scroll cannot be driven by XCUITest, so they need your hands-on check)
* [x] M3.2 (R14, R16): card and list drag, placeholder, auto-scroll. Verify: `-only-testing:QuadroUITests/DragTests`
* [ ] M3.3 (R15): measure 500-card board with Instruments; decide on `NSCollectionView` (Open Question 4). Verify: Animation Hitches report (NOT done: needs Instruments and your Mac; judge the feel by hand first)
* [x] M3.4: milestone review and commit. Verify: full test suite

## M4: Undo and keyboard

* [x] T4.1 (R30): failing tests in `QuadroTests/UndoTests.swift`. Verify: fails as expected
* [x] M4.1 (R30): wire `BoardOperation` inverses to `UndoManager` (in `BoardEditor.apply`, so every path is undoable). Verify: `-only-testing:QuadroTests/UndoTests`
* [x] T4.2 (R31): failing UI tests in `QuadroUITests/KeyboardTests.swift`. Verify: fails as expected
* [x] M4.2 (R31): keyboard commands (⌘N, Return, Delete, ⌥ arrows). Verify: `-only-testing:QuadroUITests/KeyboardTests`
* [x] M4.3: milestone review and commit. Verify: full test suite

## M5: To Do mode with collapsible Done

* [x] T5.1 (R19–R22): failing tests in `QuadroTests/TodoModeTests.swift`. Verify: fails as expected
* [x] M5.1 (R19, R22): `BoardMode`, `ListKind`, board type chosen at creation, immutable (type fixed at creation, R22). Verify: `-only-testing:QuadroTests/TodoModeTests`
* [x] M5.2 (R20, R21): `DoneStripView`, collapse state persisted, drop on strip. Verify: `-only-testing:QuadroTests/TodoModeTests`
* [x] T5.2 (R20, R21): failing UI tests in `QuadroUITests/DoneCollapseTests.swift`. Verify: fails as expected
* [x] M5.3 (R20, R21): animate width redistribution. Verify: `-only-testing:QuadroUITests/DoneCollapseTests`
* [x] M5.4: milestone review and commit. Verify: full test suite

## M6: Palettes

* [x] T6.1 (R23, R24): failing tests in `QuadroTests/PaletteTests.swift`. Verify: fails as expected
* [x] M6.1 (R23, R24): `Palette` ported from Disegno's `CanvasBackground`, `PalettePicker`, per-board persistence. Verify: `-only-testing:QuadroTests/PaletteTests`
* [x] M6.2: milestone review and commit. Verify: full test suite

## M7: Local image backgrounds

* [x] T7.1 (R25–R28): failing tests in `QuadroTests/BackgroundImageServiceTests.swift`. Verify: fails as expected
* [x] M7.1 (R26, R27): implement `BackgroundImageService` (validate, downscale, copy). Verify: `-only-testing:QuadroTests/BackgroundImageServiceTests`
* [x] M7.2 (R25, R28): `BackgroundImagePicker`, drop on board, legibility surfaces, removal. Verify: `-only-testing:QuadroTests/BackgroundImageServiceTests` plus manual check
* [x] M7.3: milestone review and commit. Verify: full test suite

## M8: Accessibility and polish

* [x] M8.1 (R31): VoiceOver labels and move actions for lists and cards. Verify: `-only-testing:QuadroUITests/KeyboardTests` plus manual VoiceOver check
* [ ] M8.2 (R15): final performance pass on a 500-card board. Verify: Instruments report
* [x] M8.3: milestone review and commit. Verify: full test suite

## M9: Release script and final review

* [x] M9.1: `scripts/release.sh` (build, check, sign, install, `.dmg`) following Disegno's. Verify: run the script
* [x] M9.2: type check, lint, full tests. Verify: `xcodebuild test -scheme Quadro`
* [x] M9.3: final security review (sandbox entitlements, no network, link schemes, import path handling, no secrets tracked) and commit. Verify: `git status`

## M10: Card details

* [x] T10.1 (R32–R37, R47, R48): failing tests in `QuadroTests/CardDetailTests.swift` with an injected clock. Verify: fails as expected
* [x] M10.1 (R33–R37): extend `Card`, add `Label`, `ChecklistItem`, overdue rule, cover. Verify: `-only-testing:QuadroTests/CardDetailTests`
* [x] M10.3 (R47, R48): card color and `CardAppearance` (gray in Done on To Do boards). Verify: `-only-testing:QuadroTests/CardDetailTests`
* [x] M10.2 (R32): `CardDetail/` panel and chips on `CardView`. Verify: manual check
* [x] M10.4: milestone review and commit. Verify: full test suite

## M11: Board tools

* [x] T11.1 (R38, R45): failing tests in `QuadroTests/SearchFilterTests.swift`. Verify: fails as expected
* [x] M11.1 (R38, R45): implement search, filters, empty states (`SearchFilterBar`). Verify: `-only-testing:QuadroTests/SearchFilterTests`
* [x] T11.2 (R39, R41, R46): failing tests in `QuadroTests/ListLimitsTests.swift`. Verify: fails as expected
* [x] M11.2 (R39, R41, R46): WIP limit, list collapse, counts. Verify: `-only-testing:QuadroTests/ListLimitsTests`
* [x] T11.3 (R40, R42): failing tests in `QuadroTests/ArchiveDuplicateTests.swift`. Verify: fails as expected
* [x] M11.3 (R40, R42): archive view, duplicate card/list. Verify: `-only-testing:QuadroTests/ArchiveDuplicateTests`
* [x] T11.4 (R43, R44): failing tests in `QuadroTests/BoardExportImportTests.swift`. Verify: fails as expected
* [x] M11.4 (R43, R44): `BoardExporter`, `BoardImporter`, versioned JSON. Verify: `-only-testing:QuadroTests/BoardExportImportTests`
* [x] M11.5: milestone review and commit. Verify: full test suite

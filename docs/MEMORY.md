# Quadro — Memory

## Specifics
- Xcode project uses Xcode 27's text format (`Quadro.xcodeproj/project.xcproj`), copied from Disegno; whole folders are listed, so new files are picked up automatically.
- Run Xcode tools with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (xcode-select points to the Command Line Tools). `scripts/release.sh` builds, signs ad hoc, installs to `/Applications` and writes `dist/Quadro.dmg` (`--no-install` skips the install).
- Backgrounds live in `Application Support/Quadro/Backgrounds`, re-encoded (PNG stays PNG, JPEG/HEIC become JPEG) and downscaled to 3840 px.
- Board export is a folder (`Name.quadro/board.json` + `Images/`); the importer follows only plain image file names and re-adds images through `ImageStore`.
- "Due this week" means from now to seven days ahead, not the calendar week.

## Decisions
- 2026-12-09: native Swift/SwiftUI/SwiftData on macOS 26 instead of Tauri; same stack as Sereia and Disegno.
- 2026-12-09: no network access at all; background images come from local files, not Unsplash.
- 2026-12-09: board type (Kanban or To Do) is fixed at creation.
- 2026-12-10: undo lives in `BoardEditor.apply` (each inverse goes to the window's `UndoManager`, target = the `Board`), so every UI path is undoable.
- 2026-12-10: To Do boards reject list operations in `BoardEditor` (`fixedLists`), not only in the UI.
- 2026-12-10: archived cards and lists stay in the store; `sortedCards`/`sortedLists` hide them, and `archiveCard`/`restoreCard` keep indexes exact for undo.
- 2026-12-10: card color is a 28% tint of the palette card surface; `CardDetailTests` checks 4.5:1 contrast for every palette and color. Card details change through one `setCardDetails` operation (full replace, exact inverse).
- 2026-12-10: while a search or filter is active, card dragging is off (visible indexes would not match real ones).
- 2026-12-10 (user feedback): cards are larger (14 pt text and padding, 300 pt columns); lists of dark palettes are 75% opaque over a picture (88% for light ones); a card dropped anywhere over a list goes into it.

## Lessons learned
- 2026-12-10: SwiftData `ModelContext.rollback()` invalidates live model objects (crash "instance was destroyed"); operations validate before mutating instead.
- 2026-12-10: a `ModelContext` does not keep its `ModelContainer` alive; tests keep containers in `TestEnvironment.retainedContainers`.
- 2026-12-10: `UndoManager` tests need `groupsByEvent = false` and an explicit undo group per step; registering outside a group crashes.
- 2026-12-10: `onKeyPress` on an ancestor also sees Return/Delete typed in a child TextField, so board-level key handling stole Return from the card composer. Card commands live on the focused `CardView` and ignore keys while editing.
- 2026-12-10: a SwiftUI `onDrop` on an ancestor of a `ScrollView` does not receive drops over it. Lists lay an invisible drop target over the whole column while a card is dragged, and convert the pointer to card-area coordinates (minus scroll offset).
- 2026-12-10: XCUITest drags need `click(forDuration:thenDragTo:)` (not `press`); its synthetic events do not set `NSEvent.pressedMouseButtons`, so `-QuadroUITesting` turns the drag mouse-watcher off. `typeText` drops characters right after a focus change (wait ~0.7 s) and `\n` does not submit a field; use `typeKey(.return, …)`. A card with `accessibilityElement(.combine)` hides its chips from XCUI, so chip info is in the card's accessibility value.

## Gotchas
- Card image files are not deleted when a card or image is removed (undo may restore them); orphan cleanup is not built yet.
- Drag end is not reported by SwiftUI for drops outside a target; `DragController` polls the mouse button to clean up (spec R17, R18).
- Picking a palette deletes the background picture, so undoing the palette change restores the palette only, not the picture.
- Deleting a list that holds archived cards loses them on undo (the list snapshot has only visible cards).
- `xcodebuild` fails with the default xcode-select; see Specifics.

## Paths to avoid
- Tauri + React/TS: rejected, drag fluidity and code reuse favour native.
- `ModelContext.rollback()` for rejected operations: see Lessons learned.

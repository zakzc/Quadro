# Quadro — Memory

## Specifics
- Xcode project uses Xcode 27's text format (`Quadro.xcodeproj/project.xcproj`), copied from Disegno; whole folders are listed, so new files are picked up automatically.
- Run Xcode tools with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (xcode-select points to the Command Line Tools).

## Decisions
- 2026-12-09: native Swift/SwiftUI/SwiftData on macOS 26 instead of Tauri; same stack as Sereia and Disegno.
- 2026-12-09: no network access at all; background images come from local files, not Unsplash.
- 2026-12-09: board type (Kanban or To Do) is fixed at creation.

## Lessons learned
- 2026-12-10: SwiftData `ModelContext.rollback()` invalidates live model objects (crash "instance was destroyed"); operations validate before mutating instead.
- 2026-12-10: a `ModelContext` does not keep its `ModelContainer` alive; tests keep containers in `TestEnvironment.retainedContainers`.
- 2026-12-10: XCUITest drags on macOS need `click(forDuration:thenDragTo:)` (not `press`); its synthetic events do not set `NSEvent.pressedMouseButtons`, so `-QuadroUITesting` turns the drag mouse-watcher off.

## Gotchas
- Card image files are not deleted when a card or image is removed (undo may restore them); orphan cleanup is not built yet.
- Drag end is not reported by SwiftUI for drops outside a target; `DragController` polls the mouse button to clean up (spec R17, R18).
- `xcodebuild` fails with the default xcode-select; see Specifics.

## Paths to avoid
- Tauri + React/TS: rejected, drag fluidity and code reuse favour native.

- (2026-12-10) `onKeyPress` on an ancestor also sees Return/Delete typed in a child TextField, so board-level key handling stole Return from the card composer. Card commands live on the focused `CardView` and ignore keys while editing.
- (2026-12-10) Undo lives in `BoardEditor.apply` (it registers each inverse with the window's `UndoManager`, target = the `Board`). Tests need `groupsByEvent = false` and an explicit undo group per step; registering outside a group crashes.
- (2026-12-10) XCUITest: `typeText` drops characters right after a focus change (wait ~0.7 s) and `\n` does not submit a field; use `typeKey(.return, …)`.
- (2026-12-10) Backgrounds live in `Application Support/Quadro/Backgrounds`, re-encoded (PNG stays PNG, JPEG/HEIC become JPEG) and downscaled to 3840 px. Palette pick deletes the picture, so undoing a palette change restores the palette only, not the picture.
- (2026-12-10) To Do boards reject list operations in `BoardEditor` (`fixedLists`), not only in the UI.
- (2026-12-10) Archived cards and lists stay in the store but `sortedCards`/`sortedLists` hide them; `archiveCard`/`restoreCard` keep indexes exact for undo. Deleting a list while it holds archived cards loses them on undo.
- (2026-12-10) Card color is a 28% tint of the palette card surface; `CardDetailTests` checks 4.5:1 contrast for every palette and color. Card details use one `setCardDetails` operation (full replace, exact inverse).
- (2026-12-10) A SwiftUI card with `accessibilityElement(.combine)` hides its chips from XCUI; chip info is in the card's accessibility value instead.
- (2026-12-10) Board export is a folder (`Name.quadro/board.json` + `Images/`); the importer follows only plain image file names and re-adds images through `ImageStore`. While a search or filter is active, card dragging is off (visible indexes would not match real ones).
- (2026-12-10) "Due this week" means from now to seven days ahead, not the calendar week.
- (2026-12-10) A SwiftUI `onDrop` on an ancestor of a `ScrollView` does not receive drops over the scroll view. Lists therefore lay an invisible drop target over the whole column while a card is dragged, and convert the pointer to card-area coordinates (minus scroll offset).

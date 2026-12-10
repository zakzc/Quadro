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

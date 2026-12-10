# Quadro — Memory

## Specifics
- Xcode project uses Xcode 27's text format (`Quadro.xcodeproj/project.xcproj`), copied from Disegno; whole folders are listed, so new files are picked up automatically.
- Run Xcode tools with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (xcode-select points to the Command Line Tools).

## Decisions
- 2026-12-09: native Swift/SwiftUI/SwiftData on macOS 26 instead of Tauri; same stack as Sereia and Disegno.
- 2026-12-09: no network access at all; background images come from local files, not Unsplash.
- 2026-12-09: board type (Kanban or To Do) is fixed at creation.

## Lessons learned

## Gotchas
- `xcodebuild` fails with the default xcode-select; see Specifics.

## Paths to avoid
- Tauri + React/TS: rejected, drag fluidity and code reuse favour native.

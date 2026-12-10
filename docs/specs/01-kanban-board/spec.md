# Spec: Quadro — Native Kanban Board for macOS

Status: Approved
Last updated: 2026-12-10
Milestones: M0–M11

Change log: 2026-12-10 (2) — Added R49 (drop anywhere on a list) and R50 (no card drags while a search or filter is active); R25 states the list opacity (75% dark/solarized, 88% light/sepia); R38 states that "due this week" means the next 7 days. 2026-12-10 — Implementation section updated to the code as built (M0–M11); inferences settled. 2026-12-09 (2) — Open Questions 5–6 answered: all extras kept; no completion mark (R34 simplified). Added card color (R47) and gray Done cards on To Do boards (R48). 2026-12-09 — Open Questions 1–4 answered. Unsplash API dropped in favor of local image files (R25–R28 rewritten, R29 Removed, M7 renamed). To Do mode only on new boards, modes kept separate (R22 rewritten). Added card details and board tools (R32–R48, M10–M11).

## Summary

- **Goal:** Quadro is a native macOS Kanban board like Trello: draggable cards (text, links, images) in lists, with a Todo / Doing / Done mode where Done collapses. Boards are customizable with the Sereia/Disegno palettes (dark, light, sepia, solarized) and a local image file as background.
- **Scope:** Boards library; lists ("sections") and cards; drag and drop with smooth animation; To Do mode with collapsible Done; palettes; local-image backgrounds; card details (description, labels, due date, checklist, cover); search and filter; WIP limits; archive; list collapse; JSON export/import; local persistence; undo/redo; keyboard use; fully offline.
- **Non-goals:** Accounts, sync, iCloud, sharing or collaboration; network access of any kind (including Unsplash); comments, activity log, assignees, reminders/notifications; attachments other than images; iOS/Windows/web; App Store distribution; Claude/MCP bridge; import from Trello.

### Stack decision

Native macOS 26, Swift 6, SwiftUI (AppKit where needed), SwiftData, Swift Testing, App Sandbox. Same baseline as Sereia and Disegno (reuse of `CanvasBackground`, settings and library patterns, Liquid Glass available). Rejected: Tauri + React/TS (web drag-and-drop libraries and a JS bridge make fluid, native-feeling drag and Mac integration harder; no code reuse from the two sibling apps).

Reference code (sibling projects, read-only): `Disegno/Disegno/Models/CanvasBackground.swift` (palettes and contrast), `Disegno/Disegno/Services/AppSettings.swift` (validated `UserDefaults`), `Disegno/Disegno/Services/DiagramStore.swift` (library CRUD, Recently Deleted).

## Requirements

### Boards

- R1: WHEN the user creates a board, the app SHALL add it to the library with a name (default "Untitled board") and open it.
- R2: WHEN the user renames, favorites, duplicates or deletes a board, the app SHALL apply the change in the library; deleted boards SHALL go to Recently Deleted and be restorable for 30 days.
- R3: WHILE the library has no boards, the gallery SHALL show an empty state with a "New board" action.
- R4: WHEN the app relaunches, the app SHALL restore all boards, lists, cards and settings exactly as left (no more than 1 s of edits lost after a forced quit).
- R5: IF the store cannot be opened or a record is damaged, THEN the app SHALL show an error naming the board or file and keep the other boards usable, without crashing.

### Lists (sections) and cards

- R6: WHEN the user adds a list, the board SHALL show a new list at the end with its title in edit mode.
- R7: WHEN the user renames, reorders (by drag), or deletes a list, the board SHALL update; deleting a non-empty list SHALL ask for confirmation and be undoable.
- R8: WHEN the user adds a card to a list, the list SHALL append it and focus its editor.
- R9: A card SHALL hold plain text, and MAY contain links and one image. WHEN the card text contains an http(s) URL, the card SHALL render it as a clickable link that opens in the default browser.
- R10: WHEN the user pastes or drops an image file (PNG, JPEG, HEIC, GIF) onto a card, the card SHALL show it scaled to the card width, preserving aspect ratio.
- R11: IF a dropped or pasted file is not a supported image or exceeds 20 MB, THEN the app SHALL reject it with a message stating the reason and leave the card unchanged.
- R12: IF a card is saved with empty text and no image, THEN the app SHALL discard it.
- R13: WHEN the user edits or deletes a card, the app SHALL apply it; delete SHALL be undoable.

### Drag and drop

- R14: WHEN the user drags a card, the app SHALL move it within or across lists, show an insertion placeholder at the drop position, and persist the new order on drop.
- R15: WHILE a card or list is dragged, the other items SHALL animate to make room and the drag SHALL sustain 60 fps with 500 cards on a board (manual check with Instruments plus a unit test of the order logic).
- R16: WHEN the pointer nears a horizontal or vertical edge of the board while dragging, the board SHALL auto-scroll toward that edge.
- R17: IF a drop lands outside any list, THEN the card SHALL return to its original position with an animation.
- R18: WHEN the user presses Esc during a drag, the app SHALL cancel it and restore the original order.
- R49: WHEN a card is dragged over any part of a list (header, cards, empty space, footer or padding), the board SHALL treat that list as the drop target: above the card area the card goes first, below it last, and over the cards at the position under the pointer.

### To Do mode

- R19: WHEN the user switches a board to To Do mode, the board SHALL show exactly three fixed lists, "Todo", "Doing" and "Done", in that order, holding the cards of those states.
- R20: WHEN the user collapses the Done list, the app SHALL shrink it to a narrow strip with its title and card count, and the Todo and Doing lists SHALL take the freed width; WHEN the user expands it, it SHALL return to full size. The collapsed state SHALL persist per board.
- R21: WHEN a card is dropped onto the collapsed Done strip, the app SHALL move it to Done and increment the count.
- R22: WHEN the user creates a board, the app SHALL ask for its type, "Kanban" (free lists) or "To Do", and the type SHALL be fixed for the life of the board. IF the user tries to change the type of an existing board, THEN the app SHALL not offer it; duplicating a board keeps its type.

### Customization

- R23: WHEN the user picks a palette (dark, light, sepia, solarized), the board SHALL change background, list, card and text colors, and the choice SHALL persist per board. The palette colors SHALL equal those of `CanvasBackground` in Disegno, and text contrast SHALL be at least 4.5 : 1 for card text and 3 : 1 for ink.
- R24: WHEN the user has not chosen a palette, the board SHALL follow the Mac's appearance (dark or light).
- R25: WHEN the user chooses "Image from file", the app SHALL open a file picker limited to PNG, JPEG and HEIC (the formats Unsplash serves, mostly JPEG), WHEN a file is chosen, the board SHALL use it as background, scaled to fill, and keep list and card legibility (list surfaces translucent: 75% opaque on the dark and solarized palettes, 88% on light and sepia). Dropping an image file on the board background SHALL do the same.
- R26: WHEN an image is chosen, the app SHALL copy it into the app container (the original is never modified or referenced afterwards), downscale it so the long edge is at most 3840 px, and show it from the copy.
- R27: IF the chosen file is not PNG/JPEG/HEIC, is unreadable or corrupt, or exceeds 20 MB, THEN the app SHALL show an error naming the file and the reason, and keep the current background.
- R28: WHEN the user removes the image or picks a palette, the board SHALL drop the image background and delete the stored copy.
- R29: Removed (Unsplash API key; no network access in this app).

### Keyboard and undo

- R30: WHEN the user presses ⌘Z or ⇧⌘Z, the app SHALL undo or redo the last card, list, move, mode or palette change.
- R31: WHEN a card is selected, ⌘N (new card in the list), Return (edit), Delete (delete), and ⌥↑/⌥↓/⌥←/⌥→ (move card) SHALL work; the board SHALL be operable with VoiceOver (every list and card labelled, move available as accessibility actions).

### Card details

- R32: WHEN the user opens a card, the app SHALL show a detail panel with a title, a multi-line description, labels, a due date, a checklist and a cover image.
- R33: WHEN the user adds a label (name optional, one of 8 colors) to a card, the card SHALL show it as a colored chip; labels are defined per board and reusable; WHEN a label is deleted, it SHALL be removed from all cards. Label chips SHALL include the name or a pattern, not color alone.
- R34: WHEN a card has a due date, the card SHALL show it; WHILE the due date is in the past and the card is not in the Done list (To Do boards), the card SHALL be shown as overdue (text and icon, not color alone). On Kanban boards there is no completion state, so a past due date is always shown as overdue.
- R35: WHEN the user adds checklist items to a card, the card SHALL show progress as "done/total"; WHEN all items are checked, the progress SHALL show as complete.
- R36: WHEN the user sets a card image as cover, the card SHALL show it at the top; removing it SHALL restore the normal layout.
- R37: IF a due date or checklist item is invalid or empty, THEN the app SHALL ignore it and keep the previous value.

- R47: WHEN the user sets a card color (one of 8 colors or none), the card SHALL show it as its background tint, in every palette and over a background image, keeping text contrast of at least 4.5 : 1.
- R48: WHILE a card is in the Done list of a To Do board, the card SHALL be shown in grayscale (card color, label chips and cover image desaturated) and SHALL NOT show as overdue; WHEN it is moved out of Done, its colors SHALL return. The stored card color, labels and cover SHALL NOT change.

### Board tools

- R38: WHEN the user types in the search field (⌘F), the board SHALL show only cards whose title, description or checklist text match (case- and diacritic-insensitive), and SHALL show a count of matches; WHEN cleared, all cards SHALL return. WHILE a filter by label or due state (overdue, or due within the next 7 days from now) is active, the board SHALL show only matching cards.
- R39: WHEN the user sets a work-in-progress limit on a list, the list SHALL show "n/limit"; WHILE n exceeds the limit, the list header SHALL be marked (icon and text). A limit SHALL NOT block adding or dropping cards.
- R40: WHEN the user archives a card or list, it SHALL disappear from the board and appear in an Archive view from which it can be restored or permanently deleted (with confirmation); WHEN a list is archived, its cards go with it.
- R41: WHEN the user collapses any list on a Kanban board, it SHALL shrink to a narrow strip like the To Do Done strip (R20), persisted per board.
- R42: WHEN the user duplicates a card or list, the app SHALL insert a copy right after it, including labels, checklist and cover.
- R43: WHEN the user exports a board, the app SHALL write a JSON file (lists, cards, labels, checklists, palette; images embedded as files in a folder or bundle); WHEN the user imports such a file, the app SHALL create a new board from it.
- R44: IF an imported file is not valid Quadro JSON, has an unsupported version, or references missing images, THEN the app SHALL create nothing for an invalid or unsupported file, and for missing images SHALL import the rest and report which were missing.
- R45: WHILE a list or board has no cards, the list SHALL show an empty-state hint ("Add a card"); a search with no matches SHALL show "No matching cards".
- R46: WHEN the user views a board, each list header SHALL show its card count, and the board toolbar SHALL show total, overdue and archived counts.
- R50: WHILE a search or filter is active, the board SHALL NOT start card drags (the visible cards are not the whole list, so drop positions would be wrong); WHEN the filter is cleared, dragging SHALL work again.

## Implementation

Folder layout follows Disegno (Models, Services, Views); the Xcode project lists whole folders. As built (M0–M11):

- `Quadro/Models`:
  - SwiftData `@Model`s: `Board`, `BoardList`, `Card`, `BoardLabel` (labels per board, many-to-many with cards), `ChecklistItem`. Ordering is an explicit `position` Int, renumbered by `BoardEditor` on each change, not per hover.
  - `Board` keeps the palette (`paletteRaw`, read through `palette`) and the background picture (`backgroundImageFileName`) as plain fields, with no `BoardBackground` enum. `BoardList` has `wipLimit`, `isCollapsed` and `isArchived`; `Card` has `notes`, `dueDate`, `isCover`, `colorName` and `isArchived`.
  - Pure types: `BoardMode` (`.freeLists`, `.todo`; fixed at creation) and `ListKind`; `Palette` (ported from `CanvasBackground`, plus list, card and card-text colors); `TagColor` (8 label/card colors, each with a symbol); `CardDetails`/`ChecklistEntry` (unit of change for the detail panel, with `sanitized(keeping:)`); `DueState`; `CardAppearance` (28% tint of the card surface; gray in Done on To Do boards); `CardFilter`/`DueFilter`/`BoardStats`; `CardOrdering`; `CardMovement` (keyboard moves).
  - `BoardOperation` (add/remove/rename/move list, add/remove/edit/move card, `setCardDetails`, label add/remove/edit, archive/restore card and list, `setWipLimit`, `setPalette`), each applied with an exact inverse. `ListSnapshot`/`CardSnapshot`/`LabelSnapshot` carry everything needed to restore.
- `Quadro/Services`:
  - `BoardStore` (library CRUD, Recently Deleted, duplicate, Done collapse, background image, importer helpers).
  - `BoardEditor` (applies operations, validates before mutating, saves, registers each inverse with the window's `UndoManager` so undo and redo share one path (M4.1), rejects list operations on To Do boards, `duplicateCard`/`duplicateList`/`setCollapsed`).
  - `AppLibrary`, `QuadroSchema`, `UITestSeed`.
  - `ImageStore` and `BackgroundImageService` (share `ImageStore.validate`), `LinkDetector`.
  - `DragController`, `BoardInteraction` (selection, filter, detail panel and composer requests).
  - `BoardTransfer.swift` (`BoardFile` version 1, `BoardExporter`, `BoardImporter`; export is a folder with `board.json` and `Images/`).
  - There is no `AppSettings`: nothing in the requirements needs app-wide settings.
- `Quadro/Views`: `RootView`; `Gallery/` (new-board menu for the type, import); `Board/` (`BoardView`, `ListColumnView`, `CardView`, `DoneStripView` (also the strip of any collapsed Kanban list), `DragDrop`, `BoardTheme` with `PalettePicker` that also holds the background-picture items); `CardDetail/` (`CardDetailView`, `CardChips`); `ArchiveView`. Search and filter live in the `BoardView` header (no separate `SearchFilterBar`); there is no `SettingsView`.
- Drag and drop: `onDrag` plus `onDrop(delegate:)` with an `@Observable` `DragController`, not `draggable`/`dropDestination`, because the placeholder needs the live pointer position. While a card is dragged, an invisible drop target covers each whole list column, since a `ScrollView` hides drops from ancestors. The dragged item stays in the layout collapsed to size 0 so its drag source survives. If SwiftUI cannot hit 60 fps at 500 cards, the list body may move to an `NSCollectionView` wrapper (Open Question 4; not yet measured).
- Data flow: views read SwiftData models and `@Observable` state; all board mutations go through `BoardEditor.apply(BoardOperation)` so UI, keyboard, VoiceOver actions and undo share one path.
- Entitlements: App Sandbox, user-selected read/write (image pick, export/import). No network entitlement; `scripts/release.sh` checks this.

## Tests

Swift Testing for unit/integration (`QuadroTests`), XCUITest for UI (`QuadroUITests`). Run: `xcodebuild test -scheme Quadro -destination 'platform=macOS'` (Xcode at `/Applications/Xcode.app`; see Pitfalls).

| Req | Level | File | Asserts |
|---|---|---|---|
| R1–R3 | unit | `QuadroTests/BoardStoreTests.swift` | create/rename/favorite/duplicate/delete/restore; 30-day purge; empty library |
| R4, R5 | integration | `QuadroTests/PersistenceTests.swift` | round-trip in a temp store; damaged record reported, others load |
| R6, R7, R8, R12, R13 | unit | `QuadroTests/BoardOperationTests.swift` | add/rename/reorder/delete list and card; empty card discarded; each op's inverse restores state |
| R9 | unit | `QuadroTests/LinkDetectorTests.swift` | http(s) detected; `javascript:`/`file:` ignored |
| R10, R11 | unit | `QuadroTests/ImageStoreTests.swift` | accepts PNG/JPEG/HEIC/GIF; rejects other types and > 20 MB with message |
| R14, R17, R18 | unit | `QuadroTests/CardOrderingTests.swift` | move within/across lists, renumbering, drop outside, cancel |
| R49 | UI | `QuadroUITests/DragTests.swift` | a card dropped on a list's "Add a card" footer (outside the card area) moves into that list |
| R50 | manual | — | with text in the search field, cards cannot be dragged; after clearing, they can |
| R25 (opacity) | manual | — | with a background picture, dark lists show the picture more than light ones |
| R14–R18 | UI | `QuadroUITests/DragTests.swift` | drag card across lists; Esc cancels; auto-scroll reaches off-screen list |
| R15 | manual | — | Instruments Animation Hitches on a 500-card board stays at 60 fps |
| R19–R21 | unit | `QuadroTests/TodoModeTests.swift` | three fixed lists in order; collapse persists; drop on strip moves card and counts |
| R20, R21 | UI | `QuadroUITests/DoneCollapseTests.swift` | collapse/expand, width redistribution, drop on strip |
| R23, R24 | unit | `QuadroTests/PaletteTests.swift` | hex values equal Disegno's; contrast ≥ thresholds; default follows appearance |
| R22 | unit | `QuadroTests/TodoModeTests.swift` | type chosen at creation; type immutable; duplicate keeps type |
| R25–R28 | unit | `QuadroTests/BackgroundImageServiceTests.swift` | PNG/JPEG/HEIC accepted; others, corrupt and > 20 MB rejected with message; copy made and downscaled to 3840 px; removal deletes copy; failure keeps background |
| R32–R37, R47, R48 | unit | `QuadroTests/CardDetailTests.swift` | labels reuse and cascade delete; overdue rule per board type; checklist progress; cover; invalid values ignored; card color contrast per palette; gray in Done and colors restored on move out, stored values unchanged |
| R38, R45 | unit + UI | `QuadroTests/SearchFilterTests.swift`, `QuadroUITests/SearchTests.swift` | matching rules, counts, label/due filters, empty states |
| R39, R41, R46 | unit | `QuadroTests/ListLimitsTests.swift` | WIP marker without blocking; collapse persists; counts |
| R40, R42 | unit | `QuadroTests/ArchiveDuplicateTests.swift` | archive/restore/delete (list carries cards); duplicate copies all fields |
| R43, R44 | unit | `QuadroTests/BoardExportImportTests.swift` | round-trip equality; invalid, wrong-version and missing-image cases |
| R31 | unit | `QuadroTests/CardMovementTests.swift` | ⌥-arrow moves: edges, across lists, clamped index |
| R32, R35 | UI | `QuadroUITests/CardDetailUITests.swift` | double-click opens the panel; a checklist item shows on the card |
| R30, R31 | unit + UI | `QuadroTests/UndoTests.swift`, `QuadroUITests/KeyboardTests.swift` | undo/redo for each change kind; shortcuts; accessibility labels and actions present |

## Constraints for implementation

- Write the test first and see it fail for the expected reason.
- No nested ternaries. Use `if` statements or a named function.
- Preserve graceful behavior on errors and breaking inputs.
- If the code contradicts this spec, stop and update the spec before continuing.
- Do not add behavior or dependencies that are not in this spec.

## Inferences

| ID | Category | Inference (based on) | If wrong, affects | Blast radius |
|---|---|---|---|---|
| I1 | Dependency | Native Swift chosen over Tauri (sibling apps, "fluidity") | whole project, M0–M9 | High |
| I2 | Security | App has no network access at all (Unsplash dropped) | entitlements, R25–R28 | High; Confirmed |
| I3 | DB | Board data in SwiftData, as in Sereia/Disegno | models, R4, M1 | High; Confirmed |
| I4 | UX | "Sections" = lists (columns) as in Trello | R6–R7, M2 | Medium |
| I5 | UX | Todo/Doing/Done is a board type with three fixed lists | R19–R22, M5 | Medium; Confirmed |
| I6 | Performance | SwiftUI drag is fast enough for 500 cards | R15, M3 | Medium |
| I7 | UX | Palette hex values copied from Disegno's `CanvasBackground` are what "Sereia and Disegno" means (both files agree on the four palettes) | R23, M6 | Low; Confirmed |
| I9 | UX | Local image formats PNG/JPEG/HEIC, ≤ 20 MB, downscaled to 3840 px (Unsplash serves JPEG; limit copied from card images) | R25–R27, M7 | Low; Confirmed |
| I11 | UX | "Colorful cards" means a per-card background color plus label chips and cover, as in Trello (card color is not a stated feature) | R47, R48, M10 | Medium; Confirmed |
| I12 | UX | On Kanban boards past-due is always overdue because no Done list exists (user: "I will drag it into Done") | R34, M10 | Low; Confirmed |
| I10 | UX | Extra kanban elements chosen by me: description, labels, due date, checklist, cover, search/filter, WIP limit, archive, list collapse, duplicate, JSON export/import | R32–R48, M10–M11 | Medium; Confirmed |
| I8 | Config | macOS 26 minimum, as Sereia/Disegno | project settings, M0 | Low; Confirmed |

## Pitfalls

- `xcode-select` currently points to Command Line Tools; `xcodebuild` fails until `sudo xcode-select -s /Applications/Xcode.app` (or `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`).
- Huge images: decode with ImageIO thumbnails (`kCGImageSourceCreateThumbnailFromImageAlways`) instead of loading full bitmaps; a 20 MB HEIC can be 100+ MP.
- Blurred list surfaces over a photo cost GPU in drags; use a static material and check R15 with a background image set.
- Export JSON must be versioned from day one, and the importer must never trust paths in the file (image names only, no `..`).
- Overdue state depends on the current date: inject a clock in tests.
- Drag: SwiftUI `onDrag` previews and animated reorders can stutter in large lists; keep card views cheap (no per-card `@Query`), use stable IDs and lazy stacks, and avoid renumbering every card on each hover (renumber on drop only).
- Image data: do not store image bytes inline in SwiftData rows; use files in the container (or external storage) with thumbnails.
- Link detection must only open http/https; never open `file:` or custom schemes from card text.
- Collapsed Done must still be a valid drop target and keep an accurate count after undo.
- The Sereia palettes use `light-dark()`-style dual colors in Disegno; Quadro needs only the four flat palettes, so do not port that logic.

## Open Questions

Resolved 2026-12-09: (1) local image file instead of Unsplash; (2) To Do mode only on new boards; (3) modes stay separate; (4) `NSCollectionView` wrapper allowed if SwiftUI misses 60 fps at 500 cards (M3 measurement).

5. ~~Extras wanted?~~ → all kept (2026-12-09).
6. ~~Completion mark for due dates~~ → not needed; cards are dragged into Done (2026-12-09).

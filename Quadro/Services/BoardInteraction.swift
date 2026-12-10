import Foundation
import Observation

/// Selection and keyboard requests on the open board. The board view handles keys and menu
/// commands; the card and list views react to the requests (spec R31).
@MainActor
@Observable
final class BoardInteraction {
    /// The card that keyboard commands act on.
    var selectedCardID: UUID?
    /// The board's search text and filters.
    var filter = CardFilter()
    /// The card whose detail panel is open.
    var detailCardID: UUID?
    /// Set to ask a list to open its card composer; the list clears it.
    var composerRequestListID: UUID?
}

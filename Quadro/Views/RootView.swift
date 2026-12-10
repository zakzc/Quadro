import SwiftData
import SwiftUI

/// Top-level view: the board library, or an open board.
struct RootView: View {
    @Environment(AppLibrary.self) private var library
    @State private var openBoard: Board?

    var body: some View {
        Group {
            if let board = openBoard {
                BoardView(board: board, close: { openBoard = nil })
            } else {
                GalleryView(open: { openBoard = $0 })
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        .alert("Library problem", isPresented: startupAlertBinding) {
            Button("OK") { library.dismissStartupMessage() }
        } message: {
            Text(library.startupMessage ?? "")
        }
    }

    private var startupAlertBinding: Binding<Bool> {
        Binding(
            get: { library.startupMessage != nil },
            set: { if !$0 { library.dismissStartupMessage() } })
    }
}

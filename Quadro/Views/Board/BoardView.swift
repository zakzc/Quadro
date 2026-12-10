import SwiftUI

/// An open board (placeholder until M2).
struct BoardView: View {
    let board: Board
    let close: () -> Void

    var body: some View {
        VStack {
            HStack {
                Button("Boards", systemImage: "chevron.left", action: close)
                Text(board.name).font(.title2.bold())
                Spacer()
            }
            .padding()
            Spacer()
        }
    }
}

import SwiftUI
import PuzzleCore

struct GameView: View {
    let puzzle: Puzzle

    @StateObject private var session: GameSession
    @State private var showWin = false
    @Environment(\.dismiss) private var dismiss

    init(puzzle: Puzzle) {
        self.puzzle = puzzle
        _session = StateObject(wrappedValue: GameSession(puzzle: puzzle))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Running timer
            Text(TimeFormatter.format(session.elapsedSeconds))
                .font(.system(size: 28, weight: .semibold, design: .monospaced))
                .foregroundStyle(session.isWon ? .green : .primary)
                .padding(.top, 8)
                .animation(.default, value: session.isWon)

            HStack {
                DifficultyBadge(difficulty: puzzle.difficulty)
                Text(puzzle.gridSize.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)

            Spacer()

            // Interactive grid — fills available width with 1:1 aspect ratio
            GridView(session: session)
                .padding(.horizontal, 16)

            Spacer()

            // Controls
            HStack {
                Button(role: .destructive) {
                    session.reset()
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)

                Spacer()

                Button {
                    session.useHint()
                } label: {
                    Label("Hint", systemImage: "lightbulb")
                }
                .buttonStyle(.bordered)
                .tint(.orange)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .navigationTitle(puzzle.id)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: session.isWon) { won in
            if won { showWin = true }
        }
        .sheet(isPresented: $showWin) {
            WinView(session: session) {
                showWin = false
                dismiss()
            }
        }
    }
}

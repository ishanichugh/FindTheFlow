import SwiftUI
import PuzzleCore

struct WinView: View {
    let session: GameSession
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
                .padding(.top, 32)

            Text("Puzzle Complete!")
                .font(.title.bold())

            // Stats grid
            HStack(spacing: 20) {
                WinStat(label: "Time", value: TimeFormatter.format(session.elapsedSeconds))
                WinStat(label: "Difficulty", value: session.puzzle.difficulty.rawValue.capitalized)
                if session.hintsUsed > 0 {
                    WinStat(label: "Hints", value: "\(session.hintsUsed)")
                }
            }

            Button(action: onDone) {
                Text("Done")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)
            .padding(.horizontal, 32)

            Spacer()
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

private struct WinStat: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.bold().monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }
}

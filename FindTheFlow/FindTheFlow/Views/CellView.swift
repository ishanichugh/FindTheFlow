import SwiftUI
import PuzzleCore

struct CellView: View {
    let position: Position
    let clueNumber: Int?      // nil if not a clue cell
    let isInPath: Bool
    let isPathTip: Bool       // the most recently drawn cell
    let isWon: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(background)
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(border, lineWidth: isInPath ? 0 : 1)

            if let num = clueNumber {
                Text("\(num)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(numberColor)
            }

            // Pulse on the tip to show where the path currently ends.
            if isPathTip && !isWon {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.white.opacity(0.6), lineWidth: 2)
            }
        }
    }

    private var background: Color {
        if isWon && isInPath   { return .green.opacity(0.7) }
        if isPathTip           { return .indigo }
        if isInPath            { return .indigo.opacity(0.55) }
        return Color(.systemBackground)
    }

    private var border: Color {
        Color(.systemGray4)
    }

    private var numberColor: Color {
        isInPath ? .white : .indigo
    }
}

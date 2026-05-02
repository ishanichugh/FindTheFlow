import SwiftUI
import PuzzleCore

struct GridView: View {
    @ObservedObject var session: GameSession

    // Tracks the last cell touched during a drag so we don't fire twice for the same cell.
    @State private var lastDragCell: Position?

    private var n: Int { session.puzzle.gridSize.rawValue }

    var body: some View {
        GeometryReader { geo in
            let cellSize = geo.size.width / CGFloat(n)

            ZStack {
                // Cell grid
                ForEach(0..<n, id: \.self) { row in
                    ForEach(0..<n, id: \.self) { col in
                        let pos = Position(row: row, col: col)
                        let idx = session.drawnPath.firstIndex(of: pos)
                        CellView(
                            position: pos,
                            clueNumber: session.puzzle.clues.first(where: { $0.position == pos })?.displayNumber,
                            isInPath: idx != nil,
                            isPathTip: session.drawnPath.last == pos,
                            isWon: session.isWon
                        )
                        .frame(width: cellSize - 4, height: cellSize - 4)
                        .position(
                            x: CGFloat(col) * cellSize + cellSize / 2,
                            y: CGFloat(row) * cellSize + cellSize / 2
                        )
                    }
                }

                // Path line drawn on a Canvas overlay
                Canvas { ctx, size in
                    let path = session.drawnPath
                    guard path.count >= 2 else { return }

                    var linePath = Path()
                    for (i, pos) in path.enumerated() {
                        let center = CGPoint(
                            x: CGFloat(pos.col) * cellSize + cellSize / 2,
                            y: CGFloat(pos.row) * cellSize + cellSize / 2
                        )
                        if i == 0 { linePath.move(to: center) } else { linePath.addLine(to: center) }
                    }
                    let strokeColor: Color = session.isWon ? .green : .indigo
                    ctx.stroke(linePath,
                               with: .color(strokeColor.opacity(0.8)),
                               style: StrokeStyle(lineWidth: cellSize * 0.22, lineCap: .round, lineJoin: .round))
                }
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { drag in
                        let col = max(0, min(n - 1, Int(drag.location.x / cellSize)))
                        let row = max(0, min(n - 1, Int(drag.location.y / cellSize)))
                        let pos = Position(row: row, col: col)
                        guard pos != lastDragCell else { return }
                        lastDragCell = pos
                        session.handleCellTouched(pos)
                    }
                    .onEnded { _ in lastDragCell = nil }
            )
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

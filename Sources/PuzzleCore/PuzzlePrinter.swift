// PuzzlePrinter.swift — pretty-print puzzles to the terminal for spot-checking

import Foundation

public struct PuzzlePrinter {

    /// Generate and print 2 sample puzzles per grid size.
    public static func printSamples() {
        for gridSize in GridSize.allCases {
            print("\n" + String(repeating: "═", count: 44))
            print("Grid size: \(gridSize)")
            print(String(repeating: "═", count: 44))

            for i in 0..<2 {
                var rng = SeededRNG(seed: UInt64(i + 1) * 31337)
                let gen = PathGenerator(gridSize: gridSize)
                let minimizer = Minimizer(gridSize: gridSize)

                let path = gen.generate(rng: &rng)
                let clues = minimizer.minimize(solution: path, rng: &rng)

                print("\nSample \(i + 1) — \(clues.count) clues")
                printGrid(gridSize: gridSize, clues: clues, solution: path)
            }
        }
    }

    /// Print a puzzle grid.
    /// Clue cells show their display number in brackets; empty cells show "·".
    /// If `solution` is provided, also prints the step index for each non-clue cell.
    public static func printGrid(
        gridSize: GridSize,
        clues: [Clue],
        solution: Path? = nil
    ) {
        let size = gridSize.rawValue
        var clueGrid  = [Position: Int]()
        var stepGrid  = [Position: Int]()
        for clue in clues { clueGrid[clue.position] = clue.displayNumber }
        if let sol = solution {
            for (i, pos) in sol.positions.enumerated() { stepGrid[pos] = i + 1 }
        }

        // Column header
        print("   " + (0..<size).map { String(format: "  %2d", $0) }.joined())
        print("   " + String(repeating: "────", count: size))

        for r in 0..<size {
            var row = String(format: "%2d │", r)
            for c in 0..<size {
                let pos = Position(row: r, col: c)
                if let dn = clueGrid[pos] {
                    row += String(format: "[%2d]", dn)
                } else if let step = stepGrid[pos] {
                    row += String(format: " %2d ", step)
                } else {
                    row += "  · "
                }
            }
            print(row)
        }

        if let sol = solution {
            print("\nPath arrows:")
            printPathArrows(gridSize: gridSize, path: sol.positions)
        }
    }

    /// ASCII-art path with step numbers and directional arrows.
    public static func printPathArrows(gridSize: GridSize, path: [Position]) {
        let size = gridSize.rawValue
        var stepAt  = [[Int]](repeating: [Int](repeating: 0, count: size), count: size)
        var exitDir = [[Character]](repeating: [Character](repeating: "·", count: size), count: size)

        for (i, pos) in path.enumerated() { stepAt[pos.row][pos.col] = i + 1 }
        for i in 0..<path.count - 1 {
            let cur = path[i], nxt = path[i + 1]
            let dr = nxt.row - cur.row, dc = nxt.col - cur.col
            exitDir[cur.row][cur.col] = dr ==  1 ? "↓" :
                                        dr == -1 ? "↑" :
                                        dc ==  1 ? "→" : "←"
        }
        exitDir[path.last!.row][path.last!.col] = "★"

        for r in 0..<size {
            var line = "  "
            for c in 0..<size {
                line += String(format: " %2d", stepAt[r][c]) + String(exitDir[r][c])
            }
            print(line)
        }
    }
}

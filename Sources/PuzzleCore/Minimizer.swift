// Minimizer.swift — greedy clue removal to produce a uniquely-solvable puzzle

import Foundation

public struct Minimizer {
    private let gridSize: GridSize

    public init(gridSize: GridSize) {
        self.gridSize = gridSize
    }

    /// Starting from a fully-clued solution path, iteratively remove clues (in
    /// randomised order) while the puzzle remains uniquely solvable.
    ///
    /// The clue at pathStepIndex=1 (the path's start cell) is always kept so the
    /// solver can use it as a fixed starting position.
    ///
    /// Returns the minimal clue set found.
    // Strategy: begin with a trivially unique puzzle (every cell is a clue) and
    // greedily strip clues one by one. A clue is permanently removed only if
    // the puzzle remains uniquely solvable without it. The random visit order
    // means different seeds produce different minimal clue sets — which gives
    // the variety needed across the 270 bucket puzzles.
    public func minimize(solution: Path, rng: inout SeededRNG) -> [Clue] {
        var clues = makeAllClues(from: solution)

        // Iterate by pathStepIndex values (stable IDs across removals), NOT by
        // array index. Each successful removal shrinks the array, so an index
        // that was valid at the start may be out of bounds after a few removals.
        var stepIndices = clues.map { $0.pathStepIndex }
        shuffle(&stepIndices, rng: &rng)

        for stepIdx in stepIndices {
            // The solver always starts from the clue at pathStepIndex=1 (displayNumber=1).
            // Removing it would leave the solver with no fixed entry point — keep it always.
            if stepIdx == 1 { continue }

            guard let i = clues.firstIndex(where: { $0.pathStepIndex == stepIdx }) else { continue }

            var candidate = clues
            candidate.remove(at: i)

            // Re-number displayNumbers 1…k after removal (pathStepIndex values are
            // never changed — they record the cell's position in the original solution).
            let renumbered = renumber(candidate)

            // uniquenessCheck() stops as soon as it finds a second solution — much
            // faster than a full solve, which is why we use it here in the inner loop.
            let solver = Solver(gridSize: gridSize, clues: renumbered)
            if case .unique = solver.uniquenessCheck() {
                clues = renumbered
            }
        }

        return clues
    }

    // MARK: - Helpers

    /// Build one Clue per cell: displayNumber = rank among all cells (1…n²),
    /// pathStepIndex = 1-based step index = displayNumber here (fully-clued).
    private func makeAllClues(from solution: Path) -> [Clue] {
        solution.positions.enumerated().map { (i, pos) in
            Clue(position: pos, pathStepIndex: i + 1, displayNumber: i + 1)
        }
    }

    /// Re-assign consecutive displayNumbers (1, 2, 3…) to the clues,
    /// preserving their order by pathStepIndex. pathStepIndex is unchanged.
    private func renumber(_ clues: [Clue]) -> [Clue] {
        let sorted = clues.sorted { $0.pathStepIndex < $1.pathStepIndex }
        return sorted.enumerated().map { (rank, clue) in
            Clue(
                position: clue.position,
                pathStepIndex: clue.pathStepIndex,
                displayNumber: rank + 1
            )
        }
    }

    private func shuffle<T>(_ array: inout [T], rng: inout SeededRNG) {
        for i in stride(from: array.count - 1, through: 1, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            array.swapAt(i, j)
        }
    }
}

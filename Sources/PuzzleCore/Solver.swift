// Solver.swift — backtracking Hamiltonian-path solver
//
// Two modes:
//   uniquenessCheck() — finds up to 2 solutions, returns .unique/.multiple/.noSolution.
//                       Used by the minimizer. Does NOT count backtracks.
//   fullSolve()       — finds the first solution and counts backtracks as a
//                       difficulty metric. Run separately after minimization.
//
// Pruning at every step:
//   A. Articulation-point pruning: after placing a cell, flood-fill the
//      remaining unvisited region. If it is disconnected, backtrack.
//   B. Forced-move detection: if the current cell has exactly one unvisited
//      orthogonal neighbor (topological, not filtered by clue rank), take it
//      without branching. If that forced neighbor violates clue ordering,
//      backtrack immediately instead of exploring.
//
// Clue-ordering constraint: stepping onto a clue cell whose displayNumber ≠
// (clues visited so far + 1) is forbidden.
//
// Start cell: the minimizer guarantees the cell at pathStepIndex=1 is always
// kept as a clue (displayNumber=1 after renumbering). The solver therefore
// always starts from that fixed position.

import Foundation

// MARK: - Public types

public enum SolveResult: Equatable {
    case unique(path: Path)
    case multiple
    case noSolution
}

public struct SolveStats {
    public let path: Path
    /// Number of dead-end placements encountered during the first full solve.
    /// Higher = harder. Measured independently of the uniqueness check.
    public let backtracks: Int
}

// MARK: - Solver

public struct Solver {
    private let size: Int
    /// position → displayNumber (1-based rank among clues)
    private let clueMap: [Position: Int]
    private let clueCount: Int

    public init(gridSize: GridSize, clues: [Clue]) {
        self.size = gridSize.rawValue
        self.clueMap = Dictionary(uniqueKeysWithValues: clues.map { ($0.position, $0.displayNumber) })
        self.clueCount = clues.count
    }

    /// Fast uniqueness check — stops as soon as a second solution is found.
    public func uniquenessCheck() -> SolveResult {
        var ctx = SolveContext(size: size, clueMap: clueMap, clueCount: clueCount, mode: .uniqueness)
        ctx.run()
        switch ctx.solutionsFound {
        case 0:  return .noSolution
        case 1:  return .unique(path: Path(positions: ctx.firstSolution!))
        default: return .multiple
        }
    }

    /// Full solve — finds the first solution and records exact backtrack count.
    /// Returns nil only if no solution exists (should never happen on a valid puzzle).
    public func fullSolve() -> SolveStats? {
        var ctx = SolveContext(size: size, clueMap: clueMap, clueCount: clueCount, mode: .fullSolve)
        ctx.run()
        guard let sol = ctx.firstSolution else { return nil }
        return SolveStats(path: Path(positions: sol), backtracks: ctx.backtracks)
    }
}

// MARK: - Internal context

private enum SolveMode { case uniqueness, fullSolve }

private struct SolveContext {
    let size: Int
    let cellCount: Int
    let clueMap: [Position: Int]
    let clueCount: Int
    let mode: SolveMode

    var visited: [Bool]
    var path: [Position]
    var solutionsFound: Int = 0
    var firstSolution: [Position]?
    var backtracks: Int = 0
    var done: Bool = false   // stop flag: 2 solutions (uniqueness) or 1 (fullSolve)

    init(size: Int, clueMap: [Position: Int], clueCount: Int, mode: SolveMode) {
        self.size = size
        self.cellCount = size * size
        self.clueMap = clueMap
        self.clueCount = clueCount
        self.mode = mode
        self.visited = [Bool](repeating: false, count: size * size)
        self.path = []
        path.reserveCapacity(size * size)
    }

    // MARK: Entry point

    mutating func run() {
        // The minimizer guarantees clue displayNumber=1 is always at pathStepIndex=1
        // (the path's starting cell), so we can fix the start.
        if let start = clueMap.first(where: { $0.value == 1 })?.key {
            place(start, clueRankSoFar: 0)
        } else {
            // Defensive fallback: no displayNumber=1 clue → try all cells.
            for r in 0..<size {
                for c in 0..<size {
                    if done { return }
                    place(Position(row: r, col: c), clueRankSoFar: 0)
                }
            }
        }
    }

    // MARK: Core recursive step

    // place() is the single recursive step of the backtracking search.
    // It extends the current path by one cell, applies three pruning rules
    // (clue ordering, AP connectivity, forced-move), then branches.
    // Every code path ends with undo(idx) to restore state for the caller.
    mutating func place(_ pos: Position, clueRankSoFar: Int) {
        let idx = flat(pos)
        visited[idx] = true
        path.append(pos)

        // --- Clue-ordering check ---
        // If pos is a clue cell it must be the NEXT expected clue (rank+1).
        // Visiting clues out of order means the player couldn't have reached
        // this cell in a valid solve — prune immediately.
        var newClueRank = clueRankSoFar
        if let rank = clueMap[pos] {
            guard rank == clueRankSoFar + 1 else {
                countBacktrack()
                undo(idx); return
            }
            newClueRank = rank
        }

        // --- Complete path? ---
        if path.count == cellCount {
            if newClueRank == clueCount {
                // Every cell visited AND every clue hit in order — valid solution.
                solutionsFound += 1
                if firstSolution == nil { firstSolution = Array(path) }
                if mode == .uniqueness && solutionsFound >= 2 { done = true }
                if mode == .fullSolve                          { done = true }
            } else {
                // Visited every cell but skipped at least one clue — invalid.
                countBacktrack()
            }
            undo(idx); return
        }

        if done { undo(idx); return }

        // --- Articulation-point (AP) pruning ---
        // After placing pos, flood-fill all unvisited cells. If they split into
        // two or more disconnected regions, no single path can visit them all —
        // backtrack immediately. This is the most powerful pruning rule: it cuts
        // the search space by orders of magnitude on 5×5 and 6×6 grids.
        if !unvisitedIsConnected() {
            countBacktrack()
            undo(idx); return
        }

        // --- Enumerate unvisited orthogonal neighbors ---
        let unvisited = pos.neighbors(in: size).filter { !visited[flat($0)] }

        if unvisited.isEmpty {
            // Boxed in with cells still unvisited — AP pruning should normally
            // catch this earlier, but guard defensively.
            countBacktrack()
            undo(idx); return
        }

        // --- Forced move: exactly one unvisited neighbor (topological) ---
        // "Topological" means we count ALL unvisited neighbors, not just the
        // ones that would be valid clue visits. If there's only one way out, we
        // must take it. The clue-validity check happens afterward.
        if unvisited.count == 1 {
            let only = unvisited[0]
            if let rank = clueMap[only], rank != newClueRank + 1 {
                // The only exit is a clue we'd be visiting out of order — dead end.
                countBacktrack()
                undo(idx); return
            }
            place(only, clueRankSoFar: newClueRank)
            undo(idx); return
        }

        // --- Branching: filter to clue-order-valid neighbors ---
        // Among the multiple unvisited neighbors, skip any clue cell that isn't
        // the next expected one — visiting it would violate ordering.
        let valid = unvisited.filter { n in
            guard let rank = clueMap[n] else { return true }  // non-clue: always ok
            return rank == newClueRank + 1                     // clue: only if it's next
        }

        if valid.isEmpty {
            countBacktrack()
            undo(idx); return
        }

        // Try every valid neighbor. In fullSolve mode, a child that finds no
        // solution is counted as one backtrack (it wasted search effort).
        let priorSolutions = solutionsFound
        for n in valid {
            if done { break }
            let before = solutionsFound
            place(n, clueRankSoFar: newClueRank)
            if mode == .fullSolve && solutionsFound == before {
                backtracks += 1
            }
        }
        _ = priorSolutions  // suppress unused-variable warning

        undo(idx)
    }

    // MARK: - Helpers

    @inline(__always)
    mutating func undo(_ idx: Int) {
        visited[idx] = false
        path.removeLast()
    }

    @inline(__always)
    mutating func countBacktrack() {
        if mode == .fullSolve { backtracks += 1 }
    }

    @inline(__always)
    func flat(_ p: Position) -> Int { p.row * size + p.col }

    // Flood-fill connectivity check on all unvisited cells.
    // Returns true iff every unvisited cell is reachable from every other.
    func unvisitedIsConnected() -> Bool {
        let remaining = cellCount - path.count
        if remaining <= 1 { return true }

        // Find first unvisited cell as flood seed.
        var seed = -1
        for i in 0..<cellCount {
            if !visited[i] { seed = i; break }
        }
        guard seed >= 0 else { return true }

        var stack = [seed]
        var seen = [Bool](repeating: false, count: cellCount)
        seen[seed] = true
        var count = 1

        while !stack.isEmpty {
            let top = stack.removeLast()
            let r = top / size, c = top % size
            for (dr, dc) in [(-1,0),(1,0),(0,-1),(0,1)] as [(Int,Int)] {
                let nr = r + dr, nc = c + dc
                guard nr >= 0, nr < size, nc >= 0, nc < size else { continue }
                let ni = nr * size + nc
                if !visited[ni] && !seen[ni] {
                    seen[ni] = true
                    count += 1
                    stack.append(ni)
                }
            }
        }
        return count == remaining
    }
}

// PathGenerator.swift — random Hamiltonian path generation via backtracking

import Foundation

// MARK: - Seeded RNG (LCG — deterministic, no system-RNG dependency)

public struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed &+ 1   // avoid seed=0 → state=0 cycle
    }

    public mutating func next() -> UInt64 {
        // Knuth LCG constants (64-bit)
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

// MARK: - Path generator

public struct PathGenerator {
    private let size: Int

    public init(gridSize: GridSize) {
        self.size = gridSize.rawValue
    }

    /// Generate a random Hamiltonian path using backtracking + random neighbor order.
    /// Returns nil only if the grid has no Hamiltonian path (impossible for n≥1).
    public func generate(rng: inout SeededRNG) -> Path {
        var visited = [Bool](repeating: false, count: size * size)
        var result: [Position] = []
        result.reserveCapacity(size * size)

        let startRow = Int(rng.next() % UInt64(size))
        let startCol = Int(rng.next() % UInt64(size))
        let start = Position(row: startRow, col: startCol)

        // backtrack() is exhaustive: it tries every ordering of neighbors, so if
        // a Hamiltonian path exists from `start` it will find one. Shuffling
        // only affects WHICH path is returned, not WHETHER one is found.
        if backtrack(pos: start, visited: &visited, path: &result, rng: &rng) {
            return Path(positions: result)
        }

        // Safety fallback — should never be reached in practice, but guards
        // against any edge case in AP pruning cutting off the random start.
        // backtrack() cleans up visited/result on failure, so state is fresh.
        for r in 0..<size {
            for c in 0..<size {
                let fb = Position(row: r, col: c)
                if fb == start { continue }
                visited = [Bool](repeating: false, count: size * size)
                result = []
                result.reserveCapacity(size * size)
                if backtrack(pos: fb, visited: &visited, path: &result, rng: &rng) {
                    return Path(positions: result)
                }
            }
        }
        fatalError("PathGenerator: no Hamiltonian path found on \(size)×\(size) grid")
    }

    private func backtrack(
        pos: Position,
        visited: inout [Bool],
        path: inout [Position],
        rng: inout SeededRNG
    ) -> Bool {
        let idx = pos.row * size + pos.col
        visited[idx] = true
        path.append(pos)

        if path.count == size * size { return true }

        // AP pruning: if placing pos disconnects the remaining unvisited cells,
        // no single path can visit them all — abandon this branch immediately.
        // Unlike the solver's AP pruning, there's no clue-ordering constraint
        // here: any Hamiltonian path is valid output.
        if !unvisitedConnected(visited: visited) {
            visited[idx] = false
            path.removeLast()
            return false
        }

        // Shuffle neighbors
        var neighbors = pos.neighbors(in: size).filter { !visited[$0.row * size + $0.col] }
        shuffle(&neighbors, rng: &rng)

        for neighbor in neighbors {
            if backtrack(pos: neighbor, visited: &visited, path: &path, rng: &rng) {
                return true
            }
        }

        visited[idx] = false
        path.removeLast()
        return false
    }

    // Connectivity check identical to solver's — flood fill from first unvisited cell
    private func unvisitedConnected(visited: [Bool]) -> Bool {
        let total = size * size
        let remaining = visited.filter { !$0 }.count
        if remaining == 0 { return true }

        var seed = -1
        for i in 0..<total {
            if !visited[i] { seed = i; break }
        }
        guard seed >= 0 else { return true }

        var stack = [seed]
        var seen = [Bool](repeating: false, count: total)
        seen[seed] = true
        var count = 1

        while let top = stack.last {
            stack.removeLast()
            let r = top / size, c = top % size
            for (dr, dc) in [(-1,0),(1,0),(0,-1),(0,1)] {
                let nr = r+dr, nc = c+dc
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

    private func shuffle<T>(_ array: inout [T], rng: inout SeededRNG) {
        for i in stride(from: array.count - 1, through: 1, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            array.swapAt(i, j)
        }
    }
}

// PropertyTests.swift — the 1000-puzzle roundtrip property test
//
// Generates puzzles across all grid sizes, runs each through the solver,
// and asserts:
//   (1) Every puzzle has exactly one solution.
//   (2) The stored solution path is a valid Hamiltonian path.
//   (3) The stored solution satisfies the puzzle's clue ordering.
//   (4) backtrack count is non-negative.

import XCTest
@testable import PuzzleCore

final class PropertyTests: XCTestCase {

    // MARK: - Main property test

    func test_1000puzzles_allUnique_allValid() {
        // 1000 puzzles distributed across sizes: 340 / 330 / 330
        runRoundtrip(gridSize: .four,  count: 340, baseSeed: 0xDEAD_BEEF)
        runRoundtrip(gridSize: .five,  count: 330, baseSeed: 0xCAFE_BABE)
        runRoundtrip(gridSize: .six,   count: 330, baseSeed: 0xF00D_FACE)
    }

    private func runRoundtrip(gridSize: GridSize, count: Int, baseSeed: UInt64) {
        let gen = PathGenerator(gridSize: gridSize)
        let minimizer = Minimizer(gridSize: gridSize)
        var failures = 0

        for i in 0..<count {
            let seed = baseSeed &+ UInt64(i) &* 1_000_003
            var rng = SeededRNG(seed: seed)

            let solution = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: solution, rng: &rng)
            let solver = Solver(gridSize: gridSize, clues: clues)

            // (1) Uniqueness
            switch solver.uniquenessCheck() {
            case .unique(let found):
                // (2) Valid Hamiltonian path
                if !isValidHamiltonianPath(found.positions, size: gridSize.rawValue) {
                    XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): solver returned invalid Hamiltonian path")
                    failures += 1
                }
                // (3) Clue ordering
                if !clueOrderRespected(clues, in: found.positions) {
                    XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): solver path violates clue ordering")
                    failures += 1
                }
            case .multiple:
                XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): minimized puzzle has multiple solutions")
                failures += 1
            case .noSolution:
                XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): minimized puzzle has no solution")
                failures += 1
            }

            // (4) Stored solution is also a valid HP satisfying clues
            if !isValidHamiltonianPath(solution.positions, size: gridSize.rawValue) {
                XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): stored solution is invalid HP")
                failures += 1
            }
            if !clueOrderRespected(clues, in: solution.positions) {
                XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): stored solution violates clue ordering")
                failures += 1
            }

            // (5) fullSolve backtrack count is non-negative
            if let stats = solver.fullSolve() {
                if stats.backtracks < 0 {
                    XCTFail("\(gridSize) puzzle \(i): negative backtrack count \(stats.backtracks)")
                    failures += 1
                }
            } else {
                XCTFail("\(gridSize) puzzle \(i) (seed \(seed)): fullSolve returned nil")
                failures += 1
            }

            if failures > 10 { break }  // stop after 10 failures to avoid flood
        }

        if failures == 0 {
            print("✓ \(gridSize): \(count) puzzles — all passed")
        }
    }

    // MARK: - Stored solution matches solver-found solution

    func test_storedSolutionIsSolverSolution() {
        // For 50 puzzles per size, the stored solution must equal the solver's solution
        // (since the puzzle is uniquely solvable, there's only one possible answer).
        for gridSize in GridSize.allCases {
            let gen = PathGenerator(gridSize: gridSize)
            let minimizer = Minimizer(gridSize: gridSize)

            for i in 0..<50 {
                var rng = SeededRNG(seed: UInt64(i + 1) * 31337 &+ UInt64(gridSize.rawValue))
                let solution = gen.generate(rng: &rng)
                let clues = minimizer.minimize(solution: solution, rng: &rng)
                let solver = Solver(gridSize: gridSize, clues: clues)

                if case .unique(let found) = solver.uniquenessCheck() {
                    XCTAssertEqual(
                        solution.positions, found.positions,
                        "\(gridSize) puzzle \(i): stored solution ≠ solver solution"
                    )
                }
            }
        }
    }

    // MARK: - Clue count is always at least 1 (start cell) and at most n²

    func test_clueCountBounds() {
        for gridSize in GridSize.allCases {
            let gen = PathGenerator(gridSize: gridSize)
            let minimizer = Minimizer(gridSize: gridSize)
            for i in 0..<30 {
                var rng = SeededRNG(seed: UInt64(i) * 4001 &+ 1)
                let path = gen.generate(rng: &rng)
                let clues = minimizer.minimize(solution: path, rng: &rng)
                XCTAssertGreaterThanOrEqual(clues.count, 1)
                XCTAssertLessThanOrEqual(clues.count, gridSize.cellCount)
            }
        }
    }

    // MARK: - pathStepIndex values are valid for the stored solution

    func test_cluePathStepIndicesMatchSolution() {
        for gridSize in GridSize.allCases {
            let gen = PathGenerator(gridSize: gridSize)
            let minimizer = Minimizer(gridSize: gridSize)
            for i in 0..<30 {
                var rng = SeededRNG(seed: UInt64(i) * 5003 &+ 7)
                let solution = gen.generate(rng: &rng)
                let clues = minimizer.minimize(solution: solution, rng: &rng)

                for clue in clues {
                    let expectedPos = solution.positions[clue.pathStepIndex - 1]
                    XCTAssertEqual(clue.position, expectedPos,
                        "Clue pathStepIndex=\(clue.pathStepIndex) position \(clue.position) ≠ solution[\(clue.pathStepIndex-1)]=\(expectedPos)")
                }
            }
        }
    }

    // MARK: - Helpers

    private func isValidHamiltonianPath(_ positions: [Position], size: Int) -> Bool {
        guard positions.count == size * size else { return false }
        var seen = Set<Position>()
        for (i, pos) in positions.enumerated() {
            guard pos.row >= 0, pos.row < size, pos.col >= 0, pos.col < size else { return false }
            guard seen.insert(pos).inserted else { return false }
            if i > 0 {
                let prev = positions[i - 1]
                let dr = abs(pos.row - prev.row), dc = abs(pos.col - prev.col)
                guard (dr == 1 && dc == 0) || (dr == 0 && dc == 1) else { return false }
            }
        }
        return true
    }

    private func clueOrderRespected(_ clues: [Clue], in positions: [Position]) -> Bool {
        let sorted = clues.sorted { $0.displayNumber < $1.displayNumber }
        var lastStep = 0
        for clue in sorted {
            guard let step = positions.firstIndex(of: clue.position).map({ $0 + 1 }) else {
                return false
            }
            guard step > lastStep else { return false }
            lastStep = step
        }
        return true
    }
}

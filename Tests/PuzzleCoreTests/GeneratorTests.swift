// GeneratorTests.swift — property tests for PathGenerator and Minimizer
//
// These tests don't assert a fixed expected value; they verify invariants
// that must hold for every generated puzzle.

import XCTest
@testable import PuzzleCore

final class GeneratorTests: XCTestCase {

    // MARK: - PathGenerator: generated paths are valid Hamiltonian paths

    func test_pathGenerator_4x4_isHamiltonian() {
        runPathTests(gridSize: .four, count: 50)
    }

    func test_pathGenerator_5x5_isHamiltonian() {
        runPathTests(gridSize: .five, count: 50)
    }

    func test_pathGenerator_6x6_isHamiltonian() {
        runPathTests(gridSize: .six, count: 50)
    }

    private func runPathTests(gridSize: GridSize, count: Int) {
        let gen = PathGenerator(gridSize: gridSize)
        for i in 0..<count {
            var rng = SeededRNG(seed: UInt64(i + 1) * 1000003)
            let path = gen.generate(rng: &rng)
            assertValidHamiltonianPath(path.positions, size: gridSize.rawValue,
                label: "\(gridSize) seed=\(i)")
        }
    }

    // MARK: - PathGenerator: different seeds produce different paths

    func test_pathGenerator_differentSeeds_produceDifferentPaths() {
        let gen = PathGenerator(gridSize: .five)
        var paths = Set<[Position]>()
        for i in 0..<20 {
            var rng = SeededRNG(seed: UInt64(i) * 99991 + 1)
            paths.insert(gen.generate(rng: &rng).positions)
        }
        XCTAssertGreaterThan(paths.count, 1, "Different seeds should produce different paths")
    }

    // MARK: - PathGenerator: same seed produces same path (reproducibility)

    func test_pathGenerator_sameSeed_reproduces() {
        let gen = PathGenerator(gridSize: .five)
        var rng1 = SeededRNG(seed: 42)
        var rng2 = SeededRNG(seed: 42)
        let p1 = gen.generate(rng: &rng1)
        let p2 = gen.generate(rng: &rng2)
        XCTAssertEqual(p1.positions, p2.positions, "Same seed must produce same path")
    }

    // MARK: - Minimizer: produces uniquely-solvable puzzles

    func test_minimizer_4x4_puzzlesAreUnique() {
        runMinimizerTests(gridSize: .four, count: 30)
    }

    func test_minimizer_5x5_puzzlesAreUnique() {
        runMinimizerTests(gridSize: .five, count: 20)
    }

    func test_minimizer_6x6_puzzlesAreUnique() {
        runMinimizerTests(gridSize: .six, count: 15)
    }

    private func runMinimizerTests(gridSize: GridSize, count: Int) {
        let gen = PathGenerator(gridSize: gridSize)
        let minimizer = Minimizer(gridSize: gridSize)

        for i in 0..<count {
            var rng = SeededRNG(seed: UInt64(i + 1) * 7919 + 3)
            let path = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)

            // Verify uniqueness
            let solver = Solver(gridSize: gridSize, clues: clues)
            guard case .unique(let found) = solver.uniquenessCheck() else {
                XCTFail("\(gridSize) puzzle \(i): not uniquely solvable after minimization")
                continue
            }

            // Verify returned path is a valid Hamiltonian path
            assertValidHamiltonianPath(found.positions, size: gridSize.rawValue,
                label: "\(gridSize) puzzle \(i)")

            // Verify clue ordering respected
            assertClueOrderRespected(clues, in: found.positions,
                label: "\(gridSize) puzzle \(i)")
        }
    }

    // MARK: - Minimizer: always keeps clue at pathStepIndex=1

    func test_minimizer_alwaysKeepsStartClue() {
        let gen = PathGenerator(gridSize: .five)
        let minimizer = Minimizer(gridSize: .five)

        for i in 0..<20 {
            var rng = SeededRNG(seed: UInt64(i) * 17 + 5)
            let path = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)

            let hasStartClue = clues.contains { $0.pathStepIndex == 1 }
            XCTAssertTrue(hasStartClue, "Minimizer must always keep the clue at pathStepIndex=1")
        }
    }

    // MARK: - Minimizer: displayNumbers are consecutive from 1

    func test_minimizer_displayNumbersAreConsecutive() {
        let gen = PathGenerator(gridSize: .four)
        let minimizer = Minimizer(gridSize: .four)

        for i in 0..<20 {
            var rng = SeededRNG(seed: UInt64(i) * 13 + 7)
            let path = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)
            let sorted = clues.sorted { $0.displayNumber < $1.displayNumber }
            for (idx, clue) in sorted.enumerated() {
                XCTAssertEqual(clue.displayNumber, idx + 1,
                    "displayNumbers must be 1, 2, 3, … got \(clue.displayNumber) at rank \(idx)")
            }
        }
    }

    // MARK: - Minimizer: clues are truly minimal (removing any one breaks uniqueness)

    func test_minimizer_isMinimal_4x4() {
        let gen = PathGenerator(gridSize: .four)
        let minimizer = Minimizer(gridSize: .four)

        for i in 0..<10 {
            var rng = SeededRNG(seed: UInt64(i) * 11 + 2)
            let path = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)

            // Try removing each non-start clue: result should be multiple or noSolution.
            for j in 0..<clues.count {
                if clues[j].pathStepIndex == 1 { continue }  // protected start clue

                var reduced = clues
                reduced.remove(at: j)
                let renumbered = renumber(reduced)
                let solver = Solver(gridSize: .four, clues: renumbered)
                let result = solver.uniquenessCheck()

                XCTAssertNotEqual(result, .unique(path: path),
                    "Removing clue at pathStepIndex=\(clues[j].pathStepIndex) should break uniqueness")
                // Allow .multiple or .noSolution (both mean not uniquely solvable).
            }
        }
    }

    // MARK: - Stored solution matches solver output

    func test_storedSolutionMatchesSolver() {
        let gen = PathGenerator(gridSize: .five)
        let minimizer = Minimizer(gridSize: .five)

        for i in 0..<15 {
            var rng = SeededRNG(seed: UInt64(i) * 9973)
            let generatedPath = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: generatedPath, rng: &rng)
            let solver = Solver(gridSize: .five, clues: clues)

            if case .unique(let solverPath) = solver.uniquenessCheck() {
                // The solver-found path must satisfy the same clues as the stored solution.
                assertClueOrderRespected(clues, in: solverPath.positions,
                    label: "5×5 puzzle \(i)")
                assertValidHamiltonianPath(solverPath.positions, size: 5,
                    label: "5×5 puzzle \(i)")
            } else {
                XCTFail("5×5 puzzle \(i): minimized puzzle is not unique")
            }
        }
    }

    // MARK: - fullSolve backtrack count is non-negative and consistent

    func test_fullSolve_backtracksNonNegative_allSizes() {
        for gridSize in GridSize.allCases {
            let gen = PathGenerator(gridSize: gridSize)
            let minimizer = Minimizer(gridSize: gridSize)

            for i in 0..<5 {
                var rng = SeededRNG(seed: UInt64(i + 1) * 2017)
                let path = gen.generate(rng: &rng)
                let clues = minimizer.minimize(solution: path, rng: &rng)
                let solver = Solver(gridSize: gridSize, clues: clues)

                if let stats = solver.fullSolve() {
                    XCTAssertGreaterThanOrEqual(stats.backtracks, 0)
                    assertValidHamiltonianPath(stats.path.positions, size: gridSize.rawValue,
                        label: "\(gridSize) puzzle \(i)")
                } else {
                    XCTFail("\(gridSize) puzzle \(i): fullSolve returned nil on valid puzzle")
                }
            }
        }
    }

    // MARK: - Helpers

    func assertValidHamiltonianPath(_ positions: [Position], size: Int, label: String = "",
                                     file: StaticString = #file, line: UInt = #line) {
        let tag = label.isEmpty ? "" : " [\(label)]"
        XCTAssertEqual(positions.count, size * size, "Path length\(tag)", file: file, line: line)
        var seen = Set<Position>()
        for (i, pos) in positions.enumerated() {
            XCTAssertTrue(pos.row >= 0 && pos.row < size && pos.col >= 0 && pos.col < size,
                "Out-of-bounds\(tag): \(pos)", file: file, line: line)
            XCTAssertTrue(seen.insert(pos).inserted, "Duplicate\(tag): \(pos)", file: file, line: line)
            if i > 0 {
                let prev = positions[i - 1]
                let dr = abs(pos.row - prev.row), dc = abs(pos.col - prev.col)
                XCTAssertTrue((dr == 1 && dc == 0) || (dr == 0 && dc == 1),
                    "Non-adjacent step\(tag): \(prev)→\(pos)", file: file, line: line)
            }
        }
    }

    func assertClueOrderRespected(_ clues: [Clue], in positions: [Position], label: String = "",
                                   file: StaticString = #file, line: UInt = #line) {
        let sorted = clues.sorted { $0.displayNumber < $1.displayNumber }
        var lastStep = 0
        let tag = label.isEmpty ? "" : " [\(label)]"
        for clue in sorted {
            guard let step = positions.firstIndex(of: clue.position).map({ $0 + 1 }) else {
                XCTFail("Clue pos \(clue.position) not in path\(tag)", file: file, line: line)
                return
            }
            XCTAssertGreaterThan(step, lastStep,
                "Clue \(clue.displayNumber) out of order\(tag): step \(step) ≤ \(lastStep)",
                file: file, line: line)
            lastStep = step
        }
    }

    private func renumber(_ clues: [Clue]) -> [Clue] {
        clues.sorted { $0.pathStepIndex < $1.pathStepIndex }
             .enumerated()
             .map { (rank, c) in Clue(position: c.position, pathStepIndex: c.pathStepIndex, displayNumber: rank + 1) }
    }
}

// BatchGenerator.swift — generates 270 bucket puzzles + 365 daily puzzles

import Foundation

public struct BatchGenerator {
    private static let perBucket  = 30
    private static let dailyTotal = 365
    private static let maxAttempts = 5_000

    private let classifier: Classifier

    public init(classifier: Classifier) {
        self.classifier = classifier
    }

    /// Generate the full puzzle database.
    /// Seeds are fully deterministic: same baseSeed → identical output.
    public func generate(baseSeed: UInt64 = 0xDEAD_BEEF_1234_5678) -> PuzzleDatabase {
        var bucketPuzzles: [Puzzle] = []
        var dailyPool:     [Puzzle] = []

        // Each of the 9 buckets gets its own 10 000 000-slot seed range so that
        // attempt k in bucket i never shares a seed with attempt k in bucket j.
        // Within a bucket, seeds are spaced by a prime (6 271) to avoid correlations
        // between consecutive attempts.
        var bucketIndex: UInt64 = 0
        for gridSize in GridSize.allCases {
            for difficulty in Difficulty.allCases {
                let seedBase = baseSeed &+ bucketIndex &* 10_000_000
                let bucket = generateBucket(gridSize: gridSize, difficulty: difficulty,
                                            seedBase: seedBase)
                bucketPuzzles.append(contentsOf: bucket)
                print("  \(gridSize)-\(difficulty.rawValue): \(bucket.count)/\(Self.perBucket)")
                bucketIndex += 1
            }
        }

        // Daily puzzles rotate sizes (4×4 → 5×5 → 6×6 → 4×4 …) with no difficulty
        // filter — whatever difficulty the minimized puzzle lands in is accepted.
        let sizes: [GridSize] = [.four, .five, .six]
        let dailySeedBase = baseSeed &+ 1_000_000_000
        for i in 0..<Self.dailyTotal {
            let gridSize = sizes[i % 3]
            var rng = SeededRNG(seed: dailySeedBase &+ UInt64(i) &* 99_991)

            let gen      = PathGenerator(gridSize: gridSize)
            let minimizer = Minimizer(gridSize: gridSize)

            let path  = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)
            let solver = Solver(gridSize: gridSize, clues: clues)
            let backtracks = solver.fullSolve()?.backtracks ?? 0
            let diff = classifier.classify(gridSize: gridSize, clueCount: clues.count,
                                           backtracks: backtracks) ?? .medium

            dailyPool.append(Puzzle(
                id: String(format: "daily-%03d", i + 1),
                gridSize: gridSize,
                difficulty: diff,
                clues: clues.sorted { $0.pathStepIndex < $1.pathStepIndex },
                solution: path,
                solverBacktracks: backtracks
            ))
        }
        print("  Daily pool: \(dailyPool.count)/\(Self.dailyTotal)")

        return PuzzleDatabase(
            generatedAt: ISO8601DateFormatter().string(from: Date()),
            puzzles: bucketPuzzles,
            dailyPool: dailyPool
        )
    }

    // MARK: - Private

    private func generateBucket(
        gridSize: GridSize,
        difficulty: Difficulty,
        seedBase: UInt64
    ) -> [Puzzle] {
        let gen       = PathGenerator(gridSize: gridSize)
        let minimizer = Minimizer(gridSize: gridSize)
        var results:  [Puzzle] = []

        // Acceptance rate per bucket is roughly 20–40% (varies by size/difficulty),
        // so 30 puzzles typically need ~100–150 attempts. The 5 000 cap is a
        // generous safety ceiling; in practice no bucket has needed more than ~500.
        for attempt in 0..<Self.maxAttempts {
            if results.count == Self.perBucket { break }

            var rng = SeededRNG(seed: seedBase &+ UInt64(attempt) &* 6_271)
            let path  = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)
            let solver = Solver(gridSize: gridSize, clues: clues)

            guard let stats = solver.fullSolve() else { continue }
            guard
                let diff = classifier.classify(gridSize: gridSize, clueCount: clues.count,
                                               backtracks: stats.backtracks),
                diff == difficulty
            else { continue }

            let num = results.count + 1
            results.append(Puzzle(
                id: "\(gridSize.rawValue)x\(gridSize.rawValue)-\(difficulty.rawValue)-\(String(format: "%03d", num))",
                gridSize: gridSize,
                difficulty: difficulty,
                clues: clues.sorted { $0.pathStepIndex < $1.pathStepIndex },
                solution: path,
                solverBacktracks: stats.backtracks
            ))
        }

        if results.count < Self.perBucket {
            print("  WARNING: only \(results.count)/\(Self.perBucket) for \(gridSize)-\(difficulty.rawValue)")
        }
        return results
    }
}

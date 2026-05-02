// Classifier.swift — difficulty classification + calibration histograms
//
// Thresholds are populated after running calibration (see CalibrationRunner).
// Until calibration is done, classify() returns nil so the batch generator
// knows to skip threshold-based filtering during the calibration pass.

import Foundation

// MARK: - Per-grid-size thresholds

public struct Thresholds {
    public let gridSize: GridSize
    // Clue-count tercile splits (upper bound of easy, upper bound of medium)
    public let easyClueMin: Int      // clueCount >= easyClueMin  → easy
    public let hardClueMax: Int      // clueCount <= hardClueMax  → hard
    // medium = everything in between

    // Backtrack-count tercile splits (secondary signal, not yet used for hard override)
    public let easyBacktrackMax: Int
    public let hardBacktrackMin: Int

    public init(
        gridSize: GridSize,
        easyClueMin: Int, hardClueMax: Int,
        easyBacktrackMax: Int, hardBacktrackMin: Int
    ) {
        self.gridSize = gridSize
        self.easyClueMin = easyClueMin
        self.hardClueMax = hardClueMax
        self.easyBacktrackMax = easyBacktrackMax
        self.hardBacktrackMin = hardBacktrackMin
    }
}

// MARK: - Classifier

public struct Classifier {
    private let thresholds: [GridSize: Thresholds]

    public init(thresholds: [Thresholds]) {
        self.thresholds = Dictionary(uniqueKeysWithValues: thresholds.map { ($0.gridSize, $0) })
    }

    /// Thresholds derived from 100-sample calibration run on 2026-04-27.
    public static let calibrated = Classifier(thresholds: [
        Thresholds(gridSize: .four, easyClueMin: 6, hardClueMax: 4,
                   easyBacktrackMax: 19, hardBacktrackMin: 36),
        Thresholds(gridSize: .five, easyClueMin: 8, hardClueMax: 5,
                   easyBacktrackMax: 75, hardBacktrackMin: 161),
        Thresholds(gridSize: .six,  easyClueMin: 9, hardClueMax: 7,
                   easyBacktrackMax: 296, hardBacktrackMin: 715),
    ])

    /// Returns nil if no thresholds are set for this grid size (used during calibration).
    public func classify(
        gridSize: GridSize,
        clueCount: Int,
        backtracks: Int
    ) -> Difficulty? {
        guard let t = thresholds[gridSize] else { return nil }

        // Primary signal: clue count. More clues = more structure given to the player
        // = easier to solve. This captures the extremes cleanly.
        if clueCount >= t.easyClueMin { return .easy }
        if clueCount <= t.hardClueMax { return .hard }

        // Secondary signal: backtrack count (= solver search effort). Used only in the
        // "medium clue zone" where clue count alone doesn't determine difficulty.
        // Higher backtracks → solver had to search harder → harder for a human too.
        // For 4×4, almost every puzzle has 4 or 5 clues, so this secondary signal
        // does most of the splitting. For 5×5, the medium zone is 6–7 clues (73%).
        if backtracks <= t.easyBacktrackMax { return .easy }
        if backtracks >= t.hardBacktrackMin { return .hard }
        return .medium
    }
}

// MARK: - Calibration runner

/// Generates `samplesPerSize` puzzles per grid size (no difficulty filtering),
/// collects (clueCount, backtracks) pairs, and prints ASCII histograms + suggested thresholds.
public struct CalibrationRunner {
    private let samplesPerSize: Int
    private let baseSeed: UInt64

    public init(samplesPerSize: Int = 100, baseSeed: UInt64 = 0xCAFEBABE) {
        self.samplesPerSize = samplesPerSize
        self.baseSeed = baseSeed
    }

    public func run() {
        for gridSize in GridSize.allCases {
            print("\n=== Calibration: \(gridSize) (\(samplesPerSize) samples) ===\n")
            let samples = collectSamples(gridSize: gridSize)
            printHistogram(label: "Clue count", values: samples.map { $0.0 }, buckets: 15)
            printHistogram(label: "Backtracks", values: samples.map { $0.1 }, buckets: 15)
            suggestThresholds(gridSize: gridSize, samples: samples)
        }
    }

    private func collectSamples(gridSize: GridSize) -> [(Int, Int)] {
        let gen = PathGenerator(gridSize: gridSize)
        let minimizer = Minimizer(gridSize: gridSize)
        var results: [(Int, Int)] = []
        results.reserveCapacity(samplesPerSize)

        for i in 0..<samplesPerSize {
            var rng = SeededRNG(seed: baseSeed &+ UInt64(i) &* 7919)
            let path = gen.generate(rng: &rng)
            let clues = minimizer.minimize(solution: path, rng: &rng)

            let solver = Solver(gridSize: gridSize, clues: clues)
            let backtracks = solver.fullSolve()?.backtracks ?? 0
            results.append((clues.count, backtracks))

            if (i + 1) % 10 == 0 {
                print("  \(i + 1)/\(samplesPerSize) done", terminator: "\r")
                fflush(stdout)
            }
        }
        print("  \(samplesPerSize)/\(samplesPerSize) done")
        return results
    }

    private func suggestThresholds(gridSize: GridSize, samples: [(Int, Int)]) {
        let clues = samples.map { $0.0 }.sorted()
        let backs = samples.map { $0.1 }.sorted()
        let n = samples.count

        let t33 = n / 3
        let t66 = 2 * n / 3

        let clueEasyMin  = clues[t66]   // top third = easy (many clues)
        let clueHardMax  = clues[t33]   // bottom third = hard (few clues)
        let backEasyMax  = backs[t33]
        let backHardMin  = backs[t66]

        print("""
        Suggested thresholds for \(gridSize):
          clue count: easy >= \(clueEasyMin), hard <= \(clueHardMax)
          backtracks: easy <= \(backEasyMax), hard >= \(backHardMin)
          (medium = everything in between)
        """)
    }

    // MARK: ASCII histogram

    private func printHistogram(label: String, values: [Int], buckets: Int) {
        guard !values.isEmpty else { return }
        let minV = values.min()!
        let maxV = values.max()!
        let mean = Double(values.reduce(0, +)) / Double(values.count)
        let median = values.sorted()[values.count / 2]

        print("\(label): min=\(minV) max=\(maxV) mean=\(String(format:"%.1f", mean)) median=\(median)")

        if minV == maxV {
            print("  [all values are \(minV)]")
            return
        }

        let range = Double(maxV - minV)
        let bucketWidth = range / Double(buckets)
        var counts = [Int](repeating: 0, count: buckets)

        for v in values {
            var b = Int(Double(v - minV) / bucketWidth)
            if b >= buckets { b = buckets - 1 }
            counts[b] += 1
        }

        let maxCount = counts.max()!
        let barWidth = 40

        for b in 0..<buckets {
            let lo = minV + Int(Double(b) * bucketWidth)
            let hi = minV + Int(Double(b + 1) * bucketWidth)
            let barLen = maxCount > 0 ? counts[b] * barWidth / maxCount : 0
            let bar = String(repeating: "#", count: barLen)
                    + String(repeating: " ", count: barWidth - barLen)
            print(String(format: "  %4d–%4d |", lo, hi) + bar + " \(counts[b])")
        }
        print()
    }
}

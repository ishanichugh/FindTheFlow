// Models.swift — core value types for Hamiltonian path puzzles

import Foundation

// MARK: - Grid coordinate

public struct Position: Hashable, Codable, CustomStringConvertible {
    public let row: Int
    public let col: Int

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }

    public var description: String { "(\(row),\(col))" }

    /// Orthogonal neighbors within a grid of given side length.
    public func neighbors(in size: Int) -> [Position] {
        [(row-1,col),(row+1,col),(row,col-1),(row,col+1)]
            .filter { $0.0 >= 0 && $0.0 < size && $0.1 >= 0 && $0.1 < size }
            .map { Position(row: $0.0, col: $0.1) }
    }
}

// MARK: - Grid size

public enum GridSize: Int, CaseIterable, Codable, CustomStringConvertible {
    case four = 4
    case five = 5
    case six  = 6

    public var cellCount: Int { rawValue * rawValue }
    public var description: String { "\(rawValue)x\(rawValue)" }
}

// MARK: - Difficulty

public enum Difficulty: String, CaseIterable, Codable {
    case easy, medium, hard
}

// MARK: - Hamiltonian path (the unique solution)

/// Ordered visit sequence; `positions[i]` is the cell visited at step `i` (0-indexed).
/// `positions.count == gridSize.cellCount` for a complete path.
public struct Path: Codable, Equatable {
    public let positions: [Position]

    public init(positions: [Position]) {
        self.positions = positions
    }

    /// 1-based step number for a given position, nil if not in path.
    public func stepNumber(of position: Position) -> Int? {
        positions.firstIndex(of: position).map { $0 + 1 }
    }
}

// MARK: - Clue

/// A clue cell shown to the player.
///
/// - `pathStepIndex`: 1-based index of this cell in the solution path (raw position
///    along the Hamiltonian path, e.g. 1, 7, 14, 28, 36 on a 6×6 with 5 clues).
/// - `displayNumber`: 1-based rank among all clue cells, in path order
///    (always 1, 2, 3, … k). This is what the player sees on screen.
///
/// Invariant: clues sorted by `pathStepIndex` yield consecutive `displayNumber` values.
public struct Clue: Codable, Equatable {
    public let position: Position
    public let pathStepIndex: Int   // 1-based; position == solution.positions[pathStepIndex - 1]
    public let displayNumber: Int   // 1-based rank among clues (player-facing)

    public init(position: Position, pathStepIndex: Int, displayNumber: Int) {
        self.position = position
        self.pathStepIndex = pathStepIndex
        self.displayNumber = displayNumber
    }
}

// MARK: - Puzzle

public struct Puzzle: Codable, Identifiable, Hashable {
    public static func == (lhs: Puzzle, rhs: Puzzle) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// Stable identifier, e.g. "4x4-easy-001" or "daily-0042".
    public let id: String
    public let gridSize: GridSize
    public let difficulty: Difficulty

    /// Clues shown to the player, sorted by `pathStepIndex` (ascending).
    public let clues: [Clue]

    /// The unique Hamiltonian path that satisfies all clues.
    /// Stored so the iOS app can do hints / validation without re-running the solver.
    public let solution: Path

    /// Backtrack count from a *full* solution solve (not the early-exit uniqueness check).
    /// Used for difficulty classification.
    public let solverBacktracks: Int

    public init(
        id: String,
        gridSize: GridSize,
        difficulty: Difficulty,
        clues: [Clue],
        solution: Path,
        solverBacktracks: Int
    ) {
        self.id = id
        self.gridSize = gridSize
        self.difficulty = difficulty
        self.clues = clues
        self.solution = solution
        self.solverBacktracks = solverBacktracks
    }
}

// MARK: - Top-level JSON output

public struct PuzzleDatabase: Codable {
    public let generatedAt: String       // ISO-8601
    public let puzzles: [Puzzle]         // bucket puzzles, flat; filter by gridSize/difficulty
    public let dailyPool: [Puzzle]       // ~365 puzzles, mixed sizes/difficulties

    public init(generatedAt: String, puzzles: [Puzzle], dailyPool: [Puzzle]) {
        self.generatedAt = generatedAt
        self.puzzles = puzzles
        self.dailyPool = dailyPool
    }
}

// MARK: - Difficulty thresholds (populated after calibration)

/// Per-grid-size difficulty bucket boundaries.
/// Fields set after calibration histograms are reviewed.
public struct DifficultyThresholds: Codable {
    public let gridSize: GridSize
    // Clue count: easy >= easyMinClues, hard <= hardMaxClues
    public let easyMinClues: Int
    public let mediumMinClues: Int  // medium: [mediumMinClues, easyMinClues)
    public let hardMaxClues: Int    // hard: <= hardMaxClues

    // Backtrack count: used as secondary signal
    public let easyMaxBacktracks: Int
    public let hardMinBacktracks: Int

    public init(
        gridSize: GridSize,
        easyMinClues: Int,
        mediumMinClues: Int,
        hardMaxClues: Int,
        easyMaxBacktracks: Int,
        hardMinBacktracks: Int
    ) {
        self.gridSize = gridSize
        self.easyMinClues = easyMinClues
        self.mediumMinClues = mediumMinClues
        self.hardMaxClues = hardMaxClues
        self.easyMaxBacktracks = easyMaxBacktracks
        self.hardMinBacktracks = hardMinBacktracks
    }
}

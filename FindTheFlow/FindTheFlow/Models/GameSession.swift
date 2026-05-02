import Foundation
import PuzzleCore

class GameSession: ObservableObject {
    let puzzle: Puzzle

    @Published var drawnPath: [Position] = []
    @Published var elapsedSeconds: Int = 0
    @Published var hintsUsed: Int = 0
    @Published var isWon: Bool = false

    private var timer: Timer?
    private var timerStarted = false

    init(puzzle: Puzzle) {
        self.puzzle = puzzle
    }

    // MARK: - User interactions

    func handleCellTouched(_ position: Position) {
        guard !isWon else { return }

        if drawnPath.isEmpty {
            // Path must begin at the solution start (clue #1, always solution.positions[0]).
            guard position == puzzle.solution.positions[0] else { return }
            startTimerIfNeeded()
            drawnPath.append(position)
            return
        }

        if drawnPath.last == position { return }

        // Retract to a cell already in the path.
        if let idx = drawnPath.firstIndex(of: position) {
            drawnPath = Array(drawnPath.prefix(idx + 1))
            return
        }

        // Extension: must be adjacent to the current tip.
        guard let last = drawnPath.last, position.isAdjacent(to: last) else { return }

        // Clue-ordering constraint: stepping onto a clue whose displayNumber isn't
        // the next expected one is forbidden.
        let nextRank = (drawnPath.compactMap { p in puzzle.clues.first { $0.position == p }?.displayNumber }.max() ?? 0) + 1
        if let clue = puzzle.clues.first(where: { $0.position == position }) {
            guard clue.displayNumber == nextRank else { return }
        }

        drawnPath.append(position)
        checkWin()
    }

    /// Extends the path by one step along the solution, provided the current path
    /// is a valid prefix of the solution (otherwise does nothing).
    func useHint() {
        guard !isWon else { return }
        startTimerIfNeeded()

        let matchesSolution = drawnPath == Array(puzzle.solution.positions.prefix(drawnPath.count))
        guard matchesSolution, drawnPath.count < puzzle.solution.positions.count else { return }

        drawnPath.append(puzzle.solution.positions[drawnPath.count])
        hintsUsed += 1
        checkWin()
    }

    func reset() {
        stopTimer()
        drawnPath = []
        elapsedSeconds = 0
        hintsUsed = 0
        isWon = false
        timerStarted = false
    }

    // MARK: - Private

    private func startTimerIfNeeded() {
        guard !timerStarted else { return }
        timerStarted = true
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.elapsedSeconds += 1
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func checkWin() {
        let n = puzzle.gridSize.rawValue
        guard drawnPath.count == n * n else { return }
        isWon = true
        stopTimer()
    }

    deinit { stopTimer() }
}

// MARK: - Position adjacency

extension Position {
    func isAdjacent(to other: Position) -> Bool {
        (abs(row - other.row) == 1 && col == other.col) ||
        (row == other.row && abs(col - other.col) == 1)
    }
}

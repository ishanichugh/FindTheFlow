import Foundation
import PuzzleCore

class PuzzleStore: ObservableObject {
    @Published private(set) var bucketPuzzles: [Puzzle] = []
    @Published private(set) var dailyPool: [Puzzle] = []

    init() { load() }

    private func load() {
        guard let url = Bundle.main.url(forResource: "puzzles", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let db = try? JSONDecoder().decode(PuzzleDatabase.self, from: data)
        else { return }
        bucketPuzzles = db.puzzles
        dailyPool = db.dailyPool
    }

    func dailyPuzzle(for date: Date = .now) -> Puzzle? {
        guard !dailyPool.isEmpty else { return nil }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return dailyPool[(dayOfYear - 1) % dailyPool.count]
    }

    func puzzles(gridSize: GridSize, difficulty: Difficulty) -> [Puzzle] {
        bucketPuzzles.filter { $0.gridSize == gridSize && $0.difficulty == difficulty }
    }
}

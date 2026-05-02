import SwiftUI
import PuzzleCore

struct PracticePicker: View {
    let store: PuzzleStore
    let onSelect: (Puzzle) -> Void

    @State private var selectedSize: GridSize = .four
    @State private var selectedDifficulty: Difficulty = .easy
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Grid size") {
                    Picker("Size", selection: $selectedSize) {
                        ForEach(GridSize.allCases, id: \.self) { size in
                            Text(size.description).tag(size)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)
                }

                Section("Difficulty") {
                    Picker("Difficulty", selection: $selectedDifficulty) {
                        ForEach(Difficulty.allCases, id: \.self) { d in
                            Text(d.rawValue.capitalized).tag(d)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)
                }

                Section {
                    let pool = store.puzzles(gridSize: selectedSize, difficulty: selectedDifficulty)
                    if pool.isEmpty {
                        Text("No puzzles available for this combination.")
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(pool.count) puzzles available")
                            .foregroundStyle(.secondary)
                        Button("Play Random") {
                            if let puzzle = pool.randomElement() {
                                onSelect(puzzle)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.indigo)
                    }
                }
            }
            .navigationTitle("Practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

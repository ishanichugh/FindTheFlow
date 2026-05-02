import SwiftUI
import PuzzleCore

struct HomeView: View {
    @StateObject private var store = PuzzleStore()
    @State private var selectedPuzzle: Puzzle?
    @State private var showPractice = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                VStack(spacing: 4) {
                    Text("FindTheFlow")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.indigo)
                    Text("Trace the hidden path")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 48)

                if let daily = store.dailyPuzzle() {
                    DailyCard(puzzle: daily)
                        .onTapGesture { selectedPuzzle = daily }
                }

                Button {
                    showPractice = true
                } label: {
                    Label("Practice", systemImage: "gamecontroller")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
                .padding(.horizontal)

                Spacer()
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $selectedPuzzle) { puzzle in
                GameView(puzzle: puzzle)
            }
            .sheet(isPresented: $showPractice) {
                PracticePicker(store: store) { puzzle in
                    showPractice = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        selectedPuzzle = puzzle
                    }
                }
            }
        }
    }
}

// MARK: - Daily card

private struct DailyCard: View {
    let puzzle: Puzzle

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Daily Puzzle", systemImage: "calendar")
                    .font(.headline)
                    .foregroundStyle(.indigo)
                Spacer()
                DifficultyBadge(difficulty: puzzle.difficulty)
            }

            HStack(spacing: 16) {
                StatPill(label: "Size", value: puzzle.gridSize.description)
                StatPill(label: "Clues", value: "\(puzzle.clues.count)")
            }

            Text("Tap to play today's puzzle")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.indigo.opacity(0.3), lineWidth: 1))
        .padding(.horizontal)
        .contentShape(Rectangle())
    }
}

// MARK: - Shared small widgets

struct DifficultyBadge: View {
    let difficulty: Difficulty

    var body: some View {
        Text(difficulty.rawValue.capitalized)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }

    private var color: Color {
        switch difficulty {
        case .easy:   .green
        case .medium: .orange
        case .hard:   .red
        }
    }
}

struct StatPill: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.bold())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }
}

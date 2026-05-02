# FindTheFlow

A Hamiltonian path puzzle game for iOS. Draw a single continuous path that visits every cell on the grid exactly once, passing through the numbered clues in order.

---

## What is a Hamiltonian path puzzle?

You're given a grid with a few numbered cells. Your job is to draw one unbroken path that:
- Visits **every cell** exactly once
- Passes through the numbered cells **in order** (1 → 2 → 3 → …)

There is always exactly one solution.

---

## Project structure

```
FindTheFlow/
├── Sources/
│   ├── PuzzleCore/        Swift library — puzzle generation, solving, classification
│   └── PuzzleGen/         CLI tool — generates puzzles.json
├── Tests/
│   └── PuzzleCoreTests/   Unit + property tests
├── FindTheFlow/           iOS app (SwiftUI, iOS 16+)
│   ├── project.yml        XcodeGen config — run on Mac to generate .xcodeproj
│   └── FindTheFlow/
│       ├── Models/        PuzzleStore, GameSession
│       ├── Views/         HomeView, GameView, GridView, WinView, …
│       └── Helpers/       TimeFormatter
├── Output/                Generated puzzles.json (git-ignored, re-generate locally)
├── WORKFLOW.md            Architecture diagrams (open in VS Code + Mermaid extension)
└── PROGRESS.md            Development log
```

---

## How puzzles are generated

1. **PathGenerator** — random Hamiltonian path via backtracking with articulation-point pruning
2. **Minimizer** — greedy clue removal; keeps only clues needed for a unique solution
3. **Classifier** — two-signal difficulty: clue count (primary) + solver backtrack count (secondary)
4. **BatchGenerator** — fills 9 buckets (3 sizes × 3 difficulties, 30 puzzles each) + 365 daily puzzles

All generation is fully deterministic — same seed always produces the same `puzzles.json`.

---

## Running the generator (Windows / Mac / Linux)

Requires Swift 5.9+.

```bash
swift run PuzzleGen generate
# Output/puzzles.json is written with 270 + 365 = 635 puzzles
```

---

## Building the iOS app (Mac required)

**Prerequisites:** Xcode 15+, [XcodeGen](https://github.com/yonaskolb/XcodeGen)

```bash
# 1. Generate puzzle data
swift run PuzzleGen generate
cp Output/puzzles.json FindTheFlow/FindTheFlow/Resources/puzzles.json

# 2. Generate the Xcode project
brew install xcodegen   # first time only
cd FindTheFlow
xcodegen generate

# 3. Open in Xcode
open FindTheFlow.xcodeproj
```

Set your Apple Developer Team in Xcode (Signing & Capabilities), then run on simulator or device.

---

## App screens

| Home | Game | Win |
|------|------|-----|
| Daily puzzle card + Practice picker | Interactive grid with live timer, Reset & Hint | Time taken, difficulty, hints used |

---

## Tech stack

| Layer | Technology |
|---|---|
| Puzzle engine | Swift Package (cross-platform) |
| RNG | Seeded LCG — fully deterministic |
| Solver pruning | Articulation-point flood-fill + forced-move detection |
| iOS app | SwiftUI, iOS 16+, Combine |
| Grid interaction | `DragGesture` + `Canvas` path overlay |
| Project generation | XcodeGen (`project.yml`) |

---

## Difficulty levels

| | Easy | Medium | Hard |
|---|---|---|---|
| 4×4 | ≥ 6 clues | 5 clues + low backtracks | ≤ 4 clues or high backtracks |
| 5×5 | ≥ 8 clues | 6–7 clues, backtrack-split | ≤ 5 clues or high backtracks |
| 6×6 | ≥ 9 clues | 8 clues, backtrack-split | ≤ 7 clues or high backtracks |

Thresholds derived from a 100-sample calibration run (2026-04-27).

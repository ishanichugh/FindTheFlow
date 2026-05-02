# HamiltonianPuzzle — Code Workflow

Mermaid diagrams. View with VS Code's Markdown Preview (Ctrl+Shift+V).

---

## 1. System Overview

How the CLI commands map to the modules.

```mermaid
graph TD
    CLI["main.swift\nCLI entry point"]

    CLI -->|"calibrate N"| CR["CalibrationRunner\nGenerates N unfiltered puzzles\nper size, prints histograms"]
    CLI -->|"generate"| BG["BatchGenerator\n270 bucket + 365 daily puzzles"]
    CLI -->|"print-sample"| PP["PuzzlePrinter\nPretty-prints a few puzzles\nto the terminal"]

    BG --> JO["JSONOutput\nWrites Output/puzzles.json"]

    subgraph PuzzleCore ["PuzzleCore (shared library)"]
        PG["PathGenerator\nRandom Hamiltonian path\nvia backtracking + LCG RNG"]
        MIN["Minimizer\nGreedy clue removal\n(keeps puzzle uniquely solvable)"]
        SOL["Solver\nBacktracking search\n2 modes: uniqueness / fullSolve"]
        CL["Classifier\nclueCount + backtracks\n→ easy / medium / hard"]
    end

    CR --> PG
    CR --> MIN
    CR --> SOL

    BG --> PG
    BG --> MIN
    BG --> SOL
    BG --> CL
```

---

## 2. Puzzle Generation Pipeline

The path a single puzzle takes from random noise to a JSON record.

```mermaid
flowchart TD
    Start(["swift run PuzzleGen generate"])
    Start --> Init["BatchGenerator.generate()\nwith Classifier.calibrated thresholds"]

    Init --> BLoop["For each of 9 buckets\n3 grid sizes × 3 difficulties"]

    subgraph Bucket ["Bucket loop — repeat until 30 puzzles collected (max 5 000 attempts)"]
        Seed["SeededRNG — deterministic seed\nseedBase + attempt × 6271"]
        Seed --> GenP["PathGenerator.generate(rng)\nRandom Hamiltonian path\n(every cell visited exactly once)"]
        GenP --> Minimize["Minimizer.minimize(path, rng)\nStart fully-clued, greedily remove\nclues while puzzle stays unique"]
        Minimize --> FullSolve["Solver.fullSolve(clues)\nFind solution, count backtracks\n(difficulty metric)"]
        FullSolve --> Classify["Classifier.classify\n(gridSize, clueCount, backtracks)"]
        Classify --> Match{"Matches\ntarget bucket?"}
        Match -->|No — wrong difficulty| Seed
        Match -->|Yes| Store["Store Puzzle record\nid, gridSize, difficulty,\nclues, solution, backtracks"]
    end

    BLoop --> Bucket
    Bucket --> BLoop

    BLoop --> DLoop["For each of 365 daily puzzles\nsizes rotate 4x4→5x5→6x6"]

    subgraph Daily ["Daily loop — every generated puzzle is accepted (no filter)"]
        DSeed["Fresh seed per puzzle\n(dailySeedBase + i × 99991)"]
        DSeed --> DGen["PathGenerator.generate"]
        DGen --> DMin["Minimizer.minimize"]
        DMin --> DSolve["Solver.fullSolve\n(for backtrack count)"]
        DSolve --> DClassify["Classifier.classify\n(any difficulty accepted)"]
    end

    DLoop --> Daily
    Daily --> DLoop

    DLoop --> Write["JSONOutput.write(PuzzleDatabase)\nOutput/puzzles.json\n635 puzzles total"]
    Write --> Done(["Done ✓"])
```

---

## 3. Solver Algorithm

The heart of the system. Used by Minimizer (uniqueness check) and BatchGenerator (backtrack counting).

```mermaid
flowchart TD
    Entry["place(pos, clueRankSoFar)\nMark pos visited, append to path"]

    Entry --> ClueCheck{"pos is a clue?"}
    ClueCheck -->|"Yes — rank == expected+1"| GoodClue["newClueRank = rank"]
    ClueCheck -->|"Yes — wrong rank\n(out-of-order visit)"| BT1["countBacktrack\nundo → return false"]
    ClueCheck -->|"No clue cell"| SkipClue["newClueRank = clueRankSoFar"]

    GoodClue --> Complete{"path.count\n== cellCount?"}
    SkipClue --> Complete

    Complete -->|"Yes — all clues visited"| RecordSol["solutionsFound++\nstore firstSolution\nset done flag if:\n  uniqueness: 2 found\n  fullSolve: 1 found"]
    Complete -->|"Yes — missed some clues"| BT2["countBacktrack\nundo → return"]
    Complete -->|"No"| AP

    RecordSol --> Undo0["undo → return"]

    AP["AP pruning\nFlood-fill unvisited cells.\nAre they still all connected?"]
    AP -->|"Disconnected —\ncan never visit all"| BT3["countBacktrack\nundo → return false"]
    AP -->|"Connected"| Neighbors["Get unvisited orthogonal neighbors"]

    Neighbors --> ForcedQ{"Exactly 1\nunvisited neighbor?"}

    ForcedQ -->|"Yes — forced move\nbut it's a clue out of order"| BT4["countBacktrack\nundo → return false"]
    ForcedQ -->|"Yes — valid\n(non-clue or next clue)"| Forced["Recurse into the only option\n(no branching — no backtrack counted)"]
    ForcedQ -->|"2+ neighbors"| Filter["Filter to clue-valid neighbors\n(non-clues always ok;\nclue cells only if they're the next expected one)"]

    Forced --> Undo1["undo → return"]

    Filter --> EmptyQ{"Any valid\nneighbors left?"}
    EmptyQ -->|"No"| BT5["countBacktrack\nundo → return false"]
    EmptyQ -->|"Yes"| Branch["For each valid neighbor N:\n  place(N, newClueRank)\n  if fullSolve mode and N failed:\n    backtracks += 1"]

    Branch --> Undo2["undo → return"]
```

---

## 4. Minimizer — Greedy Clue Removal

Starts from a fully-clued puzzle and removes clues one at a time.

```mermaid
flowchart TD
    MinStart["minimize(solution, rng)"]
    MinStart --> AllClues["Build full clue set\nEvery cell is a clue (pathStepIndex = displayNumber)"]
    AllClues --> Shuffle["Shuffle pathStepIndex values\n(stable IDs — not array indices,\nwhich shift on each removal)"]

    Shuffle --> ForEach["For each pathStepIndex in shuffled order"]

    ForEach --> IsStart{"pathStepIndex == 1?\n(start cell)"}
    IsStart -->|"Yes — always keep\n(solver needs it as entry point)"| ForEach
    IsStart -->|"No"| TryRemove["Remove this clue from candidate set\nRe-number displayNumbers 1…k\n(pathStepIndex values unchanged)"]

    TryRemove --> Unique["Solver.uniquenessCheck(candidate)\nFast — stops at 2 solutions"]

    Unique --> UniqueQ{"Exactly 1\nsolution?"}
    UniqueQ -->|"Yes — puzzle still uniquely solvable\nwithout this clue"| Keep["clues = renumbered candidate\n(removal accepted)"]
    UniqueQ -->|"No (0 or 2+ solutions)"| Restore["Discard candidate\n(keep original clue)"]

    Keep --> ForEach
    Restore --> ForEach

    ForEach --> Done["Return minimal clue set"]
```

---

## 5. Difficulty Classification

How `(clueCount, backtracks)` maps to `easy / medium / hard`.

```mermaid
flowchart TD
    Input["classify(gridSize, clueCount, backtracks)"]
    Input --> HasT{"Thresholds set\nfor this gridSize?"}
    HasT -->|"No"| Nil["return nil\n(calibration pass — no filter)"]
    HasT -->|"Yes"| Easy1{"clueCount >=\neasyClueMin?"}

    Easy1 -->|"Yes — many clues,\nhigh structure → easy"| RE[".easy"]
    Easy1 -->|"No"| Hard1{"clueCount <=\nhardClueMax?"}

    Hard1 -->|"Yes — few clues,\nlow structure → hard"| RH[".hard"]
    Hard1 -->|"No — medium clue zone\n(use backtracks as tiebreaker)"| BE{"backtracks <=\neasyBacktrackMax?"}

    BE -->|"Yes — solver barely searched"| RE2[".easy"]
    BE -->|"No"| BH{"backtracks >=\nhardBacktrackMin?"}

    BH -->|"Yes — solver searched hard"| RH2[".hard"]
    BH -->|"No"| RM[".medium"]

    subgraph Thresholds ["Calibrated thresholds (from 100-sample run)"]
        T4["4×4  easy≥6  hard≤4  BT easy≤19  hard≥36"]
        T5["5×5  easy≥8  hard≤5  BT easy≤75  hard≥161"]
        T6["6×6  easy≥9  hard≤7  BT easy≤296 hard≥715"]
    end
```

---

## 6. Data Types and Relationships

```mermaid
classDiagram
    class Position {
        +Int row
        +Int col
        +neighbors(size) [Position]
    }

    class Path {
        +[Position] positions
        +stepNumber(Position) Int?
    }

    class Clue {
        +Position position
        +Int pathStepIndex
        +Int displayNumber
    }

    class Puzzle {
        +String id
        +GridSize gridSize
        +Difficulty difficulty
        +[Clue] clues
        +Path solution
        +Int solverBacktracks
    }

    class PuzzleDatabase {
        +String generatedAt
        +[Puzzle] puzzles
        +[Puzzle] dailyPool
    }

    class GridSize {
        <<enum>>
        four = 4
        five = 5
        six = 6
    }

    class Difficulty {
        <<enum>>
        easy
        medium
        hard
    }

    PuzzleDatabase "1" --> "270" Puzzle : puzzles
    PuzzleDatabase "1" --> "365" Puzzle : dailyPool
    Puzzle --> GridSize
    Puzzle --> Difficulty
    Puzzle "1" --> "2..n" Clue : clues
    Puzzle --> Path : solution
    Clue --> Position
    Path --> Position
```

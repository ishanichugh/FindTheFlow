// main.swift — CLI entry point
// Usage:
//   swift run PuzzleGen calibrate          — print histograms, suggest thresholds
//   swift run PuzzleGen generate           — generate full puzzle database to Output/puzzles.json
//   swift run PuzzleGen print-sample       — pretty-print 3 puzzles per size/difficulty to stdout

import Foundation
import PuzzleCore

let args = CommandLine.arguments.dropFirst()
let command = args.first ?? "help"

switch command {
case "calibrate":
    let n = args.dropFirst().first.flatMap(Int.init) ?? 100
    print("Running calibration with \(n) samples per grid size...")
    CalibrationRunner(samplesPerSize: n).run()

case "generate":
    print("Generating puzzle database...")
    let db = BatchGenerator(classifier: .calibrated).generate()
    let outputURL = URL(fileURLWithPath: "Output/puzzles.json")
    do {
        try JSONOutput.write(db, to: outputURL)
        print("Done: \(db.puzzles.count) bucket + \(db.dailyPool.count) daily puzzles → \(outputURL.path)")
    } catch {
        print("ERROR writing JSON: \(error)")
        exit(1)
    }

case "print-sample":
    PuzzlePrinter.printSamples()

default:
    print("""
    Usage: swift run PuzzleGen <command>
      calibrate [N]    — generate N samples per grid size and print histograms (default N=100)
      generate         — generate full puzzle database → Output/puzzles.json
      print-sample     — pretty-print sample puzzles to terminal
    """)
}

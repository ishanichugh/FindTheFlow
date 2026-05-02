// JSONOutput.swift — serializes PuzzleDatabase to a JSON file

import Foundation

public struct JSONOutput {
    public static func write(_ database: PuzzleDatabase, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(database)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url)
    }
}

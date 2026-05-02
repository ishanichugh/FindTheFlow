import Foundation

enum TimeFormatter {
    /// Converts elapsed seconds to "M:SS" (e.g. 75 → "1:15").
    static func format(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

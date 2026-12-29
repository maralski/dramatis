import Foundation

/// Decides when a line that is still being made can start to play without running dry before it ends.
public enum Pacing {
    /// Enough sound to see how fast it is being made, and to ride out a short stall.
    public static let head: TimeInterval = 0.3

    /// How long a line takes to say, estimated on the long side: slow characters say about 12 letters a second.
    public static func expectedSeconds(_ text: String) -> TimeInterval { 1 + Double(text.count) / 12 }

    /// - ready: seconds of sound made so far, in `elapsed` seconds.
    /// - expected: how long the whole line will be.
    public static func canStart(ready: TimeInterval, elapsed: TimeInterval, expected: TimeInterval) -> Bool {
        guard ready >= head else { return false }
        let toMake = max(0, expected - ready) * elapsed / ready
        return toMake * 1.2 <= max(expected, ready)
    }
}

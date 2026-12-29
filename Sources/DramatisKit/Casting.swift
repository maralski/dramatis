import Foundation

/// A character's voice is recorded once and then copied for every line: a description alone gives a different voice each time.
public enum Casting {
    /// What a character says in its recording.
    public static let auditionText = "Good morning. I have read the whole plan, and I will tell you as soon as there is something to report."
    /// How many takes to choose from.
    public static let takes = 3

    /// Whether a take is a normal reading. A few run on for much too long, or break off.
    public static func isUsable(seconds: Double, finished: Bool) -> Bool {
        finished && (3...10).contains(seconds)
    }

    /// The take that sounds least like the characters already cast. Voices are speaker embeddings.
    public static func mostDistinct(_ takes: [[Float]], from cast: [[Float]]) -> Int? {
        let closest = takes.map { take in cast.map { similarity(take, $0) }.max() ?? 0 }
        return closest.indices.min { closest[$0] < closest[$1] }
    }

    /// From -1 to 1, where 1 is the same voice.
    public static func similarity(_ a: [Float], _ b: [Float]) -> Float {
        func dot(_ x: [Float], _ y: [Float]) -> Float { zip(x, y).reduce(0) { $0 + $1.0 * $1.1 } }
        let length = (dot(a, a) * dot(b, b)).squareRoot()
        return length > 0 ? dot(a, b) / length : 0
    }
}

extension Character {
    /// Names the recording after the description, so a new description gets a new one.
    public var recordingName: String {
        let hash = voice.utf8.reduce(0xcbf2_9ce4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
        let safe = name.lowercased().replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
        return "\(safe)-\(String(hash, radix: 16)).plist"
    }
}

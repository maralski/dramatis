import Foundation

/// Decides who speaks when, and what they say.
public enum Playbill {
    /// Only the latest report of each session, those that wait for an answer first.
    public static func order(_ events: [Event]) -> [Event] {
        let latest = Dictionary(events.map { ($0.session, $0) }) { $0.date > $1.date ? $0 : $1 }.values
        return latest.sorted { ($0.kind == .needsYou ? 0 : 1, $0.date) < ($1.kind == .needsYou ? 0 : 1, $1.date) }
    }

    public static func line(for event: Event) -> String {
        let text = Line.spoken(event.message)
        let project = event.project.replacingOccurrences(of: "[-_.]+", with: " ", options: .regularExpression)
        return text.isEmpty ? "\(project) is done." : "\(project): \(text)"
    }
}

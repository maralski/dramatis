import Foundation

/// What a coding agent's hook reports: Claude Code's Stop and Notification hooks, and Codex's `notify` program.
public struct Event: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case finished, needsYou }

    public var kind: Kind
    public var session: String
    /// The name of the folder the agent works in.
    public var project: String
    public var message: String
    public var date: Date

    public init(kind: Kind, session: String, project: String, message: String, date: Date = .now) {
        self.kind = kind; self.session = session; self.project = project; self.message = message; self.date = date
    }

    /// Nil for an event that nobody needs to hear.
    public init?(hook data: Data, date: Date = .now) {
        guard let hook = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        func text(_ key: String) -> String? { (hook[key] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        let project = text("cwd").map { URL(fileURLWithPath: $0).lastPathComponent } ?? "agent"

        switch text("hook_event_name") {
        case "Stop":
            // Set when a hook has already kept the agent going: it isn't finished yet.
            if hook["stop_hook_active"] as? Bool == true { return nil }
            guard let message = text("last_assistant_message") else { return nil }
            self.init(kind: .finished, session: text("session_id") ?? project, project: project, message: message, date: date)
        case "Notification":
            // The idle reminder repeats what the Stop hook already said.
            if text("notification_type") == "idle_prompt" { return nil }
            guard let message = text("message") else { return nil }
            self.init(kind: .needsYou, session: text("session_id") ?? project, project: project, message: message, date: date)
        case nil where text("type") == "agent-turn-complete":
            guard let message = text("last-assistant-message") else { return nil }
            self.init(kind: .finished, session: text("thread-id") ?? project, project: project, message: message, date: date)
        default:
            return nil
        }
    }
}

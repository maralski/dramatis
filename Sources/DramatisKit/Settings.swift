import Foundation

/// What to add to an agent's settings so that it reports to dramatis.
public enum Settings {
    public static func claudeCode(program: String) -> String {
        """
        "hooks": {
          "Stop": [{"hooks": [{"type": "command", "command": "'\(program)' hook"}]}],
          "Notification": [{"hooks": [{"type": "command", "command": "'\(program)' hook"}]}]
        }
        """
    }

    public static func codex(program: String) -> String { #"notify = ["\#(program)", "hook"]"# }
}

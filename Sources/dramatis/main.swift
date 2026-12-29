import DramatisKit
import DramatisStage
import Foundation

let usage = """
usage: dramatis serve [--out DIR]    speak what the agents report (or write it to DIR)
       dramatis hook [JSON]          pass on a hook's report, from standard input or as an argument
       dramatis say [--as NAME] TEXT speak a text
       dramatis hooks                print the settings that connect Claude Code and Codex
       dramatis --version
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func makeStage(out: URL? = nil) -> Stage {
    guard Stage.hasModel else { fail(StageError.noModel.description) }
    let stage = Stage(out: out)
    stage.onLine = { print(String(format: "%@ (%.2f s): %@", $0, $2, $1)) }
    return stage
}

var arguments = Array(CommandLine.arguments.dropFirst())
@MainActor func option(_ name: String) -> String? {
    guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
    defer { arguments.removeSubrange(index...index + 1) }
    return arguments[index + 1]
}

do {
    switch arguments.first {
    case "hook":
        Home().leave(arguments.count > 1 ? Data(arguments[1].utf8) : FileHandle.standardInput.readDataToEndOfFile())
    case "serve":
        setvbuf(stdout, nil, _IOLBF, 0)
        let stage = makeStage(out: option("--out").map { URL(fileURLWithPath: $0) })
        stage.onStatus = { status in
            switch status {
            case .casting(let name, let number, let count): print("Recording the voice of \(name) (\(number) of \(count))...")
            case .problem(let text): print(text)
            case .listening, .speaking: break
            }
        }
        try stage.open()
        print("Listening. Connect your agents with: dramatis hooks")
        withExtendedLifetime(stage) { dispatchMain() }
    case "say":
        let name = option("--as")
        let out = option("--out").map { URL(fileURLWithPath: $0) }
        let troupe = try Home().loadTroupe()
        let text = arguments.dropFirst().joined(separator: " ")
        guard !text.isEmpty else { fail(usage) }
        guard let character = name.map({ name in troupe.characters.first { $0.name.lowercased() == name.lowercased() } }) ?? troupe.characters.first
        else { fail("No such character. There are: " + troupe.characters.map(\.name).joined(separator: ", ")) }
        let stage = makeStage()
        stage.say(text, as: character, to: out) { error in
            if let error { fail("\(error)") }
            exit(0)
        }
        withExtendedLifetime(stage) { dispatchMain() }
    case "hooks":
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let program = Program.path(of: CommandLine.arguments[0], searching: path)
        print("""
        Claude Code, in ~/.claude/settings.json:

        \(Settings.claudeCode(program: program))

        Codex, in ~/.codex/config.toml:

        \(Settings.codex(program: program))
        """)
    case "--version":
        print("dramatis \(version)")
    default:
        fail(usage)
    }
} catch {
    fail("\(error)")
}

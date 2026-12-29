import AppKit
import DramatisKit
import DramatisStage
import SwiftUI

@main
struct DramatisApp: App {
    @State private var house = House()

    var body: some Scene {
        MenuBarExtra {
            HouseMenu(house: house)
        } label: {
            Image(systemName: house.symbol).accessibilityLabel("Dramatis: \(house.statusText)")
        }
    }
}

struct HouseMenu: View {
    @Bindable var house: House

    var body: some View {
        Text(house.statusText)
        if house.isModelMissing {
            Button("Copy Download Command (3 GB)") { copy(Stage.download) }
            Button("Check Again") { house.open() }
        }
        if case .speaking = house.status { Button("Stop This Line") { house.stage.cut() } }
        Toggle("Pause Voices", isOn: $house.isPaused)

        // Not a Section: two in a row get two separators.
        if !house.lines.isEmpty {
            Divider()
            Text("Latest")
            ForEach(house.lines) { line in
                Button(line.title) { house.repeatLine(line) }
            }
        }
        Section("Who Plays What") {
            if house.roles.isEmpty { Text("Projects appear here when their agent first reports") }
            ForEach(house.roles, id: \.project) { role in
                Menu("\(role.project): \(role.character)") {
                    ForEach(house.characters, id: \.name) { character in
                        Toggle(character.name, isOn: Binding(get: { character.name == role.character },
                                                             set: { _ in house.cast(character, in: role.project) }))
                    }
                }
            }
            Menu("Hear a Character") {
                ForEach(house.characters, id: \.name) { character in
                    Button(character.name) { house.audition(character) }
                }
            }
            .disabled(house.isModelMissing)
        }

        Menu("Connect an Agent") {
            if !house.hasLastingPlace {
                Text("Move Dramatis to Applications first")
                Divider()
            }
            Button("Copy Hooks for Claude Code") { copy(Settings.claudeCode(program: house.program)) }.disabled(!house.hasLastingPlace)
            Button("Open Claude Code Settings") { reveal(".claude/settings.json") }
            Divider()
            Button("Copy Line for Codex") { copy(Settings.codex(program: house.program)) }.disabled(!house.hasLastingPlace)
            Button("Open Codex Settings") { reveal(".codex/config.toml") }
        }
        Button("Edit Characters…") { house.editCharacters() }
        Toggle("Open at Login", isOn: $house.opensAtLogin)
        Divider()
        Button("Quit Dramatis") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Opens the file, or the folder it would be in.
    private func reveal(_ path: String) {
        let file = URL.homeDirectory.appending(path: path)
        let exists = FileManager.default.fileExists(atPath: file.path)
        NSWorkspace.shared.open(exists ? file : file.deletingLastPathComponent())
    }
}

import AppKit
import DramatisKit
import DramatisStage
import Observation
import ServiceManagement

/// What the menu shows and does.
@MainActor @Observable
final class House {
    struct SpokenLine: Identifiable {
        let id = UUID()
        let character: String
        let text: String
        var title: String { text.count > 60 ? text.prefix(59) + "…" : text }
    }

    private(set) var status = Stage.Status.listening
    private(set) var lines: [SpokenLine] = []
    private(set) var troupe = Troupe()
    private(set) var isModelMissing = false
    var isPaused = false { didSet { stage.isMuted = isPaused } }
    var opensAtLogin = SMAppService.mainApp.status == .enabled {
        didSet {
            guard opensAtLogin != (SMAppService.mainApp.status == .enabled) else { return }
            do { try opensAtLogin ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() } catch {
                status = .problem("Could not change Open at Login")
                opensAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
    }

    let stage = Stage()

    init() {
        stage.onStatus = { [weak self] status in Task { @MainActor in self?.show(status) } }
        stage.onLine = { [weak self] character, text, _ in
            Task { @MainActor in self?.add(SpokenLine(character: character, text: text)) }
        }
        open()
    }

    func open() {
        isModelMissing = !Stage.hasModel
        guard !isModelMissing else { return }
        do { try stage.open(); reload() } catch { status = .problem("\(error)") }
    }

    // MARK: what the menu shows

    var characters: [Character] { troupe.characters }
    var roles: [(project: String, character: String)] { troupe.roles.sorted { $0.key < $1.key }.map { ($0.key, $0.value) } }

    var statusText: String {
        if isModelMissing { return "The voice model is missing" }
        switch status {
        case .listening: return isPaused ? "Paused" : "Listening"
        case .casting(let name, let number, let count): return "Recording the voice of \(name) (\(number) of \(count))"
        case .speaking(let character, let project): return project.isEmpty ? "\(character) is speaking" : "\(character) is speaking for \(project)"
        case .problem(let text): return text
        }
    }

    var symbol: String {
        if isModelMissing { return "exclamationmark.bubble" }
        switch status {
        case .problem: return "exclamationmark.bubble"
        case .speaking: return "theatermasks.fill"
        case .casting: return "ellipsis.bubble"
        case .listening: return isPaused ? "speaker.slash" : "theatermasks"
        }
    }

    /// The command-line program next to this one, which the agents call.
    var program: String { Bundle.main.bundleURL.appending(path: "Contents/MacOS/dramatis").path }

    /// The agents' settings name this place. Opened from the disk image or the downloads, the app runs from a temporary one.
    var hasLastingPlace: Bool { Program.isLasting(Bundle.main.bundlePath) }

    // MARK: what it does

    func cast(_ character: Character, in project: String) {
        edit { $0.roles[project] = character.name }
        audition(character)
    }

    func audition(_ character: Character) {
        stage.say("I am the \(character.name). This is how I sound.", as: character)
    }

    func repeatLine(_ line: SpokenLine) {
        guard let character = characters.first(where: { $0.name == line.character }) else { return }
        stage.say(line.text, as: character)
    }

    func editCharacters() {
        edit { _ in }
        NSWorkspace.shared.open([stage.home.troupeFile], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"),
                                configuration: NSWorkspace.OpenConfiguration())
    }

    /// Reads the file first: the stage or the user may have changed it.
    private func edit(_ change: (inout Troupe) -> Void) {
        do {
            var troupe = try stage.home.loadTroupe()
            change(&troupe)
            try stage.home.save(troupe)
            self.troupe = troupe
        } catch { status = .problem("troupe.json can't be read: check its commas and quotes") }
    }

    private func show(_ status: Stage.Status) {
        self.status = status
        reload()
    }

    private func reload() {
        if let troupe = try? stage.home.loadTroupe() { self.troupe = troupe }
    }

    private func add(_ line: SpokenLine) {
        lines.removeAll { $0.text == line.text }
        lines.insert(line, at: 0)
        lines = Array(lines.prefix(5))
    }
}

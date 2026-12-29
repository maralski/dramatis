import AVFoundation
import DramatisKit
import Foundation
import MingTTS

let version = "0.1.0"

let usage = """
usage: dramatis serve [--out DIR]    speak what the agents report (or write it to DIR)
       dramatis hook [JSON]          pass on a hook's report, from standard input or as an argument
       dramatis say [--as NAME] TEXT speak a text
       dramatis hooks                print the settings that connect Claude Code and Codex
       dramatis --version
"""

let home = ProcessInfo.processInfo.environment["DRAMATIS_HOME"].map { URL(fileURLWithPath: $0) }
    ?? URL.applicationSupportDirectory.appending(path: "Dramatis")
let queue = home.appending(path: "queue")
let troupeFile = home.appending(path: "troupe.json")
let recordings = home.appending(path: "voices")
/// Older reports are not news.
let staleAfter: TimeInterval = 120

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

/// The agent waits for this, so it only leaves a file behind. It never fails the agent's turn.
func hook(_ data: Data) {
    guard let event = Event(hook: data), let encoded = try? JSONEncoder().encode(event) else { return }
    try? FileManager.default.createDirectory(at: queue, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let name = String(format: "%.6f-%d.json", event.date.timeIntervalSince1970, getpid())
    try? encoded.write(to: queue.appending(path: name), options: .atomic)
}

func loadTroupe() throws -> Troupe {
    guard FileManager.default.fileExists(atPath: troupeFile.path) else { return Troupe() }
    return try JSONDecoder().decode(Troupe.self, from: Data(contentsOf: troupeFile))
}

func save(_ troupe: Troupe) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    try encoder.encode(troupe).write(to: troupeFile, options: .atomic)
}

/// Plays sound while it is still being made.
final class Speaker {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: Double(MingTTSModel.sampleRate), channels: 1)!
    private let finished = DispatchGroup()

    init() throws {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func play(_ samples: [Float]) throws {
        guard !samples.isEmpty, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
        buffer.frameLength = buffer.frameCapacity
        samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
        if !engine.isRunning { try engine.start() }
        finished.enter()
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [finished] _ in finished.leave() }
        if !player.isPlaying { player.play() }
    }

    func waitUntilSilent() { finished.wait(); player.stop(); engine.stop() }
}

func write(_ samples: [Float], to url: URL) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: Double(MingTTSModel.sampleRate), channels: 1)!
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
    buffer.frameLength = buffer.frameCapacity
    samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
    try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
}

func loadModel() throws -> MingTTSModel {
    guard let checkpoint = MingCheckpoint.find() else {
        fail("No voice model found. Download it once (3 GB):\n  hf download inclusionAI/Ming-3.0-tts-0.5B")
    }
    return try MingTTSModel(directory: checkpoint.directory)
}

func recording(of character: Character) -> MingReferenceVoice? {
    guard let data = try? Data(contentsOf: recordings.appending(path: character.recordingName)) else { return nil }
    return try? PropertyListDecoder().decode(MingReferenceVoice.self, from: data)
}

/// The character's recorded voice, made from the description the first time.
func voice(of character: Character, in troupe: Troupe, model: MingTTSModel) throws -> MingReferenceVoice {
    if let known = recording(of: character) { return known }
    print("Casting \(character.name)...")
    var takes: [MingReferenceVoice] = []
    // Up to twice as many tries, for the takes that go wrong.
    for seed in 0..<UInt64(Casting.takes * 2) where takes.count < Casting.takes {
        var options = SynthesisOptions()
        options.seed = seed
        options.maxSteps = 150 // 12 s; a normal take is about 5 s.
        // Without a speaker row the model follows the description much more closely than with an empty one.
        let request = try MingRequest(text: Casting.auditionText, task: .voiceDesign(character.voice), language: .english, conditioning: .noSpeaker)
        var samples: [Float] = []
        let reports = try model.synthesize(request, options: options) { _, chunk in samples += chunk }
        let clip = trimSilence(samples, sampleRate: MingTTSModel.sampleRate)
        guard Casting.isUsable(seconds: Double(clip.count) / Double(MingTTSModel.sampleRate), finished: reports.allSatisfy(\.stopped)) else { continue }
        takes.append(try model.encodeReference(samples: clip, sampleRate: MingTTSModel.sampleRate, transcript: Casting.auditionText))
    }
    let cast = troupe.characters.filter { $0 != character }.compactMap { recording(of: $0)?.speakerEmbedding }
    guard let choice = Casting.mostDistinct(takes.map(\.speakerEmbedding), from: cast) else {
        throw MingTTSError.badInput("no usable voice for \(character.name); try another description")
    }
    try FileManager.default.createDirectory(at: recordings, withIntermediateDirectories: true)
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    try encoder.encode(takes[choice]).write(to: recordings.appending(path: character.recordingName), options: .atomic)
    return takes[choice]
}

func speak(_ text: String, as character: Character, in troupe: Troupe, model: MingTTSModel, out: URL?) throws {
    let voice = try voice(of: character, in: troupe, model: model)
    let request = try MingRequest(text: text, task: .plain, language: .english, conditioning: .clone(voice))
    let start = Date.now
    var first: TimeInterval?
    var samples: [Float] = []
    let speaker = out == nil ? try Speaker() : nil
    _ = try model.synthesize(request) { _, chunk in
        first = first ?? Date.now.timeIntervalSince(start)
        if let speaker { try speaker.play(chunk) } else { samples += chunk }
    }
    speaker?.waitUntilSilent()
    if let out { try write(samples, to: out) }
    print(String(format: "%@ (%.2f s): %@", character.name, first ?? 0, text))
}

func serve(out: URL?) throws {
    let files = FileManager.default
    try files.createDirectory(at: queue, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    if let out { try files.createDirectory(at: out, withIntermediateDirectories: true) }
    setvbuf(stdout, nil, _IOLBF, 0)
    let model = try loadModel()
    let troupe = try loadTroupe()
    for character in troupe.characters {
        do { _ = try voice(of: character, in: troupe, model: model) } catch { print("\(error)") }
    }
    print("Listening. Connect your agents with: dramatis hooks")

    while true {
        let waiting = try files.contentsOfDirectory(at: queue, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var events: [Event] = []
        for file in waiting {
            if let event = try? JSONDecoder().decode(Event.self, from: Data(contentsOf: file)),
               Date.now.timeIntervalSince(event.date) < staleAfter { events.append(event) }
            try? files.removeItem(at: file)
        }
        for event in Playbill.order(events) {
            var troupe = try loadTroupe()
            let known = troupe
            let character = troupe.character(for: event.project)
            if troupe != known { try save(troupe) }
            let line = Playbill.line(for: event)
            let file = out?.appending(path: "\(Int(event.date.timeIntervalSince1970 * 1000))-\(event.project).wav")
            do { try speak(line, as: character, in: troupe, model: model, out: file) } catch { print("Could not speak: \(error)") }
        }
        Thread.sleep(forTimeInterval: 0.2)
    }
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
        hook(arguments.count > 1 ? Data(arguments[1].utf8) : FileHandle.standardInput.readDataToEndOfFile())
    case "serve":
        try serve(out: option("--out").map { URL(fileURLWithPath: $0) })
    case "say":
        let name = option("--as")
        let out = option("--out").map { URL(fileURLWithPath: $0) }
        let troupe = try loadTroupe()
        let text = arguments.dropFirst().joined(separator: " ")
        guard !text.isEmpty else { fail(usage) }
        guard let character = name.map({ name in troupe.characters.first { $0.name.lowercased() == name.lowercased() } }) ?? troupe.characters.first
        else { fail("No such character. There are: " + troupe.characters.map(\.name).joined(separator: ", ")) }
        try speak(text, as: character, in: troupe, model: loadModel(), out: out)
    case "hooks":
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let program = Program.path(of: CommandLine.arguments[0], searching: path)
        print("""
        Claude Code, in ~/.claude/settings.json:

        "hooks": {
          "Stop": [{"hooks": [{"type": "command", "command": "'\(program)' hook"}]}],
          "Notification": [{"hooks": [{"type": "command", "command": "'\(program)' hook"}]}]
        }

        Codex, in ~/.codex/config.toml:

        notify = ["\(program)", "hook"]
        """)
    case "--version":
        print("dramatis \(version)")
    default:
        fail(usage)
    }
} catch {
    fail("\(error)")
}

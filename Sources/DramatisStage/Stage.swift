import DramatisKit
import Foundation
import MingTTS

public struct StageError: Error, CustomStringConvertible {
    public let description: String
    public static let noModel = StageError(description: "No voice model found. Download it once (3 GB):\n  \(Stage.download)")
    public static let alreadyRunning = StageError(description: "dramatis is already running, in the menu bar or in another terminal.")
}

/// Speaks the agents' reports, one at a time. The voice model is loaded when there is something to say
/// and released soon after, because it takes 2 GB.
public final class Stage: @unchecked Sendable {
    public enum Status: Equatable, Sendable {
        case listening
        case casting(String, Int, of: Int)
        case speaking(character: String, project: String)
        case problem(String)
    }

    public static let download = "hf download inclusionAI/Ming-3.0-tts-0.5B"
    public static var hasModel: Bool { MingCheckpoint.find() != nil }

    public let home: Home
    /// Called from the stage's own thread.
    public var onStatus: @Sendable (Status) -> Void = { _ in }
    public var onLine: @Sendable (_ character: String, _ line: String, _ heardAfter: TimeInterval) -> Void = { _, _, _ in }

    private let out: URL?
    private let releaseAfter: TimeInterval
    /// Everything that needs the model happens here, in order. Each job drains its own autorelease pool:
    /// otherwise a dropped model stays in memory while the next job loads a new one.
    private let work = DispatchQueue(label: "stage", qos: .userInteractive, autoreleaseFrequency: .workItem)
    private var model: MingTTSModel?
    private var release: DispatchWorkItem?
    private var watcher: DispatchSourceFileSystemObject?
    private var lockFile: Int32 = -1

    private let lock = NSLock()
    private var speaker: Speaker?
    private var isCut = false
    private var muted = false

    /// - out: a folder for sound files, instead of playing them.
    public init(home: Home = Home(), out: URL? = nil, releaseAfter: TimeInterval = 60) {
        self.home = home; self.out = out; self.releaseAfter = releaseAfter
    }

    // MARK: control

    public var isMuted: Bool {
        get { lock.withLock { muted } }
        set {
            lock.withLock { muted = newValue }
            if newValue { cut() }
        }
    }

    /// Stops the line that is being spoken.
    public func cut() {
        lock.withLock { isCut = true; speaker?.cut() }
    }

    /// Records the voices that are missing, then speaks every report as it arrives.
    public func open() throws {
        try home.makeQueue()
        lockFile = Darwin.open(home.folder.appending(path: "lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard flock(lockFile, LOCK_EX | LOCK_NB) == 0 else { throw StageError.alreadyRunning }

        let folder = Darwin.open(home.queue.path, O_EVTONLY | O_CLOEXEC)
        guard folder >= 0 else { throw StageError(description: "Cannot watch \(home.queue.path)") }
        let watcher = DispatchSource.makeFileSystemObjectSource(fileDescriptor: folder, eventMask: .write, queue: work)
        watcher.setEventHandler { [weak self] in self?.speakReports() }
        watcher.setCancelHandler { Darwin.close(folder) }
        self.watcher = watcher
        castAll()
        work.async { self.speakReports() }
        watcher.resume()
    }

    public func castAll() {
        work.async {
            self.attempt {
                let troupe = try self.home.loadTroupe()
                let missing = troupe.characters.filter { self.recording(of: $0) == nil }
                for (index, character) in missing.enumerated() {
                    self.onStatus(.casting(character.name, index + 1, of: missing.count))
                    _ = try self.voice(of: character, in: troupe)
                }
                // Recording needs parts of the model that speaking doesn't.
                if !missing.isEmpty { self.model = nil }
            }
        }
    }

    /// Speaks a text now, for trying out a voice. Muting doesn't apply.
    public func say(_ text: String, as character: Character, to file: URL? = nil, then done: @escaping @Sendable (Error?) -> Void = { _ in }) {
        work.async {
            var failure: Error?
            self.attempt {
                do { try self.speak(text, as: character, project: "", to: file) } catch { failure = error; throw error }
            }
            done(failure)
        }
    }

    // MARK: work

    private func attempt(_ body: () throws -> Void) {
        release?.cancel()
        do { try body(); onStatus(.listening) } catch { onStatus(.problem("\(error)")) }
        let release = DispatchWorkItem { [weak self] in self?.model = nil }
        self.release = release
        work.asyncAfter(deadline: .now() + releaseAfter, execute: release)
    }

    private func speakReports() {
        guard let events = try? home.collect(), !events.isEmpty else { return }
        for event in Playbill.order(events) where !isMuted {
            attempt {
                var troupe = try home.loadTroupe()
                let known = troupe
                let character = troupe.character(for: event.project)
                if troupe != known { try home.save(troupe) }
                let file = out?.appending(path: "\(Int(event.date.timeIntervalSince1970 * 1000))-\(event.project).wav")
                try speak(Playbill.line(for: event), as: character, project: event.project, to: file)
            }
        }
    }

    private func loadedModel() throws -> MingTTSModel {
        if let model { return model }
        guard let checkpoint = MingCheckpoint.find() else { throw StageError.noModel }
        let loaded = try MingTTSModel(directory: checkpoint.directory)
        model = loaded
        return loaded
    }

    private func speak(_ text: String, as character: Character, project: String, to file: URL?) throws {
        let awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Speaking")
        defer { ProcessInfo.processInfo.endActivity(awake) }
        let start = Date.now
        let voice = try voice(of: character, in: home.loadTroupe())
        let model = try loadedModel()
        let loading = -start.timeIntervalSinceNow
        onStatus(.speaking(character: character.name, project: project))

        let speaker = file == nil ? Speaker(sampleRate: MingTTSModel.sampleRate, expected: Pacing.expectedSeconds(text)) : nil
        lock.withLock { self.speaker = speaker; isCut = false }
        defer { lock.withLock { self.speaker = nil } }
        struct Cut: Error {}
        var first: TimeInterval?
        var samples: [Float] = []
        do {
            let request = try MingRequest(text: text, task: .plain, language: .english, conditioning: .clone(voice))
            _ = try model.synthesize(request) { _, chunk in
                if lock.withLock({ isCut }) { throw Cut() }
                first = first ?? -start.timeIntervalSinceNow
                if let speaker { try speaker.add(chunk) } else { samples += chunk }
            }
            try speaker?.finish()
        } catch is Cut { return }
        if let file {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try write(samples, sampleRate: MingTTSModel.sampleRate, to: file)
        }
        onLine(character.name, text, speaker?.heardAfter.map { $0 + loading } ?? first ?? 0)
    }

    // MARK: voices

    private func recording(of character: Character) -> MingReferenceVoice? {
        guard let data = try? Data(contentsOf: home.voices.appending(path: character.recordingName)) else { return nil }
        return try? PropertyListDecoder().decode(MingReferenceVoice.self, from: data)
    }

    /// The character's recorded voice, made from the description the first time.
    private func voice(of character: Character, in troupe: Troupe) throws -> MingReferenceVoice {
        if let known = recording(of: character) { return known }
        let model = try loadedModel()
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
            throw StageError(description: "No usable voice for \(character.name). Try another description.")
        }
        try FileManager.default.createDirectory(at: home.voices, withIntermediateDirectories: true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(takes[choice]).write(to: home.voices.appending(path: character.recordingName), options: .atomic)
        return takes[choice]
    }
}

import DramatisKit
import Foundation

/// The folder with the settings, the recorded voices and the reports that wait to be spoken.
public struct Home: Sendable {
    public let folder: URL
    public var queue: URL { folder.appending(path: "queue") }
    public var troupeFile: URL { folder.appending(path: "troupe.json") }
    public var voices: URL { folder.appending(path: "voices") }

    public init(folder: URL? = nil) {
        self.folder = folder ?? ProcessInfo.processInfo.environment["DRAMATIS_HOME"].map { URL(fileURLWithPath: $0) }
            ?? URL.applicationSupportDirectory.appending(path: "Dramatis")
    }

    /// The agent waits for this, so it only leaves a file behind. It never fails the agent's turn.
    public func leave(_ report: Data) {
        guard let event = Event(hook: report), let encoded = try? JSONEncoder().encode(event) else { return }
        try? makeQueue()
        let name = String(format: "%.6f-%d.json", event.date.timeIntervalSince1970, getpid())
        try? encoded.write(to: queue.appending(path: name), options: .atomic)
    }

    func makeQueue() throws {
        try FileManager.default.createDirectory(at: queue, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    /// Takes the waiting reports out of the queue. Those older than two minutes are not news.
    func collect(staleAfter: TimeInterval = 120) throws -> [Event] {
        let files = FileManager.default
        return try files.contentsOfDirectory(at: queue, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { file in
                defer { try? files.removeItem(at: file) }
                guard let event = try? JSONDecoder().decode(Event.self, from: Data(contentsOf: file)),
                      Date.now.timeIntervalSince(event.date) < staleAfter else { return nil }
                return event
            }
    }

    public func loadTroupe() throws -> Troupe {
        guard FileManager.default.fileExists(atPath: troupeFile.path) else { return Troupe() }
        return try JSONDecoder().decode(Troupe.self, from: Data(contentsOf: troupeFile))
    }

    public func save(_ troupe: Troupe) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try encoder.encode(troupe).write(to: troupeFile, options: .atomic)
    }
}

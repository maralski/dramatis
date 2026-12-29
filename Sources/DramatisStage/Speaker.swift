import AVFoundation
import DramatisKit
import Foundation

/// Plays a line while it is still being made, starting when it can play to the end without a gap.
final class Speaker {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private let finished = DispatchGroup()
    private let expected: TimeInterval
    private let start = Date.now
    private var ready: TimeInterval = 0
    /// When sound was first heard, in seconds after the start.
    private(set) var heardAfter: TimeInterval?

    init(sampleRate: Int, expected: TimeInterval) {
        format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1)!
        self.expected = expected
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func add(_ samples: [Float]) throws {
        guard let buffer = pcmBuffer(samples, format: format) else { return }
        finished.enter()
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [finished] _ in finished.leave() }
        ready += Double(samples.count) / format.sampleRate
        if heardAfter == nil, Pacing.canStart(ready: ready, elapsed: -start.timeIntervalSinceNow, expected: expected) { try play() }
    }

    /// Call when the line is complete: a short one may not have started yet.
    func finish() throws {
        if heardAfter == nil, ready > 0 { try play() }
        finished.wait()
        engine.stop()
    }

    /// Ends the sound at once, from any thread.
    func cut() { player.stop() }

    private func play() throws {
        try engine.start()
        player.play()
        heardAfter = -start.timeIntervalSinceNow
    }
}

func pcmBuffer(_ samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer? {
    guard !samples.isEmpty, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
    buffer.frameLength = buffer.frameCapacity
    samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
    return buffer
}

func write(_ samples: [Float], sampleRate: Int, to url: URL) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1)!
    guard let buffer = pcmBuffer(samples, format: format) else { return }
    try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
}

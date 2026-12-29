import AVFoundation

/// The voice the user picked in System Settings for each language, also when it is Siri's, at any speed and without any network.
/// macOS keeps Siri's voices from apps that ask for them, but its own command `say` speaks with the voice that was picked.
final class SystemVoice: Voice, KeepsSound {
    var onEnd: () -> Void = {}
    var onClip: (String, [Float]) -> Void = { _, _ in } { didSet { fast.onClip = { [weak self] in self?.onClip($0, $1) } } }
    private let fast: FastVoice, plain = PlainVoice()
    private var line: (phrases: [Phrase], rate: Double)?
    /// `say` did not work.
    private var isPlain = false

    init(volume: Double = 1, rate: @escaping () -> Double) {
        fast = FastVoice(rate: rate, player: StretchPlayer(volume: Float(volume))) { SayReader($0) }
        fast.onEnd = { [weak self] in self?.ended() }
        plain.onEnd = { [weak self] in self?.ended() }
        fast.onFailure = { [weak self] _, midLine in
            guard let self, midLine, let line else { return }
            isPlain = true
            if volume > 0 { plain.speak(line.phrases, rate: line.rate) } else { ended() }
        }
    }
    private func ended() {
        line = nil
        onEnd()
    }
    func prepare() { isPlain = false }
    func speak(_ phrases: [Phrase], rate: Double) {
        plain.stop()
        line = (phrases, rate)
        if isPlain { plain.speak(phrases, rate: rate) } else { fast.speak(phrases, rate: rate) }
    }
    func expect(_ lines: [[Phrase]], rate: Double) { if !isPlain { fast.expect(lines, rate: rate) } }
    func stop() {
        line = nil
        fast.stop()
        plain.stop()
    }
    func heard() -> Double? { isPlain ? plain.heard() : fast.heard() }

    // MARK: Which voice

    /// What was picked in System Settings for this language. Nothing there means that macOS decides.
    static func picked(_ saved: Any?, chinese: Bool) -> String? {
        // A language, its voice, the next language, its voice.
        guard let list = saved as? [Any] else { return nil }
        for (language, voice) in zip(list, list.dropFirst()) {
            if let language = language as? String, language.hasPrefix(chinese ? "zh" : "en"), !language.hasPrefix("zh-HK"), let id = (voice as? [String: Any])?["voiceId"] as? String { return id }
        }
        return nil
    }
    static func id(chinese: Bool) -> String? {
        let saved = UserDefaults(suiteName: "com.apple.Accessibility")?.object(forKey: "SpokenContentDefaultVoiceSelectionsByLanguage")
        return picked(saved, chinese: chinese) ?? PlainVoice.usual(chinese: chinese)?.identifier
    }
    static func name(chinese: Bool) -> String {
        guard let id = id(chinese: chinese) else { return "None" }
        return id.contains(".siri.") ? "Siri" : AVSpeechSynthesisVoice(identifier: id)?.name ?? id.split(separator: ".").last.map(String.init) ?? id
    }
}

/// Turns one sentence into sound with `say`, much faster than it is heard.
private final class SayReader: LiveSpeaker {
    var onEnd: () -> Void = {}, onPhase: () -> Void = {}, onFailure: (LiveFailure, Bool) -> Void = { _, _ in }
    let phase = LivePhase.ready
    private let sound: ([Float]) -> Void
    private var process: Process?, work: Task<Void, Never>?
    init(_ sound: @escaping ([Float]) -> Void) { self.sound = sound }

    func speak(_ phrases: [Phrase], rate: Double) {
        stop()
        let text = phrases.map(\.text).joined(separator: " "), voice = SystemVoice.id(chinese: phrases.first?.isChinese == true)
        let file = FileManager.default.temporaryDirectory.appending(path: "voice-\(UUID().uuidString).caf"), process = Process(), input = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/say")
        process.arguments = (voice.map { ["-v", $0] } ?? []) + ["-f", "-", "-o", file.path, "--data-format=LEF32@\(Int(FastVoice.sampleRate))"]
        process.standardInput = input
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let (ends, ended) = AsyncStream<Void>.makeStream()
        process.terminationHandler = { _ in ended.finish() }
        self.process = process
        work = Task {
            defer { try? FileManager.default.removeItem(at: file) }
            do {
                try process.run()
                // Double brackets are commands to the voice.
                try input.fileHandleForWriting.write(contentsOf: Data(text.replacing("[[", with: "[").utf8))
                try input.fileHandleForWriting.close()
            } catch { return Task.isCancelled ? () : onFailure(.other, true) }
            let limit = Task { try await Task.sleep(for: .seconds(12)); process.terminate() }
            for await _ in ends {}
            limit.cancel()
            guard !Task.isCancelled else { return }
            guard let samples = Self.samples(file), samples.contains(where: { abs($0) > 0.01 }) else { return onFailure(.other, true) }
            self.process = nil
            // In pieces, so that the silence around it can be told from the voice.
            for i in stride(from: 0, to: samples.count, by: 1024) { sound(Array(samples[i..<min(i + 1024, samples.count)])) }
            onEnd()
        }
    }
    private static func samples(_ file: URL) -> [Float]? {
        guard let sound = try? AVAudioFile(forReading: file), let buffer = AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: AVAudioFrameCount(max(1, sound.length))), (try? sound.read(into: buffer)) != nil,
              let data = buffer.floatChannelData else { return nil }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
    }
    func stop() {
        work?.cancel()
        if let process, process.isRunning { process.terminate() }
        (work, process) = (nil, nil)
    }
    func close() { stop() }
}

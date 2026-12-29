import AVFoundation
import Foundation

/// A voice that can hand over the sound of each sentence it said to its end, at the normal speed, without the silence around it.
protocol KeepsSound: AnyObject {
    var onClip: (_ text: String, _ samples: [Float]) -> Void { get set }
}

/// The sound of sentences that were heard, so that hearing one again needs no voice at all and begins at once.
/// Sound at `FastVoice.sampleRate`, one channel, as numbers of 16 bits, for half the room.
final class SoundMemory {
    /// About ten minutes of speech, the oldest go first.
    static let room = Int(FastVoice.sampleRate * 600)
    private var clips: [String: (voice: String, sound: [Int16])] = [:], order: [String] = [], size = 0
    /// Which voice speaks now: what another one said is not said again.
    var voice: () -> String = { "" }
    /// A sentence was kept, with its key.
    var onKept: (String) -> Void = { _ in }

    /// The same sentence however it was spaced or quoted.
    nonisolated static func key(_ text: String) -> String {
        var key = text.replacing("«", with: "“").replacing("»", with: "”").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // A sentence that ends in brackets is spoken with a full stop after them.
        if key.hasSuffix(").") || key.hasSuffix("）。") { key.removeLast() }
        return key
    }
    func has(_ text: String) -> Bool { clips[Self.key(text)].map { $0.voice == voice() } ?? false }
    func clip(_ text: String) -> [Float]? { clips[Self.key(text)].flatMap { $0.voice == voice() ? $0.sound.map { Float($0) / 32767 } : nil } }
    func keep(_ text: String, _ samples: [Float]) {
        let key = Self.key(text)
        guard !key.isEmpty, samples.count > Int(FastVoice.sampleRate * 0.2) else { return }
        if let old = clips.removeValue(forKey: key) { size -= old.sound.count; order.removeAll { $0 == key } }
        let new = samples.map { Int16(max(-1, min(1, $0)) * 32767) }
        clips[key] = (voice(), new)
        order.append(key)
        size += new.count
        while size > Self.room, order.count > 1 { size -= clips.removeValue(forKey: order.removeFirst())?.sound.count ?? 0 }
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("memory kept \(new.count) \(key.prefix(30))\n".utf8)) }
        #endif
        onKept(key)
    }
    /// Another voice was chosen: what the old one said would not sound like it.
    func clear() { (clips, order, size) = ([:], [], 0) }

    // MARK: On disk

    /// The sentences of one explanation in one small file of compressed sound, with where each one is in it.
    nonisolated struct Index: Codable { var texts: [String], starts: [Int], counts: [Int] }
    /// Between two sentences in the file, so that a little error in where one begins never takes the end of another.
    nonisolated private static let spacing = Int(FastVoice.sampleRate * 0.15)
    nonisolated static func write(_ sentences: [(text: String, samples: [Float])], to sound: URL, index: URL) throws {
        guard !sentences.isEmpty, let format = AVAudioFormat(standardFormatWithSampleRate: FastVoice.sampleRate, channels: 1) else { return }
        var all: [Float] = [], found = Index(texts: [], starts: [], counts: [])
        for s in sentences {
            all += [Float](repeating: 0, count: spacing)
            found.texts.append(key(s.text)); found.starts.append(all.count); found.counts.append(s.samples.count)
            all += s.samples
        }
        all += [Float](repeating: 0, count: spacing)
        let temporary = sound.deletingLastPathComponent().appending(path: ".\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: temporary) }
        do {
            let file = try AVAudioFile(forWriting: temporary, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: FastVoice.sampleRate, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32_000],
                                       commonFormat: .pcmFormatFloat32, interleaved: false)
            for start in stride(from: 0, to: all.count, by: 16384) {
                let piece = all[start..<min(start + 16384, all.count)]
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(piece.count)) else { continue }
                buffer.frameLength = buffer.frameCapacity
                piece.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: piece.count) }
                try file.write(from: buffer)
            }
        }
        _ = try FileManager.default.replaceItemAt(sound, withItemAt: temporary)
        try JSONEncoder().encode(found).write(to: index, options: .atomic)
    }
    nonisolated static func read(_ sound: URL, index: URL) -> [(text: String, samples: [Float])] {
        guard let found = (try? Data(contentsOf: index)).flatMap({ try? JSONDecoder().decode(Index.self, from: $0) }), found.texts.count == found.starts.count, found.texts.count == found.counts.count,
              let file = try? AVAudioFile(forReading: sound), file.processingFormat.sampleRate == FastVoice.sampleRate,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(max(1, file.length))), (try? file.read(into: buffer)) != nil,
              let data = buffer.floatChannelData else { return [] }
        let all = UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength))
        return found.texts.indices.compactMap { i in
            let (start, count) = (found.starts[i], found.counts[i])
            guard start >= 0, count > 0, start + count <= all.count else { return nil }
            return (found.texts[i], Array(all[start..<(start + count)]))
        }
    }
}

/// Cuts what a voice let through into its sentences, for a voice that only says when a sentence began and ended, and whose sentences may follow
/// each other without a pause in what is sent: the cut goes into the quietest moment near where the next one began.
final class SentenceTape {
    var onClip: (String, [Float]) -> Void = { _, _ in }
    /// What came since the first sentence that is not handed over yet began.
    private var sound: [Float] = []
    /// Sentences that began, where in `sound` that was, whether they have ended, and whether they were cut off.
    private var lines: [(text: String, at: Int, ended: Bool, dropped: Bool)] = []
    private static let rate = FastVoice.sampleRate
    /// The words of the next sentence are known a moment before they are heard.
    static let before = 0.3, after = 0.8

    func add(_ samples: [Float]) {
        guard !lines.isEmpty else { return }
        sound += samples
        handOver()
    }
    func begin(_ text: String) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("tape begin \(sound.count) \(lines.count) \(text.prefix(30))\n".utf8)) }
        #endif
        if lines.isEmpty { sound = [] }
        lines.append((text, sound.count, false, false))
    }
    func end(_ text: String) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("tape end \(sound.count) \(lines.map { ($0.text.prefix(12), $0.ended) }) \(text.prefix(30))\n".utf8)) }
        #endif
        guard let i = lines.firstIndex(where: { !$0.ended }), lines[i].text == text else { return cancel() }
        lines[i].ended = true
        handOver()
    }
    /// Anything that was cut off in the middle is not a sentence, but where it began still tells where the one before ended.
    /// `keeping` began and goes on.
    func cancel(keeping text: String? = nil) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("tape cancel \(sound.count) \(lines.count) keeping \(text?.prefix(20) ?? "nothing")\n".utf8)) }
        #endif
        let kept = text.flatMap { t in lines.lastIndex { $0.text == t && !$0.ended } }
        for i in lines.indices where !lines[i].ended && i != kept { (lines[i].ended, lines[i].dropped) = (true, true) }
        handOver()
    }
    private func handOver() {
        while let first = lines.first, first.ended {
            var end = sound.count
            if lines.count > 1 {
                let next = lines[1].at
                // The quiet moment may still be on its way.
                guard sound.count >= next + Int(Self.after * Self.rate) || lines[1].ended else { return }
                end = Self.cut(sound, near: next)
            }
            let clip = Self.trimmed(Array(sound[0..<end]))
            #if DEBUG
            if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("tape clip \(first.dropped) \(clip.count) heard \(Self.isHeard(clip)) peak \(clip.map(abs).max() ?? 0)\n".utf8)) }
            #endif
            if !first.dropped, Self.isHeard(clip) { onClip(first.text, clip) }
            sound.removeFirst(end)
            lines.removeFirst()
            lines = lines.map { ($0.text, max(0, $0.at - end), $0.ended, $0.dropped) }
            if lines.isEmpty { sound = [] }
        }
    }

    /// In the longest silence around `near`, or else in its quietest hundredth of a second.
    static func cut(_ s: [Float], near: Int) -> Int {
        let block = Int(rate / 100), from = max(0, near - Int(before * rate)), to = min(s.count, near + Int(after * rate))
        guard to - from > block else { return min(max(near, 0), s.count) }
        var best = (start: from, length: 0), run = (start: from, length: 0), quietest = (at: near, level: Float.infinity)
        for start in stride(from: from, to: to - block, by: block) {
            let level = s[start..<(start + block)].reduce(0) { $0 + $1 * $1 } / Float(block)
            if level < quietest.level { quietest = (start + block / 2, level) }
            if level < 0.006 * 0.006 {
                run = run.length == 0 ? (start, block) : (run.start, run.length + block)
                if run.length > best.length { best = run }
            } else { run = (start, 0) }
        }
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("tape cut \(best.length >= 4 * block ? "silence" : "quietest") \(best.length * 1000 / Int(rate)) ms at \((best.start - near) * 1000 / Int(rate)) ms\n".utf8)) }
        #endif
        return best.length >= 4 * block ? best.start + best.length / 2 : quietest.at
    }
    /// Without the silence before and after it, but with a breath of it.
    static func trimmed(_ s: [Float]) -> [Float] {
        let loud: (Float) -> Bool = { abs($0) > 0.01 }, keep = Int(rate * 0.04)
        guard let first = s.firstIndex(where: loud), let last = s.lastIndex(where: loud) else { return [] }
        return Array(s[max(0, first - keep)...min(s.count - 1, last + keep)])
    }
    static func isHeard(_ s: [Float]) -> Bool { s.count > Int(rate * 0.3) && s.contains { abs($0) > 0.05 } }
}

/// Says from memory what was heard before, and lets the voice say everything else. Hearing a sentence again begins at once and costs nothing.
final class RememberingVoice: Voice {
    var onEnd: () -> Void = {}
    let inner: any Voice, memory: SoundMemory
    private let makePlayer: () -> any SoundPlayer
    /// Whether what is said now may be said from memory, and kept: sentences of an explanation, not a voice being tried out.
    var mayRemember: () -> Bool = { true }
    private var player: (any SoundPlayer)?
    /// From memory, with its length in samples.
    private var playing: Int?

    init(_ inner: any Voice, memory: SoundMemory = SoundMemory(), player: @escaping () -> any SoundPlayer) {
        (self.inner, self.memory, makePlayer) = (inner, memory, player)
        inner.onEnd = { [weak self] in if let self, playing == nil { onEnd() } }
        (inner as? KeepsSound)?.onClip = { [weak self] in if let self, mayRemember() { memory.keep($0, $1) } }
    }
    private static func text(_ phrases: [Phrase]) -> String { phrases.map(\.text).joined(separator: " ") }

    func speak(_ phrases: [Phrase], rate: Double) {
        guard mayRemember(), let clip = memory.clip(Self.text(phrases)) else {
            stopPlaying()
            return inner.speak(phrases, rate: rate)
        }
        inner.stop()
        stopPlaying()
        let p = player ?? makePlayer()
        if player == nil {
            player = p
            p.onIdle = { [weak self] in
                guard let self, playing != nil else { return }
                playing = nil
                onEnd()
            }
        }
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("voice from memory \(Date.now.timeIntervalSince1970) \(clip.count)\n".utf8)) }
        #endif
        playing = clip.count
        p.begin(rate: rate)
        p.add(clip)
        // The breath between two sentences.
        p.add([Float](repeating: 0, count: Int(FastVoice.sampleRate * 0.25)))
    }
    private func stopPlaying() {
        guard playing != nil else { return }
        playing = nil
        player?.stop()
    }
    func stop() {
        stopPlaying()
        inner.stop()
    }
    func prepare() { inner.prepare() }
    var isReady: Bool { inner.isReady }
    /// The voice need not read ahead what is remembered.
    func expect(_ lines: [[Phrase]], rate: Double) { inner.expect(mayRemember() ? Array(lines.prefix { !memory.has(Self.text($0)) }) : lines, rate: rate) }
    func standDown() {
        stopPlaying()
        inner.standDown()
    }
    func retry() { inner.retry() }
    func close() {
        stopPlaying()
        inner.close()
    }
    func heard() -> Double? {
        guard let playing, let player else { return inner.heard() }
        return min(1, player.position * FastVoice.sampleRate / Double(max(1, playing)))
    }
}

/// How much of a sentence has been said, from the share of its time that has passed.
enum Spoken {
    /// About how long each letter takes; a pause after a mark.
    private static func weight(_ c: Character) -> Double {
        if c.unicodeScalars.contains(where: { (0x3400...0x9fff).contains($0.value) }) { return 0.23 }
        if ".!?。！？".contains(c) { return 0.3 }
        if ",;:，；：—".contains(c) { return 0.15 }
        return c.isLetter || c.isNumber ? 0.075 : 0.02
    }
    /// How many characters of `text` have been said: always whole words, and in Chinese whole characters.
    static func shown(_ text: String, heard: Double) -> Int {
        let chars = Array(text), total = chars.reduce(0) { $0 + weight($1) }
        guard total > 0, heard > 0 else { return 0 }
        guard heard < 0.999 else { return chars.count }
        var time = 0.0, count = 0
        for (i, c) in chars.enumerated() {
            // A word appears as it begins to be said.
            let starts = i == 0 || chars[i - 1].isWhitespace || Phrase.isChinese(String(c))
            if starts, time > heard * total { break }
            time += weight(c)
            count = i + 1
        }
        // It stops only where a word begins, so a word that was begun is there whole.
        return count
    }
}

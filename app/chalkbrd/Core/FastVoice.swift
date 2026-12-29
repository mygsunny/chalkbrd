import AVFoundation
import NaturalLanguage

/// ChatGPT's voice, faster than it speaks. Its sound arrives no faster than it is said, and asking it to hurry changes nothing that can be heard.
/// So several calls read the next sentences at the same time, and what they said is played at the speed the user wants, in the right order.
final class FastVoice: LiveSpeaker, KeepsSound {
    /// One sentence, or a part of a long one.
    private final class Take {
        let text: String
        /// About how long it is at the normal speed.
        let length: Double
        private(set) var sound: [Float] = [], held: [Float] = []
        var played = 0, isDone = false, tries = 0
        init(_ text: String) { (self.text, length) = (text, Follower(text).secondsLeft) }
        /// Without the silence before and after it.
        func add(_ new: [Float]) {
            let isQuiet = new.reduce(0) { $0 + $1 * $1 } < Float(new.count) * 0.004 * 0.004
            if isQuiet { held = sound.isEmpty ? new : held + new } else { (sound, held) = (sound + held + new, []) }
        }
        func restart() { (sound, held, isDone) = ([], [], false) }
    }
    private final class Reader {
        let voice: any LiveSpeaker
        var take: Take?, misses = 0, restsUntil = Date.distantPast
        init(_ voice: any LiveSpeaker) { self.voice = voice }
        var isUsable: Bool { restsUntil < .now }
    }

    nonisolated static let sampleRate = 24_000.0
    /// How much sound a line begins with when it cannot wait, in seconds.
    static let firstSound = 0.35
    var onEnd: () -> Void = {}
    var onPhase: () -> Void = {}
    var onFailure: (LiveFailure, Bool) -> Void = { _, _ in }
    var onClip: (String, [Float]) -> Void = { _, _ in }
    /// The line that is being said, and its sound so far at the normal speed, from pieces that were heard whole.
    private var line = "", lineSound: [Float] = []
    var phase: LivePhase { let all = readers.map(\.voice.phase); return all.contains(.ready) ? .ready : all.contains(.connecting) ? .connecting : .idle }
    private let rate: () -> Double, player: any SoundPlayer, makeReader: (@escaping ([Float]) -> Void) -> any LiveSpeaker
    private var readers: [Reader] = []
    /// Of the current line, then of the lines after it. Those that were played are gone.
    private var now: [Take] = [], later: [Take] = []
    private var isSpeaking = false, isEnding = false, speed = 1.0
    /// The first piece of a line, begun at the normal speed so as not to keep anyone waiting, until all of its sound is there.
    private weak var slowed: Take?
    /// Nothing of the current line has been played yet.
    private var isWaiting = false
    /// Seconds. How long a line may stay without any sound, over all calls and their new tries, before another voice says it; and how long
    /// what was read ahead is kept when nothing follows.
    private let patience: Double, keeping: Double
    private var guarding: Task<Void, Never>?

    init(rate: @escaping () -> Double, player: any SoundPlayer, patience: Double = 5, keeping: Double = 5, reader: @escaping (@escaping ([Float]) -> Void) -> any LiveSpeaker) {
        (self.rate, self.player, self.patience, self.keeping, makeReader) = (rate, player, patience, keeping, reader)
        player.onIdle = { [weak self] in self?.ranDry() }
    }

    /// A call needs a moment before and after each sentence, so it manages little more than half of the normal speed.
    static func calls(for rate: Double) -> Int { min(5, max(2, Int((rate * 1.75).rounded(.up)))) }

    func prepare() {
        while readers.count < Self.calls(for: rate()) { hire() }
        for r in readers.prefix(Self.calls(for: rate())) where r.isUsable && r.take == nil { r.voice.prepare() }
    }
    private func hire() {
        weak var mine: Reader?
        let reader = Reader(makeReader { [weak self] in
            guard let take = mine?.take else { return }
            take.add($0)
            self?.feed()
        })
        mine = reader
        reader.voice.onPhase = { [weak self] in self?.assign(); self?.onPhase() }
        reader.voice.onEnd = { [weak self, weak reader] in
            guard let self, let reader else { return }
            reader.take?.isDone = true
            note(reader, "read")
            (reader.take, reader.misses) = (nil, 0)
            assign()
            feed()
        }
        reader.voice.onFailure = { [weak self, weak reader] why, _ in if let self, let reader { failed(reader, why) } }
        readers.append(reader)
    }

    func speak(_ phrases: [Phrase], rate: Double) {
        player.stop()
        speed = rate
        let old = now + later, text = Self.text(phrases), usual = Self.pieces(text, rate)
        // Somebody waits for the first words, and short pieces are there sooner.
        let isSudden = !old.contains { $0.text == usual.first }
        (now, isSpeaking, isEnding, isWaiting, slowed) = (reuse(old, isSudden ? Self.pieces(text, rate, longest: 2.6) : usual), true, false, true, nil)
        (line, lineSound) = (text, [])
        later = old.filter { o in !now.contains { $0 === o } && o.played == 0 }
        tidy()
        player.begin(rate: rate)
        if now.isEmpty { player.add([0]) }
        prepare()
        assign()
        feed()
        // Every call rests after failing: nobody would read it, so it is said another way at once instead of being waited for.
        if isSpeaking, !readers.prefix(Self.calls(for: speed)).contains(where: \.isUsable) { stop(); return onFailure(.other, true) }
        guarding?.cancel()
        guarding = Task { [weak self, patience] in
            try? await Task.sleep(for: .seconds(patience))
            guard !Task.isCancelled, let self, isSpeaking, isWaiting else { return }
            stop()
            onFailure(.other, true)
        }
    }
    func expect(_ lines: [[Phrase]], rate: Double) {
        guard isSpeaking else { return }
        later = reuse(later, lines.prefix(6).flatMap { Self.pieces(Self.text($0), rate) })
        tidy()
        assign()
    }
    func stop() {
        guarding?.cancel()
        player.stop()
        (line, lineSound) = ("", [])
        (now, later, isSpeaking, isEnding, isWaiting, slowed) = ([], [], false, false, false, nil)
        tidy()
    }
    func close() {
        stop()
        for r in readers { r.voice.close() }
    }

    private func reuse(_ old: [Take], _ texts: [String]) -> [Take] {
        var old = old.filter { $0.played == 0 }
        return texts.map { text in old.firstIndex { $0.text == text }.map { old.remove(at: $0) } ?? Take(text) }
    }
    /// Nobody needs to go on with what is not wanted any more.
    private func tidy() {
        for r in readers { if let take = r.take, !(now + later).contains(where: { $0 === take }) { r.take = nil; r.voice.stop() } }
    }

    private func assign() {
        guard isSpeaking else { return }
        let count = Self.calls(for: speed)
        for take in (now + later).prefix(count + 2) where !take.isDone && !readers.contains(where: { $0.take === take }) {
            guard let r = readers.prefix(count).filter({ $0.take == nil && $0.isUsable && $0.voice.phase == .ready }).min(by: { $0.misses < $1.misses }) else { break }
            r.take = take
            note(r, "reads")
            r.voice.speak([Phrase(text: take.text, isChinese: Phrase.isChinese(take.text))], rate: 1)
        }
        // A call that ended while nothing was to be said, or one more than before.
        if (now + later).contains(where: { !$0.isDone }) { for r in readers.prefix(count) where r.take == nil && r.isUsable && r.voice.phase == .idle { r.voice.prepare() } }
    }

    /// Hands over what may be played. A sentence begins as soon as it will not run out of sound before its end.
    private func feed() {
        guard isSpeaking, !isEnding else { return }
        // All of the first piece is there: the rest of it, and what follows, at the speed that was asked for.
        if let take = slowed, take.isDone { player.setRate(speed); slowed = nil }
        while let take = now.first {
            let has = Double(take.sound.count) / Self.sampleRate
            if take.played == 0 {
                guard !take.sound.isEmpty || take.isDone else { return }
                let isReady = take.isDone || has >= take.length * (1 - 1 / speed) + 0.3
                // Waiting for enough sound to say the whole piece fast would keep the line silent for a second or two. Its sound comes
                // at least as fast as it is said, so at the normal speed it begins at once and never runs out.
                let beginsSlowly = !isReady && isWaiting && speed > 1.01 && has >= Self.firstSound
                guard isReady || beginsSlowly else { return }
                if beginsSlowly { player.setRate(1); slowed = take }
                isWaiting = false
            }
            if take.sound.count > take.played {
                player.add(Array(take.sound[take.played...]))
                take.played = take.sound.count
            }
            guard take.isDone else { return }
            now.removeFirst()
            lineSound += take.sound
            if !now.isEmpty {
                player.add([Float](repeating: 0, count: Int(Self.sampleRate * 0.22)))
                lineSound += [Float](repeating: 0, count: Int(Self.sampleRate * 0.22))
            }
            assign()
        }
        isEnding = true
        if player.isIdle { ranDry() }
    }
    /// From how much of the line's sound was played, and how long it will be.
    func heard() -> Double? {
        guard isSpeaking else { return nil }
        if isWaiting { return 0 }
        let known = lineSound.count + now.reduce(0) { $0 + ($1.isDone ? $1.sound.count : max($1.sound.count, Int($1.length * Self.sampleRate))) } + max(0, now.count - 1) * Int(Self.sampleRate * 0.22)
        return min(1, player.position * Self.sampleRate / Double(max(1, known)))
    }
    private func ranDry() {
        guard isEnding else { return }
        (isEnding, isSpeaking) = (false, false)
        let clip = SentenceTape.trimmed(lineSound)
        if SentenceTape.isHeard(clip) { onClip(line, clip) }
        (line, lineSound) = ("", [])
        // `speak` usually follows at once, with the sentences that are being read already.
        onEnd()
        // Or a moment later, when the hand begins a new sheet first: what was read ahead for it is kept.
        if !isSpeaking {
            guard !later.isEmpty else { return stop() }
            player.stop()
            guarding?.cancel()
            guarding = Task { [weak self, keeping] in
                try? await Task.sleep(for: .seconds(keeping))
                if !Task.isCancelled, let self, !isSpeaking { stop() }
            }
        }
    }

    private func failed(_ r: Reader, _ why: LiveFailure) {
        note(r, "failed, \(why)")
        let take = r.take
        r.take = nil
        r.misses += 1
        // More calls at once than the plan allows look like a limit too. The others go on.
        if why != .other || r.misses > 2 { (r.restsUntil, r.misses) = (.now + (why == .account ? 5 : 600), 0) }
        take?.tries += 1
        let isLost = take.map { $0.tries > 2 || $0.played > 0 } ?? false
        guard isLost || !readers.contains(where: { $0.isUsable && $0.voice.phase != .idle }) else {
            take?.restart()
            return assign()
        }
        let midLine = isSpeaking
        stop()
        if why != .other { for r in readers { r.restsUntil = .distantPast } }
        onFailure(why, midLine)
    }

    private func note(_ r: Reader, _ what: String) {
        #if DEBUG
        let number = readers.firstIndex { $0 === r } ?? -1
        log.append((.now, "call \(number) \(what): \(r.take?.text ?? "nothing")"))
        guard let take = r.take, take.isDone, let folder = ProcessInfo.processInfo.environment["CHALK_DEBUG"], let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(max(1, take.sound.count))) else { return }
        buffer.frameLength = AVAudioFrameCount(take.sound.count)
        for (i, x) in take.sound.enumerated() { buffer.floatChannelData![0][i] = x }
        try? AVAudioFile(forWriting: URL(filePath: folder).appending(path: "take\(100 + log.count).caf"), settings: format.settings).write(from: buffer)
        #endif
    }
    #if DEBUG
    private(set) var log: [(at: Date, text: String)] = []
    /// What each call went through.
    var calls: [(at: Date, text: String)] { readers.enumerated().flatMap { i, r in ((r.voice as? LiveVoice)?.log ?? []).map { ($0.at, "call \(i): \($0.text)") } } }
    #endif

    // MARK: Text

    private static func text(_ phrases: [Phrase]) -> String { phrases.map(\.text).joined(separator: " ") }
    /// Sentences. The faster it goes, the less time there is to wait for a long one, and the less a cut at a comma is heard.
    static func pieces(_ text: String, _ rate: Double, longest: Double? = nil) -> [String] {
        let tokens = NLTokenizer(unit: .sentence), longest = longest ?? (rate < 2 ? 7 : 4)
        tokens.string = text
        var out: [String] = []
        for range in tokens.tokens(for: text.startIndex..<text.endIndex) {
            for piece in cut(text[range].trimmingCharacters(in: .whitespacesAndNewlines), longest) where !Follower(piece).isEmpty {
                // Two or three words alone take as long to ask for as a whole sentence.
                if let last = out.last, Phrase.isChinese(last) == Phrase.isChinese(piece), Follower(last).secondsLeft + Follower(piece).secondsLeft < longest, min(Follower(last).secondsLeft, Follower(piece).secondsLeft) < 1.2 {
                    out[out.count - 1] = last + (Phrase.isChinese(piece) ? "" : " ") + piece
                } else { out.append(piece) }
            }
        }
        return out
    }
    private static func cut(_ text: String, _ longest: Double) -> [String] {
        let all = Follower(text).secondsLeft
        guard all > longest else { return [text] }
        let places = text.indices.filter { i in
            let after = text.index(after: i)
            return after < text.endIndex && (",;:—".contains(text[i]) && text[after].isWhitespace || "，；：".contains(text[i]))
        }
        func off(_ i: String.Index) -> Double { abs(Follower(String(text[...i])).secondsLeft - all / 2) }
        // A few words that are no sentence are sometimes met with silence.
        guard let best = places.min(by: { off($0) < off($1) }), all / 2 - off(best) > 1.4 else { return [text] }
        return cut(String(text[...best]), longest) + cut(text[text.index(after: best)...].trimmingCharacters(in: .whitespaces), longest)
    }
}

/// At the normal speed one call says everything as it comes, which sounds best. Anything faster takes several.
final class PacedVoice: LiveSpeaker, KeepsSound {
    var onEnd: () -> Void = {}
    var onClip: (String, [Float]) -> Void = { _, _ in } { didSet { for v in [normal, fast] { (v as? KeepsSound)?.onClip = { [weak self] in self?.onClip($0, $1) } } } }
    var onPhase: () -> Void = {}
    var onFailure: (LiveFailure, Bool) -> Void = { _, _ in }
    private let normal: any LiveSpeaker, fast: any LiveSpeaker, rate: () -> Double
    private var speaking: (any LiveSpeaker)?
    /// Only what is played here can sound like somebody else.
    private var chosen: any LiveSpeaker { rate() > 1.01 || Speaking.cents != 0 ? fast : normal }
    init(normal: any LiveSpeaker, fast: any LiveSpeaker, rate: @escaping () -> Double) {
        (self.normal, self.fast, self.rate) = (normal, fast, rate)
        for voice in [normal, fast] {
            voice.onEnd = { [weak self] in self?.onEnd() }
            voice.onPhase = { [weak self, weak voice] in if let self, chosen === voice { onPhase() } }
            voice.onFailure = { [weak self, weak voice] in if let self, chosen === voice || speaking === voice { onFailure($0, $1) } }
        }
    }
    var phase: LivePhase { chosen.phase }
    #if DEBUG
    var log: [(at: Date, text: String)] { ((normal as? LiveVoice)?.log ?? []) + ((fast as? FastVoice).map { $0.log + $0.calls } ?? []) }
    #endif
    func prepare() { chosen.prepare() }
    func speak(_ phrases: [Phrase], rate: Double) {
        let voice = chosen
        if speaking !== voice { speaking?.stop() }
        speaking = voice
        voice.speak(phrases, rate: rate)
    }
    func expect(_ lines: [[Phrase]], rate: Double) { if speaking === chosen { speaking?.expect(lines, rate: rate) } }
    func stop() { speaking?.stop(); speaking = nil }
    func close() { normal.close(); fast.close(); speaking = nil }
    func heard() -> Double? { speaking?.heard() }
}

/// Who speaks now, as it is heard: the same voice, deeper for a bear and higher for a mouse.
enum Speaking {
    /// In hundredths of a semitone, for the sentence that begins next.
    static var cents = 0.0
    /// The player that is heard.
    fileprivate(set) static weak var player: StretchPlayer?
    /// How loud it is just now, from 0 to 1. Nil when only the voice itself knows.
    static var level: Double? { player?.level }
}

/// Plays sound at any speed, at its own pitch.
protocol SoundPlayer: AnyObject {
    /// All that was added has been heard.
    var onIdle: () -> Void { get set }
    var isIdle: Bool { get }
    func begin(rate: Double)
    /// Changes the speed of what is playing and what follows.
    func setRate(_ rate: Double)
    func add(_ samples: [Float])
    func stop()
    /// Seconds of the sound given since `begin` that were played, at the normal speed.
    var position: Double { get }
}
extension SoundPlayer { var position: Double { 0 } }

final class StretchPlayer: SoundPlayer {
    var onIdle: () -> Void = {}
    var isIdle: Bool { waiting.isEmpty }
    private let engine = AVAudioEngine(), node = AVAudioPlayerNode(), pitch = AVAudioUnitTimePitch()
    private let format = AVAudioFormat(standardFormatWithSampleRate: FastVoice.sampleRate, channels: 1)!
    private var waiting: [(id: Int, buffer: AVAudioPCMBuffer)] = [], next = 0
    /// Nothing was played since `begin`.
    private var isFresh = false

    /// `volume` 0 plays everything without a sound, for trying it out.
    init(volume: Float = 1) {
        engine.attach(node)
        engine.attach(pitch)
        engine.connect(node, to: pitch, format: format)
        engine.connect(pitch, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = volume
        #if DEBUG
        if let folder = ProcessInfo.processInfo.environment["CHALK_DEBUG"], volume == 0 {
            let file = URL(filePath: folder).appending(path: "voice.caf")
            Self.record(pitch, try? AVAudioFile(forWriting: file, settings: pitch.outputFormat(forBus: 0).settings))
        }
        #endif
        NotificationCenter.default.addObserver(self, selector: #selector(outputChanged), name: .AVAudioEngineConfigurationChange, object: engine)
    }
    #if DEBUG
    private nonisolated static func record(_ node: AVAudioNode, _ file: AVAudioFile?) {
        node.installTap(onBus: 0, bufferSize: 4096, format: nil) { buffer, _ in try? file?.write(from: buffer) }
    }
    #endif
    func setRate(_ rate: Double) { pitch.rate = Float(rate) }
    /// From the first real sound on, and never more than was given: waiting for sound is not hearing it.
    var position: Double {
        guard node.isPlaying, let origin, let now = node.lastRenderTime, let at = node.playerTime(forNodeTime: now) else { return 0 }
        return min(Double(at.sampleTime - origin), Double(given)) / format.sampleRate
    }
    /// Where on the node's clock the first real sound was given, and how much was given since.
    private var origin: AVAudioFramePosition?, given = 0
    /// All of the sentence so far, to know how loud it is where it is heard.
    private var heardSound: [Float] = []
    fileprivate var level: Double? {
        guard node.isPlaying, origin != nil, !waiting.isEmpty else { return nil }
        return Loudness.level(heardSound, at: position)
    }
    private var clock: AVAudioFramePosition { node.lastRenderTime.flatMap { node.playerTime(forNodeTime: $0) }?.sampleTime ?? 0 }
    func begin(rate: Double) {
        // Its clock starts again, for `position`.
        waiting = []
        node.stop()
        (origin, given) = (nil, 0)
        pitch.rate = Float(rate)
        pitch.pitch = Float(Speaking.cents)
        (heardSound, Speaking.player) = ([], self)
        isFresh = true
        play()
    }
    @discardableResult private func play() -> Bool {
        if !engine.isRunning { do { try engine.start() } catch { return false } }
        node.play()
        return true
    }
    func add(_ samples: [Float]) {
        // Without sound out, nothing would ever be played back: it counts as heard, so that the line ends instead of waiting for ever.
        if !engine.isRunning, !play() {
            if waiting.isEmpty { DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { if self?.waiting.isEmpty == true { self?.onIdle() } } } }
            return
        }
        // The first real sound of a sentence, not the silence that stands for nothing to say.
        if isFresh, samples.count > 1 { isFresh = false; VoiceOnset.mark(); origin = clock }
        if origin != nil { given += samples.count; heardSound += samples }
        guard !samples.isEmpty, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
        buffer.frameLength = buffer.frameCapacity
        samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
        next += 1
        waiting.append((next, buffer))
        schedule(next, buffer)
    }
    private func schedule(_ id: Int, _ buffer: AVAudioPCMBuffer) { Self.schedule(node, buffer) { [weak self] in self?.heard(id) } }
    /// The answer comes on another thread.
    private nonisolated static func schedule(_ node: AVAudioPlayerNode, _ buffer: AVAudioPCMBuffer, _ done: @escaping @MainActor () -> Void) {
        node.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in DispatchQueue.main.async { MainActor.assumeIsolated { done() } } }
    }
    private func heard(_ id: Int) {
        // Also called for what was thrown away.
        guard let i = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: i)
        if waiting.isEmpty { onIdle() }
    }
    func stop() {
        waiting = []
        node.stop()
        engine.pause()
    }
    /// Other headphones, for example. What was not heard yet is handed over again.
    @objc private nonisolated func outputChanged() {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.resume() } }
    }
    private func resume() {
        guard !waiting.isEmpty else { return }
        let old = waiting
        waiting = []
        node.stop()
        for (_, buffer) in old { next += 1; waiting.append((next, buffer)); schedule(next, buffer) }
        play()
    }
}

/// How far a mouth is open for what is said.
nonisolated enum Loudness {
    /// From 0 to 1, from a twentieth of a second of the sound.
    static func level(_ sound: [Float], at time: Double) -> Double {
        let n = Int(FastVoice.sampleRate * 0.05), from = Int(time * FastVoice.sampleRate) - n / 2, all = max(0, from)..<min(sound.count, from + n)
        guard all.lowerBound < all.upperBound else { return 0 }
        let loud = Double((sound[all].reduce(0) { $0 + $1 * $1 } / Float(all.count)).squareRoot())
        return min(1, max(0, loud - 0.008) * 9)
    }
    /// The same sentence as somebody else would say it, for a movie. Itself when that cannot be made.
    @MainActor static func pitched(_ sound: [Float], _ cents: Double) -> [Float] {
        guard cents != 0, !sound.isEmpty, let format = AVAudioFormat(standardFormatWithSampleRate: FastVoice.sampleRate, channels: 1) else { return sound }
        let engine = AVAudioEngine(), node = AVAudioPlayerNode(), pitch = AVAudioUnitTimePitch(), tail = Int(FastVoice.sampleRate * 0.15)
        pitch.pitch = Float(cents)
        engine.attach(node); engine.attach(pitch)
        engine.connect(node, to: pitch, format: format); engine.connect(pitch, to: engine.mainMixerNode, format: format)
        guard (try? engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)) != nil, let input = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(sound.count + tail)), let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096), (try? engine.start()) != nil else { return sound }
        input.frameLength = input.frameCapacity
        for i in 0..<sound.count + tail { input.floatChannelData![0][i] = i < sound.count ? sound[i] : 0 }
        node.scheduleBuffer(input, completionHandler: nil)
        node.play()
        var made: [Float] = []
        // The effect needs a moment before anything comes out of it.
        let late = Int(pitch.latency * FastVoice.sampleRate)
        while made.count < sound.count + late {
            guard (try? engine.renderOffline(min(4096, AVAudioFrameCount(sound.count + late - made.count)), to: out)) == .success, out.frameLength > 0 else { break }
            made += UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength))
        }
        engine.stop()
        return made.count > late + sound.count / 2 ? Array(made.dropFirst(late)) : sound
    }
}

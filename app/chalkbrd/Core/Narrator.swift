import AVFoundation
import Observation

/// A stretch of text in one language, because one voice cannot read both.
nonisolated struct Phrase: Equatable {
    var text: String
    var isChinese: Bool

    /// A title and what is said about it.
    static func make(_ title: String, _ body: String = "") -> [Phrase] {
        var out: [Phrase] = []
        for (i, text) in [title, body].map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }).enumerated() where !text.isEmpty {
            let chinese = isChinese(text), open = i == 0 && text.last?.isPunctuation != true || text.last == ")" || text.last == "）"
            let sentence = open ? text + (chinese ? "。" : ".") : text
            if out.last?.isChinese == chinese { out[out.count - 1].text += (chinese ? "" : " ") + sentence } else { out.append(Phrase(text: sentence, isChinese: chinese)) }
        }
        return out
    }
    static func isChinese(_ text: String) -> Bool {
        let han = text.unicodeScalars.count { (0x3400...0x9fff).contains($0.value) }
        return han * 4 > text.unicodeScalars.count { $0.properties.isAlphabetic }
    }
}

protocol Voice: AnyObject {
    /// Called when all of it was spoken, never after `stop`.
    var onEnd: () -> Void { get set }
    /// 1 is the normal speed.
    func speak(_ phrases: [Phrase], rate: Double)
    func stop()
    /// Something will be said soon. A voice that needs a moment to get ready uses the time until then.
    func prepare()
    /// Getting ready will not change anything any more: `speak` would begin at once.
    var isReady: Bool { get }
    /// What will probably be said right after the current text, for voices that can join the two. `speak` still has to follow.
    func expect(_ lines: [[Phrase]], rate: Double)
    /// Nothing will be said for now, so nothing has to be kept ready.
    func standDown()
    /// Something has changed that may have kept the voice from working.
    func retry()
    /// The app is about to quit.
    func close()
    /// The share of the current sentence that has been heard, from 0 to 1, if the voice can tell.
    func heard() -> Double?
}
extension Voice {
    func prepare() {}
    var isReady: Bool { true }
    func expect(_ lines: [[Phrase]], rate: Double) {}
    func standDown() { stop() }
    func retry() {}
    func close() { stop() }
    func heard() -> Double? { nil }
}

/// When a voice was last heard to begin a sentence, whichever voice it was. The pen waits for it.
enum VoiceOnset {
    static var last = Date.distantPast
    /// A sentence that was sent ahead began before it was asked for, while the one before was still ending.
    static var ahead = Date.distantPast
    static func mark(ahead early: Bool = false) { if early { ahead = .now } else { last = .now } }
}

/// Says one sentence after the other.
@Observable final class Narrator {
    struct Line: Equatable {
        var phrases: [Phrase], tag = 0
        /// Who says it sounds so much higher or deeper.
        var cents = 0.0
        init(_ text: String, tag: Int = 0, cents: Double = 0) { (phrases, self.tag, self.cents) = (Phrase.make("", text), tag, cents) }
        var text: String { phrases.map(\.text).joined(separator: " ") }
    }
    private(set) var current: Line?
    private(set) var queue: [Line] = []
    @ObservationIgnored private let voice: any Voice
    @ObservationIgnored var rate: () -> Double = { 1 }
    @ObservationIgnored var isAllowed: () -> Bool = { true }
    /// A sentence was said to its end.
    @ObservationIgnored var onSaid: (Line) -> Void = { _ in }
    #if DEBUG
    @ObservationIgnored private(set) var log: [(at: Date, text: String)] = []
    #endif
    init(voice: any Voice) {
        self.voice = voice
        voice.onEnd = { [weak self] in self?.ended() }
    }
    var isSpeaking: Bool { current != nil }
    /// Something will be said soon.
    func prepare() { if isAllowed() { voice.prepare() } }
    func heard() -> Double? { current == nil ? nil : voice.heard() }
    func retryVoice() { voice.retry() }
    /// After what is being said.
    /// `isAsked`: somebody wants to hear it, also when nothing is said by itself.
    func add(_ line: Line, isAsked: Bool = false) {
        guard isAsked || isAllowed(), !line.phrases.isEmpty else { return }
        if current == nil { start(line) } else { queue.append(line); foresee() }
    }
    func stop() {
        queue = []
        guard current != nil else { return }
        current = nil
        voice.stop()
    }
    /// What waits is not said; what is being said goes on to its end.
    func clear() { queue = [] }
    func standDown() { stop(); voice.standDown() }
    func close() { stop(); voice.close() }
    private func start(_ line: Line) {
        current = line
        #if DEBUG
        log.append((.now, line.text))
        #endif
        Speaking.cents = line.cents
        voice.speak(line.phrases, rate: rate())
        foresee()
    }
    /// A voice that knows the next sentence goes on with it without a gap.
    private func foresee() { if current != nil, !queue.isEmpty { voice.expect(queue.map(\.phrases), rate: rate()) } }
    private func ended() {
        guard let done = current else { return }
        current = nil
        onSaid(done)
        guard current == nil, !queue.isEmpty else { return }
        let next = queue.removeFirst()
        if isAllowed() { start(next) } else { queue = [] }
    }
}

/// What macOS lets every app use: none of Siri's voices. For when nothing else works.
final class PlainVoice: NSObject, Voice, AVSpeechSynthesizerDelegate {
    var onEnd: () -> Void = {}
    private var synthesizer: AVSpeechSynthesizer?
    private var last: ObjectIdentifier?
    private var voices: [Bool: AVSpeechSynthesisVoice] = [:]
    /// Letters of the whole text, and how many of them were begun.
    private var total = 0, begun = 0, before: [ObjectIdentifier: Int] = [:]

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(voicesChanged), name: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil)
    }
    /// The notification may come on any thread.
    @objc private nonisolated func voicesChanged() { Task { @MainActor in voices = [:] } }

    func speak(_ phrases: [Phrase], rate: Double) {
        stop()
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = self
        self.synthesizer = synthesizer
        let all = phrases.map { phrase in
            let u = AVSpeechUtterance(string: phrase.text)
            u.voice = voice(chinese: phrase.isChinese)
            u.rate = Self.rate(rate)
            u.pitchMultiplier = Float(min(2, max(0.5, pow(2, Speaking.cents / 1200))))
            return u
        }
        all.last?.postUtteranceDelay = 0.25
        last = all.last.map(ObjectIdentifier.init)
        (total, begun, before) = (phrases.reduce(0) { $0 + $1.text.utf16.count }, 0, [:])
        var sum = 0
        for u in all { before[ObjectIdentifier(u)] = sum; sum += u.speechString.utf16.count }
        for u in all { synthesizer.speak(u) }
    }
    /// The next text gets a new synthesizer, so nothing left over from this one can reach it.
    func stop() {
        last = nil
        synthesizer?.delegate = nil
        synthesizer?.stopSpeaking(at: .immediate)
        synthesizer = nil
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) { Task { @MainActor in VoiceOnset.mark() } }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { ended(ObjectIdentifier(utterance)) }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange, utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance), end = range.location + range.length
        Task { @MainActor in if let start = before[id] { begun = max(begun, start + end) } }
    }
    func heard() -> Double? { last == nil || total == 0 ? nil : min(1, Double(begun) / Double(total)) }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { ended(ObjectIdentifier(utterance)) }
    private nonisolated func ended(_ id: ObjectIdentifier) {
        Task { @MainActor in
            guard id == last else { return }
            last = nil
            onEnd()
        }
    }

    /// The system's scale is not a factor. Measured with Siri's voice and an old one, which agree.
    static func rate(_ factor: Double) -> Float {
        let known = [(1.0, 0.5), (1.29, 0.55), (1.59, 0.6), (2.11, 0.7), (2.8, 0.8), (4.04, 1.0)]
        let f = min(4, max(1, factor)), i = known.lastIndex { $0.0 <= f }!
        let (a, b) = (known[i], known[i + 1])
        return Float(a.1 + (f - a.0) / (b.0 - a.0) * (b.1 - a.1))
    }

    // MARK: Which voice

    private func voice(chinese: Bool) -> AVSpeechSynthesisVoice? {
        if let known = voices[chinese] { return known }
        let found = Self.usual(chinese: chinese)
        voices[chinese] = found
        return found
    }
    static func usual(chinese: Bool) -> AVSpeechSynthesisVoice? {
        let current = AVSpeechSynthesisVoice.currentLanguageCode()
        return AVSpeechSynthesisVoice(language: chinese ? "zh-CN" : current.hasPrefix("en-") ? current : "en-US")
    }
}

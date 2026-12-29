import Foundation

/// ChatGPT's voice when it can be had, and otherwise the one of this Mac, without a word about it. The two never take turns within one explanation.
final class NaturalVoice: Voice, KeepsSound {
    private enum Choice { case live, mac }

    var onEnd: () -> Void = {}
    var onClip: (String, [Float]) -> Void = { _, _ in } {
        // Only the voice that was chosen: what the Mac said while ChatGPT could not be reached would come back in the wrong voice.
        didSet {
            (live as? KeepsSound)?.onClip = { [weak self] in if let self, isWanted() { onClip($0, $1) } }
            (mac as? KeepsSound)?.onClip = { [weak self] in if let self, !isWanted() { onClip($0, $1) } }
        }
    }
    /// What was said by another voice than the one that is wanted now must not be heard again.
    var onVoiceChanged: () -> Void = {}
    private let live: any LiveSpeaker, mac: any Voice
    /// Whether the user wants ChatGPT's voice.
    private let isWanted: () -> Bool
    private let patience: Duration, pause: TimeInterval
    /// Which voice speaks from now on, until `prepare` is called again.
    private var choice: Choice?
    /// Who says the current line. Nobody while it waits.
    private var speaking: Choice?
    private var line: (phrases: [Phrase], rate: Double)?
    private var waiting: Task<Void, Never>?
    /// Something is about to be said, so a call is worth another try.
    private var isPrepared = false, isClosed = false
    private var blocked = Date.distantPast
    /// Failures since it last said something. One alone means little: a call sometimes just does not come about.
    private var misses = 0
    private static let tries = 3

    /// `patience` is how long the first line waits for a call that is just being made, and `pause` how long there is no new try after several failures.
    init(live: any LiveSpeaker, mac: any Voice, patience: Duration = .seconds(4.5), pause: TimeInterval = 600, isWanted: @escaping () -> Bool) {
        (self.live, self.mac, self.patience, self.pause, self.isWanted) = (live, mac, patience, pause, isWanted)
        live.onEnd = { [weak self] in self?.ended(.live) }
        mac.onEnd = { [weak self] in self?.ended(.mac) }
        live.onPhase = { [weak self] in self?.phaseChanged() }
        live.onFailure = { [weak self] in self?.failed($0, $1) }
    }

    #if DEBUG
    /// Which voice began and ended when, for `spoken`.
    private var log: [(at: Date, text: String)] = []
    var history: [(at: Date, text: String)] { log + ((live as? PacedVoice)?.log ?? []) }
    #endif

    private var mayTry: Bool { !isClosed && isWanted() && blocked < .now }
    var isReady: Bool { !mayTry || live.phase != .connecting }

    func prepare() {
        choice = nil
        isPrepared = true
        // It may have failed once, for example while a voice was still being downloaded.
        mac.prepare()
        if mayTry { live.prepare() }
    }

    func speak(_ phrases: [Phrase], rate: Double) {
        stop()
        guard !isClosed else { return }
        line = (phrases, rate)
        if !isWanted() { choice = .mac }
        if choice == .mac || !mayTry { return say(with: .mac) }
        // With much old text left it makes a new call, and that is waited for like any other.
        if live.phase == .ready { live.prepare() }
        if live.phase == .ready { return say(with: .live) }
        if live.phase == .idle { live.prepare() }
        // No call could begin: the Mac says it, rather than nothing at all.
        guard live.phase == .connecting else { return say(with: .mac) }
        waiting = Task {
            try? await Task.sleep(for: patience)
            if !Task.isCancelled { say(with: .mac) }
        }
    }
    private func say(with new: Choice) {
        waiting?.cancel()
        waiting = nil
        guard let line else { return }
        (choice, speaking, isPrepared) = (new, new, false)
        #if DEBUG
        log.append((.now, "\(new) speaks: \(line.phrases.map(\.text).joined(separator: " "))"))
        #endif
        (new == .live ? live : mac).speak(line.phrases, rate: line.rate)
    }

    func expect(_ lines: [[Phrase]], rate: Double) {
        switch speaking {
        case .live: live.expect(lines, rate: rate)
        case .mac: mac.expect(lines, rate: rate)
        case nil: break
        }
    }

    func stop() {
        waiting?.cancel()
        waiting = nil
        guard line != nil else { return }
        (line, speaking) = (nil, nil)
        live.stop()
        mac.stop()
    }
    func standDown() {
        stop()
        isPrepared = false
        live.close()
    }
    func close() {
        isClosed = true
        standDown()
        mac.close()
    }

    /// The setting is another one, which is also a reason to try again.
    func settingChanged() {
        onVoiceChanged()
        retry()
        choice = nil
        guard !isWanted() else { return }
        live.close()
        // The sentence it was in the middle of, or that was waiting for it.
        if line != nil, speaking != .mac { say(with: .mac) }
    }

    /// Another speed may need other calls.
    func speedChanged() { if mayTry, choice != .mac, line != nil || live.phase != .idle { live.prepare() } }

    func retry() { (blocked, misses) = (.distantPast, 0) }
    /// Nothing while it waits for a call.
    func heard() -> Double? { speaking.map { $0 == .live ? live.heard() : mac.heard() } ?? (line == nil ? nil : 0) }

    private func ended(_ who: Choice) {
        guard speaking == who else { return }
        #if DEBUG
        log.append((.now, "\(who) ended"))
        #endif
        if who == .live { misses = 0 }
        (line, speaking) = (nil, nil)
        onEnd()
    }
    private func phaseChanged() {
        if waiting != nil, live.phase == .ready { say(with: .live) }
    }
    private func failed(_ why: LiveFailure, _ midLine: Bool) {
        #if DEBUG
        log.append((.now, "failed: \(why), in a line: \(midLine)"))
        #endif
        // Nobody can do anything about a limit but wait, and that takes longer than one use of the app.
        switch why {
        // Plans count in hours, and the app can stay open for days.
        case .usageLimit: blocked = max(blocked, .now + 6 * pause)
        // Nothing to wait for: the next question simply asks again.
        case .account: break
        case .other:
            misses += 1
            if misses >= Self.tries {
                blocked = max(blocked, .now + pause)
                misses = 0
            } else if !midLine, mayTry, waiting != nil || isPrepared {
                // Nothing was lost yet. A line that waits goes on waiting, and the next one may find the voice ready.
                return live.prepare()
            }
        }
        isPrepared = false
        // Nothing of the sentence was heard, or only the beginning: then it is said again, so that it makes sense.
        if waiting != nil || midLine, speaking != .mac { say(with: .mac) } else { choice = .mac }
    }
}

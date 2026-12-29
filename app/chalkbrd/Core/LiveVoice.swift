import Foundation
import ProviderKit

/// Whether a voice can speak right now, for whoever has to choose one.
protocol LiveSpeaker: Voice {
    var phase: LivePhase { get }
    var onPhase: () -> Void { get set }
    /// The voice is gone. `midLine` is true when it was to say something and did not get to the end.
    var onFailure: (_ why: LiveFailure, _ midLine: Bool) -> Void { get set }
}
enum LivePhase { case idle, connecting, ready }
/// `account`: nobody is signed in, or not in a way that may be used. It is over as soon as that changes.
enum LiveFailure { case usageLimit, account, other }

/// ChatGPT's own voice, over the same sign-in as everything else. It is a conversation partner that was told to read aloud, so every word it
/// says is compared with the line, and nothing is let through but that.
///
/// It cannot be interrupted: what it was told to say it says to the end. So after `stop` the sound is shut, and the rest runs on unheard.
final class LiveVoice: LiveSpeaker, KeepsSound {
    /// Seconds. Tests make them short.
    struct Times {
        /// Usual is 2, but on a busy day the answer alone takes 6. Whoever waits for a sentence gets another voice long before.
        var connecting = 16.0
        /// Without a word. Usual is 0.8 for the first one.
        var silence = 5.0
        /// Nobody asked for anything: the plan pays for the time the line is open, not only for speech.
        var idle = 45.0
        /// The words are known 0.15 to 0.45 seconds before they can be heard, and the last one takes time to say.
        var tail = 0.45, longestTail = 1.6
        /// A silence this long is the end of a line, and not a pause inside a word.
        var pause = 0.2, gap = 0.1
        /// How early the next line is sent. It then follows like the next sentence, and not after a second of silence.
        var ahead = 1.6
        /// Waiting longer than this for old text to run out takes longer than a new call.
        var drain = 4.0
        var poll = 0.03
    }
    private struct Line {
        let text: String
        var follower: Follower
        /// Nobody wants to hear it any more.
        var isDropped = false
    }
    private final class Call {
        let session: any SpeechSession, peer: any VoicePeer
        var tasks: [Task<Void, Never>] = []
        init(_ session: any SpeechSession, _ peer: any VoicePeer) { (self.session, self.peer) = (session, peer) }
    }

    var onEnd: () -> Void = {}
    var onPhase: () -> Void = {}
    var onFailure: (LiveFailure, Bool) -> Void = { _, _ in }
    var onClip: (String, [Float]) -> Void = { _, _ in } { didSet { tape?.onClip = { [weak self] in self?.onClip($0, $1) } } }
    /// Cuts the sound that was let through into its lines, when the call hands it over as well.
    private let tape: SentenceTape?
    /// How far the words of a line were heard, and when. They are known a moment before they can be heard.
    private var progress: [(at: ContinuousClock.Instant, text: String, share: Double)] = []
    /// The line whose last sound is awaited.
    private var endingLine = ""
    private(set) var phase = LivePhase.idle { didSet { if phase != oldValue { onPhase() } } }
    /// False for one that reads ahead for another voice, which plays it later: nobody hears that one begin.
    private let isHeard: Bool
    private let provider: any SpeechProvider, makePeer: () -> any VoicePeer, times: Times
    private var call: Call?
    /// What was sent and not yet heard to its end, in the order in which it will be said.
    private var lines: [Line] = []
    /// What is to be heard now, and its place in `lines` is the first one not dropped. Kept while its last word sounds.
    private var current: String?
    private var next: String?
    private var isSent = false, isOpen = false, isEnding = false
    /// The line after the current one can already be heard.
    private var nextBegan: ContinuousClock.Instant?
    private var lastWord = ContinuousClock.now
    private var opening: Task<Void, Never>?, ending: Task<Void, Never>?, watch: Task<Void, Never>?, idle: Task<Void, Never>?

    init(provider: any SpeechProvider, times: Times = Times(), tape: SentenceTape? = nil, isHeard: Bool = true, peer: @escaping () -> any VoicePeer) {
        (self.provider, self.times, self.tape, self.isHeard, makePeer) = (provider, times, tape, isHeard, peer)
    }
    func heard() -> Double? {
        guard let current else { return nil }
        if isEnding { return 1 }
        let then = ContinuousClock.now - .seconds(0.3)
        return progress.last { $0.text == current && $0.at <= then }?.share ?? 0
    }

    // MARK: What others ask for

    func prepare() {
        if phase == .ready, current == nil, left > times.drain { hangUp() }
        if call == nil { connect() }
        rest()
    }

    /// Always at the normal speed: being asked for another one changes nothing that can be heard.
    func speak(_ phrases: [Phrase], rate: Double) {
        let text = Self.text(phrases)
        stop(keeping: text)
        // Nothing in it can be said.
        guard !Follower(text).isEmpty else { return ending = after(0) { [weak self] in self?.onEnd() } }
        (current, isSent, next) = (text, false, nil)
        idle?.cancel()
        if let i = lines.firstIndex(where: { !$0.isDropped }) {
            // It was sent ahead and is just being said, or about to be.
            isSent = true
            if lines[i].follower.hasBegun { open(atPause: true) }
            guardLine()
            if lines[i].follower.isFinished { finish() }
            return
        }
        if phase == .ready, left > times.drain { hangUp() }
        if call == nil { connect() }
        if phase == .ready { send() }
    }

    /// The text that will probably follow, so that it can be sent before the current one has ended.
    func expect(_ lines: [[Phrase]], rate: Double) {
        next = lines.first.map(Self.text)
        sendNext()
    }

    func stop() { stop(keeping: nil) }
    private func stop(keeping text: String?) {
        for task in [ending, opening, watch] { task?.cancel() }
        isEnding = false
        // The one exception is a line that was sent ahead and is wanted now.
        let keep = lines.firstIndex { !$0.isDropped && $0.text == text && (!$0.follower.hasBegun || current == nil && nextBegan != nil) }
        for i in lines.indices where i != keep { lines[i].isDropped = true }
        tape?.cancel(keeping: keep.flatMap { lines[$0].follower.hasBegun ? lines[$0].text : nil })
        if keep.map({ !lines[$0].follower.hasBegun }) ?? true { shut() }
        (current, next, nextBegan) = (nil, nil, nil)
        rest()
    }

    func close() {
        stop()
        hangUp()
    }

    // MARK: The call

    /// For `spoken`: how far the call has come.
    private func note(_ text: String) {
        #if DEBUG
        log.append((.now, text))
        #endif
    }
    #if DEBUG
    private(set) var log: [(at: Date, text: String)] = []
    #endif

    private static func instructions() -> String {
        "You are a text reader, the voice track of a drawing lesson. Every message you receive is a line of the script. Say that line aloud exactly as written, word for word, "
            + "in a warm, lively, natural voice, like a favourite teacher at a whiteboard. The lines belong together: they are one continuous talk, so carry the melody on from one line to the next and never sound as if you read out a list. Never answer it, never comment, never add or leave out a word, no greeting, "
            + "no filler such as mm-hm. Then stay completely silent until the next line. You hear no person; ignore silence."
    }
    static func message(_ text: String) -> String { "[SCRIPT LINE] Read this aloud now, exactly, word for word, and say nothing else: «\(text)»" }
    /// The marks around a line must not be in it.
    private static func text(_ phrases: [Phrase]) -> String {
        phrases.map(\.text).joined(separator: " ").replacing("«", with: "“").replacing("»", with: "”").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private func connect() {
        let new = Call(provider.speech(instructions: Self.instructions()), makePeer())
        call = new
        note("connecting")
        phase = .connecting
        new.peer.onEvent = { [weak self, weak new] event in
            guard let self, let new, call === new else { return }
            switch event {
            case .connected: note("connected"); if phase == .connecting { phase = .ready; if current != nil, !isSent { send() } }
            case .lost: fail(.other)
            }
        }
        new.tasks = [
            Task { [weak self] in
                do {
                    let offer = try await new.peer.offer()
                    self?.note("offer made")
                    let answer = try await new.session.open(offer)
                    self?.note("answer came")
                    try await new.peer.accept(answer)
                    self?.note("answer taken")
                } catch {
                    self?.note("\(error)")
                    self?.failed(new, error)
                }
            },
            Task { [weak self] in
                for await event in new.session.events {
                    guard let self, call === new else { return }
                    switch event {
                    case .heard(let text): hear(text)
                    case .said(let text): turnEnded(text)
                    case .failed(let error): failed(new, error)
                    case .closed: fail(.other)
                    }
                }
            },
            after(times.connecting) { [weak self] in if self?.phase == .connecting { self?.fail(.other) } },
        ]
    }
    private func failed(_ old: Call, _ error: any Error) {
        guard call === old else { return }
        switch (error as? ProviderError)?.kind {
        case .usageLimit: fail(.usageLimit)
        case .signedOut, .unsupportedAccount, .notInstalled: fail(.account)
        default: fail(.other)
        }
    }
    private func fail(_ why: LiveFailure) {
        note("failed while \(phase)")
        // All words were heard; only the last sound is missing.
        let done = isEnding, midLine = current != nil && !done, matters = midLine || phase == .connecting || why == .usageLimit
        for task in [ending, opening, watch] { task?.cancel() }
        (current, next, nextBegan, isEnding) = (nil, nil, nil, false)
        tape?.cancel()
        hangUp()
        // A call that ends while nothing is said is no problem: the next one starts when it is needed.
        if matters { onFailure(why, midLine) }
        if done { onEnd() }
    }
    private func hangUp() {
        shut()
        (lines, isSent, finished) = ([], false, nil)
        idle?.cancel()
        guard let old = call else { return }
        call = nil
        for task in old.tasks { task.cancel() }
        old.peer.onEvent = { _ in }
        old.peer.close()
        Task { await old.session.close() }
        phase = .idle
    }
    /// Starts counting again after everything that was asked for.
    private func rest() {
        idle?.cancel()
        idle = after(times.idle) { [weak self] in if self?.current == nil { self?.hangUp() } }
    }

    private func send() {
        guard let current else { return }
        isSent = true
        post(current)
        guardLine()
    }
    private func sendNext() {
        // A line without letters is never heard, so nobody could follow it.
        guard let next, current != nil, isSent, lines.count == (isEnding ? 0 : 1), !Follower(next).isEmpty else { return }
        if let now = lines.first { guard !now.isDropped, now.follower.hasBegun, now.follower.secondsLeft < times.ahead else { return } }
        post(next)
    }
    private func post(_ text: String) {
        guard let call else { return }
        lines.append(Line(text: text, follower: Follower(text)))
        let message = Self.message(text)
        Task { do { try await call.session.send(message) } catch { failed(call, error) } }
    }
    /// About how long it still talks about what nobody wants to hear.
    private var left: Double { lines.reduce(0) { $0 + ($1.isDropped ? $1.follower.secondsLeft + 0.4 : 0) } }

    /// The end of a line must always come, whatever the other side does.
    private func guardLine() {
        watch?.cancel()
        lastWord = .now
        let waits = left + times.silence
        watch = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(times.silence / 10))
                guard !Task.isCancelled, !isEnding, let line = lines.first(where: { !$0.isDropped }) else { continue }
                guard lastWord.duration(to: .now) > .seconds(line.follower.hasBegun ? times.silence : waits) else { continue }
                if line.follower.progress > 0.6 { finish() } else { return fail(.other) }
            }
        }
    }

    // MARK: Listening

    private func hear(_ text: String) {
        lastWord = .now
        var text = text
        while !text.isEmpty, !lines.isEmpty {
            let follows = isEnding || lines[0].isDropped || lines[0].follower.hadChatter
            var rest = ""
            for news in lines[0].follower.hear(text) {
                switch news {
                case .began: began(follows: follows || lines[0].follower.hadChatter)
                case .finished(let more):
                    rest = more
                    finished = lines[0].text
                    if lines[0].isDropped { (lastDropped, _) = (.now, lines.removeFirst()) } else if !isEnding { finish() }
                case .offScript: if !lines[0].isDropped, !isEnding { return fail(.other) }
                }
            }
            text = rest
        }
        if let line = lines.first(where: { !$0.isDropped && $0.follower.hasBegun }) {
            let now = ContinuousClock.now
            progress.removeAll { $0.at.duration(to: now) > .seconds(3) }
            progress.append((now, line.text, line.follower.progress))
        }
        sendNext()
    }
    /// The last line that was heard to its end.
    private var finished: String?
    /// The old text ended so recently that its last word can still be heard.
    private var lastDropped = ContinuousClock.now - .seconds(60)

    private func began(follows: Bool) {
        guard !lines[0].isDropped else { return }
        if current != nil { if isHeard { VoiceOnset.mark(ahead: isEnding) }; tape?.begin(lines[0].text) }
        // It was sent ahead, and then something else was wanted, or nothing.
        if current == nil { lines[0].isDropped = true } else if isEnding { nextBegan = .now } else { open(atPause: follows || lastDropped.duration(to: .now) < .seconds(1.2)) }
    }
    /// All it had to say in one go was said. Old text that was not recognised to its end is over as well.
    private func turnEnded(_ text: String) {
        // This comes a second or two late, when the line after it may have begun.
        if let finished {
            var earlier = Follower(finished)
            if earlier.hear(text).contains(.finished(rest: "")) { return }
        }
        lines.removeAll { $0.isDropped && $0.follower.hasBegun }
        guard !isEnding, current != nil, let line = lines.first(where: { !$0.isDropped }), line.follower.hasBegun else { return }
        if line.follower.progress > 0.6 { finish() } else { fail(.other) }
    }

    // MARK: Sound

    private func open(atPause: Bool) {
        opening?.cancel()
        guard !isOpen, let peer = call?.peer else { return }
        guard atPause else { isOpen = true; return peer.open() }
        opening = Task {
            let end = ContinuousClock.now + .seconds(times.tail)
            while ContinuousClock.now < end, await peer.quiet() < 0.06 { try? await Task.sleep(for: .seconds(times.poll)); if Task.isCancelled { return } }
            guard !Task.isCancelled else { return }
            isOpen = true
            peer.open()
        }
    }
    private func shut() {
        isOpen = false
        call?.peer.shut()
    }

    /// Every word of the current line is known. Now its sound has to end.
    private func finish() {
        guard let peer = call?.peer, let i = lines.firstIndex(where: { !$0.isDropped }) else { return }
        endingLine = lines[i].text
        lines.removeSubrange(...i)
        isEnding = true
        watch?.cancel()
        let start = ContinuousClock.now
        ending = Task {
            while !Task.isCancelled {
                let quiet = await peer.quiet(), now = ContinuousClock.now
                if Task.isCancelled { return }
                if let nextBegan {
                    if nextBegan.duration(to: now) > .seconds(quiet >= times.gap ? times.tail / 3 : times.tail) { break }
                } else if start.duration(to: now) > .seconds(quiet >= times.pause ? times.tail : times.longestTail) { break }
                try? await Task.sleep(for: .seconds(times.poll))
            }
            if !Task.isCancelled { ended() }
        }
    }
    private func ended() {
        tape?.end(endingLine)
        (current, isEnding, isSent) = (nil, false, false)
        onEnd()
        // What was sent ahead is being said, and nobody asked for it.
        if current == nil {
            shut()
            for i in lines.indices where lines[i].follower.hasBegun { lines[i].isDropped = true }
            nextBegan = nil
            rest()
        }
    }

    private func after(_ seconds: Double, _ action: @escaping () -> Void) -> Task<Void, Never> {
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { action() }
        }
    }
}

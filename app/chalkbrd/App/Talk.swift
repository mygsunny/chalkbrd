import AppKit

/// The keys to talk with, Control and Shift unless changed, from any app: held for a request, tapped to keep the microphone open for a story. The keys are only looked at, several times a second, which needs no permission:
/// macOS says which modifiers are down and how many keys were pressed, but not which ones.
final class Talk {
    enum Stage: Equatable { case off, opening, listening(String), finishing(String) }

    private(set) var stage = Stage.off { didSet { if stage != oldValue { watchSilence(); onStage(stage) } } }
    var onStage: (Stage) -> Void = { _ in }
    var onBegin: () -> Void = {}
    /// It is clear by now that somebody wants to talk, and not to press a shortcut that begins with the same keys.
    var onMeant: () -> Void = {}
    private var isMeant = false
    /// The microphone was closed on purpose, with all that was said.
    var onEnd: (String) -> Void = { _ in }
    var onProblem: (any Error) -> Void = { _ in }
    /// Both permissions were given, and the next press listens.
    var onReady: () -> Void = {}
    /// It listens without the keys being held, so something else has to be able to end it.
    var onFree: (Bool) -> Void = { _ in }
    /// The keys are down while the words before are still being written down: somebody goes on drawing.
    var onHeld: (Bool) -> Void = { _ in }
    private(set) var isWaiting = false
    /// When somebody drew last, by the clock of the system.
    var lastHand: () -> Double? = { nil }
    /// The mouse may be used while the keys are held, as on the board.
    var takesMouse: () -> Bool = { false }
    /// Seconds without a voice after which an open microphone closes.
    var limit: () -> Double = { 60 }
    /// The keys held to talk.
    var keys: ModifierKeys = [.control, .shift]
    /// Held once to begin and once more to end, instead of all the time.
    var stays: Bool { get { key.stays } set { key.stays = newValue } }
    /// The keys are held down, and letting go ends the question.
    var isHeld: Bool { !key.isFree }

    private let ear: any Listening
    private var key = TalkKey(), pause: TalkPause?, timer: Timer?, count: UInt32 = 0, clicks: UInt32 = 0
    private var work: Task<Void, Never>?
    private var isFree = false { didSet { if isFree != oldValue { if isFree { ear.goOn() }; onFree(isFree) } } }
    /// Let go before the microphone was open: what was said meanwhile is still heard, and then it ends.
    private var endsAtOnce = false

    init(ear: any Listening) {
        self.ear = ear
        ear.onText = { [weak self] in self?.heard($0) }
    }

    /// Whether the keys are watched.
    var isOn: Bool {
        get { timer != nil }
        set {
            guard newValue != isOn else { return }
            timer?.invalidate()
            timer = nil
            guard newValue else { return cancel() }
            (count, clicks) = Self.presses()
            let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
            t.tolerance = 0.01
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    private static func presses() -> (keys: UInt32, mouse: UInt32) {
        func count(_ type: CGEventType) -> UInt32 { CGEventSource.counterForEventType(.combinedSessionState, eventType: type) }
        return (count(.keyDown), count(.leftMouseDown) &+ count(.rightMouseDown))
    }
    private func look() {
        let held = ModifierKeys(CGEventSource.flagsState(.combinedSessionState)), now = ProcessInfo.processInfo.systemUptime, presses = Self.presses()
        let down = !keys.isEmpty && held.isSuperset(of: keys), extra = !held.subtracting(keys).isEmpty
        let other = extra || presses.keys != count || presses.mouse != clicks && !takesMouse()
        (count, clicks) = presses
        // Keys pressed to choose a shortcut are not a question.
        if KeyRecorder.isRecording { if key.isFree { return }; return step(down: false, else: true, at: now) }
        if isWaiting, !down { isWaiting = false; onHeld(false) }
        step(down: down, else: other, at: now)
        if case .finishing = stage, down { isWaiting = true }
    }
    /// One look at the keys.
    func step(down: Bool, else other: Bool, at now: Double) {
        let wasFree = key.isFree
        defer { isFree = key.isFree }
        switch key.update(down: down, else: other, heard: !words.isEmpty, at: now) {
        case .start:
            // The question before is still being finished, and must not be lost.
            if case .finishing = stage { key.again(); onHeld(true) } else { begin() }
        // The microphone can take a second to open. It is closed as soon as it is.
        case .finish: if stage == .opening { if wasFree { cancel() } else { endsAtOnce = true } } else { finish() }
        case .cancel: cancel()
        case nil: checkSilence(at: now)
        }
        if !isMeant, stage == .opening || { if case .listening = stage { true } else { false } }(), !words.isEmpty || key.isMeant(at: now) { isMeant = true; onMeant() }
    }
    /// An open microphone closes by itself, also when it was opened with the button and no keys are watched.
    private var silence: Timer?
    private func checkSilence(at now: Double) { if case .listening(let text) = stage, pause?.isOver(text, sound: ear.lastSound, hand: lastHand(), free: key.isFree, at: now) == true { finish() } }
    private func watchSilence() {
        guard case .listening = stage else { silence?.invalidate(); silence = nil; return }
        guard silence == nil else { return }
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.checkSilence(at: ProcessInfo.processInfo.systemUptime) } }
        RunLoop.main.add(t, forMode: .common)
        silence = t
    }
    private var words: String { if case .listening(let text) = stage { text } else { "" } }
    /// As a tap of both keys, for a button: it listens until a second one ends it.
    func tap() {
        let now = ProcessInfo.processInfo.systemUptime
        step(down: true, else: false, at: now)
        step(down: false, else: false, at: now)
    }

    private func begin() {
        work?.cancel()
        guard !ear.isUndecided else {
            // Nobody can hold the keys and answer macOS.
            key.reset()
            work = Task { do { try await ear.askPermission(); onReady() } catch { onProblem(error) } }
            return
        }
        (stage, endsAtOnce, isMeant, isWaiting) = (.opening, false, false, false)
        onBegin()
        work = Task {
            do {
                try await ear.start()
                guard !Task.isCancelled, stage == .opening else { return }
                pause = TalkPause(at: ProcessInfo.processInfo.systemUptime, limit: limit())
                stage = .listening("")
                // Said before it was open, that may have been forgotten.
                if isFree { ear.goOn() }
                if endsAtOnce { finish() }
            } catch { if !Task.isCancelled { failed(error) } }
        }
    }
    func heard(_ text: String) {
        switch stage {
        case .listening: stage = .listening(text)
        case .finishing: stage = .finishing(text)
        default: break
        }
    }
    /// Closes the microphone; what was said counts.
    func finish() {
        // It is being written down already.
        if case .finishing = stage { return }
        // Let go before the microphone was open, for example while macOS still asks for it.
        guard case .listening(let text) = stage else { return cancel() }
        key.reset()
        isFree = key.isFree
        stage = .finishing(text)
        work = Task {
            let all = await ear.finish()
            guard !Task.isCancelled else { return }
            onEnd(all)
            stage = .off
        }
    }
    func cancel() {
        key.reset()
        work?.cancel()
        if stage != .off { ear.cancel() }
        isFree = key.isFree
        stage = .off
    }
    private func failed(_ error: any Error) {
        guard stage != .off else { return }
        cancel()
        if !(error is CancellationError) { onProblem(error) }
    }
}

import Foundation
import Testing

@Suite struct TalkKeyTests3 {
    private typealias Look = (at: Double, down: Bool, other: Bool, heard: Bool)
    private func play(_ looks: [Look]) -> (events: [TalkKey.Event], isFree: Bool) {
        var key = TalkKey()
        let e = looks.compactMap { key.update(down: $0.down, else: $0.other, heard: $0.heard, at: $0.at) }
        return (e, key.isFree)
    }
    @Test func heldThenLetGo() {
        let r = play([(0, true, false, false), (0.1, true, false, false), (0.2, true, false, false), (0.8, true, false, true), (0.9, false, false, true)])
        #expect(r.events == [.start, .finish])
        #expect(!r.isFree)
        // Held as long without a word yet: the word comes a moment later.
        #expect(play([(0, true, false, false), (0.2, true, false, false), (0.8, false, false, false)]).events == [.start, .finish])
    }
    @Test func aTapStaysOpenUntilTheNext() {
        let tap: [Look] = [(0, true, false, false), (0.1, false, false, false)]
        #expect(play(tap).events == [.start])
        #expect(play(tap).isFree)
        let two = play(tap + [(30, true, false, true), (30.1, false, false, true)])
        #expect(two.events == [.start, .finish])
        #expect(!two.isFree)
    }
    @Test func aSlowTapIsATapUnlessThereAreWords() {
        #expect(play([(0, true, false, false), (0.2, true, false, false), (0.4, false, false, false)]).isFree)
        let words = play([(0, true, false, false), (0.2, true, false, false), (0.4, false, false, true)])
        #expect(words.events == [.start, .finish])
        #expect(!words.isFree)
    }
    @Test func theSecondTapMayBeHeld() {
        let r = play([(0, true, false, false), (0.1, false, false, false), (9, true, false, true), (9.2, true, false, true), (9.5, true, false, true), (10, false, false, true)])
        #expect(r.events == [.start, .finish])
        #expect(!r.isFree)
    }
    @Test func anotherKeyMakesItAShortcut() {
        // Before it listens, and while it does.
        #expect(play([(0, true, false, false), (0.1, true, true, false), (0.5, true, false, false), (1, false, false, false)]).events.isEmpty)
        #expect(play([(0, true, false, false), (0.2, true, false, false), (0.5, true, true, false), (1.2, true, false, false), (2, false, false, false)]).events == [.start, .cancel])
        // A shortcut during a story does not end it.
        let story = play([(0, true, false, false), (0.1, false, false, false), (5, true, false, true), (5.1, true, true, true), (5.6, true, false, true), (6, false, false, true)])
        #expect(story.events == [.start])
        #expect(story.isFree)
    }
}

final class FakeEar3: Listening {
    var onText: (String) -> Void = { _ in }
    var isUndecided = false, lastSound: Double?
    /// The microphone takes until `opens()`.
    var isSlow = false, problem: Ear.Problem?
    var all = ""
    private(set) var log: [String] = []
    private var gate: CheckedContinuation<Void, Never>?
    func askPermission() async throws { log.append("ask"); isUndecided = false; if let problem { throw problem } }
    func start() async throws { log.append("start"); if isSlow { await withCheckedContinuation { gate = $0 } }; if let problem { throw problem } }
    var isWaiting: Bool { gate != nil }
    func opens() { gate?.resume(); gate = nil }
    func finish() async -> String { log.append("finish"); await Task.yield(); return all }
    func cancel() { log.append("cancel") }
    func goOn() { log.append("goOn") }
}

@Suite struct TalkTests3 {
    private final class Bench {
        let ear = FakeEar3(), talk: Talk, zero = ProcessInfo.processInfo.systemUptime
        var begins = 0, ends: [String] = [], frees: [Bool] = [], problems = 0, ready = 0
        init() {
            talk = Talk(ear: ear)
            talk.onBegin = { [unowned self] in begins += 1 }
            talk.onEnd = { [unowned self] in ends.append($0) }
            talk.onFree = { [unowned self] in frees.append($0) }
            talk.onProblem = { [unowned self] _ in problems += 1 }
            talk.onReady = { [unowned self] in ready += 1 }
        }
        func look(_ at: Double, _ down: Bool, other: Bool = false) { talk.step(down: down, else: other, at: zero + at) }
        func isOpen() async { await until3("the microphone is open") { if case .listening = talk.stage { true } else { false } } }
        func isOff() async { await until3("the microphone is closed") { talk.stage == .off } }
    }

    @Test func finishingTwiceLosesNothing() async {
        let b = Bench()
        b.look(0, true); b.look(0.1, false)
        await b.isOpen()
        b.talk.finish()
        b.talk.finish()
        await b.isOff()
        #expect(b.ends.count == 1)
    }
    @Test func aShortcutThatBeginsWithTheKeysDoesNotBringTheBoard() async {
        let b = Bench()
        var shown = 0
        b.talk.onMeant = { shown += 1 }
        b.look(0, true); b.look(0.2, true)
        await b.isOpen()
        b.look(0.3, true, other: true)
        #expect(shown == 0)
        b.look(0.5, false); b.look(1, true); b.look(1.1, false)
        #expect(shown == 1)
        b.talk.cancel()
    }
    @Test func holdSpeakLetGo() async {
        let b = Bench()
        b.look(0, true); b.look(0.2, true)
        #expect(b.talk.stage == .opening)
        await b.isOpen()
        #expect(b.talk.isHeld)
        b.ear.onText("a red")
        #expect(b.talk.stage == .listening("a red"))
        b.ear.all = "a red boat"
        b.look(1, false)
        // Words that come after letting go still count.
        b.ear.onText("a red boat")
        #expect(b.talk.stage == .finishing("a red boat"))
        await b.isOff()
        #expect(b.ends == ["a red boat"])
        #expect(b.frees.isEmpty)
        #expect(!b.ear.log.contains("goOn"))
    }
    @Test func tapAndSecondTap() async {
        let b = Bench()
        b.look(0, true); b.look(0.1, false)
        await b.isOpen()
        #expect(b.frees == [true])
        b.ear.onText("once upon a time")
        b.look(20, false)
        #expect(b.talk.stage == .listening("once upon a time"))
        b.ear.all = "Once upon a time."
        b.look(30, true); b.look(30.1, false)
        await b.isOff()
        #expect(b.ends == ["Once upon a time."])
        #expect(b.frees == [true, false])
    }
    /// `Ear.start` begins with everything put back, so what was told to it before that is forgotten.
    @Test func theEarKnowsThatItIsAStory() async {
        let b = Bench()
        b.look(0, true); b.look(0.1, false)
        await b.isOpen()
        #expect(b.ear.log.contains("goOn") && b.ear.log.last != "start", "told before it began: \(b.ear.log)")
        b.talk.cancel()
    }
    @Test func theButtonIsATap() async {
        let b = Bench()
        b.talk.tap()
        await b.isOpen()
        #expect(b.frees == [true])
        b.talk.tap()
        await b.isOff()
        #expect(b.ends.count == 1)
    }
    @Test func letGoBeforeTheMicrophoneIsOpen() async {
        let b = Bench()
        b.ear.isSlow = true
        b.look(0, true); b.look(0.2, true)
        await until3("it is opening") { b.ear.isWaiting }
        b.look(0.8, false)
        #expect(b.talk.stage == .opening)
        #expect(b.ends.isEmpty)
        b.ear.all = "a boat"
        b.ear.opens()
        await b.isOff()
        #expect(b.ends == ["a boat"])
    }
    @Test func aSecondTapBeforeItIsOpenTakesItBack() async {
        let b = Bench()
        b.ear.isSlow = true
        b.look(0, true); b.look(0.1, false)
        await until3("it is opening") { b.ear.isWaiting }
        b.look(0.5, true); b.look(0.6, false)
        #expect(b.talk.stage == .off)
        b.ear.opens()
        await settle3()
        #expect(b.talk.stage == .off)
        #expect(b.ends.isEmpty)
        #expect(b.ear.log.last == "cancel")
        #expect(b.frees == [true, false])
    }
    /// Escape calls `finish`.
    @Test func escapeKeepsTheWords() async {
        let b = Bench()
        b.look(0, true); b.look(0.1, false)
        await b.isOpen()
        b.ear.onText("a cat")
        b.ear.all = "a cat"
        b.talk.finish()
        await b.isOff()
        #expect(b.ends == ["a cat"])
        #expect(b.frees == [true, false])
        // The next tap begins again.
        b.look(5, true); b.look(5.1, false)
        await b.isOpen()
        #expect(b.begins == 2)
    }
    @Test func silenceClosesOnlyAnOpenMicrophone() async {
        let b = Bench()
        b.talk.limit = { 60 }
        b.look(0, true); b.look(0.1, false)
        await b.isOpen()
        b.ear.onText("a cat")
        b.look(10, false)
        // Somebody hums: no words, but a voice.
        b.ear.lastSound = b.zero + 50
        b.look(105, false)
        #expect(b.talk.stage == .listening("a cat"))
        b.look(111, false)
        await b.isOff()
        #expect(b.ends.count == 1)

        let held = Bench()
        held.look(0, true); held.look(0.2, true)
        await held.isOpen()
        held.look(200, true)
        #expect(held.talk.stage == .listening(""))
        // Something lies on the keys.
        held.look(700, true)
        await held.isOff()
    }
    @Test func noiseWithoutWordsEndsItToo() {
        var p = TalkPause(at: 0, limit: 10)
        let over = [1.0, 40, 42].map { p.isOver("a", sound: $0, free: true, at: $0) }
        #expect(over == [false, false, true])
    }
    @Test func anotherKeyCancels() async {
        let b = Bench()
        b.look(0, true); b.look(0.2, true)
        await b.isOpen()
        b.ear.onText("a cat")
        b.look(1, true, other: true)
        #expect(b.talk.stage == .off)
        b.look(1.5, true); b.look(2, false)
        await settle3()
        #expect(b.ends.isEmpty)
        #expect(b.begins == 1)
        #expect(b.ear.log == ["start", "cancel"])
    }
    @Test func aNewPressDoesNotCutOffTheLastWords() async {
        let b = Bench()
        b.look(0, true); b.look(0.2, true)
        await b.isOpen()
        b.ear.all = "a boat"
        b.look(1, false)
        b.look(1.05, true); b.look(1.3, true)
        await b.isOff()
        #expect(b.ends == ["a boat"])
        #expect(b.begins == 1)
    }
    @Test func permissionAndProblems() async {
        let b = Bench()
        b.ear.isUndecided = true
        b.look(0, true); b.look(0.2, true)
        await until3("the permission is given") { b.ready == 1 }
        #expect(b.begins == 0)
        #expect(b.talk.stage == .off)

        let bad = Bench()
        bad.ear.problem = .noInput
        bad.look(0, true); bad.look(0.1, false)
        await until3("the problem is told") { bad.problems == 1 }
        #expect(bad.talk.stage == .off)
        #expect(bad.frees == [true, false])
        #expect(bad.ends.isEmpty)
    }
}

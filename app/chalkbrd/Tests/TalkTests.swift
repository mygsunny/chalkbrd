import AppKit
import Testing

private struct Silence: LocalizedError { var errorDescription: String? { "silence" } }

private final class FakeEar: Listening {
    var onText: (String) -> Void = { _ in }, lastSound: Double?
    var isUndecided = false, isSlow = false
    func askPermission() async throws { isUndecided = false }
    var starts = 0, cancels = 0, isOpen = false, said = "", problem: (any Error)?
    func start() async throws { starts += 1; if let problem { throw problem }; while isSlow { try await Task.sleep(for: .milliseconds(2)) }; isOpen = true }
    func finish() async -> String { isOpen = false; return said }
    func cancel() { cancels += 1; isOpen = false }
    var goesOn = 0
    func goOn() { goesOn += 1 }
    func say(_ text: String) { said = text; onText(text) }
}

struct TalkTests {
    @Test func holdingListensUntilLetGo() {
        var k = TalkKey()
        do { let e = k.update(down: true, else: false, heard: false, at: 0); #expect(e == nil) }
        do { let e = k.update(down: true, else: false, heard: false, at: 0.2); #expect(e == .start) }
        do { let e = k.update(down: true, else: false, heard: true, at: 0.9); #expect(e == nil) }
        do { let e = k.update(down: false, else: false, heard: true, at: 1); #expect(e == .finish) }
    }
    /// Held 0.8 s, and the words arrive after the keys were let go: that is a request, not an open microphone.
    @Test func heldWithoutAWordYetIsStillARequest() {
        var k = TalkKey()
        _ = k.update(down: true, else: false, heard: false, at: 0)
        do { let e = k.update(down: true, else: false, heard: false, at: 0.2); #expect(e == .start) }
        do { let e = k.update(down: false, else: false, heard: false, at: 0.8); #expect(e == .finish && !k.isFree) }
        // And a quick word is one too.
        _ = k.update(down: true, else: false, heard: false, at: 2)
        _ = k.update(down: true, else: false, heard: false, at: 2.2)
        do { let e = k.update(down: false, else: false, heard: true, at: 2.4); #expect(e == .finish && !k.isFree) }
    }
    @Test func aTapListensOnAndAnotherOneEnds() {
        for length in [0.06, 0.4] {
            var k = TalkKey()
            var events = [k.update(down: true, else: false, heard: false, at: 0)]
            if length > 0.18 { events.append(k.update(down: true, else: false, heard: false, at: 0.2)) }
            events.append(k.update(down: false, else: false, heard: false, at: length))
            #expect(events.compactMap(\.self) == [.start] && k.isFree)
            do { let e = k.update(down: true, else: false, heard: true, at: 3); #expect(e == nil) }
            do { let e = k.update(down: true, else: false, heard: true, at: 3.2); #expect(e == .finish) }
            do { let e = k.update(down: true, else: false, heard: false, at: 4); #expect(e == nil, "still held") }
            do { let e = k.update(down: false, else: false, heard: false, at: 4.1); #expect(e == nil && !k.isFree) }
        }
    }
    @Test func shortcutsWithTheseKeysDoNotListen() {
        var k = TalkKey()
        _ = k.update(down: true, else: false, heard: false, at: 0)
        do { let e = k.update(down: true, else: true, heard: false, at: 0.1); #expect(e == nil) }
        do { let e = k.update(down: true, else: false, heard: false, at: 2); #expect(e == nil) }
        do { let e = k.update(down: false, else: false, heard: false, at: 2.1); #expect(e == nil && !k.isFree) }
        // Slower ones take it back.
        _ = k.update(down: true, else: false, heard: false, at: 3)
        do { let e = k.update(down: true, else: false, heard: false, at: 3.3); #expect(e == .start) }
        do { let e = k.update(down: true, else: true, heard: false, at: 3.5); #expect(e == .cancel) }
        do { let e = k.update(down: false, else: false, heard: false, at: 3.6); #expect(e == nil && !k.isFree) }
    }
    @Test func aShortcutWhileListeningByItselfEndsNothing() {
        var k = TalkKey()
        func look(_ down: Bool, _ other: Bool, _ at: Double) -> TalkKey.Event? { k.update(down: down, else: other, heard: true, at: at) }
        #expect([look(true, false, 0), look(false, false, 0.1), look(true, false, 2), look(true, true, 2.1), look(false, false, 2.2)] == [nil, .start, nil, nil, nil])
        #expect(k.isFree)
        #expect([look(true, false, 3), look(false, false, 3.1)] == [nil, .finish])
    }
    @Test func onlyAForgottenMicrophoneClosesByItself() {
        func results(_ looks: [(String, Bool, Double)], sound: Double? = nil) -> [Bool] {
            var p = TalkPause(at: 0, limit: 60)
            return looks.map { p.isOver($0.0, sound: sound, free: $0.1, at: $0.2) }
        }
        #expect(results([("", true, 59), ("", true, 61)]) == [false, true])
        // Every new word begins the time anew.
        #expect(results([("a dragon", true, 50), ("a dragon flew", true, 100), ("a dragon flew", true, 159), ("a dragon flew", true, 161)]) == [false, false, false, true])
        // Held keys are nobody's pause, only something that lies on them for ten minutes.
        #expect(results([("more", false, 300), ("more", false, 599), ("more", false, 601)]) == [false, false, true])
        // Still speaking, though no new words came; noise alone does not keep it open for ever.
        #expect(results([("how", true, 10), ("how", true, 100)], sound: 95) == [false, false])
        #expect(results([("how", true, 10), ("how", true, 249), ("how", true, 251)], sound: 248) == [false, false, true])
    }
    @Test func theLanguageThatWasUnderstoodCounts() {
        func pick(_ en: String, _ a: Double, _ zh: String, _ b: Double) -> String { Heard.likelier([(.chinese, Heard(text: zh, confidence: b)), (.english, Heard(text: en, confidence: a))]) }
        #expect(pick("how does a jet engine work", 0.9, "他just getting work", 0.002) == "how does a jet engine work")
        #expect(pick("", 0, "飞机是怎么飞起来的", 0.9) == "飞机是怎么飞起来的")
        #expect(pick("stop", 0.9, "stop", 0.9) == "stop" && pick("", 0, "", 0) == "")
    }
    @Test func wordsBeforeAPauseAreKept() {
        var t = Transcript()
        t.take("how does", closes: false); t.take("how does a plane", closes: true); t.take("stay", closes: false); t.take("stay up", closes: true)
        #expect(t.text == "how does a plane stay up")
        t.take("how does a plane stay up now", closes: false); t.take("", closes: true)
        #expect(t.text == "how does a plane stay up now")
        t = Transcript()
        t.take("How does a car engine work", closes: true); t.take("how does a car brake work", closes: true)
        #expect(t.text == "How does a car engine work how does a car brake work")
        var zh = Transcript()
        zh.take("飞机", closes: true); zh.take("怎么飞", closes: true)
        #expect(zh.text == "飞机怎么飞")
    }
    @Test func theMarkerStaysOnTheDisplay() {
        let screen = NSRect(x: -100, y: 0, width: 1000, height: 600)
        for mouse in [NSPoint(x: 899.9, y: 600), NSPoint(x: -100, y: 0.1), NSPoint(x: 300, y: 300)] {
            let o = Marker.place(mouse, in: screen), seen = NSRect(x: o.x + 18, y: o.y + 18, width: 44, height: 44)
            #expect(screen.contains(seen))
            #expect(screen.contains(NSRect(origin: Marker.place(mouse, caption: NSSize(width: 340, height: 96), in: screen), size: NSSize(width: 340, height: 96))))
        }
    }

    @Test func theMarkerHasASize() {
        let w = Marker().window
        #expect(w.frame.size == NSSize(width: 80, height: 80) && w.contentView?.frame.size == w.frame.size && w.ignoresMouseEvents)
    }

    private func hold(_ talk: Talk, _ from: Double) { talk.step(down: true, else: false, at: from); talk.step(down: true, else: false, at: from + 0.2) }
    private func settle(_ done: () -> Bool) async { for _ in 0..<200 where !done() { try? await Task.sleep(for: .milliseconds(5)) } }

    @Test func aSpokenQuestionIsAskedOnce() async {
        let ear = FakeEar(), talk = Talk(ear: ear)
        var asked: [String] = [], begun = 0
        talk.onEnd = { asked.append($0) }; talk.onBegin = { begun += 1 }
        hold(talk, 0)
        await settle { talk.stage == .listening("") }
        ear.say("how does a jet engine work")
        #expect(talk.stage == .listening("how does a jet engine work"))
        talk.step(down: false, else: false, at: 2)
        await settle { talk.stage == .off }
        #expect(asked == ["how does a jet engine work"] && begun == 1 && !ear.isOpen)
        // Without a word it ends as well, with nothing, and it works again.
        ear.said = ""
        hold(talk, 3)
        await settle { talk.stage == .listening("") }
        talk.step(down: false, else: false, at: 6)
        await settle { talk.stage == .off }
        #expect(asked == ["how does a jet engine work", ""] && ear.starts == 2)
    }
    @Test func aShortcutOrAProblemClosesTheMicrophone() async {
        let ear = FakeEar(), talk = Talk(ear: ear)
        var asked = 0, problems = 0
        talk.onEnd = { _ in asked += 1 }; talk.onProblem = { _ in problems += 1 }
        hold(talk, 0)
        await settle { talk.stage == .listening("") }
        ear.say("never mind")
        talk.step(down: true, else: true, at: 1)
        #expect(talk.stage == .off && !ear.isOpen)
        talk.step(down: false, else: false, at: 1.1)
        ear.problem = Silence()
        hold(talk, 2)
        await settle { problems == 1 }
        #expect(problems == 1 && asked == 0 && talk.stage == .off)
    }

    @Test func aPressWhileTheLastWordsArriveLosesNothing() async {
        let ear = FakeEar(), talk = Talk(ear: ear)
        var asked: [String] = []
        talk.onEnd = { asked.append($0) }
        hold(talk, 0)
        await settle { talk.stage == .listening("") }
        ear.say("how do planes fly")
        talk.step(down: false, else: false, at: 2)
        #expect(talk.stage == .finishing("how do planes fly"))
        hold(talk, 2.1)
        await settle { talk.stage == .off }
        #expect(asked == ["how do planes fly"] && ear.starts == 1)
    }
    /// Opening can take a second. What was said meanwhile is heard, and then it ends.
    @Test func lettingGoBeforeTheMicrophoneIsOpenLosesNothing() async {
        let ear = FakeEar(), talk = Talk(ear: ear)
        var free: [Bool] = [], asked: [String] = []
        talk.onFree = { free.append($0) }; talk.onEnd = { asked.append($0) }
        (ear.isSlow, ear.said) = (true, "draw a cat")
        hold(talk, 0)
        await settle { ear.starts == 1 }
        talk.step(down: false, else: false, at: 1.6)
        #expect(talk.stage == .opening && asked.isEmpty)
        ear.isSlow = false
        await settle { talk.stage == .off }
        #expect(asked == ["draw a cat"] && free.isEmpty && !ear.isOpen && ear.cancels == 0)
    }
    @Test func aTapKeepsTheMicrophoneOpenUntilTheNextOne() async {
        let ear = FakeEar(), talk = Talk(ear: ear)
        var free: [Bool] = [], asked: [String] = []
        talk.onFree = { free.append($0) }; talk.onEnd = { asked.append($0) }
        talk.step(down: true, else: false, at: 0); talk.step(down: false, else: false, at: 0.1)
        await settle { talk.stage == .listening("") }
        #expect(free == [true] && ear.goesOn > 0 && !talk.isHeld)
        ear.say("once upon a time")
        talk.step(down: false, else: false, at: 30)
        #expect(talk.stage == .listening("once upon a time"))
        talk.step(down: true, else: false, at: 40); talk.step(down: false, else: false, at: 40.1)
        await settle { talk.stage == .off }
        #expect(asked == ["once upon a time"] && free == [true, false] && !ear.isOpen)
        // Tapped twice before it was open: nobody wants it any more.
        ear.isSlow = true
        for at in [50.0, 50.3] { talk.step(down: true, else: false, at: at); talk.step(down: false, else: false, at: at + 0.1) }
        #expect(talk.stage == .off && ear.cancels == 1 && asked.count == 1)
    }
    @Test func permissionIsAskedBeforeListening() async {
        let ear = FakeEar(), talk = Talk(ear: ear)
        var ready = 0
        talk.onReady = { ready += 1 }
        ear.isUndecided = true
        hold(talk, 0)
        await settle { ready == 1 }
        #expect(ready == 1 && ear.starts == 0 && talk.stage == .off)
    }
}

import Foundation
import ProviderKit
import Testing

@Suite struct FollowerTests {
    /// Hears the words one after another, as they come in real use.
    private func hear(_ line: String, _ parts: [String]) -> (follower: Follower, news: [Follower.News], begunAt: Int?) {
        var f = Follower(line), news: [Follower.News] = [], begunAt: Int?
        for (i, part) in parts.enumerated() {
            news += f.hear(part)
            if f.hasBegun, begunAt == nil { begunAt = i }
        }
        return (f, news, begunAt)
    }

    @Test func followsARecordedLineToItsLastLetter() {
        let words = [" Okay", ",", " picture", " a", " wing", " from", " the", " side", "."]
        var f = Follower("Okay, picture a wing from the side."), shares: [Double] = []
        for word in words.dropLast(2) { #expect(!f.isFinished && f.hear(word) == (shares.isEmpty ? [.began] : [])); shares.append(f.progress) }
        #expect(shares == shares.sorted() && shares[0] < 0.2 && shares.last! > 0.7 && f.secondsLeft < 0.5)
        #expect(f.hear(" side") == [.finished(rest: "")] && f.progress == 1 && f.secondsLeft == 0 && !f.hadChatter)
        #expect(f.hear(".") == [])
    }

    @Test(arguments: [
        ("A clock has three hands, and the fastest one goes around 60 times an hour.", " A clock has 3 hands and the fastest one goes around sixty times an hour"),
        ("It has 1,200 parts.", "It has twelve hundred parts"), ("It was built in 1990 by two men", "it was built in nineteen ninety by two men"),
        ("About 50% of it is lost.", "About fifty percent of it is lost"), ("It’s the café’s door", "It's the cafe's door"),
        ("机翼把空气往下推，空气就把机翼往上托。", "机翼把空气往下推,空气就把机翼往上托。"), ("水泵把水推上屋顶，一共有3个阀门。", "水泵把水推上屋顶一共有三个阀门"), ("它有两个轮子，共12根辐条。", "它有2个輪子共十二根輻條"),
        ("No.", "no"), ("It has 12 cogs", "It has 12 cogs"), ("Wheel. 轮子转动。", "Wheel 轮子转动"),
    ]) func forgivesOtherWaysToWriteTheSame(_ line: String, _ heard: String) {
        // Also in the smallest pieces.
        for parts in [[heard], heard.map(String.init)] {
            let r = hear(line, parts)
            #expect(r.news == [.began, .finished(rest: "")], "\(heard)")
        }
    }

    @Test func waitsForTheLineBehindOtherWords() {
        let r = hear("Most old clocks have a pendulum.", [" Mm-h", "mm.", " Sure", "!", " Most", " old", " clocks", " have", " a", " pendulum"])
        #expect(r.news == [.began, .finished(rest: "")] && r.begunAt == 5 && r.follower.hadChatter)
        // One letter that fits is not the beginning.
        #expect(hear("It turns.", [" I", "'ll"]).begunAt == nil)
        #expect(hear("A wheel turns.", [" A"]).begunAt == 0)
        #expect(hear("轮子转动。", ["轮"]).begunAt == 0)
    }

    @Test func noticesThatItTalksAboutSomethingElse() {
        #expect(hear("The gears slow it down.", [" Hi", " there", ", what", " would", " you", " like", " to", " learn", " about", " today", "?"]).news == [.offScript])
        let r = hear("The gears slow the motor down, so it is strong enough.", [" The gears", " slow", " are you", " still", " listening", " to what", " I was telling"])
        #expect(r.news == [.began, .offScript] && !r.follower.isFinished)
    }

    @Test func handsOnWhatBelongsToTheNextLine() {
        #expect(hear("The wheel turns.", [" The wheel", " turns. It", " rolls"]).news == [.began, .finished(rest: "it")])
        // A number grows, and nothing of it is taken for the next line.
        #expect(hear("It was built in 1990.", [" It was built in", " 199", "0", "."]).news == [.began, .finished(rest: "")])
        #expect(hear("It turns.", ["s It"]).begunAt == 0)
        // A word it left out, and one it added.
        #expect(hear("The pump pushes the water up into the tank.", ["The pump pushes water right up into the tank"]).news == [.began, .finished(rest: "")])
        // The same words in the middle are not the end.
        #expect(hear("It goes up and down, up and down.", ["It goes up and down"]).news == [.began])
    }
}

/// A conversation in which the test is the voice.
private final class FakeSession1: SpeechSession, @unchecked Sendable {
    let events: AsyncStream<SpeechEvent>, out: AsyncStream<SpeechEvent>.Continuation
    private(set) var sent: [String] = [], isClosed = false
    var problem: ProviderError?
    init() { (events, out) = AsyncStream.makeStream() }
    func open(_ offer: String) async throws -> String { if let problem { throw problem }; return "answer" }
    func send(_ text: String) async throws { sent.append(text.firstMatch(of: /«(.*)»/).map { String($0.1) } ?? text) }
    func close() async { isClosed = true; out.finish() }
}
private final class FakePeer1: VoicePeer {
    var onEvent: (VoicePeerEvent) -> Void = { _ in }
    var connects = true, silent = 0.0
    private(set) var isOpen = false, isClosed = false
    func offer() async throws -> String { "offer" }
    func accept(_ answer: String) async throws { if connects { onEvent(.connected) } }
    func open() { isOpen = true }
    func shut() { isOpen = false }
    func quiet() async -> Double { silent }
    func close() { isClosed = true; isOpen = false }
}
@MainActor private final class CallStudio: SpeechProvider {
    private(set) var sessions: [FakeSession1] = [], peers: [FakePeer1] = []
    var connects = true, problem: ProviderError?
    nonisolated func speech(instructions: String) -> any SpeechSession {
        MainActor.assumeIsolated {
            let new = FakeSession1()
            new.problem = problem
            sessions.append(new)
            return new
        }
    }
    func peer() -> FakePeer1 {
        let new = FakePeer1()
        new.connects = connects
        peers.append(new)
        return new
    }
}
@MainActor private func until(_ what: Comment, _ condition: () -> Bool) async {
    for _ in 0..<600 { if condition() { return }; try? await Task.sleep(for: .milliseconds(5)) }
    Issue.record(what)
}

@Suite(.serialized) struct LiveVoiceTests {
    private let studio = CallStudio()
    private let voice: LiveVoice
    private final class Log { var ends = 0, failures: [(LiveFailure, Bool)] = [] }
    private let log = Log()

    init() { voice = Self.make(studio, log) }
    private static func make(_ studio: CallStudio, _ log: Log, _ change: (inout LiveVoice.Times) -> Void = { _ in }) -> LiveVoice {
        var times = LiveVoice.Times()
        (times.connecting, times.silence, times.idle, times.tail, times.longestTail, times.poll) = (0.4, 0.6, 30, 0.06, 0.4, 0.005)
        change(&times)
        let voice = LiveVoice(provider: studio, times: times) { studio.peer() }
        voice.onEnd = { log.ends += 1 }
        voice.onFailure = { log.failures.append(($0, $1)) }
        return voice
    }
    private var session: FakeSession1 { studio.sessions.last! }
    private var peer: FakePeer1 { studio.peers.last! }
    private func heard(_ text: String) { session.out.yield(.heard(text)) }
    private func speak(_ text: String) { voice.speak([Phrase(text: text, isChinese: false)], rate: 1) }
    private func expect(_ text: String) { voice.expect([[Phrase(text: text, isChinese: false)]], rate: 1) }

    @Test func letsThroughTheLineAndNothingElse() async {
        voice.prepare()
        #expect(voice.phase == .connecting)
        speak("The wheel turns slowly.")
        await until("sent") { session.sent == ["The wheel turns slowly."] }
        #expect(voice.phase == .ready && !peer.isOpen)
        heard(" Mm-hmm, of course.")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(!peer.isOpen)
        heard(" The wheel")
        await until("open") { peer.isOpen }
        heard(" turns slowly")
        try? await Task.sleep(for: .milliseconds(150))
        // All words are known, but the last one can still be heard.
        #expect(log.ends == 0 && peer.isOpen)
        peer.silent = 0.3
        await until("ended") { log.ends == 1 }
        #expect(!peer.isOpen && log.failures.isEmpty)
    }

    @Test func joinsTheNextLineWhenItIsKnown() async {
        voice.onEnd = { [log, voice] in log.ends += 1; if log.ends == 1 { voice.speak([Phrase(text: "It rolls on.", isChinese: false)], rate: 1) } }
        speak("The big wheel on the left side of the machine turns slowly.")
        expect("It rolls on.")
        await until("sent") { session.sent.count == 1 }
        heard(" The big wheel on the")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(session.sent.count == 1)
        heard(" left side of the machine")
        await until("sent ahead") { session.sent.count == 2 }
        heard(" turns slowly.")
        heard(" It rolls")
        await until("joined") { log.ends == 1 }
        #expect(peer.isOpen)
        heard(" on.")
        peer.silent = 0.3
        await until("both") { log.ends == 2 }
        #expect(session.sent == ["The big wheel on the left side of the machine turns slowly.", "It rolls on."] && !peer.isOpen)
    }

    @Test func aWrongGuessIsNotHeard() async {
        speak("The wheel turns.")
        expect("It rolls on.")
        await until("sent") { session.sent.count == 1 }
        heard(" The wheel")
        await until("sent ahead") { session.sent.count == 2 }
        heard(" turns.")
        peer.silent = 0.3
        await until("ended") { log.ends == 1 }
        speak("Look at the tail.")
        heard(" It rolls")
        try? await Task.sleep(for: .milliseconds(100))
        #expect(!peer.isOpen)
        heard(" on. Look at")
        await until("open") { peer.isOpen }
        heard(" the tail.")
        await until("ended") { log.ends == 2 }
    }

    /// It cannot be interrupted, so the old text goes on behind the closed gate.
    @Test func stopIsSilentAtOnceAndTheOldTextStaysUnheard() async {
        speak("The pump pushes the water up into the tank.")
        await until("sent") { session.sent.count == 1 }
        heard(" The pump pushes")
        await until("open") { peer.isOpen }
        voice.stop()
        #expect(!peer.isOpen)
        speak("The pump is red.")
        #expect(!peer.isOpen)
        heard(" the water up into the")
        try? await Task.sleep(for: .milliseconds(100))
        #expect(!peer.isOpen && studio.sessions.count == 1)
        heard(" tank. The pump is")
        await until("open") { peer.isOpen }
        heard(" red.")
        peer.silent = 0.3
        await until("ended") { log.ends == 1 }
        #expect(log.failures.isEmpty)
    }

    @Test func makesANewCallWhenTheOldTextWouldTakeTooLong() async {
        speak(String(repeating: "The pump pushes the water up into the tank. ", count: 5))
        await until("sent") { session.sent.count == 1 }
        heard(" The pump")
        speak("Look here.")
        await until("new call") { studio.sessions.count == 2 && session.sent == ["Look here."] }
        #expect(studio.peers[0].isClosed && log.failures.isEmpty)
        await until("closed") { studio.sessions[0].isClosed }
    }

    @Test func alwaysComesToAnEnd() async {
        // Nothing is ever heard.
        speak("The wheel turns.")
        await until("gave up") { log.failures.count == 1 }
        #expect(log.failures[0] == (.other, true) && voice.phase == .idle && log.ends == 0)
        // It stops in the middle.
        speak("The wheel turns slowly on its long axle.")
        await until("sent") { session.sent.count == 1 }
        heard(" The wheel")
        await until("gave up") { log.failures.count == 2 }
        // The last word is lost, which nobody needs to hear again.
        speak("The wheel turns slowly on its long axle.")
        await until("sent") { session.sent.count == 1 }
        heard(" The wheel turns slowly on its long")
        peer.silent = 0.3
        await until("ended") { log.ends == 1 }
        // It says something else.
        speak("The wheel turns.")
        await until("sent") { session.sent.count == 2 }
        heard(" What else would you like to know about all of these machines today?")
        await until("gave up") { log.failures.count == 3 }
        // The sound never becomes quiet.
        speak("The wheel turns.")
        await until("sent") { session.sent.count == 1 }
        heard(" The wheel turns.")
        await until("ended") { log.ends == 2 }
        // Nothing to say.
        speak("…")
        await until("ended") { log.ends == 3 }
    }

    @Test func reportsWhyThereIsNoCall() async {
        studio.problem = ProviderError(.usageLimit)
        voice.prepare()
        await until("failed") { log.failures.count == 1 }
        #expect(log.failures[0] == (.usageLimit, false) && voice.phase == .idle)
        (studio.problem, studio.connects) = (nil, false)
        speak("Hello there.")
        await until("failed") { log.failures.count == 2 }
        #expect(log.failures[1] == (.other, true))
        // A call that ends while nothing is said is nothing to worry about.
        studio.connects = true
        voice.prepare()
        await until("ready") { voice.phase == .ready }
        session.out.yield(.failed(ProviderError(.connectionLost)))
        await until("idle") { voice.phase == .idle }
        #expect(log.failures.count == 2)
    }

    /// The report about a whole line comes when the next one is already being said.
    @Test func aLateReportIsNotAboutTheNextLine() async {
        speak("The refrigerant takes up the heat.")
        await until("sent") { session.sent.count == 1 }
        heard(" The refrigerant takes up the heat.")
        peer.silent = 0.3
        await until("ended") { log.ends == 1 }
        speak("The refrigerant carries it to the coil outside.")
        await until("sent") { session.sent.count == 2 }
        heard(" The refrigerant")
        await until("open") { peer.isOpen }
        session.out.yield(.said("The refrigerant takes up the heat."))
        try? await Task.sleep(for: .milliseconds(50))
        #expect(peer.isOpen && log.failures.isEmpty)
        heard(" carries it to the coil outside.")
        await until("ended") { log.ends == 2 }
        // One about the line itself, which broke off, counts.
        speak("The compressor squeezes the gas until it is hot.")
        await until("sent") { session.sent.count == 3 }
        heard(" The compressor")
        session.out.yield(.said("The compressor"))
        await until("failed") { log.failures.count == 1 }
        #expect(log.failures[0] == (.other, true))
    }
    @Test func tellsAMissingAccountFromAFailure() async {
        studio.problem = ProviderError(.signedOut)
        voice.prepare()
        await until("failed") { log.failures.count == 1 }
        #expect(log.failures[0] == (.account, false))
    }

    @Test func hangsUpWhenNobodyNeedsIt() async {
        let voice = Self.make(studio, log) { $0.idle = 0.15 }
        voice.prepare()
        await until("ready") { voice.phase == .ready }
        await until("idle") { voice.phase == .idle }
        #expect(peer.isClosed && log.failures.isEmpty)
        await until("closed") { session.isClosed }
        voice.prepare()
        await until("ready") { voice.phase == .ready }
        voice.close()
        #expect(voice.phase == .idle && peer.isClosed)
    }
}

private final class FakeLive: LiveSpeaker {
    var phase = LivePhase.idle { didSet { onPhase() } }
    var onPhase: () -> Void = {}, onEnd: () -> Void = {}, onFailure: (LiveFailure, Bool) -> Void = { _, _ in }
    private(set) var texts: [String] = [], prepared = 0, closed = 0, hints: [String] = []
    func prepare() { prepared += 1; if phase == .idle { phase = .connecting } }
    func speak(_ phrases: [Phrase], rate: Double) { texts.append(phrases.map(\.text).joined()) }
    func expect(_ lines: [[Phrase]], rate: Double) { hints.append((lines.first ?? []).map(\.text).joined()) }
    func stop() {}
    func close() { closed += 1; phase = .idle }
    func fail(_ why: LiveFailure, _ midLine: Bool) { phase = .idle; onFailure(why, midLine) }
}

private final class FakePlayer: SoundPlayer {
    var onIdle: () -> Void = {}
    private(set) var isIdle = true, rate = 0.0, seconds = 0.0, firsts: [Float] = [], rates: [Double] = []
    func begin(rate: Double) { self.rate = rate }
    func setRate(_ rate: Double) { self.rate = rate; rates.append(rate) }
    func add(_ samples: [Float]) {
        isIdle = false
        seconds += Double(samples.count) / FastVoice.sampleRate
        if let loud = samples.first(where: { $0 != 0 }) { firsts.append(loud) }
    }
    func stop() { isIdle = true }
    func playAll() { isIdle = true; onIdle() }
}

@Suite struct FastVoiceTests {
    private final class Stage { var readers: [(voice: FakeLive, sound: ([Float]) -> Void)] = [], ends = 0, failures: [(LiveFailure, Bool)] = [], rate = 2.0 }
    private let stage = Stage(), player = FakePlayer(), voice: FastVoice
    init() {
        voice = FastVoice(rate: { [stage] in stage.rate }, player: player) { [stage] sound in
            let new = FakeLive()
            stage.readers.append((new, sound))
            return new
        }
        voice.onEnd = { [stage] in stage.ends += 1 }
        voice.onFailure = { [stage] in stage.failures.append(($0, $1)) }
    }
    private func ready() { voice.prepare(); for r in stage.readers { r.voice.phase = .ready } }
    private func speak(_ text: String) { voice.speak([Phrase(text: text, isChinese: false)], rate: stage.rate) }
    private func sound(_ i: Int, _ level: Float, _ seconds: Double) { stage.readers[i].sound([Float](repeating: level, count: Int(seconds * FastVoice.sampleRate))) }
    @Test func aLineWithoutSoundIsGivenToAnotherVoice() async throws {
        let stage = stage, quick = FastVoice(rate: { 2 }, player: FakePlayer(), patience: 0.1, keeping: 0.1) { sound in let new = FakeLive(); stage.readers.append((new, sound)); return new }
        quick.onFailure = { stage.failures.append(($0, $1)) }
        quick.prepare(); for r in stage.readers { r.voice.phase = .ready }
        quick.speak([Phrase(text: "The first sentence is about a wing.", isChinese: false)], rate: 2)
        try await Task.sleep(for: .milliseconds(400))
        #expect(stage.failures.count == 1 && stage.failures.first?.0 == .other && stage.failures.first?.1 == true)
        // It was stopped by hand: nothing is wrong with it.
        quick.speak([Phrase(text: "The first sentence is about a wing.", isChinese: false)], rate: 2)
        quick.stop()
        try await Task.sleep(for: .milliseconds(300))
        #expect(stage.failures.count == 1)
    }
    private let a = "The first sentence is about a wing.", b = "The second sentence is about the air.", c = "The third sentence is about the lift."

    @Test func readsAheadAndPlaysInOrder() {
        ready()
        #expect(voice.phase == .ready && stage.readers.count == 4)
        speak(a + " " + b)
        voice.expect([[Phrase(text: c, isChinese: false)]], rate: 2)
        #expect(stage.readers.map(\.voice.texts) == [[a], [b], [c], []])
        // The second one is there first, and waits.
        sound(1, 0, 0.3); sound(1, 0.2, 2); sound(1, 0, 0.5); stage.readers[1].voice.onEnd()
        #expect(player.seconds == 0)
        sound(0, 0.1, 0.2)
        #expect(player.seconds == 0)
        // A third of a second is enough to begin, at the normal speed, so that nobody waits for the voice.
        sound(0, 0.1, 0.3)
        #expect(player.rate == 1 && player.firsts == [0.1] && abs(player.seconds - 0.5) < 0.01)
        sound(0, 0.1, 1.5)
        #expect(player.rate == 1)
        // All of it is there: from now on as fast as asked.
        stage.readers[0].voice.onEnd()
        #expect(player.rate == 2 && player.rates == [1, 2])
        #expect(player.firsts == [0.1, 0.1, 0.2] && abs(player.seconds - 4.5) < 0.35 && stage.ends == 0)
        player.playAll()
        #expect(stage.ends == 1)
    }
    @Test func handsOverTheSoundOfALineThatWasHeardToItsEnd() {
        var clips: [(String, Int)] = []
        voice.onClip = { clips.append(($0, $1.count)) }
        ready()
        speak(a)
        sound(0, 0, 0.3); sound(0, 0.1, 2); sound(0, 0, 0.4); stage.readers[0].voice.onEnd()
        #expect(clips.isEmpty)
        player.playAll()
        // Without the silence around it, at the normal speed.
        #expect(clips.map(\.0) == [a])
        #expect(abs(Double(clips.first?.1 ?? 0) / FastVoice.sampleRate - 2.04) < 0.03, "\(clips.map(\.1))")
        // Cut off: nothing.
        speak(b)
        sound(1, 0.1, 1); voice.stop()
        #expect(clips.count == 1)
    }
    @Test func aLineThatWasReadAheadBeginsAtFullSpeed() {
        ready()
        speak(a)
        sound(0, 0.1, 2.5); stage.readers[0].voice.onEnd()
        #expect(player.rate == 2 && player.rates.isEmpty && player.seconds > 2)
    }
    @Test func goesOnWithWhatWasReadAhead() {
        ready()
        voice.onEnd = { [voice] in voice.speak([Phrase(text: "The second sentence is about the air.", isChinese: false)], rate: 2) }
        speak(a)
        voice.expect([[Phrase(text: b, isChinese: false)]], rate: 2)
        for i in 0...1 { sound(i, 0.1 + Float(i) / 10, 2); stage.readers[i].voice.onEnd() }
        player.playAll()
        #expect(player.firsts == [0.1, 0.2] && stage.readers.flatMap(\.voice.texts) == [a, b])
    }
    @Test func anotherCallTakesOver() {
        ready()
        speak(a)
        stage.readers[0].voice.fail(.other, true)
        #expect(stage.readers.flatMap(\.voice.texts) == [a, a] && stage.failures.isEmpty)
        for r in stage.readers { r.voice.fail(.usageLimit, true) }
        #expect(stage.failures.count == 1 && stage.failures[0] == (.usageLimit, true))
    }
    @Test func stopsEverything() {
        ready()
        speak(a)
        voice.stop()
        sound(0, 0.1, 3); stage.readers[0].voice.onEnd(); player.playAll()
        #expect(player.seconds == 0 && stage.ends == 0)
    }
    @Test func cutsTheTextIntoSentences() {
        #expect(FastVoice.pieces("It weighs 3.5 tons, and it flies. Yes! That is the whole secret of it.", 1.5).joined(separator: " ") == "It weighs 3.5 tons, and it flies. Yes! That is the whole secret of it.")
        #expect(FastVoice.pieces(a + " " + b, 2) == [a, b])
        let long = "The pump pushes the water up through the long pipe, and the valve at the top closes before the water can run back down."
        #expect(FastVoice.pieces(long, 1.5).count <= 2 && FastVoice.pieces(long, 4).count > 1 && FastVoice.pieces(long, 4).joined(separator: " ") == long)
        #expect(FastVoice.pieces("机翼把空气往下推。空气就把机翼往上托。", 2).joined() == "机翼把空气往下推。空气就把机翼往上托。")
        #expect(FastVoice.pieces("Wheel. 轮子转动。", 2) == ["Wheel.", "轮子转动。"])
        #expect(FastVoice.calls(for: 1.25) == 3 && FastVoice.calls(for: 4) == 5)
    }
}

@Suite struct NaturalVoiceTests {
    private let live = FakeLive(), mac = FakeVoice1()
    private final class Setting { var wanted = true, ends = 0 }
    private let setting = Setting()
    private let voice: NaturalVoice
    init() {
        voice = NaturalVoice(live: live, mac: mac, patience: .milliseconds(100), pause: 0.3) { [setting] in setting.wanted }
        voice.onEnd = { [setting] in setting.ends += 1 }
    }
    private func speak(_ text: String) { voice.speak([Phrase(text: text, isChinese: false)], rate: 1) }

    @Test func waitsAMomentForTheCall() async throws {
        voice.prepare()
        #expect(live.prepared == 1 && !voice.isReady)
        speak("one")
        #expect(live.texts.isEmpty && mac.texts.isEmpty)
        live.phase = .ready
        #expect(live.texts == ["one"] && voice.isReady)
        voice.expect([[Phrase(text: "two", isChinese: false)]], rate: 1)
        #expect(live.hints == ["two"])
        live.onEnd()
        #expect(setting.ends == 1)
        // Not once more when the time is over.
        try await Task.sleep(for: .milliseconds(150))
        #expect(mac.texts.isEmpty)
    }

    @Test func staysWithOneVoiceUntilTheNextQuestion() async {
        voice.prepare()
        speak("one")
        await until("Mac") { mac.texts == ["one"] }
        live.phase = .ready
        mac.finish()
        speak("two")
        voice.expect([[Phrase(text: "three", isChinese: false)]], rate: 1)
        #expect(mac.texts == ["one", "two"] && live.texts.isEmpty && live.hints.isEmpty && setting.ends == 1)
        voice.prepare()
        // Nobody is interrupted by it.
        #expect(mac.speaking)
        mac.finish()
        speak("three")
        #expect(live.texts == ["three"] && mac.texts.count == 2 && setting.ends == 2)
    }

    @Test func theMacSaysTheLineAgainWhenTheOtherDiesInIt() {
        live.phase = .ready
        speak("one")
        live.fail(.other, true)
        #expect(mac.texts == ["one"])
        // An end that comes too late counts for nobody.
        live.onEnd()
        #expect(setting.ends == 0)
        mac.finish()
        speak("two")
        #expect(mac.texts == ["one", "two"] && live.texts == ["one"] && setting.ends == 1)
    }

    @Test func oneFailedCallIsNoReasonForTheMac() {
        voice.prepare()
        live.fail(.other, false)
        #expect(live.prepared == 2 && !voice.isReady)
        speak("one")
        // It fails again while the line waits.
        live.fail(.other, false)
        #expect(live.prepared == 3 && mac.texts.isEmpty)
        live.phase = .ready
        #expect(live.texts == ["one"] && mac.texts.isEmpty)
    }
    @Test func givesUpForAWhileAfterSeveralFailures() async throws {
        voice.prepare()
        for _ in 0..<3 { live.fail(.other, false) }
        speak("one")
        #expect(mac.texts == ["one"])
        voice.prepare()
        #expect(live.prepared == 3 && voice.isReady)
        try await Task.sleep(for: .milliseconds(350))
        voice.prepare()
        #expect(live.prepared == 4)
        // Another setting or account is a reason to try.
        for _ in 0..<3 { live.fail(.other, false) }
        voice.settingChanged()
        voice.prepare()
        #expect(live.prepared == 7)
        // A limit lasts longer, but not for ever.
        live.fail(.usageLimit, false)
        try await Task.sleep(for: .milliseconds(350))
        voice.prepare()
        #expect(live.prepared == 7)
        voice.retry()
        voice.prepare()
        #expect(live.prepared == 8)
    }
    @Test func whoSignsInLaterHearsTheNaturalVoice() {
        for _ in 0..<5 {
            voice.prepare()
            live.fail(.account, false)
        }
        // Asked once each time, and never put off.
        #expect(live.prepared == 5)
        speak("one")
        #expect(mac.texts == ["one"])
        mac.finish()
        voice.prepare()
        live.phase = .ready
        speak("two")
        #expect(live.texts == ["two"])
    }
    @Test func makesNoCallThatNobodyNeeds() async {
        // The Mac has taken over for this explanation.
        voice.prepare()
        speak("one")
        await until("Mac") { mac.texts == ["one"] }
        live.fail(.other, false)
        #expect(live.prepared == 1 && mac.texts == ["one"])
        // Switched off while it was connecting.
        voice.prepare()
        voice.standDown()
        #expect(live.closed == 1)
        live.fail(.other, false)
        #expect(live.prepared == 2)
        // The app quits.
        voice.close()
        voice.prepare()
        speak("two")
        #expect(live.prepared == 2 && live.texts.isEmpty && mac.texts == ["one"])
    }

    @Test func respectsTheSetting() {
        setting.wanted = false
        voice.prepare()
        speak("one")
        #expect(live.prepared == 0 && mac.texts == ["one"])
        mac.finish()
        setting.wanted = true
        voice.settingChanged()
        live.phase = .ready
        speak("two")
        #expect(live.texts == ["two"])
        // Changed in the middle of a sentence.
        setting.wanted = false
        voice.settingChanged()
        #expect(live.closed == 1 && mac.texts == ["one", "two"])
    }

    @Test func stopAlsoEndsTheWait() async throws {
        voice.prepare()
        speak("one")
        voice.stop()
        live.phase = .ready
        try await Task.sleep(for: .milliseconds(150))
        #expect(live.texts.isEmpty && mac.texts.isEmpty && setting.ends == 0)
        voice.close()
        #expect(live.closed == 1)
    }

    /// The narrator says what comes next, so that its lines can be joined.
    @Test func theNarratorPassesOnWhatItKnows() {
        let narrator = Narrator(voice: voice)
        live.phase = .ready
        narrator.add(.init("It turns."))
        narrator.add(.init("It rolls."))
        #expect(live.texts == ["It turns."] && live.hints.last == "It rolls.")
        // Muted: no call is made for nothing.
        let before = live.prepared
        narrator.isAllowed = { false }
        narrator.prepare()
        #expect(live.prepared == before)
        narrator.isAllowed = { true }
        narrator.prepare()
        #expect(live.prepared == before + 1)
    }

    @Test func oldSettingsGetTheNaturalVoice() throws {
        #expect(Preferences(saved: Data(#"{"speechRate":1.5,"narrate":false}"#.utf8)).speaker == .chatGPT)
        var p = Preferences()
        (p.speaker, p.speechRate) = (.mac, 1.25)
        #expect(Preferences(saved: try JSONEncoder().encode(p)) == p)
        // A voice from a newer version must not cost the others.
        let read = Preferences(saved: Data(#"{"speaker":"hologram","speechRate":1.25}"#.utf8))
        #expect(read.speaker == .chatGPT && read.speechRate == 1.25)
    }
}

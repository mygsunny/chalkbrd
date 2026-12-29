import AVFoundation
import Foundation
import Testing

@Suite struct NarratorTests {
    private let voice = FakeVoice1()
    private let narrator: Narrator
    init() { narrator = Narrator(voice: voice) }

    @Test func saysOneSentenceAfterTheOtherAndTellsWhichIsDone() {
        var said: [Int] = []
        narrator.onSaid = { said.append($0.tag) }
        narrator.rate = { 1.5 }
        for (i, t) in ["A dragon lives here.", "It is hungry.", "It smells a cake."].enumerated() { narrator.add(.init(t, tag: i + 1)) }
        #expect(voice.texts == ["A dragon lives here."] && voice.rates == [1.5] && narrator.current?.tag == 1 && narrator.queue.map(\.tag) == [2, 3])
        // The voice knows what comes next, and can go on without a gap.
        #expect(voice.expected == "It is hungry.")
        voice.finish()
        #expect(said == [1] && narrator.current?.tag == 2 && voice.expected == "It smells a cake.")
        voice.finish(); voice.finish()
        #expect(said == [1, 2, 3] && !narrator.isSpeaking && voice.texts.count == 3)
    }
    /// What is added at the end of a sentence is said once, and the queue goes on after it.
    @Test func aSentenceAddedAtTheEndOfAnotherIsNotSaidTwice() {
        narrator.onSaid = { [narrator] in if $0.tag == 1 { narrator.add(.init("And then?", tag: 9)) } }
        narrator.add(.init("One.", tag: 1))
        voice.finish()
        #expect(voice.texts == ["One.", "And then?"] && narrator.queue.isEmpty)
        voice.finish()
        #expect(voice.texts.count == 2 && !narrator.isSpeaking)
    }
    @Test func stoppedItIsQuietAndClearedItFinishesItsSentence() {
        var said = 0
        narrator.onSaid = { _ in said += 1 }
        narrator.add(.init("One.")); narrator.add(.init("Two."))
        narrator.clear()
        #expect(voice.speaking && narrator.isSpeaking)
        voice.finish()
        #expect(said == 1 && voice.texts == ["One."] && !narrator.isSpeaking)
        narrator.add(.init("Three.")); narrator.add(.init("Four."))
        narrator.stop()
        #expect(!voice.speaking && narrator.current == nil && narrator.queue.isEmpty)
        // An end that comes too late counts for nothing.
        voice.finish()
        #expect(said == 1 && voice.texts == ["One.", "Three."])
    }
    @Test func mutedItSaysNothingMore() {
        var may = true
        narrator.isAllowed = { may }
        narrator.add(.init("One.")); narrator.add(.init("Two."))
        may = false
        voice.finish()
        narrator.add(.init("Three."))
        narrator.prepare()
        #expect(voice.texts == ["One."] && narrator.queue.isEmpty && !narrator.isSpeaking && voice.prepared == 0)
        may = true
        narrator.prepare()
        narrator.add(.init("  "))
        #expect(voice.prepared == 1 && !narrator.isSpeaking)
    }

    @Test func eachLanguageGetsItsOwnVoice() {
        #expect(Phrase.make("Fan", "Moves air.") == [Phrase(text: "Fan. Moves air.", isChinese: false)])
        #expect(Phrase.make("风扇", "Moves air.") == [Phrase(text: "风扇。", isChinese: true), Phrase(text: "Moves air.", isChinese: false)])
        #expect(Phrase.make("叶轮", "它推动空气。") == [Phrase(text: "叶轮。它推动空气。", isChinese: true)])
        #expect(Narrator.Line("一条龙飞来了。", tag: 1).phrases == [Phrase(text: "一条龙飞来了。", isChinese: true)])
    }
    @Test func theSystemVoiceSpeaksFourTimesAsFast() {
        #expect(PlainVoice.rate(1) == AVSpeechUtteranceDefaultSpeechRate && PlainVoice.rate(9) == PlainVoice.rate(4) && PlainVoice.rate(0.5) == PlainVoice.rate(1))
        let all = Preferences.speechRates.map(PlainVoice.rate)
        #expect(all.count == 13 && all == all.sorted() && Set(all).count == 13 && all.last! > 0.98)
        let saved: [Any] = ["en", ["voiceId": "com.apple.siri.natural.Simone"], "zh-HK", ["voiceId": "sinji"], "zh-CN", ["voiceId": "lili"]]
        #expect(SystemVoice.picked(saved, chinese: false) == "com.apple.siri.natural.Simone" && SystemVoice.picked(saved, chinese: true) == "lili")
        #expect(SystemVoice.picked(Array(saved.prefix(2)), chinese: true) == nil && SystemVoice.picked("?", chinese: false) == nil)
    }
}

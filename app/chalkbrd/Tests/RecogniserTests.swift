import AVFoundation
import Speech
import Testing

/// Apple's newer recogniser: what it writes, the names that go with a question, and the sound it is given.
struct RecogniserTests {

    @Test func hintsAreFewAndOnceEach() {
        let hints = Ear.tidy(["Crankshaft", "crankshaft", " Flywheel ", "", "x", String(repeating: "a", count: 61)] + (0..<200).map { "Part \($0)" })
        #expect(hints.prefix(2) == ["Crankshaft", "Flywheel"])
        #expect(hints.count == Ear.mostHints)
    }

    @Test func eachLanguageHasItsOwnRoomForNames() {
        // A model of many parts, each with an English and a Chinese name, and the lesson title after them.
        let parts = (0..<100).flatMap { ["Part \($0)", "零件\($0)号"] }
        let hints = Ear.tidy(parts + ["Kuiper belt"])
        #expect(hints.filter { Phrase.isChinese($0) }.count == Ear.mostHints)
        #expect(hints.filter { !Phrase.isChinese($0) }.count == Ear.mostHints)
        // Within the room of each, both languages are kept, not the first 80 names of either.
        let few = Ear.tidy((0..<60).flatMap { ["Part \($0)", "零件\($0)号"] } + ["Kuiper belt"])
        #expect(few.count == 121 && few.contains("Kuiper belt"))
    }

    @Test func soundIsTurnedIntoWhatTheRecogniserTakes() async throws {
        let mic = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let wanted = try #require(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: false))
        let (stream, input) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let sink = Sink(format: wanted, input: input)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: mic, frameCapacity: 4800))
        buffer.frameLength = 4800
        for i in 0..<4800 { buffer.floatChannelData![0][i] = sin(Float(i) * 0.05) * 0.3 }
        sink.append(buffer)
        sink.append(buffer)
        sink.endAudio()
        // After the end nothing more goes.
        sink.append(buffer)
        var frames = 0, count = 0
        for await piece in stream { frames += Int(piece.buffer.frameLength); count += 1; #expect(piece.buffer.format == wanted) }
        #expect(count == 2)
        // A tenth of a second each, give or take what the converter keeps back.
        #expect(frames > 2800 && frames <= 3300)
    }

    @Test func theDictationThatListenedForNamesWinsOnlyWithANameTheOtherMissed() {
        let hints = ["Kuiper belt", "Oort cloud", "Flywheel"]
        #expect(Ear.better("Show me the clipper belt in the old cloud.", "Show me the Kuiper belt in the Oort cloud", hints: hints) == "Show me the Kuiper belt in the Oort cloud")
        // Both have it, or neither: the newer recogniser's words, with their numbers and punctuation.
        #expect(Ear.better("How does the flywheel turn in a 4 stroke engine?", "How does the Flywheel turn in a four stroke engine", hints: hints) == "How does the flywheel turn in a 4 stroke engine?")
        #expect(Ear.better("Set a timer for 2.5 minutes.", "Set a timer for 2 1/2 minutes", hints: hints) == "Set a timer for 2.5 minutes.")
        #expect(Ear.better("Hello there.", "", hints: hints) == "Hello there.")
        // A name with "'s" after it is still the name.
        #expect(Ear.better("Where is the clipper belt's edge?", "Where is the Kuiper belt's edge", hints: hints) == "Where is the Kuiper belt's edge")
        // A name inside another word is none.
        #expect(Ear.better("A flywheels shop.", "Flywheelshop", hints: hints) == "A flywheels shop.")
    }
}

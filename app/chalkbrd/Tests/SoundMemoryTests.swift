import Foundation
import Testing

private func tone(_ seconds: Double, _ level: Float = 0.3) -> [Float] { (0..<Int(seconds * FastVoice.sampleRate)).map { level * sin(Float($0) * 0.12) } }
private func silence(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: Int(seconds * FastVoice.sampleRate)) }
private func seconds(_ s: [Float]) -> Double { Double(s.count) / FastVoice.sampleRate }

private final class Recorder: SoundPlayer {
    var onIdle: () -> Void = {}
    private(set) var isIdle = true, added: [Float] = [], rate = 0.0, stops = 0
    func begin(rate: Double) { self.rate = rate; added = [] }
    func setRate(_ rate: Double) { self.rate = rate }
    func add(_ samples: [Float]) { isIdle = false; added += samples }
    func stop() { isIdle = true; stops += 1 }
    var position: Double { seconds(added) / 2 }
    func playAll() { isIdle = true; onIdle() }
}

@Suite struct SoundMemoryTests {
    @Test func sentencesThatFollowEachOtherAreCutInThePauseBetweenThem() {
        let tape = SentenceTape()
        var clips: [(String, [Float])] = []
        tape.onClip = { clips.append(($0, $1)) }
        tape.begin("A")
        tape.add(tone(1.2))
        tape.add(silence(0.1))
        // The words of the next one are known a moment before it is heard.
        tape.begin("B")
        tape.add(silence(0.25))
        tape.add(tone(1.5, 0.4))
        tape.end("A")
        #expect(clips.count == 1 && clips[0].0 == "A")
        #expect(abs(seconds(clips[0].1) - 1.28) < 0.06 && clips[0].1.allSatisfy { abs($0) <= 0.31 })
        tape.end("B")
        #expect(clips.count == 2 && clips[1].0 == "B" && abs(seconds(clips[1].1) - 1.58) < 0.06 && clips[1].1.contains { abs($0) > 0.35 })
    }
    @Test func waitsForThePauseThatIsStillToCome() {
        let tape = SentenceTape()
        var clips: [String] = []
        tape.onClip = { t, _ in clips.append(t) }
        tape.begin("A"); tape.add(tone(1)); tape.begin("B"); tape.add(tone(0.1)); tape.end("A")
        #expect(clips.isEmpty)
        tape.add(silence(0.3)); tape.add(tone(0.8))
        #expect(clips == ["A"])
    }
    @Test func aSentenceThatWasCutOffIsNotKeptButTheOneBeforeIs() {
        let tape = SentenceTape()
        var clips: [String] = []
        tape.onClip = { t, _ in clips.append(t) }
        tape.begin("A"); tape.add(tone(1)); tape.add(silence(0.3))
        tape.begin("B"); tape.add(tone(0.6))
        tape.end("A")
        tape.cancel()
        #expect(clips == ["A"])
        // One that began again and goes on is kept.
        tape.begin("C"); tape.add(tone(0.8)); tape.cancel(keeping: "C"); tape.add(tone(0.4)); tape.end("C")
        #expect(clips == ["A", "C"])
        // Too short or silent: nothing.
        tape.begin("D"); tape.add(silence(1)); tape.end("D")
        #expect(clips == ["A", "C"])
    }

    @Test func wordsAppearWholeAsTheyAreSaid() {
        let text = "The giant wheel went farther, each turn."
        #expect(Spoken.shown(text, heard: 0) == 0)
        #expect(Spoken.shown(text, heard: 1) == text.count)
        var last = 0
        for step in 1...20 {
            let n = Spoken.shown(text, heard: Double(step) / 20)
            #expect(n >= last)
            last = n
            // Never half a word.
            let chars = Array(text)
            #expect(n == chars.count || chars[n] == " " || chars[n - 1] == " ")
        }
        let half = Spoken.shown(text, heard: 0.5)
        #expect(half > 8 && half < 32)
        // Chinese, one character at a time.
        #expect(Spoken.shown("热空气比较轻。", heard: 0.5) == 4 || Spoken.shown("热空气比较轻。", heard: 0.5) == 3)
    }

    @Test func neverSaysInOneVoiceWhatAnotherOneSaid() {
        let memory = SoundMemory()
        var voice = "ChatGPT"
        memory.voice = { voice }
        memory.keep("Water boils at 100 °C (212 °F).", tone(1))
        // Asked for without the full stop the voice added.
        #expect(memory.has("Water boils at 100 °C (212 °F)") && memory.clip("Water  boils at 100 °C (212 °F)") != nil)
        voice = "Mac Siri"
        #expect(!memory.has("Water boils at 100 °C (212 °F)") && memory.clip("Water boils at 100 °C (212 °F).") == nil)
    }
    @Test func aVoiceBeingTriedIsNeitherRememberedNorSaidFromMemory() {
        let inner = FakeVoice1(), player = Recorder(), memory = SoundMemory()
        let voice = RememberingVoice(inner, memory: memory) { player }
        voice.mayRemember = { false }
        memory.keep("Hi! This is how I sound.", tone(1))
        voice.speak([Phrase(text: "Hi! This is how I sound.", isChinese: false)], rate: 1)
        #expect(inner.texts == ["Hi! This is how I sound."] && player.added.isEmpty)
    }
    @Test func keepsTheSoundOfAnExplanationOnDisk() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "sound-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let sound = folder.appending(path: "a.m4a"), index = folder.appending(path: "a.voice")
        try SoundMemory.write([("First  one.", tone(1.3)), ("Second one.", tone(0.9, 0.5))], to: sound, index: index)
        let back = SoundMemory.read(sound, index: index)
        #expect(back.map(\.text) == ["First one.", "Second one."])
        #expect(back.count == 2 && back[0].samples.count == tone(1.3).count && back[1].samples.count == tone(0.9).count)
        // Compressed, but the same sound in the same place.
        let level = back[1].samples.dropFirst(2000).prefix(10000).map(abs).max() ?? 0
        #expect(level > 0.4 && level < 0.6)
        let size = try FileManager.default.attributesOfItem(atPath: sound.path)[.size] as? Int ?? 0
        // A tenth or less of the sound as it is played.
        #expect(size < Int(2.65 * 48_000 / 3), "\(size)")
    }

    @Test func saysWhatWasHeardBeforeFromMemory() {
        let inner = FakeVoice1(), player = Recorder(), memory = SoundMemory()
        let voice = RememberingVoice(inner, memory: memory) { player }
        var ends = 0
        voice.onEnd = { ends += 1 }
        let one = [Phrase(text: "It floats   because hot air is light.", isChinese: false)], two = [Phrase(text: "Cold air pushes it up.", isChinese: false)]
        voice.speak(one, rate: 1.5)
        #expect(inner.texts.count == 1 && player.added.isEmpty)
        inner.finish()
        #expect(ends == 1)
        memory.keep("It floats because hot air is light.", tone(1))
        voice.speak(one, rate: 1.5)
        #expect(inner.texts.count == 1 && player.rate == 1.5 && seconds(player.added) > 1.2)
        #expect((voice.heard() ?? 0) > 0)
        // The voice need not read ahead what is remembered.
        voice.expect([one, two], rate: 1.5)
        #expect(inner.expected == "")
        voice.expect([two, one], rate: 1.5)
        #expect(inner.expected == "Cold air pushes it up.")
        player.playAll()
        #expect(ends == 2)
        // Something else in the middle of it: it stops, and the voice says that.
        voice.speak(one, rate: 1)
        voice.speak(two, rate: 1)
        #expect(player.stops >= 1 && inner.texts.last == "Cold air pushes it up.")
        player.playAll()
        #expect(ends == 2)
        inner.finish()
        #expect(ends == 3)
    }
}

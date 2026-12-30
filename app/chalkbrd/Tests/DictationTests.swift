import AVFoundation
import Foundation
import Synchronization
import Testing
@testable import chalkbrd

/// What goes to ChatGPT to be written down.
@Suite struct DictationTests {
    /// Voices (a tone) and silences, in seconds, in buffers as a microphone gives them. A room is never quite silent.
    private func play(_ parts: [(voice: Bool, long: Double)], to c: SoundCutter, rate: Double = 48_000, channels: AVAudioChannelCount = 1, on channel: Int = 0, loud: Float = 0.2) throws {
        let f = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels))
        var n = 0
        for p in parts { for _ in 0..<Int(p.long * rate / 1024) {
            let b = try #require(AVAudioPCMBuffer(pcmFormat: f, frameCapacity: 1024)); b.frameLength = 1024
            for i in 0..<1024 { for k in 0..<Int(channels) { b.floatChannelData![k][i] = (p.voice && k == channel ? loud * sin(Float(n) * 0.03) : 0) + 0.0006 * sin(Float(n) * 1.7) }; n += 1 }
            c.append(b)
        } }
    }
    private func seconds(_ wav: Data) -> Double { Double(wav.count - 44) / 48_000 }
    private func cutter() -> (SoundCutter, () -> [(Int, Data)]) {
        let c = SoundCutter(), box = Box(); c.onPiece = { n, d in box.all.withLock { $0.append((n, d)) } }
        return (c, { box.all.withLock { $0 } })
    }
    private final class Box: Sendable { let all = Mutex<[(Int, Data)]>([]) }

    @Test func photosGoToChatGPTUnlessSwitchedOff() {
        #expect(Preferences().sharesPhotos && Preferences(saved: nil).sharesPhotos)
        #expect(!Preferences(saved: Data(#"{"sharesPhotos":false}"#.utf8)).sharesPhotos, "whoever switched it off keeps it off")
    }
    @Test func aStoryIsCutInItsPausesAndNothingIsLost() throws {
        let (c, pieces) = cutter(); c.hurry()
        try play([(false, 1), (true, 2), (false, 0.3), (true, 1), (false, 1.2), (true, 3), (false, 1), (true, 1)], to: c)
        #expect(pieces().map(\.0) == [0, 1])
        c.finish()
        let all = pieces()
        // A short breath is no pause. The first piece has its two parts, the last one ends with the microphone.
        #expect(all.map(\.0) == [0, 1, 2] && seconds(all[0].1) > 3.8 && seconds(all[1].1) > 3 && seconds(all[2].1) > 0.9 && seconds(all[2].1) < 2)
        #expect(all.allSatisfy { $0.1.prefix(4) == Data("RIFF".utf8) })
    }
    @Test func aSilentRoomAndAKnockAreNobody() throws {
        let (c, pieces) = cutter()
        try play([(false, 4), (true, 0.06), (false, 3)], to: c); c.finish()
        #expect(pieces().isEmpty && c.pieces == 0 && c.whole() != nil)
    }
    /// "Tree", said while the keys are held, and then nothing more: that is a wish, however short or quiet.
    @Test func aShortWordIsHeardWhileTheKeysAreHeld() throws {
        for (long, loud) in [(0.18, 0.2), (0.4, 0.011)] as [(Double, Float)] {
            let (c, pieces) = cutter()
            try play([(false, 0.6), (true, long), (false, 2)], to: c, loud: loud); c.finish()
            #expect(pieces().count == 1, "\(long) \(loud)")
        }
    }
    /// Somebody who never pauses is not waited for without an end.
    @Test func whoDoesNotPauseIsCutAtLast() throws {
        let (c, pieces) = cutter()
        try play((0..<16).flatMap { _ in [(true, 2.3), (false, 0.2)] }, to: c, rate: 16_000); c.finish()
        #expect(pieces().count == 2 && pieces().map { seconds($0.1) }.reduce(0, +) > 38)
    }
    /// The microphone hangs on the second input, and the voice is quiet: it is found, and made louder.
    @Test func aQuietVoiceOnTheSecondInputIsHeard() throws {
        let (c, pieces) = cutter()
        try play([(true, 1.5)], to: c, rate: 44_100, channels: 2, on: 1, loud: 0.02); c.finish()
        let wav = try #require(pieces().first?.1), s = wav.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        #expect(s.map { abs(Int($0)) }.max()! > 9000 && abs(seconds(wav) - 1.5) < 0.1)
    }
    @Test func onlyWordsCount() {
        #expect(Dictation.said("—") == "" && Dictation.said(" - ") == "" && Dictation.said("“Draw a cat.”") == "Draw a cat." && Dictation.said("\"Hi\", she said. \"Go.\"") == "\"Hi\", she said. \"Go.\"" && Dictation.said("画一只猫。") == "画一只猫。")
        #expect(Dictation.input(hints: ["Pip"], before: "Once.").contains("Pip") && Dictation.input(hints: [], before: "") == "THE RECORDING:")
        #expect(Preferences(saved: Data("{}".utf8)).writer == .chatGPT)
    }
}

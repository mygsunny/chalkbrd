import AVFoundation
import CoreAudio
import Synchronization
import Testing

@Suite struct DirectInputTests {
    @Test func allChannelsAreHeard() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1))
        // A mixer with two channels side by side, the microphone on the second, and another stream.
        var two: [Float] = [0, 0.5, 0, -0.25, 0, 2], one: [Float] = [0.1, 0, 0]
        let out = try two.withUnsafeMutableBytes { a in try one.withUnsafeMutableBytes { b in
            let list = AudioBufferList.allocate(maximumBuffers: 2)
            defer { free(list.unsafeMutablePointer) }
            list[0] = AudioBuffer(mNumberChannels: 2, mDataByteSize: 24, mData: a.baseAddress)
            list[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 12, mData: b.baseAddress)
            return try #require(DirectInput.mono(list.unsafePointer, format))
        } }
        let got = (0..<3).map { out.floatChannelData![0][$0] }
        #expect(out.frameLength == 3 && abs(got[0] - 0.6) < 0.0001 && got[1] == -0.25 && got[2] == 1)
    }
    @Test func nothingMakesNoBuffer() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)), list = AudioBufferList.allocate(maximumBuffers: 1)
        defer { free(list.unsafeMutablePointer) }
        list[0] = AudioBuffer(mNumberChannels: 0, mDataByteSize: 0, mData: nil)
        #expect(DirectInput.mono(list.unsafePointer, format) == nil)
        #expect(DirectInput(0, on: .main, heard: { _ in }, changed: {}) == nil)
    }
    /// One that was stopped says nothing more, however often a microphone was opened. The change is a device that only this process sees.
    @Test func aStoppedListenerIsSilent() async throws {
        final class Count: Sendable { let n = Mutex(0) }
        let queue = DispatchQueue(label: "listener test"), stopped = Count(), open = Count(), system = AudioObjectID(kAudioObjectSystemObject)
        func listen(_ c: Count) -> DeviceListener { DeviceListener(system, [kAudioHardwarePropertyDevices], on: queue) { c.n.withLock { $0 += 1 } } }
        for _ in 0..<3 { listen(stopped).stop() }
        queue.sync {}
        let before = stopped.n.withLock { $0 }, still = listen(open)
        var device = AudioObjectID(0)
        try #require(AudioHardwareCreateAggregateDevice([kAudioAggregateDeviceNameKey: "chalkbrd test", kAudioAggregateDeviceUIDKey: "chalkbrd.test.\(UUID())", kAudioAggregateDeviceIsPrivateKey: 1] as CFDictionary, &device) == noErr)
        for _ in 0..<100 where open.n.withLock({ $0 }) == 0 { try await Task.sleep(for: .milliseconds(30)) }
        AudioHardwareDestroyAggregateDevice(device)
        try await Task.sleep(for: .milliseconds(200))
        still.stop()
        #expect(open.n.withLock { $0 } > 0)
        #expect(stopped.n.withLock { $0 } == before)
    }
}

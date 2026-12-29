import AVFoundation
import CoreAudio
import Observation

/// A microphone as macOS knows it. The identifier stays the same when it is unplugged and comes back.
nonisolated struct AudioInput: Identifiable, Equatable, Sendable {
    var id, name: String

    static func all() -> [AudioInput] {
        devices().filter(hasInput).compactMap { d in text(d, kAudioDevicePropertyDeviceUID).map { AudioInput(id: $0, name: text(d, kAudioObjectPropertyName) ?? $0) } }
            // Made by macOS for its own use while something listens.
            .filter { !$0.id.hasPrefix("CADefaultDeviceAggregate") }.sorted { $0.name < $1.name }
    }
    static func device(_ id: String) -> AudioDeviceID? { devices().first { text($0, kAudioDevicePropertyDeviceUID) == id && hasInput($0) } }

    /// What is heard goes only to somebody's ears: Bluetooth headphones, or something in the headphone socket.
    static var hasHeadphones: Bool {
        var at = address(kAudioHardwarePropertyDefaultOutputDevice), device = AudioDeviceID(0), size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &at, 0, nil, &size, &device) == noErr else { return false }
        func number(_ what: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> UInt32 {
            var at = address(what, scope), value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
            return AudioObjectGetPropertyData(device, &at, 0, nil, &size, &value) == noErr ? value : 0
        }
        if number(kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeOutput) == 0x6864_706E { return true }        // 'hdpn'
        let name = (text(device, kAudioObjectPropertyName) ?? "").lowercased(), way = number(kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal)
        // Bluetooth is also loudspeakers: only what calls itself something for the ears.
        return [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE, kAudioDeviceTransportTypeUSB].contains(way) && ["airpods", "headphone", "headset", "buds", "earphone", "beats"].contains { name.contains($0) } || name.contains("headphone")
    }

    private static func address(_ what: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: what, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    private static func devices() -> [AudioDeviceID] {
        var at = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &at, 0, nil, &size) == noErr, size > 0 else { return [] }
        var all = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &at, 0, nil, &size, &all) == noErr else { return [] }
        return Array(all.prefix(Int(size) / MemoryLayout<AudioDeviceID>.size))
    }
    private static func hasInput(_ device: AudioDeviceID) -> Bool {
        var at = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput), size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(device, &at, 0, nil, &size) == noErr && size > 0
    }
    private static func text(_ device: AudioDeviceID, _ what: AudioObjectPropertySelector) -> String? {
        var at = address(what), size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size), value: Unmanaged<CFString>?
        guard withUnsafeMutablePointer(to: &value, { AudioObjectGetPropertyData(device, &at, 0, nil, &size, $0) }) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}

/// Says when something about a device has changed, until it is stopped. With a C function: a block handed over from Swift to be taken away is another
/// block for the system, which says that all is well and goes on calling the first one.
nonisolated final class DeviceListener {
    private final class Ear: Sendable { let queue: DispatchQueue, changed: @Sendable () -> Void; init(_ queue: DispatchQueue, _ changed: @escaping @Sendable () -> Void) { (self.queue, self.changed) = (queue, changed) } }
    private static let call: AudioObjectPropertyListenerProc = { _, _, _, who in
        guard let who else { return noErr }
        let ear = Unmanaged<Ear>.fromOpaque(who).takeUnretainedValue()
        ear.queue.async { ear.changed() }
        return noErr
    }
    private let object: AudioObjectID, watched: [AudioObjectPropertySelector]
    /// Never let go, a few bytes each time: a call can be on its way while the listener is taken away.
    private let ear: UnsafeMutableRawPointer
    private static func address(_ what: AudioObjectPropertySelector) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: what, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain) }

    init(_ object: AudioObjectID, _ watched: [AudioObjectPropertySelector], on queue: DispatchQueue, changed: @escaping @Sendable () -> Void) {
        (self.object, self.watched, ear) = (object, watched, Unmanaged.passRetained(Ear(queue, changed)).toOpaque())
        for what in watched { var at = Self.address(what); AudioObjectAddPropertyListener(object, &at, Self.call, ear) }
    }
    func stop() { for what in watched { var at = Self.address(what); AudioObjectRemovePropertyListener(object, &at, Self.call, ear) } }
}

/// Reads one microphone straight from the device, mixed to one channel.
nonisolated final class DirectInput {
    private let device: AudioDeviceID
    private var reader: AudioDeviceIOProcID?, listener: DeviceListener?
    private static func address(_ what: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: what, mScope: scope, mElement: kAudioObjectPropertyElementMain) }

    /// Nil when the device cannot be read this way. `changed` comes on `queue`, `heard` on the thread of the sound.
    init?(_ device: AudioDeviceID, on queue: DispatchQueue, heard: @escaping @Sendable (AVAudioPCMBuffer) -> Void, changed: @escaping @Sendable () -> Void) {
        self.device = device
        var form = AudioStreamBasicDescription(), size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size), at = Self.address(kAudioDevicePropertyStreamFormat, kAudioObjectPropertyScopeInput)
        guard AudioObjectGetPropertyData(device, &at, 0, nil, &size, &form) == noErr, form.mSampleRate > 0, form.mBitsPerChannel == 32, form.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              let format = AVAudioFormat(standardFormatWithSampleRate: form.mSampleRate, channels: 1) else { return nil }
        let made = AudioDeviceCreateIOProcIDWithBlock(&reader, device, DispatchQueue(label: "microphone sound")) { _, input, _, _, _ in
            if let buffer = Self.mono(input, format) { heard(buffer) }
        }
        guard made == noErr, let reader else { return nil }
        guard AudioDeviceStart(device, reader) == noErr else { AudioDeviceDestroyIOProcID(device, reader); return nil }
        // It was unplugged, or runs at another speed from now on.
        listener = DeviceListener(device, [kAudioDevicePropertyDeviceIsAlive, kAudioDevicePropertyNominalSampleRate], on: queue, changed: changed)
    }
    /// All channels of all streams added up: a microphone on the second socket of a mixer is heard as well.
    static func mono(_ input: UnsafePointer<AudioBufferList>, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let lists = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let frames = lists.map { $0.mNumberChannels == 0 ? 0 : Int($0.mDataByteSize) / 4 / Int($0.mNumberChannels) }.max() ?? 0
        guard frames > 0, let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)), let to = out.floatChannelData?[0] else { return nil }
        out.frameLength = AVAudioFrameCount(frames)
        for i in 0..<frames { to[i] = 0 }
        for b in lists {
            guard let from = b.mData?.assumingMemoryBound(to: Float.self), b.mNumberChannels > 0 else { continue }
            let n = Int(b.mNumberChannels)
            for i in 0..<Int(b.mDataByteSize) / 4 / n { for c in 0..<n { to[i] += from[i * n + c] } }
        }
        for i in 0..<frames { to[i] = min(1, max(-1, to[i])) }
        return out
    }
    func close() {
        listener?.stop()
        listener = nil
        if let reader { AudioDeviceStop(device, reader); AudioDeviceDestroyIOProcID(device, reader) }
        reader = nil
    }
}

/// Shows in Settings whether the chosen microphone hears anything. Nothing is kept.
@Observable final class MicrophoneTest {
    /// From 0 to 1. Nil while it is not running.
    private(set) var level: Double?
    private(set) var problem: String?
    @ObservationIgnored private var work: Task<Void, Never>?

    func start(_ id: String?) {
        stop()
        problem = nil
        level = 0
        work = Task {
            let tape = Tape(keeps: false), microphone = Microphone(tape, device: id)
            // After a change of microphone the level belongs to the next test.
            defer { microphone.close(); if !Task.isCancelled { level = nil } }
            do {
                guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Ear.Problem.microphone }
                if Task.isCancelled { return }
                try await microphone.open()
                for _ in 0..<300 where !Task.isCancelled {
                    // Loudness is heard in steps of ten times as much.
                    level = min(1, max(0, (log10(Double(max(tape.level, 1e-6))) * 20 + 60) / 50))
                    try await Task.sleep(for: .milliseconds(50))
                }
            } catch { if !Task.isCancelled, !(error is CancellationError) { problem = error.localizedDescription } }
        }
    }
    func stop() { work?.cancel(); work = nil; level = nil }
}

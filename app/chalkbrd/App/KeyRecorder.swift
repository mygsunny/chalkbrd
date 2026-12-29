import Foundation

/// While a shortcut is being changed, the keys pressed are not taken as shortcuts. One recorder at a time: a new one stops the one before.
enum KeyRecorder {
    private static var token = 0
    private static var stopCurrent: (() -> Void)?
    static private(set) var isRecording = false
    static func begin(stop: @escaping () -> Void) -> Int {
        let previous = stopCurrent
        stopCurrent = nil
        previous?()
        token += 1
        (stopCurrent, isRecording) = (stop, true)
        return token
    }
    static func end(_ which: Int) {
        guard which == token, isRecording else { return }
        (stopCurrent, isRecording) = (nil, false)
    }
}

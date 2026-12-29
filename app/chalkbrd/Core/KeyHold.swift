import CoreGraphics
import Foundation

/// The modifier keys a shortcut of held keys is made of. They are only looked at, which needs no permission.
nonisolated struct ModifierKeys: OptionSet, Codable, Hashable, Sendable {
    let rawValue: Int
    static let control = ModifierKeys(rawValue: 1 << 0), option = ModifierKeys(rawValue: 1 << 1), command = ModifierKeys(rawValue: 1 << 2)
    static let shift = ModifierKeys(rawValue: 1 << 3), fn = ModifierKeys(rawValue: 1 << 4)
    /// In the order the Mac writes them.
    static let all: [(key: ModifierKeys, symbol: String, name: String)] = [
        (.control, "⌃", "control"), (.option, "⌥", "option"), (.shift, "⇧", "shift"), (.command, "⌘", "command"), (.fn, "fn", "fn"),
    ]
    init(rawValue: Int) { self.rawValue = rawValue }
    init(_ flags: CGEventFlags) {
        var keys: ModifierKeys = []
        if flags.contains(.maskControl) { keys.insert(.control) }
        if flags.contains(.maskAlternate) { keys.insert(.option) }
        if flags.contains(.maskCommand) { keys.insert(.command) }
        if flags.contains(.maskShift) { keys.insert(.shift) }
        if flags.contains(.maskSecondaryFn) { keys.insert(.fn) }
        self = keys
    }
    var parts: [(symbol: String, name: String)] { Self.all.filter { contains($0.key) }.map { ($0.symbol, $0.name) } }
    var count: Int { Self.all.filter { contains($0.key) }.count }
}

/// A shortcut made only of modifier keys: held down, or pressed twice in a row. No keys means it is off.
nonisolated struct KeyHold: Codable, Equatable, Sendable {
    var keys: ModifierKeys
    var twice = false
    var isOff: Bool { keys.isEmpty }
    /// As the Mac writes it, such as "⌃⌥" or "⌃ ×2".
    var title: String { isOff ? "Off" : keys.parts.map(\.symbol).joined() + (twice ? " ×2" : "") }
    /// Held keys need two of them, so that one key keeps its ordinary use; pressed twice, one is enough.
    var isEnough: Bool { keys.count >= (twice ? 1 : 2) }
}

/// Watches for a shortcut of modifier keys pressed twice: each press short, the second soon after the first, nothing else pressed.
nonisolated struct TwiceTap {
    static let press = 0.3, gap = 0.45
    private enum State: Equatable { case idle, first(Double), between(Double), second(Double), spoiled }
    private var state = State.idle

    /// `down`: the modifier keys held now. `other`: another key or a mouse button was pressed since the last look.
    /// True once, when the second press is let go.
    mutating func update(_ keys: ModifierKeys, down: ModifierKeys, other: Bool, at now: Double) -> Bool {
        guard !keys.isEmpty else { state = .idle; return false }
        let exact = down == keys, any = !down.isEmpty
        switch state {
        case .idle:
            if exact, !other { state = .first(now) } else if any { state = .spoiled }
        case .first(let since):
            if other || (any && !exact) || now - since > Self.press { state = any ? .spoiled : .idle }
            else if !any { state = .between(now) }
        case .between(let since):
            if other || now - since > Self.gap { state = any ? .spoiled : .idle }
            else if exact { state = .second(now) }
            else if any { state = .spoiled }
        case .second(let since):
            if other || (any && !exact) || now - since > Self.press { state = any ? .spoiled : .idle }
            else if !any { state = .idle; return true }
        case .spoiled:
            if !any { state = .idle }
        }
        return false
    }
    mutating func reset() { state = .idle }
}

/// Watches for a shortcut of modifier keys held down: it starts once they have been held a moment, so a quick tap (or the first press
/// of a double one) starts nothing, and it ends when one of them is let go.
nonisolated struct HeldKeys {
    enum Event: Equatable { case start, finish, cancel }
    static let delay = 0.3
    private enum State: Equatable { case idle, pressed(Double), holding, spoiled }
    private var state = State.idle
    var isHolding: Bool { state == .holding }

    mutating func update(_ keys: ModifierKeys, down: ModifierKeys, other: Bool, at now: Double) -> Event? {
        guard !keys.isEmpty else { return reset() }
        let exact = down == keys, any = !down.isEmpty
        switch state {
        case .idle:
            if exact, !other { state = .pressed(now) } else if any { state = .spoiled }
        case .pressed(let since):
            if other || (any && !exact) { state = any ? .spoiled : .idle }
            else if !any { state = .idle }
            else if now - since >= Self.delay { state = .holding; return .start }
        case .holding:
            // One of them let go ends it; anything more pressed with them was meant as something else.
            if !down.isSuperset(of: keys) { state = any ? .spoiled : .idle; return .finish }
            if other || down != keys { state = .spoiled; return .cancel }
        case .spoiled:
            if !any { state = .idle }
        }
        return nil
    }
    @discardableResult mutating func reset() -> Event? {
        let was = state
        state = .idle
        return was == .holding ? .cancel : nil
    }
}

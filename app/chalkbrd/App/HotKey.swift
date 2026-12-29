import AppKit
import Carbon.HIToolbox

/// Global hot key through Carbon. Needs no Accessibility or Input Monitoring permission, works while another app is active,
/// and swallows the key press. All Carbon hot-key calls are documented "not thread safe" -> main actor only.
final class HotKey {
    enum Failure: Error, Equatable { case alreadyTaken, carbon(OSStatus) }

    private static let signature: OSType = 0x43484B42                      // 'CHKB'
    private static var actions: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var handler: EventHandlerRef?

    private let id: UInt32
    private var ref: EventHotKeyRef?

    init(_ combo: HotKeyCombo, action: @escaping () -> Void) throws {
        try Self.installHandlerOnce()
        id = Self.nextID; Self.nextID += 1
        let st = RegisterEventHotKey(combo.keyCode, combo.modifiers, EventHotKeyID(signature: Self.signature, id: id),
                                     GetEventDispatcherTarget(), OptionBits(kEventHotKeyNoOptions), &ref)
        guard st == noErr else { throw st == OSStatus(eventHotKeyExistsErr) ? Failure.alreadyTaken : .carbon(st) }
        Self.actions[id] = action
    }
    /// True if an enabled macOS shortcut (Spotlight, screenshots, Mission Control ...) uses this combination. Warn before registering it.
    /// Other apps' hot keys cannot be listed, and RegisterEventHotKey reports success even when another app already has the same one.
    static func isSystemShortcut(_ c: HotKeyCombo) -> Bool {
        var raw: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&raw) == noErr, let list = raw?.takeRetainedValue() as? [[String: Any]] else { return false }
        return list.contains {
            $0[kHISymbolicHotKeyEnabled] as? Bool == true && $0[kHISymbolicHotKeyCode] as? Int == Int(c.keyCode)
                && $0[kHISymbolicHotKeyModifiers] as? Int == Int(c.modifiers)
        }
    }
    func invalidate() { if let ref { UnregisterEventHotKey(ref) }; ref = nil; Self.actions[id] = nil }
    isolated deinit { invalidate() }                                        // Swift 6.2+: runs on the main actor

    private static func installHandlerOnce() throws {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // A C function pointer: must not capture context. Carbon delivers on the main run loop, so assumeIsolated is sound.
        let st = InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                    MemoryLayout<EventHotKeyID>.size, nil, &hk) == noErr else { return OSStatus(eventNotHandledErr) }
            let id = hk.id, sig = hk.signature
            return MainActor.assumeIsolated {
                guard sig == HotKey.signature, let action = HotKey.actions[id] else { return OSStatus(eventNotHandledErr) }
                action()
                return noErr
            }
        }, 1, &spec, nil, &handler)
        guard st == noErr else { throw Failure.carbon(st) }
    }
}

/// A key that several places of this app want at times, such as Escape: the last one that asked for it gets it, and then the one before.
/// macOS gives a combination only once to each app.
final class SharedKey {
    private static var keys: [UInt64: (key: HotKey, users: [(id: ObjectIdentifier, action: () -> Void)])] = [:]
    private let name: UInt64
    init?(_ combo: HotKeyCombo, action: @escaping () -> Void) {
        let name = UInt64(combo.keyCode) << 32 | UInt64(combo.modifiers)
        self.name = name
        if Self.keys[name] == nil {
            guard let key = try? HotKey(combo, action: { Self.keys[name]?.users.last?.action() }) else { return nil }
            Self.keys[name] = (key, [])
        }
        Self.keys[name]?.users.append((ObjectIdentifier(self), action))
    }
    isolated deinit {
        Self.keys[name]?.users.removeAll { $0.id == ObjectIdentifier(self) }
        if Self.keys[name]?.users.isEmpty == true { Self.keys[name] = nil }
    }
}

extension HotKeyCombo {
    /// Nil without Command or Control, because such a key would no longer type its character.
    init?(event: NSEvent) {
        let flags = event.modifierFlags
        let pairs: [(NSEvent.ModifierFlags, Int)] = [(.command, cmdKey), (.option, optionKey), (.control, controlKey), (.shift, shiftKey)]
        let modifiers = pairs.filter { flags.contains($0.0) }.reduce(0) { $0 | $1.1 }
        guard modifiers & (cmdKey | controlKey) != 0 else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: UInt32(modifiers))
    }
    var title: String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")].filter { Int(modifiers) & $0.0 != 0 }.map(\.1).joined()
        return symbols + key
    }
    private var key: String {
        let named = [kVK_Space: "Space", kVK_Return: "Return", kVK_Tab: "Tab", kVK_Delete: "Delete", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
                     kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12"]
        if let name = named[Int(keyCode)] { return name }
        // The character printed on this key in the user's keyboard layout.
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "Key \(keyCode)" }
        let layout = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0, characters = [UniChar](repeating: 0, count: 4)
        let status = layout.withUnsafeBytes {
            UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                           OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, characters.count, &length, &characters)
        }
        return status == noErr && length > 0 ? String(utf16CodeUnits: characters, count: length).uppercased() : "Key \(keyCode)"
    }
}

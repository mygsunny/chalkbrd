#if DEBUG
import AppKit
import ObjectiveC
import SwiftUI

/// A test copy that is watched (CHALK_SHOW) comes up in front, but does not stay there: as soon as another app is clicked or switched to,
/// all its windows go behind that app's, and a click on one of them or on its Dock icon brings them back. In the installed app the notepads, the chalk
/// and the captions float above everything, as they should. CHALK_SHOW=top keeps them on top.
@MainActor enum TestWindows {
    private(set) static var isBehind = false
    static let isOn = ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil && !["", "top"].contains(ProcessInfo.processInfo.environment["CHALK_SHOW"] ?? "")
    static let down = -1000
    private static var key = 0, watching: [Any] = []

    static func start() {
        guard isOn else { return }
        swap(#selector(setter: NSWindow.level), #selector(NSWindow.test_setLevel(_:)))
        swap(#selector(NSWindow.orderFrontRegardless), #selector(NSWindow.test_orderFrontRegardless))
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { _ in MainActor.assumeIsolated { go(behind: true) } }) { watching.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { e in MainActor.assumeIsolated { go(behind: false) }; return e }) { watching.append(m) }
        let own = ProcessInfo.processInfo.processIdentifier
        watching.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let app = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated { go(behind: app != own) }
        })
    }
    static func go(behind: Bool) {
        guard isOn, behind != isBehind else { return }
        isBehind = behind
        FileHandle.standardError.write(Data("test windows \(behind ? "behind" : "in front")\n".utf8))
        // From the back to the front, so that they keep their order.
        let order = (NSWindow.windowNumbers(options: [.allSpaces]) ?? []).map(\.intValue)
        let shown = order.reversed().compactMap { NSApp.window(withWindowNumber: $0) }
        for w in NSApp.windows.filter({ !shown.contains($0) }) + shown { apply(w) }
    }
    static func wanted(_ w: NSWindow) -> Int? { (objc_getAssociatedObject(w, &key) as? NSNumber)?.intValue }
    static func want(_ level: Int, _ w: NSWindow) { objc_setAssociatedObject(w, &key, NSNumber(value: level), .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    /// Behind, all are below the windows of other apps, in the same order among themselves.
    static func apply(_ w: NSWindow) {
        // The icon in the menu bar belongs to the system.
        guard !w.className.contains("StatusBar") else { return }
        if wanted(w) == nil { want(w.level.rawValue, w) }
        let level = wanted(w) ?? 0
        w.test_setLevel(.init(rawValue: isBehind ? min(level, 900) + down : level))
    }
    private static func swap(_ a: Selector, _ b: Selector) {
        guard let a = class_getInstanceMethod(NSWindow.self, a), let b = class_getInstanceMethod(NSWindow.self, b) else { return }
        method_exchangeImplementations(a, b)
    }
}

/// Once exchanged, each of these calls AppKit's own.
extension NSWindow {
    @objc fileprivate dynamic func test_setLevel(_ level: NSWindow.Level) {
        guard !className.contains("StatusBar") else { return test_setLevel(level) }
        // Taken over from another window that is behind already.
        TestWindows.want(level.rawValue < TestWindows.down / 2 ? level.rawValue - TestWindows.down : level.rawValue, self)
        TestWindows.apply(self)
    }
    @objc fileprivate dynamic func test_orderFrontRegardless() {
        if TestWindows.isBehind { TestWindows.apply(self) }
        test_orderFrontRegardless()
    }
}

#endif

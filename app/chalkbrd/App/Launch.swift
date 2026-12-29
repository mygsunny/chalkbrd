import AppKit

/// How the app was started. What needs the AI or a voice is in main.swift.
enum Launch {
    /// A test copy keeps its own settings and library, and does not take the keyboard: `CHALK_DEBUG=/folder`.
    static let isTest: Bool = {
        #if DEBUG
        ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil
        #else
        false
        #endif
    }()
    /// The window of a test copy, as "x,y,width,height". Otherwise it has the whole display.
    static let frame: NSRect? = {
        #if DEBUG
        let n = (ProcessInfo.processInfo.environment["CHALK_FRAME"] ?? "").split(separator: ",").compactMap { Double($0) }
        if n.count == 4 { return NSRect(x: n[0], y: n[1], width: n[2], height: n[3]) }
        #endif
        return nil
    }()
    #if DEBUG
    /// A test copy that also watches the talk keys.
    static let hasKeys = ProcessInfo.processInfo.environment["CHALK_KEYS"] != nil
    static let isShown = ProcessInfo.processInfo.environment["CHALK_SHOW"] != nil
    static let showsBar = isTest && ProcessInfo.processInfo.environment["CHALK_BAR"] != nil
    #else
    static let isShown = true, showsBar = false, hasKeys = true
    #endif
}

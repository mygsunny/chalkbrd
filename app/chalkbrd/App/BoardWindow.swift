import AppKit
import SwiftUI

/// The board in a window like any other: moved, resized, put behind others, or with the green button on the whole display. It is where it was left the next time.
final class BoardWindowController: NSObject, NSWindowDelegate {
    let studio: Studio, window: NSWindow
    private var settings: NSWindow?, keys: Any?, swiped = false
    private lazy var pen = PenHand(window, studio.hooks)
    let bar: WindowBar
    init(_ studio: Studio) {
        self.studio = studio
        window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.least), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
        bar = WindowBar(window)
        super.init()
        (window.title, window.isReleasedWhenClosed, window.delegate, window.collectionBehavior, window.animationBehavior) = ("chalkbrd", false, self, [.managed, .fullScreenPrimary], .default)
        window.acceptsMouseMovedEvents = true
        studio.window = window
        studio.connectPens()
        studio.showBoard = { [unowned self] in show() }
        studio.hideBoard = { [unowned self] in hide() }
        studio.showSettings = { [unowned self] in showSettings() }
        #if DEBUG
        let host = Eager(rootView: BoardView(studio: studio, pen: pen, top: 0))
        #else
        let host = NSHostingView(rootView: BoardView(studio: studio, pen: pen, top: 0))
        #endif
        host.sizingOptions = []
        host.safeAreaRegions = []
        window.contentView = host
        bar.watch(host)
        window.backgroundColor = NSColor(PaperTone.light.sheet)
        window.contentMinSize = Self.least
        if let frame = Launch.frame { window.setFrame(frame, display: true) } else {
            window.setFrame(Self.first(in: (NSScreen.main ?? NSScreen.screens[0]).visibleFrame, bar: 0), display: true)
            if !Launch.isTest { window.setFrameAutosaveName("board") }
            window.setFrame(Self.shaped(window.frame, in: (window.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame), display: true)
        }
        window.contentAspectRatio = Self.shape
        let note = NotificationCenter.default
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] { note.addObserver(self, selector: #selector(activity), name: name, object: nil) }
        note.addObserver(self, selector: #selector(hidden), name: NSApplication.didHideNotification, object: nil)
        for name in [NSWindow.didChangeScreenNotification, NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification] { note.addObserver(self, selector: #selector(activity), name: name, object: window) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activity), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .swipe, .scrollWheel]) { [unowned self] e in take(e) ? nil : e }
    }
    /// Large enough for everything in the bar at the bottom.
    static let least = NSSize(width: 832, height: 520)
    /// Before anybody has moved or resized it: most of the display, in the shape of a page.
    static func first(in room: NSRect, bar: CGFloat) -> NSRect {
        let w = max(least.width, min(room.width * 0.8, (room.height * 0.86 - bar) / Pad.height)), h = max(least.height, w * Pad.height) + bar
        return NSRect(x: room.midX - w / 2, y: room.midY - h / 2, width: w, height: h).integral
    }
    /// The window has the shape of a page, however large it is made: no strip of paper beside a picture.
    static let shape = NSSize(width: 1, height: Pad.height)
    /// The same window in that shape, its upper left corner where it was, no larger than the display.
    static func shaped(_ f: NSRect, in room: NSRect) -> NSRect {
        let w = max(least.width, min(f.width, room.width, room.height / Pad.height)).rounded(), h = (w * Pad.height).rounded()
        return NSRect(x: max(room.minX, min(f.minX, room.maxX - w)), y: max(room.minY, min(f.maxY - h, room.maxY - h)), width: w, height: h)
    }
    /// A double click on the bar, or the green button with Option.
    func windowWillUseStandardFrame(_ w: NSWindow, defaultFrame: NSRect) -> NSRect { w === window ? Self.shaped(NSRect(x: defaultFrame.minX, y: defaultFrame.minY, width: defaultFrame.width, height: defaultFrame.height), in: defaultFrame) : defaultFrame }
    @objc private func activity() { studio.applyVisible(); bar.apply() }
    func windowWillEnterFullScreen(_ n: Notification) { window.resizeIncrements = NSSize(width: 1, height: 1); bar.apply() }
    func windowDidEnterFullScreen(_ n: Notification) { bar.apply(animated: false) }
    func windowDidExitFullScreen(_ n: Notification) { window.contentAspectRatio = Self.shape; bar.apply() }
    /// The red button, as ⌘W: the board stays as it is, and the Dock icon brings it back.
    func windowShouldClose(_ w: NSWindow) -> Bool {
        guard w === window else { return true }
        hide()
        return false
    }
    func show() {
        if Launch.isTest { Launch.isShown ? window.orderFrontRegardless() : window.orderBack(nil); return studio.applyVisible() }
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        comeForward()
        activity()
    }
    /// The talk keys are pressed in another app. macOS lets only the app in front hand that place on, so a polite request is refused, and the board would stay
    /// behind that app's windows: it is put over them, and opened as from the Dock, which makes it the active one.
    private var isComing = false
    private func comeForward() {
        guard !NSApp.isActive, !isComing else { return }
        isComing = true
        window.orderFrontRegardless()
        NSApp.activate()
        Task {
            // Being opened asks for the board once more.
            defer { isComing = false }
            try? await Task.sleep(for: .milliseconds(120))
            guard !NSApp.isActive, window.isVisible else { return }
            let how = NSWorkspace.OpenConfiguration()
            (how.activates, how.addsToRecentItems) = (true, false)
            _ = try? await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: how)
            if NSApp.isActive, window.isVisible, window.attachedSheet == nil { window.makeKeyAndOrderFront(nil) }
        }
    }
    /// Nobody listens or reads behind a board that is not there.
    @objc private func hidden() {
        if studio.stage != .off { studio.talk.finish() }
        studio.center.stopReading()
    }
    func hide() {
        hidden()
        studio.center.save()
        window.orderOut(nil)
        activity()
        if settings?.isVisible != true { NSApp.hide(nil) }
    }
    func toggle() { NSApp.isActive && window.isVisible ? hide() : show() }
    func showSettings() {
        let w = settings ?? NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
        if settings == nil {
            settings = w
            (w.title, w.isReleasedWhenClosed, w.delegate) = ("chalkbrd Settings", false, self)
            w.contentView = NSHostingView(rootView: SettingsView(studio: studio))
            w.setContentSize(NSSize(width: 620, height: 590))
            w.center()
        }
        w.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
    /// The keys of the board, while nobody types.
    private func take(_ e: NSEvent) -> Bool {
        guard e.window === window, window.attachedSheet == nil else { return false }
        if e.type == .swipe || e.type == .scrollWheel {
            guard !studio.showsLibrary else { return false }
            if e.type == .swipe { if e.deltaX != 0 { studio.center.turn(by: e.deltaX > 0 ? -1 : 1) }; return true }
            // Two fingers sideways, once for each time they are put down. Up and down scrolls the strip.
            guard e.phase != [] else { return false }
            if e.phase == .began { swiped = false }
            if !swiped, abs(e.scrollingDeltaX) > 12, abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) * 2 { swiped = true; studio.center.turn(by: e.scrollingDeltaX > 0 ? -1 : 1) }
            return abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY)
        }
        let typing = window.firstResponder is NSTextView
        // With Control as on other computers; while one types it moves in the text, as always on a Mac.
        if (window.firstResponder as? NSTextView)?.string.isEmpty != false, !studio.showsLibrary, e.modifierFlags.intersection([.command, .control, .option, .shift]) == .control, let key = e.charactersIgnoringModifiers?.lowercased() {
            let c = studio.center
            switch key {
            case "a": c.selectAll()
            case "c" where c.selected != nil: studio.copyThings(c.chosen)
            case "x" where c.selected != nil: studio.cutThings(c.chosen)
            case "v": studio.pasteAnything()
            case "d" where c.selected != nil: studio.duplicateThings(c.chosen)
            case "z": if c.canUndo { c.undo() }
            case "y": if c.canRedo { c.redo() }
            default: return false
            }
            return true
        }
        // So does what is picked, while nothing is typed.
        if typing, !studio.showsLibrary, (window.firstResponder as? NSTextView)?.string.isEmpty == true, [51, 117].contains(Int(e.keyCode)), studio.center.selected != nil, e.modifierFlags.intersection([.command, .control, .option]).isEmpty { studio.center.remove(studio.center.chosen); return true }
        guard !typing, !studio.showsLibrary, e.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return false }
        switch Int(e.keyCode) {
        // With something picked the arrows nudge it; otherwise they turn the pages.
        case 123...126 where studio.center.selected != nil:
            let by: [Int: CGPoint] = [123: CGPoint(x: -0.004, y: 0), 124: CGPoint(x: 0.004, y: 0), 125: CGPoint(x: 0, y: 0.004), 126: CGPoint(x: 0, y: -0.004)]
            if let d = by[Int(e.keyCode)] { studio.center.moveChosen(by: d) }
        case 124, 125, 121: studio.center.turn(by: 1)
        case 123, 126, 116: studio.center.turn(by: -1)
        // Escape puts down what is picked, then stops what is going on, then leaves the whole display. It never takes the window away.
        case 53:
            if studio.center.selected != nil { studio.center.select(nil) } else if studio.stage != .off || studio.center.isReading { hidden() } else if window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
        case 51, 117: if studio.center.selected != nil { studio.center.remove(studio.center.chosen) } else { return false }
        default: return false
        }
        return true
    }
}

#if DEBUG
/// A test copy lies behind other windows and still has to feel a click.
final class Eager<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { Launch.isTest } }
#endif

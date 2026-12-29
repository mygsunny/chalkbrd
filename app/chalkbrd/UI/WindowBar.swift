import AppKit

/// The bar of the window with its title and the three buttons: gone while one draws, so that only the page is seen, and back as soon as the pointer comes to the upper edge.
final class WindowBar: NSObject {
    private weak var window: NSWindow?
    private(set) var isShown = false
    /// In a window on the whole display macOS hides and shows it by itself. And somebody who works without a pointer has it always.
    var isAlways: Bool { window?.styleMask.contains(.fullScreen) == true || NSWorkspace.shared.isVoiceOverEnabled }
    private var leaving: Task<Void, Never>?
    static let high: CGFloat = 28
    init(_ window: NSWindow) {
        self.window = window
        super.init()
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarSeparatorStyle = .none
        apply(animated: false)
    }
    /// Looks at the pointer over the whole window, whatever lies on top.
    func watch(_ view: NSView) {
        view.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        t.tolerance = 0.05
        RunLoop.main.add(t, forMode: .common)
        looking = t
    }
    /// Also asked for a few times a second: a pointer that jumps, as from another display, tells nobody that it moved.
    private var looking: Timer?
    func look() {
        guard let w = window, w.isVisible, !w.isMiniaturized else { return pointer(at: nil) }
        let at = NSEvent.mouseLocation
        // Not when another window lies there. The chalk that floats beside the pointer is none: clicks go through it.
        let there = NSWindow.windowNumber(at: at, belowWindowWithWindowNumber: 0)
        guard w.frame.contains(at), there == w.windowNumber || NSApp.window(withWindowNumber: there)?.ignoresMouseEvents == true else { return pointer(at: nil) }
        pointer(at: w.frame.maxY - at.y)
    }
    /// Whether it is seen when the pointer is so far below the upper edge, nil outside of the window. Once there it stays until the pointer is clearly away.
    static func isWanted(at below: CGFloat?, isShown: Bool) -> Bool { below.map { $0 >= -1 && $0 <= (isShown ? high + 14 : high) } ?? false }
    func pointer(at below: CGFloat?) {
        if Self.isWanted(at: below, isShown: isShown) {
            leaving?.cancel(); leaving = nil
            if !isShown { isShown = true; apply() }
        } else if isShown, leaving == nil {
            // Not at once: a hand that slips past the edge would make it flicker.
            leaving = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(450))
                guard let self, !Task.isCancelled else { return }
                (leaving, isShown) = (nil, false); apply()
            }
        }
    }
    /// All of the bar: what holds the title, its ground and the buttons.
    private var bar: NSView? { window?.standardWindowButton(.closeButton)?.superview?.superview }
    var alpha: CGFloat { bar?.alphaValue ?? 1 }
    func apply(animated: Bool = true) {
        guard let bar else { return }
        let to: CGFloat = isShown || isAlways ? 1 : 0
        NSAnimationContext.runAnimationGroup { c in c.duration = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0.18 : 0; bar.animator().alphaValue = to }
    }
    private func below(_ e: NSEvent) -> CGFloat? { e.window.map { $0.frame.height - e.locationInWindow.y } }
    // Under the names by which a tracking area calls them.
    @objc(mouseMoved:) func mouseMoved(with e: NSEvent) { pointer(at: below(e)) }
    @objc(mouseEntered:) func mouseEntered(with e: NSEvent) { pointer(at: below(e)) }
    @objc(mouseExited:) func mouseExited(with e: NSEvent) { pointer(at: nil) }
}

import AppKit
import SwiftUI

/// The marker at the top right of the pointer, with a glow at its tip that tells what the app is doing. Every click goes through it.
final class Marker: NSObject {
    enum Mood { case idle, listening, thinking }

    private static let side = 44.0, margin = 18.0
    /// How far from the pointer the marker sits, in points. Set from the settings.
    static var gap = 9.0
    let window = Marker.panel()
    private let caption = Marker.panel(), words = CaptionText()
    private let glow = CAGradientLayer(), core = CAGradientLayer(), pen = CALayer()
    private var monitors: [Any] = [], observers: [any NSObjectProtocol] = []

    var mood = Mood.idle { didSet { if mood != oldValue { animate(); onMood?(mood) } } }
    /// Told when the mood changes, for the chalk, which shows it instead.
    var onMood: ((Mood) -> Void)?
    /// Without its pen, only its caption is shown: the chalk is there instead.
    var showsPen = true { didSet { window.alphaValue = showsPen ? 1 : 0 } }
    var color = MarkerColor.blue { didSet { if color != oldValue { tint(); if recolors, !inFlight { paint(picked) } } } }
    /// The mouse says nothing to others while a window is dragged or a menu is open.
    private var timer: Timer?, last = NSPoint.zero

    /// Where it draws at the moment, instead of keeping to the mouse.
    private var goal: NSPoint?, hand = NSPoint.zero, away = 0.0, lifted = 0.0, lean = 0.0, size = 1.0
    /// How fast it flies back once it has drawn, from the setting: 1 is as it was.
    var flyBack = 1.0
    private var link: CADisplayLink?, ticked = 0.0
    /// Away from the pointer: writing, or on its way back.
    private var inFlight = false
    /// Where it rests follows the pointer a moment late, as if pulled along, and not glued to it.
    private var trail = NSPoint.zero, pull = CGVector.zero
    private var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    #if DEBUG
    /// A pointer that only tests move, and where the marker was at each frame.
    private var pretend: NSPoint?
    var trace: [NSPoint] = []
    var isRunning: Bool { link != nil }
    func pretend(_ point: NSPoint) { (pretend, trace) = (point, []); follow() }
    private var pointer: NSPoint { pretend ?? NSEvent.mouseLocation }
    #else
    private var pointer: NSPoint { NSEvent.mouseLocation }
    #endif

    /// What is being heard, beside the marker. Nil hides it.
    var text: String? {
        didSet {
            guard text != oldValue else { return }
            words.text = text ?? ""
            guard text != nil else { watchCaption(false); return caption.orderOut(nil) }
            follow(always: true)
            caption.orderFrontRegardless()
            // Without the marker, the words still go with the pointer.
            watchCaption(!isOn)
        }
    }
    /// Moves only the words, while the marker is off and so does not move them.
    private var captionMonitors: [Any] = []
    private func watchCaption(_ on: Bool) {
        captionMonitors.forEach(NSEvent.removeMonitor)
        captionMonitors = []
        guard on else { return }
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let place = { [weak self] in
            guard let self, self.text != nil, let frame = Self.screen(self.pointer)?.frame else { return }
            self.caption.setFrameOrigin(Self.place(self.pointer, caption: self.caption.frame.size, in: frame))
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: moves, handler: { _ in MainActor.assumeIsolated { place() } }) { captionMonitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: moves, handler: { e in MainActor.assumeIsolated { place() }; return e }) { captionMonitors.append(m) }
    }
    /// Points between the pointer and the marker.
    var distance = 9.0 {
        didSet {
            let d = max(0, min(80, distance.isFinite ? distance : 9))
            guard d != Self.gap else { return }
            Self.gap = d
            if isOn { rest(at: pointer) }
        }
    }
    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if isOn { begin() } else { end() }
        }
    }

    private static func panel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        (p.isOpaque, p.backgroundColor, p.hasShadow, p.ignoresMouseEvents) = (false, .clear, false, true)
        (p.hidesOnDeactivate, p.canHide, p.isReleasedWhenClosed, p.animationBehavior) = (false, false, false, .none)
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.setAccessibilityElement(false)
        return p
    }

    override init() {
        super.init()
        let full = Self.side + 2 * Self.margin, view = NSView(frame: NSRect(x: 0, y: 0, width: full, height: full))
        view.wantsLayer = true
        let tip = CGPoint(x: Self.margin + Self.side * 0.055, y: Self.margin + Self.side * 0.06)
        for (layer, size, color) in [(glow, 34.0, color.glow), (core, 13.0, .white)] {
            (layer.type, layer.startPoint, layer.endPoint) = (.radial, CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
            layer.colors = Self.fading(color)
            layer.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            layer.position = tip
        }
        pen.contents = NSImage(named: "board-marker")
        pen.contentsGravity = .resizeAspect
        pen.bounds = CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
        // Turns about its tip while it writes.
        (pen.anchorPoint, pen.position) = (CGPoint(x: 0.055, y: 0.06), tip)
        for layer in [glow, pen, core] { view.layer?.addSublayer(layer) }
        // The size first: a window makes its content as large as itself.
        window.setContentSize(view.frame.size)
        window.contentView = view
        caption.setContentSize(NSSize(width: 340, height: 96))
        caption.contentView = NSHostingView(rootView: CaptionView(words: words))
    }

    private static func fading(_ color: NSColor) -> [CGColor] { [1, 0.55, 0].map { color.withAlphaComponent($0).cgColor } }
    private func tint() { glow.colors = Self.fading(color.glow) }

    #if DEBUG
    /// Its two windows as pictures, with these words heard.
    func snap(to folder: URL, _ words: String) {
        (mood, text) = (.listening, words)
        caption.contentView?.layoutSubtreeIfNeeded()
        for (name, w) in [("marker", window), ("caption", caption)] {
            guard let v = w.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds), let c = NSGraphicsContext(bitmapImageRep: rep) else { continue }
            if w === window { v.layer?.render(in: c.cgContext) } else { v.cacheDisplay(in: v.bounds, to: rep) }
            try? rep.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name).png"))
        }
        (mood, text) = (.idle, nil)
    }
    #endif

    private func begin() {
        watchCaption(false)
        // Monitors for the mouse need no permission.
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: moves, handler: { [weak self] _ in self?.follow() }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: moves, handler: { [weak self] e in self?.follow(); return e }) { monitors.append(m) }
        observers = [(NSWorkspace.shared.notificationCenter, NSWorkspace.activeSpaceDidChangeNotification), (NSWorkspace.shared.notificationCenter, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification),
                     (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification)].map { center, name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.follow(always: true); self?.window.orderFrontRegardless(); self?.animate() } }
        }
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        timer = t
        follow(always: true)
        window.orderFrontRegardless()
        animate()
    }
    private func end() {
        land()
        timer?.invalidate()
        timer = nil
        monitors.forEach(NSEvent.removeMonitor)
        for o in observers { NotificationCenter.default.removeObserver(o); NSWorkspace.shared.notificationCenter.removeObserver(o) }
        (monitors, observers) = ([], [])
        window.orderOut(nil)
        // Words that are shown stay with the pointer.
        watchCaption(text != nil)
    }

    private func follow(always: Bool = false) {
        let mouse = pointer
        guard always || mouse != last else { return }
        last = mouse
        // At once where nothing should move, and when it first appears or the displays or desktops change.
        guard still || always && link == nil else { return run() }
        (trail, pull) = (mouse, .zero)
        rest(at: mouse)
    }
    private func rest(at point: NSPoint) {
        guard let frame = Self.screen(point)?.frame else { return }
        if !inFlight { window.setFrameOrigin(Self.place(point, in: frame)) }
        if text != nil { caption.setFrameOrigin(Self.place(point, caption: caption.frame.size, in: frame)) }
    }
    private static func screen(_ point: NSPoint) -> NSScreen? { NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? .main }
    /// Runs only while something moves, so that a marker at rest costs nothing.
    private func run() {
        guard link == nil, let view = window.contentView else { return }
        ticked = 0
        let l = view.displayLink(target: self, selector: #selector(step))
        l.add(to: .main, forMode: .common)
        link = l
    }
    /// The whole marker stays on the display, also with the pointer in a corner.
    static func place(_ mouse: NSPoint, in screen: NSRect) -> NSPoint {
        NSPoint(x: min(mouse.x + gap, screen.maxX - side) - margin, y: min(mouse.y + gap, screen.maxY - side) - margin)
    }
    static func place(_ mouse: NSPoint, caption size: NSSize, in screen: NSRect) -> NSPoint {
        let right = mouse.x + gap + side + 4, x = right + size.width <= screen.maxX ? right : mouse.x - size.width - 8
        return NSPoint(x: max(screen.minX, x), y: max(screen.minY, min(mouse.y + gap + side - size.height, screen.maxY - size.height)))
    }

    // MARK: Writing

    private static let tip = NSPoint(x: margin + side * 0.055, y: margin + side * 0.06)
    /// Its tip goes to this place on the screen and follows it from there. With nil it returns to the mouse, unless it is needed again at once.
    func write(at point: NSPoint?, ink: LessonColor? = nil) {
        guard let point else { goal = nil; return }
        // Nothing flies across the screen for someone who has asked for less movement, and whoever asks a question needs the marker where they are.
        guard isOn, !still else { return }
        if recolors { paint(ink) }
        goal = point
        heard = CACurrentMediaTime()
        lifted = 0
        guard !inFlight else { return }
        inFlight = true
        hand = NSPoint(x: window.frame.minX + Self.tip.x, y: window.frame.minY + Self.tip.y)
        away = 0
        pen.removeAnimation(forKey: "transform.rotation.z")
        run()
    }
    /// Single: it takes the colour it draws with, and has the colour that was picked again when it is back at the pointer.
    var recolors = false { didSet { if recolors != oldValue { paint(picked) } } }
    private var picked: LessonColor? { LessonColor(rawValue: color.rawValue) }
    private var painted: LessonColor??
    private func paint(_ ink: LessonColor?) {
        let wanted: LessonColor?? = recolors ? .some(ink) : .none
        guard wanted != painted else { return }
        painted = wanted
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("marker paint \(recolors ? ink?.rawValue ?? "ink" : "plain") \(inFlight ? "flying" : "home") \(Date.now.timeIntervalSince1970)\n".utf8)) }
        #endif
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pen.contents = recolors ? MarkerTint.image(ink) : NSImage(named: "board-marker")
        CATransaction.commit()
    }
    private func land() {
        link?.invalidate()
        if recolors { paint(picked) }
        (link, goal, away, returning, inFlight, lean, size) = (nil, nil, 0, false, false, 0, 1)
        turn(0, 1)
    }
    private func turn(_ angle: Double, _ scale: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pen.setAffineTransform(CGAffineTransform(rotationAngle: angle).scaledBy(x: scale, y: scale))
        CATransaction.commit()
    }
    private var returning = false
    /// When it was last told where the line has got to.
    private var heard = 0.0
    @objc private func step(_ l: CADisplayLink) {
        let dt = ticked == 0 ? 1 / 60 : min(0.05, max(0.001, l.timestamp - ticked)), mouse = pointer
        ticked = l.timestamp
        (trail, pull) = Self.chase(trail, pull, to: mouse, dt)
        #if DEBUG
        if pretend != nil { trace.append(window.frame.origin) }
        #endif
        // The display is the pointer's: the trail can swing a little past the edge of it, where there is none.
        let screen = Self.screen(mouse)?.frame ?? window.frame, near = NSPoint(x: max(screen.minX, trail.x), y: max(screen.minY, trail.y)), rest = Self.place(near, in: screen)
        if text != nil { caption.setFrameOrigin(Self.place(near, caption: caption.frame.size, in: screen)) }
        guard inFlight else {
            window.setFrameOrigin(rest)
            // It tips a little the way it is pulled. Not while it wobbles because it thinks.
            if mood != .thinking {
                lean += (max(-0.22, min(0.22, -pull.dx / 4500)) - lean) * (1 - exp(-dt / 0.08))
                turn(lean, 1)
            }
            if hypot(mouse.x - trail.x, mouse.y - trail.y) < 0.5, hypot(pull.dx, pull.dy) < 6 {
                (trail, pull, lean) = (mouse, .zero, 0)
                window.setFrameOrigin(Self.place(mouse, in: screen))
                // Also while it thinks: the wobble is drawn over it, and afterwards it stands straight.
                turn(0, 1)
                link?.invalidate()
                link = nil
            }
            return
        }
        // Nothing heard from the drawing for longer than a sentence takes: it stopped without lifting the pen. Back to the pointer
        // rather than wait there for good; within a sentence it rests where it stopped.
        if goal != nil, CACurrentMediaTime() - heard > 8 { goal = nil }
        if goal == nil { lifted += dt }
        let returns = goal == nil && lifted > 0.6 / flyBack
        // Needed again on its way home: it goes on from where it is.
        if returning, !returns { (hand, away) = (NSPoint(x: window.frame.minX + Self.tip.x, y: window.frame.minY + Self.tip.y), 1) }
        returning = returns
        away = min(1, max(0, away + (returns ? -dt * flyBack / 0.3 : dt / 0.22)))
        let old = hand
        if let goal { hand = Self.nearer(hand, to: goal, dt) }
        if returns, away <= 0 {
            // Back at the pointer, which it goes on following, in its own colour.
            (goal, away, returning, inFlight, lean, size) = (nil, 0, false, false, 0, 1)
            if recolors { paint(picked) }
            turn(0, 1)
            window.setFrameOrigin(rest)
            return animate()
        }
        let k = away * away * (3 - 2 * away), home = NSPoint(x: rest.x + Self.tip.x, y: rest.y + Self.tip.y)
        let at = returns || away < 1 && goal == nil ? NSPoint(x: home.x + (hand.x - home.x) * k, y: home.y + (hand.y - home.y) * k) : hand
        window.setFrameOrigin(NSPoint(x: at.x - Self.tip.x, y: at.y - Self.tip.y))
        // It leans into the way it goes and is a little larger while it flies, as if it were lifted.
        let speed = hypot(hand.x - old.x, hand.y - old.y) / dt, ease = 1 - exp(-dt / 0.05)
        lean += (max(-0.3, min(0.3, -(hand.x - old.x) / dt / 3200)) - lean) * ease
        size += ((speed > 900 ? 1.16 : 1) - size) * ease
        turn(lean, size)
    }
    /// A spring that is a little soft: about a tenth of a second behind a moving pointer, and when the pointer stops it arrives in about a
    /// third of a second, swinging only a hair past.
    static func chase(_ p: NSPoint, _ v: CGVector, to goal: NSPoint, _ dt: Double, stiffness w: Double = 16) -> (NSPoint, CGVector) {
        let damping = 0.8
        var (p, v, left) = (p, v, max(0, dt))
        // In small steps, or a slow frame would make it overshoot wildly.
        while left > 0 {
            let h = min(left, 1 / 240)
            left -= h
            v.dx += (w * w * (goal.x - p.x) - 2 * damping * w * v.dx) * h
            v.dy += (w * w * (goal.y - p.y) - 2 * damping * w * v.dy) * h
            (p.x, p.y) = (p.x + v.dx * h, p.y + v.dy * h)
        }
        return (p, v)
    }
    /// Close by, it is there at once, as a pen is where its line ends; a jump to the next stroke takes about a tenth of a second.
    static func nearer(_ p: NSPoint, to goal: NSPoint, _ dt: Double) -> NSPoint {
        let d = hypot(goal.x - p.x, goal.y - p.y)
        if d < 1 { return goal }
        let k = 1 - exp(-dt / (d < 24 ? 0.012 : 0.034))
        return NSPoint(x: p.x + (goal.x - p.x) * k, y: p.y + (goal.y - p.y) * k)
    }

    /// Drawn by the window server, so that a marker at rest costs next to nothing.
    private func animate() {
        for layer in [glow, core, pen] { layer.removeAllAnimations() }
        // A lean from following the pointer is not left behind when the wobble of thinking ends.
        if !inFlight { lean = 0; turn(0, 1) }
        // At rest it breathes a few times and then only glows.
        (glow.opacity, core.opacity) = mood == .idle ? (0.7, 0.8) : (1, 1)
        pen.contentsScale = window.backingScaleFactor
        guard isOn, !still else { return glow.opacity = mood == .idle ? 0.7 : 1 }
        func pulse(_ layer: CALayer, _ key: String, _ from: Double, _ to: Double, _ seconds: Double) {
            let a = CABasicAnimation(keyPath: key)
            (a.fromValue, a.toValue, a.duration, a.autoreverses, a.repeatCount) = (from, to, seconds, true, mood == .idle ? 6 : .infinity)
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(a, forKey: key)
        }
        let seconds = mood == .idle ? 0.8 : 0.35
        pulse(glow, "opacity", mood == .idle ? 0.35 : 0.6, 1, seconds)
        pulse(glow, "transform.scale", mood == .idle ? 0.7 : 0.9, mood == .idle ? 1.05 : 1.5, seconds)
        pulse(core, "opacity", 0.4, 1, seconds)
        if mood == .thinking, !inFlight { pulse(pen, "transform.rotation.z", -0.09, 0.09, 0.22) }
    }
}

extension MarkerColor {
    var glow: NSColor {
        switch self {
        case .blue: NSColor(srgbRed: 0.16, green: 0.62, blue: 1, alpha: 1)
        case .red: NSColor(srgbRed: 1, green: 0.27, blue: 0.23, alpha: 1)
        case .yellow: NSColor(srgbRed: 1, green: 0.8, blue: 0.1, alpha: 1)
        case .green: NSColor(srgbRed: 0.2, green: 0.83, blue: 0.4, alpha: 1)
        case .purple: NSColor(srgbRed: 0.7, green: 0.42, blue: 1, alpha: 1)
        }
    }
}

@Observable private final class CaptionText { var text = "" }

private struct CaptionView: View {
    let words: CaptionText
    var body: some View {
        // The newest words matter most.
        Text(words.text).font(.system(size: 14, weight: .medium)).lineLimit(3).truncationMode(.head)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.black.opacity(0.78), in: .rect(cornerRadius: 12)).foregroundStyle(.white)
            .frame(width: 340, height: 96, alignment: .topLeading)
            .accessibilityHidden(true)
    }
}

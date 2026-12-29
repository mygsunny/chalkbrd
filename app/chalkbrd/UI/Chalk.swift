import AppKit

/// Beta, instead of the marker: a box of chalk in the colours of the notepads. It trails behind the pointer like the mouse trails of old,
/// waits in a dock of its own that can be dragged anywhere, or is a single stick that takes the colour it draws with.
/// The stick of the colour that is being drawn flies over and draws it, as the marker does: the same spring after the pointer, the same flight.
final class Chalk: NSObject {
    enum Mode: String, Codable, CaseIterable { case trail, stack, fan, row, column, single }

    /// How the chalk looks and moves, from the settings.
    struct Look: Equatable {
        var style = ChalkStyle.drawn
        /// Times the usual size.
        var size = 1.0
        /// How quickly the trail catches up with the pointer, and how far it strings out behind it: 0 to 1, a half as before.
        var speed = 0.5, length = 0.5
        /// Points between the sticks of a dock in a row or a column.
        var spacing = 4.0
        /// How far the fan opens, in degrees: 180 is a half circle, 360 all the way round like a clock.
        var fanDegrees = 180.0
        /// How far the tips of the fan are from its middle, in lengths of a stick.
        var fanReach = 1.1
        /// How the sticks float at rest: which end is heavy and moves less, and how much less, from 0 (as much as the other) to 1 (not at all).
        var weight = FloatWeight.top, heaviness = 0.8
        /// How far they float, times the usual, and how quickly: below 1 they hover, above it they move fast.
        var floatRange = 1.0, floatSpeed = 1.0
        /// How strongly the sticks of a dock swing when it is dragged: 0 not at all, 1 as usual, 2 twice as far.
        var swing = 1.0
    }

    /// When the floating began, for every stick: animations made again later go on in step with it.
    private static let epoch = CACurrentMediaTime()
    /// The colours in the order of a box of chalk; the one of the marker comes first. Nil is the dark ink of the writing.
    static let inks: [LessonColor?] = [.blue, .teal, .green, .yellow, .orange, .red, .pink, .purple, nil]
    /// The size of a stick at 1×.
    static let baseLength = 46.0

    private let grip = ChalkGrip()
    private var sticks: [Stick] = []
    private var monitors: [Any] = [], observers: [any NSObjectProtocol] = []
    private var link: CADisplayLink?, ticked = 0.0, timer: Timer?, last = NSPoint.zero
    /// The trail: a point that springs after the pointer, and the way it went, which the sticks follow each a little later than the one before.
    private var head = NSPoint.zero, headPull = CGVector.zero, path: [(time: Double, at: NSPoint)] = []
    /// How fast the dock is being dragged, in points a second, and when it last moved.
    private var dockSpeed = CGVector.zero, lastGrip: (at: NSPoint, time: Double)?, gripTime = 0.0
    private var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    #if DEBUG
    /// A pointer that only tests move.
    static var pretend: NSPoint?
    private var pointer: NSPoint { Self.pretend ?? NSEvent.mouseLocation }
    var isRunning: Bool { link != nil }
    /// Where each stick's tip is, its colour first, for tests.
    var places: String {
        sticks.enumerated().map { i, s in "\(s.ink?.rawValue ?? "ink") \(Int(s.shown.x)) \(Int(s.shown.y)) \(s.flying ? "flying" : "")\(shows(i) ? "" : " hidden")\(s.painted != s.ink ? " painted \(s.painted?.rawValue ?? "ink")" : "") swing \(String(format: "%.3f", s.swing))" }.joined(separator: "\n")
    }
    #else
    private var pointer: NSPoint { NSEvent.mouseLocation }
    #endif

    var mode = Mode.trail {
        didSet {
            guard mode != oldValue else { return }
            // The trail starts from the pointer, not from where it was when the trail was last left.
            if mode == .trail { (head, headPull, path) = (pointerTip(), .zero, []) }
            // Each stick in its own colour again: a single stick may have been left in the colour it last drew with.
            for s in sticks where !s.flying { s.paint(mode == .single && s === sticks.first ? front : s.ink) }
            stack(); arrange(); animate()
        }
    }
    var look = Look() {
        didSet {
            guard look != oldValue else { return }
            if look.style != oldValue.style || look.size != oldValue.size { make() } else { arrange(); animate() }
        }
    }
    /// The colour that comes first, in front of the others; a single stick goes back to it after drawing.
    var front = LessonColor.blue { didSet { if front != oldValue { order(); arrange(); animate() } } }
    var mood = Marker.Mood.idle { didSet { if mood != oldValue { animate(); if mood != .listening, spinCenter == nil, let wanted { go(around: wanted) } } } }
    /// Points between the pointer and the tip.
    var distance = 9.0 { didSet { if isOn { run() } } }
    /// The lower left corner of the dock, on the screen. Nil puts it at the lower right of the main display.
    /// The display the dock was put on, when that was another one than now.
    var dockScreen: NSRect?
    var dock: NSPoint? { didSet { if isOn, !follows, !grip.isMoving { arrange() } } }
    /// The dock was put somewhere by hand.
    var onDocked: ((NSPoint) -> Void)?
    /// The display it is at home on, as long as nobody has put its dock somewhere.
    var home: () -> NSScreen? = { nil }
    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if isOn { begin() } else { end() }
        }
    }

    private var length: Double { Self.baseLength * look.size }
    private var thick: Double { look.style.thickness * Self.baseLength * look.size }
    /// It goes with the pointer, instead of waiting in a dock.
    private var follows: Bool { mode == .trail || mode == .single }
    /// A single stick shows only the first.
    private func shows(_ i: Int) -> Bool { mode != .single || i == 0 }

    static func panel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        (p.isOpaque, p.backgroundColor, p.hasShadow, p.ignoresMouseEvents) = (false, .clear, false, true)
        (p.hidesOnDeactivate, p.canHide, p.isReleasedWhenClosed, p.animationBehavior) = (false, false, false, .none)
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.title = "Chalk"
        p.setAccessibilityElement(false)
        return p
    }

    override init() {
        super.init()
        make()
        grip.onMove = { [weak self] in self?.gripMoved() }
        grip.onDrop = { [weak self] in guard let self, let dock else { return }; onDocked?(dock) }
    }

    /// The sticks, made again in the style and size wanted; where they were is kept.
    private func make() {
        let old = Dictionary(uniqueKeysWithValues: sticks.map { ($0.ink, $0) })
        for s in sticks { s.window.orderOut(nil) }
        sticks = Self.inks.map { ink in
            let s = Stick(ink: ink, style: look.style, length: length, thick: thick)
            if let o = old[ink] { (s.tip, s.shown, s.angle) = (o.tip, o.shown, o.angle) }
            return s
        }
        link?.invalidate()
        link = nil
        order()
        guard isOn else { return }
        arrange(at: true)
        stack()
        animate()
        // New sticks while going round: they join the ring afresh.
        if let c = spinCenter { (spinCenter, spinHeld) = (nil, false); spin(around: c) }
    }

    /// Where the sticks are now, and how they lie: from there they fly to the tray while somebody draws by hand.
    var whereabouts: [LessonColor?: (at: NSPoint, angle: Double)] { isOn ? Dictionary(uniqueKeysWithValues: sticks.enumerated().filter { shows($0.offset) }.map { ($0.element.ink, ($0.element.shown, $0.element.angle)) }) : [:] }

    // MARK: Turning on and off

    private func begin() {
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: moves, handler: { [weak self] _ in self?.moved() }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: moves, handler: { [weak self] e in self?.moved(); return e }) { monitors.append(m) }
        observers = [(NSWorkspace.shared.notificationCenter, NSWorkspace.activeSpaceDidChangeNotification), (NSWorkspace.shared.notificationCenter, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification),
                     (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification)].map { center, name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.arrange(); self?.stack(); self?.animate() } }
        }
        // Pointers that only move by themselves, as on a drag in another app, are noticed as well.
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.moved() } }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        timer = t
        arrange(at: true)
        stack()
        animate()
    }
    private func end() {
        link?.invalidate()
        link = nil
        timer?.invalidate()
        timer = nil
        monitors.forEach(NSEvent.removeMonitor)
        for o in observers { NotificationCenter.default.removeObserver(o); NSWorkspace.shared.notificationCenter.removeObserver(o) }
        (monitors, observers) = ([], [])
        for s in sticks { s.land(); s.paint(s.ink); s.window.orderOut(nil) }
        (spinCenter, lastCenter, spinHeld) = (nil, nil, false)
        _ = lights.update(center: nil, radius: 0, widest: 0, length: 0, spokes: true, effects: SpinEffects())
        wanted = nil
        grip.orderOut(nil)
    }

    private func moved() {
        let mouse = pointer
        guard mouse != last else { return }
        last = mouse
        // Nothing swings after the pointer for someone who has asked for less movement: it is there at once.
        if follows { still ? arrange(at: true) : run() }
    }

    /// The first colour in front, the rest behind it in the order of the box.
    private func order() {
        sticks.sort { a, b in a.ink == front ? b.ink != front : b.ink == front ? false : Self.rank(a.ink) < Self.rank(b.ink) }
        for (i, s) in sticks.enumerated() { s.layer.zPosition = Double(sticks.count - i) }
        stack()
    }
    /// Each stick has a small window of its own, so that it shows on whatever display it is on; the first one lies on top.
    private func stack() {
        guard isOn else { return }
        for (i, s) in sticks.enumerated() where !shows(i) { s.window.orderOut(nil) }
        for (i, s) in sticks.enumerated().reversed() where shows(i) && !s.flying { s.window.orderFrontRegardless() }
        for (i, s) in sticks.enumerated() where shows(i) && s.flying { s.window.orderFrontRegardless() }
    }
    private static func rank(_ ink: LessonColor?) -> Int { inks.firstIndex(of: ink) ?? inks.count }

    /// Everything goes to where it belongs now; at once when `at`, or when nothing should move.
    private func arrange(at: Bool = false) {
        guard isOn else { return }
        placeGrip()
        if follows || still { for s in sticks { (s.swing, s.swingSpeed) = (0, 0) } }
        if at || still {
            (head, headPull, path) = (pointerTip(), .zero, [])
            for (i, s) in sticks.enumerated() where !s.flying { (s.tip, s.pull, s.angle) = (home(i), .zero, rest(i)); s.shown = s.tip }
            draw()
        } else { run() }
    }

    // MARK: Where they rest

    /// The way the body of a stick lies from its tip: up and to the right, like the marker.
    private static let leaning = 50.0 * .pi / 180
    /// Each stick behind the first lies a little further on and turned a little more, sideways to the body, so that each one shows beside
    /// the one in front of it, as chalk does that is held together in one hand.
    private var behind: CGVector { CGVector(dx: 3.6 * look.size * look.style.thickness / ChalkStyle.soft.thickness, dy: -1.6 * look.size * look.style.thickness / ChalkStyle.soft.thickness) }
    private static let turned = 0.035

    /// Where the tip of the pointer's stick goes: beside the pointer, on the display.
    private func pointerTip() -> NSPoint {
        let mouse = pointer, screen = Self.screen(mouse)?.frame ?? .zero, g = max(0, min(80, distance)) + 2
        let reach = length * 0.8 + (mode == .single ? 0 : Double(sticks.count) * 4)
        return NSPoint(x: min(mouse.x + g, screen.maxX - reach), y: min(mouse.y + g, screen.maxY - reach))
    }
    /// The angle of the body at rest, from the positive x axis.
    private func rest(_ i: Int) -> Double {
        switch mode {
        case .trail, .stack: Self.leaning + Double(i) * Self.turned
        case .single: Self.leaning
        case .fan: fanAngle(i) + .pi
        case .row: -.pi / 2
        case .column: 0
        }
    }
    /// The direction of each tip from the middle of the fan: opened around straight up, or all the way round like the hours of a clock.
    private func fanAngle(_ i: Int) -> Double {
        let n = Double(sticks.count), open = max(1, min(360, look.fanDegrees)) * .pi / 180
        // All the way round, the last would lie on the first: the steps are as many as the sticks.
        let step = open >= 2 * .pi - 0.001 ? open / n : open / max(1, n - 1)
        let first = .pi / 2 + (open >= 2 * .pi - 0.001 ? 0 : open / 2)
        return first - Double(i) * step
    }
    /// The tip of each stick in its dock, from the dock's own corner, before it is moved to its place.
    private func slot(_ i: Int) -> NSPoint {
        switch mode {
        case .trail, .stack, .single: return NSPoint(x: Double(i) * behind.dx, y: Double(i) * behind.dy)
        case .fan:
            let a = fanAngle(i), r = length * max(0.2, look.fanReach)
            return NSPoint(x: cos(a) * r, y: sin(a) * r)
        case .row: return NSPoint(x: Double(i) * (thick + space), y: length)
        case .column: return NSPoint(x: 0, y: -Double(i) * (thick + space))
        }
    }
    /// Between two sticks: as wanted, or less on a display that is too small for that.
    private var space: Double {
        let screen = (home() ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1512, height: 859), n = Double(sticks.count)
        return Self.space(look.spacing, thick: thick, count: n, room: mode == .row ? screen.width : screen.height)
    }
    static func space(_ wanted: Double, thick: Double, count n: Double, room: Double) -> Double { min(wanted, max(1, (room * 0.92 - (n + 2) * thick) / max(1, n - 1))) }
    /// The usual place of a column: tucked into the right edge, a little above the middle, with the tips and a third of each stick to be seen. `isOpen`: another display
    /// or the Dock of macOS begins at that edge, where the rest of them would lie on it; then they stay whole beside it.
    static func usual(_ size: NSSize, thick: Double, length: Double, free: NSRect, whole: NSRect, isOpen: Bool) -> NSPoint {
        let y = free.minY + free.height * 0.548 - size.height / 2
        return NSPoint(x: isOpen ? free.maxX - size.width : whole.maxX - thick - length * 0.342, y: min(max(y, free.minY), max(free.minY, free.maxY - size.height)))
    }
    /// The same place on another display: as far from the edge it is nearer to, and as high for the height there is.
    static func carried(_ corner: NSPoint, size: NSSize, from a: NSRect, to b: NSRect) -> NSPoint {
        guard a.width > 0, a.height > 0, a != b else { return corner }
        let isRight = corner.x + size.width / 2 > a.midX, share = (corner.y + size.height / 2 - a.minY) / a.height
        return NSPoint(x: isRight ? b.maxX - (a.maxX - corner.x) : b.minX + corner.x - a.minX, y: b.minY + share * b.height - size.height / 2)
    }
    /// What the sticks of the dock cover, from its own corner.
    private func slotBounds() -> NSRect {
        (0..<sticks.count).map { i -> NSRect in
            let t = slot(i), a = rest(i), e = NSPoint(x: t.x + cos(a) * length, y: t.y + sin(a) * length)
            return NSRect(x: min(t.x, e.x), y: min(t.y, e.y), width: abs(e.x - t.x), height: abs(e.y - t.y)).insetBy(dx: -thick, dy: -thick)
        }.reduce(NSRect.null) { $0.union($1) }
    }
    /// How much of the dock stays on the display when it is pushed past an edge, out of the way.
    static let showing = 0.1
    /// The lower left corner of the dock: where it was put, with at least a tenth of it still on a display, so it can be taken back.
    private func dockCorner() -> NSPoint {
        let size = slotBounds().size
        let here = home()?.frame ?? NSScreen.main?.frame
        // The display its middle is on, or the nearest; never the one with the key window, which changes by itself.
        func display(_ d: NSPoint) -> NSScreen? { let m = NSPoint(x: d.x + size.width / 2, y: d.y + size.height / 2); return NSScreen.screens.first { $0.frame.contains(m) } ?? NSScreen.screens.min { Self.distance(m, $0.frame) < Self.distance(m, $1.frame) } }
        if let d = dock, let to = here ?? display(d)?.frame {
            // Put there on another display, or on this one when it had another size.
            return Self.kept(Self.carried(d, size: size, from: dockScreen ?? display(d)?.frame ?? to, to: to), size: size, on: to)
        }
        guard let screen = home() ?? NSScreen.main ?? NSScreen.screens.first else { return .zero }
        let free = screen.visibleFrame, whole = screen.frame
        guard mode == .column else { return NSPoint(x: free.maxX - size.width - 36, y: free.minY + 36) }
        let isOpen = free.maxX < whole.maxX - 1 || NSScreen.screens.contains { $0 != screen && abs($0.frame.minX - whole.maxX) < 2 && $0.frame.maxY > whole.minY && $0.frame.minY < whole.maxY }
        return Self.usual(size, thick: thick, length: length, free: free, whole: whole, isOpen: isOpen)
    }
    /// A corner moved so that at least `showing` of a box that size stays on the display in each direction.
    static func kept(_ corner: NSPoint, size: NSSize, on display: NSRect) -> NSPoint {
        let w = size.width * (1 - showing), h = size.height * (1 - showing)
        return NSPoint(x: max(display.minX - w, min(corner.x, display.maxX - size.width + w)), y: max(display.minY - h, min(corner.y, display.maxY - size.height + h)))
    }
    /// Where the tip of a stick that does not fly goes now.
    private func home(_ i: Int) -> NSPoint {
        if mode == .single { return pointerTip() }
        if mode == .trail {
            // Each one is where the head of the trail was a moment before the one in front of it: still, they lie on each other;
            // moving, they string out along the way it went.
            let k = Double(sticks[..<i].filter { !$0.flying }.count), p = trailed(ticked - k * gap)
            return NSPoint(x: p.x + k * behind.dx, y: p.y + k * behind.dy)
        }
        let b = slotBounds(), c = dockCorner(), s = slot(i)
        return NSPoint(x: c.x + s.x - b.minX, y: c.y + s.y - b.minY)
    }
    /// Where a stick that flies would rest: in its slot, or beside the pointer at its place in the pile.
    private func resting(_ i: Int) -> NSPoint {
        guard follows else { return home(i) }
        let base = pointerTip(), k = mode == .single ? 0 : Double(i)
        return NSPoint(x: base.x + k * behind.dx, y: base.y + k * behind.dy)
    }
    /// How stiff the spring after the pointer is: as fast as asked. In the trail the sticks keep close to the way the head went.
    private var lead: Double { 6 + max(0, min(1, look.speed)) * 20 }
    private func stiffness(_ i: Int) -> Double {
        if mode == .trail { return 40 }
        // Free in a dock: each a little differently, but close behind the dock, so that it lands near the mouse at once; only the turn
        // back upright takes its time.
        if loose { return max(11, 17 - 3 * look.swing) * (1 + Double(i % 4) * 0.08) }
        return lead
    }
    /// The sticks of a dock lie loose: dragged, they are left behind and find their way back.
    private var loose: Bool { !follows && look.weight == .free && !still && look.swing > 0 }
    /// How much later each stick of the trail is than the one in front of it, in seconds: longer, the trail strings out further.
    private var gap: Double { 0.012 + max(0, min(1, look.length)) * 0.1 }
    /// Where the head of the trail was at a moment: between the two places noted around it, or the oldest or newest there is.
    private func trailed(_ time: Double) -> NSPoint {
        guard let last = path.last else { return head }
        if time >= last.time { return last.at }
        guard let j = path.lastIndex(where: { $0.time <= time }) else { return path[0].at }
        let a = path[j], b = path[min(j + 1, path.count - 1)], f = b.time > a.time ? (time - a.time) / (b.time - a.time) : 0
        return NSPoint(x: a.at.x + (b.at.x - a.at.x) * f, y: a.at.y + (b.at.y - a.at.y) * f)
    }

    // MARK: The dock

    private func placeGrip() {
        guard isOn, !follows else { return grip.orderOut(nil) }
        let b = slotBounds(), c = dockCorner()
        grip.setFrame(NSRect(x: c.x, y: c.y, width: b.width, height: b.height), display: false)
        grip.orderFrontRegardless()
    }
    /// Dragged by hand: the sticks go with it at once, and the place is kept when it is let go.
    private func gripMoved() {
        guard grip.isMoving else { return }
        // How fast it goes, smoothed a little: the sticks swing from it.
        dock = grip.frame.origin
        // From where the dock really is, kept on the display: held at an edge, it does not move, and nothing swings.
        let now = CACurrentMediaTime(), at = dockCorner()
        if let last = lastGrip, now - last.time > 0.001, now - last.time < 0.2 {
            let k = 1 / (now - last.time), v = CGVector(dx: (at.x - last.at.x) * k, dy: (at.y - last.at.y) * k)
            dockSpeed = CGVector(dx: dockSpeed.dx * 0.4 + v.dx * 0.6, dy: dockSpeed.dy * 0.4 + v.dy * 0.6)
        }
        (lastGrip, gripTime) = ((at, now), now)
        // Loose sticks are not carried: they follow on their springs, behind, and the wind of the drag bends them.
        if loose { return run() }
        for (i, s) in sticks.enumerated() where !s.flying { (s.tip, s.pull) = (home(i), .zero); s.shown = s.tip }
        draw()
        run()
    }
    /// One step of the swing of a docked stick: it hangs from the point it floats about, and its light end lags behind the way the dock is
    /// dragged, then swings back past where it rests a few times when the dock stops, as a weight would.
    private func swingStep(_ s: Stick, _ i: Int, _ dt: Double) -> Bool {
        // Not for someone who asked for less movement, and only in a dock: anywhere else it lies still.
        guard !follows, !still else { (s.swing, s.swingSpeed) = (0, 0); return false }
        guard look.swing > 0 || s.swing != 0 else { return false }
        let a = rest(i), along = swingPivot(a)
        // From the point it turns about towards the end that moves: for loose chalk, from its back end to its tip.
        let far = length - along >= along ? 1.0 : -1.0, d = CGVector(dx: cos(a) * far, dy: sin(a) * far)
        // Loose chalk is bent back by the wind of the drag, further the faster, and slides back without swinging much; hanging chalk swings.
        let (gain, most, w, z) = loose ? (0.0008, 0.95, 5.0, 0.75) : (0.0005, 0.55, 9.0, 0.3)
        // Pushed across by the drag; and a little sideways even when the drag runs along it, this way or that from stick to stick, so
        // that none stands still while the others move.
        let u = dockSpeed, across = d.dy * u.dx - d.dx * u.dy, lengthwise = (d.dx * u.dx + d.dy * u.dy) * (i % 2 == 0 ? 1 : -1) * 0.35
        let target = max(-most, min(most, look.swing * gain * (across + lengthwise)))
        var left = dt
        while left > 0 {
            let h = min(left, 1 / 240)
            left -= h
            s.swingSpeed += (w * w * (target - s.swing) - 2 * z * w * s.swingSpeed) * h
            s.swing += s.swingSpeed * h
        }
        if abs(target) < 0.0005, abs(s.swing) < 0.0008, abs(s.swingSpeed) < 0.005 { (s.swing, s.swingSpeed) = (0, 0); return false }
        return true
    }

    // MARK: Writing

    /// The tip of the stick of this colour goes to this place on the screen and follows it. With nil it goes home, unless it is needed again at once.
    /// A single stick takes on the colour instead.
    func write(at point: NSPoint?, ink: LessonColor?) {
        guard let point else {
            #if DEBUG
            Self.log("chalk lift \(sticks.filter(\.flying).count)")
            #endif
            for s in sticks where s.flying { s.goal = nil }
            return
        }
        #if DEBUG
        Self.log("chalk point \(ink?.rawValue ?? "ink") \(Int(point.x)) \(Int(point.y))")
        #endif
        // A drawing has begun: the ring breaks up, and the chalk that draws goes straight to its line.
        // Also while the ring is only broken for a moment, as while someone speaks: it must not come back over the drawing.
        if spinCenter != nil || wanted != nil { go(around: nil); spinHeld = wanted != nil }
        guard isOn, !still, let s = mode == .single ? sticks.first : sticks.first(where: { $0.ink == ink }) ?? sticks.first(where: { $0.ink == nil }) else { return }
        if mode == .single { s.paint(ink) }
        // Another colour: the one that drew goes home, unless it is still drawing a line of its own beside this one.
        for other in sticks where other !== s && other.flying && other.goal != nil && !together.contains(Self.key(other.ink)) { (other.goal, other.lifted) = (nil, 1) }
        writer = s
        fly(s, to: point, ink: ink)
    }
    /// How fast a stick flies back once it has drawn, from the setting: 1 is as it was.
    var flyBack = 1.0
    /// The stick the pen moved last.
    private weak var writer: Stick?
    /// The colours that draw, or wait over the sheet for their next line, while a drawing is not finished: none of them is sent home by another.
    /// One that is no longer among them goes home.
    var together: Set<String> = [] {
        didSet {
            for s in sticks where s.flying && s.goal != nil && !s.spinning && !together.contains(Self.key(s.ink)) && oldValue.contains(Self.key(s.ink)) { (s.goal, s.lifted) = (nil, 1) }
            #if DEBUG
            if together != oldValue { Self.log("chalk together \(together.sorted()) out \(sticks.filter { $0.flying && $0.goal != nil }.map { Self.key($0.ink) })") }
            #endif
        }
    }
    static func key(_ ink: LessonColor?) -> String { ink?.rawValue ?? "ink" }
    /// What the stick without a colour of its own draws with just now: black, gray or white. At home it is gray.
    var tone = ChalkTone.gray { didSet { if tone != oldValue { for s in sticks { s.tone = tone } } } }
    /// The stick of this colour draws its own line beside the others; with nil it goes home. Not with a single stick, which has only one colour at a time.
    func along(at point: NSPoint?, ink: LessonColor?) {
        guard mode != .single, let s = sticks.first(where: { $0.ink == ink }) ?? sticks.first(where: { $0.ink == nil }) else { return }
        guard let point else {
            if s.flying, s.goal != nil { (s.goal, s.lifted) = (nil, 1) }
            return
        }
        guard isOn, !still else { return }
        fly(s, to: point, ink: ink)
    }
    private func fly(_ s: Stick, to point: NSPoint, ink: LessonColor?) {
        if s.spinning, let i = sticks.firstIndex(where: { $0 === s }) { (s.spinning, s.leaves) = (false, .infinity); animate(i) }
        s.goal = point
        (s.lifted, s.heard) = (0, CACurrentMediaTime())
        if !s.flying {
            // It lifts off from where the swing has it, and comes back hanging still.
            let shift = swingShift(s)
            (s.shown, s.angle, s.swing, s.swingSpeed) = (NSPoint(x: s.shown.x + shift.dx, y: s.shown.y + shift.dy), s.angle + s.swing, 0, 0)
            (s.flying, s.hand, s.away) = (true, s.shown, 0)
            s.window.orderFrontRegardless()
            if let i = sticks.firstIndex(where: { $0 === s }) { animate(i) }
            #if DEBUG
            Self.log("chalk fly \(ink?.rawValue ?? "ink") \(Int(point.x)) \(Int(point.y)) drawing \(sticks.filter { $0.flying && $0.goal != nil }.count)")
            #endif
        }
        run()
    }

    // MARK: Waiting for a model

    /// Where the sticks go round while a model is being made, and since when.
    private var spinCenter: NSPoint?, spinStart = 0.0
    /// A drawing began while they went round: no more going round until the model is done.
    private var spinHeld = false
    /// How long between one stick's take-off and the next, how far from the middle they go round, and how fast: about two turns a second.
    static let spinGap = 0.12, spinTurns = 2.2
    /// How far the ring has turned and how far it is in growing and shrinking, both in rounds. Added up frame by frame, so that a speed
    /// changed meanwhile goes on from there instead of jumping.
    private var turned = 0.0, grown = 0.0
    private var spinRadius: Double { (spinStyle == .spokes ? max(22, length * 0.4) : max(40, length * 0.95)) * max(0.3, spinSpread) }
    /// The light and dust that go with the spin, each on or off.
    var spinEffects = SpinEffects() { didSet { if spinEffects != oldValue { for i in sticks.indices where sticks[i].spinning && sticks[i].flying { animate(i) } } } }
    private let lights = SpinLights()
    /// Where the middle is now, asked each frame, so that the ring follows a window that is moved.
    var spinFollow: (() -> NSPoint?)?
    /// How the ring grows and shrinks, and how fast it turns.
    var spinMotion = SpinMotion()
    /// The ring's size at this moment, never larger than fits on the screen.
    private var ringRadius: Double {
        let most = (Self.screen(spinCenter ?? lastCenter ?? .zero)?.frame.height ?? 900) * 0.45
        return min(most, spinRadius * spinMotion.size(at: grown))
    }
    /// How far apart the sticks are while they go round: 1 is the size they have by themselves.
    var spinSpread = 1.0
    /// Side by side, as the spokes of a wheel, or head to tail round a ring.
    var spinStyle = SpinStyle.spokes
    /// While a model is being made the sticks fly one by one to the middle and go round it fast; told nil, they fly back one by one.
    func spin(around center: NSPoint?) {
        // What is asked is kept, so that the ring comes back after it was broken up for a moment, as while someone speaks.
        wanted = center
        if center == nil { spinHeld = false }
        go(around: center)
    }
    private var wanted: NSPoint?
    private func go(around center: NSPoint?) {
        guard let center, isOn, !still, !spinHeld, mood != .listening else {
            guard spinCenter != nil else { return }
            #if DEBUG
            Self.log("chalk spin end")
            #endif
            spinCenter = nil
            // They leave the ring one after the other, in the order they came.
            let now = CACurrentMediaTime()
            for (i, s) in sticks.enumerated() where s.spinning {
                // One that had not taken off yet stays home, floating again.
                if s.flying { s.leaves = now + Double(s.ring) * Self.spinGap } else { (s.spinning, s.leaves) = (false, .infinity); animate(i) }
            }
            return run()
        }
        if spinCenter == nil {
            #if DEBUG
            Self.log("chalk spin \(Int(center.x)) \(Int(center.y))")
            #endif
            let going = sticks.indices.filter(shows)
            if sticks.contains(where: \.spinning), going.allSatisfy({ sticks[$0].ring < spinCount }) {
                // Back before all had left: the ring goes on turning where it was, and those still in it stay in their places.
                for i in going { if !sticks[i].flying { sticks[i].inRing = false }; (sticks[i].spinning, sticks[i].leaves) = (true, .infinity) }
            } else {
                spinStart = CACurrentMediaTime()
                (turned, grown) = (0, 0)
                spinCount = going.count
                for (n, i) in going.enumerated() { (sticks[i].spinning, sticks[i].ring, sticks[i].leaves, sticks[i].inRing) = (true, n, .infinity, false) }
            }
        }
        spinCenter = center
        run()
    }
    /// Lifts a stick off from where the swing has it, as it does to draw.
    private func takeOff(_ s: Stick, _ i: Int) {
        let shift = swingShift(s)
        (s.shown, s.angle, s.swing, s.swingSpeed) = (NSPoint(x: s.shown.x + shift.dx, y: s.shown.y + shift.dy), s.angle + s.swing, 0, 0)
        (s.flying, s.hand, s.away, s.goal, s.lifted) = (true, s.shown, 0, nil, 0)
        s.window.orderFrontRegardless()
        animate(i)
    }
    /// Where a stick of the ring is now: the ring turns all the time, each stick at its own place in it.
    private func ringPlace(_ s: Stick) -> (at: NSPoint, angle: Double)? {
        let count = max(1, spinCount)
        guard let c = spinCenter ?? lastCenter else { return nil }
        let turn = 2 * .pi * (Double(s.ring) / Double(count) + turned), r = ringRadius
        // Spokes point out from the middle, worn tip inward; in a ring each follows the one before, nose first.
        return (NSPoint(x: c.x + r * cos(turn), y: c.y + r * sin(turn)), spinStyle == .spokes ? turn : turn - .pi / 2)
    }
    private var lastCenter: NSPoint?, spinCount = 1

    // MARK: Moving

    private func run() {
        guard isOn, link == nil, let view = sticks.first?.window.contentView else { return draw() }
        ticked = 0
        let l = view.displayLink(target: self, selector: #selector(step))
        l.add(to: .main, forMode: .common)
        link = l
    }
    @objc private func step(_ l: CADisplayLink) {
        let dt = ticked == 0 ? 1 / 60 : min(0.05, max(0.001, l.timestamp - ticked))
        ticked = l.timestamp
        var busy = false
        // The dock is not dragged any more, or is held still: it has no speed left to swing from.
        if !grip.isMoving || ticked - gripTime > 0.06 { dockSpeed = CGVector(dx: dockSpeed.dx * exp(-dt / 0.04), dy: dockSpeed.dy * exp(-dt / 0.04)) }
        if !grip.isMoving { lastGrip = nil }
        if mode == .trail {
            // After a rest, the head was where it rested until now, not on its way from there all that time.
            if path.last.map({ $0.time < ticked - 0.05 }) ?? true { path.append((ticked - dt, head)) }
            let goal = pointerTip()
            (head, headPull) = Marker.chase(head, headPull, to: goal, dt, stiffness: lead)
            if hypot(goal.x - head.x, goal.y - head.y) < 0.5, hypot(headPull.dx, headPull.dy) < 6 { (head, headPull) = (goal, .zero) } else { busy = true }
            // Kept as long as the last stick needs it.
            path.append((ticked, head))
            let keep = ticked - Double(sticks.count) * gap - 0.1
            if let first = path.firstIndex(where: { $0.time >= keep }), first > 1 { path.removeFirst(first - 1) }
        }
        // Reduce Motion turned on, or someone speaks: the ring breaks up.
        if spinCenter != nil, still || mood == .listening { go(around: nil) }
        if let old = spinCenter, let moved = spinFollow?() {
            // The window came up or went, or the pointer moved to another screen: the sticks fly across to the ring there.
            if hypot(moved.x - old.x, moved.y - old.y) > 40 { for s in sticks where s.spinning { s.inRing = false } }
            spinCenter = moved
        }
        if spinCenter != nil || sticks.contains(where: \.spinning) { (turned, grown) = (turned + spinMotion.turns * dt, grown + spinMotion.rounds * dt) }
        // The light comes up under the chalk: whatever flies is brought back in front of it.
        if lights.update(center: spinCenter, radius: ringRadius, widest: spinRadius * spinMotion.widest, length: length, spokes: spinStyle == .spokes, effects: spinEffects) {
            for s in sticks where s.flying { s.window.orderFrontRegardless() }
        }
        if let c = spinCenter {
            lastCenter = c
            // Each takes off a little after the one before.
            for (i, s) in sticks.enumerated() where shows(i) && s.spinning && !s.flying && ticked >= spinStart + Double(s.ring) * Self.spinGap { takeOff(s, i) }
            busy = true
        }
        for (i, s) in sticks.enumerated() where shows(i) {
            if s.flying { busy = fly(s, i, dt) || busy; continue }
            busy = swingStep(s, i, dt) || busy
            let goal = home(i)
            (s.tip, s.pull) = Marker.chase(s.tip, s.pull, to: goal, dt, stiffness: stiffness(i))
            if loose {
                // On a short leash: left behind by a third of its length at most, then pulled along, so it lands close to the mouse.
                // Each its own length, so that the dock comes apart a little and finds itself again.
                let own = 0.55 + 0.45 * Double((i * 5) % 9) / 8
                let leash = length * (0.15 + 0.1 * max(0, min(2, look.swing))) * own, d = hypot(s.tip.x - goal.x, s.tip.y - goal.y)
                if d > leash {
                    let k = leash / d
                    s.tip = NSPoint(x: goal.x + (s.tip.x - goal.x) * k, y: goal.y + (s.tip.y - goal.y) * k)
                    s.pull = CGVector(dx: s.pull.dx * 0.5, dy: s.pull.dy * 0.5)
                }
            }
            // It tips a little the way it is pulled, and is turned the way it belongs.
            let lean = follows ? max(-0.22, min(0.22, -s.pull.dx / 4500)) : 0
            s.angle += (rest(i) + lean - s.angle) * (1 - exp(-dt / 0.08))
            s.size += (1 - s.size) * (1 - exp(-dt / 0.05))
            s.shown = s.tip
            if hypot(goal.x - s.tip.x, goal.y - s.tip.y) < 0.5, hypot(s.pull.dx, s.pull.dy) < 6, abs(rest(i) - s.angle) < 0.002 {
                (s.tip, s.pull, s.angle, s.size) = (goal, .zero, rest(i), 1)
                s.shown = goal
            } else { busy = true }
        }
        draw()
        if !busy {
            link?.invalidate()
            link = nil
            order()
        }
    }
    /// One step of a stick that draws, or flies to its line or home: as the marker does it.
    private func fly(_ s: Stick, _ i: Int, _ dt: Double) -> Bool {
        // Nothing heard from the drawing for longer than a sentence takes: it stopped without lifting the pen. The stick goes home rather
        // than wait there for good; it comes back if the drawing goes on. Within a sentence the pen rests where it stopped, as it should.
        if s.spinning {
            let now = CACurrentMediaTime()
            // Its turn to leave the ring: it flies home from where it is.
            if now >= s.leaves || mood == .listening { (s.spinning, s.leaves, s.goal, s.lifted) = (false, .infinity, nil, 1); animate(i) }
            else if let place = ringPlace(s) {
                // It comes in quickly and then keeps its place in the ring, nose first.
                s.away = min(1, s.away + dt / 0.22)
                // Once in its place it stays there: a wide ring turns faster than a stick can follow, and one chasing its place would
                // keep turning between nose first and the way it goes.
                let d = hypot(place.at.x - s.hand.x, place.at.y - s.hand.y)
                // It catches up quickly and is in its place a moment after it is fully out, however fast a wide ring turns.
                if d < 16 || s.away >= 1 && d < 60 { s.inRing = true }
                s.hand = s.inRing ? place.at : Marker.nearer(s.hand, to: place.at, dt * 6)
                let k = s.away * s.away * (3 - 2 * s.away), home = resting(i)
                s.shown = NSPoint(x: home.x + (s.hand.x - home.x) * k, y: home.y + (s.hand.y - home.y) * k)
                // It faces as it will in the ring from the moment it leaves, not the way it flies: one still on its way would stand across it.
                let ease = 1 - exp(-dt / 0.04)
                s.angle += remainder(place.angle - s.angle, 2 * .pi) * ease
                s.size += (1.1 - s.size) * ease
                #if DEBUG
                if now - s.lagLogged > 0.1 {
                    s.lagLogged = now
                    Self.log("chalk ring \(s.ring) \(Self.key(s.ink)) in \(s.inRing) off \(Int(abs(remainder(place.angle - s.angle, 2 * .pi)) * 180 / .pi)) far \(Int(d))")
                }
                #endif
                return true
            }
        }
        // Forgotten after a while; one that waits for the rest of a drawing waits longer, as the AI may still be writing it.
        if s.goal != nil, CACurrentMediaTime() - s.heard > (s === writer || together.contains(Self.key(s.ink)) ? 30 : 8) { s.goal = nil }
        if s.goal == nil { s.lifted += dt }
        let returns = s.goal == nil && s.lifted > 0.6 / flyBack
        if s.returning, !returns { (s.hand, s.away) = (s.shown, 1) }
        s.returning = returns
        s.away = min(1, max(0, s.away + (returns ? -dt * flyBack / 0.3 : dt / 0.22)))
        let old = s.hand
        if let goal = s.goal { s.hand = Marker.nearer(s.hand, to: goal, dt) }
        let home = resting(i)
        if returns, s.away <= 0 {
            // Back where it belongs: from here the spring takes it, as it does the others. A single stick has its own colour again.
            (s.flying, s.goal, s.returning, s.tip, s.pull) = (false, nil, false, home, .zero)
            animate(i)
            s.paint(mode == .single ? front : s.ink)
            if s.painted == nil { tone = .gray }
            #if DEBUG
            Self.log("chalk home \(s.ink?.rawValue ?? "ink") \(Int(home.x)) \(Int(home.y))")
            #endif
            s.shown = home
            return true
        }
        let k = s.away * s.away * (3 - 2 * s.away)
        s.shown = returns || s.away < 1 && s.goal == nil ? NSPoint(x: home.x + (s.hand.x - home.x) * k, y: home.y + (s.hand.y - home.y) * k) : s.hand
        #if DEBUG
        if let goal = s.goal, CACurrentMediaTime() - s.lagLogged > 0.1 {
            s.lagLogged = CACurrentMediaTime()
            Self.log("chalk lag \(Self.key(s.ink)) \(Int(hypot(goal.x - s.shown.x, goal.y - s.shown.y))) away \(String(format: "%.2f", s.away)) goal \(Int(goal.x)) \(Int(goal.y))")
        }
        #endif
        // It leans into the way it goes and is a little larger while it flies, as if it were lifted; it writes leaning like the marker.
        let speed = hypot(s.hand.x - old.x, s.hand.y - old.y) / dt, ease = 1 - exp(-dt / 0.05)
        let lean = max(-0.3, min(0.3, -(s.hand.x - old.x) / dt / 3200))
        s.angle += (Self.leaning + lean - s.angle) * ease
        s.size += ((speed > 900 ? 1.16 : 1) - s.size) * ease
        return true
    }

    /// Each stick's window goes where its tip is; the stick turns and grows within it.
    private func draw() {
        guard isOn else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, s) in sticks.enumerated() where shows(i) {
            // A swing turns it about the point it hangs from, not its tip: the tip goes round that point.
            // The window goes with the stick; the swing is drawn inside it, in the same moment as the turn, so the two never part for a frame.
            let shift = s.flying ? .zero : swingShift(s)
            let origin = NSPoint(x: s.shown.x - s.room / 2, y: s.shown.y - s.room / 2)
            if s.window.frame.origin != origin { s.window.setFrameOrigin(origin) }
            let inside = CGPoint(x: s.room / 2 + shift.dx, y: s.room / 2 + shift.dy)
            if s.layer.position != inside { s.layer.position = inside }
            let scale = s.window.backingScaleFactor
            if s.layer.contentsScale != scale { s.layer.contentsScale = scale }
            s.layer.setAffineTransform(CGAffineTransform(rotationAngle: s.angle + (s.flying ? 0 : s.swing)).scaledBy(x: s.size, y: s.size))
        }
        CATransaction.commit()
    }

    /// How far the tip is moved by the swing, which turns the stick about the point it hangs from.
    /// How far from its tip a stick turns when it swings: loose chalk at its back end, as a stick held there in the wind; other chalk where
    /// it floats about.
    private func swingPivot(_ angle: Double) -> Double {
        loose ? length : Self.pivot(angle: angle, length: length, weight: look.weight, heaviness: look.heaviness, tipIsTop: mode == .fan)
    }
    private func swingShift(_ s: Stick) -> CGVector {
        guard s.swing != 0 else { return .zero }
        let along = swingPivot(s.angle)
        let v = CGVector(dx: cos(s.angle) * along, dy: sin(s.angle) * along), c = cos(s.swing), n = sin(s.swing)
        return CGVector(dx: v.dx - (v.dx * c - v.dy * n), dy: v.dy - (v.dx * n + v.dy * c))
    }
    private static func distance(_ p: NSPoint, _ r: NSRect) -> Double { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY)) }
    private static func screen(_ point: NSPoint) -> NSScreen? { NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? .main }

    // MARK: At rest

    /// Drawn by the window server, so that chalk at rest costs next to nothing: each stick sways and glows a little, each in its own time,
    /// and the front one shows what the app is doing, as the marker's glow does.
    private func animate() { for i in sticks.indices { animate(i) } }
    /// One stick, as it lies now: again when it takes off to draw and when it is back, since the way it lies decides where it turns.
    private func animate(_ i: Int) {
        do {
            let s = sticks[i]
            s.layer.removeAllAnimations()
            let first = i == 0
            s.layer.shadowRadius = first && mood != .idle ? 9 : 4
            s.layer.shadowOpacity = first && mood != .idle ? 0.9 : 0.35
            guard isOn, !still, shows(i) else { return }
            if s.spinning {
                // Going round: no floating, and with the glow on, a bright light that throbs.
                guard spinEffects.glow else { return }
                for (key, path, from, to) in [("spinGlow", "shadowOpacity", 0.55, 1.0), ("spinGlowSize", "shadowRadius", 5.0, 16.0)] {
                    let a = CABasicAnimation(keyPath: path)
                    (a.fromValue, a.toValue, a.duration, a.autoreverses, a.repeatCount) = (from, to, 0.32, true, .infinity)
                    a.timeOffset = Double(s.ring) * 0.07
                    s.layer.add(a, forKey: key)
                }
                return
            }
            func swing(_ key: String, _ path: String, _ from: Double, _ to: Double, _ seconds: Double, additive: Bool = true) {
                let a = CABasicAnimation(keyPath: path)
                (a.fromValue, a.toValue, a.duration, a.autoreverses, a.repeatCount, a.isAdditive) = (from, to, seconds, true, .infinity, additive)
                a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                a.timeOffset = Double(i) * 0.37
                // From one moment for all, not from when it is added: added again, it goes on where it was, and nothing jumps.
                a.beginTime = s.layer.convertTime(Self.epoch, from: nil)
                s.layer.add(a, forKey: key)
            }
            // It turns about a point along it, which the heavy end is near: that end moves little, the other swings. A turn by a about the
            // tip and a shift by a·(v.y, −v.x), with v from the tip to that point, is a turn about the point.
            let range = max(0.1, min(3, look.floatRange)), quick = max(0.2, min(3, look.floatSpeed))
            let a = 0.035 * range, swayTime = (1.7 + Double(i) * 0.19) / quick, bobTime = (2.2 + Double(i) * 0.13) / quick
            let angle = s.flying ? Self.leaning : rest(i), along = Self.pivot(angle: angle, length: length, weight: look.weight, heaviness: look.heaviness, tipIsTop: mode == .fan && !s.flying)
            let v = CGVector(dx: cos(angle) * along, dy: sin(angle) * along)
            // Even: the whole stick drifts, both ends alike, with only a little turn about its middle (v is to the middle then).
            let turn = look.weight.isEven ? a * 0.3 : a
            swing("sway", "transform.rotation.z", -turn, turn, swayTime)
            swing("swayX", "position.x", -turn * v.dy, turn * v.dy, swayTime)
            swing("swayY", "position.y", turn * v.dx, -turn * v.dx, swayTime)
            if look.weight.isEven { swing("drift", "position.x", -1.2 * range, 1.2 * range, swayTime * 1.3) }
            swing("bob", "position.y", -1.1 * range, 1.1 * range, bobTime)
            if first, mood == .listening { swing("glow", "shadowOpacity", 0.55, 1, 0.35, additive: false) }
            else if first, mood == .thinking { swing("glow", "shadowOpacity", 0.6, 0.95, 0.6, additive: false) }
            else { swing("glow", "shadowOpacity", 0.18, 0.5, 2.4 + Double(i) * 0.21, additive: false) }
            if first, mood == .thinking { swing("think", "transform.rotation.z", -0.09, 0.09, 0.22) }
        }
    }

    /// How far along the stick from its tip it turns when it floats: at the middle for even weight, towards the heavy end otherwise, the
    /// top or the bottom as it lies on the screen. A stick lying flat has no top: it turns about its middle.
    /// In a fan, whose sticks point every way, the top is the same end of each: its tip, outwards; not whichever end is higher, which
    /// would be the tip in the upper half and the inner end in the lower half.
    static func pivot(angle: Double, length: Double, weight: FloatWeight, heaviness: Double, tipIsTop: Bool = false) -> Double {
        let rises = sin(angle), middle = length / 2
        guard !weight.isEven, tipIsTop || abs(rises) > 0.2 else { return middle }
        // The far end is the top when the stick rises from its tip, or never when the tip is the top.
        let towardFar = tipIsTop ? weight == .bottom : (weight == .top) == (rises > 0)
        return middle + (towardFar ? 1 : -1) * max(0, min(1, heaviness)) * middle
    }

    #if DEBUG
    private static func log(_ line: String) {
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("\(line) \(Date.now.timeIntervalSince1970)\n".utf8)) }
    }
    /// The sticks as a picture of the display they are on.
    func snap(to url: URL) {
        // All the sticks on one picture of the display they are on, at twice its size.
        guard let screen = Self.screen(sticks.first?.shown ?? .zero)?.frame,
              let c = CGContext(data: nil, width: Int(screen.width * 2), height: Int(screen.height * 2), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        c.scaleBy(x: 2, y: 2)
        for s in sticks.reversed() where s.window.isVisible {
            c.saveGState()
            c.translateBy(x: s.window.frame.minX - screen.minX, y: s.window.frame.minY - screen.minY)
            s.window.contentView?.layer?.render(in: c)
            c.restoreGState()
        }
        if let image = c.makeImage() { try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url) }
    }
    var dockFrame: NSRect { grip.isVisible ? grip.frame : .zero }
    /// The front stick as it is shown, every 25 ms for two seconds; halfway, all its animations are made again, as at a take-off or a
    /// landing. The biggest step from one sample to the next before and at that moment, in degrees and points, and its glow.
    func jumpTrace() async -> String {
        guard let s = sticks.first else { return "none" }
        var samples: [(angle: Double, at: CGPoint, glow: Float)] = []
        for k in 0..<80 {
            if k == 40 { animate() }
            if let p = s.layer.presentation() { samples.append((atan2(p.affineTransform().b, p.affineTransform().a), p.position, p.shadowOpacity)) }
            try? await Task.sleep(for: .milliseconds(25))
        }
        func most(_ r: Range<Int>) -> (Double, Double, Double) {
            var (a, d, g) = (0.0, 0.0, 0.0)
            for k in r where k > 0 && k < samples.count {
                a = max(a, abs(samples[k].angle - samples[k - 1].angle) * 180 / .pi)
                d = max(d, hypot(samples[k].at.x - samples[k - 1].at.x, samples[k].at.y - samples[k - 1].at.y))
                g = max(g, Double(abs(samples[k].glow - samples[k - 1].glow)))
            }
            return (a, d, g)
        }
        let before = most(1..<40), at = most(40..<43)
        return String(format: "before: %.2f° %.2fpt glow %.3f | at restart: %.2f° %.2fpt glow %.3f", before.0, before.1, before.2, at.0, at.1, at.2)
    }
    /// As if the dock had just been dragged this fast to the side, for a test of what a swing does next.
    func kick(_ speed: Double) { (dockSpeed, gripTime) = (CGVector(dx: speed, dy: 0), CACurrentMediaTime() + 0.3); run() }
    /// How far the two ends of the front stick travel as it floats, measured from what is on the screen over some seconds: the top end
    /// first, then the bottom, and how many swings were seen.
    /// For every stick: how far its tip and its other end travel as it floats, and which way its tip points.
    func endsTrace(seconds: Double) async -> String {
        var tips = Array(repeating: [CGPoint](), count: sticks.count), ends = tips
        for _ in 0..<Int(seconds * 40) {
            for (i, s) in sticks.enumerated() {
                guard let p = s.layer.presentation() else { continue }
                let t = p.affineTransform(), len = p.bounds.width * (1 - p.anchorPoint.x)
                tips[i].append(p.position); ends[i].append(CGPoint(x: p.position.x + len * t.a, y: p.position.y + len * t.b))
            }
            try? await Task.sleep(for: .milliseconds(25))
        }
        func span(_ ps: [CGPoint]) -> Double { hypot((ps.map(\.x).max() ?? 0) - (ps.map(\.x).min() ?? 0), (ps.map(\.y).max() ?? 0) - (ps.map(\.y).min() ?? 0)) }
        return sticks.indices.map { i in
            let up = (tips[i].first?.y ?? 0) > (ends[i].first?.y ?? 0) ? "tip up  " : "tip down"
            return String(format: "%@ %@ tip %.1f inner end %.1f", sticks[i].ink?.rawValue ?? "ink", up, span(tips[i]), span(ends[i]))
        }.joined(separator: "\n")
    }
    func floatTrace(seconds: Double) async -> String {
        guard let s = sticks.first else { return "none" }
        var tips: [CGPoint] = [], fars: [CGPoint] = []
        let steps = Int(seconds * 40)
        for _ in 0..<steps {
            if let p = s.layer.presentation() {
                let t = p.affineTransform(), len = p.bounds.width * (1 - p.anchorPoint.x)
                let far = CGPoint(x: p.position.x + len * t.a, y: p.position.y + len * t.b)
                tips.append(p.position); fars.append(far)
            }
            try? await Task.sleep(for: .milliseconds(25))
        }
        func span(_ ps: [CGPoint]) -> Double { hypot((ps.map(\.x).max() ?? 0) - (ps.map(\.x).min() ?? 0), (ps.map(\.y).max() ?? 0) - (ps.map(\.y).min() ?? 0)) }
        let farIsTop = (fars.first?.y ?? 0) > (tips.first?.y ?? 0)
        let (top, bottom) = farIsTop ? (span(fars), span(tips)) : (span(tips), span(fars))
        // Swings: how often the top-to-bottom direction turned back.
        let xs = (farIsTop ? fars : tips).map(\.x)
        var turns = 0
        for i in 2..<max(2, xs.count) where (xs[i] - xs[i - 1]) * (xs[i - 1] - xs[i - 2]) < 0 { turns += 1 }
        return String(format: "top %.1f bottom %.1f turns %d", top, bottom, turns)
    }
    /// Dragged by so much over so many seconds, a step every frame as a hand would, then let go; the swing of the front stick is written
    /// down meanwhile and for a while after: the most it swung, how often it swung back after it was let go, and where it ended.
    func dragTrace(by d: CGVector, seconds: Double) async -> String {
        guard let front = sticks.first else { return "none" }
        let start = grip.frame.center
        func send(_ type: NSEvent.EventType, _ k: Double) {
            let at = NSPoint(x: start.x + d.dx * k - grip.frame.minX, y: start.y + d.dy * k - grip.frame.minY)
            if let e = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: 0, windowNumber: grip.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { grip.sendEvent(e) }
        }
        send(.leftMouseDown, 0)
        func off() -> Double { let h = home(0); return hypot(front.shown.x - h.x, front.shown.y - h.y) }
        var most = 0.0, away = 0.0, along = 0.0, steps = max(2, Int(seconds * 60))
        for i in 1...steps {
            send(.leftMouseDragged, Double(i) / Double(steps))
            try? await Task.sleep(for: .milliseconds(16))
            if abs(front.swing) > most {
                most = abs(front.swing)
                // Which way the turn moves the tip, along the drag: below 0 is back, against it.
                let shift = swingShift(front), n = max(1, hypot(d.dx, d.dy))
                along = (shift.dx * d.dx + shift.dy * d.dy) / n
            }
            away = max(away, off())
        }
        send(.leftMouseUp, 1)
        var turns = 0, last = front.swing, back: Double?, landed: Double?
        let released = CACurrentMediaTime()
        for _ in 0..<180 {
            try? await Task.sleep(for: .milliseconds(16))
            if front.swing * last < 0 { turns += 1 }
            if front.swing != 0 { last = front.swing }
            away = max(away, off())
            let t = CACurrentMediaTime() - released
            if landed == nil, off() < 3 { landed = t }
            if back == nil, off() < 1, abs(front.swing) < 0.01 { back = t }
        }
        func s(_ v: Double?) -> String { v.map { String(format: "%.2f s", $0) } ?? "more than 2.9 s" }
        return String(format: "most %.2f rad (tip moved %.0f pt along the drag), swung back %d times; farthest from its place %.0f pt, within 3 pt of it %@ after letting go, upright again %@", most, along, turns, away, s(landed), s(back))
    }
    /// Pressed in the middle of the dock, dragged by so much in a few steps, and let go, as a hand would.
    func dragDock(by d: CGVector) {
        let start = grip.frame.center
        func send(_ type: NSEvent.EventType, _ k: Double) {
            let at = NSPoint(x: start.x + d.dx * k - grip.frame.minX, y: start.y + d.dy * k - grip.frame.minY)
            if let e = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: 0, windowNumber: grip.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { grip.sendEvent(e) }
        }
        send(.leftMouseDown, 0)
        for k in stride(from: 0.2, through: 1, by: 0.2) { send(.leftMouseDragged, k) }
        send(.leftMouseUp, 1)
    }
    #endif
}

/// Which end of a floating stick is heavy and moves less.
/// What goes with the spin: each stick's light throbbing, a ring of coloured light behind the wheel, chalk dust thrown off it, and lightning.
struct SpinEffects: Equatable {
    var glow = true, halo = true, dust = true, lightning = true
    var lights: Bool { halo || dust || lightning }
}

/// The light and dust behind the spinning chalk, in a window of their own under the sticks. They come up when the spin begins and fade
/// when it ends.
final class SpinLights {
    private var window: NSPanel?
    private let halo = CALayer(), colors = CAGradientLayer(), ring = CAShapeLayer(), dust = CAEmitterLayer()
    /// Lightning: a bright core and a wide soft glow, drawn anew for each flash.
    private let bolt = CAShapeLayer(), boltGlow = CAShapeLayer()
    private var nextFlash = 0.0, flashing = false
    private var middle = 0.0, outer = 0.0
    private var side = 0.0, fading = false
    private var shownFor: [Double] = []
    /// `widest`: the largest the ring gets, so that the window keeps its size while the ring grows and shrinks.
    /// True when the window was brought up just now.
    @discardableResult func update(center: NSPoint?, radius: Double, widest: Double, length: Double, spokes: Bool, effects: SpinEffects) -> Bool {
        guard let center, effects.lights else { fade(); return false }
        let window = self.window ?? make()
        // The middle of the light lies where the chalk is: along the spokes, or on the ring.
        let middle = spokes ? radius + length * 0.5 : radius, wide = spokes ? length * 1.1 : length * 0.8
        (self.middle, outer) = (middle, spokes ? radius + length : radius + length * 0.5)
        let needed = 2 * (max(widest, radius) + (middle - radius) + wide + 90)
        if needed > side || needed < side * 0.6 { side = needed; window.setContentSize(NSSize(width: side, height: side)) }
        let origin = NSPoint(x: (center.x - side / 2).rounded(), y: (center.y - side / 2).rounded())
        if window.frame.origin != origin { window.setFrameOrigin(origin) }
        let key = [radius, length, spokes ? 1 : 0, effects.halo ? 1 : 0, effects.dust ? 1 : 0, side]
        if key != shownFor {
            shownFor = key
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let bounds = CGRect(x: 0, y: 0, width: side, height: side), mid = CGPoint(x: side / 2, y: side / 2)
            (halo.frame, colors.frame, ring.frame, dust.frame, bolt.frame, boltGlow.frame) = (bounds, bounds, bounds, bounds, bounds, bounds)
            ring.path = CGPath(ellipseIn: CGRect(x: mid.x - middle, y: mid.y - middle, width: 2 * middle, height: 2 * middle), transform: nil)
            ring.lineWidth = wide
            halo.isHidden = !effects.halo
            let outer = spokes ? radius + length : radius + 4
            (dust.emitterPosition, dust.emitterSize) = (mid, CGSize(width: 2 * outer, height: 2 * outer))
            dust.birthRate = effects.dust ? 1 : 0
            CATransaction.commit()
        }
        flash(effects.lightning)
        guard fading || !window.isVisible else { return false }
        fading = false
        if !window.isVisible { window.alphaValue = 0 }
        // Under the chalk: the sticks are brought to the front as they take off.
        window.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.35; window.animator().alphaValue = 1 }
        return true
    }
    /// Now and then a few bolts crackle between the chalk and out from the middle, for a blink, and the halo flares with them.
    private func flash(_ on: Bool) {
        let now = CACurrentMediaTime()
        guard on else {
            // Put out at once, the halo back as it was.
            if bolt.path != nil || halo.opacity != 0.6 {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                (bolt.path, boltGlow.path, halo.opacity, flashing) = (nil, nil, 0.6, false)
                CATransaction.commit()
            }
            return
        }
        guard now >= nextFlash else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if flashing {
            (bolt.path, boltGlow.path, halo.opacity, flashing) = (nil, nil, 0.6, false)
            // Dark for a moment, sometimes longer, so that it never ticks like a clock.
            nextFlash = now + Double.random(in: 0.04...0.32)
        } else {
            let mid = CGPoint(x: side / 2, y: side / 2), path = CGMutablePath()
            for _ in 0..<Int.random(in: 1...3) {
                let a = Double.random(in: 0..<(2 * .pi))
                if Bool.random() {
                    // From one stick across to another along the wheel.
                    let b = a + Double.random(in: 0.7...1.6) * (Bool.random() ? 1 : -1)
                    Self.jag(path, from: point(mid, middle, a), to: point(mid, middle, b), branch: true)
                } else {
                    // Out from near the middle past the ends of the chalk.
                    Self.jag(path, from: point(mid, middle * 0.25, a + 0.4), to: point(mid, outer + 22, a), branch: true)
                }
            }
            (bolt.path, boltGlow.path, halo.opacity, flashing) = (path, path, 0.95, true)
            nextFlash = now + Double.random(in: 0.05...0.1)
        }
        CATransaction.commit()
    }
    private func point(_ mid: CGPoint, _ r: Double, _ a: Double) -> CGPoint { CGPoint(x: mid.x + r * cos(a), y: mid.y + r * sin(a)) }
    /// A jagged line from one point to another, each step pushed a little aside, with a fork part of the way.
    static func jag(_ path: CGMutablePath, from a: CGPoint, to b: CGPoint, branch: Bool) {
        let steps = 8, d = hypot(b.x - a.x, b.y - a.y), normal = CGVector(dx: -(b.y - a.y) / max(1, d), dy: (b.x - a.x) / max(1, d))
        var points = [a]
        for k in 1..<steps {
            let t = Double(k) / Double(steps), push = Double.random(in: -1...1) * d * 0.09
            points.append(CGPoint(x: a.x + (b.x - a.x) * t + normal.dx * push, y: a.y + (b.y - a.y) * t + normal.dy * push))
        }
        points.append(b)
        path.addLines(between: points)
        if branch, let fork = points.dropFirst(2).dropLast(2).randomElement() {
            let turn = Double.random(in: 0.5...0.9) * (Bool.random() ? 1 : -1), length = d * Double.random(in: 0.25...0.45)
            let along = atan2(b.y - a.y, b.x - a.x) + turn
            jag(path, from: fork, to: CGPoint(x: fork.x + length * cos(along), y: fork.y + length * sin(along)), branch: false)
        }
    }
    private func fade() {
        guard let window, window.isVisible, !fading else { return }
        (fading, shownFor) = (true, [])
        dust.birthRate = 0
        flash(false)
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.45; window.animator().alphaValue = 0 }) { [weak self] in
            MainActor.assumeIsolated { if let self, self.fading { window.orderOut(nil); (self.fading, self.shownFor) = (false, []) } }
        }
    }
    private func make() -> NSPanel {
        let w = Chalk.panel()
        w.title = "Chalk Light"
        let view = NSView(frame: .zero)
        (view.wantsLayer, view.layerUsesCoreImageFilters) = (true, true)
        w.contentView = view
        // The colours of the chalk all round, turning, seen through a ring and softened.
        let inks = Chalk.inks.compactMap { $0 }
        colors.type = .conic
        colors.colors = (inks + [inks[0]]).map { ChalkPicture.color($0).cgColor }
        (colors.startPoint, colors.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.5))
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        (turn.fromValue, turn.toValue, turn.duration, turn.repeatCount) = (0, -2 * Double.pi, 1.6, .infinity)
        colors.add(turn, forKey: "turn")
        (ring.fillColor, ring.strokeColor) = (nil, NSColor.white.cgColor)
        colors.mask = ring
        halo.addSublayer(colors)
        halo.opacity = 0.6
        if let blur = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: 14]) { halo.filters = [blur] }
        view.layer?.addSublayer(halo)
        // Fine chalk dust in every colour, thrown off the wheel.
        (dust.emitterShape, dust.emitterMode, dust.renderMode) = (.circle, .outline, .additive)
        dust.emitterCells = inks.map { ink in
            let cell = CAEmitterCell()
            cell.contents = Self.speck
            cell.color = ChalkPicture.color(ink).cgColor
            (cell.birthRate, cell.lifetime, cell.lifetimeRange) = (9, 0.9, 0.35)
            (cell.velocity, cell.velocityRange, cell.emissionRange) = (80, 45, 2 * .pi)
            (cell.scale, cell.scaleRange, cell.scaleSpeed, cell.alphaSpeed, cell.spin) = (0.32, 0.18, -0.25, -1.1, 3)
            return cell
        }
        view.layer?.addSublayer(dust)
        // Lightning, blue-white with a blue glow round it, over the halo and the dust.
        for (layer, width, color, opacity) in [(boltGlow, 9.0, NSColor(red: 0.45, green: 0.7, blue: 1, alpha: 1), Float(0.5)), (bolt, 2.4, NSColor(red: 0.92, green: 0.97, blue: 1, alpha: 1), Float(1))] {
            (layer.fillColor, layer.strokeColor, layer.lineWidth, layer.opacity) = (nil, color.cgColor, width, opacity)
            (layer.lineJoin, layer.lineCap) = (.miter, .round)
            (layer.shadowColor, layer.shadowRadius, layer.shadowOpacity, layer.shadowOffset) = (NSColor(red: 0.4, green: 0.65, blue: 1, alpha: 1).cgColor, 8, 1, .zero)
            view.layer?.addSublayer(layer)
        }
        window = w
        return w
    }
    /// A soft round speck of dust.
    private static let speck: CGImage? = {
        let rgb = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 0, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gradient = CGGradient(colorsSpace: rgb, colors: [CGColor(gray: 1, alpha: 1), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1]) else { return nil }
        context.drawRadialGradient(gradient, startCenter: CGPoint(x: 8, y: 8), startRadius: 0, endCenter: CGPoint(x: 8, y: 8), endRadius: 8, options: [])
        return context.makeImage()
    }()
}

/// How the ring of chalk moves: how small and how large it gets as it turns, how quickly it goes from one to the other, and how fast it turns.
struct SpinMotion: Equatable {
    var grows = true, small = 0.5, large = 1.8
    /// Times the usual speeds.
    var pace = 1.0, speed = 1.0
    /// Turns, and times small and large again, in a second.
    var turns: Double { Chalk.spinTurns * max(0.1, speed) }
    var rounds: Double { 0.6 * max(0.1, pace) }
    /// The ring's size, as a share of its usual one: it begins small, and slows down softly at both ends.
    func size(at round: Double) -> Double { grows ? small + (large - small) * (1 - cos(2 * .pi * round)) / 2 : 1 }
    var widest: Double { grows ? max(small, large) : 1 }
    static let smalls = 0.2...1.0, larges = 1.0...3.0, paces = 0.2...4.0, speeds = 0.2...3.0
}

/// How the chalk goes round while a model is being made.
enum SpinStyle: String, Codable, CaseIterable {
    case spokes, ring
    var title: String { switch self { case .spokes: "Side by side"; case .ring: "Head to tail" } }
}

enum FloatWeight: String, Codable, CaseIterable {
    /// Free: a dragged dock leaves its sticks behind, and they drift back to their places when it stops; at rest they float as even ones.
    case top, even, bottom, free
    /// Both ends float alike.
    var isEven: Bool { self == .even || self == .free }
    var title: String { rawValue.capitalized }
}

/// The look of the chalk: drawn with an outline, like the picture the person chose, or soft, with grain and dust.
enum ChalkStyle: String, Codable, CaseIterable {
    case drawn, soft
    var title: String { switch self { case .drawn: "Drawn"; case .soft: "Soft" } }
    /// How thick a stick is, for its length.
    var thickness: Double { switch self { case .drawn: 105.0 / 395; case .soft: 9.0 / 46 } }
}

/// One stick of chalk. Its tip is where it is placed; its body lies from there at `angle`.
private final class Stick {
    let ink: LessonColor?, style: ChalkStyle, layer = CALayer(), window = Chalk.panel()
    /// The colour it shows: its own, or for a single stick the one it draws with.
    private(set) var painted: LessonColor?
    var tone = ChalkTone.gray { didSet { if tone != oldValue, painted == nil { show(nil) } } }
    private let length: Double, thick: Double
    /// The side of its window: room to turn and grow in, with its glow.
    let room: Double
    /// Where the spring has it, the speed of the spring, and where it is shown: in flight that is the flight's place.
    var tip = NSPoint.zero, pull = CGVector.zero, shown = NSPoint.zero, angle = 0.0, size = 1.0
    /// How far it swings from where it rests, in radians, and how fast.
    var swing = 0.0, swingSpeed = 0.0
    var flying = false, returning = false, goal: NSPoint?, hand = NSPoint.zero, away = 0.0, lifted = 0.0
    #if DEBUG
    var lagLogged = 0.0
    #endif
    /// When it was last told where the line has got to.
    var heard = 0.0
    /// Going round the middle while a model is being made: its place in the ring, and when it leaves the ring for home.
    var spinning = false, ring = 0, leaves = Double.infinity, inRing = false
    init(ink: LessonColor?, style: ChalkStyle, length: Double, thick: Double) {
        (self.ink, self.painted, self.style, self.length, self.thick) = (ink, ink, style, length, thick)
        room = (length * 1.8 + 16) * 2
        // The tip is at the left end of the picture.
        let (w, h, tipAt) = style == .soft ? (length + 6, thick + 6, 3.0) : (length, thick, thick * 0.12)
        layer.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        layer.anchorPoint = CGPoint(x: tipAt / w, y: 0.5)
        layer.contentsGravity = .resize
        layer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        (layer.shadowOffset, layer.shadowRadius, layer.shadowOpacity) = (.zero, 4, 0.35)
        let view = NSView(frame: NSRect(x: 0, y: 0, width: room, height: room))
        view.wantsLayer = true
        window.setContentSize(view.frame.size)
        window.contentView = view
        view.layer?.addSublayer(layer)
        layer.position = CGPoint(x: room / 2, y: room / 2)
        let body = style == .soft ? CGRect(x: 3, y: 3, width: length, height: thick) : CGRect(x: 0, y: h * 0.06, width: w, height: h * 0.88)
        layer.shadowPath = CGPath(roundedRect: body, cornerWidth: body.height / 2, cornerHeight: body.height / 2, transform: nil)
        show(ink)
    }
    /// Takes on a colour, for a single stick that draws with it.
    func paint(_ ink: LessonColor?) {
        guard ink != painted else { return }
        painted = ink
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil { FileHandle.standardError.write(Data("chalk paint \(ink?.rawValue ?? "ink") \(flying ? "flying" : "home") \(Date.now.timeIntervalSince1970)\n".utf8)) }
        #endif
        show(ink)
    }
    private func show(_ ink: LessonColor?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = ChalkPicture.image(ink, tone, style: style, length: length, thick: thick)
        layer.shadowColor = ChalkPicture.color(ink, tone).cgColor
        CATransaction.commit()
    }
    func land() { (flying, returning, goal, away, lifted, size, spinning, leaves) = (false, false, nil, 0, 0, 1, false, .infinity) }
}

/// Drawings without a colour are black, gray or, on night paper, white.
nonisolated enum ChalkTone: String { case black, gray, white }

/// A stick of chalk for each colour: the drawn ones from pictures, the soft ones drawn here, a little uneven, with dust at the worn tip.
enum ChalkPicture {
    /// The colour of the notepad's ink, a little paler, as chalk is.
    static func color(_ ink: LessonColor?, _ tone: ChalkTone = .black) -> NSColor {
        if ink == nil, tone != .black { return tone == .white ? NSColor(srgbRed: 0.94, green: 0.935, blue: 0.9, alpha: 1) : NSColor(srgbRed: 0.58, green: 0.6, blue: 0.605, alpha: 1) }
        let (r, g, b): (Double, Double, Double) = switch ink {
        case .blue: (42, 106, 203); case .teal: (62, 152, 168); case .red: (217, 122, 104); case .pink: (214, 124, 158); case .orange: (240, 158, 66)
        case .yellow: (214, 170, 48); case .green: (94, 174, 118); case .purple: (110, 88, 204); case .brown: (150, 105, 70); case nil: (70, 75, 78)
        }
        let pale = 0.12
        return NSColor(srgbRed: (r + (255 - r) * pale) / 255, green: (g + (255 - g) * pale) / 255, blue: (b + (255 - b) * pale) / 255, alpha: 1)
    }
    nonisolated(unsafe) private static var made: [String: CGImage] = [:]
    static func image(_ ink: LessonColor?, _ tone: ChalkTone = .gray, style: ChalkStyle, length: Double, thick: Double) -> CGImage? {
        let key = "\(style.rawValue) \(ink?.rawValue ?? tone.rawValue) \(Int(length * 10))"
        if let kept = made[key] { return kept }
        let drawn = style == .drawn ? NSImage(named: "chalk-drawn-\(ink?.rawValue ?? "ink")")?.cgImage(forProposedRect: nil, context: nil, hints: nil) : nil
        let image = style == .drawn ? ink == nil ? drawn.flatMap { toned($0, tone) } : drawn : soft(ink, tone, length: length, thick: thick)
        made[key] = image
        return image
    }
    /// The gray stick in black or white: its light and shade stay, darker or lighter as a whole.
    static func toned(_ img: CGImage, _ tone: ChalkTone) -> CGImage? {
        guard tone != .gray else { return img }
        let w = img.width, h = img.height
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let data = c.data else { return nil }
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = data.assumingMemoryBound(to: UInt8.self)
        for i in 0..<(w * h) where p[i * 4 + 3] > 0 {
            let a = Double(p[i * 4 + 3])
            for k in 0..<3 {
                let v = Double(p[i * 4 + k]) / a
                p[i * 4 + k] = UInt8(min(1, max(0, tone == .black ? v * 0.38 : 0.45 + (v - 0.27) * 1.5)) * a)
            }
        }
        return c.makeImage()
    }
    private static func soft(_ ink: LessonColor?, _ tone: ChalkTone, length l: Double, thick t: Double) -> CGImage? {
        let width = l + 6, height = t + 6, scale = 3.0
        guard let c = CGContext(data: nil, width: Int(width * scale), height: Int(height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.scaleBy(x: scale, y: scale)
        let x0 = 3.0, y0 = (height - t) / 2
        // The body: flat at the end that is held, rounded and a little thinner at the tip, which is worn.
        let body = CGMutablePath()
        body.move(to: CGPoint(x: x0 + l, y: y0 + 1))
        body.addLine(to: CGPoint(x: x0 + t * 0.9, y: y0 + 0.6))
        body.addQuadCurve(to: CGPoint(x: x0, y: y0 + t / 2), control: CGPoint(x: x0 + 0.4, y: y0 + 1.2))
        body.addQuadCurve(to: CGPoint(x: x0 + t * 0.9, y: y0 + t - 0.6), control: CGPoint(x: x0 + 0.4, y: y0 + t - 1.2))
        body.addLine(to: CGPoint(x: x0 + l, y: y0 + t - 1))
        body.addQuadCurve(to: CGPoint(x: x0 + l, y: y0 + 1), control: CGPoint(x: x0 + l + 1.4, y: y0 + t / 2))
        body.closeSubpath()
        c.addPath(body)
        c.setFillColor(color(ink, tone).cgColor)
        c.fillPath()
        c.saveGState()
        c.addPath(body)
        c.clip()
        // Round: light from above, shade below.
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let light = CGGradient(colorsSpace: space, colors: [NSColor.white.withAlphaComponent(0.42).cgColor, NSColor.white.withAlphaComponent(0).cgColor, NSColor.black.withAlphaComponent(0.2).cgColor] as CFArray, locations: [0, 0.45, 1])!
        c.drawLinearGradient(light, start: CGPoint(x: 0, y: y0 + t), end: CGPoint(x: 0, y: y0), options: [])
        // Dust on the tip that writes.
        let dust = CGGradient(colorsSpace: space, colors: [NSColor.white.withAlphaComponent(0.5).cgColor, NSColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(dust, start: CGPoint(x: x0, y: 0), end: CGPoint(x: x0 + t * 1.1, y: 0), options: [])
        // The grain of chalk: specks, the same for every start of the app.
        var seed: UInt64 = 0x9E3779B97F4A7C15 &+ UInt64(Chalk.inks.firstIndex(of: ink) ?? 0)
        func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
        for _ in 0..<Int(90 * l / Chalk.baseLength) {
            let r = 0.25 + next() * 0.55, white = next() < 0.6
            c.setFillColor((white ? NSColor.white.withAlphaComponent(0.16 + next() * 0.2) : NSColor.black.withAlphaComponent(0.06 + next() * 0.08)).cgColor)
            c.fillEllipse(in: CGRect(x: x0 + next() * l, y: y0 + next() * t, width: r * 2, height: r * 2))
        }
        // The end that is held, broken off a little unevenly.
        c.setStrokeColor(NSColor.black.withAlphaComponent(0.14).cgColor)
        c.setLineWidth(0.8)
        c.move(to: CGPoint(x: x0 + l - 0.6, y: y0 + 1.5)); c.addLine(to: CGPoint(x: x0 + l + 0.4, y: y0 + t / 2)); c.addLine(to: CGPoint(x: x0 + l - 0.3, y: y0 + t - 1.5))
        c.strokePath()
        c.restoreGState()
        return c.makeImage()
    }
}

/// The marker's picture in each colour of the notepads: every coloured part takes the colour, the white label and the outline stay.
enum MarkerTint {
    nonisolated(unsafe) private static var made: [String: NSImage] = [:]
    static func image(_ ink: LessonColor?) -> NSImage? {
        let key = ink?.rawValue ?? "ink"
        if let kept = made[key] { return kept }
        guard let source = NSImage(named: "board-marker"), let cg = source.cgImage(forProposedRect: nil, context: nil, hints: nil), let out = tinted(cg, ink) else { return nil }
        let image = NSImage(cgImage: out, size: source.size)
        made[key] = image
        return image
    }
    /// Each coloured pixel takes the colour's hue; its saturation and brightness keep their share of the marker's own blue. The ink is grey.
    static func tinted(_ img: CGImage, _ ink: LessonColor?) -> CGImage? {
        let w = img.width, h = img.height
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let data = c.data else { return nil }
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = data.assumingMemoryBound(to: UInt8.self)
        // The marker's own blue, at its most common.
        let (sb, bb) = (0.85, 0.8)
        var th: CGFloat = 0, ts: CGFloat = 0, tb: CGFloat = 0
        if let ink { ChalkPicture.color(ink).usingColorSpace(.sRGB)?.getHue(&th, saturation: &ts, brightness: &tb, alpha: nil) }
        for i in 0..<(w * h) {
            let a = Double(p[i * 4 + 3])
            guard a >= 1 else { continue }
            let col = NSColor(srgbRed: Double(p[i * 4]) / a, green: Double(p[i * 4 + 1]) / a, blue: Double(p[i * 4 + 2]) / a, alpha: 1)
            var hh: CGFloat = 0, ss: CGFloat = 0, vv: CGFloat = 0
            col.getHue(&hh, saturation: &ss, brightness: &vv, alpha: nil)
            guard ss > 0.18 else { continue }
            let out = ink == nil ? NSColor(white: min(1, Double(vv) * 0.35), alpha: 1)
                : NSColor(hue: th, saturation: min(1, Double(ss) / sb * Double(ts)), brightness: min(1, Double(vv) / bb * Double(tb)), alpha: 1)
            guard let o = out.usingColorSpace(.sRGB) else { continue }
            (p[i * 4], p[i * 4 + 1], p[i * 4 + 2]) = (UInt8(min(255, o.redComponent * a)), UInt8(min(255, o.greenComponent * a)), UInt8(min(255, o.blueComponent * a)))
        }
        return c.makeImage()
    }
}

/// What can be grabbed of the dock: as large as its sticks, nearly clear, and dragged by hand.
private final class ChalkGrip: HandMovedPanel {
    var onMove: (() -> Void)?, onDrop: (() -> Void)?
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        (isOpaque, hasShadow, hidesOnDeactivate, canHide, isReleasedWhenClosed, animationBehavior) = (false, false, false, false, false, .none)
        // Not quite clear, or clicks would fall through it.
        backgroundColor = NSColor.black.withAlphaComponent(0.004)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        title = "Chalk Dock"
        isMovableByWindowBackground = false
        setAccessibilityLabel("Chalk")
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: self, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.onMove?() } }
    }
    override var canBecomeKey: Bool { false }
    override func sendEvent(_ event: NSEvent) {
        let moving = isMoving
        super.sendEvent(event)
        if event.type == .leftMouseUp, moving { onDrop?() }
    }
}

private extension NSRect { var center: NSPoint { NSPoint(x: midX, y: midY) } }

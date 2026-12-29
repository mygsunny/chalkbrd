import AppKit

/// The chalk, the eraser and the rainbow chalk while somebody draws by hand: they fly to an edge of the screen and wait there. A click takes one, and leaves
/// the pointer in its place; a click on that brings the pointer back. The tray is dragged like the dock of the chalk.
final class Tray: NSObject {
    enum Tool: Hashable { case chalk(HandInk), eraser }
    struct Look: Equatable {
        var place = TrayPlace.right, moved = CGPoint.zero, isUpright = true
        /// In degrees, from the first to the last. 0 is a straight row.
        var fan = 50.0
        var style = ChalkStyle.drawn, size = 1.0, spacing = 4.0
        /// 0 none, 1 as the lightning of the spinning chalk.
        var lightning = 1.0
        /// How large the light at the tips is, 0 none.
        var glow = 1.0
        var painted: String { "\(style) \(size) \(glow)" }
    }
    /// From the top, or from the left: the colours, the gray one, the eraser, and the rainbow below it.
    static let tools: [Tool] = HandInk.allCases.filter { $0 != .rainbow }.map(Tool.chalk) + [.eraser, .chalk(.rainbow)]
    /// So much larger than the usual chalk they are while somebody draws with them.
    static let larger = 1.25
    /// Its width for its length, seen from above.
    static let eraserShape = 0.4
    /// How far the felt shows beyond the back, for its width: a little at rest, more behind the way it is pushed.
    static let feltRest = CGPoint(x: 0.03, y: -0.09), feltMost = 0.24

    private final class Item {
        /// The stick lies between the light behind its tip and the shine on it.
        let tool: Tool, layer = CALayer(), body = CALayer(), glow = CAGradientLayer(), shine = CAGradientLayer()
        /// The black felt under the back of the eraser, and how far it lags behind.
        let felt = CALayer()
        var lag = CGPoint.zero, before: NSPoint?
        /// Where it belongs now; on its way there it is moved by the graphics of the Mac.
        var at = NSPoint.zero, angle = 0.0, size = 1.0
        /// In the hand: how far it still is from the pointer.
        var off = CGPoint.zero, ease = 0.03
        init(_ tool: Tool) { self.tool = tool; for l in [glow, felt, body, shine] { layer.addSublayer(l) } }
        /// The tip glows softly in its colour and pulses; the rainbow goes through all of its own.
        func light(_ thick: Double, at tip: CGPoint, _ size: Double, _ still: Bool) {
            (glow.isHidden, shine.isHidden) = (size < 0.05, size < 0.05)
            guard case .chalk(let ink) = tool else { (glow.isHidden, shine.isHidden) = (true, true); return }
            let color = ink == .gray ? NSColor(white: 0.86, alpha: 1) : ink == .rainbow ? .white : ChalkPicture.color(ink.color).blended(withFraction: 0.25, of: .white) ?? .white
            func colors(_ c: NSColor, _ k: Double) -> [CGColor] { [k, k * 0.45, k * 0.12, 0].map { c.withAlphaComponent($0).cgColor } }
            for (l, wide, k) in [(glow, 2.3 * size, 0.95), (shine, 1.05 * size, 0.55)] {
                (l.type, l.startPoint, l.endPoint, l.locations) = (.radial, CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1), [0, 0.35, 0.68, 1])
                (l.bounds, l.position, l.colors) = (CGRect(x: 0, y: 0, width: thick * wide, height: thick * wide), tip, colors(color, k))
                l.removeAllAnimations()
                guard !still else { l.opacity = 0.7; continue }
                // It breathes, and never goes out.
                for (path, from, to) in [("opacity", 0.66, 1.0), ("transform.scale", 0.9, 1.12)] {
                    let a = CABasicAnimation(keyPath: path)
                    (a.fromValue, a.toValue, a.duration, a.autoreverses, a.repeatCount) = (from, to, 0.85, true, .infinity)
                    a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    l.add(a, forKey: path)
                }
                if ink == .rainbow {
                    let a = CAKeyframeAnimation(keyPath: "colors")
                    let all = InkLines.rainbow.map { NSColor(srgbRed: $0.r / 255, green: $0.g / 255, blue: $0.b / 255, alpha: 1) }
                    (a.values, a.duration, a.repeatCount) = ((all + [all[0]]).map { colors($0, k) }, 4.2, .infinity)
                    l.add(a, forKey: "colors")
                }
            }
        }
    }
    private var items: [Item] = [], window: NSPanel?, link: CADisplayLink?, last = 0.0
    private let bolt = CAShapeLayer(), glow = CAShapeLayer()
    var shown = Look() { didSet { if shown != oldValue { arrange() } } }
    private var slots: [Slot] = []
    private var screen = NSRect.zero, area = NSRect.zero, home: [LessonColor?: (at: NSPoint, angle: Double)] = [:]
    #if DEBUG
    static var gaps: [Double] = []
    #endif
    private(set) var isOut = false
    /// On its way home.
    var isFlying: Bool { !isOut && onHome != nil }
    /// What the pointer holds.
    private(set) var held: Tool?
    private var over: Tool?
    private let arrow = CALayer(), grip = TrayGrip()
    /// The tray was dragged: how far from its edge it lies now.
    var onMoved: (CGPoint) -> Void = { _ in }
    /// Presses between the sticks go to the board, when it lies there.
    var overBoard: (NSPoint) -> Bool = { _ in false }, onThrough: (TrayGrip.Press, NSPoint) -> Void = { _, _ in }
    private func arrange() {
        slots = Self.slots(shown, in: area)
        guard isOut else { return }
        place()
        for (i, item) in items.enumerated() where item.tool != held { let r = rest(i); item.layer.removeAnimation(forKey: "fly"); set(item, at: r.at, angle: r.angle, size: 1) }
        if let s = window?.backingScaleFactor, painted != shown.painted { paint(s) }
    }
    /// What the sticks are drawn from: while the tray is only dragged nothing is drawn anew.
    private var painted = ""
    private func place() { grip.setFrame(Self.box(slots).insetBy(dx: -8, dy: -8), display: false) }
    private var hasLanded = false, flashes: [(at: Double, isLit: Bool)] = []
    var onHeld: (Tool?) -> Void = { _ in }
    var pointer: () -> NSPoint = { NSEvent.mouseLocation }
    private var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    // MARK: The places

    static func length(_ look: Look) -> Double { Chalk.baseLength * look.size }
    /// The same on a screen that is too small for it: first closer together, and only then smaller.
    static func fitted(_ look: Look, in area: NSRect) -> Look {
        guard area.width > 80, area.height > 80 else { return look }
        var out = look
        // As it really lies: fanned out, the ends reach farther than a straight row.
        func isTooLarge() -> Bool { let b = box(slots(out, in: NSRect(x: 0, y: 0, width: 20_000, height: 20_000))); return b.width > area.width - 24 || b.height > area.height - 24 }
        while isTooLarge(), out.size > 0.3 { if out.spacing > 2.5 { out.spacing = max(2, out.spacing * 0.85) } else { out.size *= 0.95 } }
        return out
    }
    /// As set, for the screen it is on.
    func show(_ look: Look) { shown = Self.fitted(look, in: area) }
    struct Slot { var tip: NSPoint, end: NSPoint, thick: Double
        var middle: NSPoint { NSPoint(x: (tip.x + end.x) / 2, y: (tip.y + end.y) / 2) }
        /// The way the body lies from its tip.
        var angle: Double { atan2(end.y - tip.y, end.x - tip.x) }
        var box: NSRect { NSRect(x: min(tip.x, end.x), y: min(tip.y, end.y), width: abs(tip.x - end.x), height: abs(tip.y - end.y)).insetBy(dx: -thick / 2, dy: -thick / 2) }
        func far(_ p: NSPoint) -> Double {
            let d = NSPoint(x: end.x - tip.x, y: end.y - tip.y), l = max(0.001, d.x * d.x + d.y * d.y), t = max(0, min(1, ((p.x - tip.x) * d.x + (p.y - tip.y) * d.y) / l))
            return hypot(p.x - tip.x - t * d.x, p.y - tip.y - t * d.y)
        }
    }
    /// The place of each tool on a screen with this free area, their tips towards the board. Upright they lie on top of each other, else they stand side by side; fanned out they lie around a point behind them.
    static func slots(_ look: Look, in area: NSRect) -> [Slot] {
        let long = length(look), n = tools.count, edge = 16.0, thick = tools.map { ($0 == .eraser ? eraserShape : look.style.thickness) * long }
        let ahead = look.isUpright ? (look.place == .left ? 0 : Double.pi) : (look.place == .top ? -Double.pi / 2 : Double.pi / 2)
        // From the top down, or from the left to the right.
        let turn = look.isUpright ? (look.place == .left ? -1.0 : 1) : (look.place == .top ? 1.0 : -1)
        // The middle of each along the row; the eraser takes more of it.
        var at = 0.0, along: [Double] = []
        for t in thick { along.append(at + t / 2); at += t + look.spacing }
        let whole = at - look.spacing, open = max(0.001, min(180, look.fan) * .pi / 180), near = whole / open
        var all = (0..<n).map { i in
            let a = ahead + turn * (along[i] / whole - 0.5) * open, c = NSPoint(x: -near * cos(ahead), y: -near * sin(ahead))
            return Slot(tip: NSPoint(x: c.x + (near + long) * cos(a), y: c.y + (near + long) * sin(a)), end: NSPoint(x: c.x + near * cos(a), y: c.y + near * sin(a)), thick: thick[i])
        }
        let box = all.reduce(NSRect.null) { $0.union($1.box) }
        var corner = NSPoint(x: area.midX - box.width / 2, y: area.midY - box.height / 2)
        switch look.place { case .left: corner.x = area.minX + edge; case .right: corner.x = area.maxX - edge - box.width; case .top: corner.y = area.maxY - edge - box.height; case .bottom: corner.y = area.minY + edge }
        // Dragged elsewhere, it stays whole on the screen.
        corner = NSPoint(x: min(max(corner.x + look.moved.x, area.minX), max(area.minX, area.maxX - box.width)), y: min(max(corner.y + look.moved.y, area.minY), max(area.minY, area.maxY - box.height)))
        let by = NSPoint(x: corner.x - box.minX, y: corner.y - box.minY)
        for i in all.indices { all[i].tip.x += by.x; all[i].tip.y += by.y; all[i].end.x += by.x; all[i].end.y += by.y }
        return all
    }
    static func box(_ slots: [Slot]) -> NSRect { slots.reduce(NSRect.null) { $0.union($1.box) } }
    /// The tip of a stick, or the middle of the eraser, and the way it lies.
    private func rest(_ i: Int) -> (at: NSPoint, angle: Double) {
        let s = slots[i]
        // The light side of the eraser stays up.
        return Self.tools[i] == .eraser ? (s.middle, { let a = remainder(s.angle, .pi); return a > .pi / 2 - 0.01 ? a - .pi : a }()) : (s.tip, s.angle)
    }
    /// Which tool a click at this place means. The pointer that was left behind is small: around it half as much again counts as well.
    func tool(at p: NSPoint) -> Tool? {
        // On the body of another one that one is meant, however near the pointer lies.
        if let i = slots.indices.first(where: { Self.tools[$0] != held && slots[$0].far(p) <= slots[$0].thick / 2 }) { return Self.tools[i] }
        if let held, let i = Self.tools.firstIndex(of: held) { let c = slots[i].middle, r = max(Self.arrow * 1.5, slots[i].thick) / 2; if abs(p.x - c.x) <= max(r, slots[i].box.width / 2) , abs(p.y - c.y) <= r { return held } }
        guard let i = slots.indices.min(by: { slots[$0].far(p) < slots[$1].far(p) }), slots[i].far(p) <= slots[i].thick / 2 + max(3, shown.spacing / 2 + 1) else { return nil }
        return Self.tools[i]
    }
    /// How large the pointer is drawn that was left behind.
    static let arrow = 26.0

    // MARK: Out and home

    /// `from`: where the sticks are now. The rainbow comes out of the gray one.
    func open(_ look: Look, on screen: NSScreen, from: [LessonColor?: (at: NSPoint, angle: Double)]) {
        (self.screen, area) = (screen.frame, screen.visibleFrame)
        show(look)
        slots = Self.slots(shown, in: area)
        onHome = nil
        if !from.isEmpty { home = from }
        let window = self.window ?? make()
        window.setFrame(self.screen, display: false)
        paint(screen.backingScaleFactor)
        let corner = NSPoint(x: area.maxX - 60, y: area.minY + 40), isFresh = !isOut && (items.allSatisfy { $0.layer.presentation()?.opacity ?? 0 < 0.02 } || window.isVisible == false)
        (isOut, hasLanded, held, over, flashes) = (true, false, nil, nil, [])
        generation += 1
        window.alphaValue = 1
        window.orderFrontRegardless()
        var last = 0.0
        for (i, item) in items.enumerated() {
            let isNew = Self.isNew(item.tool), r = rest(i)
            if isFresh {
                let start = home[Self.source(item.tool)] ?? home[LessonColor?.none] ?? home.values.first ?? (corner, 0.8)
                set(item, at: start.at, angle: start.angle, size: home.isEmpty || isNew ? 0.15 : 1)
            }
            // One after the other, and the new ones out of the gray one.
            let wait = still ? 0 : (isNew ? 0.14 : 0) + Double(i) * 0.02
            last = max(last, fly(item, to: r.at, angle: r.angle, size: 1, after: wait))
        }
        if still { hasLanded = true } else { land(after: last) }
        place()
        // Below the sticks, which take no click themselves.
        grip.orderFrontRegardless()
        window.orderFrontRegardless()
        run()
    }
    /// Goes up with each flight: what waits for an older one is not meant any more.
    private var generation = 0
    private func land(after seconds: Double) {
        let mine = generation
        Task { try? await Task.sleep(for: .seconds(seconds)); guard mine == generation, isOut, !hasLanded else { return }; hasLanded = true; thunder(CACurrentMediaTime()) }
    }
    /// The board went to another display.
    func move(to new: NSScreen) {
        guard isOut, new.frame != screen || new.visibleFrame != area else { return }
        (screen, area) = (new.frame, new.visibleFrame)
        window?.setFrame(screen, display: false)
        arrange()
    }
    /// The keys were let go: everything flies back, and then the usual chalk is there again.
    func close(_ done: @escaping () -> Void) {
        guard isOut else { return done() }
        (isOut, over, flashes) = (false, nil, [])
        light(nil)
        grip.orderOut(nil)
        if held != nil { held = nil; onHeld(nil) }
        onHome = done
        generation += 1
        link?.invalidate()
        link = nil
        guard !still else { return finish() }
        var last = 0.0
        for (i, item) in items.enumerated() {
            let to = home[Self.source(item.tool)] ?? home[LessonColor?.none] ?? rest(i)
            last = max(last, fly(item, to: to.at, angle: to.angle, size: Self.isNew(item.tool) || home.isEmpty ? 0 : 1, after: 0))
        }
        draw()
        let mine = generation
        Task { try? await Task.sleep(for: .seconds(last)); if mine == generation, !isOut { finish() } }
    }
    private var onHome: (() -> Void)?
    private func finish() {
        link?.invalidate()
        link = nil
        window?.orderOut(nil)
        let done = onHome
        onHome = nil
        done?()
    }
    private static func source(_ tool: Tool) -> LessonColor? { if case .chalk(let ink) = tool { ink.color } else { nil } }
    /// The usual chalk has none of these.
    private static func isNew(_ tool: Tool) -> Bool { tool == .eraser || tool == .chalk(.rainbow) }

    private func make() -> NSPanel {
        let w = Chalk.panel(), view = NSView(frame: .zero)
        w.title = "Chalk Tray"
        view.wantsLayer = true
        w.contentView = view
        for (layer, width, color, opacity) in [(glow, 9.0, NSColor(red: 0.45, green: 0.7, blue: 1, alpha: 1), Float(0.5)), (bolt, 2.4, NSColor(red: 0.92, green: 0.97, blue: 1, alpha: 1), Float(1))] {
            (layer.fillColor, layer.strokeColor, layer.lineWidth, layer.opacity) = (nil, color.cgColor, width, opacity)
            (layer.lineJoin, layer.lineCap) = (.miter, .round)
            (layer.shadowColor, layer.shadowRadius, layer.shadowOpacity, layer.shadowOffset) = (NSColor(red: 0.4, green: 0.65, blue: 1, alpha: 1).cgColor, 8, 1, .zero)
            view.layer?.addSublayer(layer)
        }
        items = Self.tools.map(Item.init)
        let cursor = NSCursor.arrow.image
        (arrow.contents, arrow.contentsGravity, arrow.bounds, arrow.isHidden) = (cursor.layerContents(forContentsScale: 3), .resizeAspect, CGRect(x: 0, y: 0, width: Self.arrow, height: Self.arrow), true)
        (arrow.shadowOpacity, arrow.shadowRadius, arrow.shadowOffset) = (0.35, 2, CGSize(width: 0, height: -1))
        view.layer?.addSublayer(arrow)
        // There is always one in the hand: its own empty place gives nothing back.
        grip.onClick = { [weak self] p in guard let self, isOut, let t = tool(at: p), t != held else { return }; take(t) }
        // A chalk in the hand draws on what lies under the gaps of the tray.
        grip.isThrough = { [weak self] p in guard let self, held != nil else { return false }; return tool(at: p) == nil && overBoard(p) }
        grip.onThrough = { [weak self] in self?.onThrough($0, $1) }
        grip.onDrag = { [weak self] d in
            guard let self, isOut else { return }
            shown.moved = CGPoint(x: shown.moved.x + d.x, y: shown.moved.y + d.y)
        }
        // Where it really is: held at an edge of the screen, it went no further.
        grip.onDrop = { [weak self] in
            guard let self else { return }
            var plain = shown
            plain.moved = .zero
            let a = Self.box(slots), b = Self.box(Self.slots(plain, in: area))
            onMoved(CGPoint(x: a.minX - b.minX, y: a.minY - b.minY))
        }
        for i in items { view.layer?.addSublayer(i.layer); (i.body.shadowOpacity, i.body.shadowRadius, i.body.shadowOffset) = (0.35, 4, CGSize(width: 0, height: -1)) }
        window = w
        return w
    }
    private func paint(_ scale: CGFloat) {
        let long = Self.length(shown), thick = shown.style.thickness * long
        painted = shown.painted
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for i in items {
            let l = i.body
            l.contentsScale = scale
            l.contentsGravity = .resize
            (l.minificationFilter, l.shouldRasterize) = (.trilinear, false)
            switch i.tool {
            case .eraser:
                l.contents = NSImage(named: "eraser")?.cgImage(forProposedRect: nil, context: nil, hints: nil)
                (l.bounds, l.anchorPoint) = (CGRect(x: 0, y: 0, width: long, height: long * Self.eraserShape), CGPoint(x: 0.5, y: 0.5))
                let f = i.felt
                (f.contents, f.contentsScale, f.contentsGravity, f.minificationFilter) = (NSImage(named: "eraser-felt")?.cgImage(forProposedRect: nil, context: nil, hints: nil), scale, .resize, .trilinear)
                (f.bounds, f.shadowOpacity, f.shadowRadius, f.shadowOffset) = (CGRect(x: 0, y: 0, width: long * 0.985, height: long * Self.eraserShape * 0.97), 0.35, 4, CGSize(width: 0, height: -1))
                l.shadowOpacity = 0
            case .chalk(let ink):
                l.contents = ink == .rainbow ? NSImage(named: "chalk-drawn-rainbow")?.cgImage(forProposedRect: nil, context: nil, hints: nil) : ChalkPicture.image(ink.color, style: shown.style, length: long, thick: thick)
                (l.bounds, l.anchorPoint) = (CGRect(x: 0, y: 0, width: long, height: thick), CGPoint(x: 0.03, y: 0.5))
            }
            // With its outline known, the shadow is not worked out anew for each frame.
            let b = i.body.bounds.insetBy(dx: 1, dy: 1), round = min(b.height / 2, 9)
            i.body.shadowPath = CGPath(roundedRect: b, cornerWidth: round, cornerHeight: round, transform: nil)
            i.felt.shadowPath = CGPath(roundedRect: i.felt.bounds, cornerWidth: 4, cornerHeight: 4, transform: nil)
            // The body turns about its tip, which lies in the middle of its layer.
            (i.layer.bounds, l.position) = (.zero, .zero)
            i.light(thick, at: CGPoint(x: long * 0.03, y: 0), shown.glow, still)
        }
        CATransaction.commit()
    }

    // MARK: Moving

    private func run() {
        guard link == nil, let view = window?.contentView else { return }
        last = 0
        let l = view.displayLink(target: self, selector: #selector(step))
        l.add(to: .main, forMode: .common)
        link = l
    }
    /// The way to its place, given to the graphics of the Mac as a whole: it stays smooth however busy the app is, as when the microphone opens. How long it takes.
    @discardableResult private func fly(_ item: Item, to at: NSPoint, angle: Double, size: Double, after wait: Double = 0, quick: Bool = false) -> Double {
        let l = item.layer, now = l.presentation() ?? l, from = (now.position, now.value(forKeyPath: "transform.rotation.z") as? Double ?? item.angle, now.value(forKeyPath: "transform.scale.x") as? Double ?? item.size, now.opacity)
        // The shorter way round.
        let turned = from.1 + remainder(angle - from.1, 2 * .pi)
        set(item, at: at, angle: angle, size: size)
        guard !still else { return 0 }
        func spring(_ path: String, _ a: Any, _ b: Any) -> CASpringAnimation {
            let s = CASpringAnimation(keyPath: path)
            (s.fromValue, s.toValue, s.mass, s.stiffness, s.damping) = (a, b, 1, quick ? 420 : 150, quick ? 36 : 21)
            s.duration = quick ? 0.4 : 0.85
            return s
        }
        let all = CAAnimationGroup()
        all.animations = [spring("position", NSValue(point: from.0), NSValue(point: l.position)), spring("transform.rotation.z", from.1, turned), spring("transform.scale", from.2, max(0.001, size)), spring("opacity", from.3, l.opacity)]
        all.duration = quick ? 0.4 : 0.85
        (all.beginTime, all.fillMode) = (l.convertTime(CACurrentMediaTime(), from: nil) + wait, .backwards)
        l.add(all, forKey: "fly")
        return wait + (quick ? 0.3 : 0.62)
    }
    private func set(_ item: Item, at: NSPoint, angle: Double, size: Double) {
        (item.at, item.angle, item.size) = (at, angle, size)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        item.layer.position = CGPoint(x: at.x - screen.minX, y: at.y - screen.minY)
        item.layer.transform = CATransform3DScale(CATransform3DMakeRotation(angle, 0, 0, 1), max(0.001, size), max(0.001, size), 1)
        item.layer.opacity = Float(min(1, size * 1.5))
        CATransaction.commit()
    }
    /// Only what follows the pointer is moved frame by frame.
    @objc private func step(_ l: CADisplayLink) {
        let now = CACurrentMediaTime(), dt = last == 0 ? 1 / 60 : min(0.05, max(0.001, now - last))
        #if DEBUG
        if last > 0 { Self.gaps.append(now - last) }
        #endif
        last = now
        guard isOut else { return }
        let p = pointer(), new = hasLanded || still ? tool(at: p) : nil
        if new != over {
            for (i, item) in items.enumerated() where item.tool != held && (item.tool == new || item.tool == over) { let r = rest(i); fly(item, to: r.at, angle: r.angle, size: item.tool == new ? 1.14 : 1, quick: true) }
            over = new
        }
        if let held, let item = items.first(where: { $0.tool == held }) {
            // Its tip is where the pointer is, a blink after it was taken, or a line would begin beside it.
            let k = exp(-dt / item.ease)
            item.off = hypot(item.off.x, item.off.y) < 0.5 || still ? .zero : CGPoint(x: item.off.x * k, y: item.off.y * k)
            item.at = NSPoint(x: p.x + item.off.x, y: p.y + item.off.y)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            item.layer.position = CGPoint(x: item.at.x - screen.minX, y: item.at.y - screen.minY)
            CATransaction.commit()
        }
        if let e = items.first(where: { $0.tool == .eraser }) { drag(e, dt) }
        lighten(now)
        draw()
    }
    /// The felt clings to the board: pushed to the left it shows on the right, pushed up it shows below, and so in every direction between.
    private func drag(_ item: Item, _ dt: Double) {
        let wide = Self.length(shown) * Self.eraserShape, by = item.before.map { CGPoint(x: (item.at.x - $0.x) / dt, y: (item.at.y - $0.y) / dt) } ?? .zero, speed = hypot(by.x, by.y)
        item.before = item.at
        let k = held == .eraser ? Self.feltMost * (1 - exp(-speed / 260)) : 0
        let goal = speed > 12 && k > 0.02 ? CGPoint(x: -by.x / speed * k * wide, y: -by.y / speed * k * wide) : CGPoint(x: Self.feltRest.x * wide, y: Self.feltRest.y * wide)
        // Quickly behind the hand, slowly back.
        let ease = 1 - exp(-dt / (speed > 12 ? 0.05 : 0.18))
        item.lag = CGPoint(x: item.lag.x + (goal.x - item.lag.x) * ease, y: item.lag.y + (goal.y - item.lag.y) * ease)
    }
    private func draw() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for i in items where i.layer.zPosition != (held == i.tool ? 10 : 0) { i.layer.zPosition = held == i.tool ? 10 : 0 }
        // Told in the directions of the screen, however the eraser is turned.
        if let e = items.first(where: { $0.tool == .eraser }) { let c = cos(-e.angle), s = sin(-e.angle), at = CGPoint(x: e.lag.x * c - e.lag.y * s, y: e.lag.x * s + e.lag.y * c); if hypot(e.felt.position.x - at.x, e.felt.position.y - at.y) > 0.05 { e.felt.position = at } }
        // The pointer waits where the tool was taken from.
        arrow.isHidden = true
        if let held, let n = Self.tools.firstIndex(of: held) { let c = slots[n].middle, k = over == held ? 1.2 : 1; arrow.position = CGPoint(x: c.x - screen.minX, y: c.y - screen.minY); arrow.setAffineTransform(CGAffineTransform(scaleX: k, y: k)) }
        CATransaction.commit()
    }

    // MARK: Taking and putting back

    /// Nil: the pointer is a pointer again.
    /// `slowly`: it flies to the pointer from afar, seen on its way.
    func take(_ tool: Tool?, slowly: Bool = false) {
        guard held != tool else { return }
        let old = held
        held = tool
        if let i = items.firstIndex(where: { $0.tool == old }) { let r = rest(i); fly(items[i], to: r.at, angle: r.angle, size: 1, quick: true) }
        if let item = items.first(where: { $0.tool == tool }) {
            // As it is seen now; just opened, that is where its flight begins.
            let from = slowly ? item.layer.animation(forKey: "fly").flatMap { ($0 as? CAAnimationGroup)?.animations?.compactMap { $0 as? CASpringAnimation }.first { $0.keyPath == "position" }?.fromValue as? NSValue }?.pointValue ?? item.layer.position : item.layer.presentation()?.position ?? item.layer.position, p = pointer()
            item.ease = slowly ? 0.11 : 0.03
            item.off = CGPoint(x: from.x + screen.minX - p.x, y: from.y + screen.minY - p.y)
            // It turns and grows into the hand; where it is follows the pointer.
            fly(item, to: NSPoint(x: from.x + screen.minX, y: from.y + screen.minY), angle: item.tool == .eraser ? 0.12 : 50 * .pi / 180, size: 1.06, quick: true)
            let a = item.layer.animation(forKey: "fly") as? CAAnimationGroup, b = a?.mutableCopy() as? CAAnimationGroup
            b?.animations = b?.animations?.filter { ($0 as? CAPropertyAnimation)?.keyPath != "position" }
            if let b { item.layer.add(b, forKey: "fly") }
        }
        onHeld(tool)
    }

    // MARK: Two flashes

    /// As the lightning of the spinning chalk: lit for a blink, dark for a moment, and lit once more.
    private func thunder(_ now: Double) {
        guard shown.lightning > 0.01, !still else { return }
        let first = now + 0.02, dark = first + Double.random(in: 0.05...0.1), second = dark + Double.random(in: 0.08...0.2)
        flashes = [(first, true), (dark, false), (second, true), (second + Double.random(in: 0.05...0.1), false)]
    }
    private func lighten(_ now: Double) {
        guard let next = flashes.first, now >= next.at else { return }
        flashes.removeFirst()
        light(next.isLit ? Self.bolts(slots, shown) : nil)
        #if DEBUG
        if next.isLit { Log.line("tray flash") }
        #endif
    }
    private func light(_ path: CGPath?) {
        let k = max(0, min(2, shown.lightning))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var here = CGAffineTransform(translationX: -screen.minX, y: -screen.minY)
        let own = path?.copy(using: &here)
        (bolt.path, glow.path) = (own, own)
        (bolt.lineWidth, glow.lineWidth, bolt.opacity, glow.opacity) = (2.4 * (0.6 + 0.4 * k), 9 * (0.5 + 0.5 * k), Float(min(1, 0.55 + 0.45 * k)), Float(min(1, 0.5 * k)))
        CATransaction.commit()
    }
    /// A few bolts from one stick across to another, and out past their ends.
    private static func bolts(_ slots: [Slot], _ look: Look) -> CGPath {
        let path = CGMutablePath()
        let k = max(0.2, min(2, look.lightning))
        for n in 0..<max(1, Int((Double.random(in: 2...3) * k).rounded())) {
            // The first always runs along the whole of it.
            if n == 0 { SpinLights.jag(path, from: slots[0].middle, to: slots[slots.count - 1].middle, branch: true); continue }
            let a = slots.randomElement()!, b = slots.randomElement()!, reach = 1 + 0.55 * k
            SpinLights.jag(path, from: a.middle, to: Bool.random() ? b.tip : CGPoint(x: b.end.x + (b.tip.x - b.end.x) * reach, y: b.end.y + (b.tip.y - b.end.y) * reach), branch: true)
        }
        return path
    }
    #if DEBUG
    var told: String { items.map { "\($0.tool) \(Int($0.at.x)) \(Int($0.at.y))" }.joined(separator: ", ") + " landed \(hasLanded) held \(String(describing: held))" }
    #endif
}

/// What takes the clicks on the tray and is dragged with it: nearly clear, or clicks would fall through it to what lies below.
final class TrayGrip: NSPanel {
    enum Press { case down, drag, up }
    var isThrough: (NSPoint) -> Bool = { _ in false }, onThrough: (Press, NSPoint) -> Void = { _, _ in }
    private var goesThrough = false
    var onClick: (NSPoint) -> Void = { _ in }, onDrag: (NSPoint) -> Void = { _ in }, onDrop: () -> Void = {}
    private var start: NSPoint?, last = NSPoint.zero, isDragging = false
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        (isOpaque, hasShadow, hidesOnDeactivate, canHide, isReleasedWhenClosed, animationBehavior) = (false, false, false, false, false, .none)
        backgroundColor = NSColor.black.withAlphaComponent(0.004)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        title = "Chalk Tray Grip"
        setAccessibilityLabel("Chalk tray")
    }
    override var canBecomeKey: Bool { false }
    // With Control held macOS takes the left button for the right one.
    override func sendEvent(_ e: NSEvent) {
        let p = convertPoint(toScreen: e.locationInWindow)
        switch e.type {
        case .leftMouseDown, .rightMouseDown:
            goesThrough = isThrough(p)
            if goesThrough { return onThrough(.down, p) }
            (start, last, isDragging) = (p, p, false)
        case .leftMouseDragged, .rightMouseDragged:
            if goesThrough { return onThrough(.drag, p) }
            guard let start else { return }
            if !isDragging, hypot(p.x - start.x, p.y - start.y) < 7 { return }
            isDragging = true
            let by = NSPoint(x: p.x - last.x, y: p.y - last.y)
            last = p
            onDrag(by)
        case .leftMouseUp, .rightMouseUp:
            if goesThrough { goesThrough = false; return onThrough(.up, p) }
            if start != nil { isDragging ? onDrop() : onClick(p) }
            (start, isDragging) = (nil, false)
        default: super.sendEvent(e)
        }
    }
}

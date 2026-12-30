import SwiftUI

/// Chalk lines drawn by hand.
struct InkLines: View {
    let lines: [HandLine], paper: PaperTone, width: CGFloat
    var body: some View {
        Canvas { c, _ in for l in lines { Self.draw(l, c, paper, width) } }.frame(width: width, height: width * Pad.height).allowsHitTesting(false)
    }
    /// Specks as the teeth of the paper leave them, denser in some places than in others.
    static let grain: CGImage? = {
        let n = 256
        var seed: UInt64 = 7
        func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 40) / Double(1 << 24) }
        var d = [UInt8](repeating: 0, count: n * n * 4)
        for _ in 0..<5200 {
            let x = Int(next() * Double(n)), y = Int(next() * Double(n)), wide = next() < 0.25 ? 2 : 1, a = 60 + next() * 150
            let dense = 0.5 + 0.5 * sin(Double(x) / Double(n) * 4 * .pi) * cos(Double(y) / Double(n) * 6 * .pi)
            guard next() < 0.35 + 0.65 * dense else { continue }
            for i in 0..<wide { for j in 0..<wide { d[(((y + j) % n) * n + (x + i) % n) * 4 + 3] = UInt8(a) } }
        }
        return d.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage() }
    }()
    private static var tinted: [PaperTone: CGImage] = [:]
    /// The same specks in the colour of the paper, to lay over a stroke that is this wide.
    static func specks(_ paper: PaperTone, wide: CGFloat) -> ImagePaint? {
        if tinted[paper] == nil, let grain, let c = CGContext(data: nil, width: grain.width, height: grain.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
            let all = CGRect(x: 0, y: 0, width: grain.width, height: grain.height), s = paper.shade
            c.draw(grain, in: all); c.setBlendMode(.sourceIn); c.setFillColor(red: s.r / 255, green: s.g / 255, blue: s.b / 255, alpha: 1); c.fill(all)
            tinted[paper] = c.makeImage()
        }
        return tinted[paper].map { ImagePaint(image: Image(decorative: $0, scale: 1), scale: max(0.35, wide / 13)) }
    }
    static let rainbow: [Shade] = [Shade(236, 92, 84), Shade(247, 150, 66), Shade(250, 212, 84), Shade(108, 190, 106), Shade(74, 150, 232), Shade(150, 104, 212)]
    static func color(_ ink: HandInk, _ paper: PaperTone) -> Color {
        var item = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: true), text: "", color: ink.color, isQuiet: ink == .gray)
        item.strong = true
        return item.shade(paper, .crayon).color
    }
    private static func draw(_ l: HandLine, _ c: GraphicsContext, _ paper: PaperTone, _ width: CGFloat) {
        let points = (l.points.count > 2 ? Brush.curve(l.points, closed: false) : l.points).map { CGPoint(x: $0.x * width, y: $0.y * width) }, wide = HandLine.width * width
        guard points.count > 1 else { return }
        let way = Path { $0.addLines(points) }
        c.drawLayer { c in
            let style = StrokeStyle(lineWidth: wide, lineCap: .round, lineJoin: .round)
            if l.ink == .rainbow {
                // The colours follow each other along the line.
                let step = max(6, width * 0.02)
                var run = 0.0, i = 1, from = 0, n = 0
                while i < points.count {
                    run += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
                    if run > step || i == points.count - 1 { c.stroke(Path { $0.addLines(Array(points[from...i])) }, with: .color(rainbow[n % 6].color), style: style); (from, run, n) = (i, 0, n + 1) }
                    i += 1
                }
            } else { c.stroke(way, with: .color(color(l.ink, paper)), style: style) }
            // Where the chalk did not take: the same fine specks each time.
            guard let grain = Self.grain else { return }
            c.blendMode = .destinationOut
            c.fill(Path(way.boundingRect.insetBy(dx: -wide, dy: -wide)), with: .tiledImage(Image(decorative: grain, scale: 1), origin: .zero, scale: max(0.35, wide / 13)))
        }
    }
}

/// What was drawn by hand on the page that is seen, the line that is being drawn, and what is circled. What the AI works on breathes softly until its picture is there.
struct InkLayer: View {
    let studio: Studio, page: BoardPage, paper: PaperTone, width: CGFloat
    var body: some View {
        let jobs = studio.center.jobs.filter { $0.page == page.id }, busy = Set(jobs.flatMap { $0.spot.lines.map(\.root) })
        ZStack(alignment: .topLeading) {
            // Each on its own, so that one can be dragged.
            let all = studio.center.seen(page).inkOnTop, top = all.filter { !busy.contains($0.root) }
            ForEach(top.reduce(into: [UUID]()) { if !$0.contains($1.onSheet) { $0.append($1.onSheet) } }, id: \.self) { s in InkLines(lines: top.filter { $0.onSheet == s }, paper: paper, width: width).modifier(Held(center: studio.center, id: .ink(s), width: width)) }
            ForEach(jobs) { j in
                ZStack(alignment: .topLeading) {
                    InkLines(lines: all.filter { l in j.spot.lines.contains { $0.root == l.root } }, paper: paper, width: width)
                    if !j.hasDrawn { Rings(rings: j.spot.rings, ways: j.spot.ways, width: width) }
                }.modifier(Breathes()).transition(.opacity)
            }
            LiveInk(hand: studio.hand, page: page.id, paper: paper, width: width)
        }.animation(.easeOut(duration: 0.35), value: jobs).animation(.easeOut(duration: 0.35), value: busy)
    }
}
/// Only this is made anew while a line is drawn.
private struct LiveInk: View {
    let hand: Hand, page: UUID, paper: PaperTone, width: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            if hand.page == page {
                // Where the eraser went, as a wiped trace, until the words are there.
                Canvas { c, _ in for r in hand.rubs where r.count > 1 { c.stroke(Path { $0.addLines(r.map { CGPoint(x: $0.x * width, y: $0.y * width) }) }, with: .color(Color(nsColor: .systemBlue).opacity(0.2)), style: StrokeStyle(lineWidth: width * 0.03, lineCap: .round, lineJoin: .round)) } }.frame(width: width, height: width * Pad.height).allowsHitTesting(false)
                if let l = hand.line { InkLines(lines: [l], paper: paper, width: width) }
                Rings(rings: hand.rings, ways: hand.ways, width: width)
            }
        }
    }
}
private struct Breathes: ViewModifier {
    @State private var isLow = false
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View { content.opacity(isLow ? 0.4 : 1).onAppear { if !still { withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { isLow = true } } } }
}
/// The trail of the circle stays, and nothing else: no box.
struct Rings: View {
    let rings: [[CGPoint]], ways: [[CGPoint]], width: CGFloat
    var body: some View {
        ZStack {
            Canvas { c, _ in
                func path(_ points: [CGPoint], closed: Bool) -> Path { let p = (points.count > 2 ? Brush.curve(points, closed: closed) : points).map { CGPoint(x: $0.x * width, y: $0.y * width) }; return Path { $0.addLines(p); if closed { $0.closeSubpath() } } }
                func draw(_ p: Path) {
                    c.stroke(p, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 7.5, lineCap: .round, lineJoin: .round))
                    c.stroke(p, with: .color(Color(nsColor: .systemBlue)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                }
                for r in rings { draw(path(r, closed: true)) }
                for w in ways {
                    draw(path(w, closed: false))
                    // Which way it goes.
                    guard let b = w.last, let a = w.dropLast().last(where: { hypot($0.x - b.x, $0.y - b.y) > 0.012 }) ?? w.first else { continue }
                    let t = atan2(b.y - a.y, b.x - a.x), tip = CGPoint(x: b.x * width, y: b.y * width)
                    draw(Path { p in for s in [-1.0, 1] { p.move(to: tip); p.addLine(to: CGPoint(x: tip.x - 15 * cos(t + s * 0.5), y: tip.y - 15 * sin(t + s * 0.5))) } })
                }
            }
        }.frame(width: width, height: width * Pad.height).shadow(color: Color(nsColor: .systemBlue).opacity(0.5), radius: 4).allowsHitTesting(false)
    }
}

/// Lies over the whole window while the chalk is out, takes the mouse for it, and shows the fading trail of the eraser.
struct HandOverlay: NSViewRepresentable {
    let hand: Hand, frame: CGRect
    func makeNSView(context: Context) -> Cover { Cover(hand) }
    func updateNSView(_ v: Cover, context: Context) { hand.frame = frame; hand.cover = v; v.isOn = hand.isOn && !hand.isHidden; v.hides = v.isOn && hand.tool != nil }

    final class Cover: NSView {
        let hand: Hand
        private struct Move { var at: CGPoint, time: Double }
        private var trail: [Move] = [], bands: [CAShapeLayer] = [], link: CADisplayLink?
        static let seconds = 1.5
        #if DEBUG
        /// A test copy moves a hand of its own, not the pointer of whoever works on this Mac.
        static var isBlind = Launch.isTest && !Launch.hasKeys
        #endif
        var pointer: () -> NSPoint = { NSEvent.mouseLocation }
        var isOn = false { didSet { if isOn != oldValue { isOn ? start() : stop() } } }
        /// The chalk itself is seen in place of the pointer.
        var hides = false { didSet { if hides != oldValue { window?.invalidateCursorRects(for: self) } } }
        private static let nothing = NSCursor(image: NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in true }, hotSpot: NSPoint(x: 8, y: 8))
        override var isFlipped: Bool { true }
        init(_ hand: Hand) {
            self.hand = hand
            super.init(frame: .zero)
            wantsLayer = true
            let blue = NSColor.systemBlue.cgColor
            bands = (0..<10).map { band in
                let l = CAShapeLayer(), fade = 1 - Double(band) / 10
                (l.fillColor, l.strokeColor, l.lineWidth, l.lineCap, l.lineJoin) = (nil, blue, 2 + 4.5 * fade, .round, .round)
                (l.opacity, l.shadowColor, l.shadowOpacity, l.shadowRadius, l.shadowOffset) = (Float(fade * 0.95), blue, Float(fade * 0.8), 5, .zero)
                layer?.addSublayer(l)
                return l
            }
        }
        required init?(coder: NSCoder) { nil }
        override func resetCursorRects() { if hides { addCursorRect(bounds, cursor: Self.nothing) } }
        override func hitTest(_ point: NSPoint) -> NSView? { isOn && !(hand.showsBar && hand.bar.contains(convert(point, from: superview))) ? self : nil }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        private func place(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
        /// A place on the screen, for presses that come through the tray. Nil beside the board.
        func place(onScreen p: NSPoint) -> CGPoint? { window.map { convert($0.convertPoint(fromScreen: p), from: nil) } }
        // With Control held macOS takes the left button for the right one.
        override func mouseDown(with e: NSEvent) { press(e) }
        override func rightMouseDown(with e: NSEvent) { press(e) }
        /// The three ways above the bar can be chosen with the keys held, when macOS makes a right click of every click.
        private func press(_ e: NSEvent) { let p = place(e); if let m = hand.modes.first(where: { $0.value.contains(p) })?.key { hand.choose(m) } else { hand.press(p) } }
        override func mouseDragged(with e: NSEvent) { hand.drag(place(e)) }
        override func rightMouseDragged(with e: NSEvent) { hand.drag(place(e)) }
        override func mouseUp(with e: NSEvent) { hand.release() }
        override func rightMouseUp(with e: NSEvent) { hand.release() }
        override func menu(for event: NSEvent) -> NSMenu? { nil }
        private func start() {
            trail = []
            link = displayLink(target: self, selector: #selector(tick))
            link?.add(to: .main, forMode: .common)
        }
        private func stop() { link?.invalidate(); link = nil; trail = []; show() }
        @objc private func tick() { follow(at: CACurrentMediaTime()) }
        func follow(at now: Double) {
            guard let window else { return }
            #if DEBUG
            if Self.isBlind { return }
            #endif
            let p = convert(window.convertPoint(fromScreen: pointer()), from: nil)
            hand.move(to: p)
            if hand.tool == .eraser { if trail.last.map({ hypot($0.at.x - p.x, $0.at.y - p.y) > 1.5 }) ?? true { trail.append(Move(at: p, time: now)) } } else { trail = [] }
            trail.removeAll { now - $0.time > Self.seconds }
            show(now)
        }
        private func show(_ now: Double = 0) {
            let paths = bands.map { _ in CGMutablePath() }
            for (a, b) in zip(trail, trail.dropFirst()) {
                let p = paths[min(bands.count - 1, max(0, Int((now - b.time) / Self.seconds * Double(bands.count))))]
                p.move(to: a.at); p.addLine(to: b.at)
            }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for (l, p) in zip(bands, paths) { l.path = p }
            CATransaction.commit()
        }
    }
}

/// The edge of the window lights up in the colours of the rainbow, softly moving, while somebody says the first thing for an empty page.
/// Its softness is worked out once and kept as a picture; from then on the graphics of the Mac only turn the colours below it. Blurred anew for each frame it held up
/// everything else, and the chalk that flies in at the same moment came in jerks.
struct Glow: NSViewRepresentable {
    /// 1 is a soft narrow light, 2 twice as wide.
    var size = 1.0
    @Environment(\.accessibilityReduceMotion) private var still
    func makeNSView(context: Context) -> Light { Light() }
    func updateNSView(_ v: Light, context: Context) { (v.size, v.isStill) = (size, still) }

    final class Light: NSView {
        var size = 1.0 { didSet { if size != oldValue { make() } } }
        var isStill = false { didSet { if isStill != oldValue { make() } } }
        /// Each a turning wheel of colours, seen through a soft frame.
        private var rings: [(frame: CALayer, colors: CAGradientLayer)] = []
        private static let colors: [(Double, Double, Double)] = [(1, 0.36, 0.42), (1, 0.62, 0.26), (1, 0.86, 0.35), (0.4, 0.86, 0.52), (0.3, 0.72, 1), (0.55, 0.45, 1), (0.98, 0.42, 0.86), (1, 0.36, 0.42)]
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            setAccessibilityElement(false)
            make()
        }
        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        private func make() {
            for r in rings { r.frame.removeFromSuperlayer() }
            // From a wide soft light to a bright thin line, each turning at its own pace, so that the colours run into each other.
            rings = [(19.0, 17.0, 26.0, 0.62, 0.0), (10, 7.5, -34, 0.68, 90), (3.5, 2, 44, 0.85, 200), (1.5, 0.5, 44, 0.75, 200)].map { wide, blur, pace, light, from in
                let frame = CALayer(), colors = CAGradientLayer(), mask = CALayer()
                let image = Self.soft(wide * size, blur * size)
                (mask.contents, mask.contentsScale, mask.contentsCenter) = (image, 1, CGRect(x: 0.5, y: 0.5, width: 0.001, height: 0.001))
                frame.mask = mask
                colors.type = .conic
                colors.colors = Self.colors.map { CGColor(srgbRed: $0.0, green: $0.1, blue: $0.2, alpha: 1) }
                (colors.startPoint, colors.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.5))
                colors.transform = CATransform3DMakeRotation(from * .pi / 180, 0, 0, 1)
                frame.opacity = Float(light)
                frame.addSublayer(colors)
                layer?.addSublayer(frame)
                if !isStill {
                    let turn = CABasicAnimation(keyPath: "transform.rotation.z"), a = from * .pi / 180
                    (turn.fromValue, turn.toValue, turn.duration, turn.repeatCount) = (a, a - (pace > 0 ? 2 : -2) * .pi, 360 / abs(pace), .infinity)
                    colors.add(turn, forKey: "turn")
                    let pulse = CABasicAnimation(keyPath: "opacity")
                    (pulse.fromValue, pulse.toValue, pulse.duration, pulse.autoreverses, pulse.repeatCount) = (light * 0.72, light, 1.6 + from / 400, true, .infinity)
                    pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    frame.add(pulse, forKey: "pulse")
                }
                return (frame, colors)
            }
            needsLayout = true
        }
        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let far = hypot(bounds.width, bounds.height)
            for r in rings {
                r.frame.frame = bounds
                r.frame.mask?.frame = bounds
                r.colors.bounds = CGRect(x: 0, y: 0, width: far, height: far)
                r.colors.position = CGPoint(x: bounds.midX, y: bounds.midY)
            }
            CATransaction.commit()
        }
        /// A soft frame, small: its corners stay as they are, and the middle of each side is drawn out to any length.
        private static func soft(_ wide: Double, _ blur: Double) -> CGImage? {
            let room = (wide + blur * 3 + 24).rounded(.up), n = Int(room * 2) + 1, pad = blur * 3 + 4, whole = CGRect(x: 0, y: 0, width: Double(n) + 2 * pad, height: Double(n) + 2 * pad)
            guard let c = CGContext(data: nil, width: Int(whole.width), height: Int(whole.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            c.setStrokeColor(CGColor(gray: 1, alpha: 1))
            c.setLineWidth(wide)
            c.addPath(CGPath(roundedRect: CGRect(x: pad + wide / 2, y: pad + wide / 2, width: Double(n) - wide, height: Double(n) - wide), cornerWidth: 14, cornerHeight: 14, transform: nil))
            c.strokePath()
            guard let sharp = c.makeImage() else { return nil }
            let soft = CIImage(cgImage: sharp).applyingGaussianBlur(sigma: blur).cropped(to: CGRect(x: pad.rounded(), y: pad.rounded(), width: Double(n), height: Double(n)))
            return CIContext(options: [.workingColorSpace: NSNull()]).createCGImage(soft, from: soft.extent)
        }
    }
}

/// What becomes of a drawing by hand, above the bar where one looks while drawing.
struct ModeBar: View {
    let studio: Studio
    @Namespace private var bubble
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let now = studio.preferences.value.handMode
        HStack(spacing: 2) {
            ForEach(HandMode.allCases, id: \.self) { m in
                Button { studio.preferences.value.handMode = m } label: {
                    // As wide as when it is chosen, so that nothing moves but the bubble.
                    Text(m.title).font(.system(size: 13, weight: .semibold)).hidden().overlay { Text(m.title).font(.system(size: 13, weight: m == now ? .semibold : .medium)).fixedSize().foregroundStyle(m == now ? Color.white : .white.opacity(0.72)) }
                        .padding(.horizontal, 15).padding(.vertical, 6).matchedGeometryEffect(id: m, in: bubble).contentShape(.capsule)
                }
                .buttonStyle(.plain).help(m.detail).accessibilityAddTraits(m == now ? .isSelected : []).accessibilityIdentifier("hand.mode.\(m.rawValue)")
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { studio.hand.modes[m] = $0 }
            }
        }
        // One bubble that slides from one to the other.
        .background { Capsule().fill(Color.accentColor).matchedGeometryEffect(id: now, in: bubble, isSource: false) }
        .animation(still ? nil : .spring(duration: 0.34, bounce: 0.18), value: now)
        .padding(4).background(.regularMaterial, in: .capsule).overlay { Capsule().strokeBorder(.white.opacity(0.14)) }.shadow(color: .black.opacity(0.25), radius: 10, y: 3)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain).accessibilityLabel("What you draw is kept as it is, polished, or generated")
    }
}

import CoreText
import SwiftUI

/// A printed comic. Black ink first: contours that swell on the side away from the light, shadows as solid black that runs out in feathers. Then a flat colour, printed a
/// little beside its line, and a screen of dots that grow towards the shadow. Words are lettered in bubbles, captions and big sounds.
struct ComicArt: Art {
    let letters = ArtLetters(font: ComicArt.lettering, color: Ink.black.color, isCapital: true, halo: Ink.note.color, titleSize: 18)
    static let lettering = "ChalkboardSE-Bold", loud = "MarkerFelt-Wide"
    static let page = CGRect(x: 0, y: 0, width: ArtStroke.wide, height: ArtStroke.wide * Pad.height)

    enum Ink {
        static let black = Shade(22, 18, 20), paper = Shade(253, 247, 229), note = Shade(255, 222, 70)
        /// The light comes from the upper left on every page, so shadows fall this way.
        static let fall = CGPoint(x: 0.56, y: 0.83)
        /// From one dot of the screen to the next.
        static let pitch: CGFloat = 4.7
    }
    enum Manner: String, CaseIterable {
        case flat, dots, ink, black, fur, puff, leaves, water, far, fade, glow, rays, focus, impact, line, limb, speed, tail, trail, bubble, shout, thought, caption, sound
        var isWords: Bool { [.bubble, .shout, .thought, .caption, .sound].contains(self) }
        /// Drawn along a way, also when the way was closed.
        var isWay: Bool { [.line, .limb, .speed, .tail, .trail].contains(self) }
    }
    /// What it is painted as: words are always lettered in something, a line stays a line.
    static func manner(_ s: ArtStroke) -> Manner {
        let asked = Manner(rawValue: s.manner)
        if !s.item.text.isEmpty { return asked.flatMap { $0.isWords ? $0 : nil } ?? .caption }
        if !s.isFilled { return asked.flatMap { $0.isWay || [.glow, .rays, .focus, .impact].contains($0) ? $0 : nil } ?? .line }
        // A bubble without words is only a white shape.
        return asked.flatMap { $0.isWords ? nil : $0 } ?? .flat
    }

    func margin(_ s: ArtStroke) -> CGFloat {
        switch Self.manner(s) {
        case .rays, .focus: 700
        case .limb, .speed, .tail: 14 + max(30, s.size * 0.6)
        case .sound: 26
        case .shout, .thought, .bubble, .caption: 64
        default: s.isArrow ? 34 : 16
        }
    }
    func words(_ s: ArtStroke) -> Color { .clear }

    // MARK: The page

    func ground(_ size: CGSize, _ c: inout GraphicsContext) { c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.paper.color)) }
    /// Cheap paper that has turned yellow, on which the ink did not take everywhere, and the frame of the panel in its white margin.
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {
        let all = CGRect(origin: .zero, size: size), panel = all.insetBy(dx: 8, dy: 8)
        c.fill(Path(all), with: .color(Shade(214, 170, 92).color.opacity(0.07)))
        c.fill(Self.specks, with: .color(Ink.paper.color.opacity(0.42)))
        c.fill(Self.fibres, with: .color(Shade(120, 84, 40).color.opacity(0.16)))
        var rim = Path(all.insetBy(dx: -2, dy: -2))
        rim.addRect(panel)
        c.fill(rim, with: .color(Shade(249, 241, 219).color), style: FillStyle(eoFill: true))
        c.stroke(Path { p in p.addLines([CGPoint(x: panel.minX, y: panel.minY + 0.5), CGPoint(x: panel.maxX, y: panel.minY - 0.4), CGPoint(x: panel.maxX + 0.4, y: panel.maxY), CGPoint(x: panel.minX - 0.5, y: panel.maxY + 0.3)]); p.closeSubpath() }, with: .color(Ink.black.color), style: StrokeStyle(lineWidth: 2.6, lineJoin: .miter))
    }
    private static let specks = strewn(520, 0.25...0.8, 11), fibres = strewn(260, 0.2...0.55, 5)
    private static func strewn(_ n: Int, _ r: ClosedRange<Double>, _ seed: Int) -> Path {
        Path { p in for i in 0..<n { let s = r.lowerBound + (r.upperBound - r.lowerBound) * pow(chance(i, seed + 2), 3); p.addEllipse(in: CGRect(x: chance(i, seed) * page.width, y: chance(i, seed + 1) * page.height, width: s * 2, height: s * 1.5)) } }
    }
    /// The title is the first caption of the panel.
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let box = r.insetBy(dx: -8, dy: -1).offsetBy(dx: 2, dy: 0)
        c.fill(Path(box.offsetBy(dx: 2.6, dy: 2.6)), with: .color(Ink.black.color))
        c.fill(Path(box), with: .color(Ink.note.color))
        c.stroke(Path(box), with: .color(Ink.black.color), lineWidth: 1.8)
    }

    // MARK: Painting

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        if let many = s.many { return strew(s, many, &c) }
        if s.isArrow { return arrow(s, &c) }
        let way = s.way
        guard way.count > 1 else { return }
        let manner = Self.manner(s)
        switch manner {
        case .line: line(s, way, &c)
        case .limb: limb(s, way, &c)
        case .speed: speed(s, way, &c)
        case .tail: tail(s, way, &c)
        case .trail: trail(s, way, &c)
        case .rays, .focus: rays(s, isFocus: manner == .focus, &c)
        case .impact: impact(s, &c)
        case .glow: glow(s, &c)
        case .bubble, .shout, .thought, .caption, .sound: letter(s, manner, &c)
        default: body(s, way, manner, &c)
        }
    }

    /// A thing with a contour: the ink runs around it, then the colour is printed and the dots over it.
    private func body(_ s: ArtStroke, _ way: [CGPoint], _ manner: Manner, _ c: inout GraphicsContext, openEnd: Bool = false) {
        let p = Plate.of(way, manner, chance: s.chance), o = p.origin
        var c = c
        c.translateBy(x: o.x, y: o.y)
        let colour = s.tint, hasOther = s.paint.other != nil && s.paint.other != s.paint.tint, dark = hasOther ? s.second : Self.shadow(colour), b = p.box
        let printed = s.part(0.55, 0.82), screened = s.part(0.68, 0.97)
        var inside = c
        if s.drawn < 1 { inside.clip(to: Self.pulled(b, printed)) }
        if manner == .black {
            inside.fill(p.body, with: .color(Ink.black.color))
            // The light on something black is a colour, in strokes.
            var lit = c
            lit.clip(to: p.body)
            if s.drawn < 1 { lit.clip(to: Self.pulled(b, screened)) }
            let sheen = colour.light < 0.16 && !hasOther ? nil : hasOther ? s.second : colour
            if let sheen { lit.fill(p.feathers, with: .color(sheen.color)) }
        } else {
            if !openEnd { inside.fill(p.body, with: .color(Ink.paper.color)); inside.clip(to: p.body) }
            // A hair beside its line, as the plates never met quite: on the light side the paper shows.
            let off = manner == .fade || manner == .far || openEnd ? .zero : CGPoint(x: min(1.5, b.width * 0.03), y: min(1.3, b.height * 0.03))
            inside.fill(p.body.offsetBy(dx: off.x, dy: off.y), with: .color(colour.color))
            var screen = c
            if s.drawn < 1 { screen.clip(to: Self.pulled(b, screened)) }
            p.printDots((manner == .far && !hasOther ? colour.lighter(0.45) : dark).color, &screen)
            if !p.feathers.isEmpty { screen.clip(to: p.body) }
            if manner == .water { screen.fill(p.lights, with: .color((hasOther && s.second.light > colour.light ? s.second : Ink.paper).color)) }
            if !p.feathers.isEmpty { screen.fill(p.feathers, with: .color(Ink.black.color)) }
        }
        guard manner != .fade else { return }
        let edge = manner == .far ? Self.shadow(Self.shadow(colour)).color : Ink.black.color
        c.fill(p.contour(s.part(0, 0.55), openEnd: openEnd), with: .color(edge))
        if !p.marks.isEmpty, s.drawn > 0.6 { var m = c; if s.drawn < 1 { m.clip(to: Self.pulled(b, s.part(0.6, 1))) }; m.fill(p.marks, with: .color(edge)) }
    }
    /// What a squeegee has pulled over so far, from the upper left to the lower right.
    private static func pulled(_ b: CGRect, _ part: Double) -> Path {
        let r = b.insetBy(dx: -4, dy: -4), lean = r.height * 0.35, x = r.minX + (r.width + lean) * part
        return Path { $0.addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: x, y: r.minY), CGPoint(x: x - lean, y: r.maxY), CGPoint(x: r.minX - lean, y: r.maxY)]); $0.closeSubpath() }
    }
    /// The ink that is printed in dots over a colour, for its dark side: warm colours go to a warm dark, white to a cool one.
    static func shadow(_ s: Shade) -> Shade { 
        if s.light > 0.6, max(s.r, s.g, s.b) - min(s.r, s.g, s.b) < 40 { return Shade(s.r * 0.62, s.g * 0.70, s.b * 0.84) }
        // Skin blushes and yellow turns orange: anything darker looks like a rash.
        return s.light > 0.68 && s.r > s.b ? Shade(s.r * 0.93, s.g * 0.70, s.b * 0.62) : Shade(s.r * 0.70, s.g * 0.54, s.b * 0.62)
    }

    /// A line of the brush: it is pressed down on its way and lifted at both ends.
    private func line(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        let long = Brush.length(way), w = s.size > 0 ? min(26, max(0.9, s.size * 0.6)) : min(3.2, max(1.5, 1.3 + long * 0.007))
        c.fill(Self.taper(Self.dense(way, 4), w, part: s.drawn, from: 0.35, to: 0.12), with: .color(s.tint.color))
    }
    /// A stroke whose breadth swells from `from` to the whole in its middle and runs out to `to`.
    static func taper(_ way: [CGPoint], _ w: CGFloat, part: Double = 1, from: CGFloat = 0, to: CGFloat = 0) -> Path {
        let p = ArtStroke.first(part, of: way), n = p.count
        guard n > 1 else { return Path() }
        let all = max(0.01, Brush.length(way))
        var far: CGFloat = 0, left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0..<n {
            if i > 0 { far += hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) }
            let t = min(1, far / all), a = p[max(0, i - 1)], b = p[min(n - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), nx = -(b.y - a.y) / d, ny = (b.x - a.x) / d
            let base = t < 0.5 ? from : to, h = w / 2 * (base + (1 - base) * pow(sin(.pi * t), 0.7)) * (0.82 + 0.3 * abs(nx * Ink.fall.x + ny * Ink.fall.y))
            left.append(CGPoint(x: p[i].x + nx * h, y: p[i].y + ny * h))
            right.append(CGPoint(x: p[i].x - nx * h, y: p[i].y - ny * h))
        }
        return Path { $0.addLines(left + right.reversed()); $0.closeSubpath() }
    }
    /// An arm, a leg, a tail, a branch: a way with a body around it. Where it begins it is open, so that it grows out of what it is joined to.
    private func limb(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        let p = Self.dense(way, 6), r = max(2.5, min(60, (s.size > 0 ? s.size : 34) * 0.3)), all = max(0.01, Brush.length(p)), n = p.count
        var far: CGFloat = 0, left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0..<n {
            if i > 0 { far += hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) }
            let a = p[max(0, i - 1)], b = p[min(n - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), h = r * (1.08 - 0.26 * far / all)
            left.append(CGPoint(x: p[i].x - (b.y - a.y) / d * h, y: p[i].y + (b.x - a.x) / d * h))
            right.append(CGPoint(x: p[i].x + (b.y - a.y) / d * h, y: p[i].y - (b.x - a.x) / d * h))
        }
        let a = p[max(0, n - 2)], e = p[n - 1], turn = atan2(e.y - a.y, e.x - a.x), cap = (1..<6).map { k in let v = turn + .pi / 2 - .pi * Double(k) / 6; return CGPoint(x: e.x + cos(v) * r * 0.82, y: e.y + sin(v) * r * 0.82) }
        body(s, left + cap + right.reversed(), .dots, &c, openEnd: true)
    }
    /// The air behind something fast.
    private func speed(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        let p = Self.dense(way, 9), wide = s.size > 0 ? min(180, s.size * 0.6) : 30, n = max(3, min(22, Int(wide / 4.5)))
        var out = Path()
        for i in 0..<n {
            let off = (CGFloat(i) + 0.5) / CGFloat(n) - 0.5 + (s.chance(i, 1) - 0.5) * 0.6 / CGFloat(n), from = Int(Double(p.count) * s.chance(i, 2) * 0.45), to = p.count - Int(Double(p.count) * s.chance(i, 3) * 0.22)
            guard to - from > 1 else { continue }
            let l = (from..<to).map { k -> CGPoint in
                let a = p[max(0, k - 1)], b = p[min(p.count - 1, k + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y))
                return CGPoint(x: p[k].x - (b.y - a.y) / d * off * wide, y: p[k].y + (b.x - a.x) / d * off * wide)
            }
            out.addPath(Self.taper(l, 1.4 + 1.9 * s.chance(i, 4), part: s.part(Double(i) / Double(n) * 0.4, Double(i) / Double(n) * 0.4 + 0.6), from: 0, to: 0.3))
        }
        c.fill(out, with: .color(s.tint.color))
    }
    private func arrow(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let way = Self.dense(ArtStroke.first(max(0.12, s.drawn), of: s.way), 5), long = Brush.length(way), w = min(s.size > 0 ? s.size * 0.6 : 11, max(4, Brush.length(s.way) * 0.16)), head = min(w * 2.1, long * 0.6)
        guard long > 3, let tip = way.last else { return }
        let shaft = ArtStroke.first(Double((long - head) / long), of: way), n = shaft.count
        guard n > 1 else { return }
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0..<n {
            let a = shaft[max(0, i - 1)], b = shaft[min(n - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), h = w / 2 * (0.62 + 0.38 * CGFloat(i) / CGFloat(n - 1))
            left.append(CGPoint(x: shaft[i].x - (b.y - a.y) / d * h, y: shaft[i].y + (b.x - a.x) / d * h))
            right.append(CGPoint(x: shaft[i].x + (b.y - a.y) / d * h, y: shaft[i].y - (b.x - a.x) / d * h))
        }
        let e = shaft[n - 1], d = max(0.001, hypot(tip.x - e.x, tip.y - e.y)), u = CGPoint(x: (tip.x - e.x) / d, y: (tip.y - e.y) / d), h = w * 1.15
        let shape = Path { $0.addLines(left + [CGPoint(x: e.x - u.y * h - u.x * 2, y: e.y + u.x * h - u.y * 2), tip, CGPoint(x: e.x + u.y * h - u.x * 2, y: e.y - u.x * h - u.y * 2)] + right.reversed()); $0.closeSubpath() }
        // A black one only points: a rim of paper keeps it readable on anything.
        if s.tint.light < 0.2 { c.stroke(shape, with: .color(Ink.paper.color), style: StrokeStyle(lineWidth: 4, lineJoin: .round)); return c.fill(shape, with: .color(Ink.black.color)) }
        c.fill(shape.offsetBy(dx: 2.4, dy: 2.6), with: .color(Ink.black.color))
        c.fill(shape, with: .color(s.tint.color))
        c.stroke(shape, with: .color(Ink.black.color), style: StrokeStyle(lineWidth: 1.9, lineJoin: .round))
    }

    // MARK: Force and light

    /// A starred burst behind a blow, a splash or a great surprise.
    private func impact(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let b = s.bounds, n = max(9, min(19, Int((b.width + b.height) / 26))), grown = 0.25 + 0.75 * sin(s.part(0, 0.8) * .pi / 2)
        func star(_ k: Double, _ inner: Double, _ seed: Int) -> Path {
            Path { p in
                p.addLines((0..<n * 2).map { i in
                    let a = (Double(i) + (s.chance(i, seed) - 0.5) * 0.5) / Double(n * 2) * 2 * .pi, r = k * grown * (i % 2 == 0 ? 0.78 + 0.22 * s.chance(i, seed + 1) : inner * (0.9 + 0.2 * s.chance(i, seed + 2)))
                    return CGPoint(x: b.midX + cos(a) * b.width / 2 * r, y: b.midY + sin(a) * b.height / 2 * r)
                })
                p.closeSubpath()
            }
        }
        let outer = star(1, 0.6, 1)
        c.fill(outer, with: .color(s.tint.color))
        c.fill(star(0.72, 0.6, 1), with: .color((s.paint.other == nil ? s.tint.lighter(0.6) : s.second).color))
        c.stroke(outer, with: .color(Ink.black.color), style: StrokeStyle(lineWidth: 2.6, lineJoin: .miter))
    }
    /// The heart of it is what the eye is led to: everything around it, to the edges of the page, runs there.
    private func rays(_ s: ArtStroke, isFocus: Bool, _ c: inout GraphicsContext) {
        let b = s.bounds, m = CGPoint(x: b.midX, y: b.midY), rx = max(6, b.width / 2), ry = max(6, b.height / 2), far: CGFloat = 760
        let n = isFocus ? 120 : 26
        if !isFocus { c.fill(Path(Self.page), with: .color(s.tint.color.opacity(s.part(0, 0.12)))) }
        var out = Path()
        for i in 0..<n {
            let grown = s.part(0.05 + 0.3 * s.chance(i, 1), 0.65 + 0.35 * s.chance(i, 1))
            guard grown > 0 else { continue }
            let a = (Double(i) + (s.chance(i, 2) - 0.5) * (isFocus ? 0.9 : 0.25)) / Double(n) * 2 * .pi, half = isFocus ? (0.10 + 0.42 * pow(s.chance(i, 3), 2)) * .pi / Double(n) : 0.5 * .pi / Double(n)
            let k = 1 + (isFocus ? 0.75 * s.chance(i, 4) : 0), p = CGPoint(x: m.x + cos(a) * rx * k, y: m.y + sin(a) * ry * k)
            // The focus lines are pulled in from the edge, the rays shoot out.
            let near = isFocus ? 1 - grown : 0, end = isFocus ? 1 : grown
            func at(_ t: Double, _ side: Double) -> CGPoint { let v = a + side * half; return CGPoint(x: p.x + cos(v) * far * t, y: p.y + sin(v) * far * t) }
            out.addLines(near > 0 ? [at(near, -1), at(end, -1), at(end, 1), at(near, 1)] : [p, at(end, -1), at(end, 1)])
            out.closeSubpath()
        }
        var inside = c
        inside.clip(to: Path(Self.page))
        inside.fill(out, with: .color((isFocus ? s.tint : s.paint.other == nil ? s.tint.lighter(0.35) : s.second).color))
    }
    /// Light in the air: dots that grow smaller away from it, and nothing between them.
    private func glow(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let b = s.bounds, p = Plate.of(s.way, .glow, chance: s.chance)
        guard b.width > 2, b.height > 2 else { return }
        var c = c
        c.translateBy(x: p.origin.x, y: p.origin.y)
        let r = p.box, k = s.part(0, 0.9)
        if s.drawn < 1 { c.clip(to: Path(ellipseIn: CGRect(x: r.midX - r.width / 2 * k, y: r.midY - r.height / 2 * k, width: r.width * k, height: r.height * k))) }
        p.printDots(s.tint.color, &c)
    }

    // MARK: Many small things

    private func strew(_ s: ArtStroke, _ many: Repeat, _ c: inout GraphicsContext) {
        let pieces = s.pieces, n = Double(pieces.count), tint = s.tint, size = CGFloat(many.size) * ArtStroke.wide
        var fill = Path(), ink = Path()
        for (i, piece) in pieces.enumerated() {
            let part = min(1, max(0, s.drawn * (n + 2) - Double(i)))
            guard part > 0, let first = piece.first?.points.first else { continue }
            let vary = 0.7 + 0.6 * s.chance(i, 1)
            switch many.what {
            case .star:
                let l = piece[0].points, m = CGPoint(x: (l[0].x + l[l.count - 1].x) / 2, y: (l[0].y + l[l.count - 1].y) / 2), r = max(2, size * 0.5) * vary * part
                fill.addLines((0..<8).map { let a = Double($0) / 8 * 2 * .pi, q = $0 % 2 == 0 ? r * ($0 % 4 == 0 ? 0.8 : 1.15) : r * 0.26; return CGPoint(x: m.x + sin(a) * q, y: m.y - cos(a) * q) })
                fill.closeSubpath()
            case .dot:
                let r = max(1.2, min(9, size * 0.22)) * vary * part
                fill.addEllipse(in: CGRect(x: first.x - r, y: first.y - r, width: r * 2, height: r * 1.8))
            case .tree:
                guard piece.count > 1 else { continue }
                let crown = piece[1].points, top = crown.map(\.y).min() ?? 0, low = piece[0].points[0].y, x = first.x, w = (low - top) * 0.36
                guard part > 0.4 else { continue }
                fill.addLines([CGPoint(x: x, y: top), CGPoint(x: x + w * 0.62, y: top + (low - top) * 0.45), CGPoint(x: x + w * 0.38, y: top + (low - top) * 0.45), CGPoint(x: x + w, y: low), CGPoint(x: x - w, y: low), CGPoint(x: x - w * 0.38, y: top + (low - top) * 0.45), CGPoint(x: x - w * 0.62, y: top + (low - top) * 0.45)])
                fill.closeSubpath()
                ink.addLines([CGPoint(x: x, y: top), CGPoint(x: x + w * 0.62, y: top + (low - top) * 0.45), CGPoint(x: x + w * 0.38, y: top + (low - top) * 0.45), CGPoint(x: x + w, y: low), CGPoint(x: x + w * 0.2, y: low)])
                ink.closeSubpath()
            case .box:
                for l in piece where l.closed { fill.addLines(l.points); fill.closeSubpath(); ink.addPath(ArtStroke.path(l.points, closed: true).strokedPath(StrokeStyle(lineWidth: 1.5, lineJoin: .miter))) }
            default:
                // Rain and grass are single flicks of the brush.
                for l in piece { fill.addPath(Self.taper(Self.dense(l.smooth ? Brush.curve(l.points, closed: false) : l.points, max(0.8, size / 12)), max(1.5, min(4, size * 0.12)) * vary, part: part, from: 0.2, to: 0)) }
            }
        }
        if [.star, .dot].contains(many.what), size > 14 { c.stroke(fill, with: .color(Ink.black.color), lineWidth: 1.8) }
        c.fill(fill, with: .color(tint.color))
        c.fill(ink, with: .color(Ink.black.color))
    }

    // MARK: Lettering

    private func letter(_ s: ArtStroke, _ manner: Manner, _ c: inout GraphicsContext) {
        let f = s.frame ?? s.bounds, fill = s.tint, ink = fill.light > 0.42 ? Ink.black : Ink.paper, pop = 0.55 + 0.45 * sin(s.part(0, 0.5) * .pi / 2), text = s.item.text.uppercased()
        if manner == .sound { return sound(s, f, text, &c) }
        let set = Lettered.of(text, f.size, isRound: manner != .caption, most: manner == .shout ? 25 : 17)
        // Never too small to read: then the bubble is larger than its box.
        let r = CGRect(x: f.midX - set.room.width / 2, y: f.midY - set.room.height / 2, width: set.room.width, height: set.room.height)
        var shape: Path
        switch manner {
        case .caption: shape = Path { $0.addLines([CGPoint(x: r.minX, y: r.minY + 0.6), CGPoint(x: r.maxX + 0.4, y: r.minY), CGPoint(x: r.maxX, y: r.maxY + 0.3), CGPoint(x: r.minX - 0.4, y: r.maxY)]); $0.closeSubpath() }
        case .shout:
            let n = max(9, min(17, Int((r.width + r.height) / 17)))
            shape = Path { p in
                p.addLines((0..<n * 2).map { i in
                    let a = (Double(i) + (s.chance(i, 1) - 0.5) * 0.45) / Double(n * 2) * 2 * .pi, e = Self.squircle(a, 3), k = i % 2 == 0 ? 1.15 + 0.13 * s.chance(i, 2) : 1.0, out = i % 2 == 0 ? 3.0 : 0
                    return CGPoint(x: r.midX + e.x * (r.width / 2 * k + out), y: r.midY + e.y * (r.height / 2 * k + out))
                })
                p.closeSubpath()
            }
        case .thought: shape = ArtStroke.path(Plate.edged((0..<40).map { let e = Self.squircle(Double($0) / 40 * 2 * .pi, 2.4); return CGPoint(x: r.midX + e.x * r.width / 2, y: r.midY + e.y * r.height / 2) }, .puff, max(7, min(13, r.height * 0.2)), s.chance), closed: true)
        default: shape = ArtStroke.path((0..<160).map { let e = Self.squircle(Double($0) / 160 * 2 * .pi, 2.5), k = 1 + 0.008 * sin(Double($0) * 0.19 + s.chance(1, 1) * 6); return CGPoint(x: r.midX + e.x * r.width / 2 * k, y: r.midY + e.y * r.height / 2 * k) }, closed: true)
        }
        if manner == .bubble || manner == .shout { Self.bubbles.append((shape, f.union(r))); if Self.bubbles.count > 200 { Self.bubbles.removeFirst(100) } }
        if pop < 1 { shape = shape.applying(CGAffineTransform(translationX: r.midX, y: r.midY).scaledBy(x: pop, y: pop).translatedBy(x: -r.midX, y: -r.midY)) }
        if manner == .caption { c.fill(shape.offsetBy(dx: 2.4, dy: 2.6), with: .color(Ink.black.color)) }
        c.fill(shape, with: .color(fill.color))
        c.stroke(shape, with: .color(Ink.black.color), style: StrokeStyle(lineWidth: manner == .shout ? 2.7 : 1.9, lineJoin: manner == .shout ? .miter : .round))
        let shown = Int((s.part(0.45, 1) * Double(set.glyphs.count)).rounded(.up))
        var out = Path()
        for g in set.glyphs.prefix(shown) { out.addPath(g, transform: CGAffineTransform(translationX: f.midX, y: f.midY)) }
        c.fill(out, with: .color(ink.color))
    }
    /// A round box: between an oval and a box, as a bubble is, so that the words have room in its corners.
    private static func squircle(_ a: Double, _ n: Double) -> CGPoint { let x = cos(a), y = sin(a); return CGPoint(x: x.sign == .minus ? -pow(-x, 2 / n) : pow(x, 2 / n), y: y.sign == .minus ? -pow(-y, 2 / n) : pow(y, 2 / n)) }

    /// A noise as large as it is loud: every letter stands otherwise, with a block of ink behind it.
    private func sound(_ s: ArtStroke, _ f: CGRect, _ text: String, _ c: inout GraphicsContext) {
        let set = Lettered.loud(text, f.size, s.chance), n = Double(max(1, set.glyphs.count))
        var all = Path()
        for (i, g) in set.glyphs.enumerated() {
            // They jump out one after the other.
            let t = s.part(Double(i) / n * 0.7, Double(i) / n * 0.7 + 0.3)
            guard t > 0 else { break }
            let b = g.boundingRect, k = t < 0.7 ? t / 0.7 * 1.25 : 1.25 - (t - 0.7) / 0.3 * 0.25
            all.addPath(g, transform: CGAffineTransform(translationX: f.midX + b.midX, y: f.midY + b.midY).scaledBy(x: k, y: k).translatedBy(x: -b.midX, y: -b.midY))
        }
        guard !all.isEmpty else { return }
        let deep = max(2.4, f.height * 0.07), round = StrokeStyle(lineWidth: max(4, f.height * 0.12), lineJoin: .round)
        for k in 0...4 { let o = deep * CGFloat(k) / 4; c.stroke(all.offsetBy(dx: o, dy: o * 1.1), with: .color(Ink.black.color), style: round) }
        c.stroke(all, with: .color(Ink.paper.color), style: StrokeStyle(lineWidth: round.lineWidth * 0.36, lineJoin: .round))
        c.fill(all, with: .color(s.tint.color))
        var inside = c
        inside.clip(to: all)
        for row in Self.screen(f.insetBy(dx: -14, dy: -14)) { p in max(0, (p.y - f.minY) / f.height - 0.28) * 0.85 } { inside.fill(Path(row), with: .color(Self.shadow(s.tint).color)) }
    }
    /// The bubbles lettered last, as their tails have to know where their edge runs. A tail is always painted after its own.
    private static var bubbles: [(shape: Path, box: CGRect)] = []
    /// From a bubble towards the mouth it comes from: open where it joins, with a line on both sides that thins out.
    private func tail(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        // The far end, also of a way that was closed by mistake.
        guard let from = way.first, let end = s.isFilled ? way.max(by: { hypot($0.x - from.x, $0.y - from.y) < hypot($1.x - from.x, $1.y - from.y) }) : way.last, hypot(end.x - from.x, end.y - from.y) > 3 else { return }
        let own = Self.bubbles.last { $0.box.insetBy(dx: -14, dy: -14).contains(from) }?.shape
        var a = from
        if let own {
            // Just inside, wherever it was begun: straight from the middle to the mouth it would often run along the edge, so half of the way is left to the AI.
            let b = own.boundingRect, m = CGPoint(x: b.midX, y: b.midY)
            a = CGPoint(x: min(b.maxX - b.width * 0.22, max(b.minX + b.width * 0.22, from.x)), y: end.y > b.maxY ? b.maxY : end.y < b.minY ? b.minY : from.y)
            var tries = 0
            while !own.contains(a), tries < 40 { a = CGPoint(x: a.x + (m.x - a.x) * 0.06, y: a.y + (m.y - a.y) * 0.06); tries += 1 }
        }
        // It only points at the mouth: a tail that gets there lies across the face.
        let all = max(0.01, hypot(end.x - a.x, end.y - a.y)), long = min(all * 0.72, 95) * max(0.05, s.drawn), u = CGPoint(x: (end.x - a.x) / all, y: (end.y - a.y) / all), tip = CGPoint(x: a.x + u.x * long, y: a.y + u.y * long)
        let w = min(max(8, (s.size > 0 ? s.size : 32) * 0.6), max(8, all * 0.6)) / (own == nil ? 2 : 1.5), side = CGPoint(x: -u.y, y: u.x), bow = min(6, long * 0.12) * (u.x > 0 ? 1 : -1)
        // It is rooted deep enough for both of its sides to come out of the bubble, also when it leaves at a slant.
        let root = own == nil ? CGPoint(x: a.x - u.x * 4, y: a.y - u.y * 4) : CGPoint(x: a.x + (own!.boundingRect.midX - a.x) * 0.55, y: a.y + (own!.boundingRect.midY - a.y) * 0.8)
        func wedge(_ w: CGFloat, _ tip: CGPoint) -> Path {
            func bend(_ k: CGFloat) -> CGPoint { CGPoint(x: a.x + u.x * long * 0.5 + side.x * (w * k * 1.1 + bow), y: a.y + u.y * long * 0.5 + side.y * (w * k * 1.1 + bow)) }
            return Path {
                $0.move(to: CGPoint(x: root.x + side.x * w, y: root.y + side.y * w))
                $0.addQuadCurve(to: tip, control: bend(0.45))
                $0.addQuadCurve(to: CGPoint(x: root.x - side.x * w, y: root.y - side.y * w), control: bend(-0.45))
                $0.closeSubpath()
            }
        }
        var ink = c, fill = c
        if let own {
            func outside(_ p: Path) -> Path { var all = Path(own.boundingRect.insetBy(dx: -400, dy: -400)); all.addPath(p); return all }
            ink.clip(to: outside(own), style: FillStyle(eoFill: true))
            // Its colour goes over the line of the bubble, not over the words.
            let b = own.boundingRect
            fill.clip(to: outside(own.applying(CGAffineTransform(translationX: b.midX, y: b.midY).scaledBy(x: 1 - 9 / max(18, b.width), y: 1 - 9 / max(18, b.height)).translatedBy(x: -b.midX, y: -b.midY))), style: FillStyle(eoFill: true))
        }
        // A rim of paper keeps it apart from black hair.
        ink.stroke(wedge(w + 1.2, CGPoint(x: tip.x + u.x * 3, y: tip.y + u.y * 3)), with: .color(Ink.paper.color), lineWidth: 1.6)
        ink.fill(wedge(w + 1.2, CGPoint(x: tip.x + u.x * 3, y: tip.y + u.y * 3)), with: .color(Ink.black.color))
        fill.fill(wedge(w - 0.7, CGPoint(x: tip.x - u.x * 5, y: tip.y - u.y * 5)), with: .color(s.tint.light < 0.2 ? Ink.paper.color : s.tint.color))
    }
    /// What is only thought: small clouds to the head it is in.
    private func trail(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        for i in 0..<3 where s.drawn > Double(i) / 3 {
            guard let p = ArtStroke.first(0.16 + 0.38 * Double(i), of: way).last else { continue }
            let r = (7.5 - 2.3 * CGFloat(i)) * s.part(Double(i) / 3, Double(i + 1) / 3), b = CGRect(x: p.x - r * 1.25, y: p.y - r, width: r * 2.5, height: r * 2)
            c.fill(Path(ellipseIn: b), with: .color(s.tint.light < 0.2 ? Ink.paper.color : s.tint.color))
            c.stroke(Path(ellipseIn: b), with: .color(Ink.black.color), lineWidth: 1.8)
        }
    }

    // MARK: Tools

    static func chance(_ i: Int, _ k: Int) -> Double { let x = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453; return x - x.rounded(.down) }
    /// The same way with points close enough together for a line of changing thickness; its corners stay.
    static func dense(_ way: [CGPoint], _ step: CGFloat, closed: Bool = false) -> [CGPoint] {
        guard let last = way.last else { return [] }
        var out: [CGPoint] = []
        for (a, b) in zip(way, closed ? Array(way.dropFirst()) + [way[0]] : Array(way.dropFirst())) {
            let d = hypot(b.x - a.x, b.y - a.y), n = max(1, Int(d / step))
            guard d > 0.01 else { continue }
            for k in 0..<n { let t = CGFloat(k) / CGFloat(n); out.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)) }
        }
        return closed ? out : out + [last]
    }
    /// The screen: dots on a grid turned by 45 degrees that lies still under the whole page, each as large as its place is dark, from 0 to 1.
    static func screen(_ r: CGRect, shift: CGPoint = .zero, tone: (CGPoint) -> Double) -> [CGPath] {
        let g = Ink.pitch, half = g / 2.squareRoot()
        // Row by row: ten thousand dots in one path take many times as long to fill.
        var out: [CGPath] = []
        var row = Int(((r.minY + shift.y) / half).rounded(.down))
        while CGFloat(row) * half - shift.y < r.maxY {
            let y = CGFloat(row) * half - shift.y, start = row % 2 == 0 ? 0 : half
            var x = ((r.minX + shift.x - start) / (half * 2)).rounded(.down) * half * 2 + start - shift.x
            let line = CGMutablePath()
            while x < r.maxX {
                let t = tone(CGPoint(x: x, y: y))
                if t > 0.012 { let d = g * (min(1, t) / .pi).squareRoot() * (t > 0.7 ? 1 + (t - 0.7) * 0.55 : 1); line.addEllipse(in: CGRect(x: x - d, y: y - d, width: d * 2, height: d * 2)) }
                x += half * 2
            }
            if !line.isEmpty { out.append(line) }
            row += 1
        }
        return out
    }
}

/// All that has to be worked out once for a shape: it lies at the origin, so that it serves wherever the shape is.
private final class Plate {
    let origin: CGPoint, box: CGRect, body: Path, manner: ComicArt.Manner
    /// The screen as a mask, cut to the shape: thousands of dots are one picture, as they are painted again for every frame.
    let dots: Image?
    private(set) var feathers = Path(), lights = Path(), marks = Path()
    private let edge: [CGPoint], normals: [CGPoint], widths: [CGFloat], cost: Int
    /// How many pieces of the edge lead from the last point back to the first.
    private let closing: Int
    private static var known: [Int: Plate] = [:], order: [Int] = [], total = 0

    static func of(_ way: [CGPoint], _ manner: ComicArt.Manner, chance: (Int, Int) -> Double) -> Plate {
        let x = way.map(\.x).min() ?? 0, y = way.map(\.y).min() ?? 0, half = ComicArt.Ink.pitch * 2.squareRoot()
        // Where the grid of the dots lies under it is part of what it looks like.
        func rest(_ v: CGFloat) -> CGFloat { v - (v / half).rounded(.down) * half }
        let origin = CGPoint(x: x, y: y), shift = CGPoint(x: rest(x), y: rest(y))
        var h = Hasher()
        h.combine(manner)
        h.combine(Int(shift.x * 8)); h.combine(Int(shift.y * 8))
        for p in way { h.combine(Int(((p.x - x) * 16).rounded())); h.combine(Int(((p.y - y) * 16).rounded())) }
        let key = h.finalize()
        if let old = known[key] { return old.origin == origin ? old : Plate(old, at: origin) }
        let new = Plate(way.map { CGPoint(x: $0.x - x, y: $0.y - y) }, manner, origin: origin, shift: shift, chance)
        known[key] = new
        order.append(key)
        total += new.cost
        // Some twenty full pages of dots.
        while total > 60_000_000 || order.count > 900, order.count > 1 { total -= known.removeValue(forKey: order.removeFirst())?.cost ?? 0 }
        return new
    }
    private init(_ o: Plate, at p: CGPoint) { (origin, box, body, manner, dots, feathers, lights, marks, edge, normals, widths, closing, cost) = (p, o.box, o.body, o.manner, o.dots, o.feathers, o.lights, o.marks, o.edge, o.normals, o.widths, o.closing, 0) }

    private init(_ way: [CGPoint], _ manner: ComicArt.Manner, origin: CGPoint, shift: CGPoint, _ chance: (Int, Int) -> Double) {
        let fall = ComicArt.Ink.fall
        let b0 = way.reduce(CGRect(origin: way[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }, small = min(b0.width, b0.height)
        let shape: [CGPoint] = switch manner {
        case .puff: Self.edged(way, .puff, max(7, min(34, small * 0.3)), chance)
        case .leaves: Self.edged(way, .leaves, max(6, min(17, small * 0.12)), chance)
        case .fur: Self.edged(way, .fur, max(5, min(15, small * 0.14)), chance)
        default: way
        }
        (self.origin, self.manner) = (origin, manner)
        body = ArtStroke.path(shape, closed: true)
        let b = shape.reduce(b0) { $0.union(CGRect(origin: $1, size: .zero)) }
        box = b
        // The contour: thin towards the light, heavy away from it and under a thing.
        let e = ComicArt.dense(shape, 5, closed: true), n = e.count
        let area = e.indices.reduce(0.0) { let p = e[$1], q = e[($1 + 1) % n]; return $0 + p.x * q.y - q.x * p.y }, turn: CGFloat = area > 0 ? 1 : -1
        let base = manner == .far ? 1.1 : min(3.5, 1.0 + (b.width * b.width + b.height * b.height).squareRoot() * 0.0105)
        var normals: [CGPoint] = [], widths: [CGFloat] = []
        for i in 0..<n {
            let a = e[(i + n - 1) % n], p = e[i], q = e[(i + 1) % n]
            func out(_ a: CGPoint, _ b: CGPoint) -> CGPoint { let d = max(0.001, hypot(b.x - a.x, b.y - a.y)); return CGPoint(x: (b.y - a.y) / d * turn, y: -(b.x - a.x) / d * turn) }
            let u = out(a, p), v = out(p, q), m = CGPoint(x: u.x + v.x, y: u.y + v.y), l = max(0.001, hypot(m.x, m.y)), k = min(1.7, 2 / l)
            normals.append(CGPoint(x: m.x / l * k, y: m.y / l * k))
            let dark = (m.x * fall.x + m.y * fall.y) / l
            widths.append(manner == .far ? base : base * (0.5 + 0.95 * max(0, dark) + 0.16 * sin(CGFloat(i) * 0.21 + b.width)))
        }
        closing = max(1, Int(hypot(shape[0].x - shape[shape.count - 1].x, shape[0].y - shape[shape.count - 1].y) / 5))
        // Without a jump where it turns a corner.
        (self.edge, self.normals) = (e, normals)
        self.widths = widths.indices.map { i in (widths[(i + n - 1) % n] + widths[i] * 2 + widths[(i + 1) % n]) / 4 }

        /// How far it is from here in this direction until the shape ends; nil outside of it.
        func room(_ p: CGPoint, _ d: CGPoint, inside: Bool = false) -> CGFloat? {
            var least = CGFloat.infinity, isIn = false, j = shape.count - 1
            for i in shape.indices {
                let a = shape[j], c = shape[i], sa = (a.x - p.x) * d.y - (a.y - p.y) * d.x, sc = (c.x - p.x) * d.y - (c.y - p.y) * d.x
                j = i
                guard (sa > 0) != (sc > 0) else { continue }
                let t = sa / (sa - sc), far = (a.x + (c.x - a.x) * t - p.x) * d.x + (a.y + (c.y - a.y) * t - p.y) * d.y
                if far > 0.01 { isIn.toggle(); least = min(least, far) }
            }
            return isIn || inside && least < .infinity ? least : nil
        }
        let deep = max(7, min(74, small * 0.46)), screen: [CGPath]? = switch manner {
        case .dots, .fur, .leaves, .puff, .ink: ComicArt.screen(b, shift: shift) { p in room(p, fall).map { max(0, 1 - $0 / deep) * (manner == .ink ? 0.55 : 0.74) } ?? 0 }
        case .fade: ComicArt.screen(b, shift: shift) { p in let t = (p.y - b.minY) / max(1, b.height); return t > 0.05 ? min(1.15, (t - 0.05) * 1.2) : 0 }
        case .far: ComicArt.screen(b, shift: shift) { p in max(0, 0.5 - (b.maxY - p.y) / max(1, b.height) * 0.8) }
        case .water: ComicArt.screen(b, shift: shift) { p in max(0, (p.y - b.minY) / max(1, b.height) - 0.35) * 0.95 }
        case .glow: ComicArt.screen(b, shift: shift) { p in let x = (p.x - b.midX) / max(1, b.width / 2), y = (p.y - b.midY) / max(1, b.height / 2), r = (x * x + y * y).squareRoot(); return r < 1 ? min(1.1, (1 - r) * 1.15) : 0 }
        default: nil
        }
        let outline = ArtStroke.path(shape, closed: true), mask = screen.flatMap { Self.mask($0, in: manner == .glow ? nil : outline, b) }
        dots = mask.map { Image(decorative: $0, scale: 1).renderingMode(.template) }
        if small > 36, manner == .ink || manner == .black { feathers = Self.feathers(e, normals, deep: deep, isLight: manner == .black, chance) { room($0, $1, inside: true) } }
        if manner == .water { (marks, lights) = Self.ripples(b, chance) { p in room(p, CGPoint(x: 1, y: 0)) != nil }; feathers = marks; marks = Path() }
        if manner == .leaves || manner == .puff || manner == .fur { marks = Self.marks(b, manner, small, chance) { p in room(p, fall) } }
        cost = 4_000 + (mask.map { $0.bytesPerRow * $0.height } ?? 0)
    }
    /// So sharp that no edge of a dot is seen to be soft on a large screen; a whole page takes 3 MB.
    private static func mask(_ dots: [CGPath], in body: Path?, _ b: CGRect) -> CGImage? {
        let k: CGFloat = b.width * b.height > 60_000 ? 3.2 : 4.5, w = Int((b.width * k).rounded(.up)), h = Int((b.height * k).rounded(.up))
        guard w > 0, h > 0, let whole = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue), let bytes = whole.data else { return nil }
        // A sky has ten thousand dots: strips of it are filled side by side.
        let strips = h > 400 ? 8 : 1, high = (h + strips - 1) / strips
        nonisolated(unsafe) let to = bytes, paths = dots, clip = body?.cgPath
        DispatchQueue.concurrentPerform(iterations: strips) { @Sendable n in
            let top = n * high, rows = min(high, h - top)
            guard rows > 0, let c = CGContext(data: to + top * w, width: w, height: rows, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return }
            c.translateBy(x: 0, y: CGFloat(rows + top)); c.scaleBy(x: k, y: -k); c.translateBy(x: -b.minX, y: -b.minY)
            if let clip { c.addPath(clip); c.clip() }
            c.setFillColor(gray: 0, alpha: 1)
            let from = b.minY + CGFloat(top) / k, until = b.minY + CGFloat(top + rows) / k
            for row in paths where row.boundingBoxOfPath.maxY >= from && row.boundingBoxOfPath.minY <= until { c.addPath(row); c.fillPath() }
        }
        return whole.makeImage()
    }
    func printDots(_ tint: Color, _ c: inout GraphicsContext) {
        guard let dots else { return }
        var image = c.resolve(dots)
        image.shading = .color(tint)
        c.draw(image, in: box)
    }

    /// The ink as far as it has run. With an open end the first and last bit of the way stay without a line.
    func contour(_ part: Double, openEnd: Bool) -> Path {
        let n = edge.count, last = Int((Double(n) * part).rounded(.up)), from = 0, to = openEnd ? min(last, n - closing) : last
        return Path { out in
            guard to > from else { return }
            for i in from..<to {
                let j = (i + 1) % n, a = edge[i], b = edge[j], u = normals[i], v = normals[j], p = widths[i], q = widths[j]
                // More of it lies outside, so that small things keep their colour.
                out.addLines([CGPoint(x: a.x + u.x * p * 0.6, y: a.y + u.y * p * 0.6), CGPoint(x: b.x + v.x * q * 0.6, y: b.y + v.y * q * 0.6), CGPoint(x: b.x - v.x * q * 0.4, y: b.y - v.y * q * 0.4), CGPoint(x: a.x - u.x * p * 0.4, y: a.y - u.y * p * 0.4)])
                out.closeSubpath()
            }
        }
    }

    /// Tapered strokes from the dark edge into the body, close enough together to be black where they begin. On something black they are its light, and come from the other side.
    private static func feathers(_ e: [CGPoint], _ normals: [CGPoint], deep: CGFloat, isLight: Bool, _ chance: (Int, Int) -> Double, room: (CGPoint, CGPoint) -> CGFloat?) -> Path {
        let fall = ComicArt.Ink.fall, n = e.count, step: CGFloat = isLight ? 4.4 : 3.1
        var out = Path(), left: CGFloat = 0, k = 0, rim: [[CGPoint]] = [], run: [CGPoint] = []
        for i in 0..<n {
            let p = e[i], q = e[(i + 1) % n], l = max(0.001, hypot(normals[i].x, normals[i].y)), u = CGPoint(x: normals[i].x / l, y: normals[i].y / l), dark = (u.x * fall.x + u.y * fall.y) * (isLight ? -1 : 1)
            let d = hypot(q.x - p.x, q.y - p.y)
            left -= d
            if dark < (isLight ? 0.5 : 0.22) { if run.count > 2 { rim.append(run) }; run = []; continue }
            run.append(p)
            guard left <= 0 else { continue }
            left += step
            k += 1
            // Inwards, leaning a little along the form, all the same way.
            let into = CGPoint(x: -u.x * 0.94 - u.y * 0.34, y: -u.y * 0.94 + u.x * 0.34), start = CGPoint(x: p.x - u.x * 0.6, y: p.y - u.y * 0.6)
            // The light on hair comes in locks, with black between them.
            if isLight, sin(Double(k) * 0.55 + chance(3, 22) * 6) < -0.25 { continue }
            guard let far = room(start, into) else { continue }
            let long = min(deep * (0.35 + 0.5 * dark) * (0.6 + 0.7 * chance(k, 21)), far * 0.5), w = min(step * (isLight ? 0.34 : 0.62), long * 0.3)
            guard long > 2.5 else { continue }
            let a = isLight ? CGPoint(x: start.x + into.x * long * 0.35, y: start.y + into.y * long * 0.35) : p, t = CGPoint(x: p.x + into.x * long, y: p.y + into.y * long), side = CGPoint(x: -into.y * w, y: into.x * w), mid = CGPoint(x: (a.x + t.x) / 2 + into.y * long * 0.07, y: (a.y + t.y) / 2 - into.x * long * 0.07)
            out.move(to: CGPoint(x: a.x + side.x, y: a.y + side.y))
            out.addQuadCurve(to: t, control: CGPoint(x: mid.x + side.x * 0.6, y: mid.y + side.y * 0.6))
            out.addQuadCurve(to: CGPoint(x: a.x - side.x, y: a.y - side.y), control: CGPoint(x: mid.x - side.x * 0.6, y: mid.y - side.y * 0.6))
            out.closeSubpath()
        }
        if run.count > 2 { rim.append(run) }
        // The black they grow out of.
        if !isLight { for r in rim { out.addPath(ComicArt.taper(r, min(9, deep * 0.24))) } }
        return out
    }
    /// Water lies still or runs: flat strokes, longer and further apart the nearer it is.
    private static func ripples(_ b: CGRect, _ chance: (Int, Int) -> Double, holds: (CGPoint) -> Bool) -> (Path, Path) {
        var dark = Path(), light = Path(), y = b.minY + 4, n = 0
        while y < b.maxY - 2, n < 40 {
            let near = (y - b.minY) / max(1, b.height), count = max(1, Int(b.width / (46 + 70 * near)))
            for i in 0..<count {
                let k = n * 31 + i, x = b.minX + (CGFloat(i) + chance(k, 5)) / CGFloat(count) * b.width, l = (9 + 34 * near) * (0.5 + chance(k, 6)), isLight = chance(k, 7) < 0.45
                guard chance(k, 8) < 0.72, holds(CGPoint(x: x - l / 2, y: y)), holds(CGPoint(x: x + l / 2, y: y)) else { continue }
                let bow = (0.8 + 2.4 * near) * (chance(k, 9) < 0.5 ? 1 : -1), way = (0...12).map { t in let v = CGFloat(t) / 12; return CGPoint(x: x + (v - 0.5) * l, y: y + sin(v * 2 * .pi) * bow) }
                if isLight { light.addPath(ComicArt.taper(way, 1.6 + 1.7 * near)) } else { dark.addPath(ComicArt.taper(way, 1.1 + 1.5 * near)) }
            }
            y += 5 + 10 * near
            n += 1
        }
        return (dark, light)
    }
    /// The few strokes inside that say what it is made of: arcs of further puffs, clusters of leaves, tufts of fur.
    private static func marks(_ b: CGRect, _ manner: ComicArt.Manner, _ small: CGFloat, _ chance: (Int, Int) -> Double, room: (CGPoint) -> CGFloat?) -> Path {
        var out = Path()
        let size: CGFloat = switch manner { case .puff: max(7, min(30, small * 0.24)); case .leaves: max(5, min(11, small * 0.085)); default: max(4, min(9, small * 0.09)) }
        let isLeaf = manner == .leaves, across = max(1, Int(b.width / (size * (manner == .puff ? 2.6 : isLeaf ? 1.5 : 2.4)))), down = max(1, Int(b.height / (size * (isLeaf ? 1.4 : 2.2))))
        guard small > 16 else { return out }
        for y in 0..<down { for x in 0..<across {
            let k = y * 41 + x, p = CGPoint(x: b.minX + (CGFloat(x) + 0.2 + 0.6 * chance(k, 31)) / CGFloat(across) * b.width, y: b.minY + (CGFloat(y) + 0.2 + 0.6 * chance(k, 32)) / CGFloat(down) * b.height)
            // Leaves lie so close towards the shadow that it is black there.
            guard let far = room(p), far > size * (isLeaf ? 0.35 : 0.9), chance(k, 33) < (manner == .puff ? 0.42 : manner == .fur ? 0.3 : far < small * 0.16 ? 0.95 : far < small * 0.34 ? 0.5 : 0.12) else { continue }
            switch manner {
            case .puff:
                // The lower right of a ball of smoke.
                let r = size * (0.7 + 0.5 * chance(k, 34))
                out.addPath(ComicArt.taper((0...8).map { let a = -0.35 + Double($0) / 8 * 2.1; return CGPoint(x: p.x - r * 0.4 + cos(a) * r, y: p.y - r * 0.4 + sin(a) * r) }, 1.9))
            case .leaves:
                for j in 0..<3 {
                    let a = 1.6 * chance(k, 37) - 0.6 + Double(j) * 0.95 + chance(k + j, 35) * 0.5, l = size * (0.8 + 0.4 * chance(k + j, 36)), q = CGPoint(x: p.x + cos(a) * l, y: p.y + sin(a) * l), s = CGPoint(x: -sin(a) * l * 0.36, y: cos(a) * l * 0.36), m = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
                    out.move(to: p)
                    out.addQuadCurve(to: q, control: CGPoint(x: m.x + s.x, y: m.y + s.y))
                    out.addQuadCurve(to: p, control: CGPoint(x: m.x - s.x, y: m.y - s.y))
                    out.closeSubpath()
                }
            default:
                for j in 0..<2 { let o = CGFloat(j) * size * 0.45; out.addPath(ComicArt.taper([CGPoint(x: p.x + o, y: p.y - size * 0.2), CGPoint(x: p.x + o + size * 0.18, y: p.y + size * 0.3), CGPoint(x: p.x + o + size * 0.55, y: p.y + size * 0.75)], 1.4)) }
            }
        } }
        return out
    }
    enum Edge { case puff, leaves, fur }
    /// The same outline out of round puffs, pointed leaves or tufts of hair, each about this long.
    static func edged(_ way: [CGPoint], _ edge: Edge, _ size: CGFloat, _ chance: (Int, Int) -> Double) -> [CGPoint] {
        let p = ArtStroke.even(way, step: max(2, size * 0.25), closed: true), n = p.count
        guard n > 8 else { return way }
        let area = p.indices.reduce(0.0) { let a = p[$1], b = p[($1 + 1) % n]; return $0 + a.x * b.y - b.x * a.y }, turn: CGFloat = area > 0 ? 1 : -1
        // Pieces of uneven length along the way.
        var cuts = [0], k = 0
        while let last = cuts.last, last < n - 3 { k += 1; cuts.append(min(n, last + max(3, Int((4 * (0.65 + 0.8 * chance(k, 41))).rounded() * (edge == .puff ? 1.5 : 1))))) }
        if cuts.last != n { cuts.append(n) }
        var out: [CGPoint] = []
        for (j, pair) in zip(cuts, cuts.dropFirst()).enumerated() {
            let a = p[pair.0 % n], b = p[pair.1 % n], d = hypot(b.x - a.x, b.y - a.y)
            guard d > 0.5 else { continue }
            let u = CGPoint(x: (b.x - a.x) / d, y: (b.y - a.y) / d), o = CGPoint(x: u.y * turn, y: -u.x * turn), mid = p[(pair.0 + pair.1) / 2 % n], swell = (mid.x - (a.x + b.x) / 2) * o.x + (mid.y - (a.y + b.y) / 2) * o.y
            func at(_ t: CGFloat, _ h: CGFloat) -> CGPoint { CGPoint(x: a.x + u.x * d * t + o.x * (h + swell * sin(.pi * min(1, max(0, t)))), y: a.y + u.y * d * t + o.y * (h + swell * sin(.pi * min(1, max(0, t))))) }
            switch edge {
            case .puff: out += (0..<11).map { let v = Double($0) / 11 * .pi; return at(0.5 - cos(v) * 0.54, sin(v) * d * (0.34 + 0.12 * chance(j, 42))) }
            case .leaves: let h = d * (0.34 + 0.3 * chance(j, 43)), x = 0.35 + 0.4 * chance(j, 44); out += [at(0, 0), at(x * 0.45, h * 0.66), at(x, h), at(0.5 + x * 0.5, h * 0.42)]
            case .fur: let h = d * (0.2 + 0.16 * chance(j, 45)); out += [at(0, 0), at(0.4, h * 0.42), at(0.98, h), at(0.94, h * 0.25)]
            }
        }
        return out
    }
}

/// Words set for a bubble, as outlines of letters around the middle of its box.
private final class Lettered {
    let glyphs: [Path], room: CGSize
    private static var known: [String: Lettered] = [:]
    private init(_ glyphs: [Path], _ room: CGSize) { (self.glyphs, self.room) = (glyphs, room) }
    private static func keep(_ key: String, _ make: () -> Lettered) -> Lettered {
        if let old = known[key] { return old }
        if known.count > 200 { known = [:] }
        let new = make()
        known[key] = new
        return new
    }
    /// The letters of one line from its left end on the baseline, and how wide it is. A script the font does not have is taken from another one.
    private static func set(_ text: String, _ font: CTFont) -> (glyphs: [Path], width: CGFloat) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        var out: [Path] = []
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run), own = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: n), places = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &places)
            for i in 0..<n { var t = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: places[i].x, ty: -places[i].y); if let p = CTFontCreatePathForGlyph(own, glyphs[i], &t) { out.append(Path(p)) } }
        }
        return (out, CTLineGetTypographicBounds(line, nil, nil, nil))
    }
    /// Words as they may be parted at the end of a line: at spaces, and between any two Chinese letters.
    private static func parts(_ text: String) -> [String] {
        text.split(separator: " ").flatMap { word -> [String] in
            guard word.unicodeScalars.contains(where: { $0.value > 0x2e80 }) else { return [String(word)] }
            return word.reduce(into: []) { if let last = $0.last, "，。！？、…」』）,.!?".contains($1) { $0[$0.count - 1] = last + String($1) } else { $0.append(String($1)) } }
        }
    }
    static func of(_ text: String, _ size: CGSize, isRound: Bool, most: CGFloat) -> Lettered {
        keep("\(isRound)\(most)\(Int(size.width * 4)) \(Int(size.height * 4)) \(text)") {
            let words = parts(text), isHan = text.unicodeScalars.contains { $0.value > 0x2e80 }, gap = isHan ? "" : " "
            var room = size
            // First in its own box; when the letters would be too small, in one that is larger.
            for grown in 0..<12 {
                var pt = most
                while pt >= (grown == 11 ? 5 : 10.5) {
                    let font = CTFontCreateWithName(ComicArt.lettering as CFString, pt, nil), high = pt * 1.12, wide = words.map { set($0, font).width }, space = isHan ? 0 : pt * 0.34
                    for lines in 1...6 where CGFloat(lines) * high < room.height - (isRound ? 7 : 4) {
                        // As much as fits in every line: in a round bubble the first and the last are shorter.
                        var at = 0, rows: [String] = []
                        for l in 0..<lines where at < words.count {
                            let y = (abs(CGFloat(l) - CGFloat(lines - 1) / 2) * high + high * 0.36) / (room.height / 2), limit = (isRound ? room.width * pow(max(0, 1 - pow(y, 2.5)), 1 / 2.5) : room.width) - (isRound ? 14 : 12)
                            var row = words[at], w = wide[at]
                            guard w <= limit else { break }
                            at += 1
                            // Nearly equal lines read better than one word left over.
                            let even = (wide[(at - 1)...].reduce(0, +) + space * CGFloat(words.count - at)) / CGFloat(lines - l) * (l == 0 && lines > 2 ? 0.9 : 1.04)
                            while at < words.count, w + space + wide[at] <= limit, w + space + wide[at] * 0.5 <= even { row += gap + words[at]; w += space + wide[at]; at += 1 }
                            rows.append(row)
                        }
                        guard at == words.count else { continue }
                        var out: [Path] = [], widest: CGFloat = 0
                        let cap = CTFontGetCapHeight(font)
                        for (l, row) in rows.enumerated() {
                            let line = set(row, font), y = (CGFloat(l) - CGFloat(rows.count - 1) / 2) * high + cap / 2
                            widest = max(widest, line.width)
                            out += line.glyphs.map { $0.offsetBy(dx: -line.width / 2, dy: y) }
                        }
                        // A bubble is no larger than its words need: it hides the picture.
                        if isRound { room = CGSize(width: min(room.width, widest * 1.16 + 32), height: min(room.height, CGFloat(rows.count) * high * 1.22 + 22)) }
                        return Lettered(out, room)
                    }
                    pt -= 0.5
                }
                room = CGSize(width: room.width + 9, height: room.height + 6)
            }
            return Lettered([], size)
        }
    }
    /// One word as large as its box, on a rising arc, with letters that dance.
    static func loud(_ text: String, _ size: CGSize, _ chance: (Int, Int) -> Double) -> Lettered {
        keep("loud \(Int(size.width * 4)) \(Int(size.height * 4)) \(text)") {
            let font = CTFontCreateWithName(ComicArt.loud as CFString, 100, nil), line = set(text, font), n = line.glyphs.count, cap = max(1, CTFontGetCapHeight(font)), wide = max(1, line.width)
            var all: [Path] = line.glyphs.enumerated().map { i, g in
                let b = g.boundingRect, t = (b.midX / wide - 0.5) * 2, big = 1.02 + 0.2 * (n > 2 ? t * t : 0) + 0.12 * chance(i, 52), turn = (chance(i, 51) - 0.5) * 0.24 + t * 0.05
                return g.applying(CGAffineTransform(translationX: b.midX, y: -cap / 2 - t * cap * 0.13 + (chance(i, 53) - 0.5) * cap * 0.12).rotated(by: turn).scaledBy(x: big, y: big * 1.12).translatedBy(x: -b.midX, y: cap / 2))
            }
            let b = all.dropFirst().reduce(all.first?.boundingRect ?? .zero) { $0.union($1.boundingRect) }, k = min(size.width / max(1, b.width), size.height / max(1, b.height)), tall = min(1.5, size.height / max(1, b.height) / k)
            all = all.map { $0.applying(CGAffineTransform(scaleX: k, y: k * tall).translatedBy(x: -b.midX, y: -b.midY)) }
            return Lettered(all, size)
        }
    }
}
extension ComicArt {
    /// The inks of the printer. A small box of strong colours looks like print; any colour at all looks like a screen.
    static let inks: [(name: String, hex: Int)] = [
        ("black", 0x161214), ("red", 0xE4261F), ("white", 0xFDF7E5), ("cream", 0xF7E6BC), ("pale gray", 0xD3D2CC), ("gray", 0x93959E), ("slate", 0x4C5670),
        ("skin", 0xF9CDA2), ("tan", 0xDC9C5C), ("brown", 0x8C4A24), ("dark brown", 0x4F2A1A), ("orange", 0xF57E1C), ("gold", 0xFDB21A), ("yellow", 0xFFDD22), ("lemon", 0xFFF08C),
        ("crimson", 0x9E1430), ("pink", 0xF79FB4), ("magenta", 0xD62A7E), ("violet", 0x7C50A6), ("purple", 0x47297A),
        ("navy", 0x1A2858), ("blue", 0x1F62B6), ("sky", 0x68C2EA), ("pale blue", 0xBCE3F0), ("teal", 0x0C8A8C), ("green", 0x35A146), ("dark green", 0x14593A), ("lime", 0xA9CF3C), ("olive", 0x86842E),
    ]
    var guide: ArtGuide { ArtGuide(
        role: "a master comic book artist who writes, pencils, inks and letters",
        craft: """
        THE PAGE IS ONE PRINTED COMIC PANEL. Ink contours, colour, dot screens and feathered shadows are made for you out of plain shapes and their manner "m": NEVER draw outlines, hatching, single hairs, leaves, ripples or dots yourself. You are the DIRECTOR: think of the most exciting moment and the best camera, then stage it.
          - CAMERA, never a flat row of small figures. The hero is BIG: head 200 to 300 wide, seen near, cut off by the edge if that helps, off the middle. Choose a low angle with a low horizon (y 430 to 520), or a tilt: ground, horizon and bodies lean 5 to 15 degrees on a diagonal. From page to page the shot changes: a wide one, then a close-up of a face as high as half the page, then from below or over a shoulder. THREE DEPTHS: something dark and huge cut off by a corner in front ("black": branch, rock, grass, a shoulder), the hero in full colour, and behind a flat, simple distance ("far", "fade", "rays").
          - LIGHT comes from the upper left; shadows are added by the manner. SPOT BLACKS: each panel has 2 to 4 solid "black" shapes, such as hair, a hollow, a far cliff, a dark side. Few colours: a warm hero before a cool ground or the reverse, one loud accent.
          - ACTING: bodies on a curve or a diagonal, weight on one leg, arms far from the body, large gestures; brows and mouth say what is felt, larger than life. Movement has "speed" lines that END at the moving thing.
          - MANNERS for filled shapes: "dots" bodies, clothes, skin, buildings, sand, dot shadow at the lower right; "ink" the dramatic one with feathered black shadow, for trunks, rocks, grass, coats, great beasts; "flat" small things, eyes, white fur, signs; "black" solid black with a sheen in its colour; "fur" animals; "puff" ONE rough outline becomes a cloud, smoke, dust, foam; "leaves" ONE rough outline becomes a crown or bush; "water" sea, river, with waves on it already; "far" distant hills and towns; "fade" a sky or wall without a line, from "c" at the top into "d" below; "glow" dots of light around a sun, moon, lamp or lava, as an oval 2 to 3 times as wide, drawn before the light itself; "impact" a starred burst behind a blow, "c" its rim, "d" its heart.
          - For the whole page, an oval box that is only the quiet heart: "rays" (beams "c" and "d" from it, a background drawn first, for triumph, danger, surprise) and "focus" (black lines from the edges towards it, over everything, only for a shock).
          - FOR OPEN LINES "s" is the breadth: "line" a brush line, 5 fine, 9 a brow, 14 a crack or cord; "limb" a body grows around the way, joined where it begins: arms, legs, tails, necks, branches, "s" 30 to 70, 3 or 4 points with a clear elbow or knee; "speed" a bundle of lines, "s" 50 to 200 wide. For all else "s" is 0. Arrows "as": m "line", s 20 to 30, red or yellow for what moves, s 12 "black" to point at a named part.
          - WORDS, "k" "w", are part of the art: 2 to 4 in a panel, at most 36 letters each, short and alive. BEFORE you write a box compare it with the box of every head, face, hand and important thing: it must not touch one, also of what was carried over; it goes into empty sky, water or ground, and its tail bridges the way. Inside x 25 to 975 and y 90 to 600. "bubble" speech, white, set in 2 or 3 short lines: 16 wide for each letter of the longest line plus 40, 32 high for each line plus 40; "shout" for a cry; "thought"; "caption" the narrator, yellow box in a corner, as "Meanwhile, by the river..."; "sound" a noise as giant letters, 250 to 500 wide and 90 to 170 high, "c" red, yellow or orange, only where something makes a noise: CRACK, SPLASH, WHOOSH, HOOT. The first to speak stands higher and further left. RIGHT AFTER every bubble or shout comes its TAIL in the same step: {"k":"l","p":[x in the middle third of the bubble, y of its lower edge (its upper edge when the speaker is above), x, y of the mouth],"f":"o","c":"white","d":"","m":"tail","s":32}; after a thought the same with m "trail" to the head. Characters, animals too, say something in every story scene. Words come last.
          - A FACE makes or breaks it. An animal, a fox looking at us with its head 270 wide, middle at 495,290 (shift and scale it, tilt it, change it for a dog, owl, bear):
            ears "c" dots [385,235,372,105,460,185] and [520,185,610,105,600,240], in them black [388,190,382,135,425,175] and [560,175,598,135,590,195]; head "cs" fur [385,215,440,185,490,178,545,185,600,215,650,290,580,330,540,368,495,385,450,368,410,330,340,290]; white cheeks "cs" flat [352,292,420,285,470,320,495,300,520,320,570,285,638,292,575,335,540,366,495,383,450,366,412,335]; eyes white ovals 50 x 65 at [415,225,465,290] and [525,225,575,290], black pupils 31 x 52 in them, both looking the same way, each with a white glint 12 x 14; brows "os" line s 9 [405,215,435,198,470,212]; nose "cs" black [472,308,495,302,518,308,508,326,495,332,482,326]; open mouth "cs" black [455,338,475,348,495,340,515,348,535,338,520,366,495,374,470,366] with a red tongue in it. Body narrower than the head, white chest, legs as limbs, big tail as a limb of s 64 with a white fur tip.
          - A PERSON: ALWAYS a neck: a limb of skin, s 45, from the collar to under the chin, before the head. Hair behind the head first, one big "black" (or coloured "ink") shape blowing in the wind; head "cs" dots, 160 wide with a chin, turned a little: [275,150,300,95,390,90,435,140,432,210,400,262,350,275,295,240]; ear; hair in front that leaves the brow free; eyes white [335,145,370,195] and [393,145,424,195], pupils 20 x 38, WHITE GLINTS in them, without which eyes are dead; brows s 9 clear above the eyes; nose one small line [385,190,396,206,382,210]; laughing mouth "cs" black [345,218,380,226,418,214,405,245,378,255,355,242], in it white teeth and a red tongue. Clothes "ink" or "dots"; arms and legs are limbs in the colour of skin or sleeve that BEGIN INSIDE the body; hands skin ovals 45 wide with a thumb, shoes. Children are 4 heads tall, grown-ups 6.
          - NIGHT: sky "fade" from "navy" to "blue" or "violet", a big "lemon" moon over its "glow", stars as scatter, black shapes in front, few warm lights. Carry over only who acts: a tree, a crown or ground that was cut by the edge of the page is drawn new, or its cut edge shows. Rain and snow are "speed" lines or dots.
          - AN EXPLANATION is a panel too: the thing huge and cut open, inside in flat loud colours, the outside "ink"; big arrows; names as "t" beside things on quiet ground; one caption with the main point, one sound; a small character may point and talk. The next page shows the next moment from another camera.
        """,
        colors: Self.inks,
        colorRule: "\"d\" is \"\" for nearly everything: the dark dots are then mixed for you. Name it for \"fade\", \"rays\", \"impact\", the glint of \"water\", the haze of \"far\", or for a coloured shadow, such as \"violet\" on \"red\". The black contour is there already.",
        manners: Manner.allCases.map(\.rawValue), hasSecond: true, hasSize: true, strokes: 20, points: 14, steps: "5 to 8", without: ["hatch"]) }
}

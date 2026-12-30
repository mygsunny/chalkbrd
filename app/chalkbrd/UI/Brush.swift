import SwiftUI

/// Lines as a fine pen draws them: thinner where they begin and end, never quite straight, and a little different each time.
nonisolated struct Brush: Shape {
    var points: [CGPoint], closed = false, smooth = false, width: CGFloat = 2.4
    /// How far the hand strays, in points, and how much larger all of it is shown than it is laid out.
    var wobble: CGFloat = 0, k: CGFloat = 1
    /// A stick of chalk: as wide everywhere, with round ends.
    var isChalk = false
    /// Arrows come to a point at both ends; outlines stay visible at their corners.
    var ends: CGFloat = 0.55
    /// Nothing is drawn before this part of the time has passed.
    var after = 0.0
    /// Everything is drawn by then.
    var until = 1.0
    var drawn = 1.0
    var animatableData: Double { get { drawn } set { drawn = newValue } }

    func path(in rect: CGRect) -> Path {
        let strokes = Self.strokes(points, closed: closed, smooth: smooth, wobble: wobble), lengths = strokes.map(Self.length), all = lengths.reduce(0, +)
        var left = all * share(drawn, after, until), out = Path()
        guard left > 0 else { return out }
        for (line, length) in zip(strokes, lengths) where left > 0 {
            add(line, upTo: min(1, left / max(length, 0.01)), to: &out)
            left -= length
        }
        return k == 1 ? out : out.applying(CGAffineTransform(scaleX: k, y: k))
    }
    /// The same wobble every time this is drawn.
    private static func noise(_ p: CGPoint, _ i: Int) -> CGFloat { let x = sin(p.x * 12.9898 + p.y * 78.233 + CGFloat(i) * 37.719) * 43758.5453; return (x - x.rounded(.down)) * 2 - 1 }
    static func length(_ l: [CGPoint]) -> CGFloat { zip(l, l.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } }

    /// Where the pen is after this part of the way.
    static func tip(_ points: [CGPoint], closed: Bool = false, smooth: Bool, wobble: CGFloat = 0, part: Double) -> CGPoint? {
        let strokes = strokes(points, closed: closed, smooth: smooth, wobble: wobble), lengths = strokes.map(length)
        var left = lengths.reduce(0, +) * min(1, max(0, part))
        for (line, all) in zip(strokes, lengths) {
            if left > all, line.last != strokes.last?.last { left -= all; continue }
            let at = CGFloat(line.count - 1) * min(1, left / max(all, 0.01)), i = min(line.count - 2, Int(at)), t = at - CGFloat(i)
            return CGPoint(x: line[i].x + (line[i + 1].x - line[i].x) * t, y: line[i].y + (line[i + 1].y - line[i].y) * t)
        }
        return points.last
    }

    /// One stroke of the hand for every straight side, or a single one for a curve.
    static func strokes(_ points: [CGPoint], closed: Bool, smooth: Bool, wobble: CGFloat = 0) -> [[CGPoint]] {
        let plain = strokes(points, closed: closed, smooth: smooth)
        return wobble > 0 ? plain.map { shaken($0, wobble) } : plain
    }
    /// The same way with a hand that is not steady: it strays slowly to one side and to the other, and comes back to where the line ends.
    static func shaken(_ line: [CGPoint], _ far: CGFloat) -> [CGPoint] {
        guard line.count > 1, let first = line.first, let last = line.last else { return line }
        let all = length(line)
        guard all > 6 else { return line }
        // Points close enough together for a bend.
        var p: [CGPoint] = []
        for (a, b) in zip(line, line.dropFirst()) { let n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 7)); for i in 0..<n { let t = CGFloat(i) / CGFloat(n); p.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)) } }
        p.append(last)
        let amount = min(far, all * 0.035), one = noise(first, 3) * 6, two = noise(last, 5) * 6
        var way: CGFloat = 0
        return p.indices.map { i in
            if i > 0 { way += hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) }
            let a = p[max(0, i - 1)], b = p[min(p.count - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), ends = min(1, min(way, all - way) / 10)
            let off = (sin(way / 23 + one) * 0.62 + sin(way / 9.5 + two) * 0.38) * amount * ends
            return CGPoint(x: p[i].x - (b.y - a.y) / d * off, y: p[i].y + (b.x - a.x) / d * off)
        }
    }
    /// Colour that does not keep quite to its outline, as a wet brush leaves it.
    static func loose(_ points: [CGPoint], smooth: Bool, by far: CGFloat, turn: CGFloat) -> Path {
        let edge = smooth && points.count > 2 ? curve(points, closed: true) : points, n = edge.count
        guard n > 2 else { return Path() }
        var p: [CGPoint] = []
        for i in 0..<n { let a = edge[i], b = edge[(i + 1) % n], c = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 9)); for j in 0..<c { let t = CGFloat(j) / CGFloat(c); p.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)) } }
        let mid = CGPoint(x: p.reduce(0) { $0 + $1.x } / CGFloat(p.count), y: p.reduce(0) { $0 + $1.y } / CGFloat(p.count))
        var way: CGFloat = 0
        return Path { out in
            out.addLines(p.indices.map { i in
                if i > 0 { way += hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) }
                let d = max(1, hypot(p[i].x - mid.x, p[i].y - mid.y)), off = (sin(way / 17 + turn) * 0.6 + sin(way / 6.3 + turn * 2.1) * 0.4 + 0.35) * min(far, d * 0.12)
                return CGPoint(x: p[i].x + (p[i].x - mid.x) / d * off, y: p[i].y + (p[i].y - mid.y) / d * off)
            })
            out.closeSubpath()
        }
    }
    private static func strokes(_ points: [CGPoint], closed: Bool, smooth: Bool) -> [[CGPoint]] {
        guard points.count > 1 else { return [] }
        if smooth, points.count > 2 { return [curve(points, closed: closed)] }
        return zip(points, closed ? Array(points.dropFirst()) + [points[0]] : Array(points.dropFirst())).enumerated().compactMap { i, side in
            let (a, b) = side, d = hypot(b.x - a.x, b.y - a.y)
            guard d > 0.5 else { return nil }
            let n = CGPoint(x: -(b.y - a.y) / d, y: (b.x - a.x) / d), bow = noise(a, i) * min(1.6, d * 0.012), over = min(0.8, d * 0.02)
            return (0...10).map { k in
                let t = (CGFloat(k) / 10) * (1 + 2 * over / d) - over / d, off = bow * sin(.pi * min(1, max(0, t)))
                return CGPoint(x: a.x + (b.x - a.x) * t + n.x * off, y: a.y + (b.y - a.y) * t + n.y * off)
            }
        }
    }
    static func curve(_ p: [CGPoint], closed: Bool) -> [CGPoint] {
        let n = p.count
        func at(_ i: Int) -> CGPoint { closed ? p[(i + n) % n] : p[min(n - 1, max(0, i))] }
        var out: [CGPoint] = []
        for i in 0..<(closed ? n : n - 1) {
            let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2), side = hypot(c.x - b.x, c.y - b.y)
            // Never longer than the side itself, or a short one between two long ones makes a loop.
            func lean(_ p: CGPoint, _ q: CGPoint) -> CGPoint { let x = (q.x - p.x) / 2, y = (q.y - p.y) / 2, k = min(1, side / max(0.001, hypot(x, y))); return CGPoint(x: x * k, y: y * k) }
            let u = lean(a, c), v = lean(b, d)
            for k in 0..<10 {
                let t = CGFloat(k) / 10, t2 = t * t, t3 = t2 * t
                func one(_ b: CGFloat, _ c: CGFloat, _ m: CGFloat, _ n: CGFloat) -> CGFloat { (2 * t3 - 3 * t2 + 1) * b + (t3 - 2 * t2 + t) * m + (3 * t2 - 2 * t3) * c + (t3 - t2) * n }
                out.append(CGPoint(x: one(b.x, c.x, u.x, v.x), y: one(b.y, c.y, u.y, v.y)))
            }
        }
        // A closed one goes a little further than where it began.
        return closed ? out + out.prefix(4) : out + [p[n - 1]]
    }
    static func oval(_ r: CGRect) -> [CGPoint] {
        (0..<14).map { i in
            let a = -2.2 + CGFloat(i) / 14 * 2 * .pi, k = 1 + 0.012 * noise(CGPoint(x: r.midX, y: r.midY), i)
            return CGPoint(x: r.midX + r.width / 2 * k * cos(a), y: r.midY + r.height / 2 * k * sin(a))
        }
    }
    static func corners(_ r: CGRect) -> [CGPoint] {
        [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)].enumerated().map { CGPoint(x: $1.x + noise($1, $0) * 0.9, y: $1.y + noise($1, $0 + 9) * 0.9) }
    }
    /// What lies inside an outline.
    static func inside(_ points: [CGPoint], smooth: Bool) -> Path { Path { $0.addLines(smooth ? curve(points, closed: true) : points); $0.closeSubpath() } }

    /// All strokes run around in the same direction, so that where they cross nothing is cut out.
    private func add(_ line: [CGPoint], upTo part: CGFloat, to out: inout Path) {
        let last = CGFloat(line.count - 1) * part, whole = Int(last)
        var p = Array(line.prefix(whole + 1))
        if whole + 1 < line.count { let t = last - CGFloat(whole), a = line[whole], b = line[whole + 1]; p.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)) }
        guard p.count > 1 else { return }
        if isChalk { out.addPath(Path { $0.addLines(p) }.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))); return }
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in p.indices {
            let a = p[max(0, i - 1)], b = p[min(p.count - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), t = CGFloat(i) / CGFloat(line.count - 1)
            let h = width / 2 * (ends + (1 - ends) * pow(max(0, sin(.pi * min(1, t))), 0.7)), n = CGPoint(x: -(b.y - a.y) / d * h, y: (b.x - a.x) / d * h)
            left.append(CGPoint(x: p[i].x + n.x, y: p[i].y + n.y))
            right.append(CGPoint(x: p[i].x - n.x, y: p[i].y - n.y))
        }
        out.addLines(left + right.reversed())
        out.closeSubpath()
    }
}

/// An arrow: a shaft that swells in the middle, and two thin strokes for its head.
struct BrushArrow: View {
    let points: [CGPoint], drawn: Double
    var smooth = true, width: CGFloat = 3.6, head: CGFloat = 11, until = 1.0, wobble: CGFloat = 0, k: CGFloat = 1, isChalk = false
    var colour = Color.primary, specks: ImagePaint?, from = CGPoint.zero
    private func inked(_ b: Brush) -> some View { Inked(shape: b, colour: colour, specks: specks, from: from) }
    /// When the shaft is done, and one half of the head after the other begins.
    private static let turns = [0.76, 0.88, 1]
    /// From the side to the tip, as one draws them.
    private static func side(_ points: [CGPoint], _ side: Double, _ head: CGFloat) -> [CGPoint]? {
        guard let tip = points.last, let before = points.dropLast().last else { return nil }
        let a = atan2(tip.y - before.y, tip.x - before.x)
        return [tip, CGPoint(x: tip.x - head * cos(a + side * 0.48), y: tip.y - head * sin(a + side * 0.48))]
    }
    static func tip(_ points: [CGPoint], smooth: Bool = true, head: CGFloat, wobble: CGFloat = 0, part: Double) -> CGPoint? {
        if part < turns[0] { return Brush.tip(points, smooth: smooth && points.count > 2, wobble: wobble, part: part / turns[0]) }
        let second = part >= turns[1]
        return side(points, second ? 1 : -1, head).flatMap { Brush.tip($0, smooth: false, part: second ? share(part, turns[1], 1) : share(part, turns[0], turns[1])) }
    }
    var body: some View {
        ZStack {
            inked(Brush(points: points, smooth: smooth && points.count > 2, width: width, wobble: wobble, k: k, isChalk: isChalk, ends: 0.3, until: Self.turns[0] * until, drawn: drawn))
            ForEach([0, 1], id: \.self) { i in
                if let line = Self.side(points, i == 0 ? -1 : 1, head) { inked(Brush(points: line, width: width * (isChalk ? 1 : 0.7), k: k, isChalk: isChalk, ends: 0.6, after: Self.turns[i] * until, until: Self.turns[i + 1] * until, drawn: drawn)) }
            }
        }
    }
}

/// Appears in the later part of a drawing, following the pen and not the clock.
struct Late: ViewModifier, @MainActor Animatable {
    var drawn: Double, after: Double, until = 1.0
    var animatableData: Double { get { drawn } set { drawn = newValue } }
    func body(content: Content) -> some View { content.opacity(share(drawn, after, until)) }
}

import SwiftUI
import Synchronization

/// Detail that comes again and again, such as windows, shading or trees: written once by the AI, as figures, and drawn many times here, as a chart is.
/// One stroke of the sheet: told, moved, recoloured and wiped off as a whole.
nonisolated struct Repeat: Codable, Equatable, Hashable {
    enum Kind: String, Codable { case rows, hatch, scatter }
    /// The small thing, or the way the lines of a hatch run.
    enum What: String, Codable { case dash, post, box, dot, star, tree, wave, shade, level = "-", upright = "|", rising = "/", falling = "\\" }
    var kind: Kind, what: What
    /// The outline it fills, in the places of the sheet.
    var area: [CGPoint]
    var smooth = false
    /// All of the shape drawn before it, over whose edge nothing runs. Otherwise a part of the sheet the AI gave by its corners.
    var fills = false
    /// Of rows: how many beside and below each other. Of things that are strewn: how many.
    var across = 1, down = 1
    /// From one line of a hatch to the next, or how large each thing is.
    var size = 0.0

    /// At most this many pieces in one, and on a sheet that is asked for.
    static let most = 160, sheet = 2000
    /// Pieces closer than this run into a black patch.
    static let least = 0.005

    /// Only what is well formed counts. `body` is the filled shape written before it.
    init?(_ m: [String: Any], in body: PadItem?) {
        guard let kind = (m["k"] as? String).flatMap(Kind.init), let what = (m["f"] as? String).flatMap(What.init) else { return nil }
        let allowed: [What] = switch kind { case .rows: [.dash, .post, .box, .dot]; case .hatch: [.shade, .level, .upright, .rising, .falling]; case .scatter: [.dot, .star, .dash, .tree, .wave] }
        guard allowed.contains(what) else { return nil }
        (self.kind, self.what) = (kind, what)
        func number(_ v: Any?, _ low: Double, _ high: Double) -> Double? { (v as? NSNumber).map(\.doubleValue).flatMap { $0.isFinite ? min(high, max(low, $0)) : nil } }
        let corners = Self.points(m["p"])
        switch corners.count {
        case 0:
            guard (m["p"] as? [Any])?.isEmpty == true, let body else { return nil }
            switch body.shape {
            case .box(let r, let round): (area, smooth) = round ? (Brush.oval(r), true) : (Self.corners(r), false)
            case .line(let path, _, true, let bends): (area, smooth) = (path, bends && path.count > 2)
            default: return nil
            }
            fills = true
        case 1: return nil
        case 2: area = Self.corners(CGRect(x: min(corners[0].x, corners[1].x), y: min(corners[0].y, corners[1].y), width: abs(corners[0].x - corners[1].x), height: abs(corners[0].y - corners[1].y)))
        default: area = corners
        }
        switch kind {
        case .rows:
            let n = (m["n"] as? [Any] ?? []).compactMap { number($0, 1, Double(Self.most)) }.map { Int($0) }
            guard n.count == 2 else { return nil }
            (across, down) = (n[0], n[1])
            // Fewer the way there are most, so that it still fills its place.
            while across * down > Self.most { if across > down { across -= 1 } else { down -= 1 } }
        case .hatch:
            guard let gap = number(m["gap"], 4, 700) else { return nil }
            size = gap / Pad.scale
        case .scatter:
            guard let n = number(m["n"], 1, Double(Self.most)), let each = number(m["size"], 3, 200) else { return nil }
            (across, size) = (Int(n), each / Pad.scale)
        }
        guard Sweep.of(self).count > 0 else { return nil }
    }
    /// A flat list of places, two numbers each. An odd one at the end has no partner and goes.
    static func points(_ v: Any?) -> [CGPoint] {
        let n = (v as? [Any] ?? []).prefix(128).compactMap { ($0 as? NSNumber)?.doubleValue }
        return stride(from: 0, to: n.count - 1, by: 2).map { CGPoint(x: min(1, max(0, n[$0] / Pad.scale)), y: min(Pad.height, max(0, n[$0 + 1] / Pad.scale))) }
    }
    static func corners(_ r: CGRect) -> [CGPoint] { [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)] }

    var bounds: CGRect { area.dropFirst().reduce(CGRect(origin: area.first ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) } }
    func moved(_ by: CGPoint) -> Repeat { var out = self; out.area = area.map { CGPoint(x: $0.x + by.x, y: $0.y + by.y) }; return out }
    func scaled(_ k: Double, _ on: (CGPoint) -> CGPoint) -> Repeat { var out = self; out.area = area.map(on); if kind != .rows { out.size = size * k }; return out }
    /// In the words of the list the AI gets.
    var described: String {
        switch kind {
        case .rows: "rows \(across)x\(down) \(what.rawValue)"
        case .hatch: "hatch \(what.rawValue)"
        case .scatter: "scatter \(across) \(what.rawValue)"
        }
    }
    /// Shaded in with one even tone rather than with lines: what is asked for as that, what leans, which is never anything but shading, and close lines in no colour
    /// of their own. Boards and still water keep their lines.
    func isShade(quiet: Bool, colour: Bool) -> Bool {
        guard kind == .hatch else { return false }
        return switch what { case .shade, .rising, .falling: true; default: !colour && size <= (quiet ? 0.012 : 0.009) }
    }
    /// How dark the tone is: as dark as lines so close would look from afar.
    var tone: Double { min(0.8, max(0.16, 0.0065 / max(0.001, size))) }
    /// Small things with an inside of their own.
    var isArea: Bool { what == .box || what == .tree }

    // MARK: The pieces

    struct Line { var points: [CGPoint], closed = false, smooth = false }
    /// Always the same for the same figures, in the order in which a hand goes over them: along one row and back along the next.
    /// Worked out from its own corner, in rounded figures, or one at the very edge could come or go when it is moved.
    var pieces: [[Line]] {
        let o = bounds.origin
        var near = self
        near.area = area.map { CGPoint(x: (($0.x - o.x) * 1e9).rounded() / 1e9, y: (($0.y - o.y) * 1e9).rounded() / 1e9) }
        return near.made.map { $0.map { l in Line(points: l.points.map { CGPoint(x: $0.x + o.x, y: $0.y + o.y) }, closed: l.closed, smooth: l.smooth) } }
    }
    private var made: [[Line]] {
        let edge = smooth ? Brush.curve(area, closed: true) : area
        guard edge.count > 2 else { return [] }
        return switch kind { case .rows: rows(edge); case .hatch: hatch(edge); case .scatter: scatter(edge) }
    }
    static func holds(_ o: [CGPoint], _ p: CGPoint) -> Bool {
        var isIn = false, j = o.count - 1
        for i in o.indices {
            if (o[i].y > p.y) != (o[j].y > p.y), p.x < (o[j].x - o[i].x) * (p.y - o[i].y) / (o[j].y - o[i].y) + o[i].x { isIn.toggle() }
            j = i
        }
        return isIn
    }
    /// A little off, as by hand, from -1 to 1.
    private static func off(_ i: Int, _ k: Int) -> Double { let x = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453; return (x - x.rounded(.down)) * 2 - 1 }

    private func rows(_ edge: [CGPoint]) -> [[Line]] {
        // Four corners are a wall that may lean. In anything else, also in four that were given in a wrong order, the rows are level and stop at its edge.
        var q = area, clips = fills || area.count != 4
        if !clips {
            // Given down the wall first and then across: a row still runs across.
            let side = CGPoint(x: q[1].x - q[0].x, y: q[1].y - q[0].y), next = CGPoint(x: q[3].x - q[0].x, y: q[3].y - q[0].y)
            if abs(side.x) < abs(side.y), abs(next.x) > abs(next.y) { q.swapAt(1, 3) }
            let top = CGPoint(x: q[1].x - q[0].x, y: q[1].y - q[0].y), low = CGPoint(x: q[2].x - q[3].x, y: q[2].y - q[3].y)
            clips = top.x * low.x + top.y * low.y < 0.5 * hypot(top.x, top.y) * hypot(low.x, low.y)
        }
        if clips { let b = bounds; q = Self.corners(fills ? b.insetBy(dx: b.width * 0.05, dy: b.height * 0.05) : b) }
        func at(_ s: Double, _ t: Double) -> CGPoint {
            let l = CGPoint(x: q[0].x + (q[3].x - q[0].x) * t, y: q[0].y + (q[3].y - q[0].y) * t), r = CGPoint(x: q[1].x + (q[2].x - q[1].x) * t, y: q[1].y + (q[2].y - q[1].y) * t)
            return CGPoint(x: l.x + (r.x - l.x) * s, y: l.y + (r.y - l.y) * s)
        }
        // Not quite even, but a large pane such as a cushion is not crooked.
        let wide = max(0.001, hypot(q[1].x - q[0].x, q[1].y - q[0].y)), high = max(0.001, hypot(q[3].x - q[0].x, q[3].y - q[0].y))
        let shake = CGPoint(x: min(0.035 / Double(across), 0.0015 / wide), y: min(0.035 / Double(down), 0.0015 / high))
        var out: [[Line]] = [], kept: [CGPoint] = []
        for y in 0..<down {
            for x in y % 2 == 0 ? Array(0..<across) : (0..<across).reversed() {
                let i = y * across + x
                func p(_ s: Double, _ t: Double, _ k: Int) -> CGPoint { at((Double(x) + s) / Double(across) + shake.x * Self.off(i, k), (Double(y) + t) / Double(down) + shake.y * Self.off(i, k + 9)) }
                if clips, ![(0.2, 0.2), (0.8, 0.2), (0.8, 0.8), (0.2, 0.8)].allSatisfy({ s, t in Self.holds(edge, at((Double(x) + s) / Double(across), (Double(y) + t) / Double(down))) }) { continue }
                let middle = at((Double(x) + 0.5) / Double(across), (Double(y) + 0.5) / Double(down))
                guard !kept.contains(where: { hypot($0.x - middle.x, $0.y - middle.y) < Self.least }) else { continue }
                kept.append(middle)
                switch what {
                case .dash: out.append([Line(points: [p(0.2, 0.5, 1), p(0.8, 0.5, 2)])])
                case .post: out.append([Line(points: [p(0.5, 0.2, 1), p(0.5, 0.8, 2)])])
                case .box: out.append([Line(points: [p(0.22, 0.2, 1), p(0.78, 0.2, 2), p(0.78, 0.8, 3), p(0.22, 0.8, 4)], closed: true)])
                default: out.append([Self.dot(middle)])
                }
            }
        }
        return out
    }
    private static func dot(_ p: CGPoint) -> Line { Line(points: [p, CGPoint(x: p.x + 0.001, y: p.y)]) }

    private func hatch(_ edge: [CGPoint]) -> [[Line]] {
        let turn = switch what { case .upright: Double.pi / 2; case .rising, .shade: -0.9; case .falling: 0.9; default: 0.0 }
        // As if the lines were level: along them and across them.
        let along = CGPoint(x: cos(turn), y: sin(turn)), across = CGPoint(x: -along.y, y: along.x)
        let q = edge.map { CGPoint(x: $0.x * along.x + $0.y * along.y, y: $0.x * across.x + $0.y * across.y) }, low = q.map(\.y).min()!, high = q.map(\.y).max()!
        let gap = max(size, (high - low) / 80)
        var out: [[Line]] = [], y = low + gap / 2, n = 0
        while y < high, out.count < Self.most {
            var cuts: [Double] = [], j = q.count - 1
            for i in q.indices { if (q[i].y > y) != (q[j].y > y) { cuts.append((q[j].x - q[i].x) * (y - q[i].y) / (q[j].y - q[i].y) + q[i].x) }; j = i }
            cuts.sort()
            var line = stride(from: 0, to: cuts.count - 1, by: 2).filter { cuts[$0 + 1] - cuts[$0] > 0.004 }.map { k in
                [cuts[k], cuts[k + 1]].map { CGPoint(x: $0 * along.x + y * across.x, y: $0 * along.y + y * across.y) }
            }
            // To and fro, without lifting the hand for long.
            if n % 2 == 1 { line = line.reversed().map { $0.reversed() } }
            out += line.map { [Line(points: $0)] }
            (y, n) = (y + gap, n + 1)
        }
        return Array(out.prefix(Self.most))
    }

    private func scatter(_ edge: [CGPoint]) -> [[Line]] {
        let b = bounds, half = size / 2
        // A fixed rule that spreads them evenly without a pattern.
        func spot(_ i: Int, _ base: Int) -> Double { var f = 1.0, r = 0.0, k = i; while k > 0 { f /= Double(base); r += f * Double(k % base); k /= base }; return r }
        let isFlat = what == .dash || what == .wave, x0 = edge.map(\.x).min()!, x1 = edge.map(\.x).max()!, y0 = edge.map(\.y).min()!, y1 = edge.map(\.y).max()!
        var found: [CGPoint] = []
        for i in 1..<3000 where found.count < across {
            let p = CGPoint(x: x0 + (x1 - x0) * spot(i, 2), y: y0 + (y1 - y0) * spot(i, 3))
            // Fur and waves stay inside with both ends.
            if isFlat ? Self.holds(edge, CGPoint(x: p.x - half, y: p.y)) && Self.holds(edge, CGPoint(x: p.x + half, y: p.y)) : Self.holds(edge, p) { found.append(p) }
        }
        let bands = max(1, (Double(found.count) * b.height / max(0.001, b.width)).squareRoot().rounded()), band = { (p: CGPoint) in Int((p.y - y0) / max(0.001, y1 - y0) * bands) }
        found.sort { let (m, n) = (band($0), band($1)); return m != n ? m < n : m % 2 == 0 ? $0.x < $1.x : $0.x > $1.x }
        return found.map { c in
            let p = { (x: Double, y: Double) in CGPoint(x: c.x + x * half, y: c.y + y * half) }
            return switch what {
            case .dash: [Line(points: [p(-1, 0), p(1, 0)])]
            case .wave: [Line(points: [p(-1, 0), p(-0.4, -0.35), p(0.3, 0.2), p(1, -0.1)], smooth: true)]
            case .star: [Line(points: [p(-1, 0), p(1, 0)]), Line(points: [p(0, -1), p(0, 1)])]
            case .tree: [Line(points: [p(0, 1), p(0, 0.4)]), Line(points: [p(0, 0.45), p(-0.7, 0.2), p(-0.6, -0.5), p(0, -1), p(0.65, -0.5), p(0.7, 0.2)], closed: true, smooth: true)]
            default: [Self.dot(c)]
            }
        }
    }
    /// The room from one piece to the next, which says how thick a line may be before they run together.
    var room: Double {
        switch kind {
        case .rows: let b = bounds; return min(b.width / Double(across), max(b.height / Double(down), what == .post ? b.width / Double(across) : 0))
        case .hatch, .scatter: return size
        }
    }
}

/// The pieces of a repeat as one long way of the chalk.
nonisolated final class Sweep: Sendable {
    /// Every line as straight pieces, a closed one back to where it began.
    private let lines: [(points: [CGPoint], closed: Bool)]
    /// How far the hand has come when each is done. Between two it takes a moment too, so a dot is seen as well.
    private let ends: [Double]
    let count: Int, length: Double

    init(_ r: Repeat) {
        let pieces = r.pieces
        count = pieces.count
        lines = pieces.joined().map { l in
            // Small as they are, every second point of a curve is enough.
            var p = l.smooth ? Brush.curve(l.points, closed: false).enumerated().filter { $0.offset % 2 == 0 }.map(\.element) : l.points
            if l.smooth, l.closed { p = Brush.curve(l.points, closed: true).dropLast(4).enumerated().filter { $0.offset % 2 == 0 }.map(\.element) }
            return (l.closed ? p + p.prefix(1) : p, l.closed)
        }
        var far = 0.0
        ends = lines.map { far += Double(Brush.length($0.points)) + 0.01; return far }
        length = far
    }
    /// Worked out once: a sheet asks for the same ones with every line that is drawn on it.
    static func of(_ r: Repeat) -> Sweep {
        if let known = known.withLock({ $0[r] }) { return known }
        let new = Sweep(r)
        known.withLock { if $0.count > 400 { $0 = [:] }; $0[r] = new }
        return new
    }
    private static let known = Mutex<[Repeat: Sweep]>([:])

    private func part(_ line: [CGPoint], _ far: Double) -> [CGPoint] {
        var out = Array(line.prefix(1)), left = far
        for (a, b) in zip(line, line.dropFirst()) {
            let d = Double(hypot(b.x - a.x, b.y - a.y))
            guard left >= d else { let t = d == 0 ? 0 : max(0, left) / d; return out + [CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)] }
            out.append(b)
            left -= d
        }
        return out
    }
    /// What is drawn after this part of the way, or with `insides` only what the finished outlines hold.
    func path(_ drawn: Double, width: CGFloat, insides: Bool = false) -> Path {
        let far = length * drawn
        return Path { out in
            guard drawn > 0 else { return }
            for (i, line) in lines.enumerated() {
                let isDone = drawn >= 1 || ends[i] <= far
                if insides ? isDone && line.closed : true {
                    out.addLines((isDone ? line.points : part(line.points, far - (i == 0 ? 0 : ends[i - 1]))).map { CGPoint(x: $0.x * width, y: $0.y * width) })
                    if isDone, line.closed { out.closeSubpath() }
                }
                if !isDone { return }
            }
        }
    }
    /// Where the chalk is then: always on a piece.
    func tip(_ drawn: Double) -> CGPoint? {
        guard !lines.isEmpty else { return nil }
        let far = length * min(1, max(0, drawn)), i = ends.firstIndex { $0 >= far } ?? lines.count - 1
        return part(lines[i].points, far - (i == 0 ? 0 : ends[i - 1])).last
    }
}

nonisolated struct SweepLines: Shape {
    let sweep: Sweep, width: CGFloat
    var insides = false
    var drawn: Double
    var animatableData: Double { get { drawn } set { drawn = newValue } }
    func path(in rect: CGRect) -> Path { sweep.path(drawn, width: width, insides: insides) }
}

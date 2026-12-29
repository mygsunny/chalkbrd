import CoreGraphics
import Foundation

/// What somebody draws with. The colours only tell one thing from another; what is made of the rainbow is always drawn anew.
nonisolated enum HandInk: String, Codable, CaseIterable {
    case blue, teal, green, yellow, orange, red, pink, purple, gray, rainbow
    var color: LessonColor? { LessonColor(rawValue: rawValue) }
}

/// A line somebody drew on the page with a stick of chalk, in the places of the page: 0 to 1 across and to `Pad.height` down.
nonisolated struct HandLine: Codable, Equatable, Identifiable {
    var id = UUID()
    /// The line it is a piece of, once the eraser went through it.
    var origin: UUID?
    var ink: HandInk
    var points: [CGPoint]
    /// The line as it was drawn, by which all its pieces are known.
    var root: UUID { origin ?? id }
    /// How wide the chalk writes.
    static let width = 0.0075
    var box: CGRect { points.dropFirst().reduce(CGRect(origin: points.first ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) } }

    /// What an eraser leaves of it that was rubbed from `a` to `b`: nothing, the line itself, or its pieces. Nil: it was not touched.
    func rubbed(from a: CGPoint, to b: CGPoint, half: CGSize) -> [HandLine]? {
        let near = CGRect(origin: a, size: .zero).union(CGRect(origin: b, size: .zero)).insetBy(dx: -half.width - Self.width / 2, dy: -half.height - Self.width / 2)
        guard box.insetBy(dx: -0.0001, dy: -0.0001).intersects(near) else { return nil }
        // Close enough together that the edge of the eraser is seen where it was.
        let fine = HandShape.dense(points, step: 0.004), way = HandShape.dense([a, b], step: min(half.width, half.height) / 2)
        func isGone(_ p: CGPoint) -> Bool { near.contains(p) && way.contains { abs($0.x - p.x) <= half.width && abs($0.y - p.y) <= half.height } }
        let gone = fine.map(isGone)
        guard gone.contains(true) else { return nil }
        var out: [HandLine] = [], run: [CGPoint] = []
        func close() { if run.count > 1 { out.append(HandLine(origin: root, ink: ink, points: HandShape.simple(run))) }; run = [] }
        for (p, g) in zip(fine, gone) { if g { close() } else { run.append(p) } }
        close()
        return out
    }
}

/// What becomes of a drawing by hand: it stays as it is, it is polished and still the same drawing, or it is a new picture of what it shows.
nonisolated enum HandMode: String, Codable, CaseIterable {
    case asIs, reference, generate
    var title: String { switch self { case .asIs: "As it is"; case .reference: "Polish"; case .generate: "Generate" } }
    var detail: String {
        switch self {
        case .asIs: "It stays the chalk drawing it is, until you say something about it."
        case .reference: "Your own drawing is the reference: it comes to life with a few touch-ups, also when you say nothing."
        case .generate: "What you drew is drawn anew in the style of the board, in the same place, also when you say nothing."
        }
    }
}

/// The edge of the screen where the chalk and the eraser wait while the keys are held.
nonisolated enum TrayPlace: String, Codable, CaseIterable { case left, right, top, bottom; var title: String { rawValue.capitalized } }

/// What somebody pointed at and drew while they said something.
nonisolated struct Spot: Equatable {
    /// The rings drawn around something, and the ways shown by a line of the gray chalk.
    var rings: [[CGPoint]] = [], ways: [[CGPoint]] = []
    /// What was drawn with the coloured chalk.
    var lines: [HandLine] = []
    /// Where the eraser went: what is asked to go lies there.
    var rubs: [[CGPoint]] = []
    /// The chalk in the hand while it was said. Then nothing finished is taken away, only what that chalk drew; with the pointer or the eraser it is.
    var chalk: HandInk?
    var mode = HandMode.reference
    /// The page it was all done on.
    var page: UUID?
    /// What was made meanwhile of lines that are meant: these steps.
    var made: [Int] = []
    var isEmpty: Bool { rings.isEmpty && ways.isEmpty && lines.isEmpty && rubs.isEmpty }
    /// All of it, with a little around it.
    static let margin = 0.025
    var box: CGRect {
        let page = CGRect(x: 0, y: 0, width: 1, height: Pad.height)
        return (rings + ways + rubs + lines.map(\.points)).reduce(CGRect.null) { $0.union(HandLine(ink: .blue, points: $1).box) }.insetBy(dx: -Self.margin, dy: -Self.margin).intersection(page)
    }
}

nonisolated enum HandShape {
    // MARK: Lines

    /// The same way with a point at least every `step`.
    static func dense(_ path: [CGPoint], step: Double) -> [CGPoint] {
        guard var last = path.first else { return [] }
        var out = [last]
        for p in path.dropFirst() {
            let n = min(400, max(1, Int((hypot(p.x - last.x, p.y - last.y) / max(0.0005, step)).rounded(.up))))
            for k in 1...n { let t = Double(k) / Double(n); out.append(CGPoint(x: last.x + (p.x - last.x) * t, y: last.y + (p.y - last.y) * t)) }
            last = p
        }
        return out
    }
    /// The same line with only the points it needs (Douglas and Peucker).
    static func simple(_ path: [CGPoint], within far: Double = 0.0016) -> [CGPoint] {
        guard path.count > 2 else { return path }
        var keep = Array(repeating: false, count: path.count), open = [(0, path.count - 1)]
        (keep[0], keep[path.count - 1]) = (true, true)
        while let (a, b) = open.popLast() {
            guard b > a + 1 else { continue }
            let p = path[a], q = path[b], l = hypot(q.x - p.x, q.y - p.y)
            var most = 0.0, at = a
            for i in a + 1..<b { let d = l < 1e-9 ? hypot(path[i].x - p.x, path[i].y - p.y) : abs((q.x - p.x) * (p.y - path[i].y) - (p.x - path[i].x) * (q.y - p.y)) / l; if d > most { (most, at) = (d, i) } }
            if most > far { keep[at] = true; open += [(a, at), (at, b)] }
        }
        return path.indices.filter { keep[$0] }.map { path[$0] }
    }
    static func length(_ path: [CGPoint]) -> Double { zip(path, path.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } }
    static func holds(_ ring: [CGPoint], _ p: CGPoint) -> Bool {
        var inside = false, j = ring.count - 1
        for i in ring.indices { if (ring[i].y > p.y) != (ring[j].y > p.y), p.x < (ring[j].x - ring[i].x) * (p.y - ring[i].y) / (ring[j].y - ring[i].y) + ring[i].x { inside.toggle() }; j = i }
        return inside
    }

    // MARK: Rings

    /// The loop the path has just closed, or nil: the newest step crosses an earlier part of the path, or comes back close to it. A loop is long and wide enough
    /// to be meant, and round enough to go around something: a line drawn back and forth, or an L there and back, is none.
    static func ring(_ path: [CGPoint], near: Double = 30, length least: Double = 180, side: Double = 60, within: Int = 900) -> [CGPoint]? {
        guard path.count > 8, let end = path.last else { return nil }
        let before = path[path.count - 2], first = max(0, path.count - within)
        var length = hypot(end.x - before.x, end.y - before.y)
        for i in stride(from: path.count - 3, through: first, by: -1) {
            length += hypot(path[i + 1].x - path[i].x, path[i + 1].y - path[i].y)
            guard length > least else { continue }
            if let x = crossing(path[i], path[i + 1], before, end) {
                let loop = [x] + Array(path[(i + 1)...(path.count - 2)]) + [x]
                if isRound(loop, side: side) { return loop }
            } else if hypot(path[i].x - end.x, path[i].y - end.y) < near {
                // Coming back close to where it began closes only a ring much wider than that gap: along a flat oval the pointer runs close beside its own track.
                let loop = Array(path[i...])
                if isRound(loop, side: side), shape(loop).short > 2 * near { return loop }
            }
        }
        return nil
    }
    private static func crossing(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> CGPoint? {
        let r = CGPoint(x: b.x - a.x, y: b.y - a.y), q = CGPoint(x: d.x - c.x, y: d.y - c.y), cross = r.x * q.y - r.y * q.x
        guard abs(cross) > 1e-9 else { return nil }
        let t = ((c.x - a.x) * q.y - (c.y - a.y) * q.x) / cross, u = ((c.x - a.x) * r.y - (c.y - a.y) * r.x) / cross
        return (0...1).contains(t) && (0...1).contains(u) ? CGPoint(x: a.x + t * r.x, y: a.y + t * r.y) : nil
    }
    /// A ring's size along its own long and short sides, even when drawn at a slant, and how much of that box it encloses.
    static func shape(_ loop: [CGPoint]) -> (long: Double, short: Double, fill: Double) {
        let n = Double(loop.count), mx = loop.reduce(0) { $0 + $1.x } / n, my = loop.reduce(0) { $0 + $1.y } / n
        var xx = 0.0, yy = 0.0, xy = 0.0
        for p in loop { (xx, yy, xy) = (xx + (p.x - mx) * (p.x - mx), yy + (p.y - my) * (p.y - my), xy + (p.x - mx) * (p.y - my)) }
        let angle = 0.5 * atan2(2 * xy, xx - yy), c = cos(angle), sn = sin(angle)
        var (a0, a1, b0, b1) = (Double.infinity, -Double.infinity, Double.infinity, -Double.infinity)
        for p in loop { let a = (p.x - mx) * c + (p.y - my) * sn, b = -(p.x - mx) * sn + (p.y - my) * c; (a0, a1, b0, b1) = (min(a0, a), max(a1, a), min(b0, b), max(b1, b)) }
        var twice = 0.0
        for k in loop.indices { let a = loop[k], b = loop[(k + 1) % loop.count]; twice += a.x * b.y - b.x * a.y }
        let long = max(a1 - a0, b1 - b0), short = min(a1 - a0, b1 - b0)
        return (long, short, long * short > 0 ? abs(twice) / 2 / (long * short) : 0)
    }
    private static func isRound(_ loop: [CGPoint], side: Double) -> Bool { let s = shape(loop); return s.long >= side && s.short >= 16 && s.fill >= 0.35 }
    /// A line of the gray chalk drawn with the button: a ring when its ends come near each other, else a way.
    static func isRing(_ path: [CGPoint], side: Double = 36) -> Bool {
        guard path.count > 5, let a = path.first, let b = path.last else { return false }
        let s = shape(path)
        return hypot(a.x - b.x, a.y - b.y) < max(24, s.long * 0.35) && isRound(path, side: side)
    }

    // MARK: Words

    /// "It jumps", "make him run": said of what was drawn a moment ago, without pointing at it.
    static func meansDrawing(_ words: String) -> Bool {
        words.contains(/\b(?:this|that|these|those|it|its|he|him|his|she|her|they|them|their|my|drawing|picture|drew)\b/.ignoresCase()) || words.contains(/这|那|它|他|她|画的|這|畫的/)
    }
    /// Later on only words that name the drawing itself mean it: "his friend" in a story does not.
    static func namesDrawing(_ words: String) -> Bool {
        words.contains(/\b(?:(?:my|this|that|the) (?:drawing|picture|sketch|doodle|chalk)|what I (?:drew|have drawn)|I drew|start over|start again|try again)\b/.ignoresCase()) || words.contains(/我画的|我畫的|这幅画|這幅畫|我的画|我的畫/)
    }
    /// What is asked for is that something goes: "delete the circle", "start over". Not when something else is to come in its place.
    static func asksAway(_ words: String) -> Bool {
        let w = words.lowercased().split { $0.isWhitespace || ",.!?;:，。！？".contains($0) }.joined(separator: " ")
        if w.contains(/\b(?:instead|replace|draw|make|put|add|turn|change|give)\b/) || w.contains(/换成|改成|画|換成|改成|畫/) && !w.contains(/重新画|重画|重新畫|重畫|画的|畫的|这幅画|這幅畫/) { return false }
        return w.contains(/^(?:oh |oops |no |okay |ok |please |can you |could you |now |just )*(?:remove|delete|erase|wipe|clear (?:this|that|it|the|my|all|everything)|take away|take .{1,30} away|get rid of|rub out|scrap|cancel)\b/) || w.contains(/\b(?:start over|start again|do over|try again)\b/) || w.contains(/擦掉|去掉|删掉|删除|刪掉|刪除|拿掉|清掉|重新画|重画|重新畫|重畫/)
    }
    /// The colours that are named, and whether all of it is meant.
    static func namedInks(_ words: String) -> (inks: Set<HandInk>, all: Bool) {
        let w = words.lowercased(), chinese: [(HandInk, String)] = [(.blue, "蓝"), (.blue, "藍"), (.green, "绿"), (.green, "綠"), (.yellow, "黄"), (.yellow, "黃"), (.orange, "橙"), (.red, "红"), (.red, "紅"), (.pink, "粉"), (.purple, "紫"), (.gray, "灰"), (.rainbow, "彩虹")]
        var out = Set(HandInk.allCases.filter { ink in w.split { !$0.isLetter }.contains { $0 == ink.rawValue || ink == .gray && $0 == "grey" } })
        for (ink, sign) in chinese where w.contains(sign) { out.insert(ink) }
        return (out, w.contains(/\b(?:all|everything|every)\b/) || w.contains(/全部|所有/))
    }
    /// Nothing is asked but that it goes: that needs no AI.
    static func meansAway(_ words: String) -> Bool {
        let w = words.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return w.wholeMatch(of: /(?:please |can you |could you |now )*(?:remove|delete|erase|wipe off|wipe|take away|get rid of|rub out) (?:this|that|it|these|those|them|him|her)(?: one| thing)?(?: please| now| away| off)*/) != nil
            || w.wholeMatch(of: /(?:请|請)?(?:把)?(?:这个|那个|它|这|那|這個|那個|这些|這些)?(?:擦掉|去掉|删掉|删除|刪掉|刪除|拿掉)(?:这个|那个|它|這個|那個)?(?:吧)?/) != nil
    }
}

extension BoardPage {
    /// Lines that were taken away come back, once.
    nonisolated mutating func lay(_ lines: [HandLine]) { let there = Set((ink ?? []).map(\.id)), new = lines.filter { !there.contains($0.id) }; if !new.isEmpty { ink = new + (ink ?? []) } }
    /// Something was made of these lines.
    nonisolated mutating func lift(_ lines: Set<UUID>) { let left = (ink ?? []).filter { !lines.contains($0.root) }; if left.count != ink?.count ?? 0 { ink = left.isEmpty ? nil : left } }
    /// What a ring goes around: the things that lie in it for the most part, from the back to the front. When it only goes around a part of something, that one thing.
    func ringed(_ ring: [CGPoint]) -> (whole: [LayerID], part: LayerID?) {
        let box = HandLine(ink: .blue, points: ring).box, all = layers.filter { !$0.isHidden }, items = items
        var whole: [LayerID] = []
        for l in all {
            guard l.box.intersects(box) || box.contains(l.box) else { continue }
            // By its lines, not by its box: a rainbow around a house is not in the ring around the house.
            let points = l.id.photo != nil ? Self.grid(l.box) : l.lines.flatMap { Self.grid(Self.room(items[$0])) }
            let share = Double(points.count { HandShape.holds(ring, $0) }) / Double(max(1, points.count))
            if share > 0.55 { whole.append(l.id) }
        }
        let c = CGPoint(x: box.midX, y: box.midY)
        return (whole, whole.isEmpty ? layer(at: c) ?? HandShape.dense(ring, step: 0.05).lazy.compactMap { p in layer(at: CGPoint(x: c.x + (p.x - c.x) * 0.5, y: c.y + (p.y - c.y) * 0.5)) }.first : nil)
    }
    private static func grid(_ r: CGRect) -> [CGPoint] { (0..<4).flatMap { i in (0..<4).map { j in CGPoint(x: r.minX + r.width * (0.125 + 0.25 * Double(i)), y: r.minY + r.height * (0.125 + 0.25 * Double(j))) } } }
    /// What the eraser went over: the things in front that it touched for a good part of its way, or went round. The meadow below them only when there was nothing else.
    func rubbed(_ ways: [[CGPoint]]) -> [LayerID] {
        var hits: [LayerID: Int] = [:], count = 0
        for way in ways {
            if way.count > 8, let a = way.first, let b = way.last, hypot(a.x - b.x, a.y - b.y) < 0.06, HandShape.shape(way).fill > 0.35 { for id in ringed(way).whole { hits[id, default: 0] += 1000 } }
            for p in HandShape.dense(way, step: 0.01) { count += 1; if let id = layer(at: p) { hits[id, default: 0] += 1 } }
        }
        let large = Set(layers.filter { $0.box.width > 0.85 }.map(\.id)), touched = hits.filter { $0.value >= max(1, min(6, count / 8)) }.map(\.key), small = touched.filter { !large.contains($0) }
        return small.isEmpty ? touched : small
    }
    /// Rubs over the lines drawn by hand. True when something went.
    @discardableResult nonisolated mutating func rub(from a: CGPoint, to b: CGPoint, half: CGSize) -> Bool {
        guard let old = ink else { return false }
        var isNew = false
        let now = old.flatMap { l -> [HandLine] in if let left = l.rubbed(from: a, to: b, half: half) { isNew = true; return left }; return [l] }
        if isNew { ink = now.isEmpty ? nil : now }
        return isNew
    }
}

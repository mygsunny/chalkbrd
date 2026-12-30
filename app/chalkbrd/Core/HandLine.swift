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
    /// All that was drawn with one colour while the keys were held once is one thing on the page, and the how many-eth it is. Nil: from before 2.13, all of those are one.
    var sheet: UUID?, number: Int?
    static let old = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))
    var onSheet: UUID { sheet ?? Self.old }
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
        func close() { if run.count > 1 { out.append(HandLine(origin: root, ink: ink, points: HandShape.simple(run), sheet: sheet, number: number)) }; run = [] }
        for (p, g) in zip(fine, gone) { if g { close() } else { run.append(p) } }
        close()
        return out
    }
}

/// What becomes of a drawing by hand: it stays as it is, it is polished and still the same drawing, or it is a new picture of what it shows.
nonisolated enum HandMode: String, Codable, CaseIterable {
    case asIs, reference, generate
    var title: String { switch self { case .asIs: "As is"; case .reference: "Polish"; case .generate: "Generate" } }
    var detail: String {
        switch self {
        case .asIs: "Your own drawing, just as you drew it. Say nothing, and it stays chalk; say what it is, and it comes to life in the very shape you gave it."
        case .reference: "Your drawing is the inspiration: its shapes and what is special about it stay, drawn better, and what went too far is put right."
        case .generate: "What you say is drawn anew in the style of the board. Your drawing only shows where it goes, never its shape."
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
    /// How far beside a ring or the way of the eraser a thing still counts, for the width of the page.
    var reach = HandShape.reach / 1040
    /// Drawn anew: these lines only say where, and their shape is told to nobody who could follow it.
    func isPlace(_ ink: HandInk) -> Bool { mode == .generate || ink == .rainbow }
    /// Nothing is drawn or circled now: by the words, what was drawn a while ago is meant.
    var isEarlier = false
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

    /// Nobody circles or rubs to the point: so many points of the window around the eraser count as well.
    static let reach = 32.0
    /// In the ring, or not farther from its line than that.
    static func holds(_ ring: [CGPoint], _ p: CGPoint, within far: Double) -> Bool {
        if holds(ring, p) { return true }
        guard far > 0, var a = ring.last else { return false }
        for b in ring {
            let x = b.x - a.x, y = b.y - a.y, l = x * x + y * y, t = l < 1e-12 ? 0 : min(1, max(0, ((p.x - a.x) * x + (p.y - a.y) * y) / l))
            if hypot(p.x - a.x - x * t, p.y - a.y - y * t) <= far { return true }
            a = b
        }
        return false
    }
    /// The end of a way that goes most of the way round something and was not closed: the newest part of it that does, closed. In points of the window.
    static func openRing(_ path: [CGPoint], side: Double = 60) -> [CGPoint]? {
        guard path.count > 8 else { return nil }
        // The way there is no part of it: the roundest one counts.
        var best: (ring: [CGPoint], fill: Double)?
        for first in stride(from: 0, to: path.count - 8, by: max(1, path.count / 40)) {
            let part = Array(path[first...]), s = shape(part)
            guard s.long >= side, s.short >= side * 0.4, s.fill >= 0.45 else { continue }
            // How far round it goes, seen from its middle. To and fro counts nothing.
            let c = CGPoint(x: part.reduce(0) { $0 + $1.x } / Double(part.count), y: part.reduce(0) { $0 + $1.y } / Double(part.count))
            var round = 0.0, way = 0.0, last = atan2(part[0].y - c.y, part[0].x - c.x)
            for p in part.dropFirst() { let a = atan2(p.y - c.y, p.x - c.x); var d = a - last; if d > .pi { d -= 2 * .pi }; if d < -.pi { d += 2 * .pi }; round += d; way += abs(d); last = a }
            // Always on in the same direction, and never through the middle: rubbing to and fro turns back.
            let b = HandLine(ink: .gray, points: part).box, far = part.map { hypot(($0.x - b.midX) / max(1, b.width), ($0.y - b.midY) / max(1, b.height)) }
            guard way < abs(round) * 1.12, far.min()! > far.max()! * 0.5 else { continue }
            if abs(round) >= 1.45 * .pi, abs(round) < 2.6 * .pi, s.fill > (best?.fill ?? 0) + 0.01 { best = (part, s.fill) }
        }
        return best?.ring
    }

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
    /// Said of the drawing that was clicked. "His friend" in a story is not.
    static func meansPicked(_ words: String) -> Bool { words.contains(/\b(?:this|that|it|him|her)\b/.ignoresCase()) || words.contains(/这|那|它|他|她|這/) || namesDrawing(words) }
    /// Said of several that were picked. "They walk home" in a story is not.
    static func meansPickedOnes(_ words: String) -> Bool { words.contains(/\b(?:these|those|them)\b/.ignoresCase()) || words.contains(/这些|那些|它们|他们|這些|那些|它們|他們/) || meansPicked(words) }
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
    /// The words say what it is: "a cat", "this is my dog". Not in "make it real", where only the drawing tells.
    static func saysWhat(_ words: String) -> Bool {
        let filler: Set<String> = ["a", "an", "the", "this", "that", "these", "those", "it", "its", "is", "are", "be", "here", "there", "make", "draw", "put", "do", "bring", "turn", "into", "to", "life", "real", "alive", "me", "my", "mine", "i", "you", "can", "could", "please", "now", "just", "like", "for", "in", "on", "of", "and", "up", "drawing", "picture", "sketch", "doodle", "one", "thing", "generate", "finish", "better", "nice", "nicer", "good", "beautiful", "pretty", "colorful", "colourful", "drew", "have", "drawn", "what", "see", "ok", "okay", "yes", "so", "with", "color", "colour", "colors", "colours", "come", "look", "looks", "really", "very", "again", "new"]
        if words.contains(where: { $0.unicodeScalars.allSatisfy { (0x3400...0x9fff).contains($0.value) } }) {
            return !words.filter { !"把这那个這個它变變成真的画畫一下请請帮幫我好看点點活起来來让讓里裡，。！？ ".contains($0) }.isEmpty
        }
        return words.lowercased().split { !$0.isLetter && $0 != "'" && $0 != "’" }.contains { !filler.contains(String($0)) }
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
    /// A thing is meant as a whole when about 70 % of what is seen of it lies in the ring, or not farther beside it than `reach`, a share of the page's width.
    func ringed(_ ring: [CGPoint], reach: Double = HandShape.reach / 1040) -> (whole: [LayerID], part: LayerID?) {
        let box = HandLine(ink: .blue, points: ring).box, all = layers.filter { !$0.isHidden && $0.id.ink == nil && $0.id.photo.map { p in photos.first { $0.id == p }?.isPage != true } != false }, items = items
        var whole: [LayerID] = []
        for l in all {
            guard l.box.intersects(box) || box.contains(l.box) else { continue }
            // By its shape, not by its box: a rainbow around a house is not in the ring around the house, and the empty corners beside a banana are no part of it.
            let step = max(0.004, max(l.box.width, l.box.height) / 16), points = l.id.photo != nil ? Self.grid(l.box) : l.lines.flatMap { Self.seen(items[$0], step: step) }, all = Double(max(1, points.count))
            let inside = Double(points.count { HandShape.holds(ring, $0) }) / all
            // What only lies close beside the ring is not meant.
            if inside > 0.55 || inside > 0.35 && Double(points.count { HandShape.holds(ring, $0, within: reach) }) / all >= 0.7 { whole.append(l.id) }
        }
        let c = CGPoint(x: box.midX, y: box.midY)
        return (whole, whole.isEmpty ? layer(at: c) ?? HandShape.dense(ring, step: 0.05).lazy.compactMap { p in layer(at: CGPoint(x: c.x + (p.x - c.x) * 0.5, y: c.y + (p.y - c.y) * 0.5)) }.first : nil)
    }
    /// Points all over what is seen of a line: over the inside of a shape, else along it.
    static func seen(_ i: PadItem, step: Double) -> [CGPoint] {
        let way: [CGPoint], r = room(i)
        switch i.shape {
        case .line(let p, _, let closed, let smooth): way = smooth && p.count > 2 ? Brush.curve(p, closed: closed) : p
        case .box(_, true): way = (0..<24).map { let a = Double($0) / 12 * .pi; return CGPoint(x: r.midX + r.width / 2 * cos(a), y: r.midY + r.height / 2 * sin(a)) }
        case .box, .many, .text: return grid(r)
        }
        guard i.isArea else { return HandShape.dense(way, step: step) }
        var out: [CGPoint] = []
        for x in stride(from: r.minX + step / 2, to: r.maxX, by: step) { for y in stride(from: r.minY + step / 2, to: r.maxY, by: step) { let p = CGPoint(x: x, y: y); if HandShape.holds(way, p) { out.append(p) } } }
        return out.isEmpty ? HandShape.dense(way, step: step) : out
    }
    static func grid(_ r: CGRect) -> [CGPoint] { (0..<4).flatMap { i in (0..<4).map { j in CGPoint(x: r.minX + r.width * (0.125 + 0.25 * Double(i)), y: r.minY + r.height * (0.125 + 0.25 * Double(j))) } } }
    /// What the eraser went over: the things in front that it touched for a good part of its way, or went round. The meadow below them only when there was nothing else.
    func rubbed(_ ways: [[CGPoint]], reach: Double = HandShape.reach / 1040) -> [LayerID] {
        var hits: [LayerID: Int] = [:], count = 0
        for way in ways {
            if way.count > 8, let a = way.first, let b = way.last, hypot(a.x - b.x, a.y - b.y) < 0.06, HandShape.shape(way).fill > 0.35 { for id in ringed(way, reach: reach).whole { hits[id, default: 0] += 1000 } }
            for p in HandShape.dense(way, step: 0.01) { count += 1; if let id = close(to: p, reach) { hits[id, default: 0] += 1 } }
        }
        let large = backdrop, touched = hits.filter { $0.value >= max(1, min(6, count / 8)) }.map(\.key), small = touched.filter { !large.contains($0) }
        return small.isEmpty ? touched : small
    }
    /// The meadow, the sky: what goes over the whole page.
    private var backdrop: Set<LayerID> { Set(layers.filter { $0.box.width > 0.85 }.map(\.id)) }
    func isBackdrop(_ id: LayerID) -> Bool { backdrop.contains(id) }
    /// What lies there; else what lies close beside it, as the eraser is larger than its middle.
    private func close(to p: CGPoint, _ reach: Double) -> LayerID? {
        let here = layer(at: p), large = backdrop
        if let here, !large.contains(here) { return here }
        for far in [reach / 2, reach] { for k in 0..<8 { let a = Double(k) / 4 * .pi; if let id = layer(at: CGPoint(x: p.x + far * cos(a), y: p.y + far * sin(a))), !large.contains(id) { return id } } }
        return here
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

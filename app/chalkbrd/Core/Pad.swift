import Foundation

/// What a sheet is drawn on: the cream paper, or dark blue where the picture is of a night.
nonisolated enum PaperTone: String, Codable, CaseIterable {
    case light, night
    /// The dark board of the blackboard style. Only a style brings it, never the AI.
    case board
    var isDark: Bool { self != .light }
    /// What an answer can ask for.
    static let asked: [PaperTone] = [.light, .night]
}

/// One stroke on the notepad. Positions run from 0 to 1 across the page and from 0 to `Pad.height` down it.
nonisolated struct PadItem: Codable, Equatable {
    enum Shape: Codable, Equatable {
        /// A few words. `at` is the middle of their left edge, or their centre.
        case text(at: CGPoint, centred: Bool, big: Bool)
        /// A coloured box with words in it.
        case box(CGRect, round: Bool)
        /// An arrow, a line, or with `closed` the outline of something.
        case line([CGPoint], tip: Bool, closed: Bool, smooth: Bool)
        /// Many small pieces that are one stroke, such as the windows of a tower.
        case many(Repeat)
    }
    var shape: Shape
    var text = ""
    /// Nil is the ink, or grey for what matters less.
    var color: LessonColor?
    var isQuiet = false
    /// Filled with its full colour instead of a pale one, because the picture or the person asks for it. Nil for pale, also in what was saved before.
    var strong: Bool?
    /// Of an art that paints in its own way: with what.
    var paint: Paint?
    /// The part of a character it belongs to, which turns by itself.
    var limb: Limb?
    var face: Face?
    /// While it sits or holds something: how it was drawn.
    var seated: Seated?
    /// What it was drawn on: ink is black on cream and white on night paper, and stays so when the paper turns. A black cat is no white one at night, and a face keeps its eyes.
    var inkedOn: PaperTone?
    /// Of a picture that is asked for: what is drawn behind it does not show through its pale colour. Nil in explanations, where a zone of cold air lies over
    /// the fridge and both are seen, and in what was saved before.
    var solid: Bool?
    /// Part of a chart: it stays exactly where it is, and words get no more than this width.
    var room: Double?
    /// How wide its words really are, where that is known; otherwise it is guessed from the letters. Nil in what was saved before.
    var measured: Double?
    /// The figures of the chart that begins with this, as they came.
    var chart: String?
    /// Any piece of a chart, its axes and lines as well.
    var isChart = false
    /// Draws nothing: wipes off the strokes of its sheet with these numbers, which a change made wrong.
    var erases: [Int]?
    var isEraser: Bool { erases != nil }
    /// Draws nothing and wipes nothing: from here on its sheet has this paper.
    var paper: PaperTone?
    /// The line it is another copy of, moved, in another colour or only a piece of it: it lies in the same layer and belongs to the same step.
    var replaces: Int?
    /// How far it was moved from there.
    var moved: CGPoint?
    /// How many times as large it became with that.
    var grown: Double?
    /// How far words, a box with words or many small things are turned, clockwise, in radians. Everything else is turned point by point.
    var turn: Double?
    /// How many times as large as usual its words are written, or as thick its lines are drawn. Words that have it stay exactly where they were put.
    var size: Double?
    /// It was copied: a second sign beside the first is no correction of it, and a second chart does not take the place of the other.
    var isApart: Bool?
    /// What the answer wants done to lines that are there, until the lesson has worked it out on the sheet. Never kept.
    struct Change: Codable, Equatable {
        var steps: [Int], items: [Int]
        /// To the right and down. Nil when only the colour changes, or when it is wiped off.
        var by: CGPoint?
        var color: LessonColor?
        var isQuiet = false, strong = false
        /// In an art with colours of its own.
        var tint: Int?, tintName = ""
        var wipes = false
    }
    var change: Change?
    /// The same line further on, or in another colour.
    func copy(of number: Int, by: CGPoint?) -> PadItem {
        var out = self
        out.replaces = number
        guard let by else { return out }
        func on(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + by.x, y: p.y + by.y) }
        out.moved = by
        if let p = limb?.pivot { out.limb?.pivot = on(p) }
        if let p = face?.pivot { out.face?.pivot = on(p) }
        switch shape {
        case .text(let at, let centred, let big): out.shape = .text(at: on(at), centred: centred, big: big)
        case .box(let r, let round): out.shape = .box(r.offsetBy(dx: by.x, dy: by.y), round: round)
        case .line(let path, let tip, let closed, let smooth): out.shape = .line(path.map(on), tip: tip, closed: closed, smooth: smooth)
        case .many(let r): out.shape = .many(r.moved(by))
        }
        return seated == nil ? out : out.reseated(self, 1, on) { $0.copy(of: number, by: by) }
    }
    /// The same in another size, around a point: how a character is carried over to another page. What it was to its old page is forgotten.
    func scaled(_ k: Double, around c: CGPoint, by: CGPoint) -> PadItem { mapped(k) { CGPoint(x: c.x + ($0.x - c.x) * k + by.x, y: c.y + ($0.y - c.y) * k + by.y) } }
    /// `keepsTrace`: it still is a copy of the line it was.
    func mapped(_ k: Double, keepsTrace: Bool = false, _ on: (CGPoint) -> CGPoint) -> PadItem {
        var out = self
        // A broad brush is broader when what it painted is made larger.
        if let s = paint?.size { out.paint?.size = s * k }
        if let s = size { out.size = s * k; out.measured = measured.map { $0 * k } }
        if let p = limb?.pivot { out.limb?.pivot = on(p) }
        if let p = face?.pivot { out.face?.pivot = on(p) }
        if !keepsTrace { (out.replaces, out.moved, out.erases, out.grown) = (nil, nil, nil, nil) }
        switch shape {
        case .text(let at, let centred, let big): out.shape = .text(at: on(at), centred: centred, big: big)
        case .box(let r, let round): let o = on(r.origin), e = on(CGPoint(x: r.maxX, y: r.maxY)); out.shape = .box(CGRect(x: o.x, y: o.y, width: max(0.002, e.x - o.x), height: max(0.002, e.y - o.y)), round: round)
        case .line(let path, let tip, let closed, let smooth): out.shape = .line(path.map(on), tip: tip, closed: closed, smooth: smooth)
        case .many(let r): out.shape = .many(r.scaled(k, on))
        }
        return seated == nil ? out : out.reseated(self, k, on) { $0.mapped(k, on) }
    }
    /// The room it takes, of words only where they stand.
    var bounds: CGRect {
        switch shape {
        case .text(let at, _, _): CGRect(origin: at, size: .zero)
        case .box(let r, _): r.turned(turn, about: r.middle)
        case .many(let r): if let turn { CGRect.around(r.area.map { [m = r.bounds.middle] p in p.turned(turn, about: m) }) } else { r.bounds }
        case .line(let path, _, _, _): path.dropFirst().reduce(CGRect(origin: path.first ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
        }
    }
    /// The colour in the words the AI uses.
    var ink: String { if let p = paint { return p.name + (p.other.map { " to " + (p.otherName ?? String(format: "#%06x", $0)) } ?? "") + (p.manner.map { " \($0)" } ?? "") }; return (strong == true ? "strong " : "") + (color?.rawValue ?? (isQuiet ? "gray" : "ink")) }
    /// The colour alone, to tell which lines of a thing have the same one.
    var hue: String { paint?.name ?? color?.rawValue ?? (isQuiet ? "gray" : "ink") }
    /// A colour as the AI writes it, "strong " before it for a full one. Any other word is the ink, and not `isKnown`.
    static func pen(_ v: Any?) -> (color: LessonColor?, isQuiet: Bool, strong: Bool, isKnown: Bool) {
        let word = v as? String ?? "", strong = word.hasPrefix("strong "), name = strong ? String(word.dropFirst(7)) : word, color = LessonColor(rawValue: name)
        return (color, name == "gray", strong, color != nil || ["ink", "gray"].contains(name))
    }
    /// It has an inside that can be filled.
    var isArea: Bool { switch shape { case .line(_, _, let closed, _): closed; case .box: true; case .many(let r): r.isArea; case .text: false } }

    init(shape: Shape, text: String, color: LessonColor?, isQuiet: Bool, room: Double? = nil) { (self.shape, self.text, self.color, self.isQuiet, self.room) = (shape, text, color, isQuiet, room) }
    /// What one entry of the answer draws, which for a chart is a lot.
    /// `body` is the filled shape written before it, which a repeat without an area of its own fills.
    /// `art`: the colours and ways of its own.
    @MainActor static func all(_ m: [String: Any], in body: PadItem? = nil, art: ArtGuide?) -> [PadItem] {
        guard let art, m["k"] as? String != "chart", m["k"] as? String != "t" else { return all(m, in: body) }
        func hex(_ v: Any?) -> Int? { (v as? String).flatMap { Paint.hex($0, art.colors) } }
        var plain = m
        let isRecolor = m["k"] as? String == "recolor"
        plain[isRecolor ? "color" : "c"] = "ink"
        let tint = hex(m[isRecolor ? "color" : "c"]), name = Words.clean(m[isRecolor ? "color" : "c"], 24)
        if isRecolor, tint == nil { return [] }
        var out = all(plain, in: body)
        for i in out.indices {
            if var change = out[i].change { if isRecolor { (change.tint, change.tintName) = (tint, name); out[i].change = change }; continue }
            guard !out[i].isEraser else { continue }
            var paint = Paint(tint: tint ?? art.colors.first?.hex ?? 0x555555, name: tint == nil ? art.colors.first?.name ?? "#555555" : name)
            paint.other = hex(m["d"])
            if paint.other != nil, !art.colors.isEmpty { paint.otherName = Words.clean(m["d"], 24) }
            // A caption or what somebody says is longer than a name.
            if !out[i].text.isEmpty { out[i].text = Words.clean(m["t"], 90) }
            if let manner = m["m"] as? String, art.manners.contains(manner) { paint.manner = manner }
            if let size = (m["s"] as? NSNumber)?.doubleValue, size.isFinite, size > 0 { paint.size = min(1000, size) }
            (out[i].paint, out[i].color, out[i].isQuiet, out[i].strong) = (paint, Paint.chalk(paint.tint), false, nil)
        }
        return out
    }
    @MainActor static func all(_ m: [String: Any], in body: PadItem? = nil) -> [PadItem] {
        if let r = Repeat(m, in: body) { 
            let pen = pen(m["c"])
            var item = PadItem(shape: .many(r), text: "", color: pen.color, isQuiet: pen.isQuiet)
            item.strong = pen.strong && item.isArea ? true : nil
            return [item]
        }
        guard m["k"] as? String == "chart" else { return PadItem(spelled(m)).map { [$0] } ?? [] }
        var out = Chart(m)?.items ?? []
        for i in out.indices { out[i].isChart = true }
        if !out.isEmpty { out[0].chart = (try? JSONSerialization.data(withJSONObject: m, options: [.sortedKeys, .withoutEscapingSlashes])).map { String(decoding: $0, as: UTF8.self) } }
        return out
    }
    /// The short form in which a picture that is asked for is written, in the words of the long one: "l", "b" and "t" with their places as one flat list.
    static func spelled(_ m: [String: Any]) -> [String: Any] {
        let f = m["f"] as? String ?? "", c = m["c"] ?? "ink"
        switch m["k"] as? String {
        case "l": return ["k": "line", "path": pairs(m["p"]), "closed": f.hasPrefix("c"), "tip": f.hasPrefix("a"), "smooth": f.hasSuffix("s"), "color": c]
        case "b": return ["k": "box", "box": m["p"] ?? [], "shape": f, "text": "", "color": c]
        case "w": return ["k": "box", "box": m["p"] ?? [], "shape": "rect", "text": m["t"] ?? "", "color": c]
        case "t": return ["k": "text", "at": m["p"] ?? [], "align": f == "left" ? "left" : "center", "size": f == "big" ? "big" : "normal", "text": m["t"] ?? "", "color": "ink"]
        default: return m
        }
    }
    /// An odd number at the end has no partner and goes.
    private static func pairs(_ v: Any?) -> [[Any]] { let n = v as? [Any] ?? []; return stride(from: 0, to: n.count - 1, by: 2).map { [n[$0], n[$0 + 1]] } }
    /// Whether an entry was meant to be a filled shape, also when nothing came of it: what is said to fill it must not fill the one before.
    static func isBody(_ m: [String: Any]) -> Bool {
        switch m["k"] as? String {
        case "l": (m["f"] as? String)?.hasPrefix("c") == true
        case "line": m["closed"] as? Bool == true
        case "b", "w", "box": true
        default: false
        }
    }
    /// A filled shape that something can fill.
    var isBody: Bool { switch shape { case .line(_, _, let closed, _): closed; case .box: !isChart; case .text, .many: false } }
    /// In the numbers the AI draws with. A chart is told as a whole.
    var described: String? {
        guard !isEraser else { return nil }
        func n(_ v: CGFloat) -> String { String(Int((v * Pad.scale).rounded())) }
        let corners = Self.corners, slope = turn.map { " turned \(Int(($0 * 180 / .pi).rounded())) degrees clockwise" } ?? ""
        if let chart { return "chart " + chart.prefix(700) }
        guard !isChart else { return nil }
        switch shape {
        case .text(let at, let centred, _): return "text \(centred ? "centre" : "left") [\(n(at.x)),\(n(at.y))] \(ink) \"\(text)\"" + slope
        case .box(let r, let round): return "\(round ? "oval" : "rect") box \(corners(r)) \(ink)" + (text.isEmpty ? "" : " \"\(text)\"") + slope
        case .many(let r): return "\(r.described) in \(corners(r.bounds)) \(ink)" + slope
        case .line(let path, let tip, let closed, _):
            guard let a = path.first, let b = path.last else { return nil }
            if closed { return "filled shape in \(corners(bounds)) \(ink)" }
            return "\(tip ? "arrow" : "line") [\(n(a.x)),\(n(a.y))] to [\(n(b.x)),\(n(b.y))]\(path.count > 2 ? " within \(corners(bounds))" : "") \(ink)"
        }
    }

    static func corners(_ r: CGRect) -> String { "[" + [r.minX, r.minY, r.maxX, r.maxY].map { String(Int(($0 * Pad.scale).rounded())) }.joined(separator: ",") + "]" }

    /// Dots or squares typed as words, for holes or lamps: they never lie where those are drawn, and look like dirt on the sheet.
    static func isDots(_ text: String) -> Bool {
        let seen = text.unicodeScalars.filter { !$0.properties.isWhitespace && $0.value != 0xFE0E && $0.value != 0xFE0F }
        return !seen.isEmpty && seen.allSatisfy { "■□▢▣▪▫◻◼◽◾●○◦◉◯•·∙⋅⬛⬜⚫⚪⬤.".unicodeScalars.contains($0) }
    }
    /// Only what is well formed counts, and nothing lies beside the page.
    init?(_ m: [String: Any]) {
        func point(_ v: Any?) -> CGPoint? {
            let n = (v as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
            return n.count == 2 ? CGPoint(x: min(1, max(0, n[0] / Pad.scale)), y: min(Pad.height, max(0, n[1] / Pad.scale))) : nil
        }
        let pen = Self.pen(m["color"])
        (color, isQuiet) = (pen.color, pen.isQuiet)
        text = Words.clean(m["text"], 40)
        if Self.isDots(text) { text = "" }
        switch m["k"] as? String {
        case "text":
            guard let at = point(m["at"]), !text.isEmpty else { return nil }
            shape = .text(at: at, centred: m["align"] as? String != "left", big: m["size"] as? String == "big")
        case "box":
            guard let b = m["box"] as? [Any], b.count == 4, let p = point(Array(b[0...1])), let q = point(Array(b[2...3])) else { return nil }
            let r = CGRect(x: min(p.x, q.x), y: min(p.y, q.y), width: abs(p.x - q.x), height: abs(p.y - q.y))
            // Small empty boxes are details of a drawing, such as windows; boxes with words need room for them.
            // The eye of a small child is a dot of two units: nothing that was drawn is thrown away for being small.
            let least = text.isEmpty ? 0.0006 : 0.015
            guard r.width > least, r.height > least else { return nil }
            shape = .box(r, round: m["shape"] as? String == "oval")
        case "erase", "move", "recolor":
            func numbers(_ key: String) -> [Int] { Array((m[key] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue }.filter { $0 >= 0 }.prefix(200)) }
            var change = Change(steps: numbers("steps"), items: numbers("items"))
            guard !change.steps.isEmpty || !change.items.isEmpty else { return nil }
            switch m["k"] as? String {
            case "move":
                let by = (m["by"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { min(1, max(-1, $0 / Pad.scale)) }
                guard by.count == 2, by.contains(where: { abs($0) > 0.002 }) else { return nil }
                change.by = CGPoint(x: by[0], y: by[1])
            case "recolor":
                guard pen.isKnown else { return nil }
                (change.color, change.isQuiet, change.strong) = (color, isQuiet, pen.strong)
            default: change.wipes = true
            }
            (erases, self.change, text, color, isQuiet) = (change.wipes ? change.items : [], change, "", nil, false)
            shape = .line([.zero, .zero], tip: false, closed: false, smooth: false)
        case "paper":
            guard let tone = (m["to"] as? String).flatMap(PaperTone.init), PaperTone.asked.contains(tone) else { return nil }
            (erases, paper, text, color, isQuiet) = ([], tone, "", nil, false)
            shape = .line([.zero, .zero], tip: false, closed: false, smooth: false)
        case "line":
            let path = (m["path"] as? [Any] ?? []).prefix(DrawingStyle.mostPoints).compactMap(point)
            let length = zip(path, path.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
            // Short lines are details too, such as shading.
            guard path.count > 1, length > 0.0006 else { return nil }
            let closed = m["closed"] as? Bool ?? false && path.count > 2
            shape = .line(path, tip: m["tip"] as? Bool ?? false && !closed, closed: closed, smooth: m["smooth"] as? Bool ?? false)
        default: return nil
        }
        strong = pen.strong && isArea ? true : nil
    }
    init(paper: PaperTone) {
        self.init(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        (erases, self.paper) = ([], paper)
    }
    /// Words that stand for themselves, not in a box and not on a chart.
    var isWriting: Bool { if case .text = shape { room == nil } else { false } }
}

/// Where everything on a page ends up. The AI guesses how wide words are, so they are moved here until they can be read.
nonisolated enum Pad {
    /// The height of the page when it is 1 wide.
    nonisolated static let height = 0.625
    /// How many points wide a page is laid out, whatever size it is shown at: so a name sits at the same place on the board, in the strip and in the PDF.
    nonisolated static let wide: CGFloat = 600
    /// The AI writes places from 0 to this across the page, and as far down as the page is high.
    nonisolated static let scale = 1000.0
    /// The strip at the top that belongs to the title.
    nonisolated static let head = 0.064
    static let names = 26

    /// A sheet is there to be looked at: what one answer writes on it holds at most `names` new names, enough for every region of a map, and hardly any without a drawing.
    /// When there are too many, loose remarks go, the grey ones first. The rows and columns of a table all keep their names, or a bar would stand there without one.
    static func drawn(_ new: [PadItem], after old: [PadItem]) -> [PadItem] {
        let all = old + new, names = all.contains { !$0.isWriting && !$0.isEraser } ? names : 1
        let room = names - old.count { $0.isWriting && $0.replaces == nil }, words = new.indices.filter { new[$0].isWriting }
        guard words.count > room else { return new }
        let fixed = names == 1 ? [] : words.filter { isInTable(new[$0], among: all) }
        let loose = words.filter { !fixed.contains($0) }.sorted { (new[$0].isQuiet ? 1 : 0, $0) < (new[$1].isQuiet ? 1 : 0, $1) }
        let kept = Set(fixed + loose.prefix(max(0, room - fixed.count)))
        return new.indices.filter { !new[$0].isWriting || kept.contains($0) }.map { new[$0] }
    }
    /// Names in a line below or beside at least two others.
    private static func isInTable(_ item: PadItem, among all: [PadItem]) -> Bool {
        guard case .text(let at, let centred, _) = item.shape else { return false }
        let near = 0.012, others = all.compactMap { o -> (p: CGPoint, isAlike: Bool)? in if o.isWriting, case .text(let p, let c, _) = o.shape { (p, c == centred) } else { nil } }
        return others.count { $0.isAlike && abs($0.p.x - at.x) < near && abs($0.p.y - at.y) > 0.03 } > 1 || others.count { abs($0.p.y - at.y) < near && abs($0.p.x - at.x) > 0.04 } > 1
    }

    /// The shapes of a step in a picture that is asked for, which hide what is behind them. Glass, water in it, fog, light and shadow are named as such
    /// and stay see-through, in the colours such things have; so does a zone or a circle that a later answer lays over the picture.
    static func solid(_ items: [PadItem], named name: String?) -> [PadItem] {
        let isSheer = isSheer(name ?? "")
        return items.map { item in
            guard item.isArea, !item.isChart, !item.isEraser, item.replaces == nil else { return item }
            if isSheer, item.strong != true, ![.orange, .green, .purple, .pink].contains(item.color) { return item }
            var out = item
            out.solid = true
            return out
        }
    }
    /// The thing itself must be such, not only be called after it: a glass of water, but no water tower, hot air balloon or bowl of fruit (水果).
    static func isSheer(_ name: String) -> Bool {
        let words = name.lowercased().split { !$0.isLetter }.map(String.init)
        if !glass.isDisjoint(with: words) || ["玻璃", "鱼缸", "魚缸"].contains(where: name.contains) { return true }
        if name.split(whereSeparator: { "和与與、，及".contains($0) }).contains(where: { part in sheerHan.contains { part.trimmingCharacters(in: .whitespaces).hasSuffix($0) } }) { return true }
        // Each thing up to where it is: "shadow under the cat" is a shadow.
        return words.split(separator: "and").contains { part in
            let thing = part.prefix { !places.contains($0) }, last = thing.last { !manners.contains($0) }
            return last.map { sheer.contains($0) } == true && !(last == "light" && thing.contains { ["street", "traffic"].contains($0) })
        }
    }
    private static let glass: Set = ["glass", "aquarium", "fishbowl", "jar", "bulb", "windshield"]
    private static let sheer: Set = ["water", "fog", "mist", "haze", "smoke", "steam", "rain", "air", "heat", "cold", "warmth", "glow", "light", "beam", "beams", "rays", "shadow", "shadows", "shade", "reflection", "reflections", "zone", "area", "circle", "ring", "highlight", "bubble", "bubbles"]
    private static let places: Set = ["of", "in", "on", "over", "under", "around", "behind", "from", "with", "at", "through", "inside", "above", "below"]
    private static let manners: Set = ["surface", "level", "layer", "flow", "drops", "ripples", "waves", "cone"]
    private static let sheerHan = ["水", "水面", "雾", "霧", "烟", "煙", "雨", "空气", "空氣", "光", "光线", "光線", "影", "影子", "区域", "區域", "圆圈", "圓圈"]

    /// The paper of a sheet: what the last change of it that is `shown` says. One that comes before anything is drawn holds from the first moment, so that no cream sheet turns dark under the first line.
    static func paper(_ items: [PadItem], shown: (Int) -> Bool = { _ in true }, base: PaperTone? = nil) -> PaperTone {
        let first = items.firstIndex { !$0.isEraser } ?? items.count
        return items.indices.last { items[$0].paper != nil && ($0 < first || shown($0)) }.flatMap { items[$0].paper } ?? base ?? .light
    }

    /// What is drawn again in the same place takes the place of what was there: for each stroke the later one it makes way for.
    static func replaced(_ items: [PadItem]) -> [Int: Int] {
        var out: [Int: Int] = [:]
        // A sheet has one chart. All of the old one goes as soon as the new one begins.
        if !items.contains(where: { $0.isChart && $0.isApart == true }) {
            if let new = items.lastIndex(where: { $0.chart != nil }) { for i in 0..<new where items[i].isChart { out[i] = new } }
        } else {
            // With copies on it there are several: a chart that is given again takes the place of the one it lies on.
            let starts = items.indices.filter { items[$0].chart != nil }
            func all(_ s: Int) -> [Int] { let end = items.indices.first { $0 > s && (!items[$0].isChart || items[$0].chart != nil) } ?? items.count; return Array(s..<end) }
            func room(_ s: Int) -> CGRect { all(s).reduce(CGRect.null) { $0.union(items[$1].bounds) } }
            for new in starts.dropFirst() where items[new].isApart != true {
                let own = room(new), there = starts.filter { $0 < new && out[$0] == nil }
                func over(_ s: Int) -> Double { let i = room(s).intersection(own); return i.isNull ? 0 : i.width * i.height }
                if let old = there.max(by: { over($0) < over($1) }) { for i in all(old) { out[i] = new } }
            }
        }
        // What was only moved there replaces nothing: two boxes that change places both stay.
        for (j, new) in items.enumerated() where !new.isChart && !new.text.isEmpty && new.replaces == nil && new.isApart != true {
            for (i, old) in items.prefix(j).enumerated() where !old.isChart && !old.text.isEmpty && out[i] == nil {
                switch (old.shape, new.shape) {
                case (.box(let a, _), .box(let b, _)):
                    let i2 = a.intersection(b)
                    if !i2.isNull, i2.width * i2.height > 0.6 * (a.width * a.height + b.width * b.height - i2.width * i2.height) { out[i] = j }
                case (.text(let a, let c, _), .text(let b, let d, _)): if c == d, hypot(a.x - b.x, a.y - b.y) < 0.02 { out[i] = j }
                default: break
                }
            }
        }
        // Wiped off on purpose: a change that makes these strokes wrong. What was replaced already stays replaced by what came first,
        // and a chart goes as a whole: its pieces follow its first one.
        for (j, new) in items.enumerated() {
            for i in new.erases ?? [] where i < j && !items[i].isEraser {
                var k = i
                repeat {
                    out[k] = min(out[k] ?? j, j)
                    k += 1
                } while items[i].chart != nil && k < j && items[k].isChart && items[k].chart == nil
            }
        }
        return out
    }

    /// The first line each one is a copy of, or itself: in this order they lie on each other. A sky that is made darker stays behind the towers.
    static func layers(_ items: [PadItem]) -> [Int] {
        var out: [Int] = []
        for (i, item) in items.enumerated() { out.append(item.replaces.flatMap { out.indices.contains($0) ? out[$0] : nil } ?? i) }
        return out
    }
    /// The filled shape a repeat lies on: the one it fills, or the last one below that holds all of its part.
    static func body(of i: Int, in items: [PadItem], without gone: [Int: Int] = [:]) -> Int? {
        guard case .many(let r) = items[i].shape else { return nil }
        let layers = layers(items), b = r.bounds, near = 1e-6
        return items.indices.filter { j in
            guard layers[j] < layers[i], gone[j] == nil, items[j].isBody else { return false }
            let o = items[j].bounds
            return r.fills ? max(abs(o.minX - b.minX), abs(o.minY - b.minY), abs(o.maxX - b.maxX), abs(o.maxY - b.maxY)) < near : o.insetBy(dx: -near, dy: -near).contains(b)
        }.max { layers[$0] < layers[$1] }
    }
    /// What each line from `first` on waits for, though its stick is free: every colour has its own, so ears would float in the window before there is a head.
    /// A repeat waits for what it lies on. In a picture that is asked for every line does, for the topmost earlier shape that it mostly lies or stands on; and a shape
    /// that hides what is behind it waits for what it covers, or a stick would draw where nothing is seen. Only earlier lines are waited for, so it always goes on.
    static func grounds(_ items: [PadItem], from first: Int = 0) -> [Int: Set<Int>] {
        var out = bases(items, from: first)
        // An outline that is a line of its own comes before the colour inside, though it lies on top of it: the only later line that is waited for.
        for (i, j) in rims(items, from: first) { out[j] = (out[i] ?? []).subtracting([j]); out[i, default: []].insert(j) }
        return out
    }
    /// A filled shape without an outline of its own, and the closed line around it that comes soon after.
    static func rims(_ items: [PadItem], from first: Int = 0) -> [Int: Int] {
        var out: [Int: Int] = [:]
        for i in items.indices.dropFirst(first) where items[i].isArea && ["crayon", "flat", "soft"].contains(items[i].paint?.manner) && !items[i].isEraser {
            let b = items[i].bounds
            out[i] = items.indices.dropFirst(i + 1).prefix(3).first { j in
                guard ["pen", "line"].contains(items[j].paint?.manner), !items[j].isEraser, items[j].replaces == nil else { return false }
                let c = items[j].bounds
                return abs(b.minX - c.minX) < 0.008 && abs(b.maxX - c.maxX) < 0.008 && abs(b.minY - c.minY) < 0.008 && abs(b.maxY - c.maxY) < 0.008
            }
        }
        return out
    }
    private static func bases(_ items: [PadItem], from first: Int) -> [Int: Set<Int>] {
        var out: [Int: Set<Int>] = [:]
        // A shape that is moved below a repeat only later comes after it, though it lies in a lower layer.
        for i in items.indices.dropFirst(first) { if let b = body(of: i, in: items), b < i { out[i] = [b] } }
        guard items.contains(where: { $0.solid == true }) else { return out }
        let layers = layers(items), gone = replaced(items), outlines = items.map { $0.solid == true && $0.isBody ? outline($0) : nil }, traces = items.map(trace), rooms = outlines.map { $0.map(bounds) }
        func holds(_ j: Int, _ p: CGPoint) -> Bool {
            guard let o = outlines[j], let r = rooms[j], r.insetBy(dx: -0.01, dy: -0.01).contains(p) else { return false }
            if Repeat.holds(o, p) { return true }
            // What runs along its very edge lies on it too.
            let x = r.midX - p.x, y = r.midY - p.y, far = max(0.006, hypot(x, y))
            return Repeat.holds(o, CGPoint(x: p.x + x / far * 0.006, y: p.y + y / far * 0.006))
        }
        func lies(_ i: Int, on j: Int) -> Bool { !traces[i].isEmpty && traces[i].count { holds(j, $0) } * 2 > traces[i].count }
        // With its lowest points: a spire on its tower, an antenna on a roof.
        func stands(_ i: Int, on j: Int) -> Bool {
            guard !items[i].isWriting, let low = traces[i].map(\.y).max() else { return false }
            let feet = traces[i].filter { $0.y > low - 0.003 }
            return feet.count { holds(j, $0) || holds(j, CGPoint(x: $0.x, y: $0.y + 0.012)) } * 2 > feet.count
        }
        let isDrawn = { (i: Int) in !items[i].isEraser && items[i].replaces == nil }
        for i in items.indices.dropFirst(first) where isDrawn(i) {
            let before = items.indices.prefix(i).filter { !items[$0].isEraser && gone[$0].map { $0 > i } != false }
            if let ground = before.filter({ outlines[$0] != nil && (lies(i, on: $0) || stands(i, on: $0)) }).max(by: { layers[$0] < layers[$1] }) { out[i, default: []].insert(ground) }
            if outlines[i] != nil { out[i, default: []].formUnion(before.filter { !items[$0].isWriting && lies($0, on: i) }) }
        }
        return out
    }
    /// What is drawn on a body, such as a face, is drawn on something light, also at night: it keeps its dark lines there, while on the bare paper of a night they are white.
    /// `there` is what lies below.
    static func lit(_ new: [PadItem], over there: [PadItem]) -> [PadItem] {
        var out = new, bodies: [(outline: [CGPoint], room: CGRect)] = []
        let gone = replaced(there + new)
        func add(_ item: PadItem) { if item.solid == true, item.isBody, let o = outline(item) { bodies.append((o, bounds(o).insetBy(dx: -0.004, dy: -0.004))) } }
        for (i, item) in there.enumerated() where gone[i].map({ $0 >= there.count + new.count }) != false { add(item) }
        for i in out.indices {
            let item = out[i]
            guard !item.isEraser, item.inkedOn == nil else { add(item); continue }
            let way = trace(item)
            if !way.isEmpty, bodies.contains(where: { b in way.count { b.room.contains($0) && Repeat.holds(b.outline, $0) } * 10 > way.count * 7 }) { out[i].inkedOn = .light }
            add(item)
        }
        return out
    }
    /// The edge of a filled shape as it is drawn.
    private static func outline(_ item: PadItem) -> [CGPoint]? {
        switch item.shape {
        case .box(let r, let round): round ? Brush.curve(Brush.oval(r), closed: true) : Repeat.corners(r)
        case .line(let path, _, true, let smooth): smooth && path.count > 2 ? Brush.curve(path, closed: true) : path
        default: nil
        }
    }
    private static func bounds(_ o: [CGPoint]) -> CGRect { o.dropFirst().reduce(CGRect(origin: o.first ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) } }
    /// Points along a line, evenly apart; along the edge of what a repeat fills; of words only where they stand.
    private static func trace(_ item: PadItem) -> [CGPoint] {
        let way: [CGPoint]
        switch item.shape {
        case .text(let at, _, _): return [at]
        case .many(let r): way = r.area + r.area.prefix(1)
        case .line(let path, _, false, let smooth): way = smooth && path.count > 2 ? Brush.curve(path, closed: false) : path
        default: let o = outline(item) ?? []; way = o + o.prefix(1)
        }
        let all = Double(Brush.length(way)), step = max(0.001, all / 32)
        var out = Array(way.prefix(1)), left = step
        for (a, b) in zip(way, way.dropFirst()) {
            let d = Double(hypot(b.x - a.x, b.y - a.y))
            while left <= d, d > 0 { out.append(CGPoint(x: a.x + (b.x - a.x) * left / d, y: a.y + (b.y - a.y) * left / d)); left += step }
            left -= d
        }
        return out
    }
    /// The lines from the lowest to the topmost. Names lie on top of everything: a shape that is drawn later must not cover one.
    static func order(_ items: [PadItem]) -> [Int] {
        let layers = layers(items)
        return items.indices.sorted { (items[$0].isWriting ? 1 : 0, layers[$0], $0) < (items[$1].isWriting ? 1 : 0, layers[$1], $1) }
    }

    /// An erased line that ran through several parts, of which a change redraws only one: the pieces nothing new is drawn over stay.
    /// Nil when it goes as a whole: nothing new lies near it, or all of it is drawn again.
    static func rest(of old: PadItem, beside new: [PadItem]) -> [PadItem]? {
        guard case .line(let path, let tip, let closed, let smooth) = old.shape, !closed, path.count > 2, !old.isChart else { return nil }
        let near = 0.04
        func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double {
            let d = CGPoint(x: b.x - a.x, y: b.y - a.y), l = d.x * d.x + d.y * d.y
            let t = l == 0 ? 0 : max(0, min(1, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / l))
            return hypot(p.x - a.x - t * d.x, p.y - a.y - t * d.y)
        }
        let edges: [(CGPoint, CGPoint)] = new.flatMap { item -> [(CGPoint, CGPoint)] in
            guard !item.isEraser, !item.isWriting else { return [] }
            switch item.shape {
            case .line(let p, _, let closed, _): return Array(zip(p, p.dropFirst())) + (closed && p.count > 2 ? [(p.last!, p.first!)] : [])
            case .box(let r, _):
                let c = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
                return (0..<4).map { (c[$0], c[($0 + 1) % 4]) }
            // What fills a shape draws no edge again.
            case .text, .many: return []
            }
        }
        guard !edges.isEmpty else { return nil }
        // A piece is drawn again when most of it lies close to what is new.
        let redrawn = zip(path, path.dropFirst()).map { a, b in
            (1...5).filter { i in
                let t = Double(i) / 6, p = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                return edges.contains { distance(p, $0.0, $0.1) < near }
            }.count >= 3
        }
        guard redrawn.contains(true), redrawn.contains(false) else { return nil }
        var out: [PadItem] = [], run: [CGPoint] = []
        func close() {
            if run.count > 1 { var item = old; item.erases = nil; item.seated = nil; item.shape = .line(run, tip: tip && run.last == path.last, closed: false, smooth: smooth); out.append(item) }
            run = []
        }
        for (i, gone) in redrawn.enumerated() {
            if gone { close(); continue }
            if run.isEmpty { run = [path[i]] }
            run.append(path[i + 1])
        }
        close()
        return out
    }

    static func font(_ big: Bool, _ item: PadItem? = nil) -> CGFloat { (big ? 20 : 15) * CGFloat(item?.size ?? 1) }
    @MainActor static func width(_ text: String, _ size: CGFloat) -> CGFloat { let wide = Handwriting.shared.wide; return text.unicodeScalars.reduce(4) { $0 + ($1.value > 0x2e80 ? size * 1.06 * wide.han : size * 0.56 * wide.latin) } }

    static func isSign(_ text: String) -> Bool { text.count == 1 && !text.contains { $0.isLetter || $0.isNumber } }
    /// The frame of every text and box, in points on a page this wide. Earlier ones never move when later ones come.
    @MainActor static func frames(_ items: [PadItem], width: CGFloat, letters: ArtLetters? = nil) -> [CGRect?] {
        func wide(_ text: String, _ size: CGFloat) -> CGFloat { letters?.width(text, size) ?? Self.width(text, size) }
        func tall(_ text: String) -> CGFloat { letters?.scale ?? CGFloat(Handwriting.shared.tall(text)) }
        let page = CGRect(x: 2, y: 2, width: width - 4, height: width * height - 4)
        // A place that was given up is free for what comes then.
        let gone = replaced(items)
        var all: [(CGRect, Int)] = [], inks: [(CGRect, Int)] = [], marked: [(CGRect, Int, Double)] = [], out: [CGRect?] = []
        // An arrow that was wiped off is in nobody's way any more.
        var lines: [(CGRect, Double)] { marked.compactMap { r, i, w in gone[i].map { $0 <= out.count } == true ? nil : (r, w) } }
        var taken: [CGRect] { all.compactMap { r, i in gone[i].map { $0 <= out.count } == true ? nil : r } }
        var homes: [(outline: [CGPoint], frame: CGRect)] = []
        func inside(_ r: CGRect) -> CGRect { CGRect(x: min(max(page.minX, r.minX), max(page.minX, page.maxX - r.width)), y: min(max(page.minY, r.minY), max(page.minY, page.maxY - r.height)), width: r.width, height: r.height) }
        // Words on words cannot be read; words across a thin line can. Lines of writing may come as close as their empty edges let them.
        func shared(_ r: CGRect) -> CGFloat { taken.reduce(0) { let i = $1.intersection(r); return $0 + (i.isNull || i.height < 4 ? 0 : i.width * i.height * 6) } + lines.reduce(0) { let i = $1.0.intersection(r); return $0 + (i.isNull ? 0 : i.width * i.height * $1.1) } }
        for item in items {
            if item.isEraser { out.append(nil); continue }
            switch item.shape {
            // Words lie on top of it.
            case .many: out.append(nil)
            case .line(let path, let tip, let closed, _):
                // Words may lie inside an outline, but not on an arrow.
                if !closed { let at = out.count; marked += zip(path, path.dropFirst()).flatMap { a, b in
                    // A curve of many short pieces is no more in the way than a straight line as long.
                    let parts = min(12, max(1, Int(hypot(b.x - a.x, b.y - a.y) * width / 4)))
                    return (0...parts).map { let t = Double($0) / Double(parts); return CGRect(x: (a.x + (b.x - a.x) * t) * width - 3, y: (a.y + (b.y - a.y) * t) * width - 3, width: 6, height: 6) } }.map { ($0, at, tip ? 1 : 0.3) } }
                if closed, path.count > 2, gone[out.count] == nil {
                    let o = path.map { CGPoint(x: $0.x * width, y: $0.y * width) }, x = o.map(\.x), y = o.map(\.y)
                    homes.append((o, CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!)))
                }
                out.append(nil)
            case .box(let b, _):
                // Tall enough for one line, also when it was drawn flatter.
                let r = CGRect(x: b.minX * width, y: b.minY * width, width: b.width * width, height: b.height * width)
                let f = item.room != nil || item.turn != nil || item.text.isEmpty && !page.insetBy(dx: -6, dy: -6).contains(r) ? r : inside(r.insetBy(dx: 0, dy: min(0, (r.height - (item.text.isEmpty ? 4 : 24 * CGFloat(item.size ?? 1))) / 2)))
                // Empty boxes are containers and pictures of things: words may lie on them.
                if !item.text.isEmpty {
                    all.append((f, out.count))
                    let w = min(f.width, wide(item.text, font(false, item))), h = min(f.height, font(false, item) * 1.4)
                    inks.append((CGRect(x: f.midX - w / 2, y: f.midY - h / 2, width: w, height: h), out.count))
                }
                out.append(f)
            case .text(let at, let centred, let big) where item.turn != nil || item.size != nil:
                // Turned by hand it stays exactly where it was put.
                let w = min(item.measured.map { $0 * width } ?? wide(item.text, font(big, item)), item.room.map { $0 * width } ?? .infinity), h = font(big, item) * 1.4 * tall(item.text), f = CGRect(x: at.x * width - (centred ? w / 2 : 0), y: at.y * width - h / 2, width: w, height: h), room = f.turned(item.turn, about: CGPoint(x: at.x * width, y: at.y * width))
                all.append((room, out.count))
                inks.append((room, out.count))
                out.append(f)
            case .text(let at, let centred, let big):
                if let room = item.room {
                    let w = min(wide(item.text, font(big, item)), room * width), h = font(big, item) * 1.4 * tall(item.text)
                    let f = inside(CGRect(x: at.x * width - (centred ? w / 2 : 0), y: at.y * width - h / 2, width: w, height: h))
                    all.append((f, out.count))
                    inks.append((f, out.count))
                    out.append(f)
                    continue
                }
                let size = font(big, item), w = min(page.width, wide(item.text, size)), h = size * 1.4 * tall(item.text), x = at.x * width - (centred ? w / 2 : 0), y = at.y * width - h / 2
                // A plus, a minus or another sign alone says what is right beside it: it stays exactly there, and takes only the room of its ink.
                if isSign(item.text) {
                    let side = size * 0.55, ink = { (r: CGRect) in CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side) }
                    let own = inside(CGRect(x: x, y: y, width: w, height: h)), spots = [0, 1, -1, 2, -2].map { own.offsetBy(dx: 0, dy: CGFloat($0) * side * 1.2) }.filter { page.contains(ink($0)) }
                    // In a box with a name only the name is in its way.
                    let words = inks.compactMap { r, i in gone[i].map { $0 <= out.count } == true ? nil : r }
                    let best = spots.first { s in !words.contains { $0.intersects(ink(s)) } } ?? own
                    all.append((ink(best), out.count))
                    inks.append((ink(best), out.count))
                    out.append(best)
                    continue
                }
                let steps: [CGPoint] = [0, 1, -1, 2, -2, 3, -3].map { CGPoint(x: 0, y: CGFloat($0) * h * 0.6) } + [1, -1].map { CGPoint(x: CGFloat($0) * w * 0.6, y: 0) }
                let places = steps.map { inside(CGRect(x: x + $0.x, y: y + $0.y, width: w, height: h)) }
                // In a full drawing there is no place without a line: then a name stays beside what it names rather than going far for a little less.
                // A name written into an area, such as a lake on a map, belongs to it: it rather lies across a wave than beside the lake. The innermost area counts that has room for it.
                let own = CGPoint(x: x + w / 2, y: y + h / 2), fits = homes.filter { $0.frame.width > w * 0.7 && $0.frame.height > h && Repeat.holds($0.outline, own) }
                let home = fits.min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }?.outline
                func leaves(_ r: CGRect) -> CGFloat {
                    guard let home else { return 0 }
                    // Its written width is a guess on the wide side, so the ends count a little inside it.
                    return CGFloat([0.15, 0.3, 0.5, 0.7, 0.85].count { !Repeat.holds(home, CGPoint(x: r.minX + w * $0, y: r.midY)) }) * 130
                }
                let costs = places.enumerated().map { n, r -> CGFloat in shared(r) + leaves(r) + [0, 40, 41, 120, 121, 240, 241, 42, 43][n] }
                let best = places[costs.indices.min { costs[$0] < costs[$1] }!]
                all.append((best, out.count))
                inks.append((best, out.count))
                out.append(best)
            }
        }
        return out
    }
}

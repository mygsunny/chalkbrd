import AppKit

/// How to use the app, as a page like any other: every picture, every line of words and every chalk on it is a thing that can be taken hold of.
/// It fills a page that has nothing on it. Such a page still counts as empty, and is blank again with the first thing that is said, typed or drawn.
struct GuideLook {
    var style: DrawingStyle, keys: [(symbol: String, name: String)], showsKeys: Bool, isGrid: Bool
    /// The pages and the layers come when the pointer is at an edge.
    var opensAtEdges = true
    /// Pens that are about as thick share one, as they show the same drawing.
    var name: String { "\(style.isArt || style == .chalk ? style.rawValue : style.weight > 2 ? "thick pens" : "pens") \(showsKeys ? keys.map(\.name).joined(separator: "+") : "-")\(isGrid ? " grid" : "")\(opensAtEdges ? "" : " closed")\(style.isArt ? "" : " \(Handwriting.shared.english) \(Handwriting.shared.englishSize)")" }

    private static func read(_ name: String) -> [String: BoardPage] { Bundle.main.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([String: BoardPage].self, from: $0) } ?? [:] }
    static var pictures = read("guide")
    /// The same four as each art draws them: what a pen drew would be black in most of them.
    static var artPictures = read("guide-arts")
    /// Its places are counted so many to the width of the page.
    private static let wide = 1040.0
    private var ink: Int { style.isDarkGround ? 0xF6F6F2 : 0x26262A }
    /// Where the button for the microphone finds room.
    static let button = CGPoint(x: 0.5, y: 485 / wide)

    /// One of the keys to hold, as on the keyboard: the middle and the width of it, in shares of the width of the page.
    nonisolated struct Cap: Codable, Equatable, Hashable { var symbol: String, name: String, at: CGPoint, width: Double, size: Double }
    /// The line with the keys: they look the same in every style and stay where they are, only the words beside them are things on the page.
    var row: (caps: [Cap], words: [(text: String, x: Double)], size: Double) {
        guard showsKeys else { return ([], [], 0) }
        let gap = 9.0, rest = "and, while you hold them:", usual = 0.8 * Self.larger(style)
        func own(_ k: (symbol: String, name: String)) -> Double { (k.symbol == k.name ? 0 : Double(NSAttributedString(string: k.symbol, attributes: [.font: NSFont.systemFont(ofSize: 19, weight: .semibold)]).size().width) + 7) + Double(Handwriting.shared.written(k.name, 20).size().width) + 28 }
        func all(_ s: Double) -> [Double] { [long("Hold", usual * s)] + keys.map { own($0) * Self.key * s } + [long(rest, usual * s)] }
        let much = all(1).reduce(0, +) + gap * Double(keys.count + 1), s = min(1, 900 / much), w = all(s)
        var x = 520 - (w.reduce(0, +) + gap * Double(keys.count + 1)) / 2, middles: [Double] = []
        for v in w { middles.append(x + v / 2); x += v + gap }
        return (keys.enumerated().map { i, k in Cap(symbol: k.symbol, name: k.name, at: CGPoint(x: middles[i + 1] / Self.wide, y: 150 / Self.wide), width: w[i + 1] / Self.wide, size: Self.key * s / Self.wide) }, [("Hold", middles[0]), (rest, middles[middles.count - 1])], usual * s)
    }
    private static let key = 0.835
    /// Letters of the pens are fitted into the height of their line, and are that much smaller than asked for.
    private static func larger(_ style: DrawingStyle) -> Double {
        guard !style.isArt else { return 1 }
        let hand = Handwriting.shared, f = hand.font(100, han: false, bold: true)
        return max(1, Double(f.ascender - f.descender + f.leading) / 100 / hand.englishSize / 1.4)
    }
    /// How wide words are in the letters of this style, in the places of the guide.
    private func long(_ text: String, _ size: Double) -> Double { Double(style.art.map { $0.letters.width(text, 15 * size) - 5 } ?? Handwriting.shared.written(text, 15 * size / Self.larger(style)).size().width) / Pad.wide * Self.wide }

    /// `from`: the numbers of its steps go down from here. They are below zero, so that they are never those of something drawn.
    func steps(from first: Int) -> [Step] {
        var out: [Step] = [], number = first
        func add(_ name: String, _ sketch: [PadItem], drawn: Original? = nil) { var s = Step(id: number); (s.name, s.sketch, s.drawn) = (name, sketch, drawn); number -= 1; out.append(s) }
        func words(_ text: String, _ x: Double, _ y: Double, _ size: Double, quiet: Bool = false) -> PadItem { var i = PadItem(shape: .text(at: at(x, y), centred: true, big: false), text: text, color: nil, isQuiet: quiet); i.size = size; if isPen { i.measured = (long(text, size) * 1.04 + 5) / Self.wide }; return i }
        // The arts have letters and lines of their own; with a pen everything is as fine as it was written by hand, and with chalk its stick is the measure.
        let big = Self.larger(style), isPen = !style.isArt
        func fine(_ art: Double, _ chalk: Double, _ pen: Double) -> Double { isPen ? style == .chalk ? chalk : style.weight > 2 ? pen / 1.6 : pen : art }
        func size(_ v: Double) -> Double { v * big }
        /// As large as asked for, or as there is room.
        func fitted(_ text: String, _ size: Double, _ room: Double) -> Double { size * min(1, room / max(1, long(text, size))) }
        func picture(_ name: String, _ title: String, _ x: Double, _ y: Double, high: Double, drawn: [HandLine]? = nil) {
            guard let page = (style.isArt ? Self.artPictures["\(style.rawValue).\(name)"] : nil) ?? Self.pictures[name] else { return }
            let box = page.layers.reduce(CGRect.null) { $0.union($1.box) }, k = high / Self.wide / max(0.01, box.height), c = box.middle, to = at(x, y), root = number, all = page.steps.filter { !$0.sketch.isEmpty }
            var n = 0
            for var s in all {
                let whole = s.id
                s.sketch = s.sketch.map { i in defer { n += 1 }; var i = i; if i.limb == nil, !style.isArt || Self.artPictures["\(style.rawValue).\(name)"] == nil { Self.joints(name, n, &i) }; i = i.mapped(k) { CGPoint(x: to.x + ($0.x - c.x) * k, y: to.y + ($0.y - c.y) * k) }; i.size = k * (isPen ? 1 : 1.35); return i }
                (s.id, s.on, s.name, s.say, s.by, s.tile) = (number, whole == all[0].id ? nil : root, title, "", nil, nil)
                number -= 1
                out.append(s)
            }
            if let drawn, let i = out.firstIndex(where: { $0.id == root }) { var p = BoardPage(); p.steps = out.filter { $0.id == root || $0.on == root }; out[i].drawn = Original(lines: drawn, box: p.layers.first?.box ?? .null, faces: out[i].faces) }
        }
        add("Title", [words("What shall we draw?", 520, 90, size(1.33))])
        let row = row
        for w in row.words { add(w.text == "Hold" ? "Hold" : "While you hold them", [words(w.text, w.x, 150, row.size)]) }
        func bubble(_ text: String, _ left: Double, _ y: Double) { let s = size(0.6), w = long(text, s) + (isPen ? 20 : 26); add("Speech bubble", plate(text, left + w / 2, y, w, 31, s, round: 14, tail: true)) }
        func arrow(_ x: Double, _ y: Double) { add("Arrow", [tip([at(x - 16, y + 2), at(x, y - 5), at(x + 16, y + 1)], fine(0.5, 0.3, 0.62))]) }
        func label(_ text: String, _ x: Double) { add("Words", [words(text, x, 347, fitted(text, size(0.75), 250))]) }
        if style.takesHand {
            picture("kid", "Kid", 178, 268, high: 92)
            bubble("A cat, please!", 156, 196)
            arrow(243, 267)
            picture("cat", "Cat", 309, 256, high: 111)
            label("Say it", 253)
            // In an art it stays chalk; the pens draw it as a child would.
            if style.isArt { picture("friend", "Chalk figure", 446, 254, high: 114, drawn: figure(446, 254, 114)) } else {
                let parts: [(Limb.Kind, Int)?] = [(.head, 1), nil, (.arm, 1), (.leg, 1), (.leg, 2)], lines = figure(446, 254, 114), neck = lines[1].points[0], hip = lines[1].points[1], arms = lines[2].points
                func blue(_ p: [CGPoint], _ part: (Limb.Kind, Int)?, _ pivot: CGPoint, smooth: Bool = false) -> PadItem { var i = PadItem(shape: .line(p, tip: false, closed: false, smooth: smooth), text: "", color: .blue, isQuiet: false); i.size = fine(1, 0.46, 1.1); i.limb = part.map { Limb(kind: $0.0, number: $0.1, pivot: pivot) }; return i }
                add("Chalk figure", [blue(lines[0].points, parts[0], neck, smooth: true), blue(lines[1].points, nil, neck), blue([arms[1], arms[0]], (.arm, 1), arms[1]), blue([arms[1], arms[2]], (.arm, 2), arms[1]), blue(lines[3].points, parts[3], hip), blue(lines[4].points, parts[4], hip)])
            }
            stick("Blue chalk", 503, 279, 58, 15, -50, [0x3C96E6])
            arrow(519, 234)
            picture("friend", "Friend", 583, 255, high: 117, drawn: figure(583, 255, 117))
            label("Draw it", 519)
            picture("cat", "Little cat", 716, 271, high: 80)
            var ring = PadItem(shape: .line((0...24).map { let a = Double($0) / 24 * 2 * .pi - 2; return at(716 + (48 + 1.4 * sin(a * 3)) * cos(a), 268 + (47 + 1.8 * cos(a * 2)) * sin(a)) }, tip: false, closed: false, smooth: true), text: "", color: .blue, isQuiet: false)
            ring = tinted(ring, 0x1E8CFF); ring.size = fine(0.8, 0.46, 1.1)
            // Its full blue, without the darker rim of something filled.
            if isPen { ring.strong = nil }
            add("Ring of the eraser", [ring])
            bubble("Make it a dog!", 688, 196)
            eraser("Eraser", 766, 313, 40, 16, -14)
            arrow(789, 269)
            picture("dog", "Dog", 852, 260, high: 109)
            label("Circle it with the eraser", 786)
            // Three tools with what they do, beside each other.
            let tools = [("Click a chalk to change color", 48.0), ("The rainbow makes something new", 48), ("The eraser also deletes", 42)], near = 10.0
            let much = tools.reduce(0) { $0 + long($1.0, size(0.62)) + $1.1 + near } + 56, small = size(0.62) * min(1, (960 - 3 * near - 138 - 56) / (much - 3 * near - 138 - 56)), apart = 28.0
            var x = 520 - (tools.reduce(0) { $0 + long($1.0, small) + $1.1 + near } + 2 * apart) / 2
            for (i, tool) in tools.enumerated() {
                let c = x + tool.1 / 2, w = long(tool.0, small)
                switch i {
                case 0: stick("Yellow chalk", c, 390, 48, 13, 0, [0xF2C63C])
                case 1: stick("Rainbow chalk", c, 390, 48, 13, 0, [0xE24A4A, 0xF08A32, 0xF4CE46, 0x5DB85C, 0x3F8FE0, 0x8B5BC8])
                default: eraser("Eraser", c, 390, 42, 16, 0)
                }
                add("Words", [words(tool.0, x + tool.1 + near + w / 2, 390, small)])
                x += tool.1 + near + w + apart
            }
        } else {
            // Oil is only asked for in words.
            picture("kid", "Kid", 300, 268, high: 92)
            bubble("A cat, please!", 278, 196)
            arrow(365, 267)
            picture("cat", "Cat", 431, 256, high: 111)
            label("Say it", 375)
            picture("cat", "Little cat", 620, 266, high: 90)
            bubble("Make it a dog!", 598, 196)
            arrow(687, 267)
            picture("dog", "Dog", 752, 258, high: 109)
            label("Change it", 686)
        }
        let last = isGrid ? "Six scenes fit on this page. Tell them one after another." : showsKeys ? "Let go, and it comes to life. Tap the keys once to tell a whole story, and again when you are done." : "Click the microphone below and tell a story, or type it."
        add("Words", [words(last, 520, 433, fitted(last, size(0.64), 960))])
        // Inside of the frame that some arts have around the page.
        let edge = [.comic, .glass, .blueprint, .cutPaper].contains(style) ? 0.036 * Self.wide : 14
        func side(_ title: String, _ what: String, isLeft: Bool) {
            let small = fitted(what, size(0.5), 330), a = long(title, size(0.76)) / 2, b = long(what, small) / 2
            func x(_ v: Double) -> Double { isLeft ? edge + v : Self.wide - edge - v }
            add(title, [tip([at(x(72), 512), at(x(34), 494), at(x(1), 503)], fine(0.5, 0.36, 0.75)), words(title, x(a), 537, size(0.76)), words(what, x(b), 563, small, quiet: true)])
        }
        if opensAtEdges {
            side("Your pages", "All of them: move the mouse here", isLeft: true)
            side("Layers", "All things on the page: move the mouse here", isLeft: false)
        }
        let low = edge > 20 ? -20.0 : 0
        add("Or type it", [words("Or type it", 520, 563 + low, size(0.76)), words("The text prompt: move the mouse here", 520, 588 + low, size(0.5), quiet: true), tip([at(515, 602 + low), at(524, 617 + low), at(521, 636 + low)], fine(0.5, 0.36, 0.75))])
        return out

        // MARK: What it is made of
        /// Words with a line round them, as what somebody says. An art has boxes of its own.
        func plate(_ text: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ size: Double, round r: Double, tail: Bool = false) -> [PadItem] {
            let l = x - w / 2, u = y - h / 2, o = l + w, d = u + h, foot = [at(l + 34, d), at(l + 16, d + 12), at(l + 20, d)]
            // Some paint a box without a line round it, which is not seen on their paper.
            if style.isArt, ![.anime, .chibi, .inkBrush, .pixel].contains(style) {
                var box = tinted(PadItem(shape: .box(area(x, y, w, h), round: false), text: text, color: nil, isQuiet: false), style.isDarkGround ? 0xF6F6F2 : 0xFFFFFF)
                box.size = size
                // Below its box, which covers the seam.
                var point = tinted(PadItem(shape: .line([at(l + 38, d - 4), at(l + 16, d + 12), at(l + 18, d - 4)], tip: false, closed: true, smooth: false), text: "", color: nil, isQuiet: false), style.isDarkGround ? 0xF6F6F2 : 0xFFFFFF)
                point.size = 0.5
                return tail ? [point, box] : [box]
            }
            func turn(_ cx: Double, _ cy: Double, _ from: Double) -> [CGPoint] { (0...5).map { let a = (from + Double($0) * 18) * .pi / 180; return at(cx + r * cos(a), cy + r * sin(a)) } }
            var line = PadItem(shape: .line((tail ? [foot[2]] : [at(l + w / 2, d)]) + turn(l + r, d - r, 90) + turn(l + r, u + r, 180) + turn(o - r, u + r, 270) + turn(o - r, d - r, 0) + (tail ? foot : [at(l + w / 2, d)]), tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
            line.size = fine(0.4, 0.26, 0.6)
            if style.isArt { line = tinted(line, ink) }
            return [line, words(text, x, y, size)]
        }
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x / Self.wide, y: y / Self.wide) }
        func area(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: (x - w / 2) / Self.wide, y: (y - h / 2) / Self.wide, width: w / Self.wide, height: h / Self.wide) }
        func tip(_ p: [CGPoint], _ thick: Double) -> PadItem { var i = PadItem(shape: .line(p, tip: true, closed: false, smooth: true), text: "", color: nil, isQuiet: false); i.size = thick; if style.isArt { i = tinted(i, ink); if style == .clay { i.paint?.size = 4 } }; return i }
        func tinted(_ i: PadItem, _ hex: Int) -> PadItem {
            var i = i
            let c = Shade(hex: hex)
            if let art = style.art { let near = art.guide.colors.min { Shade(hex: $0.hex).distance(c) < Shade(hex: $1.hex).distance(c) }; i.paint = Paint(tint: near?.hex ?? hex, name: near?.name ?? String(format: "#%06X", hex)) }
            (i.solid, i.strong) = (true, true)
            return i
        }
        func slab(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ degrees: Double, _ from: Double, _ to: Double, _ hex: Int, _ color: LessonColor?, by: CGPoint = .zero) -> PadItem {
            let a = degrees * .pi / 180, c = at(x, y), p = [(from, -0.5), (to, -0.5), (to, 0.5), (from, 0.5)].map { u, v in at(x + (u - 0.5) * w + by.x, y + v * h + by.y).turned(a, about: c) }
            var i = tinted(PadItem(shape: .line(p, tip: false, closed: true, smooth: false), text: "", color: color, isQuiet: false), hex)
            i.size = fine(0.45, 0.28, 0.6)
            return i
        }
        func stick(_ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ degrees: Double, _ colours: [Int]) {
            let names: [Int: LessonColor] = [0x3C96E6: .blue, 0xF2C63C: .yellow, 0xE24A4A: .red, 0xF08A32: .orange, 0xF4CE46: .yellow, 0x5DB85C: .green, 0x3F8FE0: .blue, 0x8B5BC8: .purple], n = Double(colours.count)
            guard isPen else { return add(name, colours.enumerated().map { i, c in slab(x, y, w, h, degrees, Double(i) / n, Double(i + 1) / n, c, names[c]) }) }
            // With round ends, as the chalks at the edge of the screen are.
            let a = degrees * .pi / 180, c = at(x, y), r = h / 2
            func end(_ cx: Double, _ from: Double) -> [CGPoint] { (0...6).map { let v = (from + Double($0) * 30) * .pi / 180; return at(cx + r * cos(v), y + r * sin(v)).turned(a, about: c) } }
            func edge(_ v: Double, _ isDown: Bool) -> [CGPoint] { (isDown ? [-r, r] : [r, -r]).map { at(x - w / 2 + v * w, y + $0).turned(a, about: c) } }
            add(name, colours.enumerated().map { i, hex in
                let from = Double(i) / n, to = Double(i + 1) / n
                var s = PadItem(shape: .line((i == 0 ? end(x - w / 2 + r, 90) : edge(from, false)) + (i == colours.count - 1 ? end(x + w / 2 - r, 270) : edge(to, true)), tip: false, closed: true, smooth: false), text: "", color: names[hex], isQuiet: false)
                (s.solid, s.strong, s.size) = (true, true, colours.count == 1 ? 0.3 : 0.12)
                return s
            })
        }
        func eraser(_ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ degrees: Double) {
            var body = slab(x, y, w, h, degrees, 0, 1, 0xD9BC92, .brown)
            // The pale brown of wood, not the full one.
            body.strong = nil
            add(name, [slab(x, y, w, h, degrees, 0, 1, 0x2A2A2C, nil, by: CGPoint(x: 2.6, y: 3)), body])
        }
        func figure(_ x: Double, _ y: Double, _ high: Double) -> [HandLine] {
            let box = HandLine.box(Self.figure), k = high / Self.wide / box.height, c = box.middle, to = at(x, y)
            return Self.figure.map { l in l.mapped { CGPoint(x: to.x + ($0.x - c.x) * k, y: to.y + ($0.y - c.y) * k) } }
        }
    }
    /// A stick figure as a child draws it: the one the finished one was made of.
    private static let figure: [HandLine] = [[70, 47, 76, 23, 100, 12, 126, 21, 134, 45, 126, 69, 102, 81, 78, 71, 70, 49], [102, 81, 104, 167], [40, 117, 104, 109, 156, 89], [104, 167, 80, 247], [104, 167, 134, 245]].map { v in
        HandLine(ink: .blue, points: stride(from: 0, to: v.count, by: 2).map { CGPoint(x: Double(v[$0]) / 1000, y: Double(v[$0 + 1]) / 1000) })
    }
    /// What can be moved of the figures the pens drew before there were joints.
    private static func joints(_ name: String, _ n: Int, _ i: inout PadItem) {
        func limb(_ kind: Limb.Kind, _ number: Int, _ x: Double, _ y: Double) { i.limb = Limb(kind: kind, number: number, pivot: CGPoint(x: x, y: y)) }
        switch (name, n) {
        case ("friend", 1): limb(.arm, 1, 0.184, 0.392)
        case ("friend", 2): limb(.arm, 2, 0.184, 0.392)
        case ("friend", 3): limb(.leg, 1, 0.184, 0.45)
        case ("friend", 4): limb(.leg, 2, 0.184, 0.45)
        case ("friend", 5...9): limb(.head, 1, 0.182, 0.364)
        case ("cat", 0): limb(.tail, 1, 0.172, 0.495)
        case ("cat", 4...14): limb(.head, 1, 0.2, 0.42)
        case ("dog", 0): limb(.tail, 1, 0.158, 0.482)
        case ("dog", 6...14): limb(.head, 1, 0.19, 0.4)
        default: break
        }
        switch (name, n) {
        case ("friend", 6), ("friend", 7): i.face = Face(kind: .eyes, pivot: CGPoint(x: 0.183, y: 0.322))
        case ("cat", 5), ("cat", 6): i.face = Face(kind: .eyes, pivot: CGPoint(x: 0.202, y: 0.361))
        case ("dog", 9), ("dog", 10): i.face = Face(kind: .eyes, pivot: CGPoint(x: 0.199, y: 0.342))
        default: break
        }
    }
}

nonisolated extension BoardPage {
    var isGuide: Bool { guide != nil }
    /// Without the instructions that fill it while it has nothing of its own.
    var bare: BoardPage {
        guard isGuide else { return self }
        var out = BoardPage()
        // It has no scenes, also when something on it was copied into a tile.
        (out.id, out.base, out.tiles) = (id, base, tiles == nil ? nil : [])
        return out
    }
}

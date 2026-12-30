import SwiftUI

/// East Asian ink painting: few strokes, each one press and lift of a soft wet brush, and much empty paper. A line of the AI is the way of the brush; how it swells, splits,
/// bleeds and runs dry is worked out here once, dot by dot, and kept as a small picture. While it is drawn, that picture is laid open along the way of the brush.
struct InkBrushArt: Art {
    let letters = ArtLetters(font: "BrushScriptMT", color: Shade(16, 14, 16).color, titleSize: 25, scale: 1.25)
    let guide = ArtGuide(role: "a master of ink brush painting on rice paper", craft: Self.craft, colors: [("burnt ink", 0x17181A), ("dark ink", 0x3A3B3F), ("middle ink", 0x77797C), ("light ink", 0xA6A8AA), ("pale ink", 0xCBCAC6), ("cinnabar", 0xC23B22), ("rust", 0xB4602E), ("ochre", 0xCF9A48), ("yellow", 0xE3B63C), ("peach", 0xDD9A80), ("indigo", 0x35527A), ("green", 0x5F8064), ("paper", 0xF5EFE1)], colorRule: Self.colors,
        manners: ["line", "leaf", "wet", "dry", "fur", "wash", "mist", "dot"], hasSize: true, strokes: 20, points: 8, steps: "4 to 7", isFull: false, without: ["rows", "hatch", "scatter"])

    private static let colors = """
        Thin ink lets through what is under it. INK IS THE COLOUR of this art: burnt ink for eyes, tips, the nearest branch; dark and middle ink near; light and pale ink far. A page has ONE hero in a colour, such as a rust fox, an indigo robe, ONE small cinnabar accent, such as a sun, a kite, and all the rest is ink. "paper" is a place left bare INSIDE something darker, or it is not seen: a white cheek, belly or tail tip, the moon in a dark sky.
        """
    private static let craft = """
        HALF OF THE PAGE STAYS EMPTY PAPER, as sky, mist, water, snow: this goes before "fill it", "background" and "runs off the page". Never a shape for sky, ground, sea or lawn. Put the hero large, 300 to 400 high, on one side, a third in from the edge; a branch or tree leans in over it from the page's edge; on the other side something small and far. Keep the lower right corner free, x over 940 and y over 555: the seal is there.
        A LINE IS A TOUCH OF THE BRUSH, not an outline. A thing is 3 to 9 broad strokes that ARE its masses, each along the body, then few dark accents that make it alive. "s" is the full breadth of the stroke, so a back 100 broad is ONE "os" with "s" 100. It begins dark and ends dry: begin at the root, the head, the shoulder. "m", how the brush is used:
        - "wet": a full brush, for legs, trunks, rocks, petals; s 24 to 110. "fur": split hairs, for back, haunch and tail, feathers, thatch; s 40 to 120. "dry": scratchy, the paper shines through, for bark, branches, rock edges, sand, ripples; s 16 to 50. "line": thin and living, for ripples, whiskers, a string, a mouth, a fold; s 4 to 14. "leaf": pointed at both ends, one for each leaf, reed, blade, feather; s 10 to 36. "wash": a broad pale veil; s 60 to 180. "dot": EVERY POINT of its line is one press of the brush: moss, leaves, blossom, rain, far birds; s 10 to 40.
        - Closed shapes "cs" are few: "mist" for a far mountain, whose foot dissolves by itself; "fur" or "wet" for a head, an ear, a robe, a petal, a kite; "wash" for smoke. Hills: one or two, light or pale ink. An eye, a nose, a berry, the sun is an oval box with "wet"; boxes and closed shapes have "s" 0.
        A FACE IS LARGE AND CLEAR, or the picture is dead. A sitting fox, 330 high, in this order: tail, "fur" s 58 in rust, from the rump out and up beside the body; back, "fur" s 100, [590,390,650,410,690,470,685,540]; two front legs, "wet" s 30, [600,430,585,500,578,552], paws a burnt ink "line" s 16; over it the head, "cs" "fur" [505,325,540,295,600,290,640,320,622,365,572,408], wide above and pointed below; ears, "c" "wet" [512,320,508,268,518,242,540,275,550,302] and its twin, with burnt ink "leaf" tips s 14; white cheeks, "paper" "leaf" s 34 from the outer cheek to the nose; eyes, two burnt ink ovals 15 by 18, 55 apart, at half the height of the head, EACH WITH A "paper" OVAL 5 wide in its upper part, for the light; nose, a burnt ink oval 18 by 13 at the point of the face; mouth, a "line" s 4. A dog has a longer broad muzzle and hanging "leaf" ears s 34; a bird is ONE "wet" or "fur" stroke for back and tail, a round head and "leaf" wings; an owl has a round head as broad as its body, two "paper" ovals 44 wide with burnt ink ovals 24 wide in them, a small beak, "leaf" feathers.
        PEOPLE are robes with a small quiet face, 320 high, a child 240 and its head a third of that. POSTURE SAYS IT: the old lean forward, a listener bends the head, who talk face each other. Order: shoes, hands, robe, sleeves, folds, head, hair, face.
        - Robe: ONE "cs" "wet", narrow at the neck, with a broad, nearly straight hem. Standing: [612,300,664,300,690,360,700,470,716,574,560,574,578,470,588,360]; sitting on the ground, knees to the right: [672,330,712,334,748,440,842,512,846,566,740,576,622,564,634,430]. No legs, only burnt ink "leaf" shoes s 22. A child or a runner: the coat ends at three quarters, two "wet" trouser legs s 36 come before it.
        - Sleeve: "cs" "wet", broadest at the wrist, for the sitting one [700,352,732,398,800,412,808,450,740,466,690,436]; the hand, drawn before it, looks out by 20: a peach "leaf" s 18, 30 long. Two or three folds, burnt ink "line" s 7 to 11: down the back, along the sleeve, from lap to hem.
        - Head: a peach oval 74 by 82 that touches the robe. Hair, one burnt ink "cs" "wet", for the head [118,312,194,396]: [116,366,110,322,136,290,176,290,202,322,196,366,186,336,130,336]; a bun is an oval, tufts are "leaf" s 26. Below the middle two burnt ink ovals 8 by 12, 30 apart, as eyes; two cinnabar "wash" ovals 16 by 10 as cheeks; a "line" s 5 as a smile. Turned aside, the face moves to that side and hair covers the other. Side view: [386,252,420,254,436,284,446,300,436,312,430,332,396,336,374,306], one eye, hair [376,250,362,284,372,316,390,300,392,272,410,252]. The old: pale ink hair, arched "line"s as smiling eyes, a pale ink "cs" "wet" beard, pointed, from cheek to chest, a staff. From behind: all hair, no face.
        TREES: a trunk is one "wet" stroke in middle ink s 90 with one or two "dry" burnt ink strokes s 26 to 44 beside it, crooked, on the right side of the page, where the title is not, off the page at y 0 and 625; branches are "dry" strokes that thin out, s 24 then 12; leaves are three or four "dot" lines, middle ink s 40, dark ink s 24, in clumps with gaps, or single "leaf" touches. WATER: three to five "line" or "dry" ripples in light ink on bare paper, longer in front; waves and splashes curl, "line". GROUND: one "dry" light ink stroke under the feet, a few "leaf" blades. WIND: long "leaf" reeds, hair and ribbons, all leaning one way. NIGHT: one great "cs" "mist" in indigo, its corners in those of the page: [0,0,500,0,1000,0,1000,400,500,360,0,420], a "paper" oval 120 wide in it as the moon. FIRE, lava: cinnabar "wet" strokes with yellow beside them. SMOKE: three "wash" strokes s 70 to 130 in light ink, broader as they rise.
        Leave bare paper between the hero and the trunk. An explanation: the mountain is two "dry" slopes and a "mist" body, what flows inside is one clean cinnabar "wet" stroke with nothing dark behind it, arrows "as" "line" s 8, names on empty paper beside it, each with a "line" s 4 to what it names.
        """

    func margin(_ s: ArtStroke) -> CGFloat { InkBrush.margin(InkBrush.half(s), s.manner) }
    func ground(_ size: CGSize, _ c: inout GraphicsContext) {
        let r = CGRect(origin: .zero, size: size)
        c.fill(Path(r), with: .color(InkBrush.paper.color))
        if let paper = InkBrush.sheet { c.draw(Image(decorative: paper, scale: 1), in: r) }
    }
    func words(_ s: ArtStroke) -> Color { letters.color }

    /// A small red seal, carved with a mountain, the sun and water: it ends the picture, as a name does.
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {
        let a: CGFloat = 20, r = CGRect(x: size.width - a - 13, y: size.height - a - 12, width: a, height: a), at = { (x: CGFloat, y: CGFloat) in CGPoint(x: r.minX + x * a, y: r.minY + y * a) }
        c.drawLayer { c in
            // Its lines show the paper also where it stands on something dark.
            c.fill(Path(r.insetBy(dx: 1, dy: 1)), with: .color(InkBrush.paper.color))
        }
        c.drawLayer { c in
            // Cut by hand: no side is quite straight, a corner is worn off.
            c.fill(Path { $0.addLines([at(0.05, 0.02), at(0.5, 0), at(0.93, 0.03), at(1, 0.12), at(0.98, 0.55), at(1, 0.97), at(0.6, 0.99), at(0.12, 1), at(0.01, 0.93), at(0.03, 0.4)]); $0.closeSubpath() }, with: .color(Shade(178, 44, 32).color.opacity(0.92)))
            c.blendMode = .destinationOut
            func cut(_ w: CGFloat, _ p: [CGPoint]) { c.stroke(Path { $0.addLines(p) }, with: .color(.black.opacity(0.92)), style: StrokeStyle(lineWidth: w * a, lineCap: .butt, lineJoin: .miter)) }
            cut(0.09, [at(0.14, 0.64), at(0.34, 0.34), at(0.46, 0.5), at(0.62, 0.22), at(0.86, 0.64)])
            cut(0.08, [at(0.14, 0.76), at(0.4, 0.74), at(0.62, 0.78), at(0.87, 0.75)])
            cut(0.07, [at(0.24, 0.88), at(0.5, 0.86), at(0.76, 0.89)])
            c.fill(Path(ellipseIn: CGRect(x: r.minX + 0.16 * a, y: r.minY + 0.14 * a, width: 0.17 * a, height: 0.17 * a)), with: .color(.black.opacity(0.9)))
            for i in 0..<16 { let w = 0.02 + 0.045 * InkBrush.noise(Float(i) * 3.7, 2.5); c.fill(Path(ellipseIn: CGRect(x: r.minX + CGFloat(InkBrush.noise(Float(i) * 7.3, 9.1)) * a, y: r.minY + CGFloat(InkBrush.noise(Float(i) * 5.9, 40.3)) * a, width: CGFloat(w) * a, height: CGFloat(w) * a)), with: .color(.black.opacity(0.7))) }
        }
    }

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let touches = InkBrush.touches(s), m = margin(s), room = s.bounds.insetBy(dx: -m, dy: -m)
        if s.manner == "dot", !touches.isEmpty {
            // One after the other, so that one lies over another.
            let (now, part) = InkBrush.turn(touches, s.drawn)
            for (i, one) in touches.enumerated().prefix(now + 1) {
                let b = one.way.dropFirst().reduce(CGRect(origin: one.way[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }, room = b.insetBy(dx: -m, dy: -m), whole = i < now || part >= 1
                guard let image = InkBrush.picture(s, [one], room) else { continue }
                // The drop spreads from where the tip came down.
                c.drawLayer { c in
                    if !whole { let d = room.width * part; c.clip(to: Path(ellipseIn: CGRect(x: b.midX - d / 2, y: b.midY - d / 2, width: d, height: d))) }
                    c.draw(Image(decorative: image, scale: 1), in: room)
                }
            }
            return
        }
        guard let image = InkBrush.picture(s, touches, room) else { return }
        guard s.drawn < 1 else { return c.draw(Image(decorative: image, scale: 1), in: room) }
        c.clip(to: InkBrush.wet(s, touches, room))
        c.draw(Image(decorative: image, scale: 1), in: room)
    }
    /// Where the hand is: at the tip of the touch that is being made, or going to and fro over a wash.
    func hand(_ s: ArtStroke) -> CGPoint? {
        let t = InkBrush.touches(s)
        guard !t.isEmpty else { return InkBrush.sweep(s.bounds, s.drawn).last }
        let (i, part) = InkBrush.turn(t, s.drawn)
        return ArtStroke.first(part, of: t[i].way).last
    }
}

/// One press and lift of the brush: its way, and half of its breadth at each place of it.
nonisolated struct InkTouch: Sendable { var way: [CGPoint], half: [Float], seed: Float, long: Float }

nonisolated enum InkBrush {
    static let paper = Shade(245, 239, 225)
    /// Half of the breadth of the brush, in points of the page.
    @MainActor static func half(_ s: ArtStroke) -> CGFloat {
        let own: Double = switch s.manner { case "leaf": 20; case "wet": 60; case "dry": 26; case "fur": 60; case "wash", "mist": 110; case "dot": 14; default: 9 }
        return s.isFilled ? 0 : max(0.7, min(170, (s.size > 0 ? s.size : own) * 0.3))
    }
    /// How long the hairs of fur stand off.
    static func hair(_ half: CGFloat) -> CGFloat { min(9, 2 + half * 0.35) }
    static func margin(_ half: CGFloat, _ manner: String) -> CGFloat { min(150, half * 1.2) + (manner == "fur" ? 13 : manner == "mist" || manner == "wash" ? 26 : 9) }

    // MARK: The way of the brush

    @MainActor static func touches(_ s: ArtStroke) -> [InkTouch] {
        let h = half(s), seed = Float(s.chance(3) * 900)
        if s.many != nil {
            return s.pieces.enumerated().flatMap { i, p in p.map { touch($0.points, 1.6, "line", seed + Float(i)) } }
        }
        guard !s.isFilled else { return [] }
        if s.manner == "dot" {
            // Each point is a touch of its own: the tip comes down at a slant and is pressed.
            return s.corners.enumerated().map { i, p in
                let a = 0.2 + 1.3 * s.chance(i, 5), l = h * (0.7 + 0.8 * s.chance(i, 6)), d = CGPoint(x: cos(a) * l * 0.5, y: sin(a) * l * 0.5)
                return touch([CGPoint(x: p.x - d.x, y: p.y - d.y), CGPoint(x: p.x + d.x, y: p.y + d.y)], h * (0.55 + 0.45 * s.chance(i, 7)), "dot", seed + Float(i) * 7)
            }
        }
        var out = [touch(s.way, h, s.isArrow ? "line" : s.manner == "leaf" && Ink(s.tint, "").isSkin ? "hand" : s.manner, seed)]
        if s.isArrow, let e = s.way.last, let b = s.way.last(where: { hypot($0.x - e.x, $0.y - e.y) > 9 }) ?? s.way.first {
            let a = atan2(b.y - e.y, b.x - e.x), l = 9 + h * 1.6
            for (i, side) in [-0.5, 0.48].enumerated() { out.append(touch([e, CGPoint(x: e.x + cos(a + side) * l, y: e.y + sin(a + side) * l)], h * 0.9, "leaf", seed + Float(i) + 1)) }
        }
        return out
    }
    static func touch(_ raw: [CGPoint], _ h: CGFloat, _ manner: String, _ seed: Float) -> InkTouch {
        let whole = zip(raw, raw.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        var way = spread(raw, step: max(0.8, min(h * 0.22, whole / 6)))
        if let e = raw.last, let l = way.last, hypot(e.x - l.x, e.y - l.y) > 0.05 { way.append(e) }
        if way.count == 1 { way.append(CGPoint(x: way[0].x + 0.5, y: way[0].y + 0.3)) }
        let n = way.count
        let half: [Float] = (0..<n).map { i in
            let t = Float(i) / Float(n - 1), end = 1 - t
            // Down, along, and lifted off.
            let press: Float = switch manner {
            case "leaf": pow(min(1, (t + 0.02) / 0.36), 0.75) * pow(min(1, end / 0.66), 0.85)
            // Fingers held together, not a claw.
            case "hand": (0.8 + 0.2 * sin(.pi * t)) * pow(min(1, (end + 0.03) / 0.45), 0.5)
            case "dot": 0.34 + 0.66 * sin(.pi * min(1, t * 0.62 + 0.06))
            case "wet", "fur": (0.72 + 0.28 * sin(.pi * min(1, t * 1.05))) * min(1, 0.62 + end * 1.6)
            case "dry": 0.9 + 0.1 * cos(t * 7)
            case "wash", "mist": 0.92 + 0.08 * sin(t * 5 + seed)
            default: (0.62 + 0.38 * exp(-pow(t / 0.09, 2)) + 0.24 * sin(t * 5.2 + seed)) * pow(min(1, end / 0.45), 0.62)
            }
            // Slower in a bend, so there it is broader.
            let a = way[max(0, i - 3)], b = way[i], c = way[min(n - 1, i + 3)], u = CGPoint(x: b.x - a.x, y: b.y - a.y), v = CGPoint(x: c.x - b.x, y: c.y - b.y), l = hypot(u.x, u.y) * hypot(v.x, v.y)
            let bend = l > 0.01 ? Float(1 - (u.x * v.x + u.y * v.y) / l) : 0
            return max(0.22, Float(h) * press * (1 + 0.22 * min(1, bend) + 0.2 * (noise(t * Float(whole) * 0.03 + seed, seed * 0.7) - 0.5)))
        }
        return InkTouch(way: way, half: half, seed: seed, long: Float(max(1, whole)))
    }
    private static func spread(_ way: [CGPoint], step: CGFloat) -> [CGPoint] {
        guard let first = way.first else { return [] }
        var out = [first], left = step
        for (a, b) in zip(way, way.dropFirst()) {
            let d = hypot(b.x - a.x, b.y - a.y)
            while left <= d, d > 0 { out.append(CGPoint(x: a.x + (b.x - a.x) * left / d, y: a.y + (b.y - a.y) * left / d)); left += step }
            left -= d
        }
        return out
    }

    // MARK: While it is drawn

    /// Which touch is being made, and how much of it.
    static func turn(_ t: [InkTouch], _ drawn: Double) -> (Int, Double) {
        // Between two touches the brush is in the air for a moment.
        let long = t.map { Double($0.long) + 6 }, all = long.reduce(0, +)
        var left = all * drawn
        for (i, l) in long.enumerated() { if left <= l || i == t.count - 1 { return (i, min(1, left / l)) }; left -= l }
        return (0, 1)
    }
    /// The way of a broad brush over a wash, to and fro and down.
    static func sweep(_ b: CGRect, _ part: Double) -> [CGPoint] {
        let turns = max(1, min(5, (b.height / 55).rounded(.up))), row = b.height / turns
        var way: [CGPoint] = []
        for i in 0..<Int(turns) { let y = b.minY + row * (CGFloat(i) + 0.5), a = CGPoint(x: b.minX, y: y - row * 0.2), e = CGPoint(x: b.maxX, y: y + row * 0.2); way += i % 2 == 0 ? [a, e] : [e, a] }
        return spread(way, step: 6).prefixed(part)
    }
    /// What is wet by now. The ink creeps outwards a moment after the brush has passed.
    @MainActor static func wet(_ s: ArtStroke, _ t: [InkTouch], _ room: CGRect) -> Path {
        var out = Path()
        guard !t.isEmpty else {
            let b = s.bounds, turns = max(1, min(5, (b.height / 55).rounded(.up))), way = sweep(b, s.drawn)
            out.addPath(ArtStroke.path(way).strokedPath(StrokeStyle(lineWidth: b.height / turns * 1.5 + 14, lineCap: .round, lineJoin: .round)))
            return s.drawn > 0.93 ? { out.addRect(room.insetBy(dx: room.width * (1 - s.drawn), dy: room.height * (1 - s.drawn))); return out }() : out
        }
        let (now, part) = turn(t, s.drawn), over = s.manner == "fur" ? hair(half(s)) * 2 + 8 : 9
        for (i, one) in t.enumerated().prefix(now + 1) {
            let n = i < now ? one.way.count : max(2, Int(Double(one.way.count) * part)), breadth = CGFloat(one.half.max() ?? 1) * 2
            if i < now { out.addPath(ArtStroke.path(one.way).strokedPath(StrokeStyle(lineWidth: breadth + over, lineCap: .round, lineJoin: .round))); continue }
            let old = max(2, n - max(4, one.way.count / 7))
            out.addPath(ArtStroke.path(Array(one.way.prefix(n))).strokedPath(StrokeStyle(lineWidth: breadth * 0.86, lineCap: .round, lineJoin: .round)))
            if n > old { out.addPath(ArtStroke.path(Array(one.way.prefix(old))).strokedPath(StrokeStyle(lineWidth: breadth + over, lineCap: .round, lineJoin: .round))) }
        }
        return out
    }

    /// A sky or a mist that reaches the edge of the page goes on behind it, and does not end there with a soft rim.
    @MainActor static func open(_ s: ArtStroke) -> [CGPoint] {
        guard s.manner == "mist" || s.manner == "wash" else { return s.way }
        func out(_ v: CGFloat, _ end: CGFloat) -> CGFloat { v < 7 ? min(v, -16) : v > end - 7 ? max(v, end + 16) : v }
        return s.way.map { CGPoint(x: out($0.x, ArtStroke.wide), y: out($0.y, ArtStroke.wide * Pad.height)) }
    }

    // MARK: Pictures that are kept

    private struct Key: Hashable { let points: [Int], manner: String, tint: Int, size: Int, closed: Bool, arrow: Bool }
    @MainActor private static var known: [Key: (image: CGImage, used: Int)] = [:]
    @MainActor private static var clock = 0, weight = 0
    @MainActor static func picture(_ s: ArtStroke, _ t: [InkTouch], _ room: CGRect) -> CGImage? {
        let shape = s.isFilled ? open(s) : [], way = s.manner == "dot" && !t.isEmpty ? [t[0].way[0], t[0].way[t[0].way.count - 1]] : s.many != nil ? s.pieces.flatMap { $0.flatMap(\.points) } : s.isFilled ? shape : s.corners
        // The same wherever it stands.
        let key = Key(points: way.flatMap { [Int((($0.x - room.minX) * 4).rounded()), Int((($0.y - room.minY) * 4).rounded())] }, manner: s.manner + (s.many == nil ? "" : "+"), tint: s.paint.tint, size: Int(s.size * 4), closed: s.isFilled, arrow: s.isArrow)
        clock += 1
        if let old = known[key] { known[key]?.used = clock; return old.image }
        let k = min(4, max(1, sqrt(620_000 / max(1, room.width * room.height)))), shift = CGAffineTransform(translationX: -room.minX, y: -room.minY)
        let moved = t.map { one in var o = one; o.way = one.way.map { $0.applying(shift) }; return o }
        let ink = Ink(s.tint, s.manner)
        let image = t.isEmpty ? pool(shape.map { $0.applying(shift) }, room.size, Float(k), ink, Float(s.chance(3) * 900)) : strokes(moved, room.size, Float(k), ink)
        guard let image else { return nil }
        known[key] = (image, clock); weight += image.width * image.height * 4
        // At most about 170 MB; what was not looked at for the longest time goes first.
        if weight > 170_000_000 {
            for (key, old) in known.sorted(by: { $0.value.used < $1.value.used }) where weight > 120_000_000 { known[key] = nil; weight -= old.image.width * old.image.height * 4 }
        }
        return image
    }

    // MARK: What ink does

    /// A colour as what is dissolved in the water: ink is always black, and pale because there is little of it, so that one lets the other through.
    struct Ink: Sendable {
        var r: Float, g: Float, b: Float, strong: Float, manner: String, isPaper: Bool, isInk: Bool, isSkin: Bool
        init(_ s: Shade, _ manner: String) {
            let high = max(s.r, s.g, s.b), low = min(s.r, s.g, s.b)
            self.manner = manner
            (isPaper, isInk, isSkin) = (s.light > 0.9, high - low < 26, s.r > 205 && s.r - s.g > 40 && s.r - s.g < 95 && s.g - s.b > 10 && s.g - s.b < 45)
            if isPaper { (r, g, b, strong) = (Float(InkBrush.paper.r), Float(InkBrush.paper.g), Float(InkBrush.paper.b), 0.97) } else if isInk {
                // Thin ink is a little blue.
                let part = Float(max(0.1, min(1, (240 - s.light * 255) / (240 - 24)))), thin = 1 - part
                (r, g, b, strong) = (22 + 26 * thin, 22 + 30 * thin, 25 + 40 * thin, part)
            } else { (r, g, b, strong) = (Float(s.r), Float(s.g), Float(s.b), isSkin ? 0.62 : 0.92) }
        }
    }
    @inline(__always) static func ramp(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

    /// Chance, always the same, smooth from one whole number to the next: from 0 to 1.
    private static let table: [Float] = { var h: UInt64 = 88_172_645_463_325_252; return (0..<65_536).map { _ in h ^= h << 13; h ^= h >> 7; h ^= h << 17; return Float(h >> 40) / Float(1 << 24) } }()
    private nonisolated(unsafe) static let dice: UnsafeMutablePointer<Float> = { let p = UnsafeMutablePointer<Float>.allocate(capacity: 65_536); p.initialize(from: table, count: 65_536); return p }()
    @inline(__always) static func noise(_ x: Float, _ y: Float) -> Float { noise(x, y, dice) }
    @inline(__always) static func noise(_ x: Float, _ y: Float, _ d: UnsafeMutablePointer<Float>) -> Float {
        let fx = x.rounded(.down), fy = y.rounded(.down), ix = Int(fx) & 255, iy = Int(fy) & 255, jx = (ix + 1) & 255, jy = (iy + 1) & 255
        var u = x - fx, v = y - fy
        u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
        let a = d[iy << 8 | ix], b = d[iy << 8 | jx], c = d[jy << 8 | ix], e = d[jy << 8 | jx]
        return a + (b - a) * u + (c - a + (a - b - c + e) * u) * v
    }

    /// Clouds: several sizes of chance on nets that are turned, so that no net is seen. About 0.2 to 0.8.
    @inline(__always) static func cloud(_ x: Float, _ y: Float, _ d: UnsafeMutablePointer<Float>) -> Float {
        let a = x * 0.8 - y * 0.6, b = x * 0.6 + y * 0.8, warp = noise(a * 0.9 + 11, b * 0.9, d) * 1.1
        return noise(a + warp, b - warp, d) * 0.5 + noise(b * 2.1 + 50, x * 0.4 - a * 1.9, d) * 0.28 + noise(x * 4.3 + y * 1.2, y * 4.1 - x * 1.3 + 90, d) * 0.22
    }

    /// Strokes along a way.
    static func strokes(_ t: [InkTouch], _ size: CGSize, _ k: Float, _ ink: Ink) -> CGImage? {
        let w = Int(Float(size.width) * k), h = Int(Float(size.height) * k), manner = ink.manner
        guard w > 0, h > 0 else { return nil }
        let isFur = manner == "fur", isDry = manner == "dry", isWash = manner == "wash" || manner == "mist", isWet = manner == "wet" || manner == "dot"
        // The split hairs at both sides of fur, as a second picture.
        var hairs: CGContext?
        if isFur, let c = canvas(w, h, k) { for one in t { bristle(one, c) }; hairs = c }
        defer { withExtendedLifetime(hairs) {} }
        nonisolated(unsafe) let split = hairs?.data?.assumingMemoryBound(to: UInt8.self)
        // For each dot: how far along, how far aside (in halves of the breadth), the half breadth there, and which touch.
        let along = UnsafeMutablePointer<Float>.allocate(capacity: w * h * 5)
        defer { along.deallocate() }
        for i in 0..<w * h { along[i * 5 + 1] = 99 }
        nonisolated(unsafe) let field = along
        // In bands, on all cores.
        let bands = max(1, min(16, h / 12))
        DispatchQueue.concurrentPerform(iterations: bands) { band in
            let first = h * band / bands, last = h * (band + 1) / bands - 1
            for (n, one) in t.enumerated() {
                var from: Float = 0
                for i in 0..<one.way.count - 1 {
                    let a = one.way[i], b = one.way[i + 1], ax = Float(a.x), ay = Float(a.y), dx = Float(b.x) - ax, dy = Float(b.y) - ay, l2 = dx * dx + dy * dy, l = sqrt(l2), ha = one.half[i], hb = one.half[i + 1], reach = max(ha, hb) + 5, start = from
                    from += l
                    let x0 = max(0, Int((min(ax, ax + dx) - reach) * k)), x1 = min(w - 1, Int((max(ax, ax + dx) + reach) * k)), y0 = max(first, Int((min(ay, ay + dy) - reach) * k)), y1 = min(last, Int((max(ay, ay + dy) + reach) * k))
                    guard l2 > 0, x0 <= x1, y0 <= y1 else { continue }
                    for y in y0...y1 {
                        let py = (Float(y) + 0.5) / k - ay
                        for x in x0...x1 {
                            let px = (Float(x) + 0.5) / k - ax, raw = (px * dx + py * dy) / l2, q = min(1, max(0, raw)), ex = px - dx * q, ey = py - dy * q, half = ha + (hb - ha) * q, side = sqrt(ex * ex + ey * ey) / half, o = (y * w + x) * 5
                            guard side < field[o + 1] else { continue }
                            // Before the first and behind the last place the hairs run straight on.
                            field[o] = start + l * (i == 0 && raw < 0 || i == one.way.count - 2 && raw > 1 ? raw : q); field[o + 1] = side; field[o + 2] = half; field[o + 3] = Float(n); field[o + 4] = (dx * py - dy * px) / l
                        }
                    }
                }
            }
        }
        nonisolated(unsafe) let d = dice
        return image(w, h) { x, y, out in
            let o = (y * w + x) * 5, far = field[o + 1]
            guard far < 90 else { return }
            let one = t[Int(field[o + 3])], s = field[o], half = field[o + 2], part = min(1, max(0, s / one.long)), seed = one.seed, px = Float(x) / k, py = Float(y) / k, across = field[o + 4], side = across / half
            // How far inside the edge, in points.
            var inside = (1 - far) * half
            let grain = noise(px * 1.9 + seed, py * 1.9, d), rough = noise(px * 0.45 + seed, py * 0.45 + 31, d)
            let small = min(1, half / 5)
            var soft: Float = 0.45, load: Float = 1
            if isFur {
                // Between the hairs it is torn, not cut.
                inside -= 0.9 * rough * small
                soft = 0.35
            } else {
                inside += (isWash ? (cloud(px * 0.12 + seed, py * 0.12, d) - 0.5) * 16 : (isWet ? (cloud(px * 0.16 + seed, py * 0.16 + 31, d) - 0.5) * 5.5 * min(1, half / 15) : (rough - 0.5) * (isFur ? 0 : isDry ? 3 * small : 0.9 * small))) + (grain - 0.5) * (isDry ? 1.5 : 0.7) * small
                // A pressed brush leaves no round spot.
                if manner == "dot" { inside += (cloud(px * 1.1 / half + seed, py * 1.1 / half, d) - 0.5) * half * 1.1 }
                soft = isWash ? min(5, half * 0.25) : isWet ? 0.5 + 0.9 * small : 0.4 + 0.2 * small
            }
            var cover = ramp(-soft, soft, inside)
            // Dark where the brush comes down, paler as it goes; one side of the brush holds more than the other.
            let lean = noise(seed, 3.3, d) > 0.5 ? side : -side
            load = 1 - part * (isWash ? 0.2 : isWet || isFur ? (ink.isInk && ink.strong > 0.9 ? 0.16 : 0.34) : 0.22) + lean * (isWet || isFur || isWash ? (ink.strong > 0.95 ? 0.14 : 0.3) : 0.06)
            load += (cloud(px * 0.06 + seed, py * 0.06, d) - 0.5) * (isWet || isFur ? 0.8 : 0.5)
            // Hairs of the brush: long streaks along the way.
            let streak = noise(across * 1.15 + seed, s * 0.03 + 5, d) * 0.62 + noise(across * 2.9 + seed, s * 0.075 + 60, d) * 0.38
            load += (streak - 0.5) * (isWash ? 0.16 : isWet ? 0.24 : 0.36)
            // It runs dry: first the paper shines through between the hairs, then only some of them still touch it.
            let thirst: Float = isDry ? 0.34 + 0.5 * part * part : isFur ? 0.1 + 0.34 * part : manner == "line" || manner == "" ? -0.1 + 0.62 * part * part * part : manner == "leaf" ? -0.1 + 0.5 * part * part * part : isWash ? 0 : -0.2 + 0.48 * part * part
            if thirst > 0 {
                let ink = streak * 0.72 + grain * 0.34 - abs(side) * 0.07
                cover *= ramp(thirst - 0.09, thirst + 0.1, ink)
            }
            if isDry { cover *= ramp(0, 0.05, 1 - part - 0.22 * noise(across * 1.4 + seed, 77, d) + 0.02) }
            if let split { cover = max(cover, Float(split[y * w + x]) / 255 * ramp(0.12, 0.3, streak + 0.2 - 0.25 * part)) }
            // Skin is one even thin wash: a blotch on a cheek would be a wound.
            if ink.isSkin { load = 1 + (load - 1) * 0.3 }
            var dark: Float = 0
            if isWet || isWash {
                // Pigment is carried to the edge and stays there when the water dries.
                let rim = exp(-pow((inside - (isWash ? 1.5 : 1)) / (isWash ? 1.8 : 0.9), 2)) * (0.4 + rough)
                load += rim * (isWash ? 0.22 : 0.3); dark += rim * 0.25
            }
            var a = cover * load * (isWash ? 0.46 : isWet ? 0.86 : 1)
            if isWet, !isFur {
                // Water creeps out into the paper along its fibres.
                let creep = 2.6 * small * (0.3 + 1.3 * noise(px * 0.8 + seed, py * 0.8 + 90, d))
                a = max(a, 0.2 * load * ramp(-creep, 0.3, inside))
            }
            if manner == "mist" { a *= 1 - ramp(-0.2, 1, side * (one.way.last!.x >= one.way[0].x ? 1 : -1)) }
            a *= 0.93 + 0.14 * grain
            // A leg does not show through the hem before it, but leaves and drops lie over each other.
            put(out, ink, a, dark, load, isFur ? 0.82 * max(ramp(-0.3, 0.5, inside), split.map { Float($0[y * w + x]) / 255 * 0.7 } ?? 0) : manner == "wet" || ink.isSkin && !isWash ? 0.9 * ramp(0, 1.6 * small, inside) : 0)
        }
    }

    /// A closed shape: a wash that stands in the paper as a pool.
    static func pool(_ way: [CGPoint], _ size: CGSize, _ k: Float, _ ink: Ink, _ seed: Float) -> CGImage? {
        let w = Int(Float(size.width) * k), h = Int(Float(size.height) * k), manner = ink.manner
        guard w > 0, h > 0, way.count > 2 else { return nil }
        let b = way.dropFirst().reduce(CGRect(origin: way[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }, small = Float(min(b.width, b.height)), isWash = manner == "wash", isMist = manner == "mist", isDry = manner == "dry", isFur = manner == "fur"
        guard let c = canvas(w, h, k), let data = c.data else { return nil }
        c.addLines(between: way); c.closePath(); c.fillPath()
        if isFur { fringe(way, min(9, 2 + CGFloat(small) * 0.09), seed, c) }
        let bytes = data.assumingMemoryBound(to: UInt8.self), edge = UnsafeMutablePointer<Float>.allocate(capacity: w * h), deep = UnsafeMutablePointer<Float>.allocate(capacity: w * h)
        defer { edge.deallocate(); deep.deallocate() }
        for i in 0..<w * h { edge[i] = Float(bytes[i]) / 255 }
        // The first tells where the edge is, the second how deep inside one is.
        let near = isFur ? 0.3 : min(isWash || isMist ? 4 : 1.8, small * 0.07), far = min(16, small * 0.2)
        blur(edge, w, h, near * k)
        for i in 0..<w * h { deep[i] = edge[i] }
        blur(deep, w, h, far * k)
        nonisolated(unsafe) let d = dice
        let flat = b.width >= b.height, long = Float(max(b.width, b.height)), top = Float(b.minY), high = Float(b.height)
        nonisolated(unsafe) let e = edge, f = deep
        return image(w, h) { x, y, out in
            let i = y * w + x
            guard e[i] > 0.004 else { return }
            let px = Float(x) / k, py = Float(y) / k, grain = noise(px * 1.9 + seed, py * 1.9, d), rough = noise(px * 0.4 + seed, py * 0.4 + 31, d), slow = cloud(px * 0.03 + seed, py * 0.036 + 12, d)
            let m = e[i] + (cloud(px * 0.13 + seed, py * 0.13 + 31, d) - 0.5) * (isFur ? 0.1 : 0.55) + (grain - 0.5) * 0.12
            let loose: Float = isWash || isMist ? 0.3 : 0.2
            var cover = ramp(0.5 - loose, 0.5 + loose, m), load: Float = 1 + (slow - 0.5) * (isWash || isMist ? 1.1 : ink.strong > 0.95 ? 0.45 : 1), dark: Float = 0
            // Streaks of a broad brush, along the longer side.
            let s = flat ? px - (b.midX.f) : py - b.midY.f, q = flat ? py + 6 * slow : px + 6 * slow, streak = noise(q * 0.75 + seed, s * 0.018 + 5, d) * 0.6 + noise(q * 2.2 + seed, s * 0.05 + 60, d) * 0.4
            load += (streak - 0.5) * (isDry ? 0.6 : 0.2)
            if isDry { cover *= ramp(0.3, 0.52, streak * 0.75 + grain * 0.3 + 0.12 * (0.5 - (s / long))) }
            if !ink.isPaper, !isDry, !isFur {
                let rim = exp(-pow((m - 0.72) / 0.13, 2)) * (0.35 + rough)
                load += rim * 0.26 * (isMist ? 0.4 : 1); dark += rim * 0.2
                // A second wave of water has pushed the ink before it, and a fine line stayed.
                load += exp(-pow((slow - 0.6) / 0.018, 2)) * 0.1
            }
            // Paler inside, where the water stood; a small spot, such as an eye, is one full drop.
            load -= max(0, f[i] - 0.6) * (isFur ? 0.15 : ink.strong > 0.95 ? 0.1 : 0.45) * min(1, small / 40)
            if ink.isSkin { load = 1 + (load - 1) * 0.3 }
            if small < 22, !isWash, !isMist { load = max(load, 1.16) }
            var a = cover * load * (isWash ? 0.46 : isMist ? 0.62 : ink.strong > 0.95 ? 0.95 : 0.86)
            if isMist { a *= 1 - ramp(0.08, 0.94, (py - top) / high + (slow - 0.5) * 0.5) }
            if ink.isPaper { a = cover }
            a *= 0.93 + 0.14 * grain
            // What is painted full is not painted over something else: a painter leaves its place bare.
            put(out, ink, a, dark, load, isWash || isMist || isDry ? 0 : 0.94 * ramp(0.35, 0.7, m))
        }
    }
    /// Black, to fill in white, in points from the top left.
    private static func canvas(_ w: Int, _ h: Int, _ k: Float) -> CGContext? {
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        c.setFillColor(gray: 1, alpha: 1)
        c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: CGFloat(k), y: -CGFloat(k))
        return c
    }
    /// Hairs at both sides of a furry stroke, in tufts: they leave it at a slant, in the way of the brush, and end in points.
    private static func bristle(_ one: InkTouch, _ c: CGContext) {
        let p = spread(one.way, step: 0.8), long = hair(CGFloat(one.half.max() ?? 1))
        for i in 1..<max(2, p.count - 1) where i + 1 < p.count {
            let half = CGFloat(one.half[min(one.half.count - 1, one.half.count * i / p.count)]), a = p[i - 1], b = p[i + 1], l = max(0.01, hypot(b.x - a.x, b.y - a.y)), u = CGPoint(x: (b.x - a.x) / l, y: (b.y - a.y) / l), f = Float(i)
            for side: CGFloat in [-1, 1] {
                let row = Float(side) * 50 + 60 + one.seed, tuft = CGFloat(noise(f * 0.13, row)), own = CGFloat(noise(f * 1.9, row + 9)), r = long * (0.15 + 1.1 * tuft * own + 0.35 * own), lean = 0.35 + 0.45 * CGFloat(noise(f * 0.21, row + 20))
                let n = CGPoint(x: -u.y * side, y: u.x * side), root = CGPoint(x: p[i].x + n.x * (half - 1.6), y: p[i].y + n.y * (half - 1.6)), on = { (s: CGFloat, q: CGFloat) in CGPoint(x: root.x + u.x * s + n.x * q, y: root.y + u.y * s + n.y * q) }
                // It bends back towards the way it goes.
                let tip = on(r * 1.5, 1.6 + r * lean), thick = 0.35 + 0.4 * own
                c.move(to: on(-thick, 0)); c.addQuadCurve(to: tip, control: on(r * 0.6 - thick, 1.6 + r * lean * 0.75)); c.addQuadCurve(to: on(thick, 0), control: on(r * 0.6 + thick, r * lean * 0.75)); c.fillPath()
            }
        }
    }
    /// Short hairs all around a furry shape, leaning down.
    private static func fringe(_ way: [CGPoint], _ long: CGFloat, _ seed: Float, _ c: CGContext) {
        let p = spread(way + [way[0]], step: 1.15), mid = CGPoint(x: way.reduce(0) { $0 + $1.x } / CGFloat(way.count), y: way.reduce(0) { $0 + $1.y } / CGFloat(way.count))
        for i in 1..<max(2, p.count - 1) {
            let t = CGPoint(x: p[i + 1 < p.count ? i + 1 : i].x - p[i - 1].x, y: p[i + 1 < p.count ? i + 1 : i].y - p[i - 1].y), l = max(0.01, hypot(t.x, t.y)), out = CGPoint(x: p[i].x - mid.x, y: p[i].y - mid.y)
            var n = CGPoint(x: t.y / l, y: -t.x / l)
            if n.x * out.x + n.y * out.y < 0 { n = CGPoint(x: -n.x, y: -n.y) }
            let r = long * CGFloat(0.15 + 0.95 * noise(Float(i) * 0.37 + seed, 5.1) * noise(Float(i) * 1.7 + seed, 15.1)), down = CGFloat(0.5 + 0.9 * noise(Float(i) * 0.3 + seed, 9))
            let tip = CGPoint(x: p[i].x + n.x * r, y: p[i].y + n.y * r + r * down)
            c.addLines(between: [CGPoint(x: p[i].x - t.x / l * 0.75 - n.x, y: p[i].y - t.y / l * 0.75 - n.y), tip, CGPoint(x: p[i].x + t.x / l * 0.75 - n.x, y: p[i].y + t.y / l * 0.75 - n.y)]); c.closePath(); c.fillPath()
        }
    }

    @inline(__always) private static func put(_ out: UnsafeMutablePointer<UInt8>, _ ink: Ink, _ cover: Float, _ dark: Float, _ load: Float, _ bare: Float) {
        // Thick colour is deeper in tone, not only less clear.
        let a = min(0.985, max(0, cover * ink.strong)), deep = ink.isPaper ? 1 : max(0.62, 1.04 - dark - (ink.isInk ? 0 : max(0, load - 1) * 0.5))
        // A warm colour turns redder where it is thick, not grey.
        let red = ink.r > ink.b ? 1 - (1 - deep) * 0.45 : deep
        let under = max(0, bare) * (1 - a), all = a + under
        out[0] = UInt8(min(255, min(255, ink.r * red) * a + 245 * under)); out[1] = UInt8(min(255, ink.g * deep * a + 239 * under)); out[2] = UInt8(min(255, ink.b * deep * a + 226 * under)); out[3] = UInt8(min(255, all * 255))
    }
    /// A picture worked out dot by dot, on all cores.
    private static func image(_ w: Int, _ h: Int, _ dot: @Sendable (Int, Int, UnsafeMutablePointer<UInt8>) -> Void) -> CGImage? {
        guard let data = NSMutableData(length: w * h * 4) else { return nil }
        nonisolated(unsafe) let p = data.mutableBytes.assumingMemoryBound(to: UInt8.self)
        let bands = max(1, min(24, h / 8))
        DispatchQueue.concurrentPerform(iterations: bands) { n in for y in h * n / bands..<h * (n + 1) / bands { for x in 0..<w { dot(x, y, p + (y * w + x) * 4) } } }
        return CGDataProvider(data: data).flatMap { CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
    }
    /// Softens: three times the middle of the neighbours, which is close to a true one.
    private static func blur(_ p: UnsafeMutablePointer<Float>, _ w: Int, _ h: Int, _ radius: Float) {
        let r = Int(radius.rounded())
        guard r > 0 else { return }
        nonisolated(unsafe) let p = p
        func run(_ n: Int, _ count: Int, _ step: Int, _ skip: Int) {
            DispatchQueue.concurrentPerform(iterations: 12) { band in
                withUnsafeTemporaryAllocation(of: Float.self, capacity: count) { line in
                    for j in n * band / 12..<n * (band + 1) / 12 {
                        let q = p + j * skip
                        for _ in 0..<2 {
                            for i in 0..<count { line[i] = q[i * step] }
                            var sum: Float = 0
                            for i in -r...r { sum += line[min(count - 1, max(0, i))] }
                            for i in 0..<count { q[i * step] = sum / Float(2 * r + 1); sum += line[min(count - 1, i + r + 1)] - line[max(0, i - r)] }
                        }
                    }
                }
            }
        }
        run(h, w, 1, w); run(w, h, w, 1)
    }

    /// Rice paper: warm, a little cloudy, with long fibres.
    static let sheet: CGImage? = {
        nonisolated(unsafe) let d = dice
        let w = 1200, h = 750
        guard let base = image(w, h, { x, y, out in
            let px = Float(x), py = Float(y), cloud = noise(px * 0.008, py * 0.008, d) * 0.6 + noise(px * 0.03, py * 0.03 + 9, d) * 0.4, grain = noise(px * 0.9, py * 0.9 + 40, d), fibre = noise(px * 0.05 + 3, py * 0.7, d), rim = min(px, py, Float(w) - px, Float(h) - py)
            let v = (cloud - 0.5) * 7 + (grain - 0.5) * 5 + (fibre - 0.5) * 3.5 - 5 * exp(-rim / 60)
            out[0] = UInt8(245 + v * 0.85); out[1] = UInt8(238.5 + v); out[2] = UInt8(224 + v * 1.25); out[3] = 255
        }), let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.draw(base, in: CGRect(x: 0, y: 0, width: w, height: h)); c.setLineCap(.round)
        for i in 0..<420 {
            let f = Float(i), x = CGFloat(noise(f * 3.1, 1.5)) * 1400 - 100, y = CGFloat(noise(f * 5.7, 60.5)) * 900 - 75, a = CGFloat(noise(f * 7.9, 111.5)) * 6.3, l = 8 + 34 * CGFloat(noise(f * 2.3, 150.5)), bend = CGFloat(noise(f * 1.3, 180.5) - 0.5) * 22
            c.setStrokeColor(i % 3 == 0 ? CGColor(srgbRed: 0.6, green: 0.5, blue: 0.36, alpha: 0.13) : CGColor(srgbRed: 1, green: 0.99, blue: 0.95, alpha: 0.4)); c.setLineWidth(0.8)
            c.move(to: CGPoint(x: x, y: y)); c.addQuadCurve(to: CGPoint(x: x + cos(a) * l, y: y + sin(a) * l), control: CGPoint(x: x + cos(a) * l / 2 - sin(a) * bend, y: y + sin(a) * l / 2 + cos(a) * bend)); c.strokePath()
        }
        return c.makeImage()
    }()
}
private nonisolated extension CGFloat { var f: Float { Float(self) } }
private nonisolated extension Array {
    func prefixed(_ part: Double) -> [Element] { Array(prefix(Swift.max(2, Int((Double(count) * part).rounded(.up))))) }
}

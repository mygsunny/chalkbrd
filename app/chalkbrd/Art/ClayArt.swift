import Metal
import SwiftUI
import Synchronization

/// Modelling clay, as in a film of clay puppets or a picture book made of plasticine: every stroke is a soft lump, a rolled sausage, a thumb smear or a dent, with real
/// height and light from the upper left. How it stands and how the light falls on it is worked out for every dot on the graphics card (`Kiln`) and kept as a picture.
struct ClayArt: Art {
    let guide = ArtGuide(role: "a master of modelling clay, who makes picture books and puppet films out of plasticine",
        craft: ClayArt.craft, colors: ClayArt.colors,
        colorRule: "They are sticks of plasticine: matte, full, cheerful. \"d\" is a second clay kneaded into the first: with \"smear\" the colour runs from \"c\" at the top to \"d\" at the bottom, with \"pellets\", \"strand\" and \"blades\" the pieces are of both, with \"lump\" and \"slab\" it is marbled, only for stones, the sun, planets and sweets, never for people and animals, with \"eye\" it is the lid. \"\" is one colour. NEVER draw shadows, highlights or outlines: the lamp makes them. What lies on something has another colour or is clearly lighter or darker, or it is not seen. Bright, simple characters stand against a calm background of another colour: an orange fox before blue or green, not before orange.",
        manners: ["lump", "slab", "roll", "strand", "blades", "pellets", "smear", "dent", "bead", "eye"], hasSecond: true, hasSize: true, strokes: 18, points: 12, steps: "5 to 8", without: ["hatch"])
    static let colors: [(name: String, hex: Int)] = [
        ("white", 0xF6F0E2), ("cream", 0xF3DDB0), ("peach", 0xF4B68C), ("tan", 0xCB8F58), ("caramel", 0xA9652F), ("brown", 0x7A4526), ("dark brown", 0x4B2B1E), ("black", 0x27242B),
        ("light gray", 0xBDBCC0), ("gray", 0x85858E), ("dark gray", 0x51525E), ("red", 0xD8332A), ("dark red", 0x8E2026), ("orange", 0xF0741E), ("amber", 0xF79F1F), ("yellow", 0xFBCB2D), ("lemon", 0xF8E676),
        ("lime", 0x9CC63B), ("green", 0x4F9F3B), ("dark green", 0x2C6B3C), ("olive", 0x7C8436), ("mint", 0x9BD9B8), ("teal", 0x1F9A97), ("sky blue", 0x7CC4EA), ("blue", 0x2F78CF), ("dark blue", 0x234B93), ("night blue", 0x1E2A5C),
        ("lilac", 0xB9A0E0), ("purple", 0x7B4BB0), ("dark purple", 0x45306F), ("pink", 0xF38FB0), ("magenta", 0xCF3F84)]
    let letters = ArtLetters(font: "ArialRoundedMTBold", color: Shade(255, 248, 230).color, halo: Shade(74, 40, 36).color, titleSize: 19)

    static let craft = """
    You do not draw lines on paper, you press lumps of clay on a board and a lamp shines on them from the upper left. All is THICK, ROUND, SOFT, PLUMP AND FUNNY: few big lumps, each like a cushion, small ones pressed on top. No outline, no flat sign, no thin tip: what is thinner than 8 breaks off.
      - THE WAYS TO WORK, "m", with the size "s" (0 is the usual one):
        - lump: an inflated body, for heads, bodies, stones, clouds, noses, hats, cars. "s" is how high it stands: 0 usual, 12 low, 50 a ball.
        - slab: rolled out flat, with a round rim: walls, doors, shirts, patches, bellies, sails, leaves, books, sand.
        - roll: an open line becomes a sausage, "s" thick (8 to 70): arms and legs 30 to 50, branches 20 to 50, tails, whiskers 8, ropes 8, smoke, rays, frames, spirals for snails and curls.
        - strand: a closed shape becomes many thin strings side by side along its length, for locks of hair, a plait, a mane, straw, a waterfall; each such shape is clearly longer than wide, as the strings run its long way; "s" one string, 8 to 16. An open line is a bunch, "s" wide in all.
        - blades: an open line along the ground grows short pointed blades standing up on it, "s" tall (25 to 70): grass, reeds, flames. A closed shape is a whole lawn of them.
        - pellets: a closed shape is covered with little pressed balls, "s" each (14 to 34): the leaves of a tree, a bush, wool, foam, gravel, flower beds, a cloud of ash. The best way for every crown of a tree: "c" and "d" two greens.
        - smear: a closed shape spread with thumbs, for the great surfaces: sky, sea, river, hills, ground, a wall. "c" at the top runs into "d" at the bottom.
        - dent: pressed in with a tool. An open line is a groove, "s" 6 to 12: smiles, closed eyes, fingers, seams, wood grain, wing feathers. A closed shape is a hollow: an open mouth, a hole, a window. "c" is much darker than what it is pressed into.
        - bead: a hard shiny ball: button eyes, a wet nose, buttons, berries, drops, balls, the lamp of a car.
        - eye: ONE oval is a whole eye, a white ball with a black pupil and a gleam. "s" is where it looks, as the hour of a clock: 12 up, 3 right, 6 down, 9 left, 0 at us. "d" is the colour of a sleepy lid, usually "". "c" white; amber for an owl.
      - CHARACTERS are puppets: the HEAD IS HUGE, 40 to 50 of 100 parts of the height, the body a pear or an egg, short thick legs with round feet, sausage arms with a ball for a hand. The one who matters is 260 to 400 high. The face looks at us or half to the side, never a strict profile. In this order: tail and what is behind, legs and feet, body (lump, 8 to 10 points), belly (slab), arms, ears, HEAD (lump, 8 to 10 points), light cheeks or muzzle (slab, or a low lump), nose (bead), eyes, mouth.
        - A FACE on a head 200 wide with its centre at 500,300: eyes {"k":"b","p":[440,250,492,312],"f":"oval","c":"white","d":"","m":"eye","s":4} and [508,250,560,312], close together, high on the head, both looking the same way at what matters; nose bead [480,318,520,346] on a muzzle; mouth {"k":"l","p":[462,362,500,382,540,360],"f":"os","c":"dark brown","d":"","m":"dent","s":8}; a joyful mouth is a closed dent "dark red" with a pink lump as its tongue; cheeks two pink slabs 34 wide. Brows are short rolls 8 to 10 thick and say what one feels. Eyes at least 36 wide, or beads of 18 for small ones.
        - A FOX: orange lump head, wide with round cheeks, 230 wide and 180 high; two big ears, rounded triangles 70 wide and 90 high, drawn BEFORE the head, with a dark brown or cream slab inside; two cream slabs as cheeks that meet at the black nose; a bushy tail, one fat orange lump of 8 to 10 points like a big drop, nearly as wide as the body, that curls up beside it, with a cream lump as its round tip; dark brown feet. A DOG: long hanging ears as lumps over the head, a big low muzzle, a tongue. AN OWL: an egg, a tan slab as its belly with a scatter of 8 cream "dash" grains as feathers, two eyes 60 wide in cream slabs, amber beak lump, wings as slabs at the sides, roll toes over the branch. A PERSON: a round peach, tan or brown head with small ears and a ball nose, a lump of the same clay as the head or a little redder, never a bead; hair of strands, a beard of white or gray pellets; 2 or 3 locks that hang or blow in the wind, a dress or jumper as one lump with buttons, sausage arms, big shoes.
      - NATURE: a TREE is a trunk 70 to 160 wide that spreads into roots at its foot, lump, with 3 to 5 dent grooves "s" 8, 2 or 3 roll branches 25 to 45, and 3 to 5 crowns of pellets that overlap, each 180 to 360 wide, some darker behind. A bush is pellets, a fir a stack of 3 lumps. FLOWERS: 5 balls around a bead on a roll. CLOUDS: 1 lump of 3 or 4 bulges, white. WATER is a smear with 3 to 6 light roll waves "s" 10 on it and a few white pellets as foam. FIRE and lava: fat rolls and drops that run down, amber and yellow on red. SMOKE is lumps or pellets, one behind another. RAIN: short slanting rolls, stars: scatter "star", snow: scatter "dot".
      - THE SCENE is a stage in layers that overlap, each clearly another colour: 1. a smear of sky over the WHOLE page, 0,0 to 1000,625. 2. far hills, paler, smear. 3. the ground, smear, its edge a soft wave, the lower 30 to 40 percent. 4. the big thing at one side, such as the tree, which may run out of the page. 5. the characters, the largest and brightest, before a calm place of the background. 6. at the very front in a corner blades of grass, a stone, a mushroom, a flower. Let things overlap, and hide feet in the grass. Humour is welcome: a snail on the root, a hat too large.
      - LIGHT AND HOUR are told by the colours of the clay: SUNSET: the sky smear "pink" to "amber", or "purple" to "orange", the sun a big yellow lump half behind the hill, purple hills. NIGHT: sky "night blue" to "purple" or "dark blue", hills "dark purple", ground "dark green", a tree drawn anew with crowns of "dark green" and "dark blue"; the moon a big cream lump with 3 dents, scatter of 8 to 14 yellow stars of size 16 to 26 in a box beside the moon, not behind it; the characters keep their bright colours. WIND: spiral rolls "s" 9 in white, hair, scarf and grass all blown to one side. JOY or a bump: small stars and drops around the head.
      - EXPLAINING: build a thick model, cut open like a cake: the outside a lump, the cut face a slab in other colours, each layer its own slab with its own clear colour, what flows in it a bright lump or roll. Around it a calm background with free room for names of 1 to 3 words, and arrows (fat rolls, "s" 16 to 22, red or white) where something moves. Names stand on the calm background beside the part, not on it.
      - scatter and rows are little pieces of clay too: "dot" balls, "dash" grains (12 to 25 of them, near the colour of the ground), "star" stars, "tree" tiny firs, "box" bricks and windows.
    """

    // MARK: What a stroke is made of

    func margin(_ s: ArtStroke) -> CGFloat {
        switch s.manner {
        case "blades": thick(s, 40) * 1.2 + 10
        case "roll", "strand", "dent", "pellets": thick(s, 20) / (s.isFilled ? 1.6 : 2) + 18
        default: s.isFilled ? 24 : thick(s, 14) + 18
        }
    }
    /// The figure "s" in points of the page.
    private func thick(_ s: ArtStroke, _ usual: Double) -> CGFloat { min(110, max(4, s.size > 0 ? s.size : usual)) * 0.6 }
    func ground(_ size: CGSize, _ c: inout GraphicsContext) {
        let r = CGRect(origin: .zero, size: size)
        c.fill(Path(r), with: .color(Shade(228, 205, 170).color))
        let key = Kiln.Key(points: [Int(size.width), Int(size.height)], tint: 0, manner: "ground", isSmall: isSmall(c))
        if let cast = Kiln.cast(key, make: { smear(Repeat.corners(r.insetBy(dx: -14, dy: -14)), Shade(232, 210, 176), Shade(222, 197, 160), seed: 5, fine: key.isSmall ? 1 : 2) }) { c.draw(cast, at: .zero) }
    }
    /// The lamp stands at the upper left, so the far corner of the board is a little darker.
    func finish(_ size: CGSize, _ c: inout GraphicsContext) { if let lamp = Self.lamp { c.draw(Image(decorative: lamp, scale: 1), in: CGRect(origin: .zero, size: size)) } }
    /// As a picture: a gradient that lets something through is painted opaque in a PDF, and nothing would be left of the page.
    private static let lamp: CGImage? = {
        let w = 300, h = 188
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let parts: [CGFloat] = [1, 0.957, 0.839, 0.10, 1, 0.957, 0.839, 0, 0.149, 0.055, 0.157, 0, 0.149, 0.055, 0.157, 0.20]
        guard let g = CGGradient(colorSpace: space, colorComponents: parts, locations: [0, 0.45, 0.45, 1], count: 4) else { return nil }
        let at = CGPoint(x: Double(w) * 0.3, y: Double(h) * 0.82)
        c.drawRadialGradient(g, startCenter: at, startRadius: 0, endCenter: at, endRadius: Double(w) * 0.86, options: .drawsAfterEndLocation)
        return c.makeImage()
    }()
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let b = r.insetBy(dx: -11, dy: -1), key = Kiln.Key(points: [Int(b.width), Int(b.height)], tint: 1, manner: "plate", isSmall: isSmall(c))
        if let cast = Kiln.cast(key, make: { closed(Self.softened(Repeat.corners(CGRect(origin: .zero, size: b.size)), by: 9), Shade(hex: 0xB5532E), nil, "slab", high: 12, seed: 3, fine: key.isSmall ? 1.4 : 4) }) { c.draw(cast, at: b.origin) }
    }
    func words(_ s: ArtStroke) -> Color { s.tint.light > 0.55 ? Shade(66, 34, 30).color : Shade(255, 248, 230).color }
    /// The thumb kneads a lump from its middle outwards.
    func hand(_ s: ArtStroke) -> CGPoint? {
        guard s.isFilled, s.manner != "smear", s.manner != "pellets" else { return nil }
        let b = s.bounds, a = s.drawn * 2.5 * 2 * .pi, far = 0.36 * s.drawn
        return CGPoint(x: b.midX + b.width * far * cos(a), y: b.midY + b.height * far * sin(a))
    }
    private func isSmall(_ c: GraphicsContext) -> Bool { let k = abs(c.transform.a); return k > 0 && k < 0.6 && k * c.environment.displayScale < 0.9 }

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        if s.many != nil { return pieces(s, &c) }
        let way = s.way
        guard way.count > 1 else { return }
        let o = s.bounds.origin, isSmall = isSmall(c)
        // As in a film of clay the thing moves from picture to picture, about a dozen of them, and not evenly.
        let steps = s.manner == "smear" || s.manner == "pellets" || !s.isFilled ? 18.0 : 11.0, step = s.drawn >= 1 ? 0 : Int((s.drawn * steps).rounded(.down)) + 1, part = step == 0 ? 1 : min(1, Double(step) / steps)
        // What reaches the edge of the page goes on beyond it, so that no round rim is seen there.
        let low = CGRect(x: 2, y: 2, width: Pad.wide - 4, height: Pad.wide * Pad.height - 4)
        let bleeds = s.isFilled && (way.contains { !low.contains($0) })
        func local(_ p: CGPoint) -> CGPoint {
            guard bleeds else { return CGPoint(x: p.x - o.x, y: p.y - o.y) }
            return CGPoint(x: p.x - o.x + (p.x < low.minX ? -14 : p.x > low.maxX ? 14 : 0), y: p.y - o.y + (p.y < low.minY ? -14 : p.y > low.maxY ? 14 : 0))
        }
        var key = Kiln.Key(points: s.corners.flatMap { p in let q = local(p); return [Int((q.x * 8).rounded()), Int((q.y * 8).rounded())] }, tint: s.paint.tint, other: s.paint.other, manner: s.manner, size: Int(s.size), step: step, isSmall: isSmall)
        key.form = (s.isFilled ? 1 : 0) + (s.isSmooth ? 2 : 0) + (s.isArrow ? 4 : 0)
        let seed = s.paint.tint % 97 + s.corners.count * 7 + Int(s.bounds.width / 5 + 0.137), fine = isSmall ? 1.0 : step > 0 ? 1.7 : 0
        if s.isFilled, s.manner == "eye" { return eye(s, part, isSmall, &c) }
        guard let cast = Kiln.cast(key, make: { make(s, way.map(local), part: part, seed: seed, fine: fine) }) else {
            // Without a graphics card there is still the shape.
            if s.isFilled { c.fill(s.area, with: .color(s.tint.color.opacity(s.drawn))) } else { c.stroke(ArtStroke.path(ArtStroke.first(s.drawn, of: way)), with: .color(s.tint.color), style: StrokeStyle(lineWidth: thick(s, 14), lineCap: .round)) }
            return
        }
        c.draw(cast, at: o)
        if s.isArrow { arrowHead(s, way, seed, isSmall, &c) }
    }
    /// How finely a picture of this width is worked out: dots for a point of the page. A small thing is seen from near, a sky is soft anyway.
    private static func fineness(_ b: CGRect) -> Double { max(2.7, min(4.6, sqrt(420_000 / Double(max(b.width * b.height, 1))))) }

    private func make(_ s: ArtStroke, _ way: [CGPoint], part: Double, seed: Int, fine: Double) -> Kiln.Order {
        let second = s.paint.other.map { Shade(hex: $0) }
        guard s.isFilled else {
            switch s.manner {
            case "blades": return bunch(Self.blades(along: way, tall: thick(s, 42), seed: seed), s.tint, second, part: part, seed: seed, fine: fine)
            case "strand":
                let wide = thick(s, 40), n = max(3, min(9, Int(wide / 5))), line = ArtStroke.even(way, step: max(3, Brush.length(way) / 26))
                return bunch((0..<n).map { j in
                    let at = (Double(j) + 0.5) / Double(n) - 0.5
                    // Together at the root, loose at the tips.
                    return Kiln.Strand(points: Self.beside(line, by: { t in at * wide * (0.45 + 0.75 * t) + Self.off(seed + j, Int(t * 5)) * 0.8 }), from: wide / Double(n) * 0.75, to: wide / Double(n) * 0.34, mix: Self.chance(seed, j), z: Self.chance(j, seed) * 1.6)
                }, s.tint, second, part: part, seed: seed, fine: fine)
            default:
                let isDent = s.manner == "dent", wide = thick(s, isDent ? 8 : 15)
                // A sausage bends, it has no corner.
                var line = ArtStroke.first(part, of: way.count > 2 ? Self.bent(way, by: wide * 0.8 + 4) : way)
                if s.isArrow { line = Self.short(line, by: wide * 1.3) }
                let dense = line.count > 2 ? line : ArtStroke.even(line, step: max(1.6, Brush.length(line) / 130)) + [line.last ?? .zero]
                let r = wide / 2, n = Double(max(1, dense.count - 1)), far = Brush.length(dense)
                let caps = zip(dense, dense.dropFirst()).enumerated().map { i, e in
                    // Rolled by hand it is not equally thick everywhere.
                    let thick = { (k: Int) in r * (1 + (isDent ? 0 : 0.07 * sin(Double(k) / n * far / 11 + Double(seed)) + 0.03 * sin(Double(k) / n * far / 4.7 + Double(seed)))) }
                    return Kiln.Cap(a: e.0, b: e.1, from: thick(i), to: thick(i + 1))
                }
                return order(caps.isEmpty ? [Kiln.Cap(a: line[0], b: line[0], from: r, to: r)] : caps, s.tint, second, isDent: isDent, high: wide, gloss: s.manner == "bead", seed: seed, fine: fine)
            }
        }
        switch s.manner {
        case "smear": return smear(way, s.tint, second, seed: seed, fine: fine, part: part)
        case "pellets": return pellets(way, thick(s, 22), s.tint, second, part: part, seed: seed, fine: fine)
        case "strand": return bunch(Self.combed(way, thick(s, 11), seed: seed), s.tint, second, part: part, seed: seed, fine: fine)
        case "blades": return bunch(Self.lawn(way, thick(s, 42), seed: seed), s.tint, second, part: part, seed: seed, fine: fine)
        default:
            var edge = Self.softened(way, by: s.manner == "bead" ? 3 : 8), high = s.size > 0 ? thick(s, 20) : 0
            if part < 1 {
                // A ball is laid down and pressed until it has its shape.
                let b = Self.bounds(edge), m = CGPoint(x: b.midX, y: b.midY), r = 0.24 * sqrt(b.width * b.height), e = 1 - pow(1 - part, 2.2)
                edge = edge.map { p in let x = p.x - m.x, y = p.y - m.y, d = max(0.01, hypot(x, y)), k = r / d * (1 - e) + e; return CGPoint(x: m.x + x * k, y: m.y + y * k) }
                if s.manner == "lump" { high = (high > 0 ? high : 26) + 14 * (1 - e) }
            }
            return closed(edge, s.tint, second, s.manner, high: high, seed: seed, fine: fine)
        }
    }
    private func closed(_ edge: [CGPoint], _ tint: Shade, _ second: Shade?, _ manner: String, high: Double, seed: Int, fine: Double) -> Kiln.Order {
        let b = Self.bounds(edge), inner = Self.inner(edge, b)
        var o = Kiln.Order(edge: Self.thinned(edge), caps: [], tint: tint, second: second, box: b)
        o.seed = Double(seed); o.fine = fine > 0 ? fine : Self.fineness(b); o.rough = min(1, inner / 14)
        switch manner {
        case "dent": o.isDent = true; o.high = min(4, max(1.2, inner * 0.35))
        case "slab": o.high = min(high > 0 ? high * 0.5 : 4.5, inner * 1.1); o.cap = 2.2 + o.high * 0.25
        case "bead": o.high = inner * 1.9; o.cap = 400; o.gloss = 1; o.rough = 0
        // The larger a lump, the flatter it is against its width.
        default: o.high = min(high > 0 ? high : 34, inner * 1.6); o.cap = high > 0 ? 10 + high : 34
        }
        o.shadow = o.isDent ? 0 : min(9, 1.6 + 0.32 * min(inner, o.high * 1.2))
        return o
    }
    private func order(_ caps: [Kiln.Cap], _ tint: Shade, _ second: Shade?, isDent: Bool = false, high: Double, gloss: Bool = false, seed: Int, fine: Double) -> Kiln.Order {
        let b = Self.bounds(caps.flatMap { c in let r = max(c.from, c.to); return [CGPoint(x: min(c.a.x, c.b.x) - r, y: min(c.a.y, c.b.y) - r), CGPoint(x: max(c.a.x, c.b.x) + r, y: max(c.a.y, c.b.y) + r)] })
        var o = Kiln.Order(edge: [], caps: caps, tint: tint, second: second, box: b)
        o.seed = Double(seed); o.fine = fine > 0 ? fine : Self.fineness(b); o.isDent = isDent; o.high = isDent ? min(3, high * 0.45) : high; o.gloss = gloss ? 1 : 0; o.rough = min(0.8, high / 26); o.shadow = isDent ? 0 : min(7, 1.2 + high * 0.24)
        return o
    }
    private func bunch(_ all: [Kiln.Strand], _ tint: Shade, _ second: Shade?, part: Double, seed: Int, fine: Double) -> Kiln.Order {
        // One string after the other is laid down.
        let far = part * Double(all.count), shown = all.prefix(max(1, Int(far.rounded(.up))))
        let caps = shown.enumerated().flatMap { i, s in
            let line = ArtStroke.first(max(0.12, min(1, far - Double(i))), of: s.points), n = Double(max(1, line.count - 1))
            return zip(line, line.dropFirst()).enumerated().map { k, e in Kiln.Cap(a: e.0, b: e.1, from: s.swell.isEmpty ? s.from + (s.to - s.from) * Double(k) / n : s.swell[min(k, s.swell.count - 1)], to: s.swell.isEmpty ? s.from + (s.to - s.from) * Double(k + 1) / n : s.swell[min(k + 1, s.swell.count - 1)], mix: s.mix, z: s.z, light: s.light, of: i) }
        }
        return order(caps, tint, second ?? tint.mixed(0.16, of: Shade(255, 236, 190)), high: 9, seed: seed, fine: fine)
    }
    /// Little balls pressed on side by side, over the whole of a shape and a little over its edge.
    private func pellets(_ way: [CGPoint], _ each: Double, _ tint: Shade, _ second: Shade?, part: Double, seed: Int, fine: Double) -> Kiln.Order {
        let b = Self.bounds(way), gap = max(each * 0.72, sqrt(b.width * b.height / 420))
        var caps: [Kiln.Cap] = [], y = b.minY + gap * 0.3, row = 0
        while y < b.maxY {
            var x = b.minX + (row % 2 == 0 ? 0.2 : 0.7) * gap
            while x < b.maxX {
                let i = caps.count + row * 31, p = CGPoint(x: x + gap * 0.32 * Self.off(seed + i, 1), y: y + gap * 0.32 * Self.off(seed + i, 2))
                if Repeat.holds(way, p) {
                    // The whole is round too: lighter at the upper left, darker below.
                    let u = (p.x - b.midX) / max(1, b.width), v = (p.y - b.midY) / max(1, b.height)
                    let long = gap * 0.22 * Self.off(i, 5), a = Self.chance(i, 6) * .pi
                    caps.append(Kiln.Cap(a: CGPoint(x: p.x - long * cos(a), y: p.y - long * sin(a)), b: CGPoint(x: p.x + long * cos(a), y: p.y + long * sin(a)), from: gap * (0.60 + 0.16 * Self.chance(i, 3)), to: gap * (0.60 + 0.16 * Self.chance(i, 3)), mix: Self.chance(seed + i, 4), z: Self.chance(i, 7) * gap * 0.45, light: 1 - 0.20 * u - 0.30 * v, of: caps.count))
                }
                x += gap
            }
            y += gap * 0.86; row += 1
        }
        if caps.isEmpty { caps = [Kiln.Cap(a: CGPoint(x: b.midX, y: b.midY), b: CGPoint(x: b.midX, y: b.midY), from: each / 2, to: each / 2)] }
        var o = order(Array(caps.prefix(max(1, Int(part * Double(caps.count))))), tint, second ?? tint.mixed(0.2, of: Shade(255, 240, 190)), high: gap, seed: seed, fine: fine)
        o.isPressed = true; o.shadow = min(6, 2 + gap * 0.3)
        return o
    }
    /// Clay spread with the thumb in strokes that follow the upper edge of the shape, one row after the other.
    private func smear(_ way: [CGPoint], _ tint: Shade, _ second: Shade?, seed: Int, fine: Double, part: Double = 1) -> Kiln.Order {
        let edge = Self.softened(way, by: 6), b = Self.bounds(edge), wide = max(7, min(24, b.height / 5)), rows = max(2, Int((b.height / (wide * 1.05)).rounded(.up))), long = max(24, min(84, b.width / 4))
        let columns = 40, sides = (0...columns).map { Self.cut(edge, at: b.minX + b.width * (0.002 + 0.996 * Double($0) / Double(columns))) ?? (b.minY, b.maxY) }
        func at(_ x: Double, _ v: Double) -> CGPoint {
            let f = min(Double(columns) - 0.001, max(0, (x - b.minX) / max(1, b.width) * Double(columns))), i = Int(f), t = f - Double(i), top = sides[i].0 + (sides[i + 1].0 - sides[i].0) * t, low = sides[i].1 + (sides[i + 1].1 - sides[i].1) * t
            return CGPoint(x: x, y: top + (max(low, b.maxY * 0.5 + top * 0.5) - top) * v)
        }
        var caps: [Kiln.Cap] = []
        for row in 0..<rows {
            var x = b.minX - long * Self.chance(seed + row, 1), line: [Kiln.Cap] = []
            while x < b.maxX + long * 0.2 {
                let i = row * 57 + line.count, l = long * (0.75 + 0.6 * Self.chance(seed + i, 2)), v = (Double(row) + 0.5 + 0.75 * Self.off(seed + i, 3)) / Double(rows)
                let p = at(x, v), q = at(x + l, v + 0.95 / Double(rows) * Self.off(i, 4)), m = at(x + l / 2, v + 0.25 / Double(rows) * Self.off(i, 11))
                let bend = (m.y - (p.y + q.y) / 2) + 5 * Self.off(i, 9), mix = max(0, min(1, v + 0.13 * Self.off(seed + i, 5)))
                let r = wide * (0.78 + 0.3 * Self.chance(i, 6)), back = Self.chance(i, 7) < 0.3
                line.append(Kiln.Cap(a: back ? q : p, b: back ? p : q, from: r, to: r, mix: mix, z: back ? -bend : bend, light: 1 + 0.045 * Self.off(i, 8)))
                x += l * 0.6
            }
            caps += row % 2 == 0 ? line : line.reversed()
        }
        // More than these are not needed for a page, and each costs time at every dot.
        var o = Kiln.Order(edge: Self.thinned(edge), caps: Array(caps.prefix(max(1, Int((part * Double(caps.count)).rounded(.up))))), tint: tint, second: second, box: b)
        o.isSmeared = true; o.isPart = part < 1; o.seed = Double(seed); o.fine = fine > 0 ? fine : Self.fineness(b); o.high = 5; o.cap = 3; o.rough = 0.8; o.shadow = 3.6
        return o
    }

    // MARK: Whole things made of several lumps

    private func small(_ edge: [CGPoint], _ tint: Shade, _ manner: String, high: Double = 0, at p: CGPoint, name: Int, isSmall: Bool, _ c: inout GraphicsContext) {
        let key = Kiln.Key(points: edge.flatMap { [Int(($0.x * 8).rounded()), Int(($0.y * 8).rounded())] }, tint: tint.hexed, manner: manner + "+", size: Int(high * 10), step: name, isSmall: isSmall)
        if let cast = Kiln.cast(key, make: { closed(edge, tint, nil, manner, high: high, seed: name, fine: isSmall ? 1.2 : 0) }) { c.draw(cast, at: p) }
    }
    /// A white ball, a black one for the pupil, and a lid.
    private func eye(_ s: ArtStroke, _ part: Double, _ isSmall: Bool, _ c: inout GraphicsContext) {
        let b = s.bounds, m = CGPoint(x: b.midX, y: b.midY), pop = part < 0.5 ? 0.3 + 1.5 * part : 1.05 - 0.05 * min(1, (part - 0.5) * 2)
        func oval(_ w: Double, _ h: Double) -> [CGPoint] { (0..<40).map { let a = Double($0) / 40 * 2 * .pi; return CGPoint(x: w / 2 * cos(a), y: h / 2 * sin(a)) } }
        small(oval(b.width * pop, b.height * pop), s.tint, "bead", at: m, name: 1, isSmall: isSmall, &c)
        guard part > 0.5 else { return }
        let r = min(b.width, b.height) * 0.5, hour = s.size.truncatingRemainder(dividingBy: 12), looks = s.size > 0, a = hour / 12 * 2 * .pi - .pi / 2, far = looks ? 0.36 : 0
        let at = CGPoint(x: m.x + (b.width / 2 - r * 0.2) * far * cos(a), y: m.y + (b.height / 2 - r * 0.2) * far * sin(a)), d = r * 1.08
        small(oval(d, d * min(1.2, b.height / b.width)), Shade(hex: 0x27242B), "bead", at: at, name: 2, isSmall: isSmall, &c)
        if let lid = s.paint.other {
            let w = b.width * 1.1, h = b.height * 1.1
            small((0...20).map { let a = .pi + Double($0) / 20 * .pi; return CGPoint(x: w / 2 * cos(a), y: h / 2 * sin(a)) } .map { CGPoint(x: $0.x, y: $0.y * 1.02 - h * 0.05) }, Shade(hex: lid), "lump", high: r * 0.9, at: m, name: 3, isSmall: isSmall, &c)
        }
    }
    private func arrowHead(_ s: ArtStroke, _ way: [CGPoint], _ seed: Int, _ isSmall: Bool, _ c: inout GraphicsContext) {
        guard s.drawn > 0.12 else { return }
        // It goes in front of the shaft while that is rolled out.
        let line = ArtStroke.first(s.drawn, of: way), wide = max(9, thick(s, 15)), tip = line[line.count - 1], back = Self.short(line, by: wide * 1.2).last ?? line[0]
        let a = atan2(tip.y - back.y, tip.x - back.x), turn = { (x: Double, y: Double) in CGPoint(x: (x * cos(a) - y * sin(a)) * wide, y: (x * sin(a) + y * cos(a)) * wide) }
        let edge = Self.softened([turn(0.25, 0), turn(-1.75, -1.35), turn(-1.35, 0), turn(-1.75, 1.35)], by: wide * 0.3)
        small(edge, s.tint, "lump", high: wide, at: tip, name: 4, isSmall: isSmall, &c)
    }
    /// Balls, grains, stars, firs and bricks. A few different ones are made and used again and again.
    private func pieces(_ s: ArtStroke, _ c: inout GraphicsContext) {
        guard let many = s.many else { return }
        let all = s.pieces, far = s.drawn * Double(all.count), isSmall = isSmall(c), size = min(many.size * Pad.wide, 60), room = many.room * Pad.wide
        for (i, piece) in all.prefix(Int(far.rounded(.up))).enumerated() {
            guard let first = piece.first else { continue }
            let kind = Int(s.chance(i, 11) * 5), b = Self.bounds(piece.flatMap(\.points)), m = CGPoint(x: b.midX, y: b.midY), k = (0.8 + 0.1 * Double(kind)) * (far - Double(i) < 1 ? 0.6 : 1), tilt = 0.5 * Self.off(kind, 3)
            func grain(_ w: Double, _ h: Double, _ tilt: Double) -> [CGPoint] { (0..<24).map { let a = Double($0) / 24 * 2 * .pi, x = w / 2 * cos(a), y = h / 2 * sin(a); return CGPoint(x: x * cos(tilt) - y * sin(tilt), y: x * sin(tilt) + y * cos(tilt)) } }
            switch many.what {
            case .dot: let d = (many.kind == .rows ? min(room * 0.6, 26) : size) * k; small(grain(d, d * 0.92, tilt), s.tint, "lump", high: d, at: m, name: kind, isSmall: isSmall, &c)
            case .star:
                let r = size / 2 * 1.15 * k
                small(Self.softened((0..<10).map { let a = Double($0) / 10 * 2 * .pi - .pi / 2 + tilt * 0.6, q = $0 % 2 == 0 ? r : r * 0.5; return CGPoint(x: q * cos(a), y: q * sin(a)) }, by: r * 0.14), s.tint, "lump", high: r * 1.1, at: m, name: kind, isSmall: isSmall, &c)
            case .dash where many.kind == .scatter: small(grain(size * k, max(3, size * 0.32), tilt * 0.8), s.tint, "lump", high: size * 0.5, at: m, name: kind, isSmall: isSmall, &c)
            case .dash: small(grain(b.width * k, min(9, max(3.4, b.width * 0.22)), tilt * 0.1), s.tint, "lump", high: 8, at: m, name: kind, isSmall: isSmall, &c)
            case .post: small(Self.softened(Repeat.corners(CGRect(x: -min(7, max(1.8, room * 0.22)), y: -b.height / 2, width: 2 * min(7, max(1.8, room * 0.22)), height: b.height)), by: 5), s.tint, "lump", at: m, name: 1, isSmall: isSmall, &c)
            case .box: small(Self.softened(Repeat.corners(CGRect(x: -b.width / 2 * 1.1, y: -b.height / 2 * 1.1, width: b.width * 1.1, height: b.height * 1.1)), by: min(4, b.height * 0.2)), s.tint.mixed(0.07 * Double(kind) / 4, of: Shade(40, 20, 20)), "slab", at: m, name: kind, isSmall: isSmall, &c)
            case .tree:
                let h = size * k
                small(Self.softened(Repeat.corners(CGRect(x: -h * 0.09, y: h * 0.2, width: h * 0.18, height: h * 0.32)), by: 2), Shade(hex: 0x7A4526), "lump", at: m, name: 9, isSmall: isSmall, &c)
                for (j, y) in [0.3, 0.02, -0.25].enumerated() { let w = h * (0.42 - 0.1 * Double(j)); small(Self.softened([CGPoint(x: 0, y: -h * 0.3), CGPoint(x: w, y: h * 0.09), CGPoint(x: -w, y: h * 0.09)], by: h * 0.09), s.tint, "lump", at: CGPoint(x: m.x, y: m.y + h * y), name: j, isSmall: isSmall, &c) }
            default:
                let line = first.smooth ? Brush.curve(first.points, closed: false) : first.points, o = b.origin, wide = many.kind == .hatch ? min(5, max(2, room * 0.4)) : min(6, max(2.4, size * 0.16))
                let key = Kiln.Key(points: [Int(b.width * 4), Int(b.height * 4), kind], tint: s.paint.tint, manner: "curl", size: Int(wide * 8), isSmall: isSmall)
                if let cast = Kiln.cast(key, make: { order(zip(line, line.dropFirst()).map { Kiln.Cap(a: CGPoint(x: $0.x - o.x, y: $0.y - o.y), b: CGPoint(x: $1.x - o.x, y: $1.y - o.y), from: wide / 2, to: wide / 2) }, s.tint, nil, high: wide, seed: kind, fine: isSmall ? 1.2 : 0) }) { c.draw(cast, at: o) }
            }
        }
    }

    // MARK: Shapes

    private static func chance(_ i: Int, _ k: Int) -> Double { let x = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453; return x - x.rounded(.down) }
    private static func off(_ i: Int, _ k: Int) -> Double { chance(i, k) * 2 - 1 }
    static func bounds(_ p: [CGPoint]) -> CGRect {
        guard let f = p.first else { return .zero }
        var (a, b, c, d) = (f.x, f.y, f.x, f.y)
        for q in p { a = min(a, q.x); b = min(b, q.y); c = max(c, q.x); d = max(d, q.y) }
        return CGRect(x: a, y: b, width: c - a, height: d - b)
    }
    /// Clay has no sharp corners: every point becomes the middle of its neighbours along the edge.
    static func softened(_ way: [CGPoint], by radius: Double) -> [CGPoint] {
        let b = bounds(way), far = Brush.length(way + way.prefix(1)), step = max(0.5, far / 300), p = ArtStroke.even(way, step: step, closed: true), n = p.count
        // Thin things keep their form.
        let reach = min(radius, 0.12 * min(b.width, b.height) + 0.6), m = min(n / 6, Int((reach / step).rounded()))
        guard m > 0, n > 8 else { return p }
        // Twice, so that a corner runs evenly into its sides.
        return (0..<2).reduce(p) { p, _ in
            var sum = (-m...m).reduce(CGPoint.zero) { let q = p[($1 + n) % n]; return CGPoint(x: $0.x + q.x, y: $0.y + q.y) }, out: [CGPoint] = []
            for i in 0..<n {
                out.append(CGPoint(x: sum.x / Double(2 * m + 1), y: sum.y / Double(2 * m + 1)))
                let new = p[(i + m + 1) % n], old = p[(i - m + n) % n]
                sum = CGPoint(x: sum.x + new.x - old.x, y: sum.y + new.y - old.y)
            }
            return out
        }
    }
    static func bent(_ way: [CGPoint], by radius: Double) -> [CGPoint] {
        let step = max(1.2, Brush.length(way) / 150), p = ArtStroke.even(way, step: step), m = max(1, Int(radius / step))
        return p.indices.map { i in
            let far = min(m, i, p.count - 1 - i), near = p[(i - far)...(i + far)]
            return CGPoint(x: near.reduce(0) { $0 + $1.x } / Double(near.count), y: near.reduce(0) { $0 + $1.y } / Double(near.count))
        }
    }
    /// Without the points that lie on a straight line between others: each costs time at every dot of the picture.
    static func thinned(_ p: [CGPoint]) -> [CGPoint] {
        guard p.count > 8 else { return p }
        var out = [p[0]], last = 0
        for i in 2..<p.count {
            let a = p[last], b = p[i], d = max(0.001, hypot(b.x - a.x, b.y - a.y))
            if (last + 1..<i).contains(where: { abs((p[$0].x - a.x) * (b.y - a.y) - (p[$0].y - a.y) * (b.x - a.x)) / d > 0.07 }) || i - last > 60 { out.append(p[i - 1]); last = i - 1 }
        }
        return out + [p[p.count - 1]]
    }
    /// How far the middle of its thickest place is from the edge.
    static func inner(_ edge: [CGPoint], _ b: CGRect) -> Double {
        let e = edge.count > 90 ? stride(from: 0, to: edge.count, by: edge.count / 60).map { edge[$0] } : edge
        var best = 1.5
        for i in 1..<12 { for j in 1..<12 {
            let p = CGPoint(x: b.minX + b.width * Double(i) / 12, y: b.minY + b.height * Double(j) / 12)
            guard Repeat.holds(e, p) else { continue }
            best = max(best, e.reduce(.infinity) { min($0, hypot($1.x - p.x, $1.y - p.y)) })
        } }
        return best
    }
    /// Where an upright line enters a shape and where it leaves it for good.
    private static func cut(_ e: [CGPoint], at x: Double) -> (Double, Double)? {
        var low = Double.infinity, high = -Double.infinity, j = e.count - 1
        for i in e.indices { if (e[i].x > x) != (e[j].x > x) { let y = e[i].y + (x - e[i].x) / (e[j].x - e[i].x) * (e[j].y - e[i].y); low = min(low, y); high = max(high, y) }; j = i }
        return low < high ? (low, high) : nil
    }
    private static func short(_ line: [CGPoint], by far: Double) -> [CGPoint] { let l = Brush.length(line); return ArtStroke.first(max(0.05, (l - far) / max(0.01, l)), of: line) }
    /// A line that keeps beside another one.
    private static func beside(_ line: [CGPoint], by far: (Double) -> Double) -> [CGPoint] {
        line.indices.map { i in
            let a = line[max(0, i - 1)], b = line[min(line.count - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), f = far(Double(i) / Double(max(1, line.count - 1)))
            return CGPoint(x: line[i].x - (b.y - a.y) / d * f, y: line[i].y + (b.x - a.x) / d * f)
        }
    }
    /// A curve through the places, with one more between each two.
    private static func half(_ p: [CGPoint]) -> [CGPoint] { Brush.curve(p, closed: false).enumerated().filter { $0.offset % 5 == 0 }.map(\.element) }
    /// Strings that run the long way through a shape and bend with its sides.
    private static func combed(_ way: [CGPoint], _ each: Double, seed: Int) -> [Kiln.Strand] {
        let edge = softened(way, by: 2), n = Double(edge.count), m = CGPoint(x: edge.reduce(0) { $0 + $1.x } / n, y: edge.reduce(0) { $0 + $1.y } / n)
        var (xx, yy, xy) = (0.0, 0.0, 0.0)
        for p in edge { xx += (p.x - m.x) * (p.x - m.x); yy += 1.25 * (p.y - m.y) * (p.y - m.y); xy += (p.x - m.x) * (p.y - m.y) }
        let turn = 0.5 * atan2(2 * xy, xx - yy), u = CGPoint(x: cos(turn), y: sin(turn))
        let flat = edge.map { p in let x = p.x - m.x, y = p.y - m.y; return CGPoint(x: x * u.x + y * u.y, y: y * u.x - x * u.y) }, b = bounds(flat), many = 12
        let sides = (0...many).map { cut(flat, at: b.minX + b.width * (0.015 + 0.97 * Double($0) / Double(many))) ?? (0, 0) }, mean = sides.reduce(0) { $0 + $1.1 - $1.0 } / Double(sides.count)
        let count = max(3, min(34, Int((mean / (each * 0.8)).rounded()))), gap = mean / Double(count)
        return (0..<count).map { (j: Int) -> Kiln.Strand in
            let v = (Double(j) + 0.5) / Double(count), from = Int(chance(seed + j, 1) * 1.6), to = many - Int(chance(seed + j, 2) * 1.9)
            let line: [CGPoint] = (from...to).map { i in
                let side = sides[i], x = b.minX + b.width * (0.015 + 0.97 * Double(i) / Double(many)), y = side.0 + (side.1 - side.0) * v + gap * 0.22 * sin(Double(i) * 0.9 + Double(j) * 1.7)
                return CGPoint(x: m.x + x * u.x - y * u.y, y: m.y + x * u.y + y * u.x)
            }
            let thick: [CGPoint] = (from...to).map { i in
                let room: Double = (sides[i].1 - sides[i].0) / Double(count), part: Double = i == to || i == 0 ? 0.45 : 0.76
                return CGPoint(x: Double(i), y: max(1.4, room * part))
            }
            // Higher in the middle, and one lies over the next.
            let high: Double = gap * (0.9 * sin(v * Double.pi) + 0.5 * chance(j, 4)), swell: [Double] = half(thick).map { Double($0.y) }
            return Kiln.Strand(points: half(line), from: gap, to: gap, mix: chance(seed + j, 3), z: high, light: 1.04 - 0.16 * v, swell: swell)
        }
    }
    /// Blades of grass that stand on a line, longer and shorter, fanned out a little.
    private static func blades(along way: [CGPoint], tall: Double, seed: Int, most: Int = 90) -> [Kiln.Strand] {
        let gap = max(tall * 0.15, Brush.length(way) / Double(most)), feet = ArtStroke.even(way, step: gap)
        return feet.enumerated().map { i, p in
            let h = tall * (0.55 + 0.5 * chance(seed + i, 1)), lean = h * 0.42 * off(seed + i, 2), r = min(4.6, max(1.6, tall * 0.085)) * (0.85 + 0.4 * chance(i, 3))
            let line = (0...5).map { k in let t = Double(k) / 5; return CGPoint(x: p.x + lean * t * t, y: p.y + 2 - h * t) }
            return Kiln.Strand(points: line, from: r, to: r * 0.42, mix: chance(seed + i, 4), z: chance(i, 5) * r * 1.6, light: 0.9 + 0.2 * chance(i, 6))
        }
    }
    private static func lawn(_ way: [CGPoint], _ tall: Double, seed: Int) -> [Kiln.Strand] {
        let b = bounds(way), rows = max(1, min(5, Int(b.height / (tall * 0.6))))
        return (0..<rows).flatMap { r -> [Kiln.Strand] in
            let y = b.minY + b.height * (Double(r) + 1) / Double(rows), inside = stride(from: b.minX, through: b.maxX, by: 4).filter { Repeat.holds(way, CGPoint(x: $0, y: y - b.height * 0.45 / Double(rows))) }
            guard let x0 = inside.first, let x1 = inside.last, x1 > x0 else { return [] }
            return blades(along: [CGPoint(x: x0, y: y), CGPoint(x: x1, y: y)], tall: min(tall, b.height), seed: seed + r * 13, most: 80 / rows).map { var s = $0; s.z += Double(r) * 3; return s }
        }
    }
}
private extension Shade { var hexed: Int { Int(r) << 16 + Int(g) << 8 + Int(b) } }
private extension GraphicsContext {
    func draw(_ cast: Kiln.Cast, at o: CGPoint) { draw(Image(decorative: cast.image, scale: 1), in: cast.box.offsetBy(dx: o.x, dy: o.y)) }
}

/// Works out how a piece of clay stands and how the lamp lights it, for every dot of its picture, on the graphics card, and keeps the pictures.
/// The height comes from a distance to the edge that is smooth everywhere (mean value coordinates), so a lump swells like a cushion and has no ridge in its middle.
@MainActor enum Kiln {
    /// A ball or a short piece of a sausage; `of` is the string it belongs to.
    struct Cap { var a: CGPoint, b: CGPoint, from: Double, to: Double, mix = 0.0, z = 0.0, light = 1.0, of = 0 }
    struct Strand { var points: [CGPoint], from: Double, to: Double, mix: Double, z: Double, light = 1.0, swell: [Double] = [] }
    struct Order {
        var edge: [CGPoint], caps: [Cap], tint: Shade, second: Shade?, box: CGRect
        /// How high it stands, and the distance from the edge where it stops rising.
        var high = 10.0, cap = 20.0
        /// How far the shadow falls.
        var shadow = 4.0
        /// Fingerprints and unevenness, dots for a point.
        var rough = 1.0, fine = 3.0, gloss = 0.0, seed = 0.0
        var isDent = false, isSmeared = false, isPart = false, isPressed = false
    }
    struct Key: Hashable { var points: [Int], tint: Int, other: Int? = nil, manner: String, size = 0, step = 0, isSmall = false, form = 0 }
    struct Cast { let image: CGImage, box: CGRect }

    private static var known: [Key: (cast: Cast, used: Int)] = [:], clock = 0
    private(set) static var held = 0
    /// Enough for the pages that are seen at once; the ones not used for the longest go first.
    static let most = 180_000_000
    private(set) static var made = 0
    static func cast(_ key: Key, make: () -> Order) -> Cast? {
        clock += 1
        if let k = known[key] { known[key]?.used = clock; return k.cast }
        guard let new = fire(make()) else { return nil }
        made += 1
        known[key] = (new, clock); held += new.image.bytesPerRow * new.image.height
        if held > most || known.count > 1500 {
            for (k, v) in known.sorted(by: { $0.value.used < $1.value.used }).prefix(max(1, known.count / 3)) { held -= v.cast.image.bytesPerRow * v.cast.image.height; known[k] = nil }
        }
        return new
    }
    static func empty() { known = [:]; held = 0 }

    private struct Card { let device: any MTLDevice, queue: any MTLCommandQueue, field: any MTLComputePipelineState, light: any MTLComputePipelineState }
    private static let card: Card? = {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue(), let l = try? d.makeLibrary(source: program, options: nil), let f = l.makeFunction(name: "field"), let g = l.makeFunction(name: "light"),
              let a = try? d.makeComputePipelineState(function: f), let b = try? d.makeComputePipelineState(function: g) else { return nil }
        return Card(device: d, queue: q, field: a, light: b)
    }()
    private static var room: (any MTLBuffer)?

    static func fire(_ o: Order) -> Cast? {
        guard let card else { return nil }
        // Room for the shadow, on whole dots.
        let pad = o.isDent ? 4 : o.shadow * 2.2 + 3, b = o.box.insetBy(dx: -pad, dy: -pad), w = max(4, min(3000, Int((b.width * o.fine).rounded(.up)))), h = max(4, min(3000, Int((b.height * o.fine).rounded(.up))))
        let e = o.edge, segs = e.isEmpty ? [SIMD4<Float>.zero] : e.indices.map { i in let a = e[i], c = e[(i + 1) % e.count]; return SIMD4(Float(a.x), Float(a.y), Float(c.x), Float(c.y)) }
        let caps = o.caps.isEmpty ? [SIMD4<Float>.zero] : o.caps.flatMap { c in [SIMD4(Float(c.a.x), Float(c.a.y), Float(c.b.x), Float(c.b.y)), SIMD4(Float(c.from), Float(c.to), Float(c.mix), Float(c.z)), SIMD4(Float(c.light), Float(c.of), 0, 0)] }
        func f(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }
        let t = o.tint, s = o.second ?? o.tint
        let u = [f(b.minX, b.minY, o.fine, Double(w)), f(Double(e.count), Double(o.caps.count), o.isSmeared ? 2 : e.isEmpty ? 1 : 0, o.seed), f(o.high, o.cap, o.rough, o.isDent ? 1 : 0), f(o.gloss, o.isPart ? 1 : 0, o.isPressed ? 1 : 0, o.second == nil ? 0 : 1),
                 f(t.r / 255, t.g / 255, t.b / 255, Double(h)), f(s.r / 255, s.g / 255, s.b / 255, 0), f(o.shadow * 0.62, o.shadow * 0.92, o.shadow * 1.05 + 0.8, o.shadow > 0 ? 0.5 : 0)]
        let size = w * h * 16
        if (room?.length ?? 0) < size { room = card.device.makeBuffer(length: size, options: .storageModePrivate) }
        guard let room, let out = card.device.makeBuffer(length: w * h * 4, options: .storageModeShared), let sb = card.device.makeBuffer(bytes: segs, length: segs.count * 16), let cb = card.device.makeBuffer(bytes: caps, length: caps.count * 16),
              let work = card.queue.makeCommandBuffer(), let run = work.makeComputeCommandEncoder() else { return nil }
        run.setBytes(u, length: u.count * 16, index: 0); run.setBuffer(sb, offset: 0, index: 1); run.setBuffer(cb, offset: 0, index: 2); run.setBuffer(room, offset: 0, index: 3); run.setBuffer(out, offset: 0, index: 4)
        for p in [card.field, card.light] {
            run.setComputePipelineState(p)
            run.dispatchThreads(MTLSize(width: w, height: h, depth: 1), threadsPerThreadgroup: MTLSize(width: p.threadExecutionWidth, height: max(1, p.maxTotalThreadsPerThreadgroup / p.threadExecutionWidth), depth: 1))
            run.memoryBarrier(scope: .buffers)
        }
        run.endEncoding(); work.commit(); work.waitUntilCompleted()
        guard work.status == .completed, let data = CGDataProvider(data: Data(bytes: out.contents(), count: w * h * 4) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return Cast(image: image, box: CGRect(x: b.minX, y: b.minY, width: Double(w) / o.fine, height: Double(h) / o.fine))
    }

    private static let program = """
    #include <metal_stdlib>
    using namespace metal;
    static float hash(float2 p) { p = fract(p * float2(.1031, .1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 43.7); }
    static float noise(float2 p) {
        float2 i = floor(p), f = p - i; f = f * f * f * (f * (f * 6 - 15) + 10);
        return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y);
    }
    static float fall(float a, float b, float x) { return 1 - smoothstep(a, b, x); }
    static float soft(float2 p) { return noise(p) * .6 + noise(p * 2.1 + 7.3) * .28 + noise(p * 4.3 + 1.9) * .12; }
    // The lines of a finger, here and there: arcs around a point beside the middle, not quite regular.
    static float prints(float2 p, float seed) {
        float sum = 0; float2 cell = floor(p / 46);
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
            float2 c = cell + float2(x, y), k = c + seed * 1.7 + 3.1; if (hash(k) > .42) continue;
            float2 q = p - (c + .25 + .5 * float2(hash(k + 5.2), hash(k + 9.4))) * 46; float a = hash(k + 2.7) * 6.283, ca = cos(a), sa = sin(a);
            q = float2(q.x * ca - q.y * sa, q.x * sa + q.y * ca); float in = length(q / float2(9.5, 13));
            if (in > 1) continue;
            float d = length((q - float2(0, 4)) * float2(1, .72)) + 1.3 * noise(q * .22 + seed);
            sum += sin(d * 6.283 / 1.35) * fall(.45, 1., in) * (.5 + .5 * noise(q * .3 + 4));
        }
        return sum;
    }
    // Height, distance to the edge (inside below 0), how much of the second colour, how light.
    kernel void field(constant float4 *u [[buffer(0)]], device const float4 *segs [[buffer(1)]], device const float4 *caps [[buffer(2)]], device float4 *out [[buffer(3)]], uint2 g [[thread_position_in_grid]]) {
        float res = u[0].z, seed = u[1].w, high = u[2].x, cap = u[2].y, rough = u[2].z; int kind = int(u[1].z), ns = int(u[1].x), nc = int(u[1].y); bool dent = u[2].w > 0;
        float2 q = u[0].xy + (float2(g) + .5) / res, n = q + seed * 13.7;
        // The edge is a little uneven, as cut and pressed by hand.
        float2 p = q + rough * (1.5 * (float2(noise(n * .055), noise(n * .055 + 40)) - .5) + .5 * (float2(noise(n * .23), noise(n * .23 + 80)) - .5));
        float h = 0, sd = 1e5, m = 0, lum = 1;
        if (kind != 1) {
            float w = 0, near = 1e9; bool in = false;
            float2 b0 = segs[0].xy - p; float r0 = length(b0);
            for (int i = 0; i < ns; i++) {
                float2 a = b0, b = segs[i].zw - p; float ra = r0, rb = length(b); float2 e = b - a;
                float t = clamp(-dot(a, e) / max(dot(e, e), 1e-6), 0., 1.); float2 v = a + e * t; near = min(near, dot(v, v));
                float c = a.x * b.y - a.y * b.x, s = dot(a, b), rr = ra * rb;
                // The tangent of half the angle, by the one of two ways that does not lose its figures.
                float half1 = s > 0 ? c / max(rr + s, 1e-6) : abs(c) > 1e-5 ? (rr - s) / c : 0; w += (1 / max(ra, .02) + 1 / max(rb, .02)) * half1;
                if ((a.y > 0) != (b.y > 0) && 0 < (b.x - a.x) * (0 - a.y) / (b.y - a.y) + a.x) in = !in;
                b0 = b; r0 = rb;
            }
            near = sqrt(near); sd = in ? -near : near;
            if (in) { float d = 2 / max(abs(w), 1e-5); d = cap * (1 - exp(-d / cap)); h = sqrt(high * d); }
        }
        if (kind == 1) {
            // The pieces of one string are one body. Where two strings or balls meet they are pressed together a little, so that the seam is no jagged line.
            bool pressed = u[3].z > 0; float best = -1e5, own = -1e5, om = 0, ol = 1, wide = 1, id = -1;
            for (int i = 0; i <= nc; i++) {
                float4 s = caps[min(i, nc - 1) * 3], r = caps[min(i, nc - 1) * 3 + 1], x = caps[min(i, nc - 1) * 3 + 2];
                if (i == nc || x.y != id) {
                    if (own > -1e4) { float w = .10 * wide + .15, k = clamp(.5 + .5 * (own - best) / w, 0., 1.); best = mix(best, own, k) + w * k * (1 - k) * .5; m = mix(m, om, k); lum = mix(lum, ol, k); h = best; }
                    own = -1e5; id = x.y;
                }
                if (i == nc) break;
                float2 e = s.zw - s.xy; float t = clamp(dot(p - s.xy, e) / max(dot(e, e), 1e-6), 0., 1.), rad = mix(r.x, r.y, t), d = length(p - s.xy - e * t);
                sd = min(sd, d - rad);
                if (d < rad) { float q = d / rad, z = r.w + rad * (pressed ? .62 * pow(1 - q * q * q, .5) : .92 * sqrt(1 - q * q)); if (z > own) { own = z; om = r.z; ol = x.x; wide = rad; } }
            }
        }
        if (kind == 2) {
            float far = 1e5, th = 0, tm = .5, tl = 1;
            for (int i = 0; i < nc; i++) {
                float4 s = caps[i * 3], r = caps[i * 3 + 1]; float2 e = s.zw - s.xy; float len = max(length(e), .01); float2 x = e / len, y = float2(-x.y, x.x), v = p - s.xy;
                float along = dot(v, x), across = dot(v, y), t = clamp(along / len, 0., 1.);
                across -= (x.x >= 0 ? 1 : -1) * r.w * 4 * t * (1 - t);
                float over = max(max(-along, along - len), 0.), d = length(float2(over, across)) / r.x; far = min(far, (d - .94) * r.x); if (d > 1.12) continue;
                float c = 1 - smoothstep(.78, 1.1, d), grain = noise(float2(across * .26 + i * 3.1, along * .02)) - .5, fibre = noise(float2(across * 1.5 + i * 5.3, along * .03)) - .5;
                // A shallow way with a low bank, and a little heap where the thumb was lifted.
                float z = .95 * smoothstep(.2, .95, d) - .3 + .34 * grain + .035 * fibre + .55 * smoothstep(len - r.x * 1.2, len + r.x * .6, along);
                th = mix(th, z, c); tm = mix(tm, clamp(r.z + .5 * grain * (.35 + r.z * (1 - r.z)) , 0., 1.), c); tl = mix(tl, caps[i * 3 + 2].x + .10 * grain, c);
            }
            h += th; m = tm; lum = tl;
            if (u[3].y > 0) sd = max(sd, far);
        } else if (u[3].w > 0 && kind == 0) {
            // Two clays kneaded together, not quite mixed.
            float2 k = n * .03; k += 1.6 * float2(soft(k * 1.1), soft(k * 1.1 + 9)); float t = .5 + .5 * sin(k.y * 7 + k.x * 3 + 5 * soft(k * 1.3)); m = .62 * smoothstep(.45, 1., t) * (.35 + .65 * smoothstep(.3, .7, soft(k * .8 + 4)));
        }
        if (dent) {
            float in = -sd; h = in > 0 ? -high * smoothstep(0., high * 1.1, in) : .42 * high * smoothstep(-2.6, 0., -sd) * fall(1.2, 3.4, sd + 1.2);
            h += .12 * rough * noise(n * .5);
        } else {
            h += rough * (1.5 * soft(n * .035) + .55 * noise(n * .13 + 3) + .10 * noise(n * .62) + .03 * noise(n * 1.7));
            // Here and there the tip of a finger.
            float2 k = floor(n / 23), o = n - (k + .3 + .4 * float2(hash(k + 3.3), hash(k + 8.1))) * 23; if (hash(k + 1.1) < .3) h -= rough * .42 * fall(0., 1., length(o) / (2.2 + 2.6 * hash(k + 6.)));
            if (res > 1.5) h += .062 * rough * prints(n, seed);
            lum += .05 * rough * (soft(n * float2(.02, .055) + 5) - .5) * 2;
        }
        out[g.y * uint(u[0].w) + g.x] = float4(h, sd, m, lum);
    }
    kernel void light(constant float4 *u [[buffer(0)]], device const float4 *f [[buffer(3)]], device uchar4 *out [[buffer(4)]], uint2 g [[thread_position_in_grid]]) {
        int w = int(u[0].w), H = int(u[4].w); int2 at = int2(g); float res = u[0].z; bool dent = u[2].w > 0; float gloss = u[3].x;
        #define F(d) f[clamp(at.y + (d).y, 0, H - 1) * w + clamp(at.x + (d).x, 0, w - 1)]
        float4 c = F(int2(0)); float sd = c.y;
        // The outermost dot is only half covered: it takes the light of the one further in, or a pale line would run around everything.
        if (!dent && sd > -1.4 / res && sd < 1.5 / res) {
            float2 e = float2(F(int2(1, 0)).y - F(int2(-1, 0)).y, F(int2(0, 1)).y - F(int2(0, -1)).y);
            at -= int2(round(e / max(length(e), 1e-4) * 2.6)); c = F(int2(0));
        }
        int far1 = res > 2.4 ? 2 : 1; float4 l = F(int2(-far1, 0)), r = F(int2(far1, 0)), t = F(int2(0, -far1)), b = F(int2(0, far1));
        // Over the edge there is no clay to compare with: the slope is taken from the other side alone.
        bool in = c.y < 0; float4 way = float4(1);
        if (!dent || !in) { way = float4((l.y < 0) == in, (r.y < 0) == in, (t.y < 0) == in, (b.y < 0) == in); if (way.x < 1) l = c; if (way.y < 1) r = c; if (way.z < 1) t = c; if (way.w < 1) b = c; }
        float2 s = float2(r.x - l.x, b.x - t.x) / max(float2(1), way.xz + way.yw) * res / far1; float steep = length(s); s *= min(1., 2.6 / max(steep, .001));
        float3 n = normalize(float3(-s, 1)), L = normalize(float3(-.52, -.66, .82)), half1 = normalize(L + float3(0, 0, 1));
        float v = dot(n, L) / L.z, alpha = clamp(.5 - sd * res * .75, 0., 1.);
        float3 tint = mix(u[4].rgb, u[5].rgb, c.z) * c.w, col;
        // Dark sides are fuller and a little cooler, light ones run to a warm white.
        float dark = clamp(1 - v, 0., 1.), lit = clamp(v - 1, 0., .5) * 2;
        col = tint * mix(float3(1), float3(.36, .30, .40), smoothstep(0., 1., dark * .55 + dark * dark * .45));
        col = mix(col, mix(tint, float3(1, .965, .88), .42), lit * .8);
        // Light thrown back from the board lies along the lower right.
        float back = max(0., dot(n, normalize(float3(.6, .7, .25)))) ; col += (tint * .5 + float3(.10, .07, .06)) * pow(back, 3.) * .42 * (1 - n.z);
        float nh = max(0., dot(n, half1)); col += float3(1, .97, .9) * (pow(nh, 18.) * .085 + pow(nh, 90.) * .17) * (1 - gloss) * (u[1].z > 1.5 ? .5 : 1.);
        if (!dent) col *= 1 - .16 * exp(sd / 1.1) ;
        if (gloss > 0) {
            // A hard ball mirrors the window.
            float3 m = reflect(float3(0, 0, -1), n); float2 q = m.xy - float2(-.62, -.72); float pane = fall(.22, .30, max(abs(q.x + .12 * q.y), abs(q.y)));
            col = mix(col, float3(1), pane * .92) + float3(.8, .9, 1) * .20 * pow(back, 2.) * (1 - n.z) + pow(nh, 30.) * .12;
        }
        float4 o;
        if (dent) {
            // The wall towards the lamp throws its shadow into the hollow.
            float deep = u[2].x; int2 to = int2(float2(-.62, -.80) * deep * .9 * res); float shade = smoothstep(-.6, .5, F(to).y); col *= 1 - .34 * shade;
            float rim = clamp((v - 1) * 1.25, -.45, .55) * fall(.4, 3.6, sd); float4 lip = rim > 0 ? float4(float3(1, .96, .88) * rim * .8, rim * .8) : float4(float3(.10, .04, .06) * -rim, -rim);
            o = float4(col * alpha, alpha) + lip * (1 - alpha);
        } else {
            o = float4(clamp(col, 0., 1.) * alpha, alpha);
            if (alpha < 1 && u[6].w > 0) {
                float far = F(int2(-u[6].xy * res)).y, close = F(int2(float2(-.7, -1.) * res)).y;
                float a = u[6].w * (1 - smoothstep(-u[6].z * .75, u[6].z, far)), k = .42 * (1 - smoothstep(-.6, 1.7, close)); a = 1 - (1 - a) * (1 - k);
                o += float4(float3(.13, .05, .11) * a, a) * (1 - alpha);
            }
        }
        out[g.y * uint(w) + g.x] = uchar4(clamp(o, 0., 1.) * 255 + .5);
    }
    """
}

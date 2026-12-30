import SwiftUI

/// Oil paint: no line anywhere. Every shape is laid in with some hundred dabs of a bristle brush: first the dark mass, then the middle tones along the form, then a few
/// thick lights. The paint has a height, and lamp light from the upper left falls over it.
struct OilArt: Art {
    let guide = ArtGuide(
        role: "a painter in oils, of landscapes full of light and of storybook pictures",
        craft: """
    There is NO OUTLINE anywhere, and nothing is drawn with thin lines: everything is a MASS OF COLOUR beside another one, and one is told from the other because it is lighter, darker, warmer or cooler. The app lays each filled shape in with some hundred brush dabs along its form, rounds it with light and shade, and gives the paint its thickness.
      - LIGHT IS THE SUBJECT. First decide the hour, the colour of its light and the colour of its shadow (sunset: #ffc46b and #5b4a86; noon: #fff0c8 and #6d86b8; night: #cfe0ff and #1d2350) and mix them into every colour you use. Light always comes from the UPPER LEFT: sun, moon and lamp stand in the left half. Lights are warm, shadows are blue or violet. Never pure black, gray or white: the darkest is #2a2140 or #38221e, the lightest #fff3d2. What is near the light glows; far from it things sink into shadow. The main figure stands where light meets dark: a light figure before a dark mass, a dark one before the light.
      - FILL THE WHOLE CANVAS, no bare place: the sky or wall is one "rect" [0,0,1000,625], then 2 or 3 broad planes across the page, each lower and nearer: far hills pale, bluish, soft; the middle greener; the foreground darkest and warmest, with the largest strokes. Let something big run off the page, such as a tree at one side with its crown cut by the top. The main figure is 260 to 380 high, off the middle.
      - "m", how the brush goes: "soft" blended, for clear skies, mist, skin; "level" lying strokes for water, beaches, evening skies in bands; "swirl" for clouds, smoke, wind, night skies; "long" along a thing, for trunks, limbs, cloth, hair; "broad" for all bodies and things; "grass" upright blades; "leaves" thick short dabs, for foliage, bushes, flowers, fire; "fur" for animals; "knife" flat hard planes for rock, walls, roofs, snow; "glow" a light that melts away to nothing from its middle, always an oval, over what is behind it; "glaze" a thin film of colour through which all below is still seen: dusk or night over a whole picture, mist, a beam of light, a soft shadow across things.
      - "d", the colour the strokes run to: at the bottom in skies, water and ground, on the side in shade in all else. Give one to every large shape, clearly another HUE and not only darker: orange fur to #8a3b4a, green leaves to #2f4a63, a white shirt to #a9b0d8. Of a line it is the colour at its end.
      - "s", the breadth of the brush in numbers of the page: 40 to 60 in skies and near ground, 20 to 34 in trees, water and big bodies, 10 to 16 in figures, 5 to 9 in faces and hands; 0 fits it to the shape. Of a line it is how thick it is.
      - LINES are single pulls of a loaded brush: arms, legs, branches, a tail, a string ("s" 6), a mouth ("s" 5). An open line with "grass" is a row of blades as high as "s", with "leaves" a band of foliage as broad as "s", with "fur" a mane, a tail or a shaggy leg ("s" 20 and more), with "level" foam on a shore: use them where one mass meets another, so that edges get lost. "scatter" with "dash" is glints on water, with "dot" flowers, petals, sparks, with "star" stars.
      - RECIPES. Sky: rect, "soft" or "level", then 2 to 4 long clouds "swirl", lit colour to shadow colour, never white balls. Sun: a "glow" oval 300 to 460 across, one more 150 across and paler, then an oval of 50 to 70 in #fff0b8 to #ffe08a, "soft", "s" 14. Water: "level", sky colours turned darker; the dark reflection of what stands on the bank as a "level" shape hanging down from it; below the light a path of 8 to 12 short thick lines, "s" 8 to 12, broader towards you, plus a scatter of dashes. Tree: trunk with roots and 3 branches in one closed shape of 12 points, "long", violet brown to deep violet, with 4 to 6 short broken lights of different length down its left side, never one long stripe; the crown in 3 or 4 overlapping "leaves" shapes, the dark one first, the lit ones on the upper left, gaps of sky between them. Ground: "broad" or "grass", then a band of blades along its edge, a lit patch, and under everyone a flat violet shadow, "level", a low closed shape with uneven ends that begins under the feet and reaches to the lower right, never an oval around them.
      - A FACE IS SOFT AND CLEAR, seen from the front or a little from the side, large: the head is a third of a child or a small animal. Both eyes are seen, and the nose lies INSIDE the face between them; never a nose that sticks out of the outline of a head with two eyes. Head shape first, then planes of light and shade, then eyes: a dark oval ("#2a1a26", 18 to 26 high) with one light dot of 6 to 8 at its upper left; no rings around them. An animal: a FOX HEAD 170 wide around its middle (0,0) is ears as closed "c" [-80,-10,-74,-122,-12,-58] and mirrored, a smaller dark violet one within each; the head "cs" [-84,-8,-48,-64,0,-70,48,-64,84,-8,44,38,0,70,-44,38]; two cream cheeks [-80,2,-42,4,-10,34,0,68,-42,42] and mirrored; eyes at (-34,0) and (34,0); a nose oval 24 wide at (0,46); a small smile "os". Its body is a pear with a cream chest, two legs as thick lines ending in dark paws, a great tail with a cream tip curling round. Cat, bear, dog, owl: the same way with their own ears, muzzle and markings. A PERSON, head 120 to 150 high: hair behind, neck, face, hair in front with a lit strand, rosy "glow" on each cheek, a nose of two small dabs, one lighter, one redder below it, a red-brown smile; clothes as one swinging shape with 2 folds in shadow colour and one in light; arms as lines "s" 22 to 30 with a round hand of 26.
      - THE LAST STROKES of each thing are its lights: 1 to 3 small thick shapes or short lines in the colour of the light on its upper left side: on a head, a shoulder, a branch, the edge of a cloud. They make the picture.
      - MOVEMENT is in the way the strokes run: grass and hair bent by wind, streaks of "swirl" in the sky, water in curves. No sound words, no motion lines.
      - NIGHT is painted in full: a new sky from #14204a to #3c5c8f in "swirl", then what was there before: carry it over, and lay exactly ONE "glaze" rect over the WHOLE page (a second one would hide everything), "#1b2a6b" to "#101a48", in a step of its own named "Night", so that all of it sinks into the dark. Only after it, on top, come the lights: the moon with two wide glows in #a9c4ff, its path on the water as short lines (the water itself is not painted again), stars, 2 or 3 small "broad" lights in pale blue lying ON the left side of head, back and trunk, within their edges, and who arrives now, already in night colours. The dots of light in the eyes are set again, and eyes or a window may shine warm.
      - AN EXPLANATION is a painting too: a landscape with its front cut open in "knife" planes, layers side by side clearly different in light and hue, hot things glowing against dark ones. Arrows are thick strokes, "s" 12 to 16, in cream or bright yellow on dark, deep violet on light. Names are "w" boxes in cream, 50 to 60 high, on quiet places beside what they name, or plain "t" where it is light behind them; an arrow is at least 90 long.
    """,
        colorRule: "Think of a palette with few tubes: ultramarine, violet, viridian, ochre, sienna, crimson, warm yellow, cream. Each picture has one main harmony, such as orange light with violet shadow, and one small strong accent. \"d\" is written the same way or \"\".",
        manners: OilManner.allCases.map(\.rawValue), hasSecond: true, hasSize: true, strokes: 22, points: 14, steps: "5 to 9", without: ["hatch"])
    let letters = ArtLetters(font: "Cochin-Bold", color: Shade(58, 34, 26).color, halo: Shade(246, 229, 192).color.opacity(0.8), titleSize: 22)

    func margin(_ s: ArtStroke) -> CGFloat { OilPlan.margin(s) }
    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        guard s.drawn > 0, let plan = OilStore.plan(s) else { return }
        let o = s.bounds.origin
        guard let image = OilStore.image(plan, drawn: s.drawn, density: Self.density(c)) else { return }
        c.draw(Image(decorative: image, scale: 1), in: CGRect(x: o.x - plan.margin, y: o.y - plan.margin, width: plan.size.width, height: plan.size.height))
    }
    func words(_ s: ArtStroke) -> Color { (s.tint.light > 0.5 ? Shade(52, 30, 24) : Shade(255, 244, 218)).color }
    /// The brush goes from dab to dab.
    func hand(_ s: ArtStroke) -> CGPoint? {
        guard let plan = OilStore.plan(s), let p = plan.place(s.drawn) else { return nil }
        let o = s.bounds.origin
        return CGPoint(x: o.x - plan.margin + p.x, y: o.y - plan.margin + p.y)
    }
    /// Pixels for a point of the page.
    private static func density(_ c: GraphicsContext) -> CGFloat { hypot(c.transform.a, c.transform.b) * c.environment.displayScale }

    /// Linen with a thin warm wash of sienna, as a painter prepares it. It is seen while the picture is begun.
    func ground(_ size: CGSize, _ c: inout GraphicsContext) {
        let all = CGRect(origin: .zero, size: size), plan = OilStore.wash(size)
        c.fill(Path(all), with: .color(Shade(206, 164, 116).color))
        if let image = OilStore.image(plan, drawn: 1, density: min(1.6, Self.density(c))) { c.draw(Image(decorative: image, scale: 1), in: CGRect(x: -plan.margin, y: -plan.margin, width: plan.size.width, height: plan.size.height)) }
    }
    /// The threads of the linen come through a little, and a varnish makes everything warmer, most of all where the lamp stands.
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {
        let all = Path(CGRect(origin: .zero, size: size))
        // In a small picture the threads would only make stripes.
        if Self.density(c) > 1.7, let weave = OilStore.weave { c.fill(all, with: .tiledImage(Image(decorative: weave, scale: 4))) }
        if let varnish = OilStore.varnish { c.draw(Image(decorative: varnish, scale: 1), in: CGRect(origin: .zero, size: size)) }
    }
    /// A sweep of thick light paint with the knife, for the title.
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let plan = OilStore.sweep(CGSize(width: (r.width + 22).rounded(), height: (r.height + 2).rounded()))
        if let image = OilStore.image(plan, drawn: 1, density: Self.density(c)) { c.draw(Image(decorative: image, scale: 1), in: CGRect(x: r.minX - 11 - plan.margin, y: r.minY - 1 - plan.margin, width: plan.size.width, height: plan.size.height)) }
    }
}

/// The ways to use the brush. Each has a way to go over a shape, and dabs of its own form.
nonisolated enum OilManner: String, CaseIterable {
    case broad, long, level, grass, leaves, fur, swirl, knife, soft, glow, glaze
    struct Look {
        /// How long a dab is for its breadth, and how broad for the breadth of the brush.
        var long: Float = 3, wide: Float = 1
        /// How thick the paint is, how much its hairs show, and how much one dab differs from the next.
        var relief: Float = 1, hairs: Float = 1, broken: Float = 1
        /// How pointed a dab ends, how far one may run over the edge, how much wet paint it picks up.
        var tip: Float = 0.35, loose: Float = 0.2, wet: Float = 0.16
        var cover: Float = 1
    }
    var look: Look {
        switch self {
        case .broad: Look()
        case .long: Look(long: 6, wide: 0.8, tip: 0.5)
        case .level: Look(long: 5, wide: 0.7, relief: 0.9, tip: 0.6, loose: 0.1)
        case .grass: Look(long: 6, wide: 0.36, relief: 0.9, tip: 1, loose: 0.6)
        case .leaves: Look(long: 1.8, wide: 0.75, relief: 1.35, broken: 1.35, tip: 0.35, loose: 0.6)
        case .fur: Look(long: 5, wide: 0.45, relief: 0.8, tip: 1, loose: 0.3)
        case .swirl: Look(long: 4.6, wide: 0.8, relief: 1.1, tip: 0.5)
        case .knife: Look(long: 2.1, wide: 1.25, relief: 1.1, hairs: 0.2, broken: 1.2, tip: 0, loose: 0.05, wet: 0.05)
        case .soft: Look(long: 3.4, wide: 1.2, relief: 0.3, hairs: 0.6, broken: 0.5, tip: 0.5, loose: 0.08, wet: 0.45, cover: 0.8)
        case .glow: Look(long: 2.6, wide: 1, relief: 0.22, hairs: 0.6, broken: 0.4, tip: 0.6, loose: 0, wet: 0.2, cover: 0.52)
        case .glaze: Look(long: 4, wide: 1.2, relief: 0.2, hairs: 0.5, broken: 0.35, tip: 0.5, loose: 0.08, wet: 0.4)
        }
    }
    /// The second colour lies below instead of on the side away from the light.
    var fallsDown: Bool { self == .level || self == .soft || self == .swirl || self == .grass || self == .glaze }
}

nonisolated struct Tone {
    var r: Float, g: Float, b: Float
    init(_ r: Float, _ g: Float, _ b: Float) { (self.r, self.g, self.b) = (r, g, b) }
    init(_ s: Shade) { self.init(Float(s.r), Float(s.g), Float(s.b)) }
    func to(_ o: Tone, _ t: Float) -> Tone { Tone(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    var light: Float { (0.299 * r + 0.587 * g + 0.114 * b) / 255 }
    /// Shadows are cool and lights are warm: never only darker or only paler.
    var shadow: Tone { to(Tone(r * 0.5, g * 0.46, b * 0.62), 0.62).to(Tone(58, 46, 108), 0.2) }
    var lit: Tone { to(Tone(min(255, r * 1.22 + 26), min(255, g * 1.18 + 20), min(255, b * 1.05 + 8)), 0.7).to(Tone(255, 236, 188), 0.12) }
    /// Another mixture from the same palette.
    func broken(_ a: Float, _ b2: Float, _ c: Float, by k: Float) -> Tone { let l = 1 + a * 0.13 * k, h = b2 * 13 * k, m = c * 9 * k; return Tone(clip(r * l + h), clip(g * l + m), clip(b * l - h + m * 0.4)) }
    private func clip(_ v: Float) -> Float { min(255, max(0, v)) }
}

/// Chance and soft noise from one table, so that a picture is always the same.
nonisolated enum OilNoise {
    static let count = 4096
    nonisolated(unsafe) static let table: UnsafeMutablePointer<Float> = {
        let t = UnsafeMutablePointer<Float>.allocate(capacity: count + 1)
        var h: UInt64 = 0x1234_5678_9ABC
        for i in 0..<count { h = h &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; var x = h; x ^= x >> 33; x = x &* 0xFF51_AFD7_ED55_8CCD; x ^= x >> 33; t[i] = Float(x >> 40) / Float(1 << 24) }
        t[count] = t[0]
        return t
    }()
    static func chance(_ i: Int, _ k: Int) -> Float {
        var h = UInt64(bitPattern: Int64(i &* 374_761_393 &+ k &* 668_265_263)) &+ 0x9E37_79B9_7F4A_7C15
        h = (h ^ (h >> 30)) &* 0xBF58_476D_1CE4_E5B9; h = (h ^ (h >> 27)) &* 0x94D0_49BB_1331_11EB; h ^= h >> 31
        return Float(h >> 40) / Float(1 << 24)
    }
    /// From -1 to 1, changing slowly over one unit.
    static func field(_ x: Float, _ y: Float, _ k: Int) -> Float {
        let fx = x.rounded(.down), fy = y.rounded(.down), ix = Int(fx), iy = Int(fy), a = x - fx, b = y - fy, u = a * a * (3 - 2 * a), v = b * b * (3 - 2 * b)
        func at(_ i: Int, _ j: Int) -> Float { table[(i &* 157 &+ j &* 1031 &+ k &* 389) & (count - 1)] }
        let top = at(ix, iy) * (1 - u) + at(ix + 1, iy) * u, low = at(ix, iy + 1) * (1 - u) + at(ix + 1, iy + 1) * u
        return (top * (1 - v) + low * v) * 2 - 1
    }
}

/// One touch of the brush.
nonisolated struct OilDab {
    var x: Float, y: Float, turn: Float, long: Float, wide: Float, bend: Float = 0
    /// Two mixtures lie side by side in its hairs.
    var tone: Tone, other: Tone
    var relief: Float, hairs: Float, tip: Float, wet: Float, cover: Float, seed: Int
    /// It may run over the edge.
    var isLoose = false
}
/// A short piece of a long pull of the brush.
nonisolated struct OilPull { var ax: Float, ay: Float, bx: Float, by: Float, wa: Float, wb: Float, u: Float, tone: Tone, other: Tone, relief: Float, hairs: Float, dry: Float, seed: Int, inX: Float = 0, inY: Float = 0, outX: Float = 0, outY: Float = 0 }
nonisolated enum OilTouch {
    case dab(OilDab), pull(OilPull)
    /// Whatever the brush has left out within the shape is filled from below.
    case under(Tone)
    var place: CGPoint? { switch self { case .dab(let d): CGPoint(x: CGFloat(d.x), y: CGFloat(d.y)); case .pull(let p): CGPoint(x: CGFloat(p.bx), y: CGFloat(p.by)); case .under: nil } }
}

/// All touches of one stroke, in points from the corner of its canvas. The same for every size it is shown at.
final class OilPlan {
    /// How much room there is around the shape: blades of grass, leaves and hair along a line stand far off it.
    let margin: CGFloat
    static func margin(_ s: ArtStroke) -> CGFloat {
        let isTall = !s.isFilled && s.many == nil && [.grass, .leaves, .fur].contains(OilManner(rawValue: s.manner))
        return isTall ? 14 + CGFloat(OilStore.breadth(s) ?? 4) * 1.2 : 14
    }
    var touches: [OilTouch] = []
    /// How many touches are there at some moments: a few large ones come as slowly as many small ones.
    var marks: [(time: Double, count: Int)] = [(0, 0)]
    var edge: [CGPoint] = []
    /// How far over the edge paint may lie, and the loose dabs.
    var tight: CGFloat = 0.4, loose: CGFloat = 4
    /// How far from the edge the filling from below stays: there only dabs make the edge, here sharp and there lost.
    var core: CGFloat = 0
    /// Light that melts away towards the edge; and how much is seen through a film of thin paint.
    var fades = false, film: Float = 1
    var size: CGSize
    let id: Int
    private static var last = 0
    init(_ size: CGSize, margin: CGFloat = 14) { self.margin = margin; self.size = CGSize(width: size.width + margin * 2, height: size.height + margin * 2); Self.last += 1; id = Self.last }

    func count(_ drawn: Double) -> Int {
        guard drawn < 1 else { return touches.count }
        for (a, b) in zip(marks, marks.dropFirst()) where drawn <= b.time { return a.count + Int(Double(b.count - a.count) * (drawn - a.time) / max(0.0001, b.time - a.time)) }
        return touches.count
    }
    func place(_ drawn: Double) -> CGPoint? { let n = count(drawn); return touches[..<min(touches.count, n + 1)].suffix(3).reversed().lazy.compactMap(\.place).first }
    private func mark(_ time: Double) { marks.append((time, touches.count)) }

    // MARK: A filled shape

    /// Where a shape runs off the page: there it has no edge of its own.
    struct Sides: OptionSet { let rawValue: Int; static let left = Sides(rawValue: 1), right = Sides(rawValue: 2), top = Sides(rawValue: 4), low = Sides(rawValue: 8) }

    /// The nearest place of the edge: how far it is, which way it runs, and which way is out.
    private struct Side { var far: Float, turn: Float, nx: Float, ny: Float }

    /// `way` lies in the numbers of the plan.
    func fill(_ way: [CGPoint], manner: OilManner, breadth: Float?, tone: Tone, other: Tone?, seed: Int, isCalm: Bool = false, open: Sides = []) {
        guard way.count > 2 else { return }
        let box = way.dropFirst().reduce(CGRect(origin: way[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
        let w = Float(box.width), h = Float(box.height), least = max(0.5, min(w, h)), look = manner.look, isWide = w > 330 || w * h > 60_000, isSheet = isWide && h > 0.2 * w
        let P: [(x: Float, y: Float)] = ArtStroke.even(way, step: max(1.2, CGFloat(max(w, h)) / 70), closed: true).map { (Float($0.x), Float($0.y)) }
        guard P.count > 2 else { edge = way; touches = [.under(tone)]; mark(1); return }
        // A side that runs along the edge of the page is where the picture ends, not a form that turns away from the light.
        let x0 = Float(box.minX), x1 = Float(box.maxX), y1 = Float(box.maxY), y0 = Float(box.minY)
        var sides: [(ax: Float, ay: Float, bx: Float, by: Float, turn: Float, nx: Float, ny: Float)] = []
        var turned: Float = 0
        for i in P.indices { let a = P[i], b = P[(i + 1) % P.count]; turned += a.x * b.y - b.x * a.y }
        let out: Float = turned > 0 ? 1 : -1
        for i in P.indices {
            let a = P[i], b = P[(i + 1) % P.count], dx = b.x - a.x, dy = b.y - a.y, d = hypotf(dx, dy)
            guard d > 0.01 else { continue }
            if open.contains(.left) && max(a.x, b.x) < x0 + 2 || open.contains(.right) && min(a.x, b.x) > x1 - 2 || open.contains(.low) && min(a.y, b.y) > y1 - 2 || open.contains(.top) && max(a.y, b.y) < y0 + 2 { continue }
            sides.append((a.x, a.y, b.x, b.y, atan2f(dy, dx), dy / d * out, -dx / d * out))
        }
        func side(_ x: Float, _ y: Float) -> Side {
            var best: Float = 1e9, k = -1
            for (i, s) in sides.enumerated() {
                let dx = s.bx - s.ax, dy = s.by - s.ay, t = min(1, max(0, ((x - s.ax) * dx + (y - s.ay) * dy) / (dx * dx + dy * dy))), ex = x - s.ax - dx * t, ey = y - s.ay - dy * t, d = ex * ex + ey * ey
                if d < best { best = d; k = i }
            }
            return k < 0 ? Side(far: 1e4, turn: 0, nx: 0, ny: 0) : Side(far: best.squareRoot(), turn: sides[k].turn, nx: sides[k].nx, ny: sides[k].ny)
        }
        // The way the whole thing lies.
        let mx = P.reduce(0) { $0 + $1.x } / Float(P.count), my = P.reduce(0) { $0 + $1.y } / Float(P.count)
        var xx: Float = 0, yy: Float = 0, xy: Float = 0
        for p in P { xx += (p.x - mx) * (p.x - mx); yy += (p.y - my) * (p.y - my); xy += (p.x - mx) * (p.y - my) }
        let axis = 0.5 * atan2f(2 * xy, xx - yy), isLong = max(xx, yy) > 1.6 * min(xx, yy) || abs(xy) > 0.3 * max(xx, yy)
        let own = breadth ?? min(16, max(1.4, least * 0.17)), b = min(own, max(1.1, least * (manner == .glow ? 0.06 : 0.42))), isSmall = least < 8
        let wobble = isSmall || isCalm ? 0 : min(1.5, b * 0.1)
        tight = isSmall ? 0.25 : CGFloat(min(2.4, 0.3 + b * look.loose))
        loose = isSmall ? 0.6 : CGFloat(min(11, 1 + b * look.loose * 2.6))
        // Off the page it goes on for a bit, so that its rough edge is never seen there.
        let past = way.map { p in CGPoint(x: open.contains(.left) && p.x < box.minX + 1 ? p.x - 13 : open.contains(.right) && p.x > box.maxX - 1 ? p.x + 13 : p.x, y: open.contains(.top) && p.y < box.minY + 1 ? p.y - 13 : open.contains(.low) && p.y > box.maxY - 1 ? p.y + 13 : p.y) }
        edge = wobble == 0 ? past : ArtStroke.even(past, step: max(1.5, CGFloat(b) * 0.4), closed: true).map { p in
            let x = Float(p.x) / (b * 1.1), y = Float(p.y) / (b * 1.1)
            return CGPoint(x: p.x + CGFloat(OilNoise.field(x, y, seed) * wobble), y: p.y + CGFloat(OilNoise.field(x, y, seed + 7) * wobble))
        }
        if !isSmall, !isCalm, manner != .soft { core = CGFloat(min(manner == .grass || manner == .leaves ? 6 : 3, b * (manner == .grass || manner == .leaves ? 0.5 : 0.27), least * 0.07) * min(1, max(0, (least - 15) / 25))) }
        if manner == .leaves || manner == .grass, !isSmall { (tight, loose) = (min(5, CGFloat(b) * 0.4), min(12, CGFloat(b) * 0.9 + 2)) }
        let dark = (other ?? tone.shadow), base = isSmall ? tone : manner == .soft || manner == .glaze ? tone.to(dark, 0.4) : tone.to(dark, 0.62).to(Tone(70, 44, 60), 0.10)
        let inner = P.map { p in (x: p.x, y: p.y) }
        func holds(_ x: Float, _ y: Float) -> Bool {
            var isIn = false, j = inner.count - 1
            for i in inner.indices { if (inner[i].y > y) != (inner[j].y > y), x < (inner[j].x - inner[i].x) * (y - inner[i].y) / (inner[j].y - inner[i].y) + inner[i].x { isIn.toggle() }; j = i }
            return isIn
        }
        /// Where dabs go, in the order of a hand that works its way down the picture.
        func places(_ cell: Float, _ k: Int) -> [(x: Float, y: Float)] {
            let cell = max(cell, (w * h / 2600).squareRoot()), nx = Int((w / cell).rounded(.up)), ny = Int((h / cell).rounded(.up))
            var all: [(x: Float, y: Float, key: Float)] = []
            let band = max(1, 3 * b / cell)
            for j in 0...ny { for i in 0...nx {
                let n = seed &+ j &* 1009 &+ i, x = x0 + (Float(i) + OilNoise.chance(n, k) * 0.9 - 0.2 + (j % 2 == 0 ? 0 : 0.5)) * cell, y = y0 + (Float(j) + OilNoise.chance(n, k + 1) * 0.9 - 0.2) * cell
                guard holds(x, y) else { continue }
                let row = (Float(j) / band).rounded(.down), t = (x - x0) / max(1, w)
                all.append((x, y, row + (Int(row) % 2 == 0 ? t : 1 - t) * 0.9 + OilNoise.chance(n, k + 2) * 0.1))
            } }
            return all.sorted { $0.key < $1.key }.map { ($0.x, $0.y) }
        }
        /// The deepest place inside says how round the form is.
        let deep = max(1, min(least / 2, places(max(1.5, least / 7), 90).reduce(Float(0)) { max($0, side($1.x, $1.y).far) }))
        func turn(_ x: Float, _ y: Float, _ s: Side, _ n: Int) -> Float {
            let shake = OilNoise.chance(n, 3) - 0.5, flow = OilNoise.field(x / 60, y / 60, 5)
            /// Two ways are mixed as ways without a front and a back.
            func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { 0.5 * atan2f(sinf(2 * a) * (1 - t) + sinf(2 * b) * t, cosf(2 * a) * (1 - t) + cosf(2 * b) * t) }
            let near = max(0, 1 - s.far / max(b * 1.4, deep * 0.8))
            switch manner {
            case .level: return shake * 0.16 + flow * 0.10
            case .grass: return -.pi / 2 + shake * 0.9 + flow * 0.35
            case .leaves: return -0.7 + OilNoise.field(x / (b * 4), y / (b * 4), 9) * 2.2 + shake * 1.3
            case .knife: return isSheet || !isLong ? [-0.55, 0.25, -1.05, 0.9][Int(OilNoise.chance(Int(x / (b * 3)) &* 31 &+ Int(y / (b * 3)), 4) * 3.99)] + shake * 0.3 : mix(axis, s.turn, near) + shake * 0.35
            case .soft, .glaze: return isWide ? shake * 0.7 + flow * 0.5 : mix(isLong ? axis : -0.6, s.turn, min(1, near * 1.3)) + shake * 0.5
            case .swirl: return isSheet ? flow * 1.7 + OilNoise.field(x / 130, y / 130, 11) * 2 + shake * 0.25 : mix(isLong ? axis : s.turn, s.turn, min(1, near * 1.8)) + shake * 0.3
            case .glow: return atan2f(y - my, x - mx) + .pi / 2 + shake * 0.5
            case .fur:
                // Hair lies along the body and hangs down.
                var a = mix(isLong ? axis : .pi / 2, s.turn, near * 0.75)
                if sinf(a) < 0 { a += .pi }
                return a + shake * 0.55 + flow * 0.3
            case .long: return mix(isLong ? axis : s.turn, s.turn, min(1, near * 1.6)) + shake * 0.10
            case .broad: return mix(isSheet ? -0.35 + flow * 0.6 : isLong ? axis : -0.6, s.turn, near) + shake * 0.4
            }
        }
        /// From 1, turned to the light, to -1.
        func lit(_ x: Float, _ y: Float, _ s: Side) -> Float {
            let round = isSmall ? 0.25 : max(0, 1 - s.far / (deep * 1.15))
            let clump = OilNoise.field(x / max(6, b * 3.2), y / max(6, b * 3.2), seed & 63)
            let form = (-0.55 * s.nx - 0.83 * s.ny) * (isWide ? round * 0.8 : round.squareRoot())
            return max(-1, min(1, form + clump * (manner == .leaves ? 0.6 : manner == .soft ? 0.12 : 0.28)))
        }
        func colour(_ x: Float, _ y: Float, _ l: Float, _ n: Int) -> Tone {
            let shake = OilNoise.chance(n, 8) - 0.5
            guard let other else { return l > 0 ? tone.to(tone.lit, l * 0.75) : tone.to(tone.shadow, -l * (manner == .soft && tone.light > 0.8 ? 0.3 : 0.95)) }
            if manner.fallsDown || isWide { let t = min(1, max(0, (y - y0) / max(1, h) + shake * 0.22)), c = tone.to(other, t); return isWide ? l > 0 ? c.to(c.lit, l * 0.3) : c.to(c.shadow, -l * 0.25) : l > 0 ? c.to(c.lit, l * 0.4) : c.to(c.shadow, -l * 0.35) }
            return tone.to(other, min(1, max(0, 0.36 - l * 0.8 + shake * 0.25))).to(tone.lit, max(0, l - 0.45) * 0.5)
        }
        func lay(_ cell: Float, _ k: Int, long: Float, wide: Float, keep: (Float, Float) -> Bool = { _, _ in true }, tint: (Float, Float, Float, Int) -> Tone, relief: Float, cover: Float = 1) {
            for (i, p) in places(cell, k).enumerated() {
                let n = seed &+ k &* 7919 &+ i, s = side(p.x, p.y), l = lit(p.x, p.y, s)
                guard keep(l, OilNoise.chance(n, 12)) else { continue }
                let size = 0.75 + OilNoise.chance(n, 5) * 0.5, wd = wide * size, isFree = OilNoise.chance(n, 6) < (manner == .leaves || manner == .grass ? 0.5 : manner == .fur ? 0.35 : manner == .knife || manner == .soft ? 0.1 : 0.25)
                // Beside a sharp bend a long dab would cut the corner.
                let far = side(p.x + cosf(s.turn) * long * 0.4, p.y + sinf(s.turn) * long * 0.4), sharp = abs(sinf(far.turn - s.turn))
                let lg = max(wd * 1.2, long * (0.7 + OilNoise.chance(n, 7) * 0.6) * (s.far < wide ? 1 - sharp * 0.55 : 1))
                let c = tint(p.x, p.y, l, n), k = look.broken * (isSmall || isCalm ? 0.4 : 1)
                let one = c.broken(OilNoise.chance(n, 20) * 2 - 1, OilNoise.chance(n, 21) * 2 - 1, OilNoise.chance(n, 22) * 2 - 1, by: k), two = c.broken(OilNoise.chance(n, 23) * 2 - 1, OilNoise.chance(n, 24) * 2 - 1, OilNoise.chance(n, 25) * 2 - 1, by: k * 1.5)
                var a = turn(p.x, p.y, s, n)
                if manner == .level || manner == .soft || manner == .glaze, OilNoise.chance(n, 9) < 0.5 { a += .pi }
                var bend = (OilNoise.chance(n, 10) - 0.5) * (manner == .grass ? 1.2 : 0.4) / max(1, lg)
                // Along a round edge the dab goes round with it.
                if s.far < wide * 1.5, manner != .level, manner != .grass, manner != .knife { let d = sinf(far.turn - s.turn) / max(1, long * 0.4); bend = max(-1.2 / lg, min(1.2 / lg, cosf(a - s.turn) >= 0 ? d : -d)) }
                // A blade may look over the edge with its tip, not with half its length.
                var x = p.x, y = p.y
                if manner == .grass { for _ in 0..<5 where !holds(x + cosf(a) * (lg / 2 - 8), y + sinf(a) * (lg / 2 - 8)) && !(open.contains(.top) && y - lg / 2 < y0) { x -= cosf(a) * lg * 0.12; y -= sinf(a) * lg * 0.12 } }
                touches.append(.dab(OilDab(x: x, y: y, turn: a, long: lg, wide: wd, bend: bend, tone: one, other: two, relief: relief * look.relief * min(1, b / 5 + 0.25), hairs: look.hairs, tip: look.tip, wet: look.wet, cover: cover, seed: n & 0xFFFF, isLoose: isFree || manner == .grass)))
            }
        }
        let wide = b * look.wide, long = wide * look.long
        if manner == .glow {
            let far = other ?? tone
            lay((long * wide * 0.28).squareRoot(), 40, long: long, wide: wide * 1.3, tint: { x, y, _, _ in tone.to(far, min(1, hypotf((x - mx) / max(1, w / 2), (y - my) / max(1, h / 2)) * 1.3)) }, relief: 1, cover: look.cover)
            // All go round the middle, so the middle itself gets some of its own.
            for i in 0..<5 { touches.append(.dab(OilDab(x: mx, y: my, turn: Float(i) * 1.26, long: long * 1.2, wide: wide * 1.6, tone: tone, other: tone.lit, relief: 0.1, hairs: 0.5, tip: 0.5, wet: 0.2, cover: 0.45, seed: (seed &+ i) & 0xFFFF))) }
            fades = true
            return mark(1)
        }
        if manner == .glaze { film = 0.42 }
        if isSmall { touches.append(.under(tone)); mark(0.3) } else {
            // The dark mass.
            lay((b * b * 2.2).squareRoot(), 40, long: b * (manner == .level || manner == .long ? 5 : 3), wide: b * 1.5, tint: { x, y, l, n in isWide && other != nil ? colour(x, y, l - 0.3, n).to(Tone(70, 44, 60), 0.12) : l > 0 ? base : base.to(dark, -l) }, relief: 0.7)
            touches.append(.under(base))
            mark(0.32)
        }
        lay((long * wide * (manner == .grass ? 0.28 : 0.4)).squareRoot(), 50, long: long, wide: wide, tint: colour, relief: 1, cover: look.cover)
        mark(0.82)
        if !isCalm {
            // The lights last, thick and few; and something cool in the shade, where the sky looks in.
            let edge: Float = manner == .soft ? 0.7 : manner == .glaze ? 2 : 0.42
            lay((long * wide * 0.8).squareRoot(), 60, long: long * 0.75, wide: wide * 0.72, keep: { l, c in l > edge ? c < 0.7 : l < -0.5 && c < 0.22 }, tint: { x, y, l, n in l > 0 ? colour(x, y, l, n).lit : colour(x, y, l, n).to(Tone(112, 122, 176), tone.light > 0.82 ? 0.08 : 0.3) }, relief: 1.5, cover: 0.95)
        }
        mark(1)
    }

    // MARK: Lines

    /// One pull of a loaded brush, thinner towards its end. `until`: the colour it runs to.
    func pull(_ way: [CGPoint], breadth: Float, tone: Tone, until: Tone?, seed: Int, relief: Float = 1, hairs: Float = 1, from: Float = 0.55, end: Float = 0.25, dry: Float = 0.5) {
        let step = max(1, CGFloat(Brush.length(way)) / 260), p = ArtStroke.even(way, step: max(step, min(4, CGFloat(breadth) * 0.4)))
        guard p.count > 1 else { if let q = way.first { spot(q, breadth: breadth, tone: tone, seed: seed) }; return }
        /// Two pieces meet along the middle of their corner, so that no paint is laid twice.
        func meet(_ i: Int) -> (Float, Float) { guard i > 0, i < p.count - 1 else { return (0, 0) }; let x = Float(p[i + 1].x - p[i - 1].x), y = Float(p[i + 1].y - p[i - 1].y), d = max(0.001, hypotf(x, y)); return (x / d, y / d) }
        let n = Float(p.count - 1), long = Float(Brush.length(p))
        func wide(_ t: Float) -> Float { breadth * min(1, from + (1 - from) * min(1, t / 0.16)) * min(1, end + (1 - end) * min(1, (1 - t) / 0.4)) * (1 + OilNoise.field(t * long / max(4, breadth * 2.5), 0, seed & 63) * 0.10) }
        for i in 0..<(p.count - 1) {
            let t = Float(i) / n, s = Float(i + 1) / n, c = until.map { tone.to($0, t) } ?? tone, v = OilNoise.field(t * long / max(6, breadth * 2), 3, seed & 63)
            touches.append(.pull(OilPull(ax: Float(p[i].x), ay: Float(p[i].y), bx: Float(p[i + 1].x), by: Float(p[i + 1].y), wa: wide(t), wb: wide(s), u: t * long, tone: c.broken(v, v * 0.6, 0.2, by: 0.7), other: c.broken(-0.9, 0.8, -0.6, by: 1.1), relief: relief * min(1, breadth / 5 + 0.2), hairs: hairs, dry: max(0, t - 0.6) * 2.5 * dry, seed: seed & 0xFFFF, inX: meet(i).0, inY: meet(i).1, outX: meet(i + 1).0, outY: meet(i + 1).1)))
        }
    }
    func spot(_ p: CGPoint, breadth: Float, long: Float = 1.25, turn: Float = -0.5, tone: Tone, seed: Int, relief: Float = 1) {
        let c = { (k: Int) in OilNoise.chance(seed, k) * 2 - 1 }
        touches.append(.dab(OilDab(x: Float(p.x), y: Float(p.y), turn: turn, long: breadth * long, wide: breadth, tone: tone.broken(c(1), c(2), c(3), by: 0.8), other: tone.broken(c(4), c(5), c(6), by: 1.2), relief: relief * min(1, breadth / 5 + 0.3), hairs: 0.8, tip: 0.3, wet: 0.08, cover: 1, seed: seed & 0xFFFF, isLoose: true)))
    }
    func finish() { if marks.last?.time != 1 { mark(1) } }
}

/// Paint on a transparent ground: its colour, how much of it, and how high it stands, in pixels.
nonisolated final class OilCanvas: @unchecked Sendable {
    let wide: Int, high: Int, density: Float
    private let paint: UnsafeMutablePointer<Float>, bytes: UnsafeMutablePointer<UInt8>
    private let tight: [UInt8], loose: [UInt8], core: [UInt8], isMasked: Bool, film: Float
    /// What has changed since the light last fell on it.
    private var x0: Int, y0: Int, x1 = 0, y1 = 0
    var done = 0

    @MainActor init(_ plan: OilPlan, density: CGFloat) {
        wide = max(1, Int((plan.size.width * density).rounded(.up))); high = max(1, Int((plan.size.height * density).rounded(.up)))
        self.density = Float(density)
        paint = .allocate(capacity: wide * high * 5); paint.initialize(repeating: 0, count: wide * high * 5)
        bytes = .allocate(capacity: wide * high * 4); bytes.initialize(repeating: 0, count: wide * high * 4)
        isMasked = !plan.edge.isEmpty
        film = plan.film
        tight = isMasked ? Self.mask(plan.edge, by: plan.tight, wide, high, density, fades: plan.fades) : []
        loose = plan.fades ? tight : isMasked ? Self.mask(plan.edge, by: plan.loose, wide, high, density) : []
        core = isMasked ? plan.core > 0 ? Self.mask(plan.edge, by: -plan.core, wide, high, density) : tight : []
        (x0, y0) = (wide, high)
    }
    deinit { paint.deallocate(); bytes.deallocate() }

    private static func mask(_ edge: [CGPoint], by far: CGFloat, _ w: Int, _ h: Int, _ density: CGFloat, fades: Bool = false) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: w * h)
        out.withUnsafeMutableBytes { m in
            guard let c = CGContext(data: m.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: density, y: -density)
            if fades {
                let b = edge.dropFirst().reduce(CGRect(origin: edge[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }, stops: [CGFloat] = [0, 0.2, 0.4, 0.6, 0.8, 1]
                let grays = stops.flatMap { [pow(1 - $0, 1.2), 1] }
                c.translateBy(x: b.midX, y: b.midY); c.scaleBy(x: b.width / 2, y: b.height / 2)
                if let g = CGGradient(colorSpace: CGColorSpaceCreateDeviceGray(), colorComponents: grays, locations: stops, count: stops.count) { c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: []) }
                return
            }
            let p = CGMutablePath(); p.addLines(between: edge); p.closeSubpath()
            c.setFillColor(gray: 1, alpha: 1); c.setStrokeColor(gray: far < 0 ? 0 : 1, alpha: 1); c.setLineWidth(abs(far) * 2); c.setLineJoin(.round)
            c.addPath(p); c.fillPath(); c.addPath(p); c.strokePath()
        }
        return out
    }

    func lay(_ touches: ArraySlice<OilTouch>) {
        done = touches.endIndex
        guard !touches.isEmpty else { return }
        // Much paint is laid by several hands, each in rows of its own; the order of the dabs is the same in all of them.
        var work: Float = 0
        for t in touches { switch t { case .dab(let d): work += d.long * d.wide * density * density; case .pull(let p): work += 4 * p.wa * density * density; case .under: work += Float(wide * high) } }
        let all = Array(touches), hands = work < 60_000 ? 1 : min(8, max(1, high / 24))
        let paint: @Sendable (Int) -> Void = { [self] n in
            let rows = high * n / hands..<high * (n + 1) / hands
            for t in all { switch t { case .dab(let d): dab(d, rows); case .pull(let p): pull(p, rows); case .under(let c): under(c, rows) } }
        }
        for t in all { touch(t) }
        if hands == 1 { paint(0) } else { DispatchQueue.concurrentPerform(iterations: hands, execute: paint) }
    }
    private func touch(_ t: OilTouch) {
        let (x, y, far): (Float, Float, Float)
        switch t {
        case .under: return (x0, y0, x1, y1) = (0, 0, wide, high)
        case .dab(let d): (x, y, far) = (d.x, d.y, d.long / 2 + d.wide / 2 + abs(d.bend) * d.long * d.long / 8)
        case .pull(let p): (x, y, far) = ((p.ax + p.bx) / 2, (p.ay + p.by) / 2, hypotf(p.bx - p.ax, p.by - p.ay) / 2 + max(p.wa, p.wb) / 2)
        }
        let e = far * density + 3
        x0 = min(x0, max(0, Int(x * density - e))); y0 = min(y0, max(0, Int(y * density - e))); x1 = max(x1, min(wide, Int(x * density + e))); y1 = max(y1, min(high, Int(y * density + e)))
    }

    /// Lays wet paint over what is there. The new paint covers the relief of the old one but for a trace.
    @inline(__always) private func put(_ i: Int, _ r: Float, _ g: Float, _ b: Float, _ a: Float, _ height: Float, _ wet: Float) {
        let p = paint + i * 5, old = p[3], rest = 1 - a
        var r = r, g = g, b = b
        if old > 0.05, wet > 0 { let k = wet / old, w = 1 - wet; r = r * w + p[0] * k; g = g * w + p[1] * k; b = b * w + p[2] * k }
        p[0] = p[0] * rest + r * a; p[1] = p[1] * rest + g * a; p[2] = p[2] * rest + b * a
        p[3] = old * rest + a
        p[4] = p[4] * (rest + 0.18 * a) + height * a
    }

    private func under(_ c: Tone, _ rows: Range<Int>) {
        guard isMasked else { return }
        for i in rows.lowerBound * wide..<rows.upperBound * wide where core[i] > 0 {
            let p = paint + i * 5, room = (1 - p[3]) * Float(core[i]) / 255
            if room > 0.004 { p[0] += c.r * room; p[1] += c.g * room; p[2] += c.b * room; p[3] += room; p[4] += 0.18 * room }
        }
    }

    private func dab(_ d: OilDab, _ rows: Range<Int>) {
        let k = density, cx = d.x * k, cy = d.y * k, hl = max(0.7, d.long * k / 2), hw = max(0.6, d.wide * k / 2), bend = d.bend / k / 2, sag = abs(bend) * hl * hl
        let co = cosf(d.turn), si = sinf(d.turn), rx = abs(co) * hl + abs(si) * (hw + sag) + 1, ry = abs(si) * hl + abs(co) * (hw + sag) + 1
        let left = max(1, Int(cx - rx)), right = min(wide - 1, Int(cx + rx) + 2), top = max(1, rows.lowerBound, Int(cy - ry)), low = min(high - 1, rows.upperBound, Int(cy + ry) + 2)
        guard left < right, top < low else { return }
        // How broad the dab is from its beginning to its end: set down round, drawn out to a point.
        let steps = 24, tail = 0.12 + d.tip * 0.75, thin: Float = d.tip < 0.1 ? 0.6 : 0.12
        withUnsafeTemporaryAllocation(of: Float.self, capacity: steps + 2) { form in
                        for j in 0...steps {
                let t = Float(j) / Float(steps), a = min(1, t / 0.14), e = min(1, (1 - t) / tail), head = (1 - (1 - a) * (1 - a)).squareRoot(), end = (1 - (1 - e) * (1 - e)).squareRoot()
                form[j] = max(0.02, head * (end * (1 - d.tip) + e * d.tip * 0.6 + end * d.tip * 0.4))
            }
            form[steps + 1] = form[steps]
            let noise = OilNoise.table, mask = OilNoise.count - 1, hair = max(0.85, 0.6 * k), s0 = d.seed &* 37, s1 = d.seed &* 101 &+ 777, s2 = d.seed &* 59 &+ 1311, stretch = max(4, 7 * k), fray = 0.05 + 0.2 * min(1, hw / hl) * min(1, d.hairs), body = max(1, 0.8 * k)
            let wayMask = d.isLoose ? loose : tight, hasMask = isMasked
            for y in top..<low {
                let dy = Float(y) + 0.5 - cy
                // Only the part of the row that the dab can reach.
                var from = Float(left), to = Float(right)
                if abs(co) > 0.02 { let m = cx - dy * si / co, e = (hl + 1) / abs(co); from = max(from, m - e); to = min(to, m + e) }
                if abs(si) > 0.02 { let m = cx + dy * co / si, e = (hw + sag + 1) / abs(si); from = max(from, m - e); to = min(to, m + e) }
                guard from < to else { continue }
                for x in Int(from)..<min(right, Int(to) + 1) {
                    let i = y * wide + x
                    var a: Float = 1
                    if hasMask { let m = wayMask[i]; if m == 0 { continue }; a = Float(m) / 255 }
                    let dx = Float(x) + 0.5 - cx, u = dx * co + dy * si
                    guard abs(u) < hl else { continue }
                    let v = dy * co - dx * si - bend * u * u + sag * 0.33
                    guard abs(v) < hw + 0.5 else { continue }
                    // The hairs waver a little on their way, and here and there the paint closes over them.
                    let m = (u + hl) / stretch + 64, mn = Int(m), mf = m - Float(mn), way = noise[(s2 &+ mn) & mask] * (1 - mf) + noise[(s2 &+ mn &+ 1) & mask] * mf
                    let z = v / (hair * 3.1) + 512 + way * 0.5, zn = Int(z), zf = z - Float(zn), c0 = noise[(s1 &+ zn) & mask], c1 = noise[(s1 &+ zn &+ 1) & mask], two = c0 + (c1 - c0) * zf
                    let q = v / hair + 512 + way * 1.6, qn = Int(q), qf = q - Float(qn), h0 = noise[(s0 &+ qn) & mask], h1 = noise[(s0 &+ qn &+ 1) & mask], one = 0.5 + (h0 + (h1 - h0) * qf - 0.5) * (0.35 + way * 0.75) + (two - 0.5) * 0.4
                    // Not all of them begin and end at the same place.
                    let t = min(1, max(0, (u + hl) / (2 * hl) * 1.1 - 0.05 + (one - 0.5) * fray)), at = t * Float(steps), n = min(steps - 1, Int(at)), w = hw * (form[n] + (form[n + 1] - form[n]) * (at - Float(n)))
                    let gone = w - abs(v)
                    guard gone > -0.5 else { continue }
                    a *= min(1, gone + 0.5)
                    // The hairs run dry towards the end, one sooner than the other.
                    let dry = 1 - (t - 0.62) * 2.6 * d.hairs * (1.15 - one)
                    if dry < 1 { a *= max(0, min(1, dry * 1.6)) }
                    a *= d.cover * min(1, (1 - t) * 9 * tail + thin) * min(1, t * 16 + thin * 2)
                    guard a > 0.004 else { continue }
                    let rim = min(1, abs(v) / w), ridge = rim * rim * rim, press = 0.55 + (one - 0.5) * 0.9 * d.hairs + ridge * 0.35 + (t > 0.8 ? (t - 0.8) * 1.2 : 0)
                    let side = min(1, max(0, (two - 0.5) * 2.2 + 0.4)), shade = 1 + (one - 0.5) * 0.13 * d.hairs
                    put(i, (d.tone.r + (d.other.r - d.tone.r) * side) * shade, (d.tone.g + (d.other.g - d.tone.g) * side) * shade, (d.tone.b + (d.other.b - d.tone.b) * side) * shade, a, press * d.relief * min(1, 0.3 + gone / body * 0.7), d.wet * (0.4 + t))
                }
            }
        }
    }

    private func pull(_ p: OilPull, _ rows: Range<Int>) {
        let k = density, ax = p.ax * k, ay = p.ay * k, dx = p.bx * k - ax, dy = p.by * k - ay, dd = max(0.0001, dx * dx + dy * dy), most = max(p.wa, p.wb) * k / 2 + 1
        let left = max(1, Int(min(ax, ax + dx) - most)), right = min(wide - 1, Int(max(ax, ax + dx) + most) + 2), top = max(1, rows.lowerBound, Int(min(ay, ay + dy) - most)), low = min(high - 1, rows.upperBound, Int(max(ay, ay + dy) + most) + 2)
        guard left < right, top < low else { return }
        let noise = OilNoise.table, mask = OilNoise.count - 1, hair = max(0.85, 0.55 * k), s0 = p.seed &* 37, s1 = p.seed &* 101 &+ 777
        for y in top..<low { for x in left..<right {
            let ex = Float(x) + 0.5 - ax, ey = Float(y) + 0.5 - ay, raw = (ex * dx + ey * dy) / dd
            // Each piece takes its own share of the way; only the two ends are round.
            if p.inX != 0 || p.inY != 0, ex * p.inX + ey * p.inY < 0 { continue }
            if p.outX != 0 || p.outY != 0, (ex - dx) * p.outX + (ey - dy) * p.outY >= 0 { continue }
            let t = min(1, max(0, raw)), qx = ex - dx * t, qy = ey - dy * t, far = (qx * qx + qy * qy).squareRoot(), w = max(0.45, (p.wa + (p.wb - p.wa) * t) * k / 2), gone = w - far
            guard gone > -0.5 else { continue }
            var a = min(1, gone + 0.5) * min(1, w / 0.6)
            let v = (ey * dx - ex * dy) >= 0 ? far : -far
            let m = (p.u + (dd.squareRoot() / k) * t) / 9 + 64, mn = Int(m), mf = m - Float(mn), way = noise[(s1 &+ mn) & mask] * (1 - mf) + noise[(s1 &+ mn &+ 1) & mask] * mf
            let q = v / hair + 512 + way * 1.4, qn = Int(q), qf = q - Float(qn), h0 = noise[(s0 &+ qn) & mask], h1 = noise[(s0 &+ qn &+ 1) & mask], one = 0.5 + (h0 + (h1 - h0) * qf - 0.5) * (0.4 + way * 0.8)
            let z = v / (hair * 3.1) + 512 + way * 0.5, zn = Int(z), zf = z - Float(zn), c0 = noise[(s1 &+ zn) & mask], c1 = noise[(s1 &+ zn &+ 1) & mask], two = c0 + (c1 - c0) * zf
            if p.dry > 0 { a *= max(0, min(1, 1.5 - p.dry * 1.7 * (1.1 - one) * p.hairs)) }
            guard a > 0.004 else { continue }
            let i = y * wide + x, rim = min(1, far / w), press = 0.55 + (one - 0.5) * 0.9 * p.hairs + rim * rim * rim * 0.35
            let side = min(1, max(0, (two - 0.5) * 2.2 + 0.4)), shade = 1 + (one - 0.5) * 0.13 * p.hairs
            put(i, (p.tone.r + (p.other.r - p.tone.r) * side) * shade, (p.tone.g + (p.other.g - p.tone.g) * side) * shade, (p.tone.b + (p.other.b - p.tone.b) * side) * shade, a, press * p.relief * min(1, 0.3 + gone / max(1, 0.8 * k) * 0.7), 0.05)
        } }
    }

    /// The lamp stands at the upper left: what rises towards it is light, what falls away from it dark.
    private func shine() {
        let ax = max(1, x0 - 1), ay = max(1, y0 - 1), bx = min(wide - 1, x1 + 1), by = min(high - 1, y1 + 1), gain = density / 2.83 * 0.62, row = wide * 5
        if ax < bx, ay < by {
            for y in ay..<by {
                var p = paint + (y * wide + ax) * 5, o = bytes + (y * wide + ax) * 4
                for _ in ax..<bx {
                    let a = p[3]
                    if a > 0.003 {
                        let s = (p[row + 9] - p[4 - row - 5]) * gain
                        var r = p[0], g = p[1], b = p[2]
                        if s > 0 { let k = min(0.34, s * 0.42), top = 255 * a; r += (top - r) * k; g += (top * 0.975 - g) * k; b += (top * 0.90 - b) * k } else { let k = 1 + max(-0.45, s * 0.62); r *= k; g *= k; b *= k * 0.985 + 0.015 }
                        let most = 255 * a * film
                        if film < 1 { r *= film; g *= film; b *= film }
                        o[0] = UInt8(max(0, min(most, r))); o[1] = UInt8(max(0, min(most, g))); o[2] = UInt8(max(0, min(most, b))); o[3] = UInt8(min(255, most))
                    }
                    p += 5; o += 4
                }
            }
        }
        (x0, y0, x1, y1) = (wide, high, 0, 0)
    }
    func image() -> CGImage? {
        shine()
        guard let data = CFDataCreate(nil, bytes, wide * high * 4), let from = CGDataProvider(data: data), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: wide, height: high, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: wide * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: from, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// What has been worked out is kept: the touches of a stroke, its canvas while it is painted, and its picture when it is done.
@MainActor enum OilStore {
    private struct Key: Hashable { var form: [Int], tint: Int, other: Int, manner: String, size: Int, kind: String }
    private struct Shown: Hashable { var plan: Int, density: Int }
    private static var plans: [Key: OilPlan] = [:], plansUsed: [Key] = []
    private static var wet: [(key: Shown, canvas: OilCanvas)] = []
    private static var done: [Shown: (image: CGImage, used: Int)] = [:], bytes = 0, clock = 0
    static let most = 280_000_000
    private static let steps: [CGFloat] = [0.6, 1, 1.6, 2.4, 3.4, 5]

    /// As sharp as it is shown, but large shapes not sharper than the eye sees in broad strokes.
    static func sharpness(_ wanted: CGFloat, _ size: CGSize) -> CGFloat {
        let step = steps.first { $0 >= wanted * 0.9 } ?? steps.last!
        return min(step, (1_200_000 / max(1, size.width * size.height)).squareRoot())
    }
    static func image(_ plan: OilPlan, drawn: Double, density: CGFloat) -> CGImage? {
        let d = sharpness(density, plan.size), key = Shown(plan: plan.id, density: Int((d * 100).rounded()))
        clock += 1
        let began = ContinuousClock.now
        defer { let t = (ContinuousClock.now - began) / .milliseconds(1); if t > 4 { Log.line("oil \(Int(plan.size.width))x\(Int(plan.size.height)) at \(d) \(plan.touches.count) touches \(drawn < 1 ? "a part" : "whole") \(String(format: "%.1f", t)) ms") } }
        if drawn >= 1, let known = done[key] { done[key]!.used = clock; return known.image }
        let count = plan.count(drawn)
        var canvas = wet.first { $0.key == key }?.canvas
        if canvas == nil || canvas!.done > count {
            wet.removeAll { $0.key == key }
            if wet.count > 7 { wet.removeFirst() }
            canvas = OilCanvas(plan, density: d)
            wet.append((key, canvas!))
        }
        guard let canvas else { return nil }
        canvas.lay(plan.touches[canvas.done..<count])
        let image = canvas.image()
        if drawn >= 1, let image {
            wet.removeAll { $0.key == key }
            done[key] = (image, clock); bytes += image.bytesPerRow * image.height
            // The ones not seen for longest go first.
            if bytes > most { for (k, v) in done.sorted(by: { $0.value.used < $1.value.used }) where bytes > most * 3 / 4 { bytes -= v.image.bytesPerRow * v.image.height; done[k] = nil } }
        }
        return image
    }
    private static func keep(_ key: Key, _ make: () -> OilPlan) -> OilPlan {
        if let known = plans[key] { return known }
        if plans.count > 600 { for k in plansUsed.prefix(200) { plans[k] = nil }; plansUsed.removeFirst(min(200, plansUsed.count)) }
        let began = ContinuousClock.now, new = make(), t = (ContinuousClock.now - began) / .milliseconds(1)
        if t > 4 { Log.line("oil plan \(new.touches.count) touches \(String(format: "%.1f", t)) ms") }
        plans[key] = new; plansUsed.append(key)
        return new
    }
    /// The breadth of the brush in points, when the AI has said it.
    static func breadth(_ s: ArtStroke) -> Float? { s.size > 0 ? Float(min(90, s.size) * 0.6) : nil }
    /// Where it lies on the page is not part of it: moved, it is the same painting.
    static func plan(_ s: ArtStroke) -> OilPlan? {
        let b = s.bounds, o = b.origin, r = s.many
        let points = r.map { $0.area.map { CGPoint(x: $0.x * ArtStroke.wide, y: $0.y * ArtStroke.wide) } } ?? { if case .box = s.item.shape { [o, CGPoint(x: b.maxX, y: b.maxY)] } else { s.corners } }()
        guard !points.isEmpty else { return nil }
        let form = points.flatMap { [Int((($0.x - o.x) * 10).rounded()), Int((($0.y - o.y) * 10).rounded())] } + (r.map { [$0.across, $0.down, Int(($0.size * 10_000).rounded())] } ?? [])
        let kind = r.map { $0.kind.rawValue + $0.what.rawValue } ?? "\(s.isFilled) \(s.isArrow) \(s.isSmooth) \(s.item.text.isEmpty)"
        let page = CGRect(x: 0, y: 0, width: ArtStroke.wide, height: ArtStroke.wide * Pad.height)
        var open: OilPlan.Sides = []
        // What is carried over from another page ends a little before the edge of this one: a wide plane runs on to it.
        let near: CGFloat = b.width > 400 || b.height > 330 ? 7 : 1
        if s.isFilled, r == nil { if b.minX < near { open.insert(.left) }; if b.maxX > page.maxX - near { open.insert(.right) }; if b.minY < near { open.insert(.top) }; if b.maxY > page.maxY - near { open.insert(.low) } }
        let key = Key(form: form + [open.rawValue], tint: s.paint.tint, other: s.paint.other ?? -1, manner: s.manner, size: Int((s.size * 10).rounded()), kind: kind)
        return keep(key) {
            let plan = OilPlan(b.size, margin: OilPlan.margin(s)), m = plan.margin, tone = Tone(s.tint), other = s.paint.other.map { Tone(Shade(hex: $0)) }, seed = form.reduce(s.paint.tint & 0xFFFF) { ($0 &* 31 &+ $1) & 0xFFFFF }
            let on = { (p: CGPoint) in CGPoint(x: p.x - o.x + m, y: p.y - o.y + m) }, breadth = breadth(s), manner = OilManner(rawValue: s.manner) ?? .broad
            if s.many != nil { plan.strew(s.pieces.map { $0.map { ($0.points.map(on), $0.closed) } }, r!, tone, seed) } else if s.isFilled {
                let hasWords = !s.item.text.isEmpty
                if hasWords { plan.label(s.way.map(on), tone, other, seed) } else { plan.fill(s.way.map(on), manner: manner, breadth: breadth, tone: tone, other: other, seed: seed, open: open) }
            } else { plan.line(s.way.map(on), manner, breadth ?? 4, tone, other, seed, isArrow: s.isArrow) }
            plan.finish()
            return plan
        }
    }
    /// The first thin wash on the linen, and the sweep of paint below a title.
    static func wash(_ size: CGSize) -> OilPlan {
        keep(Key(form: [Int(size.width), Int(size.height)], tint: 0, other: 0, manner: "", size: 0, kind: "wash")) {
            let plan = OilPlan(size), m = plan.margin, r = CGRect(x: m, y: m, width: size.width, height: size.height)
            plan.fill(Repeat.corners(r), manner: .soft, breadth: 26, tone: Tone(214, 172, 122), other: Tone(188, 138, 92), seed: 11, isCalm: true)
            return plan
        }
    }
    static func sweep(_ size: CGSize) -> OilPlan {
        keep(Key(form: [Int(size.width), Int(size.height)], tint: 0, other: 0, manner: "", size: 0, kind: "sweep")) {
            let plan = OilPlan(size), m = plan.margin, h = Float(size.height)
            for (i, y) in [0.30, 0.68, 0.48].enumerated() {
                let a = CGPoint(x: m + CGFloat(i % 2) * 5, y: m + size.height * y + 1), b = CGPoint(x: m + size.width - CGFloat(i) * 3, y: m + size.height * y - 1)
                plan.pull(i == 1 ? [b, a] : [a, b], breadth: h * 0.62, tone: Tone(246, 229, 192), until: Tone(240, 214, 168), seed: 40 + i, relief: 0.75, hairs: 0.55, from: 0.8, end: 0.7, dry: 0.7)
            }
            plan.finish()
            return plan
        }
    }
    /// Warm where the lamp stands, brown towards the far corners. A picture, as a gradient that lets something through is printed in a PDF as if it were solid.
    static let varnish: CGImage? = {
        let w = 240, h = 150
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let d = hypot(Double(x) - 0.36 * Double(w), Double(y) - 0.34 * Double(h)) / (0.78 * Double(w)), t = min(1, max(0, d < 0.5 ? d * 2 : d * 2 - 1)), i = (y * w + x) * 4
            let tone = d < 0.5 ? Shade(255, 224, 154) : Shade(255, 214, 140).mixed(min(1, t * 2.4), of: Shade(60, 26, 20)), much = d < 0.5 ? 0.10 - 0.07 * t : 0.03 + 0.13 * t
            // Neighbours differ by less than one step of colour, so a little chance keeps rings from being seen.
            func byte(_ v: Double, _ k: Int) -> UInt8 { UInt8(max(0, min(255, v * much + Double(OilNoise.chance(y * w + x, k)) * 0.9))) }
            (out[i], out[i + 1], out[i + 2], out[i + 3]) = (byte(tone.r, 1), byte(tone.g, 1), byte(tone.b, 1), byte(255, 1))
        } }
        return CGDataProvider(data: Data(out) as CFData).flatMap { CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
    }()
    /// Threads over and under each other, four pixels for a point, light where one lies on top. It repeats every 32 points.
    static let weave: CGImage? = {
        let n = 128, period = 128.0 / 18
        var out = [UInt8](repeating: 0, count: n * n * 4)
        for y in 0..<n { for x in 0..<n {
            let u = Double(x) / period, v = Double(y) / period, isOver = (Int(u) + Int(v)) % 2 == 0, a = sin((u - u.rounded(.down)) * .pi), b = sin((v - v.rounded(.down)) * .pi)
            let t = (isOver ? a * 0.75 + b * 0.25 : b * 0.75 + a * 0.25) - 0.62 + Double(OilNoise.chance(x / 5 &* 7 &+ y / 5, 3) - 0.5) * 0.7, k = UInt8(min(24, abs(t) * (t > 0 ? 12 : 19))), i = (y * n + x) * 4
            (out[i], out[i + 1], out[i + 2], out[i + 3]) = t > 0 ? (k, k, UInt8(Double(k) * 0.9), k) : (UInt8(Double(k) * 0.2), UInt8(Double(k) * 0.12), UInt8(Double(k) * 0.1), k)
        } }
        return CGDataProvider(data: Data(out) as CFData).flatMap { CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
    }()
}

extension OilPlan {
    /// A line: one pull of the brush, or for leaves, grass and hair a row of small dabs along it, as broad as the brush.
    func line(_ way: [CGPoint], _ manner: OilManner, _ breadth: Float, _ tone: Tone, _ other: Tone?, _ seed: Int, isArrow: Bool) {
        let c = { (i: Int, k: Int) in OilNoise.chance(seed &+ i &* 131, k) }
        let length = Float(Brush.length(way))
        if !isArrow, breadth > 2.8, way.count > 1, way.count == 2 && length < breadth * 14 || [.level, .swirl, .knife].contains(manner) {
            // Touches rather than a pull: one for a short light, for a long line one after the other, not quite in a row.
            let long = way.count == 2 && length < breadth * 14 ? length : min(length, max(8, breadth * 4.5)), p = ArtStroke.even(way, step: CGFloat(max(1, long * 0.42))), one = long == length
            for i in 0..<(one ? 1 : p.count) {
                let a = one ? way[0] : p[max(0, i - 1)], b = one ? way[way.count - 1] : p[min(p.count - 1, i + 1)], m = one ? CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) : p[i], t = one ? 0.5 : Float(i) / Float(p.count)
                let base = other.map { tone.to($0, one ? 0.25 : t) } ?? tone, k = one ? Float(0.6) : 1
                touches.append(.dab(OilDab(x: Float(m.x), y: Float(m.y) + (one ? 0 : (c(i, 1) - 0.5) * breadth * 0.75), turn: atan2f(Float(b.y - a.y), Float(b.x - a.x)) + (one ? 0 : (c(i, 2) - 0.5) * 0.2), long: long * (one ? 1.04 : 0.8 + c(i, 3) * 0.5), wide: breadth * (one ? 1.05 : 0.45 + c(i, 4) * 0.7), tone: base.broken(c(i, 5) * 2 - 1, c(i, 6) * 2 - 1, 0, by: k), other: base.broken(c(i, 7) * 2 - 1, c(i, 8) * 2 - 1, 0, by: 1.4), relief: min(1.3, 0.4 + breadth / 6), hairs: 1, tip: one && manner != .long ? 0.4 : 0.75, wet: 0.12, cover: 1, seed: (seed &+ i) & 0xFFFF)))
            }
            return
        }
        if !isArrow, [.leaves, .grass, .fur].contains(manner), way.count > 1, breadth > 4 {
            let each = manner == .leaves ? max(2.2, min(8, breadth * 0.3)) : manner == .fur ? max(1.7, min(5, breadth * 0.3)) : max(1.4, min(5, breadth * 0.16)), p = ArtStroke.even(way, step: CGFloat(each * (manner == .leaves ? 0.32 : 0.42))), n = p.count
            // Hair grows on something.
            if manner == .fur, breadth > 9 { pull(way, breadth: breadth * 0.8, tone: tone, until: other, seed: seed, end: 0.45) }
            for i in 0..<n {
                let q = p[i], next = p[min(n - 1, i + 2)], prev = p[max(0, i - 2)], along = atan2f(Float(next.y - prev.y), Float(next.x - prev.x)), off = (c(i, 1) + c(i, 2) - 1) * breadth * (manner == .leaves ? 0.62 : manner == .fur ? 0.5 : 0.12)
                let t = other == nil ? 0 : manner == .leaves ? min(1, max(0, off / breadth + 0.5 + (c(i, 3) - 0.5) * 0.4)) : Float(i) / Float(max(1, n - 1)), base = other.map { tone.to($0, t) } ?? tone, l = manner == .leaves ? -off / breadth * 1.4 + (c(i, 4) - 0.5) : (c(i, 4) - 0.5) * (manner == .fur ? 0.8 : 1.5)
                let tint = l > 0 ? base.to(base.lit, min(1, l)) : base.to(base.shadow, min(1, -l)), long = manner == .leaves ? each * 1.7 : breadth * (manner == .fur ? max(0.8, 9 / breadth) : 0.6) * (1 + c(i, 5))
                let turn = manner == .grass ? -Float.pi / 2 + (c(i, 6) - 0.5) * 0.8 : manner == .leaves ? c(i, 6) * 6.28 : along + (c(i, 6) - 0.5) * 0.55
                let lift: Float = manner == .grass ? 0.4 : 0, x = Float(q.x) + (manner == .leaves ? (c(i, 7) - 0.5) * each : manner == .fur ? -sinf(along) * off : cosf(turn) * long * lift), y = Float(q.y) + (manner == .leaves ? off : manner == .fur ? cosf(along) * off : sinf(turn) * long * lift)
                touches.append(.dab(OilDab(x: x, y: y, turn: turn, long: long, wide: each, bend: (c(i, 8) - 0.5) / max(1, long), tone: tint.broken(c(i, 9) * 2 - 1, c(i, 10) * 2 - 1, c(i, 11) * 2 - 1, by: 1), other: tint.broken(c(i, 12) * 2 - 1, c(i, 13) * 2 - 1, 0, by: 1.4), relief: min(1.2, 0.4 + each / 6), hairs: 0.9, tip: manner == .leaves ? 0.35 : 1, wet: 0.12, cover: 1, seed: (seed &+ i) & 0xFFFF)))
            }
            return
        }
        pull(way, breadth: breadth, tone: tone, until: other, seed: seed)
        if isArrow, let e = way.last, way.count > 1 {
            let back = ArtStroke.even(way.reversed(), step: 8).dropFirst().first ?? way[0], a = atan2(back.y - e.y, back.x - e.x), n = min(CGFloat(max(13, breadth * 2.9)), Brush.length(way) * 0.5)
            for turn in [0.52, -0.52] { pull([e, CGPoint(x: e.x + cos(a + turn) * n, y: e.y + sin(a + turn) * n)], breadth: breadth * 0.95, tone: other ?? tone, until: nil, seed: seed + 9, from: 0.8, end: 0.4, dry: 0.3) }
        } else if breadth > 6, way.count > 1 {
            // A round limb: light along the side of the lamp, shade along the other.
            for (dx, dy, wide, c) in [(CGFloat(0.22), CGFloat(0.26), Float(0.42), tone.shadow), (-0.17, -0.24, 0.34, tone.lit)] {
                pull(ArtStroke.even(way, step: 3).map { CGPoint(x: $0.x + dx * CGFloat(breadth), y: $0.y + dy * CGFloat(breadth)) }, breadth: breadth * wide, tone: c.to(tone, 0.35), until: other.map { c.to($0, 0.45) }, seed: seed + 3, from: 0.3, end: 0.15, dry: 1)
            }
        }
    }
    /// What words stand on: calm sweeps of one light colour, one below the other, with rough ends.
    func label(_ way: [CGPoint], _ tone: Tone, _ other: Tone?, _ seed: Int) {
        let r = way.dropFirst().reduce(CGRect(origin: way[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }, w = Float(r.width), h = Float(r.height), n = max(2, min(12, Int((h / 8).rounded()))), each = h / Float(n)
        edge = Repeat.corners(r.insetBy(dx: min(9, r.width / 6), dy: 0)); core = min(5, r.height / 5)
        touches.append(.under(tone))
        for i in 0..<n { for j in 0..<2 {
            let c = { OilNoise.chance(seed &+ i * 7 &+ j, $0) }, base = tone.to(other ?? tone, Float(i) / Float(n) * 0.3), long = w * (0.62 + c(1) * 0.12), x = Float(r.minX) + (j == i % 2 ? long / 2 - 3 + c(2) * 5 : w - long / 2 + 3 - c(2) * 5)
            touches.append(.dab(OilDab(x: x, y: Float(r.minY) + each * (Float(i) + 0.5) + (c(3) - 0.5) * 1.5, turn: (j == i % 2 ? .pi : 0) + (c(4) - 0.5) * 0.02, long: long, wide: each * 1.9, tone: base.broken(c(5) * 2 - 1, c(6) - 0.5, 0, by: 0.3), other: base.broken(c(7) * 2 - 1, c(8) - 0.5, 0, by: 0.5), relief: 0.55, hairs: 0.8, tip: 0.05, wet: 0.2, cover: 1, seed: (seed &+ i * 7 &+ j) & 0xFFFF, isLoose: true)))
        } }
    }
    /// Many small things: each is a touch or two.
    func strew(_ pieces: [[(points: [CGPoint], closed: Bool)]], _ r: Repeat, _ tone: Tone, _ seed: Int) {
        let size = Float(r.size * Pad.wide)
        for (i, piece) in pieces.enumerated() {
            guard let first = piece.first, let p = first.points.first else { continue }
            let n = seed &+ i &* 97, c = OilNoise.chance(n, 1), mid = CGPoint(x: piece.flatMap(\.points).map(\.x).reduce(0, +) / CGFloat(piece.flatMap(\.points).count), y: piece.flatMap(\.points).map(\.y).reduce(0, +) / CGFloat(piece.flatMap(\.points).count))
            switch r.what {
            case .dot: spot(p, breadth: max(1.6, r.kind == .scatter ? size * (0.35 + c * 0.4) : 5), turn: c * 3, tone: tone, seed: n, relief: 1.3)
            case .star:
                spot(mid, breadth: max(1.3, size * (0.22 + c * 0.3)), turn: c * 3, tone: tone.lit, seed: n, relief: 1.6)
                if c > 0.6 { for t in [Float(0.1), 1.67] { spot(mid, breadth: max(0.7, size * 0.1), long: 9, turn: t, tone: tone, seed: n + 1) } }
            case .tree:
                let b = max(5, size)
                pull([CGPoint(x: mid.x, y: mid.y + CGFloat(b) * 0.55), CGPoint(x: mid.x, y: mid.y)], breadth: b * 0.14, tone: Tone(84, 56, 48), until: nil, seed: n)
                for j in 0..<14 { let a = OilNoise.chance(n, 30 + j) * 6.28, d = OilNoise.chance(n, 50 + j).squareRoot() * b * 0.36, y = sinf(a) * d; spot(CGPoint(x: mid.x + CGFloat(cosf(a) * d), y: mid.y + CGFloat(y - b * 0.15)), breadth: b * 0.22, long: 1.7, turn: a, tone: y < 0 && j > 4 ? tone.lit : j < 6 ? tone.shadow : tone, seed: n + j) }
            case .box:
                let q = first.points, x = q.map(\.x), y = q.map(\.y), w = Float(x.max()! - x.min()!), h = Float(y.max()! - y.min()!)
                for j in 0..<2 { spot(CGPoint(x: mid.x, y: mid.y + CGFloat((Float(j) - 0.5) * h * 0.45)), breadth: h * 0.62, long: max(1.05, w / (h * 0.62)), turn: 0.04 * c, tone: j == 0 ? tone.to(tone.lit, 0.4) : tone, seed: n + j) }
            case .shade, .rising, .falling, .level, .upright, .wave, .dash, .post:
                for l in piece { pull(l.points, breadth: r.kind == .hatch ? max(1.2, size * 0.5) : max(1.3, r.kind == .scatter ? size * 0.2 : 3.4), tone: tone.broken(c * 2 - 1, OilNoise.chance(n, 2) * 2 - 1, 0, by: 1), until: nil, seed: n, from: 0.4, end: 0.2, dry: 0.4) }
            }
        }
    }
}

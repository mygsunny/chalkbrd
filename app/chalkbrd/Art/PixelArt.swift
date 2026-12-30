import CoreText
import SwiftUI

/// Pixel art as in an adventure game of the 16-bit time. The page is one grid of 200 x 125 cells and every cell has one of the colours below: no smooth line, nothing
/// see-through. The AI gives a few points and says what a thing is made of; here it is turned into cells and gets what a pixel artist gives it by hand: a dark outline
/// that is lighter where the light falls, light from the upper left, a shadow side, dots between two colours, leaves, stones, bricks.
struct PixelArt: Art {
    /// A cell in points of the page; five units of the AI.
    static let cell: CGFloat = 3
    static let dusk = Shade(hex: 0x1D1B3F)

    var letters: ArtLetters { ArtLetters(font: PixelFont.name, color: Shade(hex: 0xFFF8E8).color, halo: Shade(hex: 0x17132A).color, titleSize: 30) }
    func words(_ s: ArtStroke) -> Color { (Hues.colour(s.tintIndex).light > 0.52 ? Hues.colour(1) : Hues.colour(6)).color }

    func margin(_ s: ArtStroke) -> CGFloat {
        guard s.manner == "glow" else { return Self.cell * 5 }
        return Self.cell * CGFloat(PixelSprite.reach(s) + 3)
    }
    /// A dark screen with a faint pattern of tiles, before the game begins.
    func ground(_ size: CGSize, _ c: inout GraphicsContext) {
        let n = Self.cell
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Self.dusk.color))
        var dots = Path()
        for y in stride(from: 4, to: Int(size.height / n), by: 8) { for x in stride(from: y % 16 == 4 ? 4 : 12, to: Int(size.width / n), by: 16) {
            for (dx, dy) in [(0, -1), (-1, 0), (1, 0), (0, 1)] { dots.addRect(CGRect(x: CGFloat(x + dx) * n, y: CGFloat(y + dy) * n, width: n, height: n)) }
        } }
        c.fill(dots, with: .color(Shade(hex: 0x272451).color))
    }
    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let one = PixelSprite.of(s)
        guard let image = one.picture(s.drawn) else { return }
        let n = Self.cell, at = PixelSprite.home(s), r = CGRect(x: CGFloat(at.x + one.left) * n, y: CGFloat(at.y + one.top) * n, width: CGFloat(one.w) * n, height: CGFloat(one.h) * n)
        // Cells smaller than a dot of the screen are mixed, or a small picture would drop every second one.
        c.draw(Image(decorative: image, scale: 1).interpolation(abs(c.transform.a) < 0.4 ? .medium : .none), in: r)
    }
    /// The window for text of such a game.
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let n = Self.cell, up = 21 - r.midY, y0 = ((r.midY - 15 + up) / n).rounded() * n - up
        func box(_ out: CGFloat, _ colour: Int) {
            let b = CGRect(x: r.minX - out * n, y: y0 - (out - 1) * n, width: (r.width / n).rounded(.up) * n + 2 * out * n, height: 30 + 2 * (out - 1) * n)
            // The corners are cut by one cell.
            c.fill(Path { $0.addRect(b.insetBy(dx: n, dy: 0)); $0.addRect(b.insetBy(dx: 0, dy: n)) }, with: .color(Shade(hex: colour).color))
        }
        box(3, 0x17132A); box(2, 0xD8DEE6); box(1, 0x23306B)
    }
    func hand(_ s: ArtStroke) -> CGPoint? {
        guard PixelSprite.isWide(s) else { return nil }
        let b = s.bounds, rows = max(1, (b.height / 18).rounded(.up)), t = min(1, s.drawn / 0.8) * rows, n = min(rows - 1, t.rounded(.down)), f = min(1, t - n)
        return CGPoint(x: b.minX + b.width * (Int(n) % 2 == 0 ? f : 1 - f), y: min(b.maxY, b.minY + (n + 0.5) * 18))
    }

    let guide = ArtGuide(role: "a master of pixel art, who draws the scenes of a beautiful old adventure game", craft: """
        Every page is a scene of such a game, made of little squares: ONE SQUARE IS 5 UNITS, so EVERY NUMBER IS A MULTIPLE OF 5, and what is thinner than 5 cannot be drawn. The app puts your shapes on the grid and gives them their dark outline, light from the upper left, shade, dots and texture. So never draw outlines, light, shading, grass blades, bark, bricks, single leaves or ripples yourself: say what a thing is made of with "m".
        - "m": "sprite" a figure or thing with outline and roundness, the usual one. "flat" a mark ON something, without outline: belly, muzzle, cheek, mouth, stripe. "eye" a whole eye with its light, one oval box each. "sky" bands of dots from "c" at the top to "d" at the bottom. "far" hills and mountains behind, "d" the haze at their feet. "cloud" also smoke, with a flat lower edge, "d" its shade. "ground" grass, sand, snow, earth with a level top: "c" the surface, "d" the soil below it, only where a bank or an edge is seen from its side; "" for a meadow or beach on which somebody stands. "water", "d" what the sky throws on it. "leaves" a crown, bush or wood as one big shape. "wood" trunks, boards. "rock" stones, cliffs, mountains near by, best in "stone", "silver", "brown" or "copper", "d" snow or moss on top. "brick" walls. "scales" roof tiles, dragons, fish. "fire" flames and lava, "c" outside, "d" the hot middle. "glow" a light: sun, moon, lamp, magic, "s" how far it shines, "d" its rays. "shadow" a flat oval on the ground under every figure, drawn before it.
        - "s": how thick an open line is: 5 a string or mouth, 15 to 25 an arm, leg or branch. 0 for all else. An arm or a leg is one open "sprite" line of 2 or 3 points.
        - BUILD THE SCENE LIKE A STAGE, in flat layers one behind the other: sky over the whole width down to the horizon at about y 360, sun or moon and 1 or 2 clouds, a "far" layer, a darker wood or a second hill, water or a middle ground, then the ground in front from about y 450 to 625, on it the big things, last the figures. Far layers are pale and near to the sky's colour, near ones dark and strong. Something large and near, such as a tree or a rock, is cut off by the left or right edge as a frame. A branch comes before its trunk, the crown after it.
        - FIGURES ARE SMALL HEROES: a head as big as the body and legs together, 180 to 300 high in all, short legs, thick arms, seen from the front. Animals sit or stand with the face to us. Big simple silhouettes with straight cuts and corners ("c") rather than soft ones; ears, hair and tail large. Two figures stand 250 apart or more. Each figure is one step in this order: tail, body, belly, legs, ears, head, muzzle, eyes, nose, mouth, cheeks.
        - A FACE: two "eye" ovals 20 wide and 30 high, 70 to 90 apart, below the middle of the head, "c" the iris, such as "brown", "blue" or "leaf", never darker; a nose 20 by 15 "ink" "flat"; right below it a mouth 20 to 30 wide of 3 to 5 points with "s" 5, open mouths are a "wine" box; two "pink" "flat" boxes 15 by 10 outside below the eyes. Face close up: the head 400 wide, eyes 60 by 90 on a "white" "flat" oval, more tufts and marks.
        - A fox sitting, 300 high, feet at 0,0: tail cs [40,-15,95,-10,140,-45,150,-100,125,-140,105,-100,90,-60,45,-55], its white tip c [150,-105,125,-140,105,-100,130,-85]; body cs [-40,-125,40,-125,60,-60,65,-15,50,0,-50,0,-65,-15,-60,-60]; chest flat [-30,-115,30,-115,30,-70,0,-35,-30,-70]; front legs lines [-20,-60,-20,-15] and [20,-60,20,-15] "s" 25 with "umber" paws; ears c [-90,-185,-85,-290,-20,-240] and the same to the right, inside them "umber" "flat"; head c [-55,-240,55,-240,90,-195,95,-165,50,-120,20,-105,-20,-105,-50,-120,-95,-165,-90,-195]; white muzzle flat c [-90,-165,-40,-170,-10,-155,10,-155,40,-170,90,-165,50,-125,20,-110,-20,-110,-50,-125]; eyes [-55,-195,-35,-165] and [35,-195,55,-165]; nose [-10,-155,10,-140]; mouth smiling [-15,-135,-10,-130,10,-130,15,-135]. Cats, dogs, bears and rabbits are built the same way with other ears, colours and muzzles.
        - A child standing, 255 high: hair behind cs 130 wide from -255 to -130; leg lines "s" 15 and "sprite" shoes; dress or shirt c, narrow at -135 and wide at -40; arm lines "s" 20 with "sprite" oval hands of 15; face oval [-50,-235,50,-135] "peach", "copper" or "brown"; hair in front c with a jagged edge over the forehead; eyes [-30,-190,-10,-160] and [10,-190,30,-160]. A bird or owl: body, two wings outside it, big eyes, a small "amber" beak.
        - LIGHT AND TIME are in the colours of the layers. Day: sky "azure" to "ice", clouds "white" with "mist". Sunset: "indigo" to "gold", hills "violet" with haze "coral", clouds "pink" with "lilac", water "navy" with "coral". Night: "ink" to "indigo", 40 stars of "ice" as scatter, a moon "cream" with rays "lilac", hills "midnight", grass "forest", water "midnight" with "lilac"; windows and lamps shine "gold". The figures keep their own colours.
        - What is carried to another page keeps its squares: "size" 100, or 50 or 200, and "by" in multiples of 5. A sky or a ground is always carried with "size" 100 and "by" [0,0], or it no longer reaches the edges.
        - MOVEMENT AND SOUND as in a game: 2 or 3 "white" "flat" lines behind what runs, small "cloud" puffs of dust, scatter stars for magic, drops, a "white" "flat" speech box only when asked for.
        - AN EXPLANATION is a scene too, not a diagram on nothing: cut the thing open on the page, the ground as "rock", the hot or hidden inside as "fire" or "flat", with bold arrows in "yellow" or "white" and names of 1 or 2 words on calm places. A thing for a guide stands large, 400 or more, before a quiet "sky" from "navy" to "blue".
        """, colors: Hues.all, colorRule: "They run from dark to light in families: ink slate stone silver mist white; midnight indigo violet lilac lavender; navy blue azure sky ice; teal aqua mint; pine forest leaf lime lemon; umber bark brown tan sand cream; rust orange amber gold yellow; wine crimson red coral; rose pink blush; copper peach fair. Pick for \"c\" one from the middle of its family, as the app takes the darker and lighter ones for shade and light. Neighbours on the page differ clearly in lightness: a figure is lighter or warmer than what is behind it.", manners: PixelSprite.manners, hasSecond: true, hasSize: true, strokes: 20, points: 14, steps: "6 to 9", without: ["hatch"])
}

/// The colours. There are no others.
nonisolated enum Hues {
    static let all: [(name: String, hex: Int)] = [
        ("ink", 0x17132A), ("slate", 0x3B3B58), ("stone", 0x6A6E8A), ("silver", 0xA2ABBF), ("mist", 0xD8DEE6), ("white", 0xFFF8E8),
        ("midnight", 0x23224F), ("indigo", 0x3D3A86), ("violet", 0x6B4FA8), ("lilac", 0xA083D0), ("lavender", 0xD5BCEB),
        ("navy", 0x23396F), ("blue", 0x2F67B8), ("azure", 0x4A9FE3), ("sky", 0x8AD0F2), ("ice", 0xCDF1F5),
        ("teal", 0x1E7378), ("aqua", 0x3FB8A6), ("mint", 0x9CE6BF),
        ("pine", 0x17393B), ("forest", 0x246844), ("leaf", 0x4E9E3E), ("lime", 0x98CC48), ("lemon", 0xDDEB74),
        ("umber", 0x38202F), ("bark", 0x653A33), ("brown", 0x9A5D3C), ("tan", 0xCB9258), ("sand", 0xEBCB8B), ("cream", 0xFCEDC4),
        ("rust", 0x98372A), ("orange", 0xE0662B), ("amber", 0xF59B35), ("gold", 0xFFCC47), ("yellow", 0xFFF08C),
        ("wine", 0x5E1C3B), ("crimson", 0xA5263F), ("red", 0xDE3B40), ("coral", 0xF7806A),
        ("rose", 0xC94C80), ("pink", 0xF48FAE), ("blush", 0xFFC9C2), ("copper", 0xC98563), ("peach", 0xF2B184), ("fair", 0xFFDDB5),
    ]
    /// From dark to light. The hue turns on the way: shadows are cooler, lights are warmer, as an artist picks them.
    private static let ramps: [[String]] = [
        ["ink", "slate", "stone", "silver", "mist", "white"], ["ink", "midnight", "indigo", "violet", "lilac", "lavender", "white"], ["midnight", "navy", "blue", "azure", "sky", "ice", "white"],
        ["pine", "teal", "aqua", "mint", "ice"], ["ink", "pine", "forest", "leaf", "lime", "lemon"], ["ink", "umber", "bark", "brown", "tan", "sand", "cream", "white"],
        ["umber", "rust", "orange", "amber", "gold", "yellow", "white"], ["umber", "wine", "crimson", "red", "coral", "blush"], ["wine", "rose", "pink", "blush", "white"], ["umber", "bark", "copper", "peach", "fair", "cream"],
    ]
    static func index(_ name: String) -> UInt8 { UInt8((all.firstIndex { $0.name == name } ?? 0) + 1) }
    static func colour(_ i: UInt8) -> Shade { Shade(hex: all[max(0, min(all.count - 1, Int(i) - 1))].hex) }
    private static let rows: [[UInt8]] = ramps.map { $0.map(index) }
    /// The ramp a colour belongs to, and its place there. White is stone in its shadow, not violet.
    private static let homes: [(row: [UInt8], at: Int)] = all.indices.map { i in let n = UInt8(i + 1), row = rows.first { $0.contains(n) }!; return (row, row.firstIndex(of: n)!) }
    /// So many steps lighter, or darker below zero.
    static func step(_ c: UInt8, _ by: Int) -> UInt8 { let h = homes[Int(c) - 1]; return h.at + by < 0 ? 1 : h.row[min(h.row.count - 1, h.at + by)] }
    /// The dark line around something, and where the light falls on it.
    static func edge(_ c: UInt8, lit: Bool) -> UInt8 { let h = homes[Int(c) - 1]; return h.row[max(0, min(h.at - 2, h.row[0] == 1 ? 2 : 1) + (lit && h.at > 2 ? 1 : 0))] }
    static func isGreen(_ c: UInt8) -> Bool { ["pine", "forest", "leaf", "lime", "lemon"].contains(all[Int(c) - 1].name) }

    static func isSkin(_ c: UInt8) -> Bool { ["copper", "peach", "fair"].contains(all[Int(c) - 1].name) }

    /// The nearest one to any colour.
    static func near(_ hex: Int) -> UInt8 {
        if let i = all.firstIndex(where: { $0.hex == hex }) { return UInt8(i + 1) }
        let l = lab(Shade(hex: hex))
        return UInt8(all.indices.min { far(labs[$0], l) < far(labs[$1], l) }! + 1)
    }
    private static let labs = all.map { lab(Shade(hex: $0.hex)) }
    private static func far(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { let d = a - b; return (d * d).sum() }
    /// Oklab: as far apart in it as for the eye.
    private static func lab(_ s: Shade) -> SIMD3<Double> {
        func f(_ v: Double) -> Double { let x = v / 255; return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        let (r, g, b) = (f(s.r), f(s.g), f(s.b))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b), m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b), n = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return SIMD3(0.2104542553 * l + 0.793617785 * m - 0.0040720468 * n, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * n, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * n)
    }
    /// From one colour to another in many small steps through the others, as the bands of an evening sky: the way with the smallest jumps, never through green or brown.
    static func way(_ a: UInt8, _ b: UInt8) -> [UInt8] {
        guard a != b else { return [a] }
        let airy: Set = ["midnight", "indigo", "violet", "lilac", "lavender", "navy", "blue", "azure", "sky", "ice", "rose", "pink", "blush", "coral", "red", "orange", "amber", "gold", "yellow", "white", "cream"]
        let open = all.indices.filter { airy.contains(all[$0].name) || $0 == Int(a) - 1 || $0 == Int(b) - 1 }
        var cost = [Double](repeating: .infinity, count: all.count), from = [Int](repeating: -1, count: all.count), left = Set(open)
        cost[Int(a) - 1] = 0
        while let i = left.min(by: { (cost[$0], $0) < (cost[$1], $1) }), i != Int(b) - 1 {
            left.remove(i)
            // A small toll for each step, so that two colours that are nearly the same do not both come.
            for j in left { let c = cost[i] + far(labs[i], labs[j]) + 0.006; if c < cost[j] { (cost[j], from[j]) = (c, i) } }
        }
        var out = [Int(b) - 1]
        while let i = out.last, from[i] >= 0 { out.append(from[i]) }
        return out.reversed().map { UInt8($0 + 1) }
    }
    /// As the bytes of a picture.
    static let bytes: [UInt32] = [0] + all.map { UInt32(($0.hex >> 16) & 255) | UInt32(($0.hex >> 8) & 255) << 8 | UInt32($0.hex & 255) << 16 | 0xFF00_0000 }
}

extension ArtStroke {
    fileprivate var tintIndex: UInt8 {
        if let p = item.paint { return Hues.near(p.tint) }
        // A chart comes in the colours of the pens.
        let names: [LessonColor: String] = [.red: "red", .orange: "orange", .yellow: "gold", .green: "leaf", .teal: "aqua", .blue: "azure", .purple: "lilac", .pink: "pink", .brown: "tan"]
        return Hues.index(item.color.flatMap { names[$0] } ?? (item.isQuiet ? "stone" : "mist"))
    }
    fileprivate var otherIndex: UInt8? { item.paint?.other.map(Hues.near) }
}

/// One stroke in cells, worked out once and then only laid down bit by bit.
final class PixelSprite {
    nonisolated static let manners = ["sprite", "flat", "eye", "sky", "far", "cloud", "ground", "water", "leaves", "wood", "rock", "brick", "scales", "fire", "glow", "shadow"]
    let w: Int, h: Int
    /// Where the first cell is, seen from the home of the stroke.
    let left: Int, top: Int
    /// The colour of every cell in the end, 0 for none, and the one it has before light and shade are put on.
    private(set) var ink: [UInt8], base: [UInt8]
    /// When it is laid, and when it has its last colour: from 0 to 255.
    private var at: [UInt8], then: [UInt8]
    private var whole: CGImage?

    // MARK: Known ones

    private struct Key: Hashable { var points: [Int32], shape: Int, tint: UInt8, other: UInt8, manner: String, size: Int, many: [Int], ends: [Int], isWritten: Bool }
    private static var known: [Key: PixelSprite] = [:], held = 0
    /// Cells kept at most, five bytes each and four more for the picture.
    private static let most = 5_000_000

    /// The cell a stroke hangs on. By the points the AI gave, not by its curve, so that all parts of a figure go to the next cell together when it is moved a little.
    static func home(_ s: ArtStroke) -> (x: Int, y: Int) {
        let p = s.corners, n = PixelArt.cell
        return (Int(((p.map(\.x).min() ?? 0) / n + 0.5001).rounded(.down)), Int(((p.map(\.y).min() ?? 0) / n + 0.5001).rounded(.down)))
    }
    static func of(_ s: ArtStroke) -> PixelSprite {
        let p = s.corners, n = PixelArt.cell, x0 = p.map(\.x).min() ?? 0, y0 = p.map(\.y).min() ?? 0
        let on = { (q: CGPoint) in CGPoint(x: (q.x - x0) / n, y: (q.y - y0) / n) }
        let shape = switch s.item.shape { case .text: 0; case .box(_, let round): round ? 2 : 1; case .line(_, let tip, let closed, let smooth): 4 + (tip ? 1 : 0) + (closed ? 2 : 0) + (smooth ? 8 : 0); case .many(let r): 32 + (r.smooth ? 1 : 0) }
        let many = s.many.map { [$0.kind.hashValue, $0.what.hashValue, $0.across, $0.down, Int($0.size * 2000), $0.fills ? 1 : 0] } ?? []
        let key = Key(points: (p.count > 40 ? [p[0], p[12], p[24], p[36]].map(on) : p.map(on)).flatMap { [Int32(($0.x * 16).rounded()), Int32(($0.y * 16).rounded())] }, shape: shape, tint: s.tintIndex, other: s.otherIndex ?? 0, manner: s.manner, size: Int(s.size), many: many, ends: s.isFilled ? ends(s) : [], isWritten: !s.item.text.isEmpty)
        if let old = known[key] { return old }
        let new = PixelSprite(s, s.way.map(on), on)
        if held + new.ink.count > most { (known, held) = ([:], 0) }
        (known[key], held) = (new, held + new.ink.count)
        return new
    }
    /// How far a light shines, in cells.
    static func reach(_ s: ArtStroke) -> Int { s.size > 0 ? min(40, max(2, Int(s.size / 5))) : min(20, max(4, Int(min(s.bounds.width, s.bounds.height) / PixelArt.cell * 0.6))) }
    /// Laid down in rows of blocks, not along an outline.
    static func isWide(_ s: ArtStroke) -> Bool { s.isFilled && s.many == nil && ["sky", "far", "cloud", "ground", "water", "leaves", "rock", "brick", "scales", "shadow"].contains(s.manner) }

    // MARK: The picture

    func picture(_ drawn: Double) -> CGImage? {
        guard drawn > 0 else { return nil }
        if drawn >= 1 { if whole == nil { whole = image(256) }; return whole }
        return image(Int(drawn * 256))
    }
    private func image(_ moment: Int) -> CGImage? {
        let n = w * h
        let data = Data(count: n * 4), colours = Hues.bytes
        var out = data
        out.withUnsafeMutableBytes { raw in
            let o = raw.bindMemory(to: UInt32.self)
            ink.withUnsafeBufferPointer { ink in base.withUnsafeBufferPointer { base in at.withUnsafeBufferPointer { at in then.withUnsafeBufferPointer { then in
                for i in 0..<n where ink[i] != 0 { if moment >= 256 || Int(then[i]) <= moment { o[i] = colours[Int(ink[i])] } else if Int(at[i]) <= moment { o[i] = colours[Int(base[i])] } }
            } } } }
        }
        guard let from = CGDataProvider(data: out as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: from, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
    /// The colour of a cell in the end, for tests.
    func cell(_ x: Int, _ y: Int) -> UInt8 { x >= 0 && y >= 0 && x < w && y < h ? ink[y * w + x] : 0 }

    // MARK: Making it

    private var isIn: [Bool], deep: [Float] = [], most: Float = 0
    /// The box of what is inside, in cells of this field.
    private var x0 = 0, x1 = 0, y0 = 0, y1 = 0
    private let c: UInt8, d: UInt8?
    /// The sides at which it touches the edge of the page: left, right, top, bottom.
    private let ends: [Int]
    private static func ends(_ s: ArtStroke) -> [Int] { let b = s.bounds; return [b.minX < 1, b.maxX > ArtStroke.wide - 1, b.minY < 1, b.maxY > ArtStroke.wide * Pad.height - 1].enumerated().filter(\.element).map(\.offset) }

    private init(_ s: ArtStroke, _ way: [CGPoint], _ on: (CGPoint) -> CGPoint) {
        let manner = s.manner, wide = s.isFilled || s.many != nil ? 0 : Self.thick(s) / 2 + 3
        let m = manner == "glow" ? Self.reach(s) + 2 : 4 + (s.isArrow ? 4 : 0) + wide + (s.many?.kind == .scatter ? Int(s.many!.size * 110) + 1 : 0)
        let l = Int((way.map(\.x).min() ?? 0).rounded(.down)) - m, t = Int((way.map(\.y).min() ?? 0).rounded(.down)) - m
        let r = Int((way.map(\.x).max() ?? 0).rounded(.up)) + m, b = Int((way.map(\.y).max() ?? 0).rounded(.up)) + m
        (left, top, w, h) = (l, t, max(1, r - l), max(1, b - t))
        (c, d, ends) = (s.tintIndex, s.otherIndex, s.isFilled ? Self.ends(s) : [])
        let n = w * h, none = [UInt8](repeating: 0, count: n)
        (ink, base, at, then, isIn) = (none, none, none, none, [Bool](repeating: false, count: n))
        let p = way.map { CGPoint(x: $0.x - CGFloat(l), y: $0.y - CGFloat(t)) }
        if let many = s.many { pieces(many, s, p, on); return }
        guard s.isFilled else { if s.isArrow { arrow(p) } else { line(p, s) }; return }
        if case .box(_, let round) = s.item.shape { box(p, round: round) } else { fill(p) }
        measure()
        if !s.item.text.isEmpty { window(p) } else {
            switch manner {
            case "flat": flat()
            case "eye": eye()
            case "sky": sky()
            case "far": far()
            case "cloud": cloud()
            case "ground": ground()
            case "water": water()
            case "leaves": leaves()
            case "wood": wood()
            case "rock": rock()
            case "brick": brick()
            case "scales": scales()
            case "fire": fire()
            case "glow": glow(Self.reach(s))
            case "shadow": shadow()
            default: sprite()
            }
        }
        if Self.isWide(s) { inRows() } else { asFigure(p, closed: true) }
    }
    private func each(_ body: (_ i: Int, _ x: Int, _ y: Int) -> Void) { for y in y0...max(y0, y1) { for x in x0...max(x0, x1) where isIn[y * w + x] { body(y * w + x, x, y) } } }
    private func put(_ x: Int, _ y: Int, _ colour: UInt8) { if x >= 0, y >= 0, x < w, y < h { ink[y * w + x] = colour } }
    /// Cells whose middle is inside.
    private func fill(_ p: [CGPoint]) {
        for y in 0..<h {
            let v = CGFloat(y) + 0.5
            var cuts: [CGFloat] = [], j = p.count - 1
            for i in p.indices { if (p[i].y > v) != (p[j].y > v) { cuts.append((p[j].x - p[i].x) * (v - p[i].y) / (p[j].y - p[i].y) + p[i].x) }; j = i }
            cuts.sort()
            for k in stride(from: 0, to: cuts.count - 1, by: 2) {
                let a = max(0, Int((cuts[k] - 0.5).rounded(.up))), b = min(w - 1, Int((cuts[k + 1] - 0.5).rounded(.up)) - 1)
                if a <= b { for x in a...b { isIn[y * w + x] = true } }
            }
        }
        // Something thinner than a cell is still seen.
        if !isIn.contains(true) { for q in ArtStroke.even(p, step: 0.5, closed: true) { let x = Int(q.x), y = Int(q.y); if x >= 0, y >= 0, x < w, y < h { isIn[y * w + x] = true } } }
    }
    /// A box of whole cells, however crooked its numbers are, so that two eyes are alike.
    private func box(_ p: [CGPoint], round: Bool) {
        let l = p.map(\.x).min()!, t = p.map(\.y).min()!, bw = max(1, Int((p.map(\.x).max()! - l).rounded())), bh = max(1, Int((p.map(\.y).max()! - t).rounded())), x = Int(l.rounded()), y = Int(t.rounded())
        for i in 0..<bh { for j in 0..<bw where x + j < w && y + i < h {
            let u = (Double(j) + 0.5) / Double(bw) * 2 - 1, v = (Double(i) + 0.5) / Double(bh) * 2 - 1
            if !round || u * u + v * v <= (min(bw, bh) < 6 ? 1.12 : 1) { isIn[(y + i) * w + x + j] = true }
        } }
    }
    /// How deep inside every cell is.
    private func measure() {
        (x0, x1, y0, y1) = (w, 0, h, 0)
        deep = [Float](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w where isIn[y * w + x] { deep[y * w + x] = 1e6; (x0, x1, y0, y1) = (min(x0, x), max(x1, x), min(y0, y), max(y1, y)) } }
        if x0 > x1 { (x0, x1, y0, y1) = (0, 0, 0, 0) }
        Self.spread(&deep, w, h)
        most = deep.max() ?? 0
    }
    /// Steps to the nearest zero.
    private static func spread(_ f: inout [Float], _ w: Int, _ h: Int) {
        guard w > 2, h > 2 else { for i in f.indices where f[i] > 1 { f[i] = 1 }; return }
        let a: Float = 1, b: Float = 1.4142
        f.withUnsafeMutableBufferPointer { f in
            for y in 0..<h { for x in 0..<w { let i = y * w + x; var v = f[i]; guard v > 0 else { continue }
                if x > 0 { v = min(v, f[i - 1] + a) }; if y > 0 { v = min(v, f[i - w] + a); if x > 0 { v = min(v, f[i - w - 1] + b) }; if x < w - 1 { v = min(v, f[i - w + 1] + b) } }
                f[i] = v } }
            for y in (0..<h).reversed() { for x in (0..<w).reversed() { let i = y * w + x; var v = f[i]; guard v > 0 else { continue }
                if x < w - 1 { v = min(v, f[i + 1] + a) }; if y < h - 1 { v = min(v, f[i + w] + a); if x > 0 { v = min(v, f[i + w - 1] + b) }; if x < w - 1 { v = min(v, f[i + w + 1] + b) } }
                f[i] = v } }
        }
    }

    // MARK: Chance and dots

    /// From 0 to 1, always the same.
    private static func chance(_ x: Int, _ y: Int, _ k: Int = 0) -> Double {
        var n = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ k &* 1_274_126_177)
        n = (n ^ (n >> 13)) &* 1_274_126_177; n ^= n >> 16
        return Double(n & 0xFFFF) / 65536
    }
    /// Soft hills of chance, so many cells wide.
    private static func soft(_ x: Double, _ y: Double, _ k: Int = 0) -> Double {
        let i = Int(x.rounded(.down)), j = Int(y.rounded(.down)), u = x - Double(i), v = y - Double(j), a = u * u * (3 - 2 * u), b = v * v * (3 - 2 * v)
        let top = chance(i, j, k) * (1 - a) + chance(i + 1, j, k) * a, low = chance(i, j + 1, k) * (1 - a) + chance(i + 1, j + 1, k) * a
        return top * (1 - b) + low * b
    }
    private static let bayer: [Double] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map { ($0 + 0.5) / 16 }
    /// Whether a cell has the second colour where there is so much of it: the even pattern of dots between two colours.
    private static func dot(_ x: Int, _ y: Int, _ part: Double) -> Bool { part > bayer[(y & 3) * 4 + (x & 3)] }

    // MARK: Light

    /// How the light from the upper left falls on every cell of a round form: from -1 to 1.
    private func light(_ x: Int, _ y: Int, _ hill: [Float], _ r: Int) -> Double {
        let i = y * w + x, k = Float(2 * r + 1) / 2
        let nx = Double((hill[max(i - 1, 0)] - hill[min(i + 1, hill.count - 1)]) * k), ny = Double((hill[max(i - w, 0)] - hill[min(i + w, hill.count - 1)]) * k)
        let u = Double(x - x0) / Double(max(1, x1 - x0)) * 2 - 1, v = Double(y - y0) / Double(max(1, y1 - y0)) * 2 - 1
        // The part that looks at us gets light too, so the steps lie as rings around the brightest place and not as stripes.
        return -(nx * 0.55 + ny * 0.75) * 0.95 + (max(0, 1 - nx * nx - ny * ny)).squareRoot() * 0.6 - 0.42 - (u * 0.4 + v * 0.6) * 0.18
    }
    private func hill(_ r: Int) -> [Float] {
        var f = isIn.map { $0 ? Float(1) : 0 }
        for _ in 0..<2 { f = blur(f, r, across: true); f = blur(f, r, across: false) }
        return f
    }
    private func blur(_ f: [Float], _ r: Int, across: Bool) -> [Float] {
        var out = f
        let (n, lines, step, next) = across ? (w, h, 1, w) : (h, w, w, 1), part = 1 / Float(2 * r + 1)
        for l in 0..<lines {
            var sum: Float = 0
            for i in 0..<min(n, r) { sum += f[l * next + i * step] }
            for i in 0..<n {
                if i + r < n { sum += f[l * next + (i + r) * step] }
                if i - r - 1 >= 0 { sum -= f[l * next + (i - r - 1) * step] }
                out[l * next + i * step] = sum * part
            }
        }
        return out
    }
    /// Steps of light for every cell, without single stray ones.
    private func clean(_ level: inout [Int8]) {
        let old = level
        each { i, x, y in
            guard x > 0, y > 0, x < w - 1, y < h - 1 else { return }
            let near = [i - 1, i + 1, i - w, i + w].filter { isIn[$0] }.map { old[$0] }
            if near.count > 2, !near.contains(old[i]) { level[i] = near.first { v in near.count { $0 == v } > 1 } ?? near[0] }
        }
    }
    private func levels() -> [Int8] {
        let r = max(1, min(14, Int(most * 0.75))), hill = hill(r), big = most > 7
        var out = [Int8](repeating: 0, count: w * h)
        each { i, x, y in
            var v = light(x, y, hill, r)
            // Between two steps on a large form lies a thin row of dots.
            if big { v += (x + y) & 1 == 0 ? 0.045 : -0.045 }
            out[i] = v > 0.7 && most > 4 ? 2 : v > 0.43 ? 1 : v < -0.85 && most > 6 ? -2 : v < -0.26 ? -1 : 0
        }
        clean(&out)
        return out
    }
    /// Is it at the edge, and is the light on it?
    private func rim(_ x: Int, _ y: Int) -> (isEdge: Bool, lit: Bool) {
        let i = y * w + x, l = x > 0 && isIn[i - 1], r = x < w - 1 && isIn[i + 1], u = y > 0 && isIn[i - w], b = y < h - 1 && isIn[i + w]
        // Where the page ends the thing goes on.
        let goesOn = !l && x == x0 && ends.contains(0) || !r && x == x1 && ends.contains(1) || !u && y == y0 && ends.contains(2) || !b && y == y1 && ends.contains(3)
        return (!(l && r && u && b) && !goesOn, r && b && !(l && u))
    }
    /// The dark line around it: on its own cells, or around a small thing, which would have none left.
    private func outline(_ colour: UInt8) {
        guard most < 3.5 else { return each { i, x, y in let e = rim(x, y); if e.isEdge { ink[i] = Hues.edge(colour, lit: e.lit) } } }
        for y in 1..<max(2, h - 1) { for x in 1..<max(2, w - 1) where !isIn[y * w + x] {
            let i = y * w + x, r = isIn[i + 1], b = isIn[i + w], l = isIn[i - 1], u = isIn[i - w]
            if r || b || l || u { ink[i] = Hues.edge(colour, lit: (r || b) && !l && !u) }
        } }
    }

    // MARK: What things are made of

    /// A figure or a thing: outline, light, shadow.
    private func sprite() {
        let level = levels()
        // Skin is never as dark as a beard, except by its colour.
        let least = Hues.isSkin(c) ? -1 : -2
        each { i, _, _ in base[i] = c; ink[i] = Hues.step(c, max(least, Int(level[i]))) }
        if let d { each { i, x, y in let v = (Double(y - y0) / Double(max(1, y1 - y0)) - 0.5) * 4; if Self.dot(x, y, v) { ink[i] = Hues.step(d, Int(level[i])) } } }
        outline(c)
    }
    /// A mark on something, or what lies flat: one colour, a little darker below when it is large; or running to the second one.
    private func flat() {
        each { i, x, y in ink[i] = c; if let d, Self.dot(x, y, (Double(y - y0) + 0.5) / Double(y1 - y0 + 1) * 1.5 - 0.25) { ink[i] = d } }
        guard d == nil, most > 3.5, most < 24 else { return }
        let level = levels()
        each { i, _, _ in if level[i] < 0 { ink[i] = Hues.step(c, -1) } }
    }
    private func eye() {
        let ew = x1 - x0 + 1, eh = y1 - y0 + 1, isDark = Hues.colour(c).light < 0.12
        each { i, x, y in
            let u = x - x0, v = y - y0, corner = (u == 0 || u == ew - 1) && (v == 0 || v == eh - 1) && ew > 3 && eh > 3
            if corner { isIn[i] = false; return }
            ink[i] = 1
            let side = ew > 2 ? 1 : 0
            if !isDark, eh > 2, u >= side, u < ew - side, v < eh - (eh > 4 ? 1 : 0), Double(v) >= Double(eh) * 0.5 { ink[i] = Hues.step(c, ew > 4 && v == eh - 2 ? 1 : 0) }
        }
        guard ew < 10 || eh < 10 else {
            // Close up there is room for a pupil, an iris and two lights.
            return each { i, x, y in
                let u = (Double(x - x0) + 0.5) / Double(ew) * 2 - 1, v = (Double(y - y0) + 0.5) / Double(eh) * 2 - 1, on = { (a: Double, b: Double, r: Double) in (u - a) * (u - a) + (v - b) * (v - b) < r * r }
                ink[i] = on(-0.3, -0.36, 0.27) || on(0.34, 0.4, 0.13) ? 6 : !on(0, 0, 0.8) || on(0, -0.02, 0.42) ? 1 : Hues.step(c, v < -0.3 ? -1 : v > 0.42 ? 1 : 0)
            }
        }
        // The light in it makes it live.
        let g = max(1, min(ew, eh) / 3), gx = x0 + (ew > 3 ? 1 : 0), gy = y0 + (eh > 3 ? 1 : 0)
        if ew > 1, eh > 1 { for y in 0..<max(g, eh / 4) { for x in 0..<g { put(gx + x, gy + y, 6) } } }
        if ew > 4, eh > 5 { put(x1 - 1 - (ew > 7 ? 1 : 0), y1 - 1 - eh / 6, Hues.index("mist")) }
    }
    private func bands(_ colours: [UInt8], _ part: Double, _ x: Int, _ y: Int) -> UInt8 {
        let p = min(0.9999, max(0, part)) * Double(colours.count - 1), i = Int(p)
        return Self.dot(x, y, (p - Double(i) - 0.2) / 0.6) ? colours[min(colours.count - 1, i + 1)] : colours[i]
    }
    private func sky() {
        let way = Hues.way(c, d ?? Hues.step(c, 1))
        each { i, x, y in ink[i] = bands(way, (Double(y - y0) + 0.5) / Double(y1 - y0 + 1), x, y) }
    }
    /// The first cell from above in every column, or -1.
    private func tops() -> [Int] { (0..<w).map { x in (y0...y1).first { isIn[$0 * w + x] } ?? -1 } }
    /// Hills and mountains in the distance: no outline, their sides away from the light darker, and haze at their feet.
    private func far() {
        let tops = tops(), high = Double(max(1, y1 - y0))
        func fall(_ x: Int) -> Int { let a = max(x0, min(x1, x - 3)), b = max(x0, min(x1, x + 3)); return tops[a] < 0 || tops[b] < 0 ? 0 : tops[b] - tops[a] }
        each { i, x, y in
            let down = y - tops[x], shift = Int(Double(down) * 0.3) + Int(Self.soft(Double(x) / 5, Double(y) / 4) * 5) - 2, f = fall(x - shift)
            var v = f > 2 ? -1 : 0
            if f == 2, (x + y) & 1 == 0 { v = -1 }
            if down < (fall(x) < 0 ? 2 : 1), fall(x) <= 2 { v = 1 }
            ink[i] = Hues.step(c, v)
            if let d { let t = (Double(y - y0) / high - 0.35) * 1.3; if Self.dot(x, y, t) { ink[i] = d } }
        }
    }
    /// Puffs that stand up over the edge of what was asked for, white where the light is and flat and shaded below: a cloud or smoke.
    private func cloud() {
        let tops = tops(), old = isIn, floor = y1
        var puffs: [(x: Double, y: Double, r: Double)] = [], x = Double(x0)
        while x <= Double(x1) {
            let i = min(x1, Int(x)), thick = Double((0..<h).count { old[$0 * w + i] }), r = max(1.8, min(12, thick * (0.4 + Self.chance(i, y1 - y0, 91) * 0.34)))
            if tops[i] >= 0, thick > 1 { puffs.append((x, Double(tops[i]) + r * 0.6, r)) }
            x += max(1.5, r * 1.15)
        }
        let level = levels()
        each { i, _, _ in ink[i] = level[i] < 0 ? d ?? Hues.step(c, -1) : c }
        for p in puffs { for y in max(0, Int(p.y - p.r) - 1)...min(floor, max(0, Int(p.y + p.r) + 1)) { for x in max(0, Int(p.x - p.r) - 1)...min(w - 1, Int(p.x + p.r) + 1) {
            let dx = (Double(x) + 0.5 - p.x) / p.r, dy = (Double(y) + 0.5 - p.y) / p.r
            guard dx * dx + dy * dy < 1.02 else { continue }
            let v = -(dx * 0.5 + dy * 0.85) + ((x + y) & 1 == 0 ? 0.05 : -0.05), i = y * w + x
            if v > 0.32 { ink[i] = Hues.step(c, 1) } else if v > -0.45 || !old[i] { ink[i] = c }
            isIn[i] = true
        } } }
        // Its underside: a flat band of shade that runs out in dots.
        for x in 0..<w { if let low = (0..<h).last(where: { isIn[$0 * w + x] }) {
            let thick = (0..<h).count { isIn[$0 * w + x] }, band = max(1, Int(Double(thick) * 0.24 + Self.soft(Double(x) / 4, 1, 92) * 2))
            for y in max(0, low - band)...low where isIn[y * w + x] && thick > 3 && (y > low - band || x & 1 == 0) { ink[y * w + x] = d ?? Hues.step(c, -1) }
        } }
        grow()
    }
    /// It is as large as what was laid.
    private func grow() {
        for i in isIn.indices { isIn[i] = ink[i] != 0 }
        (x0, x1, y0, y1) = (max(0, x0 - 4), min(w - 1, x1 + 4), max(0, y0 - 4), min(h - 1, y1 + 4))
    }
    /// Round tufts of leaves that lie over each other like tiles, each lit from above: the crown of a tree, a bush, a wood.
    private func leaves() {
        let least = Double(min(x1 - x0, y1 - y0) + 1), gap = max(4, min(11, least * 0.24)), r = gap * 0.88, k = x1 - x0
        var tufts: [(x: Double, y: Double, r: Double)] = []
        for row in 0...Int(Double(y1 - y0) / (gap * 0.8)) + 1 { for col in 0...Int(Double(x1 - x0) / gap) + 1 {
            let x = Double(x0) + (Double(col) + (row % 2 == 0 ? 0.25 : 0.75) + (Self.chance(col, row, k) - 0.5) * 0.6) * gap, y = Double(y0) + (Double(row) + 0.4 + (Self.chance(col, row, k + 1) - 0.5) * 0.6) * gap * 0.8
            guard Int(x) < w, Int(y) < h, isIn[Int(y) * w + Int(x)], Double(deep[Int(y) * w + Int(x)]) > r * 0.45 || most < 4 else { continue }
            tufts.append((x, y, r * (0.85 + Self.chance(col, row, k + 2) * 0.35)))
        } }
        // What is inside and under no tuft is the dark between them.
        each { i, _, _ in base[i] = Hues.step(c, -1); if deep[i] > 2 { ink[i] = Hues.step(c, -2) } }
        let cx = Double(x0 + x1) / 2, cy = Double(y0 + y1) / 2, rx = Double(x1 - x0 + 1) / 2, ry = Double(y1 - y0 + 1) / 2
        for (n, t) in tufts.enumerated() {
            let whole = -((t.x - cx) / rx * 0.45 + (t.y - cy) / ry * 0.75) * 0.5
            for y in max(0, Int(t.y - t.r) - 1)...min(h - 1, max(0, Int(t.y + t.r) + 1)) { for x in max(0, Int(t.x - t.r) - 1)...min(w - 1, Int(t.x + t.r) + 1) {
                let dx = (Double(x) + 0.5 - t.x) / t.r, dy = (Double(y) + 0.5 - t.y) / t.r, i = y * w + x
                guard (dx * dx + dy * dy).squareRoot() < 0.8 + Self.chance(Int((atan2(dy, dx) + 4) * 2.4), n, 5) * 0.34 else { continue }
                let v = -(dx * 0.5 + dy * 0.85) * 1.05 + whole + (Self.chance((x + y / 2 % 2) / 2, y / 2, n) - 0.5) * 0.5
                ink[i] = Hues.step(c, v > 1.02 ? 2 : v > 0.42 ? 1 : v > -0.3 ? 0 : v > -0.85 ? -1 : -2)
                if base[i] == 0 { base[i] = c }
            } }
        }
        grow()
        let own = isIn
        each { i, x, y in if x == w - 1 || !own[i + 1] || y == h - 1 || !own[i + w] { ink[i] = Hues.step(c, -2) } }
    }
    /// Grass with blades and flowers, or sand, snow and earth with ripples.
    private func ground() {
        let tops = tops(), isGrass = Hues.isGreen(c), high = Double(y1 - y0 + 1), light = Hues.step(c, 1), dark = Hues.step(c, -1), hasSoil = d != nil && high > 8
        each { i, x, y in
            let down = y - tops[x], t = Double(y - y0) / high
            base[i] = c
            var v = Self.soft(Double(x) / 11, Double(y) / 3.5, 3) * 0.9 + t * 0.35
            v += ((x + y) & 1 == 0 ? 0.05 : -0.05)
            ink[i] = v > 0.93 && high > 6 ? dark : v < 0.3 ? light : c
            if down < 1 + Int(Self.chance(x / 2, 7) * 2.6) { ink[i] = light }
            if hasSoil, let d {
                let turf = max(4, high > 22 ? Int(high * 0.42) : 0) + Int(Self.soft(Double(x) / 3, 1, 8) * 5) + (isGrass ? Int(Self.chance(x, 3) * 2) : 0)
                if down == turf { ink[i] = Hues.step(c, -2) } else if down == turf - 1 { ink[i] = dark } else if down > turf {
                    let clod = Self.soft(Double(x) / 4, Double(y) / 2.6, 9)
                    ink[i] = down == turf + 1 ? Hues.step(d, -1) : clod > 0.74 ? Hues.step(d, 1) : clod < 0.22 ? Hues.step(d, -1) : d
                }
            }
        }
        guard most > 2 else { return }
        if isGrass {
            // Blades stand up over the edge.
            for x in x0...x1 where tops[x] > 0 { let n = Int(Self.chance(x, 1) * Self.chance(x, 2) * 5.5); if n > 0 { for j in 1...n { put(x, tops[x] - j, j == n && n > 1 ? Hues.step(c, 2) : light) } } }
        }
        // Tufts and flowers, or stones and ripples, the larger the nearer.
        for gy in 0...(y1 - y0) / 5 { for gx in 0...(x1 - x0) / 9 where Self.chance(gx, gy, 11) < 0.55 {
            let x = x0 + gx * 9 + Int(Self.chance(gx, gy, 12) * 8), y = y0 + gy * 5 + 2 + Int(Self.chance(gx, gy, 13) * 4)
            guard y < h - 1, x > 1, x < w - 3, y > 3, isIn[y * w + x], deep[y * w + x] > 3, !(hasSoil && y - tops[x] > (high > 22 ? Int(high * 0.42) - 4 : 3)) else { continue }
            let kind = Self.chance(gx, gy, 14)
            if isGrass {
                if kind > 0.86 { let f = [UInt8](arrayLiteral: 6, Hues.index("gold"), Hues.index("pink"))[Int(Self.chance(gx, gy, 15) * 3)]; for (a, b) in [(-1, 0), (1, 0), (0, -1), (0, 1)] { put(x + a, y + b, f) }; put(x, y, f == 6 ? Hues.index("gold") : 6); put(x, y + 2, dark) }
                else { let n = 1 + Int(Double(y - y0) / high * 1.8); for j in 0...n { put(x, y - j, light); put(x + 2, y - j + 1, light) }; put(x - 1, y - n + 1, light); put(x + 1, y + 1, dark); put(x, y + 1, dark); put(x + 2, y + 2, dark) }
            } else if kind > 0.8 { put(x, y, light); put(x + 1, y, c); put(x, y + 1, dark); put(x + 1, y + 1, dark) } else { let n = 3 + Int(kind * 8); for j in 0..<n where x + j < w && isIn[y * w + x + j] { put(x + j, y, dark); if j > 0 { put(x + j, y - 1, light) } } }
        } }
    }
    /// Flat bands with glints on them, close together far away and long near by. The second colour is what the sky throws on it.
    private func water() {
        let high = Double(y1 - y0 + 1), way = d.map { Hues.way($0, c) } ?? [Hues.step(c, 1), c]
        each { i, x, y in
            let t = Double(y - y0) / high
            ink[i] = t < 0.4 ? bands(way, t / 0.4, x, y) : t > 0.6 && Self.dot(x, y, (t - 0.6) * 1.6) ? Hues.step(c, -1) : c
        }
        var y = y0 + 1, n = 0
        while y < y1 {
            let t = Double(y - y0) / high, long = 3 + t * 9
            var x = x0 - Int(Self.chance(n, 1, 21) * 12)
            while x <= x1 {
                let l = 2 + Int(Self.chance(x, y, 22) * long), kind = Self.chance(x, y, 23), below = min(h - 1, y + 1)
                for j in 0..<l where x + j >= 0 && x + j < w && isIn[y * w + x + j] {
                    if kind < 0.62 { ink[y * w + x + j] = Hues.step(kind < 0.2 && t < 0.6 ? d ?? c : c, kind < 0.2 ? 2 : 1); if l > 4, j > 0, j < l - 2, isIn[below * w + x + j] { ink[below * w + x + j] = Hues.step(c, t > 0.5 ? -1 : 0) } } else { ink[y * w + x + j] = Hues.step(c, -1) }
                }
                x += l + 4 + Int(Self.chance(x, y, 24) * (13 + t * 26))
            }
            n += 1; y += 2 + Int(t * 3.4)
        }
        // The bank throws a shadow, and foam lies along the near one.
        each { i, x, y in if y > 0, !isIn[i - w], x1 - x0 < 160 { ink[i] = Hues.step(c, -2) } else if y < h - 1, !isIn[i + w], y1 - y0 > 4, x1 - x0 < 190 { ink[i] = Hues.step(c, 1) } }
    }
    /// Bark and boards: streaks along the longer way, round across it.
    private func wood() {
        let isUp = y1 - y0 >= x1 - x0
        var run: [(Int, Int)] = Array(repeating: (Int.max, 0), count: isUp ? h : w)
        each { _, x, y in let (a, b) = isUp ? (y, x) : (x, y); run[a] = (min(run[a].0, b), max(run[a].1, b)) }
        each { i, x, y in
            let (a, b) = isUp ? (y, x) : (x, y), (l, r) = run[a], t = Double(b - l) / Double(max(1, r - l))
            var v = t < 0.1 ? 0 : t < 0.36 ? 1 : t > 0.86 ? -2 : t > 0.64 ? -1 : 0
            let sway = b + Int(Self.soft(Double(a) / 9, Double(b) / 6, 31) * 5), streak = Self.chance(sway, a / 7 + Int(Self.chance(sway, 5) * 9), 32)
            if streak < 0.2 { v -= 1 } else if streak > 0.9 { v += 1 }
            base[i] = c; ink[i] = Hues.step(c, max(-2, min(1, v)))
        }
        // A knot, where there is room for one.
        if min(x1 - x0, y1 - y0) > 9, max(x1 - x0, y1 - y0) > 24 {
            let x = (x0 + x1) / 2 + 1, y = y0 + (y1 - y0) * 2 / 5
            for (dy, row) in ["..##..", ".#++#.", "#+oo+#", "#+oo+#", ".#++#.", "..##.."].enumerated() { for (dx, p) in row.enumerated() where p != "." && isIn[min(h - 1, y + dy) * w + min(w - 1, x + dx)] { put(x + dx, y + dy, Hues.step(c, p == "#" ? -1 : p == "+" ? 0 : -2)) } }
        }
        outline(c)
    }
    /// Broken faces, each turned another way to the light, with cracks between them.
    private func rock() {
        let least = Double(min(x1 - x0, y1 - y0) + 1), gap = max(4, min(15, least * 0.24)), cols = Int(Double(w) / gap) + 2, rows = Int(Double(h) / (gap * 1.3)) + 2
        func seed(_ a: Int, _ b: Int) -> (x: Double, y: Double) { ((Double(a) + Self.chance(a, b, 41)) * gap, (Double(b) + Self.chance(a, b, 42)) * gap * 1.3) }
        let r = max(1, min(9, Int(most * 0.6))), hill = hill(r)
        // A dark rock would be all black in its shadow.
        let lift = Hues.colour(c).light < 0.32 ? 1 : 0
        var stone = [Int32](repeating: -1, count: w * h), level = [Int8](repeating: 0, count: w * h)
        each { i, x, y in
            // The faces lean a little.
            let px = Double(x) + Double(y - y0) * 0.25, py = Double(y), a = Int(px / gap), b = Int(py / (gap * 1.3))
            var best = Double.infinity, own = (0, 0)
            for q in max(0, b - 1)...b + 1 { for p in max(0, a - 1)...a + 1 { let s = seed(p, q), f = abs(s.x - px) * 1.15 + abs(s.y - py) * 0.8; if f < best { (best, own) = (f, (p, q)) } } }
            stone[i] = Int32(own.1 * (cols + rows + 40) + own.0)
            let s = seed(own.0, own.1), turn = Self.chance(own.0, own.1, 43) * 1.1 - 0.55
            var v = light(x, y, hill, r) * (least > 40 ? 0.45 : 0.75) + turn + ((s.y - py) * 0.5 + (s.x - px) * 0.35) / gap * 0.7
            v += (x + y) & 1 == 0 ? 0.05 : -0.05
            level[i] = Int8((v > 0.55 ? 1 : v > -0.2 ? 0 : v > -0.95 ? -1 : -2) + lift)
        }
        clean(&level)
        each { i, x, y in
            base[i] = c
            var v = Int(level[i])
            if x < w - 1, y < h - 1, isIn[i + 1], isIn[i + w], stone[i + 1] != stone[i] || stone[i + w] != stone[i] { v = max(-2, v - 1) } else if x > 0, y > 0, isIn[i - 1], isIn[i - w], stone[i - w] != stone[i], v > -2 { v += 1 }
            ink[i] = Hues.step(c, v)
            // Snow or moss on its head.
            if let d, Double(y - y0) < Double(y1 - y0) * 0.3 + Self.soft(Double(x) / 3, 2, 44) * 9 - 4 { ink[i] = Hues.step(d, v < 0 ? -1 : 0) }
        }
        outline(c)
    }
    private func brick() {
        let joint = d ?? Hues.step(c, -2)
        each { i, x, y in
            let row = (y - y0) / 4, inRow = (y - y0) % 4, u = x - x0 + (row % 2 == 0 ? 0 : 4), col = u / 8, inCol = u % 8, luck = Self.chance(col, row, 51)
            base[i] = c
            var v = luck < 0.16 ? -1 : luck > 0.88 ? 1 : 0
            if inRow == 0, inCol < 6 { v += 1 } else if inCol == 6 { v -= 1 }
            ink[i] = inRow == 3 || inCol == 7 ? joint : Hues.step(c, v)
        }
        outline(c)
    }
    /// Round tiles in rows, for roofs and for the skin of dragons and fish.
    private func scales() {
        let level = levels(), one = ["#lbbbbs#", "#lbbbss#", "b#bbss#b", "bb####bb"].map(Array.init)
        each { i, x, y in
            let row = (y - y0) / 4, p = one[(y - y0) % 4][(x - x0 + (row % 2 == 0 ? 0 : 4)) % 8]
            base[i] = c
            ink[i] = Hues.step(c, max(-3, (p == "#" ? -2 : p == "l" ? 1 : p == "s" ? -1 : 0) + Int(level[i]).signum()))
        }
        outline(c)
    }
    /// Hot in its middle and low down, cooler outside.
    private func fire() {
        let way = Hues.way(c, d ?? Hues.index("yellow")), high = Double(max(1, y1 - y0)), old = deep
        each { i, x, y in
            let t = Double(old[i] - 1) / Double(max(2, most - 1)), low = Double(y - y0) / high, v = t * 0.95 + low * 0.2 - 0.12 + (Self.soft(Double(x) / 2.5, Double(y) / 3.5, 61) - 0.5) * 0.4
            base[i] = c
            ink[i] = bands(way, v, x, y)
            if old[i] < 1.5, low < 0.6, Self.chance(x, y, 62) < 0.22 { ink[i] = 0 }
        }
    }
    /// A light with rings of dots around it, thinner and thinner: the only way to shine without being see-through.
    private func glow(_ reach: Int) {
        var out = isIn.map { $0 ? Float(0) : 1e6 }
        Self.spread(&out, w, h)
        let ring = d ?? c, outer = Hues.colour(ring).light > 0.45 ? Hues.step(ring, -1) : ring
        for y in 0..<h { for x in 0..<w where !isIn[y * w + x] { let f = Double(out[y * w + x]) / Double(reach); if f <= 1, Self.dot(x, y, f < 0.28 ? 0.5 : f < 0.62 ? 0.25 : 0.125) { ink[y * w + x] = f < 0.28 ? ring : outer } } }
        let r = max(1, min(8, Int(most * 0.6))), hill = hill(r)
        each { i, x, y in let v = light(x, y, hill, r) + ((x + y) & 1 == 0 ? 0.04 : -0.04); ink[i] = most > 3 && v < -0.5 ? Hues.step(c, -1) : v > 0.5 || most < 3 ? Hues.step(c, 1) : c }
        (x0, x1, y0, y1) = (0, w - 1, 0, h - 1)
    }
    /// Every second cell: what is below is still seen.
    private func shadow() { each { i, x, y in if (x + y) & 1 == 0 || deep[i] > 3 && y & 1 == 0 && x & 1 == 1 { ink[i] = c } } }
    /// The window for words.
    private func window(_ p: [CGPoint]) {
        each { i, x, y in
            let e = min(min(x - x0, x1 - x), min(y - y0, y1 - y)), corner = min(x - x0, x1 - x) + min(y - y0, y1 - y)
            base[i] = c
            ink[i] = corner == 0 ? 0 : e == 0 || corner == 2 && e == 1 ? 1 : e == 1 ? Hues.colour(c).light > 0.8 ? Hues.index("stone") : 6 : e == 2 && (y == y0 + 2 || x == x0 + 2) ? Hues.step(c, 1) : e == 2 ? Hues.step(c, -1) : c
        }
    }

    // MARK: Lines

    private static func thick(_ s: ArtStroke) -> Int { s.size > 0 ? min(40, max(1, Int((s.size / 5).rounded()))) : ["", "flat"].contains(s.manner) ? 1 : 3 }
    /// Along the line: how far away every cell is and where on the line it is nearest.
    private func along(_ p: [CGPoint], _ reach: Double) -> (far: [Float], part: [Float]) {
        var far = [Float](repeating: 1e6, count: w * h), part = [Float](repeating: 0, count: w * h)
        let q = ArtStroke.even(p, step: 0.6) + p.suffix(1), k = Int(reach.rounded(.up)) + 1
        for (n, o) in q.enumerated() {
            for y in max(0, Int(o.y) - k)...max(0, min(h - 1, Int(o.y) + k)) { for x in max(0, Int(o.x) - k)...max(0, min(w - 1, Int(o.x) + k)) {
                let f = Float(hypot(Double(x) + 0.5 - o.x, Double(y) + 0.5 - o.y)), i = y * w + x
                if f < far[i] - 0.001 { far[i] = f; part[i] = Float(n) / Float(max(1, q.count - 1)) }
            } }
        }
        return (far, part)
    }
    private func line(_ p: [CGPoint], _ s: ArtStroke) {
        let n = Self.thick(s)
        if n == 1 { return thin(p, isLit: s.manner == "glow" || s.manner == "fire") }
        // An uneven width has its middle in a cell, an even one between two.
        let half = Double(n) / 2, shift = n % 2 == 0 ? 0 : 0.5, q = p.map { CGPoint(x: $0.x + shift, y: $0.y + shift) }, field = along(q, half + 1)
        for i in isIn.indices { isIn[i] = Double(field.far[i]) < half + 0.02 }
        measure()
        switch s.manner { case "flat", "": flat(); case "wood": sprite(); each { i, x, y in if Self.chance(x / 2, y / 3, 33) < 0.22 { ink[i] = Hues.step(ink[i], -1) } }; case "fire": fire(); case "water": water(); case "rock": rock(); case "leaves": leaves(); case "glow": flat(); each { i, _, _ in if deep[i] >= most - 0.5 { ink[i] = Hues.step(c, 1) } }; case "shadow": shadow(); default: sprite() }
        let far = along(q, half + 4)
        for i in ink.indices where ink[i] != 0 { if base[i] == 0 { base[i] = ink[i] }; let t = Double(far.part[i]); at[i] = UInt8(t * 200); then[i] = UInt8(min(250, t * 200 + 50)) }
    }
    /// One cell wide, without corners that make it look thick.
    private func thin(_ p: [CGPoint], isLit: Bool) {
        var cells: [(x: Int, y: Int)] = []
        for q in ArtStroke.even(p, step: 0.25) + p.suffix(1) { let c = (x: Int(q.x.rounded(.down)), y: Int(q.y.rounded(.down))); if let l = cells.last, l == c { continue }; cells.append(c) }
        var out: [(x: Int, y: Int)] = []
        for (i, c) in cells.enumerated() {
            if let a = out.last, i + 1 < cells.count, abs(a.x - cells[i + 1].x) == 1, abs(a.y - cells[i + 1].y) == 1 { continue }
            out.append(c)
        }
        for (i, q) in out.enumerated() where q.x >= 0 && q.y >= 0 && q.x < w && q.y < h { let j = q.y * w + q.x; ink[j] = isLit ? Hues.step(c, 1) : c; base[j] = c; at[j] = UInt8(i * 245 / max(1, out.count)); then[j] = at[j] }
    }
    /// A thick one with a dark edge, as a game shows the way.
    private func arrow(_ way: [CGPoint]) {
        // Its middle runs through the middle of cells, so that both sides are alike.
        let p = way.map { CGPoint(x: $0.x + 0.5, y: $0.y + 0.5) }
        let all = Double(Brush.length(p)), head = min(8, max(4, all * 0.45)), half = head * 0.78, end = p.last!
        let shaft = ArtStroke.first(max(0.01, 1 - head * 0.8 / max(1, all)), of: p), from = shaft.last!, l = max(0.001, hypot(end.x - from.x, end.y - from.y)), dir = CGPoint(x: (end.x - from.x) / l, y: (end.y - from.y) / l)
        let field = along(shaft, 2.5), whole = along(p, 9)
        for y in 0..<h { for x in 0..<w {
            let i = y * w + x, u = Double(x) + 0.5 - end.x, v = Double(y) + 0.5 - end.y, back = -(u * dir.x + v * dir.y), side = abs(u * dir.y - v * dir.x)
            isIn[i] = field.far[i] < 1.52 || back > -0.4 && back < head && side <= (back + 0.6) / head * half
        } }
        measure()
        each { i, x, y in ink[i] = y > 0 && !isIn[i - w] || x > 0 && !isIn[i - 1] ? Hues.step(c, 1) : y < h - 1 && !isIn[i + w] ? Hues.step(c, -1) : c }
        for y in 1..<h - 1 { for x in 1..<w - 1 where !isIn[y * w + x] { let i = y * w + x; if isIn[i - 1] || isIn[i + 1] || isIn[i - w] || isIn[i + w] { ink[i] = 1 } } }
        for i in ink.indices where ink[i] != 0 { base[i] = ink[i]; at[i] = UInt8(Double(whole.part[i]) * 245); then[i] = at[i] }
    }

    // MARK: Many small things

    private static func middle(_ p: [CGPoint]) -> CGPoint { let x = p.map(\.x), y = p.map(\.y); return CGPoint(x: ((x.min() ?? 0) + (x.max() ?? 0)) / 2, y: ((y.min() ?? 0) + (y.max() ?? 0)) / 2) }
    private func pieces(_ r: Repeat, _ s: ArtStroke, _ p: [CGPoint], _ on: (CGPoint) -> CGPoint) {
        let light = Hues.step(c, 1), dark = Hues.step(c, -1), edge = Hues.edge(c, lit: false)
        fill(p); measure()
        if r.kind == .hatch {
            each { i, x, y in if r.what == .shade || r.what == .rising || r.what == .falling ? Self.dot(x, y, r.tone) : (r.what == .upright ? x - x0 : y - y0) % max(2, Int(r.size * 200)) == 0 { ink[i] = c } }
            return inRows()
        }
        let area = isIn
        func mark(_ n: Int, _ all: Int, _ body: () -> Void) {
            let before = ink
            body()
            let t = UInt8(n * 235 / max(1, all))
            for i in ink.indices where ink[i] != before[i] { (base[i], at[i], then[i]) = (ink[i], t, t) }
        }
        func rect(_ x: Int, _ y: Int, _ a: Int, _ b: Int, _ colour: UInt8) { guard a > 0, b > 0 else { return }; for v in y..<y + b { for u in x..<x + a { put(u, v, colour) } } }
        if r.kind == .rows {
            // Laid out anew on the grid, so that all are alike and evenly apart.
            let across = r.across, down = r.down, wide = Double(x1 - x0 + 1), high = Double(y1 - y0 + 1), isBox = r.area.count != 4 || r.fills || abs(p[0].y - p[1].y) < 0.5 || abs(p[0].x - p[1].x) < 0.5
            let gx = max(2, Int(wide / Double(across))), gy = max(2, Int(high / Double(down))), sx = x0 + (x1 - x0 + 1 - gx * across) / 2, sy = y0 + (y1 - y0 + 1 - gy * down) / 2
            var spots: [(x: Int, y: Int)] = []
            if isBox { for j in 0..<down { for i in j % 2 == 0 ? Array(0..<across) : (0..<across).reversed() { spots.append((sx + i * gx + gx / 2, sy + j * gy + gy / 2)) } } }
            else { spots = s.pieces.map { g in let q = g.flatMap(\.points).map(on), b = Self.middle(q); return (Int(b.x) - left, Int(b.y) - top) } }
            spots = spots.filter { $0.x >= 0 && $0.y >= 0 && $0.x < w && $0.y < h && area[$0.y * w + $0.x] }
            let bw = max(1, Int((Double(gx) * 0.6).rounded())), bh = max(1, Int((Double(gy) * 0.62).rounded()))
            for (n, q) in spots.enumerated() { mark(n, spots.count) {
                switch r.what {
                case .dash: rect(q.x - gx * 3 / 10, q.y, max(2, gx * 7 / 10), gy > 7 ? 2 : 1, c); if gy > 7 { rect(q.x - gx * 3 / 10, q.y + 1, max(2, gx * 7 / 10), 1, dark) }
                case .post: let t = gx > 5 ? 3 : gx > 3 ? 2 : 1; rect(q.x - t / 2, q.y - bh / 2, t, bh, c); if t > 1 { rect(q.x - t / 2 + t - 1, q.y - bh / 2, 1, bh, dark); rect(q.x - t / 2, q.y - bh / 2, t, 1, light) }
                case .box:
                    let x = q.x - bw / 2, y = q.y - bh / 2
                    if bw > 2, bh > 2 { rect(x - 1, y - 1, bw + 2, bh + 2, edge) }
                    rect(x, y, bw, bh, c); rect(x, y, bw, max(1, bh / 3), light)
                    if bw > 4, bh > 5 { rect(x + bw / 2, y, 1, bh, edge); rect(x, y + bh / 2, bw, 1, edge) }
                default: let t = min(gx, gy) > 6 ? 2 : 1; rect(q.x, q.y, t, t, c); if t > 1 { put(q.x, q.y, light) }
                }
            } }
            return
        }
        let size = r.size * 200, all = s.pieces.map { g -> (x: Int, y: Int) in let b = Self.middle(g.flatMap(\.points).map(on)); return (Int(b.x.rounded(.down)) - left, Int(b.y.rounded(.down)) - top) }
        for (n, q) in all.enumerated() { mark(n, all.count) {
            let luck = Self.chance(n, 71), (x, y) = q
            switch r.what {
            case .star:
                if luck > (size > 4 ? 0.8 : 0.93) { for j in 1...2 { for (a, b) in [(-j, 0), (j, 0), (0, -j), (0, j)] { put(x + a, y + b, j == 1 ? c : dark) } }; put(x, y, 6) } else if luck > (size > 3 ? 0.5 : 0.75) { for (a, b) in [(-1, 0), (1, 0), (0, -1), (0, 1)] { put(x + a, y + b, dark) }; put(x, y, light) } else { put(x, y, luck > 0.22 ? c : dark) }
            case .wave: let l = max(3, Int(size * (0.7 + luck * 0.6))); rect(x - l / 2, y, l, 1, c); if l > 4 { rect(x - l / 2 + 1 + Int(luck * 2), y + 1, l - 4, 1, dark); put(x - l / 2 + 1, y, light); put(x - l / 2 + 2, y, light) }
            case .dash: rect(x - Int(size) / 2, y, max(2, Int(size)), 1, luck > 0.6 ? light : c)
            case .tree: tree(x, y, max(3, Int(size * (0.85 + luck * 0.3))))
            default:
                if size < 2.6 { put(x, y, luck > 0.7 ? light : c) } else if size < 4 { for (a, b) in [(-1, 0), (1, 0), (0, -1), (0, 1)] { put(x + a, y + b, c) }; put(x, y, c == Hues.index("gold") || c == Hues.index("yellow") ? 6 : Hues.index("gold")) }
                else { let t = Int(size); for v in 0..<t { for u in 0..<t { let a = (Double(u) + 0.5) / Double(t) * 2 - 1, b = (Double(v) + 0.5) / Double(t) * 2 - 1; if a * a + b * b < 1.05 { put(x + u - t / 2, y + v - t / 2, a + b < -0.7 ? light : a + b > 0.75 ? dark : c) } } } }
            }
        } }
    }
    /// A small round tree for woods far away.
    private func tree(_ x: Int, _ y: Int, _ size: Int) {
        let r = Double(size) * 0.42, cy = Double(y) - Double(size) * 0.12, trunk = Hues.index("umber")
        for v in Int(cy)...y + size / 2 { put(x, v, trunk); if size > 7 { put(x + 1, v, trunk) } }
        for v in Int(cy - r) - 1...Int(cy + r) + 1 { for u in Int(Double(x) - r) - 1...Int(Double(x) + r) + 1 {
            let a = (Double(u) + 0.5 - Double(x) - 0.5) / r, b = (Double(v) + 0.5 - cy) / (r * 1.05), f = a * a + b * b
            guard f < 1 + Self.chance(u, v, 72) * 0.25 else { continue }
            let t = a * 0.6 + b * 0.8 + (Self.chance(u, v, 73) - 0.5) * 0.4
            // A dark edge, or two trees would run into one.
            put(u, v, Hues.step(c, f > 0.78 && size > 6 || t > 0.65 ? -2 : t < -0.35 ? 1 : t > 0.2 ? -1 : 0))
        } }
    }

    // MARK: When every cell comes

    /// In blocks, to and fro and down.
    private func inRows() {
        let rows = max(1, (y1 - y0 + 6) / 6), cols = max(1, (x1 - x0 + 5) / 5)
        for y in 0..<h { for x in 0..<w where ink[y * w + x] != 0 {
            let i = y * w + x, r = max(0, min(rows - 1, (y - y0) / 6)), q = max(0, min(cols - 1, (x - x0) / 5)), n = r * cols + (r % 2 == 0 ? q : cols - 1 - q), t = (Double(n) + Self.chance(q, r, 81) * 2) / Double(rows * cols + 2)
            at[i] = UInt8(t * 205)
            if base[i] == 0 { base[i] = ink[i] }
            then[i] = UInt8(min(250, t * 205 + 45))
        } }
    }
    /// First its outline, then its colour in blocks, then shadow and light.
    private func asFigure(_ p: [CGPoint], closed: Bool) {
        let ring = along(p + p.prefix(1), 2)
        let rows = max(1, (y1 - y0 + 4) / 4), cols = max(1, (x1 - x0 + 4) / 4), all = Double(rows * cols)
        for y in 0..<h { for x in 0..<w where ink[y * w + x] != 0 {
            let i = y * w + x, isEdge = !isIn[i] || deep[i] < 1.2 && most >= 3.5
            if base[i] == 0 || isEdge { base[i] = ink[i] }
            if isEdge, ring.far[i] < 100 { at[i] = UInt8(Double(ring.part[i]) * 100); then[i] = at[i]; continue }
            let r = max(0, min(rows - 1, (y - y0) / 4)), q = max(0, min(cols - 1, (x - x0) / 4)), t = Double(r * cols + (r % 2 == 0 ? q : cols - 1 - q)) / all
            at[i] = UInt8(104 + t * 76); then[i] = UInt8(175 + t * 75)
        } }
    }
}

/// The letters: an alphabet of its own, seven cells high with stems two cells wide, made into a font for this app alone, as no Mac has one of this kind.
/// Letters of other scripts are taken from the fonts of the Mac and laid on the same grid.
enum PixelFont {
    /// Made when it is first asked for, which takes a fifth of a second, and kept with the temporary files, where it is found the next time. It is read again while
    /// it is in use, so it stays there. If anything goes wrong: letters that are all equally wide. A change of the letters needs another number.
    static let name: String = {
        let own = "Chalkbrd Pixel", file = FileManager.default.temporaryDirectory.appending(path: "chalkbrd-pixel-5.ttf")
        func isKnown() -> Bool { CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil) && CTFontCopyFamilyName(CTFontCreateWithName(own as CFString, 15, nil)) as String == own }
        if FileManager.default.fileExists(atPath: file.path), isKnown() { return own }
        return (try? PixelType.font(own).write(to: file, options: .atomic)) != nil && isKnown() ? own : "Menlo-Bold"
    }()
}

/// Builds the font: every run of cells is a small rectangle.
nonisolated enum PixelType {
    /// Cells in the size of the letters, and units of the font in a cell.
    static let em = 12, unit = 16
    /// Five columns for each letter from the space on, the lowest bit on top.
    private static let plain = "0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649562050 0000070000 001C224100 0041221C00 2A1C7F1C2A 08083E0808 0080603000 0808080808 0000606000 2010080402 3E4141413E 00427F4000 6251494946 2141494D33 1814127F10 2745454539 3C4A494931 4121110907 3649494936 464949291E 0000360000 0080760000 0814224100 1414141414 0041221408 0201590906 3E415D594E 7E1111117E 7F49494936 3E41414122 7F4141413E 7F49494941 7F09090901 3E41494979 7F0808087F 00417F4100 304040403F 7F08142241 7F40404040 7F020C027F 7F0408107F 3E4141413E 7F09090906 3E4151215E 7F09192946 2649494932 01017F0101 3F4040403F 1F2040201F 3F4038403F 6314081463 0304780403 6151494543 007F414100 0204081020 0041417F00 0402010204 4040404040 0001020000 2054545478 7F44444438 3844444428 384444447F 3854545418 00087E0902 18A4A4A47C 7F04040478 00447D4000 0080847D00 7F10284400 00417F4000 7C04780478 7C04040478 3844444438 FC24242418 18242424FC 7C08040408 4854545424 043F442000 3C4040407C 1C2040201C 3C4030403C 4428102844 1CA0A0A07C 4464544C44 0008364100 0000770000 0041360800 0201020402".split(separator: " ").map { w in stride(from: 0, to: 10, by: 2).map { UInt16(w.dropFirst($0).prefix(2), radix: 16)! } }
    /// Too narrow inside for thick stems.
    private static let thin: Set<Character> = ["#", "$", "%", "&", "*", "@", "~", "^", "+", "-", "=", "<", ">", "\"", "/", "\\", "_"]
    private static let accents: [UInt32: [String]] = [0x300: ["#..", ".#."], 0x301: ["..#", ".#."], 0x302: [".#.", "#.#"], 0x303: [".#.#", "#.#."], 0x304: ["###"], 0x306: ["#.#", ".#."], 0x307: [".#."], 0x308: ["#.#"], 0x30A: [".#.", "#.#", ".#."], 0x30B: [".#.#", "#.#."], 0x30C: ["#.#", ".#."], 0x327: [".#", "#."], 0x328: ["#.", ".#"]]
    /// Its rows from two above a capital down to two below the line, as bits from the left.
    private struct Glyph { var rows = [UInt32](repeating: 0, count: 14), wide = 0 }
    /// The row a capital begins in.
    private static let head = 3

    private static let own: [Character: [String]] = [
        "M": ["##...##", "###.###", "#######", "##.#.##", "##...##", "##...##", "##...##"], "W": ["##...##", "##...##", "##...##", "##.#.##", "#######", "###.###", "##...##"],
        "m": ["", "", "######.", "##.#.##", "##.#.##", "##.#.##", "##.#.##"], "w": ["", "", "##.#.##", "##.#.##", "##.#.##", "#######", ".##.##."]]
    private static func latin(_ c: Character) -> Glyph? {
        if let rows = own[c] {
            var g = Glyph()
            for (y, row) in rows.enumerated() { for (x, p) in row.enumerated() where p == "#" { g.rows[head + y] |= 1 << x } }
            g.wide = 7
            return g
        }
        guard let v = c.asciiValue, v >= 32, v < 127 else { return nil }
        var g = Glyph(), columns = Array(plain[Int(v) - 32])
        if v == 32 { g.wide = 3; return g }
        while columns.first == 0 { columns.removeFirst() }
        while columns.last == 0 { columns.removeLast() }
        if !thin.contains(c) { columns = (0...columns.count).map { ($0 < columns.count ? columns[$0] : 0) | ($0 > 0 ? columns[$0 - 1] : 0) } }
        for (x, bits) in columns.enumerated() { for y in 0..<9 where bits >> y & 1 == 1 { g.rows[head + y] |= 1 << x } }
        g.wide = columns.count
        return g
    }
    private static func letter(_ u: Unicode.Scalar) -> Glyph? {
        if let same: Character = ["\u{2018}": "'", "\u{2019}": "'", "\u{201C}": "\"", "\u{201D}": "\"", "\u{2013}": "-", "\u{2014}": "-", "\u{A0}": " "][u] { return latin(same) }
        let parts = Array(String(u).decomposedStringWithCanonicalMapping.unicodeScalars)
        guard var g = latin(Character(parts[0])) else { return nil }
        for p in parts.dropFirst() {
            guard let mark = accents[p.value] else { return nil }
            let isBelow = p.value == 0x327 || p.value == 0x328, isHigh = parts[0].properties.isUppercase || "bdfhklt".unicodeScalars.contains(parts[0])
            // The dot of the i makes room.
            if "ij".unicodeScalars.contains(parts[0]), !isBelow { g.rows[head] = 0; g.rows[head + 1] = 0 }
            let top = isBelow ? head + 7 : (isHigh ? head : head + 2) - mark.count - (isHigh ? 0 : 0), x = max(0, (g.wide - mark[0].count) / 2)
            for (y, row) in mark.enumerated() where top + y >= 0 { for (i, p) in row.enumerated() where p == "#" { g.rows[top + y] |= 1 << (x + i) } }
            g.wide = max(g.wide, x + mark[0].count)
        }
        return g
    }
    /// Taken from a font of the Mac.
    private static func foreign(_ all: [Unicode.Scalar], size: CGFloat, font name: String) -> [Glyph] {
        let side = 16, base = CTFontCreateWithName(name as CFString, size, nil)
        var field = [UInt8](repeating: 0, count: side * side), out: [Glyph] = []
        field.withUnsafeMutableBytes { raw in
            guard let c = CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            c.setAllowsFontSmoothing(false)
            for u in all {
                memset(raw.baseAddress!, 0, side * side)
                var codes = Array(String(u).utf16), glyphs = [CGGlyph](repeating: 0, count: codes.count), font = base
                if !CTFontGetGlyphsForCharacters(font, &codes, &glyphs, codes.count) { font = CTFontCreateForString(base, String(u) as CFString, CFRange(location: 0, length: codes.count)); _ = CTFontGetGlyphsForCharacters(font, &codes, &glyphs, codes.count) }
                var g = Glyph(), at = CGPoint(x: 1, y: 4), wide = CGSize.zero
                guard glyphs[0] != 0 else { out.append(g); continue }
                c.setFillColor(gray: 1, alpha: 1)
                CTFontDrawGlyphs(font, &glyphs, &at, 1, c)
                CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, &wide, 1)
                // The line it stands on is four cells above the lower edge.
                for y in 0..<14 { let row = side - 4 - (head + 7) + y; for x in 0..<side where row >= 0 && row < side && raw[row * side + x] > 105 { g.rows[y] |= 1 << x } }
                g.rows = g.rows.map { $0 >> 1 }
                g.wide = max(2, Int(wide.width.rounded()) - 1)
                out.append(g)
            }
        }
        return out
    }
    /// The letters of an old code table for Chinese or Korean: the ones that are really used.
    private static func table(_ code: CFStringEncodings, _ high: ClosedRange<UInt8>, _ low: [ClosedRange<UInt8>]) -> Set<Unicode.Scalar> {
        let e = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(code.rawValue)))
        var bytes: [UInt8] = []
        for a in high { for r in low { for b in r { bytes += [a, b] } } }
        if let all = String(bytes: bytes, encoding: e) { return Set(all.unicodeScalars) }
        return Set(stride(from: 0, to: bytes.count, by: 2).compactMap { String(bytes: bytes[$0...$0 + 1], encoding: e)?.unicodeScalars.first })
    }
    static func font(_ name: String) -> Data {
        var glyphs: [(code: UInt32, glyph: Glyph)] = []
        for v in Array(32...126) + Array(0xA0...0x17F) + [0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D] as [UInt32] { if let u = Unicode.Scalar(v), let g = letter(u) { glyphs.append((v, g)) } }
        let known = Set(glyphs.map(\.code)), near = (Array(0xA1...0x17F) + Array(0x370...0x3FF) + Array(0x400...0x45F) + [0x2022, 0x2026, 0x20AC, 0x2190, 0x2191, 0x2192, 0x2193, 0x2264, 0x2265] as [UInt32]).filter { !known.contains($0) }.compactMap(Unicode.Scalar.init)
        glyphs += zip(near, foreign(near, size: 11, font: "Menlo-Regular")).map { ($0.value, $1) }
        let han = table(.GB_2312_80, 0xB0...0xD7, [0xA1...0xFE]).union(table(.big5, 0xA4...0xC6, [0x40...0x7E, 0xA1...0xFE])).union(table(.EUC_KR, 0xB0...0xC8, [0xA1...0xFE])).union((Array(0x3000...0x3015) + Array(0x3041...0x30FF) + Array(0xFF01...0xFF5E) as [UInt32]).compactMap(Unicode.Scalar.init)).filter { $0.value > 0x2E7F }.sorted { $0.value < $1.value }
        // Thousands of them: every processor takes a part.
        let parts = 12, share = han.count / parts + 1, made = Parts(parts)
        DispatchQueue.concurrentPerform(iterations: parts) { i in let own = Array(han.dropFirst(i * share).prefix(share)); made.put(i, foreign(own, size: 12, font: "PingFangSC-Medium")) }
        glyphs += zip(han, made.all).map { ($0.value, $1) }
        glyphs.sort { $0.code < $1.code }
        return file(name, glyphs)
    }
    private final class Parts: @unchecked Sendable {
        private let lock = NSLock()
        private var parts: [[Glyph]]
        init(_ n: Int) { parts = Array(repeating: [], count: n) }
        func put(_ i: Int, _ g: [Glyph]) { lock.withLock { parts[i] = g } }
        var all: [Glyph] { parts.flatMap(\.self) }
    }

    /// Its cells as rectangles, each as high as rows below each other have the same run.
    private static func boxes(_ g: Glyph) -> [(x: Int, y: Int, w: Int, h: Int)] {
        var out: [(x: Int, y: Int, w: Int, h: Int)] = [], open: [Int] = []
        for y in 0..<14 {
            var next: [Int] = [], x = 0, bits = g.rows[y]
            while bits != 0 {
                let gap = bits.trailingZeroBitCount; x += gap; bits >>= gap
                let l = (~bits).trailingZeroBitCount
                if let i = open.first(where: { out[$0].x == x && out[$0].w == l }) { out[i].h += 1; next.append(i) } else { out.append((x, y, l, 1)); next.append(out.count - 1) }
                x += l; bits >>= l
            }
            open = next
        }
        return out
    }
    private static func file(_ name: String, _ glyphs: [(code: UInt32, glyph: Glyph)]) -> Data {
        struct Bytes {
            var data = Data()
            mutating func b(_ v: Int) { data.append(UInt8(truncatingIfNeeded: v)) }
            mutating func s(_ v: Int...) { for v in v { b(v >> 8); b(v) } }
            mutating func l(_ v: Int...) { for v in v { s(v >> 16, v) } }
        }
        let size = em * unit, up = 9 * unit, below = 3 * unit, count = glyphs.count + 1
        var glyf = Bytes(), loca = Bytes(), hmtx = Bytes(), points = 0, outlines = 0
        loca.l(0); loca.l(0); hmtx.s(6 * unit, 0)
        for (_, g) in glyphs {
            let all = boxes(g)
            hmtx.s((g.wide + 1) * unit, (all.map(\.x).min() ?? 0) * unit)
            defer { loca.l(glyf.data.count) }
            guard !all.isEmpty else { continue }
            let y = { (row: Int) in (head + 7 - row) * unit }
            points = max(points, all.count * 4); outlines = max(outlines, all.count)
            glyf.s(all.count, all.map(\.x).min()! * unit, y(all.map { $0.y + $0.h }.max()!), all.map { $0.x + $0.w }.max()! * unit, y(all.map(\.y).min()!))
            for i in all.indices { glyf.s(i * 4 + 3) }
            glyf.s(0)
            var px = 0, py = 0, flags = Bytes(), xs = Bytes(), ys = Bytes()
            for r in all { for (x, v) in [(r.x, r.y), (r.x + r.w, r.y), (r.x + r.w, r.y + r.h), (r.x, r.y + r.h)] {
                let dx = x * unit - px, dy = y(v) - py
                (px, py) = (x * unit, y(v))
                flags.b(1 | (dx == 0 ? 16 : dx > 0 ? 18 : 2) | (dy == 0 ? 32 : dy > 0 ? 36 : 4))
                if dx != 0 { xs.b(abs(dx)) }; if dy != 0 { ys.b(abs(dy)) }
            } }
            glyf.data += flags.data + xs.data + ys.data
            while glyf.data.count % 4 != 0 { glyf.b(0) }
        }
        var head = Bytes(), hhea = Bytes(), maxp = Bytes(), cmap = Bytes(), names = Bytes(), post = Bytes(), os2 = Bytes()
        head.l(0x10000, 0x10000, 0, 0x5F0F3CF5); head.s(3, size); head.l(0, 0, 0, 0); head.s(0, -below, 15 * unit, 14 * unit, 0, 8, 2, 1, 0)
        hhea.l(0x10000); hhea.s(up, -below, 0, 15 * unit, 0, 0, 15 * unit, 1, 0, 0, 0, 0, 0, 0, 0, count)
        maxp.l(0x10000); maxp.s(count, points, outlines, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
        var groups: [(Int, Int, Int)] = []
        for (i, g) in glyphs.enumerated() { let c = Int(g.code); if let l = groups.last, l.1 + 1 == c { groups[groups.count - 1].1 = c } else { groups.append((c, c, i + 1)) } }
        cmap.s(0, 2, 0, 4); cmap.l(20); cmap.s(3, 10); cmap.l(20); cmap.s(12, 0); cmap.l(16 + groups.count * 12, 0, groups.count)
        for g in groups { cmap.l(g.0, g.1, g.2) }
        let words = [(1, name), (2, "Regular"), (3, name), (4, name), (6, name.filter { $0 != " " })]
        names.s(0, words.count, 6 + words.count * 12)
        var text = Bytes()
        for (id, w) in words { let u = Array(w.utf16); names.s(3, 1, 0x409, id, u.count * 2, text.data.count); for c in u { text.s(Int(c)) } }
        names.data += text.data
        post.l(0x30000, 0, 0, 0, 0, 0, 0, 0)
        os2.s(4, 6 * unit, 700, 5, 0, 100, 100, 0, 0, 100, 100, 0, 0, 20, 100, 0); for _ in 0..<10 { os2.b(0) }; os2.l(0xFFFFFFFF, 0xFFFFFFFF, 0, 0, 0x43484B42); os2.s(0x40, 32, 0xFFFF, up, -below, 0, 12 * unit, 3 * unit); os2.l(0, 0); os2.s(5 * unit, 7 * unit, 0, 32, 1)
        let tables: [(String, Data)] = [("OS/2", os2.data), ("cmap", cmap.data), ("glyf", glyf.data), ("head", head.data), ("hhea", hhea.data), ("hmtx", hmtx.data), ("loca", loca.data), ("maxp", maxp.data), ("name", names.data), ("post", post.data)]
        var out = Bytes(), body = Data(), at = 12 + tables.count * 16
        out.l(0x10000); out.s(tables.count, 128, 3, tables.count * 16 - 128)
        for (tag, data) in tables {
            var padded = data; while padded.count % 4 != 0 { padded.append(0) }
            let sum = padded.withUnsafeBytes { raw in raw.bindMemory(to: UInt32.self).reduce(UInt32(0)) { $0 &+ UInt32(bigEndian: $1) } }
            out.data += Data(tag.utf8); out.l(Int(sum), at + body.count, data.count)
            body += padded
        }
        return out.data + body
    }
}

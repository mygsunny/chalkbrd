import Accelerate
import SwiftUI

/// A window of leaded glass with the sun behind it. The AI gives the big shapes; each is cut here into pieces of glass along lines that follow its form,
/// every piece gets a tone, streaks and seeds of its own, and lead with soldered joints holds them. Details are painted on the glass, dark, or scraped out light.
struct GlassArt: Art {
    let guide = ArtGuide(
        role: "a master of leaded windows, from the great cathedrals to the lamps and windows of flowers and dragonflies",
        craft: Self.craft, colors: Self.glasses,
        colorRule: Self.colorRule,
        manners: ["mosaic", "along", "folds", "across", "radial", "scales", "leaves", "leaf", "diamond", "whole", "paint"],
        hasSecond: true, hasSize: true, strokes: 14, points: 12, steps: "5 to 8", without: ["hatch"])
    let letters = ArtLetters(font: "Luminari-Regular", color: Shade(255, 236, 178).color, halo: Shade(16, 12, 14).color, titleSize: 20)

    static let glasses: [(name: String, hex: Int)] = [
        ("cobalt", 0x1238C4), ("azure", 0x2F86F0), ("ice", 0xA9D8F8), ("midnight", 0x101C78), ("turquoise", 0x12AEBE), ("petrol", 0x0A5F78),
        ("emerald", 0x0A9A48), ("leaf", 0x66BE2C), ("moss", 0x3C6E1C), ("lemon", 0xFFE650), ("gold", 0xFFBC22), ("amber", 0xF28A12), ("orange", 0xF2641A), ("rust", 0xB8481A),
        ("ruby", 0xD01028), ("wine", 0x7C0A30), ("rose", 0xF283AC), ("violet", 0x7430C8), ("lilac", 0xB896F2), ("brown", 0x8A4C1E), ("umber", 0x4C2C16),
        ("sand", 0xEACB8C), ("skin", 0xF6C9A0), ("tan", 0xC98A54), ("cocoa", 0x7E4C2C), ("opal", 0xF6F2E2), ("smoke", 0xA6B4C2), ("slate", 0x4C5C74), ("black", 0x17120F)]
    static let colorRule = #"all of it is colored glass with the sun behind it: full, deep, glowing, never pale or gray as a whole. ONE FAMILY FOR WHAT IS BEHIND AND ANOTHER FOR WHO IS IN FRONT: a cobalt, violet or emerald background and an orange, gold, opal or ruby figure, or the other way round, so that the figure burns out of it; never the same or a neighbor color on each other. Opal (milky white) in small places makes the rest shine. "d" is the color the pieces turn to, one after the other: from top to bottom, from the middle to the rim with radial, from one end to the other with across; use it for every sky, water, hill, ray and body: cobalt to turquoise, violet to amber, orange to ruby, emerald to leaf. "" for one color alone."#
    static let craft = #"""
    You make a great WINDOW OF LEADED GLASS. You draw big simple shapes; each is cut into pieces of glass and held in lead by itself, in the way that "m" says. So never draw the lead lines, no outlines, no shadows, no texture, no small floating lines, no thin slivers. EVERY line and box has "m", and "s", how wide its pieces are: 26 to 40 on a figure, 50 to 80 in a background, 0 for the usual.
    - THE CUT, "m", follows the form and tells what a thing is made of. "mosaic": uneven pieces, for a sky, a wall, sand. "along": long wavy courses that run with the shape, for water, hills, wind, hair, fur of a big body, a trunk, smoke. "folds": long pieces that hang down, for a dress, a robe, a coat, a cloak, a curtain, a waterfall, a flame, a beard. "across": cut like rings, for a neck, a tail, a leg, an arm, a branch, a sleeve, a rainbow, a path. "radial": rays and rings around its middle, for the sun, a halo, a flower, an explosion. "scales": feathers, fish, roofs. "leaves": pointed leaves that hang over each other, for the crown of a tree, a bush, ivy. "leaf": a rib with veins, for leaves, wings, flames, a fish tail. "diamond": house windows, a floor, a chequered cloth, armor. "whole": one single piece, for every FACE, a hand, a moon, a hat, a door, a kite half, what is small. "paint": no glass but dark paint on it or enamel in any color, without lead: only for what is ON a piece, such as eyes, mouth, nose, claws, bark.
    - An open line "o" or "os" with "m" across and "s" 14 to 40 is a band of glass so wide: a branch, a scarf, a ray, a rope, the stem of a flower. With "paint" and "s" 4 to 7 it is a brush line, black on light glass, opal on dark: a mouth, whiskers, a string. An arrow is a broad arrow of ruby or gold glass: "m" whole, "s" 22 to 30.
    - THE PICTURE is an icon, not a snapshot: flat, calm, solemn and friendly. The main figure is BIG, 330 to 480 high, near the middle, seen from the front or clean from the side, the rest balanced on both sides of it like in a coat of arms. Behind its head, or behind the thing the picture is about, lies a great round GLORY: an oval 300 to 460 wide, "radial", gold to orange by day, opal to azure at night, or the sun itself. Things do not get small and hazy far away: they are stacked, the far ones higher, in deeper colors. No perspective, no tiny things: nothing under 30 except painted details.
    - ORDER of the steps: 1. the sky or wall as ONE rect 0,0,1000,625 "mosaic" with two colors, 2. the glory, sun or moon in it, 3. the ground and water, each one closed shape from edge to edge and down to 625, "along", 4. great things, such as a tree, 5. the main figure, 6. two or three ornaments in front at the lower corners: big leaves, lilies, reeds, shells, waves with curls.
    - SUN: oval 340 wide "radial" amber to ruby, "s" 40; on it oval 200 "radial" lemon to gold, "s" 30; on it oval 90 "whole" opal. It sets behind a hill drawn later. MOON: oval 260 "radial" azure to cobalt, on it oval 130 "whole" opal, or a sickle as one closed shape. STARS: scatter "star" size 30 to 44, 7 to 12 of them, lemon, only over the free sky. Scatter is for stars, "dot" jewels (berries, blossoms, bubbles, snow, sparks) and "dash" tufts of grass, nothing else. NIGHT is cobalt to midnight with violet hills and lit things in gold, never black.
    - WATER: "along", petrol to turquoise, "s" 34, with 2 or 3 bands on it in azure, ice or the color of the sun ("os", across, "s" 14). FIRE and LAVA: every flame is a closed smooth tongue of its own of 5 to 7 points whose bent tip points up, "folds": two or three wide ones in ruby to orange, over them smaller ones in gold, a small one in lemon; running lava is a closed smooth stream or a band "os" across, ruby to gold. A MOUNTAIN is steep, about as high as it is wide. CLOUDS: round heaps "along", opal to lilac. WIND: 2 or 3 long curling bands "os" across, ice, "s" 16.
    - FLOWER: 6 to 8 big petals, each a closed smooth leaf shape of 4 points, "whole" or "leaf", around a round "radial" middle; a stem as a band, two large leaves.
    - TREE: first two or three branches, each a closed smooth shape that begins broad inside the trunk and gets thin, "along"; then the trunk, one strong closed shape with a waist, broad at its roots, "along", brown to umber, "s" 26; the crown is ONE great closed smooth shape with 5 or 6 round bulges, 12 points, "leaves", moss to leaf, or ruby to gold in autumn, "s" 44, and one or two smaller heaps in front of it in another green. A single leaf is closed and smooth with 4 points: stem, belly, tip, belly, 80 long, "leaf".
    - ANIMALS are built from few closed smooth pieces: tail, body, chest, legs, ears, head, then paint. Example, a fox seen from the front, its head in the middle at X,Y: tail beside the body, a big S of 8 points, "across" rust to orange, its tip a drop of opal "whole"; body like a pear 190 wide and 230 high, "along", orange to rust, "s" 30; chest a leaf of opal, "leaf"; two front legs "across", dark paws "whole" umber; ears: closed X-96,Y-14,X-88,Y-128,X-20,Y-66 and its mirror, rust, whole; in each a smaller one, umber paint; head, smooth: X,Y-88,X+58,Y-72,X+98,Y-14,X+66,Y+42,X,Y+94,X-66,Y+42,X-98,Y-14,X-58,Y-72, orange, WHOLE; cheeks, smooth: X-97,Y-6,X-50,Y+12,X-12,Y+48,X-2,Y+92,X-56,Y+50 and its mirror, opal, whole; eyes: black ovals 28 wide and 36 high at X-40 and X+40 and Y-14, in each an opal oval of 11 at its upper left, all paint; nose: black oval 32 by 22 at Y+82, paint; a smile of two small arcs under it. Other animals in the same way: big simple head in one piece, large dark eyes with a light in them, the marks that make them who they are. An OWL: body an egg with "scales", two round eye discs 90 wide "radial" opal to gold, on them black paint 40 with an opal light, beak a gold drop, wings two big leaves "leaf" at its sides.
    - PEOPLE stand upright, 6 heads high, with a neck; a robe, coat or dress is one large bell from the shoulders down, "folds"; both sleeves the same, "across", legs and shoes simple and whole. The FACE is one oval 90 to 120 wide in skin, tan or cocoa, whole; hair behind it as one bigger shape "along" and a fringe on top. Painted on it: two large eyes, each an opal oval 26 by 20 FIRST and then on it a black round of 15, a dark line over each as lid and brow ("s" 5), a short nose line, a smiling mouth as a curved line in wine ("s" 6), two rose rounds of 20 on the cheeks. Hands are small ovals in the same skin; all skin has "d" "". Hair, clothes and skin have three clearly different colors.
    - AN EXPLANATION is a window too: the thing cut open in the middle, big and symmetrical, each layer a shape of its own in its own strong color and cut ("mosaic" earth, "along" rock layers, "radial" the hot middle), broad glass arrows for what moves, names of 1 or 2 words beside it on calm dark glass, never on small pieces.
    """#

    // MARK: The parts of the window

    func margin(_ s: ArtStroke) -> CGFloat { s.manner == "paint" ? 6 + s.size * 0.3 : s.isFilled ? 10 : 12 + min(100, max(18, s.size)) * 0.6 * 1.3 }

    func ground(_ size: CGSize, _ c: inout GraphicsContext) {
        // The wall before the glass is in: nearly black, with the iron bars that will carry it.
        let page = CGRect(origin: .zero, size: size)
        c.fill(Path(page), with: .color(Shade(20, 20, 26).color))
        c.fill(Path(page), with: .radialGradient(Gradient(colors: [Shade(52, 54, 68).color, Shade(20, 20, 26).color]), center: CGPoint(x: size.width / 2, y: size.height * 0.45), startRadius: 0, endRadius: size.width * 0.55))
        let bars = Path { p in
            for i in 1..<6 { let x = size.width * CGFloat(i) / 6; p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)) }
            for i in 1..<4 { let y = size.height * CGFloat(i) / 4; p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) }
        }
        c.stroke(bars, with: .color(Shade(9, 9, 12).color), lineWidth: 2.4)
        c.stroke(bars.offsetBy(dx: -0.6, dy: -0.6), with: .color(Shade(78, 82, 94).color.opacity(0.5)), lineWidth: 0.4)
    }

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        if s.many != nil { return jewels(s, &c) }
        if s.manner == "paint" { return s.isFilled ? patch(s, &c) : line(s, &c) }
        GlassWindow.of(s, scale: Self.sharpness(c)).draw(at: s.bounds.origin, drawn: s.drawn, &c)
    }
    /// How many points of a screen a point of the page has.
    static func sharpness(_ c: GraphicsContext) -> CGFloat { hypot(c.transform.a, c.transform.b) * max(1, c.environment.displayScale) }

    func words(_ s: ArtStroke) -> Color { (s.tint.light > 0.5 ? Shade(26, 18, 14) : Shade(255, 244, 214)).color }

    func hand(_ s: ArtStroke) -> CGPoint? {
        guard s.manner != "paint", s.many == nil else { return nil }
        let w = GlassWindow.of(s, scale: 1), o = s.bounds.origin
        return w.hand(s.drawn).map { CGPoint(x: $0.x + o.x, y: $0.y + o.y) }
    }

    // MARK: Paint on the glass

    /// A stroke of dark glass paint, thin where the brush comes down and leaves, with the thin film of it that spreads beside the line.
    private func line(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let whole = s.way, long = Brush.length(whole), wide = max(1.1, min(9, s.size > 0 ? s.size * 0.6 : 2.6)), way = ArtStroke.even(ArtStroke.first(s.drawn, of: whole), step: 2)
        guard way.count > 1 else { return }
        let ends = min(long * 0.4, wide * 5)
        func ribbon(_ more: CGFloat) -> Path {
            var left: [CGPoint] = [], right: [CGPoint] = []
            for (i, p) in way.enumerated() {
                let a = way[max(0, i - 1)], b = way[min(way.count - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), far = CGFloat(i) * 2
                let press = s.isArrow ? 1 : min(1, 0.3 + 0.7 * min(far, max(0, long - far)) / max(0.1, ends)), h = wide / 2 * press + more, n = CGPoint(x: -(b.y - a.y) / d * h, y: (b.x - a.x) / d * h)
                left.append(CGPoint(x: p.x + n.x, y: p.y + n.y)); right.append(CGPoint(x: p.x - n.x, y: p.y - n.y))
            }
            return ArtStroke.path(left + right.reversed(), closed: true)
        }
        var shape = ribbon(0), film = ribbon(0.9)
        if s.isArrow, s.drawn > 0.9, let e = whole.last {
            let b = whole[max(0, whole.count - 1 - max(1, whole.count / 8))], a = atan2(e.y - b.y, e.x - b.x), h = wide * 2 + 5
            let head = ArtStroke.path([CGPoint(x: e.x + cos(a) * 2, y: e.y + sin(a) * 2), CGPoint(x: e.x - cos(a - 0.5) * h, y: e.y - sin(a - 0.5) * h), CGPoint(x: e.x - cos(a + 0.5) * h, y: e.y - sin(a + 0.5) * h)], closed: true)
            shape.addPath(head); film.addPath(head)
        }
        let isLight = s.tint.light > 0.55
        c.fill(film, with: .color(s.tint.color.opacity(isLight ? 0.3 : 0.28)), style: FillStyle(eoFill: false))
        c.fill(shape, with: .color(s.tint.color.opacity(0.96)), style: FillStyle(eoFill: false))
    }
    /// A place painted over: dark enamel, or white and coloured enamel that lets the light through.
    private func patch(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let b = s.bounds, area = s.area, far = max(b.width, b.height), isLight = s.tint.light > 0.55
        c.opacity = min(1, s.drawn * 1.6)
        c.stroke(area, with: .color(s.tint.color.opacity(0.3)), style: StrokeStyle(lineWidth: min(2, far * 0.12), lineJoin: .round))
        let t = s.paint.other == nil ? s.tint.darker(isLight ? 0.12 : 0) : s.second
        c.fill(area, with: .radialGradient(Gradient(colors: [isLight ? s.tint.lighter(0.4).color : s.tint.color, t.color]), center: CGPoint(x: b.midX - b.width * 0.1, y: b.midY - b.height * 0.12), startRadius: 0, endRadius: far * 0.6))
        // A little light left out of the dark, which makes an eye look at one.
        guard !isLight, s.tint.light < 0.2, s.isSmooth, case .box = s.item.shape, b.width > 4, max(b.width, b.height) < 60, max(b.width, b.height) < 2 * min(b.width, b.height) else { return }
        let r = min(b.width, b.height) * 0.17, m = CGPoint(x: b.midX - b.width * 0.17, y: b.midY - b.height * 0.2)
        c.fill(Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: r * 2, height: r * 2)), with: .color(Shade(255, 250, 232).color.opacity(0.94)))
    }
    /// Many small things: stars and dots are cut jewels in lead, windows small panes, all else is painted.
    private func jewels(_ s: ArtStroke, _ c: inout GraphicsContext) {
        guard let many = s.many else { return }
        // What brings no color of its own is stained with silver, the yellow of old windows.
        let tint = s.item.paint == nil ? Shade(255, 188, 34) : s.tint
        let all = s.pieces, now = Double(all.count) * s.drawn, glow = tint.lighter(0.62), deep = tint.darker(0.12)
        for (i, piece) in all.enumerated() where Double(i) < now {
            let p = piece.flatMap(\.points), x0 = p.map(\.x).min() ?? 0, x1 = p.map(\.x).max() ?? 0, y0 = p.map(\.y).min() ?? 0, y1 = p.map(\.y).max() ?? 0
            let m = CGPoint(x: (x0 + x1) / 2, y: (y0 + y1) / 2), r = max(1.4, min(9, many.room * ArtStroke.wide * (many.what == .dot ? 0.34 : 0.5))) * (0.78 + 0.44 * s.chance(i))
            c.opacity = min(1, (now - Double(i)) * 1.5)
            let light = GraphicsContext.Shading.radialGradient(Gradient(colors: [glow.color, tint.color, deep.color]), center: m, startRadius: 0, endRadius: r * 1.25)
            func leaded(_ shape: Path) {
                for k in 0..<16 { let h = r * (0.9 + 0.07 * CGFloat(k)); c.fill(Path(ellipseIn: CGRect(x: m.x - h, y: m.y - h, width: h * 2, height: h * 2)), with: .color(tint.color.opacity(0.035))) }
                c.stroke(shape, with: .color(GlassWindow.lead.color), style: StrokeStyle(lineWidth: min(2, r * 0.5), lineJoin: .round))
                c.fill(shape, with: light)
            }
            switch many.what {
            case .star: leaded(Path { q in for k in 0..<8 { let a = Double(k) / 8 * 2 * .pi - .pi / 2, h = k % 2 == 0 ? r * 1.15 : r * 0.46; let v = CGPoint(x: m.x + h * cos(a), y: m.y + h * sin(a)); if k == 0 { q.move(to: v) } else { q.addLine(to: v) } }; q.closeSubpath() })
            case .dot: leaded(Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: r * 2, height: r * 2)))
            case .box, .tree: for l in piece where l.closed {
                let shape = ArtStroke.path(l.smooth ? Brush.curve(l.points, closed: true) : l.points, closed: true), far = max(x1 - x0, y1 - y0)
                c.fill(shape, with: .radialGradient(Gradient(colors: [glow.color, tint.color, deep.color]), center: m, startRadius: 0, endRadius: far * 0.7))
                c.stroke(shape, with: .color(GlassWindow.lead.color), style: StrokeStyle(lineWidth: min(1.8, far * 0.14), lineJoin: .round))
            }
            case .dash: c.stroke(Path { q in for k in -1...1 { let a = CGFloat(k); q.move(to: CGPoint(x: m.x + a * r * 0.25, y: m.y + r * 0.8)); q.addQuadCurve(to: CGPoint(x: m.x + a * r * 0.95, y: m.y - r * (k == 0 ? 1.1 : 0.6)), control: CGPoint(x: m.x + a * r * 0.3, y: m.y - r * 0.2)) } }, with: .color(tint.darker(0.55).color.opacity(0.9)), style: StrokeStyle(lineWidth: max(0.8, min(1.8, r * 0.2)), lineCap: .round))
            default: for l in piece { c.stroke(ArtStroke.path(l.smooth ? Brush.curve(l.points, closed: false) : l.points), with: .color(tint.color.opacity(0.92)), style: StrokeStyle(lineWidth: max(0.9, min(2, r * 0.22)), lineCap: .round)) }
            }
        }
    }

    // MARK: The frame

    /// The border of small panes and roundels that every such window has, set in stone.
    private static var frame: GlassWindow?
    /// Less light towards the corners. A picture, as a color that runs out to nothing is black in a PDF.
    private static let dusk: Image? = {
        let w = 120, h = 75
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let p = c.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        for y in 0..<h { for x in 0..<w {
            let far = hypot(Double(x) + 0.5 - 60, Double(y) + 0.5 - 37.5) / 72, a = 0.34 * min(1, max(0, (far - 0.62) / 0.38)), o = (y * w + x) * 4
            p[o] = UInt8(6 * a); p[o + 1] = UInt8(4 * a); p[o + 2] = UInt8(20 * a); p[o + 3] = UInt8(255 * a)
        } }
        return c.makeImage().map { Image(decorative: $0, scale: 1) }
    }()
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {
        let page = CGRect(origin: .zero, size: size)
        if let dusk = Self.dusk { c.draw(dusk, in: page) }
        let work = Self.frame.flatMap { $0.size == size ? $0 : nil } ?? GlassWindow.border(size)
        Self.frame = work
        work.draw(at: .zero, drawn: 1, &c)
        let hole = page.insetBy(dx: GlassWindow.stone, dy: GlassWindow.stone), edge = Path { $0.addRect(page); $0.addRect(hole) }
        c.fill(edge, with: .linearGradient(Gradient(colors: [Shade(124, 118, 110).color, Shade(62, 58, 58).color]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)), style: FillStyle(eoFill: true))
        for i in 1..<16 {
            let x = size.width * CGFloat(i) / 16, y = size.height * CGFloat(i) / 16, wide = GlassWindow.stone
            for joint in [CGRect(x: x, y: 0, width: 0.5, height: wide), CGRect(x: x, y: hole.maxY, width: 0.5, height: wide), CGRect(x: 0, y: y, width: wide, height: 0.5), CGRect(x: hole.maxX, y: y, width: wide, height: 0.5)] { c.fill(Path(joint), with: .color(.black.opacity(0.45))) }
        }
        c.stroke(Path(hole), with: .color(GlassWindow.lead.color), lineWidth: 1.8)
    }

    /// A band of glass painted black, out of which the letters are scraped, as names are written in old windows.
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let b = r.insetBy(dx: -9, dy: -1.5), round = b.height * 0.5
        let band = Path { p in
            // Its end is cut like that of a ribbon.
            p.addLines([CGPoint(x: b.minX, y: b.minY), CGPoint(x: b.maxX + round, y: b.minY), CGPoint(x: b.maxX + round * 0.45, y: b.midY), CGPoint(x: b.maxX + round, y: b.maxY), CGPoint(x: b.minX, y: b.maxY)]); p.closeSubpath()
        }
        c.fill(band, with: .linearGradient(Gradient(colors: [Shade(249, 206, 102).color, Shade(190, 98, 16).color]), startPoint: CGPoint(x: b.minX, y: b.minY), endPoint: CGPoint(x: b.minX, y: b.maxY)))
        let inner = Path(CGRect(x: b.minX + 3, y: b.minY + 3, width: b.width + round * 0.3 - 3, height: b.height - 6))
        c.fill(inner, with: .color(Shade(34, 18, 16).color.opacity(0.94)))
        GlassWindow.leads(band, wide: 2.8, &c)
    }
}

// MARK: - Cutting the glass

/// One shape as pieces of glass in lead, worked out once, from its own corner, so that it is the same wherever it is moved to.
final class GlassWindow {
    /// One piece of glass. `t`: where it lies on the way from the first color to the second. `turn`: which way its streaks run. `tint`: a color of its own.
    struct Pane { var edge: [CGPoint], t = 0.0, turn = 0.0, tint: Shade? = nil }
    struct Plan { var panes: [Pane] = [], lines: [[CGPoint]] = [], joints: [CGPoint] = [] }

    static let lead = Shade(17, 16, 20), stone: CGFloat = 4
    let size: CGSize
    private let outline: [CGPoint], area: Path, inner: Path, joints: Path, edge: CGFloat, came: CGFloat
    private let plan: Plan
    private let glass: Image?, glow: Image?
    static let reach: CGFloat = 9
    /// How far a strip reaches over the line it follows.
    private let out: CGFloat

    private init(outline: [CGPoint], plan: Plan, tint: Shade, second: Shade?, scale: CGFloat, dice: GlassDice, size: CGSize, edge: CGFloat, came: CGFloat, area: Path? = nil, out: CGFloat = 0) {
        self.out = out
        (self.outline, self.plan, self.size, self.edge, self.came) = (outline, plan, size, edge, came)
        self.area = area ?? ArtStroke.path(outline, closed: true)
        inner = Path { p in for l in plan.lines { p.addLines(l) } }
        joints = Path { p in for (i, j) in plan.joints.enumerated() { let r = came * (0.66 + 0.24 * dice.roll(i, 90)); p.addEllipse(in: CGRect(x: j.x - r, y: j.y - r * 0.9, width: r * 2, height: r * 1.8)) } }
        let made = GlassKiln.fire(plan, inner: inner, area: self.area, size: size, tint: tint, second: second, scale: scale, dice: dice, edge: edge, came: came)
        (glass, glow) = (made.glass.map { Image(decorative: $0, scale: 1) }, made.glow.map { Image(decorative: $0, scale: 1) })
    }

    // MARK: Kept

    private struct Key: Hashable { let shape: [Int32], paint: Paint, form: Int, sharp: Int }
    private static var known: [Key: (work: GlassWindow, used: Int)] = [:], clock = 0, weight = 0
    /// About so many pixels of glass are kept: 60 MB.
    private static let most = 15_000_000
    private var pixels = 0

    /// Worked out when it is first asked for, and kept, as a stroke that is being drawn asks for each frame. Everything here is on the main actor, so no lock is needed.
    static func of(_ s: ArtStroke, scale: CGFloat) -> GlassWindow {
        let o = s.bounds, corners = s.isFilled && !s.item.text.isEmpty ? s.way : s.corners
        // A small picture needs no fine glass; the largest pieces are soft enough for less.
        let sharp = scale <= 1.01 ? 1 : scale <= 2.01 || o.width * o.height > 60_000 ? 2 : 3
        let form = (s.isFilled ? 1 : 0) + (s.isSmooth ? 2 : 0) + (s.isArrow ? 4 : 0) + (s.item.text.isEmpty ? 0 : 8)
        let key = Key(shape: corners.flatMap { [Int32((($0.x - o.minX) * 20).rounded()), Int32((($0.y - o.minY) * 20).rounded())] }, paint: s.paint, form: form, sharp: sharp)
        clock += 1
        if let k = known[key] { known[key]!.used = clock; return k.work }
        let new = make(s, sharp: CGFloat(sharp), dice: GlassDice(key.shape.reduce(Int(s.paint.tint)) { ($0 &* 31) &+ Int($1) }))
        new.pixels = Int(o.width * o.height) * sharp * sharp
        weight += new.pixels
        known[key] = (new, clock)
        while weight > most || known.count > 900, let old = known.min(by: { $0.value.used < $1.value.used }), old.value.work !== new { weight -= old.value.work.pixels; known[old.key] = nil }
        return new
    }

    private static func make(_ s: ArtStroke, sharp: CGFloat, dice: GlassDice) -> GlassWindow {
        let o = s.bounds.origin, way = s.way.map { CGPoint(x: $0.x - o.x, y: $0.y - o.y) }, size = s.bounds.size, second = s.paint.other.map { Shade(hex: $0) }
        if !s.isFilled {
            // An open line is a strip of glass between two leads, cut across, or with a head an arrow of glass.
            let wide = max(3, min(60, s.size > 0 ? s.size * 0.6 : s.isArrow ? 11 : 4)), out = wide * (s.isArrow ? 1.3 : 0.6) + 1, moved = way.map { CGPoint(x: $0.x + out, y: $0.y + out) }, strip = GlassCutter.strip(moved, wide: wide, isArrow: s.isArrow, dice)
            return GlassWindow(outline: strip.outline, plan: strip.plan, tint: s.tint, second: second, scale: sharp, dice: dice, size: CGSize(width: size.width + 2 * out, height: size.height + 2 * out), edge: min(2.4, 1.1 + wide * 0.08), came: min(1.6, 0.8 + wide * 0.05), out: out)
        }
        let least = min(size.width, size.height), cut = GlassCutter(way: way, size: size, piece: s.size * 0.6, dice: dice, isUpright: s.manner == "folds")
        let plan = cut.plan(s.item.text.isEmpty ? s.manner : "whole")
        return GlassWindow(outline: way, plan: plan, tint: s.tint, second: second, scale: sharp, dice: dice, size: size, edge: max(1.2, min(3.4, 1.3 + least * 0.018)), came: max(0.9, min(1.9, 0.8 + cut.piece * 0.032)))
    }

    /// Long panes and jewels in turn all around the page, and in the upper corners the stone lace that makes an arch of it.
    static func border(_ size: CGSize) -> GlassWindow {
        let a = CGRect(origin: .zero, size: size).insetBy(dx: stone, dy: stone), wide: CGFloat = 10, b = a.insetBy(dx: wide, dy: wide), dice = GlassDice(77)
        var plan = Plan()
        let red = Shade(206, 14, 40), blue = Shade(20, 58, 206), green = Shade(8, 140, 70), gold = Shade(255, 190, 44), white = Shade(246, 240, 220)
        func ring(_ m: CGPoint, _ h: CGFloat, _ tint: Shade) {
            let e = (0..<20).map { let v = Double($0) / 20 * 2 * .pi; return CGPoint(x: m.x + h * cos(v), y: m.y + h * sin(v)) }
            plan.panes.append(Pane(edge: e, tint: tint)); plan.lines.append(e + [e[0]])
        }
        func block(_ r: CGRect, _ tint: Shade, _ gem: Shade?) {
            plan.panes.append(Pane(edge: Repeat.corners(r), turn: r.width > r.height ? 0 : .pi / 2, tint: tint))
            plan.lines.append(Repeat.corners(r) + [r.origin])
            if let gem { ring(CGPoint(x: r.midX, y: r.midY), 3.1, gem) }
        }
        // From the middle of a side the pattern is the same to both ends.
        func run(_ n: Int, _ long: CGFloat, _ place: (CGFloat, CGFloat) -> CGRect) {
            let gem = wide, each = (long - gem * CGFloat(n - 1)) / CGFloat(n)
            for i in 0..<n {
                block(place(CGFloat(i) * (each + gem), each), (i - n / 2) % 2 == 0 ? red : green, nil)
                if i < n - 1 { block(place(CGFloat(i) * (each + gem) + each, gem), blue, i % 2 == 0 ? gold : white) }
            }
        }
        run(15, b.width) { CGRect(x: b.minX + $0, y: a.minY, width: $1, height: wide) }
        run(15, b.width) { CGRect(x: b.minX + $0, y: b.maxY, width: $1, height: wide) }
        run(9, b.height) { CGRect(x: a.minX, y: b.minY + $0, width: wide, height: $1) }
        run(9, b.height) { CGRect(x: b.maxX, y: b.minY + $0, width: wide, height: $1) }
        for p in [a.origin, CGPoint(x: b.maxX, y: a.minY), CGPoint(x: a.minX, y: b.maxY), CGPoint(x: b.maxX, y: b.maxY)] { block(CGRect(origin: p, size: CGSize(width: wide, height: wide)), blue, white) }
        var whole = Path { $0.addRect(a); $0.addRect(b) }
        for isLeft in [true, false] {
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: isLeft ? b.minX + x : b.maxX - x, y: b.minY + y) }
            let bow = (0...16).map { let t = CGFloat($0) / 16, q = 1 - t; return at(118 * t * t + 2 * t * q * 22, 50 * q * q + 2 * t * q * 5) }
            whole.addPath(ArtStroke.path([at(0, 0)] + bow, closed: true))
            let cut = (5, 10), m = at(12.5, 11)
            plan.panes.append(Pane(edge: [at(0, 0), at(0, 50)] + bow[0...cut.0] + [m], turn: 1.2, tint: Shade(116, 40, 190)))
            plan.panes.append(Pane(edge: [at(0, 0), m] + bow[cut.0...cut.1] + [at(32, 0)], turn: 0.7, tint: blue))
            plan.panes.append(Pane(edge: [at(32, 0)] + bow[cut.1...16], turn: 0.1, tint: Shade(116, 40, 190)))
            func from(_ p: CGPoint) -> [CGPoint] { let d = hypot(p.x - m.x, p.y - m.y); return [CGPoint(x: m.x + (p.x - m.x) * 7.4 / d, y: m.y + (p.y - m.y) * 7.4 / d), p] }
            plan.lines += [from(bow[cut.0]), from(at(0, 24)), from(at(32, 0)), [at(32, 0), bow[cut.1]]]
            ring(m, 7.4, gold); ring(m, 3.4, red)
        }
        return GlassWindow(outline: Repeat.corners(b), plan: plan, tint: blue, second: nil, scale: 2, dice: dice, size: size, edge: 2.4, came: 1.2, area: whole)
    }

    // MARK: Seen

    /// Came: dark lead, duller where it bends away, with a thin light along one side.
    static func leads(_ p: Path, wide: CGFloat, _ c: inout GraphicsContext) {
        let round = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
        c.stroke(p, with: .color(lead.color), style: round(wide))
        c.stroke(p, with: .color(Shade(36, 37, 43).color), style: round(wide * 0.4))
        c.stroke(p.offsetBy(dx: -wide * 0.13, dy: -wide * 0.15), with: .color(Shade(150, 154, 164).color.opacity(0.5)), style: round(wide * 0.12))
    }

    /// First the line of the shape is laid in lead, then piece after piece of glass is put in and lights up, at last the joints are soldered.
    func draw(at o: CGPoint, drawn: Double, _ c: inout GraphicsContext) {
        c.translateBy(x: o.x - out, y: o.y - out)
        let page = CGRect(origin: .zero, size: size), big = drawn < 1 ? min(1, drawn / 0.35) : 1
        let halo = CGRect(x: -Self.reach, y: -Self.reach, width: size.width + 2 * Self.reach, height: size.height + 2 * Self.reach)
        if drawn >= 1 {
            c.drawLayer { l in
                l.clip(to: area, style: FillStyle(eoFill: true))
                if let glass { l.draw(glass, in: page) }
                Self.leads(inner, wide: came, &l)
                l.fill(joints, with: .color(Shade(50, 51, 58).color))
                l.fill(joints.offsetBy(dx: -came * 0.2, dy: -came * 0.22), with: .color(Shade(150, 154, 162).color.opacity(0.22)))
            }
            Self.leads(area, wide: edge, &c)
            if let glow { c.blendMode = .screen; c.draw(glow, in: halo) }
            return
        }
        let now = max(0, drawn - 0.25) / 0.75 * (Double(plan.panes.count) + 1.5)
        if now > 0, let glass {
            c.drawLayer { l in
                l.clip(to: area, style: FillStyle(eoFill: true))
                let there = Path { p in for (i, pane) in plan.panes.enumerated() where now - Double(i) >= 1.5 { p.addLines(pane.edge); p.closeSubpath() } }
                l.drawLayer { g in g.clip(to: there); g.draw(glass, in: page); Self.leads(inner, wide: came, &g) }
                for (i, pane) in plan.panes.enumerated() where now > Double(i) && now - Double(i) < 1.5 {
                    // It is cold and dark until the light falls through it.
                    let p = ArtStroke.path(pane.edge, closed: true)
                    l.drawLayer { g in g.clip(to: p); g.opacity = 0.35 + 0.65 * (now - Double(i)) / 1.5; g.draw(glass, in: page) }
                    l.stroke(p, with: .color(Self.lead.color), lineWidth: came)
                }
            }
        }
        Self.leads(big < 1 ? area.trimmedPath(from: 0, to: big) : area, wide: edge, &c)
    }
    func hand(_ drawn: Double) -> CGPoint? {
        if drawn < 0.3 || plan.panes.isEmpty { return ArtStroke.first(drawn / 0.35, of: outline + outline.prefix(1)).last.map { CGPoint(x: $0.x - out, y: $0.y - out) } }
        let i = min(plan.panes.count - 1, Int(max(0, drawn - 0.25) / 0.75 * (Double(plan.panes.count) + 1.5))), e = plan.panes[i].edge
        let m = e.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x / CGFloat(e.count), y: $0.y + $1.y / CGFloat(e.count)) }
        return CGPoint(x: min(size.width, max(0, m.x)) - out, y: min(size.height, max(0, m.y)) - out)
    }
    var count: Int { plan.panes.count }
}

/// The same chances for the same shape, from 0 to 1.
nonisolated struct GlassDice {
    let seed: Int
    init(_ seed: Int) { self.seed = seed }
    func roll(_ i: Int, _ k: Int = 0) -> Double {
        var h = UInt64(bitPattern: Int64(i &* 374_761_393 &+ k &* 668_265_263 &+ seed &* 1_442_695_041)) &+ 0x9E37_79B9_7F4A_7C15
        h = (h ^ (h >> 30)) &* 0xBF58_476D_1CE4_E5B9; h = (h ^ (h >> 27)) &* 0x94D0_49BB_1331_11EB; h ^= h >> 31
        return Double(h >> 11) / Double(1 << 53)
    }
    /// From -1 to 1.
    func off(_ i: Int, _ k: Int = 0) -> Double { roll(i, k) * 2 - 1 }
}

/// Decides where the glass is cut: along the form, around its middle, in scales.
struct GlassCutter {
    let way: [CGPoint], size: CGSize, dice: GlassDice
    /// How large a piece is, in points.
    let piece: CGFloat
    private let middle: CGPoint, axis: Double, long: CGFloat, thick: CGFloat

    init(way: [CGPoint], size: CGSize, piece wanted: CGFloat, dice: GlassDice, isUpright: Bool = false) {
        (self.way, self.size, self.dice) = (way, size, dice)
        let edge = ArtStroke.even(way, step: max(1.5, (size.width + size.height) / 120), closed: true), n = CGFloat(max(1, edge.count))
        // Its real area and the way it lies.
        var area: CGFloat = 0
        for (i, a) in way.enumerated() { let b = way[(i + 1) % way.count]; area += a.x * b.y - b.x * a.y }
        area = max(4, abs(area) / 2)
        let m = edge.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x / n, y: $0.y + $1.y / n) }
        var xx: CGFloat = 0, yy: CGFloat = 0, xy: CGFloat = 0
        for p in edge { let x = p.x - m.x, y = p.y - m.y; xx += x * x; yy += y * y; xy += x * y }
        let spread = hypot(xx - yy, 2 * xy), high = (xx + yy + spread) / 2, low = max(0.001, (xx + yy - spread) / 2)
        var a = Double(atan2(2 * xy, xx - yy)) / 2
        // What is nearly round, level or upright is cut level or upright.
        if high / low < 1.5 { a = 0 } else if abs(a) < 0.2 { a = 0 } else if abs(abs(a) - .pi / 2) < 0.2 { a = .pi / 2 }
        // The folds of a dress hang down, however wide it is.
        if isUpright { a = .pi / 2 }
        (middle, axis) = (m, a)
        let u = way.map { ($0.x - m.x) * cos(a) + ($0.y - m.y) * sin(a) }
        long = max(1, (u.max() ?? 1) - (u.min() ?? 0)); thick = area / long
        // Never so many that nothing is seen of them, and on a large page a few hundred.
        let usual = max(9, min(46, area.squareRoot() / 4.6))
        piece = max(wanted > 0 ? wanted : usual, 6, (area / 330).squareRoot())
    }

    private func on(_ u: CGFloat, _ v: CGFloat) -> CGPoint { CGPoint(x: middle.x + u * cos(axis) - v * sin(axis), y: middle.y + u * sin(axis) + v * cos(axis)) }

    func plan(_ manner: String) -> GlassWindow.Plan {
        let isSmall = min(size.width, size.height) < 13 || size.width * size.height < 330
        guard !isSmall || manner == "radial" && min(size.width, size.height) > 10 else { return whole }
        let out: GlassWindow.Plan = switch manner {
        case "along": bands(count: max(2, min(16, Int((thick / piece).rounded()))), length: piece * 2.7)
        case "folds": bands(count: max(3, min(16, Int((thick / piece * 1.15).rounded()))), length: piece * 3.2)
        case "across": bands(count: thick > piece * 1.9 ? 2 : 1, length: piece, bulge: 0.32)
        case "radial": rings
        case "scales": scales(isLeaf: false)
        case "leaves": scales(isLeaf: true)
        case "leaf": bands(count: 2, length: piece, bulge: -0.75, isEven: true)
        case "diamond": lattice
        case "whole": whole
        default: quarry
        }
        return out.panes.isEmpty ? whole : out
    }
    private var whole: GlassWindow.Plan { GlassWindow.Plan(panes: [GlassWindow.Pane(edge: Repeat.corners(CGRect(origin: .zero, size: size).insetBy(dx: -3, dy: -3)), t: 0.35, turn: axis + dice.off(3) * 0.4)]) }

    /// How far the shape reaches to both sides of its own line, at even places along it.
    private var spans: (from: CGFloat, step: CGFloat, low: [CGFloat], high: [CGFloat]) {
        let q = way.map { p in CGPoint(x: (p.x - middle.x) * cos(axis) + (p.y - middle.y) * sin(axis), y: -(p.x - middle.x) * sin(axis) + (p.y - middle.y) * cos(axis)) }
        let from = q.map(\.x).min() ?? 0, n = max(8, min(120, Int(long / 4))), step = long / CGFloat(n)
        var low: [CGFloat] = [], high: [CGFloat] = []
        for i in 0...n {
            let u = from + min(long - 0.05, max(0.05, CGFloat(i) * step))
            var a = CGFloat.infinity, b = -CGFloat.infinity
            for (k, p) in q.enumerated() { let r = q[(k + 1) % q.count]; if (p.x > u) != (r.x > u) { let v = p.y + (r.y - p.y) * (u - p.x) / (r.x - p.x); a = min(a, v); b = max(b, v) } }
            low.append(a < b ? a : low.last ?? 0); high.append(a < b ? b : high.last ?? 0)
        }
        // At a round end they run on to the edge instead of closing in on one another.
        let end = max(1, n / 7)
        for i in 0..<end { low[i] = min(low[i], low[end]); high[i] = max(high[i], high[end]); low[n - i] = min(low[n - i], low[n - end]); high[n - i] = max(high[n - i], high[n - end]) }
        // The courses follow the form in calm curves, not every corner of it.
        for _ in 0..<max(3, n / 5) { for i in 1..<n { low[i] = (low[i - 1] + 2 * low[i] + low[i + 1]) / 4; high[i] = (high[i - 1] + 2 * high[i] + high[i + 1]) / 4 } }
        return (from, step, low, high)
    }

    /// Long pieces that run with the form, one course over the other, or with one course the cuts across a limb. `bulge`: how far the cuts bend, seen from the middle.
    private func bands(count: Int, length: CGFloat, bulge: CGFloat = 0, isEven: Bool = false) -> GlassWindow.Plan {
        let s = spans, n = count, wave = n > 2 ? thick / CGFloat(n) * 0.26 : n == 2 && bulge == 0 ? thick * 0.05 : 0, beat = Double(max(40, length * 1.9))
        var plan = GlassWindow.Plan()
        func v(_ t: CGFloat, _ u: CGFloat, _ j: Int) -> CGFloat {
            let at = min(CGFloat(s.low.count - 1) - 0.001, max(0, (u - s.from) / s.step)), i = Int(at), f = at - CGFloat(i)
            let a = s.low[i] + (s.low[i + 1] - s.low[i]) * f, b = s.high[i] + (s.high[i + 1] - s.high[i]) * f
            if t <= 0 { return a - max(6, thick * 0.3) }
            if t >= 1 { return b + max(6, thick * 0.3) }
            return a + (b - a) * t + wave * CGFloat(sin(Double(u) / beat * 2 * .pi + dice.roll(j, 1) * 6.3) + 0.5 * sin(Double(u) / beat * 4.7 + dice.roll(j, 2) * 6.3)) * min(1, (b - a) / max(1, thick))
        }
        let share = (0...n).map { j in j == 0 ? 0 : j == n ? 1 : (CGFloat(j) + (n > 2 ? CGFloat(dice.off(j, 3)) * 0.2 : 0)) / CGFloat(n) }
        let to = s.from + long
        for j in 1..<max(1, n) where n > 1 {
            // Where the form is too thin for the courses they run together.
            var run: [CGPoint] = []
            for u in stride(from: s.from, through: to, by: max(2, s.step)) {
                let room = (v(1, u, 0) - v(0, u, 0) - 2 * max(6, thick * 0.3)) / CGFloat(n)
                if room > 4.5 { run.append(on(u, v(share[j], u, j))) } else { if run.count > 1 { plan.lines.append(run) }; run = [] }
            }
            if run.count > 1 { plan.lines.append(run) }
        }
        for j in 0..<n {
            func lean(_ t: CGFloat) -> CGFloat { bulge * thick * (n == 1 ? (1 - pow(2 * t - 1, 2)) * 0.5 : (0.5 - abs(t - 0.5))) }
            var cuts = [s.from - thick - 8], u = s.from + length * (isEven ? 0.55 : 0.25 + 0.75 * CGFloat(dice.roll(j, 5))), k = 0
            while u < to + thick { cuts.append(u); u += length * (isEven ? 1 : 0.68 + 0.64 * CGFloat(dice.roll(j * 97 + k, 6))); k += 1 }
            cuts.append(to + thick + 8)
            func cut(_ i: Int) -> [CGPoint] {
                let slant = isEven || bulge != 0 ? 0 : CGFloat(dice.off(j * 89 + i, 7)) * piece * 0.35
                return (0...6).map { m in
                    let f = CGFloat(m) / 6, t = share[j] + (share[j + 1] - share[j]) * f, u = cuts[i] + lean(t) + slant * (f - 0.5), a = v(share[j], u, j), b = v(share[j + 1], u, j + 1)
                    return on(u, a + (b - a) * f)
                }
            }
            func course(_ line: Int, _ a: CGPoint, _ b: CGPoint) -> [CGPoint] {
                let ua = (a.x - middle.x) * cos(axis) + (a.y - middle.y) * sin(axis), ub = (b.x - middle.x) * cos(axis) + (b.y - middle.y) * sin(axis), k = max(1, Int(abs(ub - ua) / 5))
                return (1..<max(2, k)).map { let u = ua + (ub - ua) * CGFloat($0) / CGFloat(max(2, k)); return on(u, v(share[line], u, line)) }
            }
            var last = cut(0)
            for i in 1..<cuts.count {
                let next = cut(i), t = n > 1 && !isEven ? (Double(j) + 0.5) / Double(n) : (Double(i) - 0.5) / Double(cuts.count - 1)
                plan.panes.append(GlassWindow.Pane(edge: last + course(j + 1, last[6], next[6]) + next.reversed() + course(j, next[0], last[0]), t: t, turn: axis + (bulge == 0 ? 0 : .pi / 2)))
                if i < cuts.count - 1, hypot(next[0].x - next[6].x, next[0].y - next[6].y) > 4 { plan.lines.append(next); plan.joints += [next[0], next[6]] }
                last = next
            }
        }
        return plan
    }

    /// Four-cornered pieces of many sizes in uneven rows, a few of them cut once more from corner to corner.
    private var quarry: GlassWindow.Plan {
        let across = max(1, Int((size.width / piece / 1.12).rounded())), down = max(1, Int((size.height / piece / 0.9).rounded())), w = size.width / CGFloat(across), h = size.height / CGFloat(down)
        var plan = GlassWindow.Plan(), shift: [CGFloat] = [CGFloat(dice.roll(0, 8)) * 0.5]
        // Each row stands a little to the side of the one above, or right under it, never twice to the same side for long.
        for y in 1...(down + 1) { let last = shift[y - 1]; shift.append(last + (last > 0.5 ? -0.5 : last < -0.4 ? 0.5 : (dice.roll(y, 9) * 3).rounded(.down) / 2 - 0.5)) }
        func corner(_ x: Int, _ y: Int) -> CGPoint {
            let i = y * 211 + x
            return CGPoint(x: (CGFloat(x) + shift[y] + 0.3 * CGFloat(dice.off(i, 1))) * w, y: (CGFloat(y) + (y == 0 || y == down ? 0 : 0.32 * CGFloat(dice.off(i, 2)))) * h + (y == 0 ? -4 : y == down ? 4 : 0))
        }
        // No cut by hand is quite straight.
        func cut(_ a: CGPoint, _ b: CGPoint, _ i: Int, _ k: Int) -> [CGPoint] {
            let bow = CGFloat(dice.off(i, k)) * 0.09, m = CGPoint(x: (a.x + b.x) / 2 - (b.y - a.y) * bow, y: (a.y + b.y) / 2 + (b.x - a.x) * bow)
            return (0...6).map { let t = CGFloat($0) / 6, p = (1 - t) * (1 - t), q = 2 * t * (1 - t) * 1, z = t * t; return CGPoint(x: a.x * p + (2 * m.x - (a.x + b.x) / 2) * q + b.x * z, y: a.y * p + (2 * m.y - (a.y + b.y) / 2) * q + b.y * z) }
        }
        for y in 0..<down { for x in -2...(across + 1) {
            let a = corner(x, y), b = corner(x + 1, y), c = corner(x + 1, y + 1), d = corner(x, y + 1), i = y * 211 + x
            guard max(b.x, c.x) > 0, min(a.x, d.x) < size.width else { continue }
            let t = (Double(y) + 0.5) / Double(down), turn = dice.off(i, 4) * 0.5, top = cut(a, b, i, 20), left = cut(a, d, i, 21), right = cut(b, c, i + 1, 21), low = cut(d, c, i + 211, 20)
            if dice.roll(i, 5) < 0.24 {
                let isUp = hypot(a.x - c.x, a.y - c.y) < hypot(b.x - d.x, b.y - d.y), over = isUp ? cut(a, c, i, 22) : cut(b, d, i, 22)
                plan.panes += (isUp ? [top + right + over.reversed(), over + low.reversed() + left.reversed()] : [top + over + left.reversed(), right + low.reversed() + over.reversed()]).map { GlassWindow.Pane(edge: $0, t: t, turn: turn) }
                plan.lines.append(over)
            } else { plan.panes.append(GlassWindow.Pane(edge: top + right + low.reversed() + left.reversed(), t: t, turn: turn)) }
            if y > 0 { plan.lines.append(top) }
            plan.lines.append(left); plan.joints.append(a)
        } }
        return plan
    }

    /// Around the middle, as around the sun, a flower or a head: rays, cut into rings.
    private var rings: GlassWindow.Plan {
        var plan = GlassWindow.Plan()
        let box = CGPoint(x: size.width / 2, y: size.height / 2), c = CGPoint(x: (middle.x + box.x) / 2, y: (middle.y + box.y) / 2), far = way.map { hypot($0.x - c.x, $0.y - c.y) }.max() ?? 1
        func reach(_ a: Double) -> CGFloat {
            let d = CGPoint(x: cos(a), y: sin(a))
            var best: CGFloat = 0
            for (i, p) in way.enumerated() {
                let q = way[(i + 1) % way.count], e = CGPoint(x: q.x - p.x, y: q.y - p.y), z = d.x * e.y - d.y * e.x
                guard abs(z) > 0.0001 else { continue }
                let r = ((p.x - c.x) * e.y - (p.y - c.y) * e.x) / z, k = ((p.x - c.x) * d.y - (p.y - c.y) * d.x) / z
                if r > 0, k >= 0, k <= 1 { best = max(best, r) }
            }
            return best > 0 ? best : far
        }
        let mean = (size.width + size.height) / 4, rings = max(1, min(8, Int((mean / piece / 1.25).rounded()))), rays = max(6, min(48, Int((2 * .pi * mean * 0.62 / piece / 2).rounded()) * 2)), steps = 4
        // An open middle for a large one, so that the rays do not run into a black knot of lead.
        let hub: CGFloat = max(0.16, min(0.5, 0.9 * CGFloat(rays) * 0.55 / mean)), all = rays * steps, r = (0..<all).map { reach((Double($0) / Double(steps) - 0.25) / Double(rays) * 2 * .pi) }
        func at(_ i: Int, _ f: CGFloat) -> CGPoint { let i = (i % all + all) % all, a = (Double(i) / Double(steps) - 0.25) / Double(rays) * 2 * .pi, d = f >= 1 ? r[i] + 5 : r[i] * f; return CGPoint(x: c.x + d * cos(a), y: c.y + d * sin(a)) }
        plan.panes.append(GlassWindow.Pane(edge: (0..<all).map { at($0, hub) }, t: 0))
        plan.lines.append((0...all).map { at($0, hub) })
        for k in 0..<rings {
            let a = hub + (1 - hub) * CGFloat(k) / CGFloat(rings), b = hub + (1 - hub) * CGFloat(k + 1) / CGFloat(rings), shift = k % 2 == 0 ? 0 : steps / 2
            for i in 0..<rays {
                let from = i * steps + shift, edge = (0...steps).map { at(from + $0, a) } + (0...steps).reversed().map { at(from + $0, b) }
                plan.panes.append(GlassWindow.Pane(edge: edge, t: (Double(k) + 1) / Double(rings), turn: (Double(from) / Double(steps) + 0.25) / Double(rays) * 2 * .pi))
                plan.lines.append([at(from, a), at(from, b)]); plan.joints += [at(from, a), at(from, b)]
            }
            if k < rings - 1 { plan.lines.append((0...all).map { at($0, b) }) }
        }
        return plan
    }

    /// Feathers, fish scales, roof tiles and full trees: round pieces that hang over each other.
    private func scales(isLeaf: Bool) -> GlassWindow.Plan {
        var plan = GlassWindow.Plan()
        // Leaves are pointed, hang out from the top of the crown to its sides, and none is like the next.
        func bent(_ p: CGPoint) -> CGPoint {
            guard isLeaf else { return p }
            let x = (p.x - size.width / 2) / max(1, size.width / 2), y = p.y / max(1, size.height), sway = Double(piece)
            return CGPoint(x: p.x * 1 + x * y * size.width * 0.16 + piece * 0.24 * CGFloat(sin(Double(p.y) / sway * 2.1 + Double(p.x) / sway * 0.7) + 0.6 * sin(Double(p.x) / sway * 1.9 + 1)),
                           y: p.y - abs(x * x) * piece * (0.9 - y * 0.6) + piece * 0.22 * CGFloat(sin(Double(p.x) / sway * 2.6) + 0.6 * sin(Double(p.x) / sway * 1.3 + Double(p.y) / sway * 1.7)))
        }
        let w = piece * (isLeaf ? 0.86 : 1.15), h = piece * (isLeaf ? 0.95 : 0.86), down = Int(size.height / h) + 2, across = Int(size.width / w) + 2
        for y in 0..<(down + 2) { for x in -1...(across + 1) {
            let m = CGPoint(x: (CGFloat(x) - (y % 2 == 0 ? 0 : 0.5)) * w, y: (CGFloat(y) - 0.7) * h)
            func bow(_ c: CGPoint, _ from: Double, _ to: Double) -> [CGPoint] { (0...9).map { let a = from + (to - from) * Double($0) / 9; return bent(CGPoint(x: c.x + w / 2 * (isLeaf ? cos(a) * (1 - 0.22 * sin(a)) : cos(a)), y: c.y + h * (isLeaf ? pow(sin(a), 1.7) * 0.72 + 0.28 * sin(a) : sin(a)))) } }
            let own = bow(m, 0, .pi), up = CGPoint(x: m.x, y: m.y - h)
            guard m.x > -w, m.x < size.width + w else { continue }
            plan.panes.append(GlassWindow.Pane(edge: own + bow(CGPoint(x: up.x - w / 2, y: up.y), .pi / 2, 0) + bow(CGPoint(x: up.x + w / 2, y: up.y), .pi, .pi / 2), t: (Double(y) + 0.5) / Double(down), turn: .pi / 2 + (isLeaf ? dice.off(y * 97 + x, 4) * 0.3 : 0)))
            plan.lines.append(own); if !isLeaf { plan.joints.append(own[0]) }
        } }
        return plan
    }

    /// The plain diamonds of a house window.
    private var lattice: GlassWindow.Plan {
        var plan = GlassWindow.Plan()
        let w = piece, h = piece * 1.35, down = Int(size.height / h * 2) + 2, across = Int(size.width / w) + 2, x0 = size.width / 2 - CGFloat(across / 2) * w
        for y in 0..<down { for x in -1...across {
            let m = CGPoint(x: x0 + (CGFloat(x) + (y % 2 == 0 ? 0 : 0.5)) * w, y: CGFloat(y) * h / 2), up = CGPoint(x: m.x, y: m.y - h / 2), right = CGPoint(x: m.x + w / 2, y: m.y), low = CGPoint(x: m.x, y: m.y + h / 2), left = CGPoint(x: m.x - w / 2, y: m.y)
            guard right.x > 0, left.x < size.width else { continue }
            plan.panes.append(GlassWindow.Pane(edge: [up, right, low, left], t: (Double(y) + 0.5) / Double(down), turn: 0.6))
            plan.lines += [[left, up], [up, right]]; plan.joints.append(up)
        } }
        return plan
    }

    /// A band of glass along a line, cut across, and the arrow.
    static func strip(_ way: [CGPoint], wide: CGFloat, isArrow: Bool, _ dice: GlassDice) -> (outline: [CGPoint], plan: GlassWindow.Plan) {
        var p = ArtStroke.even(way, step: 2)
        guard p.count > 1, let end = way.last else { return (way, GlassWindow.Plan()) }
        if hypot(p.last!.x - end.x, p.last!.y - end.y) > 0.3 { p.append(end) }
        let head = isArrow ? min(wide * 1.5, CGFloat(p.count) * 0.9) : 0, body = max(2, p.count - Int(head / 2)), h = wide / 2 * (isArrow ? 0.72 : 1)
        func side(_ i: Int, _ far: CGFloat) -> CGPoint { let a = p[max(0, i - 2)], b = p[min(p.count - 1, i + 2)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)); return CGPoint(x: p[i].x - (b.y - a.y) / d * far, y: p[i].y + (b.x - a.x) / d * far) }
        let left = (0..<body).map { side($0, h) }, right = (0..<body).map { side($0, -h) }, neck = body - 1, wing = isArrow ? [side(neck, h * 2.3), end, side(neck, -h * 2.3)] : []
        var plan = GlassWindow.Plan(), last = 0, k = 0
        let each = max(5, Int(wide * 1.3))
        while last < neck {
            var next = last + Int(CGFloat(each) * (0.8 + 0.5 * CGFloat(dice.roll(k, 8))))
            if neck - next < each / 2 { next = neck }
            let a = plan.panes.isEmpty ? 0 : last
            plan.panes.append(GlassWindow.Pane(edge: Array(left[a...next]) + right[a...next].reversed(), t: Double(k) * Double(each) / Double(max(1, neck)), turn: atan2(p[next].y - p[last].y, p[next].x - p[last].x)))
            if next < neck || isArrow { plan.lines.append([left[next], right[next]]) }
            (last, k) = (next, k + 1)
        }
        if isArrow { plan.panes.append(GlassWindow.Pane(edge: wing, t: 1, turn: atan2(end.y - p[neck].y, end.x - p[neck].x))) }
        return (left + wing + right.reversed(), plan)
    }
}

// MARK: - The light in the glass

/// Works out the picture of the glass, pixel by pixel: bright in the middle of a pane and deep beside the lead, with streaks, ripples and seeds.
enum GlassKiln {
    static let side = 512
    /// Streaks and ripples that run to the right, in -1 to 1, and soft clouds. Both go on without a seam.
    static let streaks: [Float] = field { x, y in
        let bend = wave(x, y, 3, 4, 1) * 0.045
        return wave(x, y + bend, 3, 34, 2) * 0.6 + wave(x, y + bend, 9, 80, 3) * 0.3 + wave(x, y, 26, 44, 4) * 0.24
    }
    /// Cast glass: soft bright veins between shallow hollows, as on the ground of a clear brook.
    static let hollows: [Float] = field { x, y in
        let a = x + wave(x, y, 9, 9, 8) * 0.035, b = y + wave(x, y, 9, 9, 9) * 0.035, one = 1 - abs(wave(a, b, 19, 23, 10)), two = 1 - abs(wave(a, b, 41, 37, 11))
        return one * one * one * 0.9 + two * two * 0.4 - 0.55
    }
    static let clouds: [Float] = field { x, y in wave(x + wave(x, y, 4, 4, 5) * 0.08, y, 5, 7, 6) * 0.75 + wave(x, y, 13, 15, 7) * 0.3 }
    /// Seeds: the little bubbles of old glass, each a bright bow and a dark one.
    static let seeds: [Float] = {
        var out = [Float](repeating: 0, count: side * side)
        let dice = GlassDice(5)
        for i in 0..<34 {
            let cx = Int(dice.roll(i, 1) * 512), cy = Int(dice.roll(i, 2) * 512), r = 1.6 + 2.4 * dice.roll(i, 3) * dice.roll(i, 4), n = Int(r * 3) + 2
            for y in -n...n { for x in -n...n {
                let d = hypot(Double(x) / 1.7, Double(y)) / r, ring = max(0, 1 - abs(d - 0.8) * 2.4)
                guard d < 1.4 else { continue }
                out[((cy + y) & 511) * side + ((cx + x) & 511)] += Float(ring * (y < 0 ? -0.55 : 0.8) + max(0, 0.5 - d) * 0.7)
            } }
        }
        return out
    }()
    private static func field(_ f: @Sendable (Float, Float) -> Float) -> [Float] {
        var out = [Float](repeating: 0, count: side * side)
        for y in 0..<side { for x in 0..<side { out[y * side + x] = f(Float(x) / Float(side), Float(y) / Float(side)) } }
        return out
    }
    /// Smooth noise with so many waves across and down the field, from -1 to 1.
    private nonisolated static func wave(_ x: Float, _ y: Float, _ nx: Int, _ ny: Int, _ k: Int) -> Float {
        let u = x * Float(nx), v = y * Float(ny), i = Int(u.rounded(.down)), j = Int(v.rounded(.down)), f = u - Float(i), g = v - Float(j), a = f * f * (3 - 2 * f), b = g * g * (3 - 2 * g)
        func at(_ i: Int, _ j: Int) -> Float { var h = UInt32(truncatingIfNeeded: ((i % nx + nx) % nx) &* 73_856_093 ^ ((j % ny + ny) % ny) &* 19_349_663 ^ k &* 83_492_791); h ^= h >> 13; h = h &* 1_274_126_177; h ^= h >> 16; return Float(h & 0xFFFF) / 32_767.5 - 1 }
        let top = at(i, j) + (at(i + 1, j) - at(i, j)) * a, low = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * a
        return top + (low - top) * b
    }

    /// The colour of one pane, and how it lies.
    private nonisolated struct Tone { var r: Float = 0, g: Float = 0, b: Float = 0, r2: Float = 0, g2: Float = 0, b2: Float = 0, light: Float = 1, cos: Float = 1, sin: Float = 0, x: Float = 0, y: Float = 0, mx: Float = 0, my: Float = 0, far: Float = 1, streaky: Float = 1, hollow: Float = 0 }
    private nonisolated struct Shared<T>: @unchecked Sendable { let p: T }

    static func fire(_ plan: GlassWindow.Plan, inner: Path, area: Path, size: CGSize, tint: Shade, second: Shade?, scale: CGFloat, dice: GlassDice, edge: CGFloat, came: CGFloat) -> (glass: CGImage?, glow: CGImage?) {
        let w = max(1, Int((size.width * scale).rounded(.up))), h = max(1, Int((size.height * scale).rounded(.up))), n = w * h
        guard w < 4000, h < 4000, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return (nil, nil) }
        let flip = CGAffineTransform(a: CGFloat(w) / max(0.5, size.width), b: 0, c: 0, d: -CGFloat(h) / max(0.5, size.height), tx: 0, ty: CGFloat(h))
        // Which pane each pixel belongs to.
        guard let map = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue), let ids = map.data else { return (nil, nil) }
        map.setShouldAntialias(false); map.concatenate(flip)
        for (i, pane) in plan.panes.enumerated() {
            map.setFillColor(CGColor(colorSpace: space, components: [CGFloat((i + 1) & 255) / 255, CGFloat((i + 1) >> 8) / 255, 0, 1])!)
            map.addPath(ArtStroke.path(pane.edge, closed: true).cgPath); map.fillPath()
        }
        // How near the lead is: its lines, blurred.
        guard let near = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue), let shade = near.data else { return (nil, nil) }
        near.concatenate(flip); near.setLineJoin(.round)
        near.setStrokeColor(gray: 0.72, alpha: 1); near.setLineWidth(came * 1.5); near.addPath(inner.cgPath); near.strokePath()
        near.setStrokeColor(gray: 1, alpha: 1); near.setLineWidth(edge * 1.7); near.addPath(area.cgPath); near.strokePath()
        let soft = min(3.4, max(1.2, min(size.width, size.height) * 0.09)) * scale, k = UInt32(max(1, Int(soft / 2))) * 2 + 1
        var one = vImage_Buffer(data: shade, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
        let spare = UnsafeMutableRawPointer.allocate(byteCount: n, alignment: 16); defer { spare.deallocate() }
        var two = vImage_Buffer(data: spare, height: one.height, width: one.width, rowBytes: w)
        for _ in 0..<2 { vImageBoxConvolve_Planar8(&one, &two, nil, 0, 0, k, k, 0, vImage_Flags(kvImageEdgeExtend)); swap(&one, &two) }

        func tone(_ i: Int, _ pane: GlassWindow.Pane) -> Tone {
            var base = pane.tint ?? tint
            if let second {
                // Two colors far apart would be mud halfway: the pieces are more of one or of the other, and stay as full.
                let t = min(1, max(0, pane.t * 1.2 - 0.1 + dice.off(i, 11) * 0.24)), k = t * t * (3 - 2 * t)
                base = tint.mixed(k, of: second).full(max(tint.fullness * (1 - k), second.fullness * k, min(tint.fullness, second.fullness)))
            }
            // No two sheets of glass are the same: some are thicker, some lean to the next colour.
            let deep = dice.off(i, 12), warm = dice.off(i, 13), big = plan.panes.count > 1 ? 1.0 : 0.3
            base = base.turned(warm * 9 * big)
            var streak = second.map { base.mixed(0.4, of: dice.roll(i, 18) < 0.5 ? $0 : tint).full(base.fullness) } ?? base.lit(1.35)
            if second == nil, dice.roll(i, 14) < 0.4 { streak = base.turned(18 * (warm > 0 ? 1 : -1)).lit(1.2) }
            let turn = pane.turn + dice.off(i, 15) * 0.16, m = pane.edge.dropFirst().reduce(CGRect(origin: pane.edge.first ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }.intersection(CGRect(origin: .zero, size: size))
            return Tone(r: Float(base.r), g: Float(base.g), b: Float(base.b), r2: Float(streak.r), g2: Float(streak.g), b2: Float(streak.b), light: Float(1 + deep * 0.24 * big), cos: Float(cos(turn)), sin: Float(sin(turn)), x: Float(dice.roll(i, 16) * 512), y: Float(dice.roll(i, 17) * 512),
                        // The sun stands a little to the upper left behind it.
                        mx: Float((m.midX - m.width * (0.06 + 0.12 * dice.roll(i, 19))) * scale), my: Float((m.midY - m.height * (0.06 + 0.14 * dice.roll(i, 20))) * scale), far: Float(pow(max(3, min(m.width, m.height) * 0.42 + max(m.width, m.height) * 0.2) * scale, -2)),
                        // A single piece, such as a face, is calm.
                        streaky: Float((0.5 + 1.1 * dice.roll(i, 21)) * (big < 1 ? 0.24 : 1)), hollow: Float(big < 1 ? 0.05 : dice.roll(i, 22) < 0.45 ? 0.24 : 0.07))
        }
        let tones = [tone(9999, GlassWindow.Pane(edge: [], t: 0.5))] + plan.panes.enumerated().map { tone($0.offset, $0.element) }
        let out = UnsafeMutablePointer<UInt8>.allocate(capacity: n * 4), per = 3 / Float(scale), rows = 24, inks = Shared(p: out), idp = Shared(p: ids.assumingMemoryBound(to: UInt8.self)), nearp = Shared(p: one.data.assumingMemoryBound(to: UInt8.self))
        streaks.withUnsafeBufferPointer { st in clouds.withUnsafeBufferPointer { cl in seeds.withUnsafeBufferPointer { se in hollows.withUnsafeBufferPointer { ho in tones.withUnsafeBufferPointer { tn in
            let st = Shared(p: st), cl = Shared(p: cl), se = Shared(p: se), ho = Shared(p: ho), tn = Shared(p: tn), last = tn.p.count - 1
            let work: @Sendable (Int) -> Void = { part in
                for y in (part * rows)..<min(h, (part + 1) * rows) {
                    var o = y * w
                    for x in 0..<w {
                        let t = tn.p[min(last, Int(idp.p[o * 4]) | Int(idp.p[o * 4 + 1]) << 8)], fx = Float(x) * per, fy = Float(y) * per
                        let u = Int(fx * t.cos + fy * t.sin + t.x + 4096) & 511, v = Int(fy * t.cos - fx * t.sin + t.y + 4096) & 511
                        let s = st.p[v << 9 | u], c = cl.p[v << 9 | u], z = se.p[v << 9 | u]
                        let far = 1 - Float(nearp.p[o]) / 255, open = far * far, dx = Float(x) - t.mx, dy = Float(y) - t.my, sun = 1 / (1 + (dx * dx + dy * dy) * t.far * 1.6)
                        let light = t.light * (0.22 + 0.42 * open + 0.62 * sun) + (s * 0.17 * t.streaky + c * 0.12 * min(1, t.streaky * 2) + ho.p[v << 9 | u] * t.hollow) * (0.35 + 0.65 * open) + z * 0.36, mix = min(1, max(0, 0.32 + (s * 0.55 + c * 0.5) * min(1, t.streaky * 2)))
                        var r = t.r + (t.r2 - t.r) * mix, g = t.g + (t.g2 - t.g) * mix, b = t.b + (t.b2 - t.b) * mix
                        if light < 1 {
                            // Less light is deeper colour, not gray.
                            let l = max(0.1, light), high = max(r, g, b, 1), d = 1 - l
                            r *= l * (1 - d * 0.5 * (1 - r / high)); g *= l * (1 - d * 0.5 * (1 - g / high)); b *= l * (1 - d * 0.5 * (1 - b / high))
                        } else {
                            let l = min(1, (light - 1) * 1.5)
                            r += (255 - r) * l * (0.22 + 0.78 * r / 255); g += (255 - g) * l * (0.22 + 0.78 * g / 255); b += (255 - b) * l * (0.22 + 0.78 * b / 255)
                        }
                        inks.p[o * 4] = UInt8(min(255, max(0, r))); inks.p[o * 4 + 1] = UInt8(min(255, max(0, g))); inks.p[o * 4 + 2] = UInt8(min(255, max(0, b))); inks.p[o * 4 + 3] = 255
                        o += 1
                    }
                }
            }
            let parts = (h + rows - 1) / rows
            if n < 20_000 { for i in 0..<parts { work(i) } } else { DispatchQueue.concurrentPerform(iterations: parts, execute: work) }
        } } } } }
        let glow = Self.glow(out, w, h, area, flip, size)
        guard let data = CFDataCreateWithBytesNoCopy(nil, out, n * 4, kCFAllocatorMalloc), let from = CGDataProvider(data: data) else { out.deallocate(); return (nil, nil) }
        return (CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: from, decode: nil, shouldInterpolate: true, intent: .defaultIntent), glow)
    }
    /// The light that runs over the lead and a little way beyond: the glass, small and blurred.
    private static func glow(_ out: UnsafeMutablePointer<UInt8>, _ w: Int, _ h: Int, _ area: Path, _ flip: CGAffineTransform, _ size: CGSize) -> CGImage? {
        let m = GlassWindow.reach, less: CGFloat = 0.5, gw = Int(((size.width + 2 * m) * less).rounded(.up)), gh = Int(((size.height + 2 * m) * less).rounded(.up))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let from = CGContext(data: out, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage(),
              let c = CGContext(data: nil, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: gw * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let data = c.data else { return nil }
        c.setAlpha(0.36); c.interpolationQuality = .low
        c.saveGState()
        c.concatenate(CGAffineTransform(a: CGFloat(gw) / (size.width + 2 * m), b: 0, c: 0, d: -CGFloat(gh) / (size.height + 2 * m), tx: 0, ty: CGFloat(gh)))
        c.translateBy(x: m, y: m); c.addPath(area.cgPath); c.clip(using: .evenOdd)
        c.translateBy(x: 0, y: size.height); c.scaleBy(x: 1, y: -1); c.draw(from, in: CGRect(origin: .zero, size: size)); c.restoreGState()
        let spare = UnsafeMutableRawPointer.allocate(byteCount: gw * gh * 4, alignment: 16); defer { spare.deallocate() }
        var a = vImage_Buffer(data: data, height: vImagePixelCount(gh), width: vImagePixelCount(gw), rowBytes: gw * 4), b = vImage_Buffer(data: spare, height: a.height, width: a.width, rowBytes: gw * 4)
        for _ in 0..<2 { vImageBoxConvolve_ARGB8888(&a, &b, nil, 0, 0, 3, 3, nil, vImage_Flags(kvImageEdgeExtend)); swap(&a, &b) }
        return c.makeImage()
    }
}

private extension Shade {
    /// How far it is from gray, from 0 to 1.
    var fullness: Double { let high = max(r, g, b); return high < 1 ? 0 : (high - min(r, g, b)) / high }
    /// As light as before, but at least so full a color.
    func full(_ want: Double) -> Shade {
        let have = fullness, high = max(r, g, b)
        guard have > 0.02, have < want else { return self }
        let k = want / have
        return Shade(high - (high - r) * k, high - (high - g) * k, high - (high - b) * k)
    }
    /// More light through the same glass.
    func lit(_ k: Double) -> Shade { Shade(min(255, r * k + 10), min(255, g * k + 10), min(255, b * k + 10)) }
    /// The next colour on the wheel, by so many degrees.
    func turned(_ by: Double) -> Shade {
        let high = max(r, g, b), low = min(r, g, b), d = high - low
        guard d > 4 else { return self }
        var h = high == r ? (g - b) / d : high == g ? 2 + (b - r) / d : 4 + (r - g) / d
        h = (h + by / 60 + 12).truncatingRemainder(dividingBy: 6)
        let x = low + d * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
        switch Int(h) { case 0: return Shade(high, x, low); case 1: return Shade(x, high, low); case 2: return Shade(low, high, x); case 3: return Shade(low, x, high); case 4: return Shade(x, low, high); default: return Shade(high, low, x) }
    }
}

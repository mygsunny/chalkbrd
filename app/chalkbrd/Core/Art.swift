import SwiftUI

/// An art style with a drawing language of its own: the AI is told to build its picture in another way, the strokes carry other things, and the app paints them in
/// another way. What is drawn in one cannot be turned into another afterwards, so a board keeps the art it was begun in.
/// Everything about one art is in one file of the folder Art.
protocol Art {
    /// What the AI is told.
    var guide: ArtGuide { get }
    /// How far what is painted reaches over the edge of its shape, in points of the page (600 across): shadows, loose hairs, thick lines.
    func margin(_ s: ArtStroke) -> CGFloat
    /// Paints one stroke as far as `s.drawn` says, from 0 to 1. Everything is in points of the page, 600 across and 375 down, whatever size it is shown at.
    /// It is called for every frame while the stroke is being drawn, and once when it is done.
    func paint(_ s: ArtStroke, _ c: inout GraphicsContext)
    /// The bare surface it is painted on, before anything is there: canvas, coloured paper, a baseboard. The whole page.
    func ground(_ size: CGSize, _ c: inout GraphicsContext)
    /// Over everything on the page: a varnish, the weave of the canvas, a frame. The whole page. It must let the picture be seen.
    func finish(_ size: CGSize, _ c: inout GraphicsContext)
    /// The letters: the family of a font every Mac has, their colour on the bare page, and whether they are all capitals.
    var letters: ArtLetters { get }
    /// What the title of the page is written on, such as a strip of paper: `r` is the room of its letters. Nothing by default; it lies on top of the picture.
    func plate(_ r: CGRect, _ c: inout GraphicsContext)
    /// The colour of the words in a box or bubble.
    func words(_ s: ArtStroke) -> Color
    /// Where the hand is, in points of the page. Nil: along the outline.
    func hand(_ s: ArtStroke) -> CGPoint?
}
nonisolated struct ArtLetters { var font: String, color: Color, isCapital = false, halo: Color? = nil, titleSize: CGFloat = 21, scale: CGFloat = 1
    /// How wide words really are in this font, so that a name stands close to what it names.
    func width(_ text: String, _ size: CGFloat) -> CGFloat {
        let shown = isCapital ? text.uppercased() : text, font = NSFont(name: font, size: size * scale) ?? .systemFont(ofSize: size * scale)
        return (shown as NSString).size(withAttributes: [.font: font]).width + 6
    }
}
extension Art {
    func margin(_ s: ArtStroke) -> CGFloat { 12 }
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {}
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {}
    func words(_ s: ArtStroke) -> Color { (s.tint.light > 0.5 ? Shade(24, 24, 28) : Shade(255, 255, 255)).color }
    func hand(_ s: ArtStroke) -> CGPoint? { nil }
}

/// What the AI is told of an art, in place of what it is told of pens.
nonisolated struct ArtGuide {
    /// Who it is, after "You are ": "a master of cut paper".
    var role: String
    /// All about the art: how shapes are built, light and dark, composition, what is left out. This is what makes one art unlike another. As long as it needs, a few hundred words.
    var craft: String
    /// The colours it may use, by name. Empty: any, as "#RRGGBB".
    var colors: [(name: String, hex: Int)] = []
    /// What `c` means here, and which colours go together.
    var colorRule: String
    /// The ways to use the tool, for the field "m" of lines and boxes. Empty: there is no such field.
    var manners: [String] = []
    /// Lines and boxes have a second colour "d", as a word of the same kind, or "" for none.
    var hasSecond = false
    /// Lines and boxes have a figure "s".
    var hasSize = false
    /// The most strokes in a step, and points in a line. More of them make a richer picture, and one waits longer for it.
    var strokes = 14, points = 12
    /// How many steps a new scene has, in words, such as "4 to 8".
    var steps = "4 to 8"
    /// The picture covers the whole page, up to its top edge, and the title is written on it. Otherwise the title has a strip of the bare ground for itself.
    var isFull = true
    /// A stroke of these kinds is not offered: "rows", "hatch", "scatter".
    var without: Set<String> = []
}

/// One stroke as an art gets it, in points of the page.
struct ArtStroke {
    let item: PadItem
    /// Of boxes and words: where they are.
    let frame: CGRect?
    /// How far it is drawn.
    var drawn = 1.0
    static let wide: CGFloat = Pad.wide

    var paint: Paint { item.paint ?? Paint(tint: 0x333333, name: "") }
    var tint: Shade { paint.shade }
    var second: Shade { paint.second }
    var manner: String { paint.manner ?? "" }
    var size: Double { paint.size ?? 0 }
    var isFilled: Bool { item.isArea }
    var isArrow: Bool { if case .line(_, true, _, _) = item.shape { true } else { false } }
    /// Many small pieces.
    var many: Repeat? { if case .many(let r) = item.shape { r } else { nil } }

    /// The edge of a filled shape, or the way of a line, with points close enough together for a curve. A closed one does not repeat its first point.
    var way: [CGPoint] {
        let w = Self.wide, on = { (p: CGPoint) in CGPoint(x: p.x * w, y: p.y * w) }
        switch item.shape {
        case .box(let r, let round):
            // Words need room and may have moved their box; a background runs right to the edge of the page.
            let f = item.text.isEmpty ? CGRect(x: r.minX * w, y: r.minY * w, width: r.width * w, height: r.height * w) : frame ?? CGRect(x: r.minX * w, y: r.minY * w, width: r.width * w, height: r.height * w)
            if round { return (0..<48).map { let a = -Double.pi / 2 + Double($0) / 48 * 2 * .pi; return CGPoint(x: f.midX + f.width / 2 * cos(a), y: f.midY + f.height / 2 * sin(a)) } }
            return Repeat.corners(f)
        case .line(let path, _, let closed, let smooth):
            let p = path.map(on)
            guard smooth, p.count > 2 else { return p }
            return closed ? Array(Brush.curve(p, closed: true).dropLast(4)) : Brush.curve(p, closed: false)
        case .many(let r): return (r.smooth && r.area.count > 2 ? Array(Brush.curve(r.area, closed: true).dropLast(4)) : r.area).map(on)
        case .text: return []
        }
    }
    /// The corners as the AI gave them, without the points of a curve between them.
    var corners: [CGPoint] {
        switch item.shape {
        case .line(let path, _, _, _): path.map { CGPoint(x: $0.x * Self.wide, y: $0.y * Self.wide) }
        default: way
        }
    }
    var isSmooth: Bool { switch item.shape { case .line(_, _, _, let s): s; case .box(_, let round): round; default: false } }
    /// What it covers.
    var area: Path { Path { p in p.addLines(way); if isFilled || many != nil { p.closeSubpath() } } }
    var bounds: CGRect { let w = way; return w.dropFirst().reduce(CGRect(origin: w.first ?? frame?.origin ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) } }
    /// The small pieces of a repeat as lines, in the order in which they are drawn.
    var pieces: [[Repeat.Line]] {
        guard let many else { return [] }
        return many.pieces.map { $0.map { l in Repeat.Line(points: l.points.map { CGPoint(x: $0.x * Self.wide, y: $0.y * Self.wide) }, closed: l.closed, smooth: l.smooth) } }
    }
    /// The part of the time between two moments, from 0 to 1.
    func part(_ from: Double, _ to: Double) -> Double { min(1, max(0, (drawn - from) / max(0.0001, to - from))) }
    /// Always the same for the same stroke wherever it is moved to, so that nothing flickers: from 0 to 1.
    func chance(_ i: Int, _ k: Int = 0) -> Double {
        var h = UInt64(bitPattern: Int64(i &* 374_761_393 &+ k &* 668_265_263 &+ seed &* 1_442_695_041)) &+ 0x9E37_79B9_7F4A_7C15
        h = (h ^ (h >> 30)) &* 0xBF58_476D_1CE4_E5B9; h = (h ^ (h >> 27)) &* 0x94D0_49BB_1331_11EB; h ^= h >> 31
        return Double(h >> 11) / Double(1 << 53)
    }
    private var seed: Int { let b = item.bounds; return Int((b.width * 400).rounded()) &* 31 &+ Int((b.height * 400).rounded()) &+ paint.tint &* 7 }

    /// Points evenly `step` apart along a way.
    static func even(_ way: [CGPoint], step: CGFloat, closed: Bool = false) -> [CGPoint] {
        guard let first = way.first else { return [] }
        var out = [first], left = step
        let all = closed ? way + [first] : way
        for (a, b) in zip(all, all.dropFirst()) {
            let d = hypot(b.x - a.x, b.y - a.y)
            while left <= d, d > 0 { out.append(CGPoint(x: a.x + (b.x - a.x) * left / d, y: a.y + (b.y - a.y) * left / d)); left += step }
            left -= d
        }
        return out
    }
    /// The first part of a way, for a line that is being drawn.
    static func first(_ part: Double, of way: [CGPoint]) -> [CGPoint] {
        guard part < 1 else { return way }
        var left = Brush.length(way) * max(0, part), out = Array(way.prefix(1))
        for (a, b) in zip(way, way.dropFirst()) {
            let d = hypot(b.x - a.x, b.y - a.y)
            if d >= left { if d > 0 { out.append(CGPoint(x: a.x + (b.x - a.x) * left / d, y: a.y + (b.y - a.y) * left / d)) }; break }
            out.append(b); left -= d
        }
        return out
    }
    static func path(_ p: [CGPoint], closed: Bool = false) -> Path { Path { $0.addLines(p); if closed { $0.closeSubpath() } } }
}

nonisolated extension DrawingStyle {
    /// The pen styles are batch 1: one drawing, which each shows with another pen. The others are arts of their own.
    static let pens: [DrawingStyle] = [.chalk, .finePen, .vibrant, .marker, .blackboard, .wobbly, .watercolour, .crayon, .pencil]
    /// Oil is the last one, as it uses most.
    static let arts: [DrawingStyle] = allCases.filter { !pens.contains($0) && $0 != .copied && $0 != .painted && $0 != .oil } + [.oil]
    /// Nothing is drawn yet and the ground of the art is dark: words on it are light.
    var isDarkGround: Bool { [.pixel, .glass, .blueprint].contains(self) }
    /// What the chalk of a hand is seen on: it is bright on a dark ground.
    func ground(_ paper: PaperTone) -> PaperTone { isDarkGround ? .board : paper }
    var isArt: Bool { !Self.pens.contains(self) }
    /// Whether what was drawn in this style can be shown in that one.
    func turns(into other: DrawingStyle) -> Bool { self == other || !isArt && !other.isArt }
}
extension DrawingStyle {
    var art: (any Art)? {
        switch self {
        case .oil: OilArt(); case .cutPaper: CutPaperArt(); case .comic: ComicArt(); case .pixel: PixelArt()
        case .inkBrush: InkBrushArt(); case .clay: ClayArt(); case .glass: GlassArt(); case .blueprint: BlueprintArt(); case .copied, .painted: PictureArt(); case .anime: PictureArt(.anime); case .chibi: PictureArt(.chibi)
        default: nil
        }
    }
}

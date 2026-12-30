import SwiftUI

/// Goes on drawing in the style of a picture somebody gave: clean shapes in any colour, with or without an outline, as cartoons and picture books are made. What makes it
/// that one picture's style, such as how its eyes are drawn, is in the board's own `Likeness`.
struct PictureArt: Art {
    static let ways = ["flat", "lined", "line", "soft", "see", "crayon", "pen", "blades"]
    let guide: ArtGuide
    /// In the style of the picture a board began with.
    init() {
        guide = ArtGuide(role: "the illustrator who drew the picture that this board began with, and who now draws on in exactly that style", craft: Self.craft,
            colorRule: "Take the very colours of the picture; THE STYLE, further below, lists them. The same thing has the same colours on every page.",
            manners: Self.ways, hasSecond: true, hasSize: true, strokes: 40, points: 20, steps: "4 to 9")
    }
    /// A style of its own that is told in words, drawn with the same clean shapes.
    init(_ look: Look) {
        guide = ArtGuide(role: look.role, craft: "\(look.words)\n\(Self.tools(byHand: false))\n\(Self.figures)",
            colorRule: "Clear, fresh colours that belong together; skin, hair and clothes of somebody are the same on every page. Shadows are the darker, cooler sister of a colour, never black or gray.",
            manners: Self.ways.filter { !Self.byHand.contains($0) }, hasSecond: true, hasSize: true, strokes: 40, points: 20, steps: "4 to 8")
    }
    static let byHand = ["crayon", "pen", "blades"]
    struct Look { var role: String, words: String
        static let anime = Look(role: "a master of Japanese TV anime, who draws characters and paints backgrounds", words: """
    CLASSIC TV ANIME, cel animation as on television. Clean dark brown-black outlines (#2B1D24), 3 to 4 thousandths of the width, a little thicker around the body than inside. Every body has exactly two flat tones: its colour and ONE darker, cooler shadow shape with a hard edge (under the chin, on one side of the face and hair, in the folds, along the inside of arms and legs), drawn as a flat shape without outline on top. Heads are large, about a fifth of the height for grown-ups and a quarter for children; the face is a soft oval that narrows to a small pointed chin. Eyes are large and tall, below the middle of the face: a thick dark upper lash line with a small wing, a coloured iris that is darker at the top, a dark pupil, one big white gleam at the upper left and a small one at the lower right, a thin lower line. Nose: one tiny shadow stroke. Mouth: one short thin line or a small open shape. Thin eyebrows seen through the fringe. Hair is a few big pointed locks with a lighter band of shine across it. Hands simple with real fingers shown as a mitten with two lines. Backgrounds: soft, without outlines, painted in lighter, paler colours with soft changes of tone, so that the figures stand out. Colours fresh and clear: skin #FFE0CC with shadow #F0B8A0. Never gray, never sketchy.
    """)
        static let chibi = Look(role: "a master of chibi, the small round figures of Japanese comics", words: """
    CHIBI ANIME, small, round and funny, as on stickers and in short comic strips. Everyone is only two and a half heads high: a huge round head, a tiny body like a bean, short stubby arms and legs without fingers, tiny feet. Outlines smooth, even and dark brown (#3B2A2A), 5 thousandths of the width, thicker around the whole figure. Eyes enormous, taller than wide, taking a third of the face, far apart and low, dark at the top and bright at the bottom with two or three big round gleams; no nose; a tiny cat-like or wide open mouth; two short pink strokes or ovals on each cheek. Hair in a few big soft shapes with one light curved band of shine. One flat colour for each thing and one soft shadow shape. Colours are sweet and bright, pastel backgrounds with simple round shapes, a few hearts, stars, drops or little lines around the head that show the feeling. Skin #FFE4D2 with shadow #FBC3AE. Never realistic, never thin.
    """)
    }
    static let figures = """
      - A FACE is what all look at: draw it large and with care, in this order: hair behind, neck, ears, the face, its shadow under the fringe and at one side, cheeks, brows, eyes (white, iris in "soft" from dark at the top to bright, pupil, gleams, upper lash line), nose, mouth, then the hair in front in big pointed locks with a band of shine. Both eyes look the same way. A person has 25 to 40 strokes, an animal 18 to 30.
      - THE SCENE: first the place, soft and paler, without outlines; then the people, large, from the knees up or nearer when they talk or feel something; furniture they sit at comes after them.
    """
    private static let hand = """
        - THREE FOR A PICTURE DRAWN BY HAND, with crayons, colored pencils or felt pens, and only for such a one. ONE stroke gives all the scribbling, never draw it line by line:
          - crayon: a closed shape filled with waxy strokes side by side, between which the paper is seen. "c" the colour, "d" a second colour among them or "". "s" is the way they run, in degrees: 1 flat, 45 rising to the right, 90 upright, 135 falling. An outline is a stroke of its own on top: the same points with "pen".
          - pen: a line of a felt pen or a child's pencil in "c", "s" thick, a little uneven and shaky as a hand draws it; open, or closed around a shape without filling it.
          - blades: an open line along the ground from which upright strokes of crayon rise, "s" high: grass. "c" and "d" its two colours.
          - What is left white is paper: fill it "flat" in the white of the paper when something lies behind it, such as a cloud before the sky or a face, and draw the "pen" line around it.
    """
    static let tools = tools(byHand: true)
    static func tools(byHand: Bool) -> String { """
      - THE WAYS TO WORK, "m":
        - flat: a closed shape or a box filled with "c", no outline.
        - lined: the same with an outline in "d", "s" thick.
        - line: an open line in "c", "s" thick, with round ends: thin arms and legs, mouths, lashes, folds, whiskers.
        - soft: a closed shape whose colour runs from "c" at its top to "d" at its bottom, only where the picture has such soft changes.
        - see: a closed shape in "c" of which "s" percent are seen, for a shadow on the floor (15 to 30), glass, a gleam.
    \(byHand ? hand + "\n" : "")        - "d" is "" and "s" 0 where they are not named. "s" counts in the same units as the places.
    """ }
    static let craft = """
    You draw on in the style of the one picture that comes with the request, so that nobody could tell your pages from it: the same kind of outline and its thickness, the same flat or soft filling, the same eyes, mouths, hands and feet, the same simple furniture, the same way to show a floor and a wall.
    \(tools)
      - THE CHARACTERS of the picture are on page 1, each as a step of its own, exactly as they look. On every other page they are CARRIED from there, never drawn anew, with everything they wear, and as large against each other as they are there. Carry the things of page 1 that are used again as well: the table, the chairs, the pot. Only what is new is drawn: a new room, a sofa, a television, a plate. When someone is needed from behind or lying down, draw them new, with the same shapes, colours and outline.
      - A NEW PLACE is built as the picture builds its own: 3 to 6 steps for the wall, the floor, the furniture and the small things on the walls that make a home of it, about as rich as the picture. It fills the whole page. Furniture that somebody uses is a step of its own and large enough for them: a seat is as high as their legs are long. A sofa for all is as wide as all of them side by side: ADD UP how wide they are as they stand, make them smaller by "size" when that is more than the page has beside the television, and let each sit "to" a place of their own, so that nobody covers another.
      - What stands behind a person is an earlier step, what they sit at, such as a table, a later one.
      - WHAT THE CHARACTERS ARE TO DO, when it is more than one or two movements or goes to another place, is a WHOLE STORY too: the act is "story" with a "plan", also when the person says themselves what happens. 3 to 7 pages, each with few calm movements, one or two for each character, that follow from each other, 10 to 20 seconds. The first text begins "On page 1:" when it happens in the room of the picture, with those who are there already. All others begin "New page:", also in the same room, as a page keeps only one scene: the room and all in it are then carried over as they are at the end of the page before. Everything that is said happens, in its order, and nobody is forgotten: say for each of the characters what they do. Where they are and what they hold at the end of one page is how the next one begins.
    """
    let letters = ArtLetters(font: "ArialRoundedMTBold", color: Shade(52, 48, 62).color, halo: Shade(255, 255, 255).color, titleSize: 19)

    func margin(_ s: ArtStroke) -> CGFloat { s.manner == "blades" ? CGFloat(min(300, max(10, s.size))) * 0.6 + 8 : s.manner == "crayon" ? 8 : max(4, thick(s)) }
    /// The figure "s" in points of the page.
    private func thick(_ s: ArtStroke, _ usual: Double = 4) -> CGFloat { min(200, max(0.8, s.size > 0 ? s.size : usual)) * 0.6 }
    func ground(_ size: CGSize, _ c: inout GraphicsContext) { c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Shade(252, 250, 244).color)) }
    func words(_ s: ArtStroke) -> Color { (s.tint.light > 0.55 ? Shade(48, 44, 58) : Shade(255, 255, 255)).color }

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        if s.many != nil { return pieces(s, &c) }
        let way = s.way
        guard way.count > 1, !(s.item.isShade && s.item.seated?.rest.castsNone == true) else { return }
        switch s.manner {
        case "crayon" where s.isFilled: return wax(s, way, &c)
        case "pen": return pen(s, way, &c)
        case "blades": return blades(s, way, &c)
        default: break
        }
        let line = StrokeStyle(lineWidth: thick(s), lineCap: .round, lineJoin: .round)
        guard s.isFilled, s.manner != "line" else {
            let part = ArtStroke.first(s.drawn, of: s.isFilled ? way + [way[0]] : way)
            c.stroke(ArtStroke.path(part), with: .color(s.tint.color), style: line)
            if s.isArrow, s.drawn > 0.9, let tip = way.last, let from = way.dropLast().last(where: { hypot($0.x - tip.x, $0.y - tip.y) > 6 }) {
                let a = atan2(tip.y - from.y, tip.x - from.x), far = max(9, thick(s) * 3)
                c.stroke(Path { p in for side in [-1.0, 1.0] { p.move(to: tip); p.addLine(to: CGPoint(x: tip.x - far * cos(a + side * 0.55), y: tip.y - far * sin(a + side * 0.55))) } }, with: .color(s.tint.color), style: line)
            }
            return
        }
        // The outline goes round first, then the colour comes.
        let area = s.area, full = s.part(0.58, 1), isLined = s.manner == "lined"
        if s.drawn < 1 { c.stroke(ArtStroke.path(ArtStroke.first(s.part(0, 0.56), of: way + [way[0]])), with: .color(isLined ? s.second.color : s.tint.color), style: StrokeStyle(lineWidth: isLined ? thick(s) : 1.2, lineCap: .round, lineJoin: .round)) }
        guard full > 0 else { return }
        c.drawLayer { c in
            if full < 1 { c.opacity = full }
            switch s.manner {
            case "soft":
                let b = s.bounds
                c.fill(area, with: .linearGradient(Gradient(colors: [s.tint.color, s.second.color]), startPoint: CGPoint(x: b.midX, y: b.minY), endPoint: CGPoint(x: b.midX, y: b.maxY)))
            case "see": c.fill(area, with: .color(s.tint.color.opacity(min(1, max(0.04, (s.size > 0 ? s.size : 25) / 100)))))
            default: c.fill(area, with: .color(s.tint.color))
            }
            if isLined { c.stroke(area, with: .color(s.second.color), style: line) }
        }
    }
    // MARK: Drawn by hand

    /// A line that shakes a little and is not equally thick everywhere.
    private func pen(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        let wide = thick(s), all = s.isFilled ? way + [way[0]] : way, p = ArtStroke.even(ArtStroke.first(s.drawn, of: all), step: 5), n = p.count
        guard n > 1 else { return }
        func on(_ i: Int) -> CGPoint { let a = Double(i) * 0.55 + s.chance(1) * 9, far = min(0.7, Double(wide) * 0.22); return CGPoint(x: p[i].x + sin(a) * far, y: p[i].y + cos(a * 0.83 + 1) * far) }
        // Three thicknesses, one path for each: soft changes along the line, and little work.
        var paths = [Path(), Path(), Path()]
        for i in 0..<n - 1 { let k = min(2, Int((0.5 + 0.5 * sin(Double(i) * 0.31 + s.chance(2) * 6)) * 3)); paths[k].move(to: on(i)); paths[k].addLine(to: on(i + 1)) }
        for (k, path) in paths.enumerated() { c.stroke(path, with: .color(s.tint.color), style: StrokeStyle(lineWidth: wide * (0.82 + CGFloat(k) * 0.18), lineCap: .round, lineJoin: .round)) }
    }
    /// Strokes of wax side by side from edge to edge, between which the paper is seen.
    private func wax(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        let turn = (s.size > 0 ? s.size.truncatingRemainder(dividingBy: 180) : 52) * .pi / 180, b = s.bounds, o = CGPoint(x: b.midX, y: b.midY), paper = Shade(255, 254, 250)
        // Nothing behind it is seen: a thin film of wax lies everywhere.
        c.fill(s.area, with: .color(s.tint.mixed(0.42, of: paper).color.opacity(s.drawn < 1 ? min(1, s.drawn * 1.6) : 1)))
        let flat = way.map { p in let x = p.x - o.x, y = p.y - o.y; return CGPoint(x: x * cos(turn) - y * sin(turn), y: x * sin(turn) + y * cos(turn)) }
        func back(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * cos(turn) + y * sin(turn), y: o.y - x * sin(turn) + y * cos(turn)) }
        guard let top = flat.map(\.y).min(), let low = flat.map(\.y).max(), low > top else { return }
        // A large area is filled with a thicker stick and wider sweeps than a small one.
        let size = sqrt(b.width * b.height), gap = min(4.6, max(1.5, size / 34)), other = s.paint.other != nil
        var paths = [Path](repeating: Path(), count: 6), n = 0
        var y = top + gap * 0.4
        while y < low {
            defer { y += gap * (0.8 + s.chance(n, 1) * 0.5); n += 1 }
            if s.drawn < 1, (y - top) / (low - top) > s.drawn { break }
            var cuts: [CGFloat] = []
            for (p, q) in zip(flat, flat.dropFirst() + [flat[0]]) where (p.y <= y) != (q.y <= y) { cuts.append(p.x + (y - p.y) / (q.y - p.y) * (q.x - p.x)) }
            cuts.sort()
            var i = 0
            while i + 1 < cuts.count {
                let from = cuts[i] - 0.6 + s.chance(n, 2 + i) * 2, to = cuts[i + 1] + 0.6 - s.chance(n, 3 + i) * 2
                i += 2
                guard to > from else { continue }
                // Pressed harder here and lighter there, and lifted now and then.
                var x = from, m = 0
                while x < to {
                    let long = 7 + s.chance(n * 31 + m, 5) * 26, end = min(to, x + long), hard = s.chance(n * 17 + m, 6), second = other && s.chance(n * 5 + m / 3, 7) > 0.66
                    if hard > 0.07 { let k = (hard > 0.62 ? 2 : hard > 0.3 ? 1 : 0) + (second ? 3 : 0), bow = sin(Double(m) * 1.7 + Double(n)) * 0.5; paths[k].move(to: back(x, y + bow)); paths[k].addLine(to: back(end, y - bow * 0.6)) }
                    x = end; m += 1
                }
            }
        }
        for (k, path) in paths.enumerated() where !path.isEmpty { c.stroke(path, with: .color((k > 2 ? s.second : s.tint).color.opacity([0.5, 0.78, 0.96][k % 3])), style: StrokeStyle(lineWidth: gap * [0.75, 0.92, 1.08][k % 3], lineCap: .round)) }
    }
    private func blades(_ s: ArtStroke, _ way: [CGPoint], _ c: inout GraphicsContext) {
        let high = CGFloat(min(300, max(10, s.size > 0 ? s.size : 50))) * 0.6, p = ArtStroke.even(way, step: max(1.6, high * 0.07)), shown = Int((Double(p.count) * s.drawn).rounded(.up))
        var paths = [Path](repeating: Path(), count: 4)
        for (i, foot) in p.prefix(shown).enumerated() {
            let h = high * (0.45 + s.chance(i, 1) * 0.6), lean = (s.chance(i, 2) - 0.5) * high * 0.3, k = (s.chance(i, 3) > 0.5 ? 1 : 0) + (s.paint.other != nil && s.chance(i, 4) > 0.55 ? 2 : 0)
            paths[k].move(to: CGPoint(x: foot.x, y: foot.y + s.chance(i, 5) * high * 0.12)); paths[k].addQuadCurve(to: CGPoint(x: foot.x + lean, y: foot.y - h), control: CGPoint(x: foot.x + lean * 0.2, y: foot.y - h * 0.6))
        }
        for (k, path) in paths.enumerated() where !path.isEmpty { c.stroke(path, with: .color((k > 1 ? s.second : s.tint).color.opacity(k % 2 == 0 ? 0.72 : 0.95)), style: StrokeStyle(lineWidth: max(1.3, high * 0.05), lineCap: .round)) }
    }
    private func pieces(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let all = s.pieces, shown = Int((Double(all.count) * s.drawn).rounded(.up))
        for piece in all.prefix(shown) { for l in piece {
            let way = l.smooth && l.points.count > 2 ? Brush.curve(l.points, closed: l.closed) : l.points
            if l.closed { c.fill(ArtStroke.path(way, closed: true), with: .color(s.tint.color)) } else { c.stroke(ArtStroke.path(way), with: .color(s.tint.color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)) }
        } }
    }
}

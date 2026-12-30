import SwiftUI

/// How a board is drawn: which colours, how thick and how straight its lines are, how areas are filled, and on what. The same strokes are drawn by any of them.
nonisolated enum DrawingStyle: String, Codable, CaseIterable {
    case finePen, vibrant, marker, wobbly, watercolour, crayon, blackboard, chalk, pencil
    /// Arts of their own, each with a file in the folder Art.
    case oil, cutPaper, comic, pixel, inkBrush, clay, glass, blueprint, anime, chibi
    /// Drawn on in the style of a picture that was given: only for a board that began with one.
    case copied
    /// Painted by ChatGPT's image tool instead of drawn: only for a board that began with a photo.
    case painted
    /// The chalk comes out to draw on it by hand. Not where a picture costs a lot: painted looks and oil are only generated from what is said.
    var takesHand: Bool { self != .painted && self != .oil }
    /// A name that is not known here, as in a board from another version, is the fine pen: the board opens all the same.
    init(from decoder: any Decoder) throws { self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .finePen }
    var title: String {
        switch self {
        case .finePen: "Fine pen"; case .vibrant: "Vibrant"; case .marker: "Bold marker"; case .wobbly: "Wobbly"; case .watercolour: "Watercolor"
        case .crayon: "Crayon"; case .blackboard: "Blackboard"; case .chalk: "Chalk"; case .pencil: "Pencil"
        case .oil: "Oil painting"; case .cutPaper: "Paper cut-out"; case .comic: "Comic book"; case .pixel: "Pixel art"
        case .inkBrush: "Ink brush"; case .clay: "Clay"; case .glass: "Stained glass"; case .blueprint: "Blueprint"; case .copied: "Like your picture"; case .anime: "Anime"; case .chibi: "Chibi"; case .painted: "Painted anime"
        }
    }
    /// Said beside the name where a style is chosen: an oil painting took the AI two to six times as much as a drawing in another art.
    var caution: String? { self == .oil ? "“caution, heavy usage”" : nil }
    /// The name in a list to choose from.
    var label: String { [title, caution].compactMap { $0 }.joined(separator: " ") }
    var note: String {
        switch self {
        case .finePen: "A fine pen and a few flat shapes in pale color."
        case .vibrant: "Bright, full colors with the same clear lines."
        case .marker: "Thick lines and strong colors, like a drawing on a whiteboard."
        case .wobbly: "Lines that are not quite straight, as if drawn by a shaky hand."
        case .watercolour: "Soft washes of color that run a little over light outlines."
        case .crayon: "Waxy, grainy lines and fills, like a child's crayons."
        case .blackboard: "Chalk in white and pastel on a dark gray board that was wiped many times."
        case .chalk: "Drawn with the same chalks you draw with yourself, on paper."
        case .pencil: "Graphite lines, shaded with a soft tone, with a little color."
        case .oil: "Thick strokes of paint, light and shadow, no outlines. Caution: it uses much more of your ChatGPT plan than the other drawn styles."
        case .cutPaper: "Layers of colored paper with cut edges and real shadows."
        case .comic: "Heavy black ink, dots, speech bubbles and action."
        case .pixel: "Little squares and few colors, like an old video game."
        case .inkBrush: "A few living strokes of black ink and much empty paper."
        case .clay: "Rounded figures of modeling clay, with light and shadow."
        case .glass: "Glowing pieces of glass, held by dark lead."
        case .blueprint: "White construction lines and measurements on blue."
        case .copied: "In the style of the picture the board began with."
        case .anime: "Clean dark lines, two flat tones, large shining eyes, as on television."
        case .chibi: "Small, round and funny, with huge heads and huge eyes."
        case .painted: "Finely painted pictures of who is in your photo, softly alive."
        }
    }
    /// Strokes a step may hold, and points a line may have.
    @MainActor var strokes: Int { art?.guide.strokes ?? 14 }
    @MainActor var points: Int { art?.guide.points ?? 12 }
    /// The most any style has.
    static let mostStrokes = 110, mostPoints = 40
    /// How thick lines are against the fine pen.
    var weight: CGFloat {
        switch self { case .finePen, .vibrant: 1; case .marker: 2.4; case .wobbly: 1.15; case .watercolour: 0.7; case .crayon: 2.1; case .blackboard: 1.35; case .chalk: 2.4; case .pencil: 0.8; default: 1 }
    }
    /// How strongly shapes are filled.
    var fill: Double {
        switch self { case .finePen: 0.85; case .vibrant: 0.95; case .marker: 0.68; case .wobbly: 0.85; case .watercolour: 0.5; case .crayon: 0.7; case .blackboard: 0.42; case .chalk: 0.94; case .pencil: 0.42; default: 1 }
    }
    /// How far a line strays from its way, in points of the page.
    @MainActor var wobble: CGFloat { self == .wobbly ? 2.6 * Grain.strength.wobble : self == .crayon ? 0.7 : 0 }
    enum Texture { case plain, wash, wax, chalk, graphite }
    var texture: Texture { switch self { case .watercolour: .wash; case .crayon: .wax; case .blackboard: .chalk; case .pencil: .graphite; default: .plain } }
    /// The style brings its own paper, whatever the page has.
    var paper: PaperTone? { self == .blackboard ? .board : isArt ? .light : nil }
    /// Squares are printed on the paper of a notepad, not on what one paints or chalks on.
    var isSquared: Bool { switch self { case .watercolour, .crayon, .blackboard, .pencil: false; default: true } }
    /// The AI draws differently for these; for all others only the look changes.
    var asks: Bool { self == .marker || self == .chalk }
}

/// A colour in figures from 0 to 255, so that others can be mixed from it and it can be told whether it is seen on another.
nonisolated struct Shade: Equatable {
    var r: Double, g: Double, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { (self.r, self.g, self.b) = (r, g, b) }
    static let night = Shade(28, 35, 60), board = Shade(43, 44, 46), chalk = Shade(240, 238, 228), ink = Shade(51, 56, 59), black = Shade(12, 14, 24), cream = Shade(248, 245, 236)
    var color: Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
    func mixed(_ part: Double, of o: Shade) -> Shade { Shade(r + (o.r - r) * part, g + (o.g - g) * part, b + (o.b - b) * part) }
    func distance(_ o: Shade) -> Double { ((r - o.r) * (r - o.r) + (g - o.g) * (g - o.g) + (b - o.b) * (b - o.b)).squareRoot() }
    /// How well one is seen on the other, from 1 to 21, as for web pages: words need 4.5, large shapes 3.
    func contrast(_ o: Shade) -> Double {
        func light(_ s: Shade) -> Double { zip([s.r, s.g, s.b], [0.2126, 0.7152, 0.0722]).reduce(0) { let v = $1.0 / 255; return $0 + $1.1 * (v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) } }
        let (a, b) = (light(self), light(o))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

/// Paper, the same in light and dark.
nonisolated extension PaperTone {
    var shade: Shade { switch self { case .light: .cream; case .night: .night; case .board: .board } }
    var sheet: Color { shade.color }
    var grid: Color { switch self { case .light: Shade(230, 226, 213).color; case .night: Shade(44, 53, 82).color; case .board: Shade(56, 57, 60).color } }
    var ink: Color { isDark ? Shade.chalk.color : Shade.ink.color }
    var quiet: Color { isDark ? Shade(160, 168, 186).color : Shade(140, 143, 143).color }
}

nonisolated extension PadItem {
    /// At night, what has a body of its own keeps the colours it has by day, and so does what is drawn on it: a girl does not change her skin when it gets dark.
    func seen(on paper: PaperTone) -> PaperTone {
        guard paper == .night else { return paper }
        if inkedOn == .light { return .light }
        return solid == true && !(strong == true && (color == .yellow || color == nil)) ? .light : .night
    }
    /// Hills and floors are darker at night than what stands on them.
    private var dusk: Double { bounds.width * bounds.height > 0.12 ? 0.5 : 0.1 }
    /// The full colour. On dark paper the same crayons are lighter, or blue and purple would sink into it.
    func shade(_ paper: PaperTone, _ style: DrawingStyle = .finePen) -> Shade {
        if strong == true, color == nil, !isQuiet, paper != .board, let inkedOn, inkedOn.isDark != paper.isDark { return inkedOn.isDark ? .chalk : .black }
        let paper = seen(on: paper), gray = isQuiet || isArea && strong != true
        if paper == .board {
            return switch color {
            case .blue: Shade(158, 202, 246); case .teal: Shade(150, 222, 220); case .red: Shade(246, 164, 156); case .pink: Shade(248, 184, 210); case .orange: Shade(250, 196, 136)
            case .yellow: Shade(250, 232, 146); case .green: Shade(172, 226, 168); case .purple: Shade(206, 188, 250); case .brown: Shade(206, 172, 140); case nil: gray ? Shade(176, 186, 180) : .chalk
            }
        }
        if paper == .night {
            return switch color {
            case .blue: Shade(122, 172, 255); case .teal: Shade(98, 204, 216); case .red: Shade(242, 142, 124); case .pink: Shade(242, 154, 188); case .orange: Shade(250, 172, 84)
            case .yellow: Shade(248, 212, 100); case .green: Shade(126, 210, 148); case .purple: Shade(180, 162, 255); case .brown: Shade(196, 150, 112); case nil: gray ? Shade(158, 165, 182) : .chalk
            }
        }
        if style == .vibrant || style == .crayon || style == .marker || style == .chalk {
            return switch color {
            case .blue: Shade(24, 98, 226); case .teal: Shade(0, 160, 176); case .red: Shade(228, 58, 48); case .pink: Shade(236, 72, 148); case .orange: Shade(250, 132, 14)
            case .yellow: Shade(240, 180, 0); case .green: Shade(34, 166, 74); case .purple: Shade(124, 66, 220); case .brown: Shade(142, 84, 40); case nil: gray ? Shade(128, 132, 136) : .ink
            }
        }
        return switch color {
        case .blue: Shade(42, 106, 203); case .teal: Shade(62, 152, 168); case .red: Shade(217, 122, 104); case .pink: Shade(214, 124, 158); case .orange: Shade(240, 158, 66)
        case .yellow: Shade(214, 170, 48); case .green: Shade(94, 174, 118); case .purple: Shade(110, 88, 204); case .brown: Shade(150, 105, 70); case nil: gray ? Shade(138, 141, 142) : .ink
        }
    }
    /// The pale inside of a shape on cream paper.
    private var inside: Shade {
        switch color {
        case .blue: Shade(184, 209, 233); case .teal: Shade(190, 224, 226); case .red: Shade(246, 203, 190); case .pink: Shade(246, 208, 220); case .orange: Shade(250, 219, 176)
        case .yellow: Shade(248, 229, 160); case .green: Shade(205, 238, 212); case .purple: Shade(206, 196, 246); case .brown: Shade(219, 190, 160); case nil: Shade(228, 228, 221)
        }
    }
    /// The line around a shape, an arrow or a line.
    func edge(_ style: DrawingStyle, on paper: PaperTone = .light) -> Color {
        let night = paper == .night, paper = seen(on: paper)
        if night, !paper.isDark, isArea { return shade(paper, style).mixed(strong == true ? 0.4 : 0.1, of: .ink).mixed(dusk * 0.6, of: .night).color }
        if strong == true { return shade(paper, style).mixed(0.4, of: paper.isDark ? Shade(255, 255, 255) : .ink).color }
        if style == .pencil, color != nil, strong != true, !paper.isDark { return shade(paper, style).mixed(0.72, of: Shade(82, 84, 89)).color.opacity(0.9) }
        if style == .pencil, color == nil { return (paper.isDark ? Shade(206, 210, 220) : Shade(82, 84, 89)).color.opacity(isQuiet ? 0.6 : 0.9) }
        if style == .watercolour, !paper.isDark { return shade(paper, style).mixed(0.25, of: .ink).color.opacity(0.75) }
        return shade(paper, style).color
    }
    /// What fills a shape, and how much of it covers what is below. Pale on dark paper is a dark tint.
    func filling(_ style: DrawingStyle, on paper: PaperTone = .light) -> (shade: Shade, part: Double) {
        let night = paper == .night, paper = seen(on: paper), white = Shade(255, 255, 255)
        if night, !paper.isDark { return ((strong == true ? shade(paper, style).mixed(0.08, of: .cream) : style == .marker || style == .crayon || style == .vibrant ? shade(paper, style).mixed(0.4, of: white) : style == .pencil ? inside.mixed(0.35, of: Shade(170, 172, 176)) : inside).mixed(dusk, of: .night), 1) }
        // Nothing behind shows through a full colour: no window frame in a cat, no cloud in the moon.
        if strong == true { return (shade(paper, style).mixed(0.12, of: paper.isDark ? paper.shade : .cream), 1) }
        if paper.isDark { return (paper.shade.mixed(style == .blackboard ? text.isEmpty ? 0.5 : 0.28 : 0.36, of: shade(paper, style)), style == .watercolour ? 0.7 : 1) }
        switch style {
        case .vibrant where color != nil: return (shade(paper, style).mixed(0.36, of: white), style.fill)
        case .marker where color != nil: return (shade(paper, style), style.fill)
        case .crayon where color != nil: return (shade(paper, style).mixed(0.12, of: white), style.fill)
        // Fuller than the fine pen, and skin still looks like skin.
        case .chalk where color != nil: return (inside.mixed(color == .orange ? 0.1 : 0.3, of: shade(paper, style)), style.fill)
        case .watercolour: return (shade(paper, style).mixed(color == nil ? 0.35 : 0.05, of: white), style.fill)
        default: return (inside, style.fill)
        }
    }
    func fill(_ style: DrawingStyle, on paper: PaperTone = .light) -> Color { let f = filling(style, on: paper); return f.shade.color.opacity(f.part) }
    /// The words in a box: dark or light, whichever is read on what really is behind them.
    func words(on paper: PaperTone, _ style: DrawingStyle) -> Color { wordShade(on: paper, style).color }
    func wordShade(on paper: PaperTone, _ style: DrawingStyle) -> Shade {
        let f = filling(style, on: paper), ground = paper.shade.mixed(f.part, of: f.shade), usual: [Shade] = [.ink, .chalk]
        let best = usual.max { ground.contrast($0) < ground.contrast($1) }!
        if ground.contrast(best) >= 4.5 { return best }
        return [Shade(0, 0, 0), Shade(255, 255, 255)].max { ground.contrast($0) < ground.contrast($1) }!
    }
    /// The chalk without a colour of its own is as dark or light as the line it draws.
    func tone(on paper: PaperTone) -> ChalkTone {
        let paper = seen(on: paper), line = if case .text = shape { paper.isDark ? Shade.chalk : isQuiet ? Shade(140, 143, 143) : .ink } else { !isArea && !isQuiet && !paper.isDark ? Shade.ink : shade(paper) }
        let light = 0.3 * line.r + 0.59 * line.g + 0.11 * line.b
        return light < 95 ? .black : light > 205 ? .white : .gray
    }
    /// The chalk that draws it: words are written in the dark ink, whatever colour they were given.
    /// There is no brown stick: orange draws it.
    var chalk: LessonColor? { if case .text = shape { nil } else { color == .brown ? .orange : color } }
}

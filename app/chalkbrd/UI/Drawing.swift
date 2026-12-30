import SwiftUI

/// Bare paper: squared like a notepad, plain for what one paints or chalks on.
struct PaperView: View {
    let paper: PaperTone, style: DrawingStyle, k: CGFloat
    var body: some View {
        Canvas { c, size in
            if let art = style.art { c.scaleBy(x: k, y: k); return art.ground(CGSize(width: size.width / k, height: size.height / k), &c) }
            if paper == .board, let slate = Slate.image { return c.draw(Image(decorative: slate, scale: 1).interpolation(.high), in: CGRect(origin: .zero, size: size)) }
            guard style.isSquared else { return }
            for x in stride(from: 14.5 * k, to: size.width, by: 20 * k) { c.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)) }, with: .color(paper.grid.opacity(0.7)), lineWidth: 0.7 * k) }
            for y in stride(from: 14.5 * k, to: size.height, by: 20 * k) { c.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) }, with: .color(paper.grid.opacity(0.7)), lineWidth: 0.7 * k) }
        }.background(paper.sheet)
    }
}

/// Specks in the colour of the paper, where wax, chalk, graphite or water did not take. They are part of every stroke and move with it: laid over the whole page they stood still
/// while somebody walked below them, like something on the glass of the screen.
enum Grain {
    /// Set in the settings, and the same for the board, its pictures and its movies.
    @Observable final class Strength { var chalk = 0.5; var wobble = 0.5 }
    static let strength = Strength()
    /// For a page that is drawn `k` times as large as it is laid out.
    static func specks(_ style: DrawingStyle, _ paper: PaperTone, k: CGFloat) -> ImagePaint? {
        if style == .chalk { return InkLines.specks(paper, wide: HandLine.width * Pad.wide * k) }
        let texture = style.texture
        guard texture != .plain, let image = image(texture, paper, texture == .chalk ? strength.chalk : 1) else { return nil }
        return ImagePaint(image: Image(decorative: image, scale: 1), scale: max(0.05, k * (texture == .wash ? 0.9 : 0.3)))
    }
    private static var known: [String: CGImage] = [:]
    static func image(_ texture: DrawingStyle.Texture, _ paper: PaperTone, _ strength: Double = 1) -> CGImage? {
        // In steps, as each is kept.
        let part = (min(1, max(0, strength)) * 20).rounded() / 20, key = "\(texture) \(paper) \(part)", side = 256
        if let old = known[key] { return old }
        // Noise that goes on at its edges, so that the tiles do not show.
        func hash(_ x: Int, _ y: Int, _ s: Int) -> Double { var h = UInt64(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041); h = (h ^ (h >> 13)) &* 1274126177; return Double((h ^ (h >> 16)) & 0xffff) / 65535 }
        func smooth(_ x: Double, _ y: Double, _ cells: Int, _ s: Int) -> Double {
            let u = x / Double(side) * Double(cells), v = y / Double(side) * Double(cells), i = Int(u.rounded(.down)), j = Int(v.rounded(.down)), a = u - Double(i), b = v - Double(j)
            func at(_ i: Int, _ j: Int) -> Double { hash(((i % cells) + cells) % cells, ((j % cells) + cells) % cells, s) }
            let p = a * a * (3 - 2 * a), q = b * b * (3 - 2 * b)
            return (at(i, j) * (1 - p) + at(i + 1, j) * p) * (1 - q) + (at(i, j + 1) * (1 - p) + at(i + 1, j + 1) * p) * q
        }
        // Water lies lighter where it dries last, also on dark paper.
        let c = texture == .wash ? Shade.cream : paper.shade
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side { for x in 0..<side {
            let (fx, fy) = (Double(x), Double(y)), alpha: Double
            switch texture {
            case .wax:
                // Streaks along the way of the hand, and the tooth of the paper between them.
                let streak = smooth(fx + fy, fy - fx, 32, 1) * 0.45 + smooth(fx, fy, 64, 2) * 0.55, tooth = hash(x / 2, y / 2, 3)
                alpha = max(0, min(paper.isDark ? 0.4 : 0.62, (streak * 0.8 + tooth * 0.42 - 0.74) * 2.6))
            case .chalk:
                let cloud = smooth(fx, fy, 24, 4), tooth = hash(x, y, 5)
                alpha = max(0, min(0.55, (cloud * 0.55 + tooth * 0.6 - 0.74) * 2.2)) * part
            case .wash: alpha = max(0, min(0.42, (smooth(fx, fy, 4, 6) * 0.55 + smooth(fx, fy, 11, 7) * 0.35 + smooth(fx, fy, 40, 8) * 0.18 - 0.45) * (paper.isDark ? 0.45 : 1.1)))
            // The side of a pencil goes over the tooth of the paper.
            case .graphite: alpha = max(0, min(0.5, (smooth(fx + fy, fy - fx, 40, 9) * 0.5 + hash(x, y, 10) * 0.5 - 0.5) * 1.5))
            case .plain: alpha = 0
            }
            let o = (y * side + x) * 4
            (bytes[o], bytes[o + 1], bytes[o + 2], bytes[o + 3]) = (UInt8(c.r * alpha), UInt8(c.g * alpha), UInt8(c.b * alpha), UInt8(255 * alpha))
        } }
        let image = CGDataProvider(data: Data(bytes) as CFData).flatMap { CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
        known[key] = image
        return image
    }
}

/// A photo as it lies on its page: with a thin white edge, like a print.
struct PhotoPrint: View {
    let image: NSImage?, k: CGFloat
    /// It is the whole page, without an edge.
    var isPage = false
    var body: some View {
        if isPage { if let image { Image(nsImage: image).resizable().interpolation(.high) } else { Rectangle().fill(.gray.opacity(0.25)) } } else { print }
    }
    private var print: some View {
        ZStack {
            Rectangle().fill(.white)
            if let image { Image(nsImage: image).resizable().interpolation(.high).padding(3 * k) } else { Rectangle().fill(.gray.opacity(0.25)).padding(3 * k); Image(systemName: "photo").font(.system(size: 30 * k)).foregroundStyle(.gray) }
        }.shadow(color: .black.opacity(0.25), radius: 3 * k, y: 1.5 * k)
    }
}

/// A photo as somebody turned it, or saw it in a mirror.
struct Posed: ViewModifier {
    let photo: Photo
    func body(content: Content) -> some View { content.scaleEffect(x: photo.isFlipped == true ? -1 : 1).rotationEffect(.radians(photo.turn ?? 0)) }
}

/// The tiles of a storyboard, below what is drawn: dark where a scene is at night, and faint lines where there is room for more.
struct TileGrounds: View {
    let tiles: [Tile], paper: PaperTone, k: CGFloat
    /// On the board; not in a picture that is taken out.
    var showsFree = false
    /// The guide stands on the empty page: the lines leave it room.
    var isGuided = false
    var body: some View {
        let w = Pad.wide * k, on = { (r: CGRect) in CGRect(x: r.minX * w, y: r.minY * w, width: r.width * w, height: r.height * w) }, taken = tiles.reduce(into: Set<Int>()) { $0.formUnion($1.cells) }
        ZStack(alignment: .topLeading) {
            if showsFree {
                ZStack(alignment: .topLeading) {
                    ForEach(1...(Tile.columns * Tile.rows), id: \.self) { n in
                        if !taken.contains(n) { let r = on(Tile.box((n - 1) % Tile.columns + 1, (n - 1) / Tile.columns + 1)); RoundedRectangle(cornerRadius: 5 * k).strokeBorder(paper.quiet.opacity(0.4), style: StrokeStyle(lineWidth: 1 * k, dash: [5 * k, 6 * k])).frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY) }
                    }
                }.frame(width: w, height: w * Pad.height, alignment: .topLeading)
                    .mask { Rectangle().overlay { if isGuided { Ellipse().frame(width: w * 0.94, height: w * Pad.height * 0.78).offset(y: -w * Pad.height * 0.1).blur(radius: 26 * k).blendMode(.destinationOut) } }.compositingGroup() }
            }
            ForEach(tiles) { t in if let dark = t.paper, paper != .board { let r = on(t.box); Rectangle().fill(dark.sheet).frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY).transition(.opacity) } }
        }.animation(.easeInOut(duration: Arrives.time), value: tiles)
    }
}
/// The lines around the scenes, on top of what is drawn, except where something goes from one tile into the next.
struct TileFrames: View, @MainActor Equatable {
    let page: BoardPage, paper: PaperTone, style: DrawingStyle, k: CGFloat
    var body: some View {
        let tiles = page.tiles ?? [], w = Pad.wide * k, gaps = Self.crossings(page)
        ZStack(alignment: .topLeading) {
            ForEach(tiles) { t in Self.frame(t.box, without: gaps).applying(CGAffineTransform(scaleX: w, y: w)).stroke(style.art?.letters.color ?? paper.ink, style: StrokeStyle(lineWidth: 1.7 * max(0.8, min(1.6, style.weight)) * k, lineCap: .round, lineJoin: .round)).transition(.opacity) }
        }.animation(.easeInOut(duration: Arrives.time), value: tiles)
    }
    /// A line around the box, with nothing where something goes across it.
    static func frame(_ r: CGRect, without gaps: [CGRect]) -> Path {
        guard gaps.contains(where: { $0.intersects(r) }) else { return Path(r) }
        let c = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        return Path { p in
            var isDown = false
            for i in 0..<4 {
                let a = c[i], b = c[(i + 1) % 4], n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 0.002))
                for j in 0...n {
                    let t = Double(j) / Double(n), q = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                    if gaps.contains(where: { $0.contains(q) }) { isDown = false } else if isDown { p.addLine(to: q) } else { p.move(to: q); isDown = true }
                }
            }
        }
    }
    /// Where the lines of a scene leave its tile by a good way: small boxes around each part of them that is outside or close to it.
    static func crossings(_ page: BoardPage) -> [CGRect] {
        let items = page.items, gone = Pad.replaced(items), owner = page.steps.flatMap { s in s.sketch.map { _ in s.tile } }
        var out: [CGRect] = []
        for i in items.indices where gone[i] == nil && !items[i].isEraser {
            guard let id = owner[i], let box = page.tiles?.first(where: { $0.id == id })?.box, case .line(let path, _, let closed, let smooth) = items[i].shape, !closed, items[i].bounds.maxX > box.maxX + 0.03 || items[i].bounds.maxY > box.maxY + 0.03 || items[i].bounds.minX < box.minX - 0.03 || items[i].bounds.minY < box.minY - 0.03 else { continue }
            let way = smooth && path.count > 2 ? Brush.curve(path, closed: false) : path
            for (a, b) in zip(way, way.dropFirst()) {
                let n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 0.008))
                for j in 0..<n { let t = Double(j) / Double(n), p = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t); if box.insetBy(dx: -0.02, dy: -0.02).contains(p), !box.insetBy(dx: 0.006, dy: 0.006).contains(p) { out.append(CGRect(x: p.x - 0.012, y: p.y - 0.012, width: 0.024, height: 0.024)) } }
            }
        }
        return out
    }
}

/// A page as it is, with nothing that moves: for the strip, for pictures, for printing.
struct StillPage: View {
    let page: BoardPage, style: DrawingStyle, width: CGFloat
    var photo: (UUID) -> NSImage? = { _ in nil }
    /// The page is painted as a whole, or one part after the other.
    enum Part { case all, ground, pieces([BoardPage.Piece]), over }
    var part = Part.all
    var body: some View {
        let isAll = if case .all = part { true } else { false }, isGround = if case .ground = part { true } else { isAll }, isOver = if case .over = part { true } else { isAll }, pieces = if case .pieces(let some) = part { some } else { isAll ? page.pieces : [] }
        let k = width / Pad.wide, items = page.items, frames = Pad.frames(items, width: Pad.wide, letters: style.art?.letters), gone = Pad.replaced(items), paper = style.paper ?? page.paper, papers = page.papers(style), owner = page.steps.flatMap { s in s.sketch.map { _ in s.id } }, tileOf = Dictionary(page.steps.compactMap { s in s.tile.map { (s.id, $0) } }) { $1 }, shades = page.shades
        ZStack(alignment: .topLeading) {
            if isGround {
                PaperView(paper: paper, style: style, k: k)
                if let tiles = page.tiles { TileGrounds(tiles: tiles, paper: paper, k: k) }
                if let keys = page.guideKeys { GuideKeys(keys: keys, ink: style.isDarkGround ? Shade.chalk.color : paper.ink, width: width) }
            }
            ForEach(pieces, id: \.self) { piece in
                if case .photo(let id) = piece, let p = page.photos.first(where: { $0.id == id }) { PhotoPrint(image: photo(p.file), k: k, isPage: p.isPage == true).frame(width: p.box.width * width, height: p.box.height * width).modifier(Posed(photo: p)).position(x: p.box.midX * width, y: p.box.midY * width) }
                if let lines = page.byHand(piece) { InkLines(lines: lines, paper: style.ground(paper), width: width) }
                if case .line(let i) = piece, gone[i] == nil { StrokeView(item: items[i], frame: frames[i], k: k, still: true, seconds: 0, holdsPen: false, style: style, paper: papers[owner[i]] ?? paper).modifier(Shaded(shade: shades[owner[i]])).modifier(Cut(box: page.cut(items[i], tile: tileOf[owner[i]]), width: width)) }
            }
            if isOver {
                if page.isStoryboard { TileFrames(page: page, paper: paper, style: style, k: k) }
                ArtFinish(style: style, k: k)
                if page.ink != nil { InkLines(lines: page.inkOnTop, paper: style.ground(paper), width: width) }
                PageTitle(text: page.painted == nil ? page.title : "", paper: paper, k: k, art: style.art, isStill: true)
            }
        }
        .frame(width: width, height: width * Pad.height, alignment: .topLeading).clipped().environment(\.colorScheme, .light)
    }
}

/// Written at the top of the page, by the pen while it is free.
struct PageTitle: View {
    let text: String, paper: PaperTone, k: CGFloat
    /// Of an art with letters of its own.
    var art: (any Art)?
    private var letters: ArtLetters? { art?.letters }
    var isStill = false, mayWrite: () -> Bool = { true }
    @State private var drawn: Double
    init(text: String, paper: PaperTone, k: CGFloat, art: (any Art)? = nil, isStill: Bool = false, mayWrite: @escaping () -> Bool = { true }) {
        (self.text, self.paper, self.k, self.art, self.isStill, self.mayWrite) = (text, paper, k, art, isStill, mayWrite)
        _drawn = State(initialValue: isStill ? 1 : 0)
    }
    static let time = 0.5
    private var written: Text { let shown = text.isEmpty ? " " : text; return letters.map { $0.text(shown, $0.titleSize * k) } ?? Handwriting.shared.text(shown, 21 * k, room: 32 * k) }
    var body: some View {
        written.foregroundStyle(letters?.color ?? paper.ink).textRenderer(Written(drawn: drawn)).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: Handwriting.shared.standsOut(text))
            .background { written.foregroundStyle(letters.map { $0.halo ?? .clear } ?? paper.sheet).textRenderer(Written(drawn: drawn, halo: 1.8 * k)).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: Handwriting.shared.standsOut(text)).transformPreference(Text.LayoutKey.self) { $0 = [] } }
            .background {
                if let art, !text.isEmpty {
                    let m = 30 * k
                    Canvas { c, size in c.scaleBy(x: k, y: k); art.plate(CGRect(x: 30, y: 30, width: size.width / k - 60, height: size.height / k - 60), &c) }.padding(-m).opacity(share(drawn, 0, 0.3))
                }
            }
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                if !isStill, !text.isEmpty, mayWrite() { GeometryReader { g in let letters = Written.places(layouts, g); Nib(drawn: drawn, tone: paper.isDark ? .white : .black, mayReport: mayWrite) { $0 < 1 ? Written.tip(letters, $0) : nil } } }
            }
            .frame(width: (Pad.wide - 36) * k, height: 32 * k, alignment: .leading).position(x: Pad.wide / 2 * k, y: 21 * k)
            .onAppear { if drawn == 0 { withAnimation(.linear(duration: Self.time)) { drawn = 1 } } }
            .id(text)
    }
}

/// Where everything on a page is: worked out again only when something on it has changed, not with every move of the pen.
final class PageLayout {
    private var page: BoardPage?, pace = 0.0, font = ""
    private(set) var strokes: [PenSchedule.Line] = [], items: [PadItem] = [], frames: [CGRect?] = [], gone: [Int: Int] = [:], order: [BoardPage.Piece] = [], owner: [Int: LayerID] = [:], slid: Set<Int> = [], grounds: [Int: Set<Int>] = [:]
    func of(_ new: BoardPage, pace: Double, letters: ArtLetters? = nil) -> PageLayout {
        let hand = Handwriting.shared, font = "\(hand.english) \(hand.chinese) \(hand.englishSize) \(hand.chineseSize) \(letters?.font ?? "")"
        guard page?.steps != new.steps || page?.order != new.order || page?.hidden != new.hidden || page?.gone != new.gone || page?.photos != new.photos || page?.asDrawn != new.asDrawn || new.order != nil && page?.ink != new.ink || pace != self.pace || font != self.font else { return self }
        let before = items
        (page, self.pace, self.font) = (new, pace, font)
        strokes = PenSchedule.lines(new.steps, pace: pace)
        items = strokes.map(\.item)
        (frames, gone, order) = (Pad.frames(items, width: Pad.wide, letters: letters), Pad.replaced(items), new.pieces)
        let steps = new.steps.flatMap { s in s.sketch.map { _ in new.root(s) } }, below = Pad.layers(items)
        owner = Dictionary(uniqueKeysWithValues: items.indices.map { ($0, .step(steps[below[$0]])) })
        slid = Set(items.compactMap { $0.moved == nil ? nil : $0.replaces })
        // What a line waits for does not change when others come after it.
        if before.count <= items.count, Array(items.prefix(before.count)) == before { grounds.merge(Pad.grounds(items, from: before.count)) { $1 } } else { grounds = Pad.grounds(items) }
        return self
    }
}

/// The page that is open: its steps are drawn stroke by stroke, as fast as a hand draws.
/// When any of this changes, the stage is built again.
/// Whatever changes how the page looks belongs in here: the moving copy of it is made anew only when this changes.
private struct StageKey: Equatable { var style: DrawingStyle, base: PaperTone?, photos: [Photo], asDrawn: Set<LayerID>?, below: [HandLine], wobble: CGFloat, specks: Double, film: UUID?, isLive: Bool, isFree: Bool, steps: [Step], order: [LayerID]?, hidden: Set<LayerID>?, gone: Set<LayerID>?, width: CGFloat, awaits: UUID?, painted: Painted? }
struct PageView: View {
    let center: BoardCenter, page: BoardPage, style: DrawingStyle, width: CGFloat
    /// Another board was opened, and this page slides away as it was: nothing of the new one counts for it.
    var isGone = false
    /// The page with its film, where `page` is what may be seen of it.
    var source: BoardPage? { center.board[page.id] }
    var photo: (UUID) -> NSImage? = { _ in nil }
    /// Pictures of pages, for the moment until this one is painted.
    var pictures: Thumbs?
    /// How many of its pieces are painted by now, from the back to the front: what was there before is not drawn, and all of it at once would hold up the app.
    @State private var painted = 0
    /// How far the hand has got, and what it does next.
    @State private var hand = PenSchedule()
    @State private var driver = PenDriver()
    @State private var isDrawing = false
    /// The lines that wipe something off just now.
    @State private var wiping: [Int] = []
    /// What somebody has just taken away: the eraser goes over the place.
    @State private var taken: [Taken] = []
    private struct Taken: Identifiable { let id = UUID(), box: CGRect }
    /// It had the pen, so the pen is to go home from here.
    @State private var drew = false
    @State private var titled: String?
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.pen) private var pen
    @State private var layout = PageLayout()
    /// What moves on it, once it is seen; until then the page itself is.
    @State private var stage: StageScene?
    @State private var isOnStage = false
    @Environment(\.displayScale) private var scale
    @Environment(\.isResizing) private var isResizing
    private var k: CGFloat { width / Pad.wide }
    /// What VoiceOver says of it: the instructions are read as a whole.
    private var spoken: String {
        guard page.isGuide else { return page.title.isEmpty ? "Page" : "Page: \(page.title)" }
        var words: [String] = page.items.map(\.text).filter { !$0.isEmpty }
        if let keys = page.guideKeys, let i = words.firstIndex(of: "Hold") { words[i] = "Hold " + keys.map(\.name).joined(separator: " and ") }
        return "How it works. " + words.joined(separator: ". ")
    }

    var body: some View {
        let layout = layout.of(page, pace: center.pace, letters: style.art?.letters), strokes = layout.strokes, hand = self.hand, items = layout.items
        let frames = layout.frames, gone = layout.gone, passed = isGone ? strokes.count : center.passed(page)
        let shown = { (id: Int) in id < max(passed, hand.drawn) || hand.ahead.contains(id) }
        let order = layout.order, slid = layout.slid
        let wipes: [Int] = strokes.indices.filter { i in EraserWipes.wipes(strokes[i].item) && shown(i) && (i + 1 >= strokes.count || strokes[i + 1].item.replaces == nil) }
        let isOpening = passed > 0 && painted < order.count, later = isOpening ? Set(order.dropFirst(painted)) : []
        // The page as it was painted before, or a small picture of it. Without one the strokes are seen as they come.
        let cover = isOpening ? pictures?.cover(page, style, width: width, scale: min(2, scale)) : nil, small = isOpening && cover == nil && (page.title.isEmpty || center.showsTitles()) ? pictures?.fresh(page, style) : nil
        // Once nothing is drawn the chalk has gone home: no line holds the pen.
        let holder = isDrawing ? hand.latest : nil, paper = style.paper ?? Pad.paper(items, shown: shown, base: page.base), alongside = Set(hand.busy.filter { $0.stroke != holder && $0.until > .now }.map(\.stroke))
        let _ = driver.now(holder, beside: alongside)
        let _ = driver.pen = pen
        // Only the scenes that something is drawn on by now.
        let tiles = page.tiles.map { all in all.filter { t in page.steps.contains { $0.tile == t.id } } }, papers = page.papers(style), tileOf = page.isStoryboard ? Dictionary(page.steps.compactMap { s in s.tile.map { (s.id, $0) } }) { $1 } : [:], shades = page.shades
        ZStack(alignment: .topLeading) {
            if let tiles { TileGrounds(tiles: tiles, paper: paper, k: k, showsFree: true, isGuided: page.isEmpty && !center.isBusy && center.hearing == .none && !isDrawing) }
            if let keys = page.guideKeys { GuideKeys(keys: keys, ink: style.isDarkGround ? Shade.chalk.color : paper.ink, width: width) }
            Group {
            // In their own order, also a line that was begun ahead of its turn: what comes later lies on top. What was moved or recoloured keeps its layer.
            ForEach(order.filter { if case .line(let i) = $0 { shown(i) && !(i < passed && later.contains($0)) } else { true } }, id: \.self) { piece in
                if case .photo(let id) = piece, let p = page.photos.first(where: { $0.id == id }) { PhotoPrint(image: photo(p.file), k: k, isPage: p.isPage == true).frame(width: p.box.width * width, height: p.box.height * width).modifier(Posed(photo: p)).position(x: p.box.midX * width, y: p.box.midY * width).modifier(Held(center: center, id: .photo(id), width: width)) }
                if let lines = page.byHand(piece) { InkLines(lines: lines, paper: style.ground(paper), width: width).modifier(Held(center: center, id: { if case .drawn(let id) = piece { .step(id) } else if case .ink(let s) = piece { .ink(s) } else { .step(0) } }(), width: width)) }
                if case .line(let n) = piece {
                let s = strokes[n]
                let isCopy = s.item.replaces != nil, atOnce = still || s.id < passed, pens = !isCopy && !s.item.isEraser && !still && s.id >= passed
                StrokeView(item: hand.turned.contains(s.id) ? Self.turned(s.item) : s.item, frame: s.item.isEraser ? Self.wiped(s.item, items, frames) : frames[s.id], k: k, still: atOnce || isCopy, seconds: (hand.lasts[s.id] ?? s.pause) * Self.moving, delay: hand.leads[s.id] ?? 0,
                           holdsPen: pens, style: style, paper: papers[s.mark] ?? paper, driver: pens ? driver : nil, line: s.id)
                    .equatable()
                    .modifier(Shaded(shade: shades[s.mark]))
                    .modifier(Cut(box: page.cut(s.item, tile: tileOf[s.mark]), width: width))
                    .modifier(Arrives(from: Self.slides(s.item, frames[s.id], frames, k), isNew: isCopy && !atOnce, size: s.item.grown ?? 1, centre: Self.centre(s.item, frames[s.id], k)))
                    .modifier(Bends(center: center, line: s.id, width: width))
                    .modifier(Held(center: center, id: layout.owner[s.id] ?? .step(s.mark), width: width))
                    // Wiped off when something else is drawn in its place; at once when it is the thing itself that slides away.
                    .opacity(gone[s.id].map(shown) == true ? 0 : 1).animation(still || slid.contains(s.id) ? nil : .easeOut(duration: Self.wiping), value: gone[s.id].map(shown) == true)
                    // Taken back.
                    .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: Self.wiping))))
                }
            }
            }.opacity(isOnStage && !isResizing ? 0 : cover != nil ? 0.001 : 1)
            if let cover { Image(decorative: cover, scale: 1).resizable().frame(width: width, height: width * Pad.height) }
            if let stage { StageView(scene: stage).allowsHitTesting(false).opacity(isOnStage && !isResizing ? 1 : 0.001) }
            if let tiles { TileFrames(page: { var p = page; p.tiles = tiles; return p }(), paper: paper, style: style, k: k).equatable() }
            ArtFinish(style: style, k: k).equatable()
            if center.showsTitles() { PageTitle(text: page.painted == nil ? page.title : "", paper: paper, k: k, art: style.art, isStill: still || passed > 0 && hand.drawn <= passed || page.isEmpty) { center.pageID == page.id && !isDrawing } }
            // Over all that is drawn: what goes is wiped off with the eraser and not with the chalk.
            if !still { ForEach(taken) { t in EraserWipes(box: t.box, k: k, seconds: EraserWipes.time) } }
            if !still { ForEach(wiping, id: \.self) { i in if strokes.indices.contains(i), let box = Self.wiped(strokes[i].item, items, frames) { EraserWipes(box: box, k: k, seconds: hand.lasts[i] ?? EraserWipes.time) } } }
            if let small { Image(nsImage: small).resizable().frame(width: width, height: width * Pad.height).transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.15)))) }
        }
        .animation(.easeOut(duration: 0.01), value: strokes.count)
        .frame(width: width, height: width * Pad.height, alignment: .topLeading)
        // A picture that is seen from nearer reaches over the page.
        .clipShape(Rectangle().inset(by: page.painted == nil ? -10000 : 0))
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityValue(page.steps.map(\.say).filter { !$0.isEmpty }.joined(separator: " "))
        .task {
            guard painted < order.count, passed > 0 else { painted = .max; return }
            // Not while the page slides in, which would paint all of it once more at the end.
            if cover != nil || small != nil { try? await Task.sleep(for: .seconds(0.42)) }
            for r in Portions.of(Portions.boxes(page, order, items)) where painted < order.count && !Task.isCancelled { painted = r.upperBound; await Portions.shown() }
            guard !Task.isCancelled else { Log.line("left"); return }
            painted = .max
            Log.line("painted")
        }
        // It follows the pointer from the first moment.
        .onChange(of: center.isHandling) { painted = .max }
        // Whatever goes from now on, by hand or because it was asked for. What is only moved or drawn anew in its place is not wiped.
        .onChange(of: page.gone) { old, new in
            // Where they were seen last.
            let away = Set((new ?? []).subtracting(old ?? []).filter { id in page.steps.contains { .step(page.root($0)) == id } }), owner = page.steps.flatMap { s in s.sketch.map { _ in LayerID.step(page.root(s)) } }, base = Pad.layers(items)
            taken = away.compactMap { id in
                let own = items.indices.filter { owner[base[$0]] == id && gone[$0] == nil && !items[$0].isEraser }.map { frames[$0] ?? { let b = items[$0].bounds; return CGRect(x: b.minX * Pad.wide, y: b.minY * Pad.wide, width: b.width * Pad.wide, height: b.height * Pad.wide) }($0) }
                return own.first.map { f in Taken(box: own.dropFirst().reduce(f) { $0.union($1) }) }
            }
        }
        .onChange(of: wipes) { old, new in wiping = new.filter { !old.contains($0) } }
        .task(id: [strokes.count, passed]) {
            guard !strokes.isEmpty else { self.hand.wipe(); isDrawing = false; pen?.together([]); center.penRests(page.id); return }
            self.hand.takes(strokes.count, passed: passed)
            guard self.hand.drawn < strokes.count || !self.hand.busy.isEmpty else { isDrawing = false; center.penRests(page.id); return }
            // The title comes first.
            if titled != page.title, passed == 0, self.hand.drawn == 0, !page.title.isEmpty, !still {
                titled = page.title
                center.penWorks(page.id)
                try? await Task.sleep(for: .seconds(PageTitle.time))
                guard !Task.isCancelled else { return }
            }
            isDrawing = true
            defer { if !Task.isCancelled { isDrawing = false; center.penRests(page.id) } }
            let said = Set(page.steps.filter { !$0.say.isEmpty }.map(\.id)), speaks = center.speaks() && center.hearing == .none
            var all = PenSchedule.Sheet(strokes, frames: frames, gone: gone, grounds: layout.grounds, said: said, speaks: speaks, together: pen?.mayDrawTogether == true, scale: k)
            all.base = page.base
            while !Task.isCancelled {
                let first = self.hand.drawn < strokes.count ? strokes[self.hand.drawn].mark : nil
                let moment = PenSchedule.Moment(now: .now, skipped: still, isPaused: first.map { !center.mayDraw($0) } ?? false, isStreaming: center.isStreaming, othersWait: center.arrivals.contains { $0.page != page.id } && center.follows,
                                                isNow: { center.voiceLeft($0) != nil }, voiceLeft: { first.flatMap(center.voiceLeft) })
                // Changed as a whole, so that the page is laid out once for each step.
                var hand = self.hand
                let step = hand.next(all, moment) { pen?.together($0) }
                if hand != self.hand { self.hand = hand }
                switch step {
                case .wait(let until): if self.hand.drawn >= strokes.count { center.penWorks(page.id) }; try? await Task.sleep(until: until)
                case .change(let until): if let first { center.penBegins(page.id, step: first) }; try? await Task.sleep(until: until)
                case .paper: if let first { center.penBegins(page.id, step: first) }
                case .begin(let i):
                    center.penBegins(page.id, step: strokes[i].mark)
                    center.penWorks(page.id)
                    Log.pen("line \(i) of \(strokes.count) \(strokes[i].item.text.isEmpty ? Self.key(strokes[i].item) : "words") for \(String(format: "%.2f", self.hand.lasts[i] ?? 0))")
                case .done: return
                }
            }
        }
        // With nothing left to draw the chalk flies home. While a step is still coming in it waits a moment for the next line.
        .task(id: isDrawing) {
            guard !isDrawing else { drew = true; return }
            guard drew else { return }
            if center.isStreaming { try? await Task.sleep(for: .seconds(1.5)) }
            guard !Task.isCancelled else { return }
            drew = false
            self.hand.lastAt = [:]
            pen?.together([])
            pen?.lift()
        }
        // What happens on the page, or what of it moves by itself, as soon as the pen is done.
        .task(id: stageKey(strokes.count, passed)) { await perform() }
        .onAppear { Log.seen("page, sharp \(cover != nil), small \(small != nil)") }
        .onDisappear { pen?.together([]); pen?.lift(); center.penRests(page.id); clear() }
    }
    /// What the stage calls holds this page, which holds the stage: all their pictures would stay for ever.
    private func clear() {
        stage?.onShown = {}
        stage?.onEnd = {}
        stage?.speaking = { _ in nil }
        stage = nil
    }
    /// Puts what moves on the stage, once the page is painted and the pen is done.
    private func perform() async {
        let film = center.isPlaying && center.awaited != nil && center.awaited == source?.film?.id ? source?.film : nil
        if film != nil, still { return center.filmEnds() }
        guard painted == .max else { return }
        guard film != nil || center.awaited == nil && center.livesOn() && !still && page.isAlive && !isDrawing && !center.isHandling else { isOnStage = false; stage = nil; return }
        if film == nil { try? await Task.sleep(for: .milliseconds(100)) }
        guard !Task.isCancelled else { return }
        let new = await StageScene.make(film == nil ? page : { var p = source ?? page; p.steps = p.steps.filter { s in page.steps.contains { $0.id == s.id } }; return p }(), film: film, isLive: center.livesOn(), style: style, width: width, scale: min(2, scale), photo: photo)
        guard !Task.isCancelled else { return }
        guard let new else { isOnStage = false; stage = nil; if film != nil { center.filmEnds() }; return }
        new.speaking = { _ in center.speaking() }
        if film != nil, !center.isAgain { new.from = film?.fresh ?? 0 }
        new.onShown = { isOnStage = true }
        new.onEnd = { center.filmEnds() }
        stage = new
    }
    private func stageKey(_ count: Int, _ passed: Int) -> StageKey {
        let isFree = painted == .max && !isDrawing && !center.isHandling && (hand.drawn >= count || passed >= count)
        return StageKey(style: style, base: page.base, photos: page.photos, asDrawn: page.asDrawn, below: page.inkBelow, wobble: style.wobble, specks: style.texture == .chalk ? Grain.strength.chalk : 0, film: center.awaited == source?.film?.id && center.isPlaying ? center.awaited : nil, isLive: center.livesOn() && !still, isFree: isFree, steps: page.steps, order: page.order, hidden: page.hidden, gone: page.gone, width: width, awaits: center.awaited, painted: page.painted)
    }
    static let wiping = 0.8
    /// How long a page takes to turn to its other paper.
    static let fade = 0.8
    static let most = 4
    /// How many lines on a free stick may look for one of its colour.
    static let lookAhead = 40
    /// The place of all that is wiped off, for the hand that wipes.
    static func wiped(_ item: PadItem, _ items: [PadItem], _ frames: [CGRect?]) -> CGRect? {
        let all = (item.erases ?? []).filter { items.indices.contains($0) }.map { n in frames[n] ?? { let b = items[n].bounds; return CGRect(x: b.minX * Pad.wide, y: b.minY * Pad.wide, width: b.width * Pad.wide, height: b.height * Pad.wide) }() }
        return all.first.map { all.dropFirst().reduce($0) { $0.union($1) } }
    }
    /// How far from its place a moved line begins to slide: from where the one before it is seen, which for words is not always where they were put.
    static func slides(_ item: PadItem, _ frame: CGRect?, _ frames: [CGRect?], _ k: CGFloat = 1) -> CGSize? {
        item.moved.map { by in
            if let frame, let i = item.replaces, frames.indices.contains(i), let old = frames[i] { return CGSize(width: (old.midX - frame.midX) * k, height: (old.midY - frame.midY) * k) }
            return CGSize(width: -by.x * Pad.wide * k, height: -by.y * Pad.wide * k)
        }
    }
    static func centre(_ item: PadItem, _ frame: CGRect?, _ k: CGFloat) -> CGPoint { let b = frame ?? item.bounds.applying(CGAffineTransform(scaleX: Pad.wide, y: Pad.wide)); return CGPoint(x: b.midX * k, y: b.midY * k) }
    /// Where a line begins and ends on the page, in points of its layout.
    static func ends(_ item: PadItem, _ frame: CGRect?) -> (start: CGPoint, end: CGPoint) {
        let w = Pad.wide
        switch item.shape {
        case .line(let path, _, let closed, _):
            let points = path.map { CGPoint(x: $0.x * w, y: $0.y * w) }
            return (points.first ?? .zero, closed ? points.first ?? .zero : points.last ?? .zero)
        case .box: let f = frame ?? .zero; return (f.origin, f.origin)
        case .many(let r):
            let sweep = Sweep.of(r), on = { (p: CGPoint?) in CGPoint(x: (p?.x ?? 0) * w, y: (p?.y ?? 0) * w) }
            return (on(sweep.tip(0)), on(sweep.tip(1)))
        case .text: let f = frame ?? .zero; return (CGPoint(x: f.minX, y: f.midY), CGPoint(x: f.maxX, y: f.midY))
        }
    }
    /// Whether a line is drawn from its other end, because the hand is there already: down one post of a fence and up the next, rather than back each time.
    /// Only a plain straight line: an arrow points, and a curve such as a chart's is drawn the way it is read.
    static func turns(_ item: PadItem, from: CGPoint?) -> Bool {
        guard let from, !item.isEraser, !item.isChart, item.text.isEmpty, case .line(let path, false, false, _) = item.shape, path.count == 2 else { return false }
        let far = { (p: CGPoint) in hypot(p.x * Pad.wide - from.x, p.y * Pad.wide - from.y) }
        return far(path[1]) < far(path[0]) * 0.7
    }
    static func turned(_ item: PadItem) -> PadItem {
        guard case .line(let path, let tip, let closed, let smooth) = item.shape else { return item }
        var item = item
        item.shape = .line(path.reversed(), tip: tip, closed: closed, smooth: smooth)
        return item
    }
    /// How long a stick takes to get to a line: from the dock, or across the page from where it stopped, as fast as it flies.
    static func lead(from: CGPoint?, to: CGPoint, scale: CGFloat) -> Double {
        guard let from else { return fromDock }
        let d = hypot(to.x - from.x, to.y - from.y) * scale
        return d < 6 ? 0 : min(0.25, 0.034 * log(d / 5) + 0.02)
    }
    static let fromDock = 0.3
    /// How much of a line's time the hand moves. The little that is left lets the last frame land before the next line begins.
    static let moving = 0.97
    /// The sticks that stay over the page: those that draw, and those that have lines still to draw.
    static func staying(_ drawing: [String], _ left: [String]) -> Set<String> { Set(drawing).union(left) }
    /// Whether all that a line waits for is drawn: windows do not hang in the air while the stick of another colour still has to draw the tower.
    static func hasGround(_ grounds: Set<Int>?, drawn: Int, ahead: Set<Int>, busy: Set<Int>) -> Bool { grounds?.allSatisfy { ($0 < drawn || ahead.contains($0)) && !busy.contains($0) } ?? true }
    /// The first of the `reach` lines from `drawn` on that can begin now, beside those that are being drawn. Nil when all of them wait.
    static func next(_ items: [PadItem], reach: Int, grounds: [Int: Set<Int>], gone: [Int: Int], drawn: Int, ahead: Set<Int>, busy: Set<Int>, inks: Set<String>) -> Int? {
        guard busy.count < most else { return nil }
        // A line that takes the place of one not yet begun waits for it, or that one would be hidden while it is drawn.
        return (drawn..<drawn + reach).first { s in !ahead.contains(s) && !inks.contains(key(items[s])) && hasGround(grounds[s], drawn: drawn, ahead: ahead, busy: busy) && (s == drawn || !gone.contains { $0.value == s && $0.key >= drawn && !ahead.contains($0.key) }) }
    }
    /// The colour a line is drawn with, as the chalk knows it.
    static func key(_ item: PadItem) -> String { Chalk.key(item.chalk) }
    /// The strokes of a step last about as long as its sentence, and a long line takes longer than a short one. A hand is never slower than this, or it would seem to
    /// think about every letter.
    static func times(_ m: Step, pace: Double = 1) -> [Double] {
        let ink = m.sketch.map(ink), weight = ink.map(effort), all = max(1, weight.reduce(0, +)), time = (m.say.isEmpty ? 0.4 * Double(ink.count) : max(0.3 * Double(ink.count), Words.seconds(m.say) * 0.85)) / pace
        let shapes = m.sketch.count { isShape($0) && $0.replaces == nil }
        return zip(zip(ink, weight), m.sketch).map { of, item in
            // Moved, recoloured or only the paper: no way for the hand.
            if item.replaces != nil || item.paper != nil { return 0 }
            if item.isEraser { return EraserWipes.time / pace }
            if case .many(let r) = item.shape { return sweeping(r) / min(pace, 1.4) }
            let least = least(item, among: shapes)
            return min(max(0.35, of.0 / 300, least), max(least / (isShape(item) ? min(pace, 1.4) : pace), time * of.1 / all))
        }
    }
    /// A hand goes faster on a long line than on a short one, so a line twice as long takes less than twice the time.
    static func effort(_ ink: Double) -> Double { pow(max(0, ink), 0.7) }
    /// How little time a line may take. A small coloured shape is a thing of its own: done in a blink it would seem to come from nowhere.
    static func least(_ item: PadItem, among shapes: Int) -> Double { isShape(item) ? min(0.55, max(0.25, 3.5 / Double(max(1, shapes)))) : 0.16 }
    /// All pieces of a repeat are drawn in one sweep: long enough to see them come one after the other, and never one by one, which would take most of a minute.
    static func sweeping(_ r: Repeat) -> Double { let s = Sweep.of(r); return min(2, max(0.5, 0.3 + Double(s.count) * 0.005 + s.length * Pad.wide / 19000)) }
    /// How little time it may take when the drawing is behind. A sweep in a blink would be many things at once.
    static func seen(_ item: PadItem) -> Double { if case .many = item.shape { 0.4 } else { 0 } }
    static func isShape(_ item: PadItem) -> Bool {
        guard item.color != nil, !item.isEraser else { return false }
        switch item.shape { case .box: return true; case .line(_, _, let closed, _): return closed; case .text, .many: return false }
    }
    /// What a line takes when the drawing is behind. `left` is what the page still needs, `within` the time it has while another one waits for it.
    static func hurried(_ pause: Double, _ isShape: Bool, left: Double, within: Double?) -> Double {
        let share = within.map { min(0.7, max(0.25, $0 / max(0.1, left))) } ?? 0.7
        return min(pause, max(isShape ? 0.3 : 0.1, pause * share))
    }
    /// How much of its usual time each line gets, so that what is left is done just before the sentence is.
    static func share(of voice: Double, work: Double) -> Double { min(1.6, max(0.35, voice * 0.92 / max(0.05, work))) }
    /// What a line takes at that pace; still long enough to be seen being drawn.
    static func paced(_ pause: Double, _ isShape: Bool, _ share: Double) -> Double { share >= 1 ? min(pause * share, max(pause, longest)) : min(pause, max(isShape ? 0.2 : 0.06, pause * share)) }
    static let longest = 4.0
    /// About how long the hand takes from one line to the next.
    static let hop = 0.07
    /// About how long a page that others wait for goes on.
    static let catchUp = 4.0
    /// How long the pen may go on after the voice, in seconds, when all it draws is there.
    static let trailing = 3.5
    /// How far the pen goes, in points.
    private static func ink(_ item: PadItem) -> Double {
        if item.isEraser { return item.paper == nil ? 20 : 0 }
        // Moved or recoloured, and there at once.
        if item.replaces != nil { return 0 }
        let words = Double(item.text.count) * 9
        switch item.shape {
        case .text(_, _, let big): return Double(Pad.width(item.text, Pad.font(big, item))) * 1.3
        case .box(let r, _): return Double(r.width + r.height) * 2 * Pad.wide + words
        // As much of its step's time as it takes.
        case .many(let r): return sweeping(r) * 190
        case .line(let path, let tip, let closed, _): return Double(Brush.length(closed ? path + path.prefix(1) : path)) * Pad.wide + (tip ? 26 : 0)
        }
    }
}

/// A thing that is being dragged goes along with the pointer before it is put down.
struct Held: ViewModifier {
    let center: BoardCenter, id: LayerID, width: CGFloat
    /// Always the same view: taken hold of or put down it would else be drawn all over again, while the one before faded somewhere else.
    func body(content: Content) -> some View { content.transformEffect(way) }
    private var way: CGAffineTransform {
        guard let d = center.dragged, d.id == id || center.isGroup && center.isChosen(id) else { return .identity }
        let c = CGPoint(x: d.box.midX * width, y: d.box.midY * width)
        return CGAffineTransform(translationX: c.x + d.by.x * width, y: c.y + d.by.y * width).rotated(by: d.turn).scaledBy(x: d.scale, y: d.scale).translatedBy(x: -c.x, y: -c.y)
    }
}
/// A stroke of the limb that is being moved, turned at its joint.
struct Bends: ViewModifier {
    let center: BoardCenter, line: Int, width: CGFloat
    func body(content: Content) -> some View {
        let b = center.bent, c = CGPoint(x: (b?.joint.pivot.x ?? 0) * width, y: (b?.joint.pivot.y ?? 0) * width)
        content.transformEffect(b?.lines.contains(line) == true ? CGAffineTransform(translationX: c.x, y: c.y).rotated(by: b!.by).translatedBy(x: -c.x, y: -c.y) : .identity)
    }
}
/// Nothing of it is seen outside its tile.
struct Cut: ViewModifier {
    let box: CGRect?, width: CGFloat
    private nonisolated struct Box: Shape { let r: CGRect; func path(in rect: CGRect) -> Path { Path(r) } }
    func body(content: Content) -> some View { if let box { content.clipShape(Box(r: CGRect(x: box.minX * width, y: box.minY * width, width: box.width * width, height: box.height * width))) } else { content } }
}
/// A line that is there already comes over from where it was, or takes on its new colour.
struct Arrives: ViewModifier {
    let from: CGSize?, isNew: Bool
    /// It became this many times as large, around this point.
    var size = 1.0, centre = CGPoint.zero
    static let time = 0.45
    @State private var isThere = false
    func body(content: Content) -> some View {
        let away = isNew && !isThere
        content.transformEffect(away && size != 1 ? CGAffineTransform(translationX: centre.x, y: centre.y).scaledBy(x: 1 / size, y: 1 / size).translatedBy(x: -centre.x, y: -centre.y) : .identity).offset(away ? from ?? .zero : .zero).opacity(away && from == nil ? 0 : 1)
            .onAppear { if isNew { withAnimation(.easeInOut(duration: Self.time)) { isThere = true } } }
    }
}

/// The colour, and the specks where it did not take. They are counted from the corner of the stroke and not of the page: put down somewhere else it looks the same.
struct Inked<S: Shape>: View {
    let shape: S, colour: Color, specks: ImagePaint?, from: CGPoint
    var body: some View {
        ZStack {
            shape.fill(colour)
            if let specks { shape.offset(x: -from.x, y: -from.y).fill(specks).offset(x: from.x, y: from.y) }
        }
    }
}
/// One stroke. Everything is worked out in the points of the layout, `Pad.wide` across, and drawn `k` times as large, so that it is sharp at every size.
struct StrokeView: View, @MainActor Equatable {
    let item: PadItem, frame: CGRect?, k: CGFloat, still: Bool, seconds: Double, holdsPen: Bool
    var style = DrawingStyle.finePen
    var paper = PaperTone.light
    /// It is painted level and then turned as a whole.
    private let turn: Double
    @State private var drawn: Double
    /// Takes the stick along it, and by which number.
    var driver: PenDriver?
    var line = 0
    /// How long it waits at its beginning for the stick to get there.
    var delay = 0.0
    init(item: PadItem, frame: CGRect?, k: CGFloat = 1, still: Bool, seconds: Double, delay: Double = 0, holdsPen: Bool, style: DrawingStyle = .finePen, paper: PaperTone = .light, driver: PenDriver? = nil, line: Int = 0) {
        turn = item.turn ?? 0
        let item = item.level
        (self.item, self.frame, self.k, self.still, self.seconds, self.delay, self.holdsPen, self.style, self.paper, self.driver, self.line) = (item, frame, k, still, seconds, delay, holdsPen, style, paper, driver, line)
        // There from the beginning: a picture that is made of it waits for nothing.
        _drawn = State(initialValue: still ? 1 : 0)
    }
    static func == (a: StrokeView, b: StrokeView) -> Bool { a.item == b.item && a.turn == b.turn && a.frame == b.frame && a.k == b.k && a.still == b.still && a.holdsPen == b.holdsPen && a.line == b.line && a.style == b.style && a.paper == b.paper }

    private var width: CGFloat { Pad.wide * k }
    private var full: CGAffineTransform { CGAffineTransform(scaleX: k, y: k) }
    /// What it is turned around, in the points of its frame: words around where they begin or around their middle.
    static func hub(_ item: PadItem, _ frame: CGRect) -> CGPoint { if case .text(_, false, _) = item.shape { CGPoint(x: frame.minX, y: frame.midY) } else { frame.middle } }
    private var turning: CGAffineTransform {
        guard turn != 0 else { return .identity }
        let c = (frame.map { Self.hub(item, $0) } ?? item.hub.applying(CGAffineTransform(scaleX: Pad.wide, y: Pad.wide))).applying(full)
        return CGAffineTransform(translationX: c.x, y: c.y).rotated(by: turn).translatedBy(x: -c.x, y: -c.y)
    }
    /// With the very stroke of the chalks one draws with by hand.
    private var isChalk: Bool { style == .chalk }
    private static let stick = HandLine.width * Pad.wide
    private var specks: ImagePaint? { Grain.specks(style, paper, k: k) }
    /// Where its grain begins: at its own corner, and by its size somewhere else in the pattern, or all small things would show the same spot of it.
    private var corner: CGPoint {
        func some(_ x: Double) -> Double { let v = sin((x * 500).rounded() * 12.9898 + 4.1) * 43758.5453; return v - v.rounded(.down) }
        let b = item.bounds, tile = 230 * k
        return CGPoint(x: b.minX * width - some(b.width) * tile, y: b.minY * width - some(b.height + b.width * 0.37) * tile)
    }
    private func edged(_ s: some Shape) -> some View { Inked(shape: s, colour: item.edge(style, on: paper), specks: specks, from: corner) }
    /// A stick is as thick everywhere, only not for an eye or a mouth, which would run together to a blot.
    private func thick(_ usual: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGFloat { isChalk ? min(Self.stick * fine, max(1.4 * min(1, fine * 1.3), hypot(w, h) * 0.11)) : usual * style.weight * fine }
    /// As thick as it is large, for what is drawn finer or was made larger by hand.
    private var fine: CGFloat { CGFloat(item.size ?? 1) }
    var body: some View {
        ZStack(alignment: .topLeading) {
            if item.isEraser { Color.clear } else if let art = style.art { painted(art) } else {
            switch item.shape {
            case .text(_, let centred, let big):
                if let f = frame.map({ $0.applying(full) }) {
                    // Readable also where a line runs behind it.
                    words(Pad.font(big, item), item.isQuiet ? paper.quiet : paper.ink).frame(width: f.width, height: f.height, alignment: centred ? .center : .leading)
                        .background { words(Pad.font(big, item), paper.sheet, halo: true).frame(width: f.width, height: f.height, alignment: centred ? .center : .leading) }
                        .position(x: f.midX, y: f.midY)
                }
            case .box(_, let round):
                if let f = frame {
                    let points = round ? Brush.oval(f) : Brush.corners(f)
                    inside(points, smooth: round).modifier(Late(drawn: drawn, after: rim, until: item.text.isEmpty ? 1 : outline + 0.1))
                    edged(Brush(points: points, closed: true, smooth: round, width: thick(2.2, f.width, f.height), wobble: style.wobble, k: k, isChalk: isChalk, until: rim, drawn: drawn))
                    if !item.text.isEmpty { words(Pad.font(false, item), item.words(on: paper, style), lines: f.height > 44 ? 2 : 1).multilineTextAlignment(.center).frame(width: max(1, (f.width - 8) * k), height: f.height * k).position(x: f.midX * k, y: f.midY * k) }
                }
            case .many(let r):
                let sweep = Sweep.of(r)
                if r.isArea, item.solid == true { SweepLines(sweep: sweep, width: width, insides: true, drawn: drawn).fill(paper.sheet) }
                if r.isArea { Inked(shape: SweepLines(sweep: sweep, width: width, insides: true, drawn: drawn), colour: item.fill(style, on: paper), specks: specks, from: corner) }
                if r.isShade(quiet: item.isQuiet, colour: item.color != nil) { Shading(of: r, sweep: sweep, width: width, ink: item.edge(style, on: paper).opacity(item.isQuiet ? 0.8 : 1), specks: specks, drawn: drawn) } else {
                    // Thinner than an outline, and never so thick that the pieces run together, also with a marker.
                    edged(SweepLines(sweep: sweep, width: width, drawn: drawn).stroke(style: StrokeStyle(lineWidth: (r.what == .dot ? 2.6 : 1.4) * min(max(0.6, style.weight), max(0.45, r.room * Pad.wide * 0.22)) * k, lineCap: .round, lineJoin: .round)))
                }
            case .line(let path, let tip, let closed, let smooth):
                let points = path.map { CGPoint(x: $0.x * Pad.wide, y: $0.y * Pad.wide) }
                if closed { inside(points, smooth: smooth).modifier(Late(drawn: drawn, after: rim)) }
                if tip { BrushArrow(points: points, drawn: drawn, smooth: smooth, width: (isChalk ? Self.stick : (item.color == nil ? 2 : 3.4) * max(0.7, style.weight)) * fine, head: head, wobble: style.wobble, k: k, isChalk: isChalk, colour: item.edge(style, on: paper), specks: specks, from: corner) } else { edged(Brush(points: points, closed: closed, smooth: smooth, width: thick(closed ? 1.9 : 1.8, item.bounds.width * Pad.wide, item.bounds.height * Pad.wide), wobble: style.wobble, k: k, isChalk: isChalk, until: closed ? rim : 1, drawn: drawn)) }
            }
            }
        }
        .transformEffect(turning)
        .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            // One pen for the whole stroke.
            if holdsPen, let driver {
                GeometryReader { g in
                    let letters = Written.places(layouts, g), f = g.frame(in: .global)
                    let _ = driver.place(line, f, scale: f.width / max(1, g.size.width)) { isWriting ? tip($0, letters) : tip($0, letters)?.applying(turning) }
                }
            }
        }
        .onAppear {
            guard !still else { drawn = 1; return }
            let lasting = isWriting ? seconds : max(0.14, seconds)
            withAnimation((isWriting ? Animation.linear(duration: lasting) : Animation.timingCurve(PenDriver.start.x, PenDriver.start.y, PenDriver.end.x, PenDriver.end.y, duration: lasting)).delay(delay)) { drawn = 1 }
            if holdsPen { driver?.begin(line, delay: delay, seconds: lasting, isEven: isWriting, ink: item.chalk, tone: item.tone(on: paper)) }
        }
        .onDisappear { if holdsPen { driver?.forget(line) } }
    }
    /// In an art with a language of its own.
    @ViewBuilder private func painted(_ art: any Art) -> some View {
        let letters = art.letters
        if case .text(_, let centred, let big) = item.shape {
            if let f = frame.map({ $0.applying(full) }) {
                lettered(letters, Pad.font(big, item), letters.color).frame(width: f.width, height: f.height, alignment: centred ? .center : .leading)
                    .background { if let halo = letters.halo { lettered(letters, Pad.font(big, item), halo, halo: true).frame(width: f.width, height: f.height, alignment: centred ? .center : .leading) } }.position(x: f.midX, y: f.midY)
            }
        } else {
            if let size = item.size, size < 1 {
                // Something small and fine: painted large in the middle of a page and then made smaller, or it would be all grain, dots and squares.
                let s = CGFloat(max(0.2, size)), c = frame?.middle ?? CGPoint(x: item.bounds.midX * Pad.wide, y: item.bounds.midY * Pad.wide), m = CGPoint(x: Pad.wide / 2, y: Pad.wide * Pad.height / 2)
                ArtCanvas(art: art, item: item.mapped(1 / s, keepsTrace: true) { CGPoint(x: ($0.x - c.x / Pad.wide) / s + m.x / Pad.wide, y: ($0.y - c.y / Pad.wide) / s + m.y / Pad.wide) },
                          frame: frame.map { CGRect(x: ($0.minX - c.x) / s + m.x, y: ($0.minY - c.y) / s + m.y, width: $0.width / s, height: $0.height / s) }, k: k * s, isTurned: true, drawn: drawn / outline)
                    .offset(x: (c.x - m.x * s) * k, y: (c.y - m.y * s) * k)
            } else { ArtCanvas(art: art, item: item, frame: frame, k: k, isTurned: turn != 0, drawn: drawn / outline) }
            if !item.text.isEmpty, let f = frame { lettered(letters, Pad.font(false, item), art.words(ArtStroke(item: item, frame: frame)), lines: f.height > 44 ? 3 : 1).multilineTextAlignment(.center).frame(width: max(1, (f.width - 12) * k), height: f.height * k).position(x: f.midX * k, y: f.midY * k) }
        }
    }
    @ViewBuilder private func lettered(_ letters: ArtLetters, _ size: CGFloat, _ ink: Color, lines: Int = 1, halo: Bool = false) -> some View {
        let text = letters.text(item.text, size * letters.scale * k).foregroundStyle(ink).textRenderer(Written(drawn: drawn, after: isWriting ? 0 : outline, halo: halo ? 1.6 * k : 0)).lineLimit(lines).minimumScaleFactor(0.4)
        if halo { text.transformPreference(Text.LayoutKey.self) { $0 = [] } } else { text }
    }
    /// What lies inside an outline: one colour, or for a wash several thin ones that do not keep quite to the line.
    @ViewBuilder private func inside(_ points: [CGPoint], smooth: Bool) -> some View {
        let area = Brush.inside(points, smooth: smooth).applying(full), colour = item.fill(style, on: paper)
        if item.solid == true { area.fill(paper.sheet) }
        if style.texture == .wash {
            let far = min(3.4, frame.map { min($0.width, $0.height) * 0.06 } ?? 3.4)
            let wide = Brush.loose(points, smooth: smooth, by: far, turn: 0.7).applying(full), other = Brush.loose(points, smooth: smooth, by: far * 0.4, turn: 3.9).applying(full)
            wide.fill(colour.opacity(0.72))
            other.fill(colour.opacity(0.5))
            // Where the water stood last the colour is darker.
            wide.stroke(colour.opacity(0.8), lineWidth: 1.6 * k)
            Inked(shape: wide, colour: .clear, specks: specks, from: corner)
        } else { Inked(shape: area, colour: colour, specks: specks, from: corner) }
    }
    /// The head of an arrow, larger for a thick marker.
    private var head: CGFloat { 11 * max(0.8, min(1.5, style.weight)) * max(0.6, fine) }
    /// A box is drawn first, and then the words in it are written.
    private var outline: Double { item.text.isEmpty ? 1 : 0.5 }
    /// The line around a shape is closed by then. Only after that comes what is inside.
    private var rim: Double { item.text.isEmpty ? 0.7 : 0.42 }
    private func tip(_ drawn: Double, _ letters: [CGRect]) -> CGPoint? {
        func large(_ p: CGPoint?) -> CGPoint? { p.map { CGPoint(x: $0.x * k, y: $0.y * k) } }
        if item.isEraser { return nil }
        if let art = style.art, !isWriting, drawn <= outline, let p = art.hand(ArtStroke(item: item, frame: frame, drawn: drawn / outline)) { return large(p) }
        switch item.shape {
        case .text: return Written.tip(letters, drawn)
        case .box(_, let round):
            if drawn > outline, let p = Written.tip(letters, share(drawn, outline, 1)) { return p }
            return large(frame.flatMap { Brush.tip(round ? Brush.oval($0) : Brush.corners($0), closed: true, smooth: round, wobble: style.wobble, part: min(1, drawn / rim)) })
        case .many(let r): return Sweep.of(r).tip(drawn).map { CGPoint(x: $0.x * width, y: $0.y * width) }
        case .line(let path, let tip, let closed, let smooth):
            let points = path.map { CGPoint(x: $0.x * Pad.wide, y: $0.y * Pad.wide) }
            return large(tip ? BrushArrow.tip(points, smooth: smooth, head: head, wobble: style.wobble, part: drawn) : Brush.tip(points, closed: closed, smooth: smooth, wobble: style.wobble, part: closed ? min(1, drawn / rim) : drawn))
        }
    }
    /// Not in a box: its place was made as tall as the text needs.
    private var isWriting: Bool { if case .text = item.shape { true } else { false } }
    @ViewBuilder private func words(_ size: CGFloat, _ ink: Color, lines: Int = 1, halo: Bool = false) -> some View {
        let text = Handwriting.shared.text(item.text, size * k, room: (frame?.height ?? .infinity) * k / (isWriting ? Handwriting.shared.tall(item.text) : 1)).textRenderer(Written(drawn: drawn, after: isWriting ? 0 : outline, halo: halo ? 1.6 * k : 0)).lineLimit(lines).minimumScaleFactor(0.5).fixedSize(horizontal: false, vertical: Handwriting.shared.standsOut(item.text))
        if halo { text.foregroundStyle(ink).transformPreference(Text.LayoutKey.self) { $0 = [] } } else {
            text.foregroundStyle(ink).overlay { if let specks { text.foregroundStyle(specks).transformPreference(Text.LayoutKey.self) { $0 = [] } } }
        }
    }
}

/// One stroke of an art, painted on a canvas only as large as it needs.
struct ArtCanvas: View, @MainActor Animatable {
    let art: any Art, item: PadItem, frame: CGRect?, k: CGFloat
    /// Then it may lie on the page although it would not when it was level.
    var isTurned = false
    var drawn: Double
    var animatableData: Double { get { drawn } set { drawn = newValue } }
    var body: some View {
        let s = ArtStroke(item: item, frame: frame, drawn: min(1, max(0, drawn))), m = art.margin(s), page = CGRect(x: -40, y: -40, width: Pad.wide + 80, height: Pad.wide * Pad.height + 80)
        // On whole points, so that what lies on a grid stays on it.
        let own = s.bounds.insetBy(dx: -m, dy: -m), box = (isTurned ? own : own.intersection(page)).integral
        if !box.isNull, box.width > 0, box.height > 0 {
            Canvas { c, _ in
                guard s.drawn > 0 else { return }
                c.scaleBy(x: k, y: k)
                c.translateBy(x: -box.minX, y: -box.minY)
                art.paint(s, &c)
            }.frame(width: box.width * k, height: box.height * k).position(x: box.midX * k, y: box.midY * k)
        }
    }
}
/// What an art lays over its whole page.
struct ArtFinish: View, @MainActor Equatable {
    let style: DrawingStyle, k: CGFloat
    var body: some View { if let art = style.art { Canvas { c, size in c.scaleBy(x: k, y: k); art.finish(CGSize(width: size.width / k, height: size.height / k), &c) }.allowsHitTesting(false) } }
}
extension ArtLetters {
    func text(_ text: String, _ size: CGFloat) -> Text { Text(verbatim: isCapital ? text.uppercased() : text).font(.custom(font, size: size)) }
}

/// An area shaded in with one tone, a little darker towards the lower right. It is rubbed in along the way of the pen.
private struct Shading: View {
    let r: Repeat, sweep: Sweep, width: CGFloat, ink: Color, specks: ImagePaint?
    var drawn: Double
    init(of r: Repeat, sweep: Sweep, width: CGFloat, ink: Color, specks: ImagePaint? = nil, drawn: Double) { (self.r, self.sweep, self.width, self.ink, self.specks, self.drawn) = (r, sweep, width, ink, specks, drawn) }
    var body: some View {
        let area = Brush.inside(r.area.map { CGPoint(x: $0.x * width, y: $0.y * width) }, smooth: r.smooth), b = r.bounds
        let from = UnitPoint(x: 0, y: 0), tone = LinearGradient(stops: [.init(color: ink.opacity(r.tone * 0.84), location: 0), .init(color: ink.opacity(r.tone), location: 1)], startPoint: from, endPoint: .bottomTrailing)
        // Only a part of a body, such as its dark side, has no line where it ends: there it runs out softly.
        let soft = r.fills ? 0 : min(b.width, b.height) * width * 0.08
        let core = r.fills ? area : Brush.inside(r.area.map { CGPoint(x: (b.midX + ($0.x - b.midX) * 0.84) * width, y: (b.midY + ($0.y - b.midY) * 0.84) * width) }, smooth: r.smooth)
        ZStack { Rectangle().fill(tone).frame(width: b.width * width, height: b.height * width).position(x: b.midX * width, y: b.midY * width); Inked(shape: area, colour: .clear, specks: specks, from: CGPoint(x: b.minX * width, y: b.minY * width)) }
            .mask { core.blur(radius: soft) }.clipShape(area)
        // The way of the pen, broad enough that nothing is left out between two strokes.
        .mask { if drawn >= 1 { Rectangle() } else { SweepLines(sweep: sweep, width: width, drawn: drawn).stroke(.black, style: StrokeStyle(lineWidth: max(r.size, b.height / 80, 0.004) * width * 2.4, lineCap: .square, lineJoin: .round)) } }
    }
}

enum Log {
    #if DEBUG
    static let isOn = ProcessInfo.processInfo.environment["CHALK_DEBUG"] != nil
    #endif
    /// Written down when what has just changed is on its way to the screen.
    static func seen(_ text: @autoclosure () -> String) {
        #if DEBUG
        if isOn { let text = text(); CFRunLoopAddObserver(CFRunLoopGetMain(), CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, false, 3_000_000) { _, _ in line("seen " + text) }, .commonModes) }
        #endif
    }
    static func pen(_ text: @autoclosure () -> String) { line("pen " + text()) }
    static func line(_ text: @autoclosure () -> String) {
        #if DEBUG
        if isOn { FileHandle.standardError.write(Data("\(String(format: "%.3f", Date.now.timeIntervalSince1970)) \(text())\n".utf8)) }
        #endif
    }
}

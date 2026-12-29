import SwiftUI

/// Bare paper: squared like a notepad, plain for what one paints or chalks on.
struct PaperView: View {
    let paper: PaperTone, style: DrawingStyle, k: CGFloat
    var body: some View {
        Canvas { c, size in
            if paper == .board, let slate = Slate.image { return c.draw(Image(decorative: slate, scale: 1).interpolation(.high), in: CGRect(origin: .zero, size: size)) }
            guard style.isSquared else { return }
            for x in stride(from: 14.5 * k, to: size.width, by: 20 * k) { c.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)) }, with: .color(paper.grid.opacity(0.7)), lineWidth: 0.7 * k) }
            for y in stride(from: 14.5 * k, to: size.height, by: 20 * k) { c.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) }, with: .color(paper.grid.opacity(0.7)), lineWidth: 0.7 * k) }
        }.background(paper.sheet)
    }
}

/// Specks in the colour of the paper over all that is drawn: on bare paper they are not seen, and wax or chalk looks grainy, a wash uneven.
struct Grain: View {
    /// Set in the settings, and the same for the board, its pictures and its movies.
    @Observable final class Strength { var chalk = 0.5; var wobble = 0.5 }
    static let strength = Strength()
    let texture: DrawingStyle.Texture, paper: PaperTone, k: CGFloat
    /// Photos are not made of wax.
    var spares: [CGRect] = []
    var body: some View {
        if texture != .plain, let image = Self.image(texture, paper, texture == .chalk ? Self.strength.chalk : 1) {
            Rectangle().fill(ImagePaint(image: Image(decorative: image, scale: 1), scale: max(0.05, k * (texture == .wash ? 0.9 : 0.3))))
                .clipShape(Holes(spares: spares), style: FillStyle(eoFill: true))
                .allowsHitTesting(false)
        }
    }
    private nonisolated struct Holes: Shape { let spares: [CGRect]; func path(in r: CGRect) -> Path { Path { p in p.addRect(r); for s in spares { p.addRect(s) } } } }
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
    var body: some View {
        ZStack {
            Rectangle().fill(.white)
            if let image { Image(nsImage: image).resizable().interpolation(.high).padding(3 * k) } else { Rectangle().fill(.gray.opacity(0.25)).padding(3 * k); Image(systemName: "photo").font(.system(size: 30 * k)).foregroundStyle(.gray) }
        }.shadow(color: .black.opacity(0.25), radius: 3 * k, y: 1.5 * k)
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
        let k = width / Pad.wide, items = page.items, frames = Pad.frames(items, width: Pad.wide), gone = Pad.replaced(items), paper = style.paper ?? page.paper, owner = page.steps.flatMap { s in s.sketch.map { _ in s.id } }, shades = page.shades
        ZStack(alignment: .topLeading) {
            if isGround { PaperView(paper: paper, style: style, k: k) }
            ForEach(pieces, id: \.self) { piece in
                if case .photo(let id) = piece, let p = page.photos.first(where: { $0.id == id }) { PhotoPrint(image: photo(p.file), k: k).frame(width: p.box.width * width, height: p.box.height * width).position(x: p.box.midX * width, y: p.box.midY * width) }
                if case .line(let i) = piece, gone[i] == nil { StrokeView(item: items[i], frame: frames[i], k: k, still: true, seconds: 0, holdsPen: false, style: style, paper: paper).modifier(Shaded(shade: shades[owner[i]])) }
            }
            if isOver {
                Grain(texture: style.texture, paper: paper, k: k, spares: page.photos.map { CGRect(x: $0.box.minX * width, y: $0.box.minY * width, width: $0.box.width * width, height: $0.box.height * width) })
                if let ink = page.ink { InkLines(lines: ink, paper: paper, width: width) }
                PageTitle(text: page.title, paper: paper, k: k, isStill: true)
            }
        }
        .frame(width: width, height: width * Pad.height, alignment: .topLeading).clipped().environment(\.colorScheme, .light)
    }
}

/// Written at the top of the page, by the pen while it is free.
struct PageTitle: View {
    let text: String, paper: PaperTone, k: CGFloat
    var isStill = false, mayWrite: () -> Bool = { true }
    @State private var drawn: Double
    init(text: String, paper: PaperTone, k: CGFloat, isStill: Bool = false, mayWrite: @escaping () -> Bool = { true }) {
        (self.text, self.paper, self.k, self.isStill, self.mayWrite) = (text, paper, k, isStill, mayWrite)
        _drawn = State(initialValue: isStill ? 1 : 0)
    }
    static let time = 0.5
    private var written: Text { Handwriting.shared.text(text.isEmpty ? " " : text, 21 * k, room: 32 * k) }
    var body: some View {
        written.foregroundStyle(paper.ink).textRenderer(Written(drawn: drawn)).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: Handwriting.shared.standsOut(text))
            .background { written.foregroundStyle(paper.sheet).textRenderer(Written(drawn: drawn, halo: 1.8 * k)).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: Handwriting.shared.standsOut(text)).transformPreference(Text.LayoutKey.self) { $0 = [] } }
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
    func of(_ new: BoardPage, pace: Double) -> PageLayout {
        let hand = Handwriting.shared, font = "\(hand.english) \(hand.chinese) \(hand.englishSize) \(hand.chineseSize)"
        guard page?.steps != new.steps || page?.order != new.order || page?.hidden != new.hidden || page?.photos != new.photos || pace != self.pace || font != self.font else { return self }
        let before = items
        (page, self.pace, self.font) = (new, pace, font)
        strokes = PenSchedule.lines(new.steps, pace: pace)
        items = strokes.map(\.item)
        (frames, gone, order) = (Pad.frames(items, width: Pad.wide), Pad.replaced(items), new.pieces)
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
private struct StageKey: Equatable { var wobble: CGFloat, film: UUID?, isLive: Bool, isFree: Bool, steps: [Step], order: [LayerID]?, hidden: Set<LayerID>?, width: CGFloat, awaits: UUID? }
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

    var body: some View {
        let layout = layout.of(page, pace: center.pace), strokes = layout.strokes, hand = self.hand, items = layout.items
        let frames = layout.frames, gone = layout.gone, passed = isGone ? strokes.count : center.passed(page)
        let shown = { (id: Int) in id < max(passed, hand.drawn) || hand.ahead.contains(id) }
        let order = layout.order, slid = layout.slid
        let isOpening = passed > 0 && painted < order.count, later = isOpening ? Set(order.dropFirst(painted)) : []
        // The page as it was painted before, or a small picture of it. Without one the strokes are seen as they come.
        let cover = isOpening ? pictures?.cover(page, style, width: width, scale: min(2, scale)) : nil, small = isOpening && cover == nil ? pictures?.fresh(page, style) : nil
        // Once nothing is drawn the chalk has gone home: no line holds the pen.
        let holder = isDrawing ? hand.latest : nil, paper = style.paper ?? Pad.paper(items, shown: shown, base: page.base), alongside = Set(hand.busy.filter { $0.stroke != holder && $0.until > .now }.map(\.stroke))
        let _ = driver.now(holder, beside: alongside)
        let _ = driver.pen = pen
        let shades = page.shades
        ZStack(alignment: .topLeading) {
            Group {
            // In their own order, also a line that was begun ahead of its turn: what comes later lies on top. What was moved or recoloured keeps its layer.
            ForEach(order.filter { if case .line(let i) = $0 { shown(i) && !(i < passed && later.contains($0)) } else { true } }, id: \.self) { piece in
                if case .photo(let id) = piece, let p = page.photos.first(where: { $0.id == id }) { PhotoPrint(image: photo(p.file), k: k).frame(width: p.box.width * width, height: p.box.height * width).position(x: p.box.midX * width, y: p.box.midY * width).modifier(Held(center: center, id: .photo(id), width: width)) }
                if case .line(let n) = piece {
                let s = strokes[n]
                let isCopy = s.item.replaces != nil, atOnce = still || s.id < passed, pens = !isCopy && !still && s.id >= passed
                StrokeView(item: hand.turned.contains(s.id) ? Self.turned(s.item) : s.item, frame: s.item.isEraser ? Self.wiped(s.item, items, frames) : frames[s.id], k: k, still: atOnce || isCopy, seconds: (hand.lasts[s.id] ?? s.pause) * Self.moving, delay: hand.leads[s.id] ?? 0,
                           holdsPen: pens, style: style, paper: paper, driver: pens ? driver : nil, line: s.id)
                    .equatable()
                    .modifier(Shaded(shade: shades[s.mark]))
                    .modifier(Arrives(from: Self.slides(s.item, frames[s.id], frames, k), isNew: isCopy && !atOnce))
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
            Grain(texture: style.texture, paper: paper, k: k, spares: page.photos.map { CGRect(x: $0.box.minX * width, y: $0.box.minY * width, width: $0.box.width * width, height: $0.box.height * width) })
            PageTitle(text: page.title, paper: paper, k: k, isStill: still || passed > 0 && hand.drawn <= passed || page.isEmpty) { center.pageID == page.id && !isDrawing }
            if let small { Image(nsImage: small).resizable().frame(width: width, height: width * Pad.height).transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.15)))) }
        }
        .animation(.easeOut(duration: 0.01), value: strokes.count)
        .frame(width: width, height: width * Pad.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore).accessibilityLabel(page.title.isEmpty ? "Page" : "Page: \(page.title)").accessibilityValue(page.steps.map(\.say).filter { !$0.isEmpty }.joined(separator: " "))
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
        .onChange(of: center.dragged == nil) { painted = .max }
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
        guard film != nil || center.awaited == nil && center.livesOn() && !still && page.isAlive && !isDrawing && center.dragged == nil else { isOnStage = false; stage = nil; return }
        if film == nil { try? await Task.sleep(for: .milliseconds(100)) }
        guard !Task.isCancelled else { return }
        let new = await StageScene.make(film == nil ? page : { var p = source ?? page; p.steps = p.steps.filter { s in page.steps.contains { $0.id == s.id } }; return p }(), film: film, isLive: center.livesOn(), style: style, width: width, scale: min(2, scale), photo: photo)
        guard !Task.isCancelled else { return }
        guard let new else { isOnStage = false; stage = nil; if film != nil { center.filmEnds() }; return }
        new.speaking = { _ in center.speaking() }
        new.onShown = { isOnStage = true }
        new.onEnd = { center.filmEnds() }
        stage = new
    }
    private func stageKey(_ count: Int, _ passed: Int) -> StageKey {
        let isFree = painted == .max && !isDrawing && center.dragged == nil && (hand.drawn >= count || passed >= count)
        return StageKey(wobble: style.wobble, film: center.awaited == source?.film?.id && center.isPlaying ? center.awaited : nil, isLive: center.livesOn() && !still, isFree: isFree, steps: page.steps, order: page.order, hidden: page.hidden, width: width, awaits: center.awaited)
    }
    static let wiping = 0.4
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
            if item.isEraser { return 0.55 / pace }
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
        case .text(_, _, let big): return Double(Pad.width(item.text, Pad.font(big))) * 1.3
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
    func body(content: Content) -> some View {
        if let d = center.dragged, d.id == id {
            let box = d.box
            let c = CGPoint(x: box.midX * width, y: box.midY * width)
            content.transformEffect(CGAffineTransform(translationX: c.x + d.by.x * width, y: c.y + d.by.y * width).scaledBy(x: d.scale, y: d.scale).translatedBy(x: -c.x, y: -c.y))
        } else { content }
    }
}
/// A line that is there already comes over from where it was, or takes on its new colour.
struct Arrives: ViewModifier {
    let from: CGSize?, isNew: Bool
    static let time = 0.45
    @State private var isThere = false
    func body(content: Content) -> some View {
        let away = isNew && !isThere
        content.offset(away ? from ?? .zero : .zero).opacity(away && from == nil ? 0 : 1)
            .onAppear { if isNew { withAnimation(.easeInOut(duration: Self.time)) { isThere = true } } }
    }
}

/// One stroke. Everything is worked out in the points of the layout, `Pad.wide` across, and drawn `k` times as large, so that it is sharp at every size.
struct StrokeView: View, @MainActor Equatable {
    let item: PadItem, frame: CGRect?, k: CGFloat, still: Bool, seconds: Double, holdsPen: Bool
    var style = DrawingStyle.finePen
    var paper = PaperTone.light
    @State private var drawn: Double
    /// Takes the stick along it, and by which number.
    var driver: PenDriver?
    var line = 0
    /// How long it waits at its beginning for the stick to get there.
    var delay = 0.0
    init(item: PadItem, frame: CGRect?, k: CGFloat = 1, still: Bool, seconds: Double, delay: Double = 0, holdsPen: Bool, style: DrawingStyle = .finePen, paper: PaperTone = .light, driver: PenDriver? = nil, line: Int = 0) {
        (self.item, self.frame, self.k, self.still, self.seconds, self.delay, self.holdsPen, self.style, self.paper, self.driver, self.line) = (item, frame, k, still, seconds, delay, holdsPen, style, paper, driver, line)
        // There from the beginning: a picture that is made of it waits for nothing.
        _drawn = State(initialValue: still ? 1 : 0)
    }
    static func == (a: StrokeView, b: StrokeView) -> Bool { a.item == b.item && a.frame == b.frame && a.k == b.k && a.still == b.still && a.holdsPen == b.holdsPen && a.line == b.line && a.style == b.style && a.paper == b.paper }

    private var width: CGFloat { Pad.wide * k }
    private var full: CGAffineTransform { CGAffineTransform(scaleX: k, y: k) }
    var body: some View {
        ZStack(alignment: .topLeading) {
            if item.isEraser { Color.clear } else {
            switch item.shape {
            case .text(_, let centred, let big):
                if let f = frame.map({ $0.applying(full) }) {
                    // Readable also where a line runs behind it.
                    words(Pad.font(big), item.isQuiet ? paper.quiet : paper.ink).frame(width: f.width, height: f.height, alignment: centred ? .center : .leading)
                        .background { words(Pad.font(big), paper.sheet, halo: true).frame(width: f.width, height: f.height, alignment: centred ? .center : .leading) }
                        .position(x: f.midX, y: f.midY)
                }
            case .box(_, let round):
                if let f = frame {
                    let points = round ? Brush.oval(f) : Brush.corners(f)
                    inside(points, smooth: round).modifier(Late(drawn: drawn, after: rim, until: item.text.isEmpty ? 1 : outline + 0.1))
                    Brush(points: points, closed: true, smooth: round, width: 2.2 * style.weight, wobble: style.wobble, k: k, until: rim, drawn: drawn).fill(item.edge(style, on: paper))
                    if !item.text.isEmpty { words(Pad.font(false), item.words(on: paper, style), lines: f.height > 44 ? 2 : 1).multilineTextAlignment(.center).frame(width: max(1, (f.width - 8) * k), height: f.height * k).position(x: f.midX * k, y: f.midY * k) }
                }
            case .many(let r):
                let sweep = Sweep.of(r)
                if r.isArea, item.solid == true { SweepLines(sweep: sweep, width: width, insides: true, drawn: drawn).fill(paper.sheet) }
                if r.isArea { SweepLines(sweep: sweep, width: width, insides: true, drawn: drawn).fill(item.fill(style, on: paper)) }
                if r.isShade(quiet: item.isQuiet, colour: item.color != nil) { Shading(of: r, sweep: sweep, width: width, ink: item.edge(style, on: paper).opacity(item.isQuiet ? 0.8 : 1), drawn: drawn) } else {
                    // Thinner than an outline, and never so thick that the pieces run together, also with a marker.
                    SweepLines(sweep: sweep, width: width, drawn: drawn).stroke(item.edge(style, on: paper), style: StrokeStyle(lineWidth: (r.what == .dot ? 2.6 : 1.4) * min(max(0.6, style.weight), max(0.45, r.room * Pad.wide * 0.22)) * k, lineCap: .round, lineJoin: .round))
                }
            case .line(let path, let tip, let closed, let smooth):
                let points = path.map { CGPoint(x: $0.x * Pad.wide, y: $0.y * Pad.wide) }
                if closed { inside(points, smooth: smooth).modifier(Late(drawn: drawn, after: rim)) }
                if tip { BrushArrow(points: points, drawn: drawn, smooth: smooth, width: (item.color == nil ? 2 : 3.4) * max(0.7, style.weight), head: head, wobble: style.wobble, k: k).foregroundStyle(item.edge(style, on: paper)) } else { Brush(points: points, closed: closed, smooth: smooth, width: (closed ? 1.9 : 1.8) * style.weight, wobble: style.wobble, k: k, until: closed ? rim : 1, drawn: drawn).fill(item.edge(style, on: paper)) }
            }
            }
        }
        .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            // One pen for the whole stroke.
            if holdsPen, let driver {
                GeometryReader { g in
                    let letters = Written.places(layouts, g), f = g.frame(in: .global)
                    let _ = driver.place(line, f, scale: f.width / max(1, g.size.width)) { tip($0, letters) }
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
        } else { area.fill(colour) }
    }
    /// The head of an arrow, larger for a thick marker.
    private var head: CGFloat { 11 * max(0.8, min(1.5, style.weight)) }
    /// A box is drawn first, and then the words in it are written.
    private var outline: Double { item.text.isEmpty ? 1 : 0.5 }
    /// The line around a shape is closed by then. Only after that comes what is inside.
    private var rim: Double { item.text.isEmpty ? 0.7 : 0.42 }
    private func tip(_ drawn: Double, _ letters: [CGRect]) -> CGPoint? {
        func large(_ p: CGPoint?) -> CGPoint? { p.map { CGPoint(x: $0.x * k, y: $0.y * k) } }
        // The hand goes to and fro over what it wipes off.
        if item.isEraser {
            guard let f = frame, item.paper == nil, item.erases?.isEmpty == false else { return nil }
            let turns = max(2.0, min(5, (f.height / 36).rounded())), t = drawn * turns, n = Int(t), x = n % 2 == 0 ? t - Double(n) : 1 - (t - Double(n))
            return large(CGPoint(x: f.minX + f.width * x, y: f.minY + f.height * min(1, drawn)))
        }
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
        let text = Handwriting.shared.text(item.text, size * k, room: (frame?.height ?? .infinity) * k / (isWriting ? Handwriting.shared.tall(item.text) : 1)).foregroundStyle(ink).textRenderer(Written(drawn: drawn, after: isWriting ? 0 : outline, halo: halo ? 1.6 * k : 0)).lineLimit(lines).minimumScaleFactor(0.5).fixedSize(horizontal: false, vertical: Handwriting.shared.standsOut(item.text))
        if halo { text.transformPreference(Text.LayoutKey.self) { $0 = [] } } else { text }
    }
}

/// An area shaded in with one tone, a little darker towards the lower right. It is rubbed in along the way of the pen.
private struct Shading: View {
    let r: Repeat, sweep: Sweep, width: CGFloat, ink: Color
    var drawn: Double
    init(of r: Repeat, sweep: Sweep, width: CGFloat, ink: Color, drawn: Double) { (self.r, self.sweep, self.width, self.ink, self.drawn) = (r, sweep, width, ink, drawn) }
    var body: some View {
        let area = Brush.inside(r.area.map { CGPoint(x: $0.x * width, y: $0.y * width) }, smooth: r.smooth), b = r.bounds
        let from = UnitPoint(x: 0, y: 0), tone = LinearGradient(stops: [.init(color: ink.opacity(r.tone * 0.84), location: 0), .init(color: ink.opacity(r.tone), location: 1)], startPoint: from, endPoint: .bottomTrailing)
        // Only a part of a body, such as its dark side, has no line where it ends: there it runs out softly.
        let soft = r.fills ? 0 : min(b.width, b.height) * width * 0.08
        let core = r.fills ? area : Brush.inside(r.area.map { CGPoint(x: (b.midX + ($0.x - b.midX) * 0.84) * width, y: (b.midY + ($0.y - b.midY) * 0.84) * width) }, smooth: r.smooth)
        Rectangle().fill(tone).frame(width: b.width * width, height: b.height * width).position(x: b.midX * width, y: b.midY * width)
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

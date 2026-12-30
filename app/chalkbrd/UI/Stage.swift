import SpriteKit
import SwiftUI

/// How things move in an art: clay is moved by hand between two pictures, small squares jump from one place of their grid to the next, paper is stiff.
nonisolated struct Moving: Equatable {
    /// Pictures in a second.
    var rate = 60.0
    /// The grid all places keep to, in points of the page. 0: none.
    var grid: CGFloat = 0
    /// Whether it can be turned, and whether it bends in itself.
    var turns = true, bends = true
    /// The nearest square rather than a soft mixture.
    var isSharp = false
}
extension DrawingStyle {
    var moving: Moving {
        switch self {
        case .clay: Moving(rate: 12)
        case .cutPaper: Moving(rate: 15, bends: false)
        case .pixel: Moving(rate: 10, grid: 3, turns: false, bends: false, isSharp: true)
        case .glass: Moving(rate: 30, bends: false)
        case .oil: Moving(rate: 24)
        case .comic: Moving(rate: 24)
        case .wobbly, .crayon: Moving(rate: 12)
        default: Moving()
        }
    }
}

/// Lines and photos of a page as they are painted, for a picture of a part of it.
struct Pieces: View {
    let page: BoardPage, show: [BoardPage.Piece], style: DrawingStyle, width: CGFloat
    var photo: (UUID) -> NSImage? = { _ in nil }
    var body: some View {
        let k = width / Pad.wide, items = page.items, frames = Pad.frames(items, width: Pad.wide, letters: style.art?.letters), gone = Pad.replaced(items), paper = style.paper ?? page.paper, papers = page.papers(style)
        let steps = page.steps.flatMap { s in s.sketch.map { _ in s } }
        ZStack(alignment: .topLeading) {
            ForEach(show, id: \.self) { piece in
                if case .photo(let id) = piece, let p = page.photos.first(where: { $0.id == id }) { PhotoPrint(image: photo(p.file), k: k, isPage: p.isPage == true).frame(width: p.box.width * width, height: p.box.height * width).modifier(Posed(photo: p)).position(x: p.box.midX * width, y: p.box.midY * width) }
                if let lines = page.byHand(piece) { InkLines(lines: lines, paper: style.ground(paper), width: width) }
                if case .line(let i) = piece, gone[i] == nil {
                    StrokeView(item: items[i], frame: frames[i], k: k, still: true, seconds: 0, holdsPen: false, style: style, paper: papers[steps[i].id] ?? paper)
                        .modifier(Shaded(shade: steps[i].shade)).modifier(Cut(box: page.cut(items[i], tile: steps[i].tile), width: width))
                }
            }
        }.frame(width: width, height: width * Pad.height, alignment: .topLeading)
    }
}
/// Darker than it was drawn, since the sun went down: bluish, as a night is.
struct Shaded: ViewModifier {
    let shade: Double?
    static func color(_ dark: Double) -> Color { let s = Shade(255, 255, 255).mixed(dark, of: Shade(46, 58, 118)); return s.color }
    func body(content: Content) -> some View { if let shade, shade > 0 { content.colorMultiply(Self.color(shade)) } else { content } }
}

/// The page as a stage: every part of it that moves is a picture of its own, painted in the art of the board, and is put to another place for each frame.
final class StageScene: SKScene {
    /// One picture: a layer, a limb of one, or all that lies still between two that move.
    private final class Part {
        let holder = SKNode(), joint = SKNode(), sprite: SKSpriteNode
        let actor: Int?, limb: Limb?, face: Face?, image: CGImage, box: CGRect, room: CGRect, alive: Alive, seed: Double
        /// One of two wings that open and close together.
        var flaps = false
        /// On a grid of squares: the wing in each of its widths.
        var folded: [SKTexture] = []
        /// Of snow and rain: the same picture once more above it. Of wind: the part of it that is seen.
        var twin: SKSpriteNode?, gleam: SKUniform?
        /// The body it belongs to when it moves by itself: all that touch and move alike, as one box and one beat. And where it blows.
        var whole: CGRect?, beat = 0.0, isLeft = false
        /// The tile of a storyboard it is seen in.
        var frame: CGRect?, crop: SKCropNode?
        /// Of a mouth: a line that gives way when somebody speaks, the small dark opening that is seen then, or one that was drawn open.
        enum Mouth { case line, hole, open }
        var mouth: Mouth?
        /// The shadow on the floor: who sits on a chair casts none there.
        var isShade = false, isFixed = false
        /// What says how far in front it is.
        var outer: SKNode { crop ?? holder }
        init(_ sprite: SKSpriteNode, image: CGImage, actor: Int?, limb: Limb?, face: Face?, box: CGRect, room: CGRect, alive: Alive, seed: Double) { (self.sprite, self.image, self.actor, self.limb, self.face, self.box, self.room, self.alive, self.seed) = (sprite, image, actor, limb, face, box, room, alive, seed) }
    }
    /// Of a painted page: its layers, instead of parts.
    private var painted: PaintedLayers?
    private var parts: [Part] = [], moving = Moving(), film: Choreography?, lasts = 0.0, wide: CGFloat = 0
    private var pairs: [(small: [Int], large: [Int], at: Double)] = []
    private var began: TimeInterval?, frames = 0, isLive = false, ended = false
    /// The arms fly up when one bounces, only in the lively way.
    private var swings = false
    /// Whose mouth is open at a moment, and how far.
    var speaking: (Double) -> (who: Int, level: Double)? = { _ in nil }
    /// A film that was seen up to here before goes on from there.
    var from = 0.0
    var onShown: () -> Void = {}, onEnd: () -> Void = {}

    /// Nil when nothing on it moves. Pictures are made one after the other, so that the app does not stand still meanwhile.
    static func make(_ page: BoardPage, film: Film?, isLive: Bool, style: DrawingStyle, width: CGFloat, scale: CGFloat, always: Bool = false, photo: @escaping (UUID) -> NSImage?) async -> StageScene? {
        if let p = page.painted {
            guard isLive || always else { return nil }
            let scene = StageScene(size: CGSize(width: width, height: width * Pad.height))
            (scene.isLive, scene.wide, scene.backgroundColor, scene.scaleMode) = (isLive, width, .clear, .resizeFill)
            scene.painted = PaintedLayers(p, in: scene, width: width, photo: photo)
            return scene.painted == nil ? nil : scene
        }
        let swings = page.film?.calm == false, page = (film == nil ? page : page.beforeFilm ?? page).glued(), flapping = page.flapping
        // Who takes part is painted standing, and sits by how it is held.
        let cast = film.map { page.cast($0.acts) }
        var shown = cast?.page ?? page
        // What is brought in by the film is there from the start, unseen; what was hidden before stays so.
        if let film { for d in film.acts where d.verb.brings { for w in d.who { shown.setHidden(.step(w), false); for (id, a) in cast?.people ?? [:] where a.held?.by == w { shown.setHidden(.step(id), false) } } } }
        let items = shown.items, frames = Pad.frames(items, width: Pad.wide, letters: style.art?.letters), people = cast?.people ?? shown.actors, owner = shown.steps.flatMap { s in s.sketch.map { _ in shown.root(s) } }, below = Pad.layers(items), wiped = Pad.replaced(items)
        let alive = Dictionary(shown.steps.compactMap { s in s.alive.map { (shown.root(s), $0) } }) { a, _ in a }, acting = Set(film?.acts.flatMap { $0.who + ($0.with.map { [$0] } ?? []) } ?? []).union(people.compactMap { $0.value.held == nil ? nil : $0.key }).union(people.compactMap(\.value.held?.by)).union(people.compactMap { $0.value.rest == Rest() ? nil : $0.key })
        let tiles = shown.isStoryboard ? Dictionary(shown.steps.compactMap { s in s.tile.map { (s.id, $0) } }) { a, _ in a } : [:]
        struct Run { var actor: Int?, limb: Limb?, face: Face?, tile: Int?, isShade = false, pieces: [BoardPage.Piece] }
        var runs: [Run] = []
        for piece in shown.pieces {
            var actor: Int?, limb: Limb?, face: Face?, tile: Int?, isShade = false
            if case .line(let i) = piece {
                // What was wiped off has no picture: an empty one showed what was painted before it, such as somebody's nose.
                if items[i].isEraser || wiped[i] != nil { continue }
                let id = owner[below[i]], lives = isLive && (alive[id] ?? .still) != .still, l = items[i].limb
                if acting.contains(id) || lives { (actor, limb) = (id, l) } else if isLive, let l, l.kind == .cloth || l.kind == .hair || l.kind == .tail { (actor, limb) = (id, l) }
                if let f = items[i].face, isLive || acting.contains(id) { (actor, limb, face) = (id, l, f) }
                // What moves in a scene is not seen outside of it. An arrow that goes on into the next one does not move.
                if actor != nil { tile = tiles[id]; isShade = items[i].isShade }
            }
            if let last = runs.last, last.actor == actor, last.limb == limb, last.face == face, last.isShade == isShade { runs[runs.count - 1].pieces.append(piece) } else { runs.append(Run(actor: actor, limb: limb, face: face, tile: tile, isShade: isShade, pieces: [piece])) }
        }
        guard runs.contains(where: { $0.actor != nil }) || film != nil || always else { return nil }
        let scene = StageScene(size: CGSize(width: width, height: width * Pad.height)), k = width / Pad.wide
        (scene.moving, scene.isLive, scene.wide, scene.lasts) = (style.moving, isLive, width, film?.lasts ?? 0)
        scene.swings = swings
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill
        scene.film = film.map { Choreography(actors: people, acts: $0.acts, turns: style.moving.turns, calm: $0.calm) }
        scene.pairs = film.map { $0.calm ? [] : Choreography.pairs($0.acts, people) } ?? []
        let alone = Choreography(actors: people, acts: [])
        let bodies = [Alive.bounce, .float, .breathe].flatMap { kind in Choreography.bodies(alive.filter { $0.value == kind }.map(\.key).sorted(), people) }
        let whole = CGRect(x: -30, y: -30, width: Pad.wide + 60, height: Pad.wide * Pad.height + 60), margin: CGFloat = 26
        var mouths: Set<Face> = []
        for (n, run) in runs.enumerated() {
            let lines = run.pieces.compactMap { if case .line(let i) = $0 { i } else { nil as Int? } }
            let box = run.pieces.reduce(CGRect.null) { r, p in
                switch p {
                case .photo(let id): return r.union(shown.photos.first { $0.id == id }.map(\.outer).map { CGRect(x: $0.minX * Pad.wide, y: $0.minY * Pad.wide, width: $0.width * Pad.wide, height: $0.height * Pad.wide) } ?? .null)
                case .ink, .drawn: return whole
                case .line(let i): let b = items[i].bounds; return r.union(frames[i].map { $0.turned(items[i].turn, about: StrokeView.hub(items[i], $0)) } ?? CGRect(x: b.minX * Pad.wide, y: b.minY * Pad.wide, width: b.width * Pad.wide, height: b.height * Pad.wide))
                }
            }
            guard !box.isNull else { continue }
            let room = box.insetBy(dx: -margin, dy: -margin).intersection(whole).integral
            guard room.width > 0, room.height > 0 else { continue }
            let renderer = ImageRenderer(content: Pieces(page: shown, show: run.pieces, style: style, width: width, photo: photo).offset(x: -room.minX * k, y: -room.minY * k).frame(width: room.width * k, height: room.height * k, alignment: .topLeading).clipped().environment(\.colorScheme, .light))
            renderer.scale = scale
            guard let image = await Portions.ready(renderer.cgImage) else { continue }
            let texture = SKTexture(cgImage: image)
            texture.filteringMode = style.moving.isSharp ? .nearest : .linear
            let sprite = SKSpriteNode(texture: texture, size: CGSize(width: room.width * k, height: room.height * k)), id = run.actor
            let part = Part(sprite, image: image, actor: id, limb: run.limb, face: run.face, box: box, room: room, alive: id.flatMap { alive[$0] } ?? .still, seed: Double((id ?? 0) % 17) / 17 + Double(lines.first ?? n) * 0.013)
            part.isLeft = id.flatMap { people[$0]?.faces } == .left
            if let id, let body = bodies.first(where: { $0.contains(id) }) { part.whole = alone.one(body)?.box; part.beat = Double(body.min()! % 7) / 7 }
            part.isShade = run.isShade
            // Only who flies: a peacock on the ground keeps its wings still.
            part.flaps = run.limb.map(flapping.contains) == true && id.map { i in [.float, .drift].contains(alive[i] ?? .still) || film?.acts.contains { $0.verb == .fly && $0.who.contains(i) } == true } == true
            if part.flaps, !style.moving.turns {
                part.flaps = style.moving.isSharp
                if style.moving.isSharp, let limb = run.limb { part.folded = Self.folds.map { f in
                    guard f < 1, let i = Self.folded(image, f, about: limb.pivot.x * Pad.wide - room.minX, wide: room.width, from: room.minX, grid: style.moving.grid) else { return texture }
                    let t = SKTexture(cgImage: i); t.filteringMode = .nearest; return t
                } }
            }
            // Glasses drawn with the eyes: a long side piece shows them. Eyes behind them stay open, or the glasses would fold up.
            if run.face?.kind == .eyes, let eye = lines.filter({ items[$0].isArea }).map({ items[$0].bounds.width }).max() { let head = id.flatMap { people[$0]?.skull?.width } ?? 0; part.isFixed = lines.contains { !items[$0].isArea && items[$0].bounds.width > max(eye * 1.5, head * 0.2) } }
            part.frame = run.tile.flatMap { t in shown.tiles?.first { $0.id == t }?.box }
            scene.add(part, at: n, body: id.flatMap { people[$0]?.box }, k: k)
            if run.face?.kind == .mouth, let id, let face = run.face {
                let isOpen = lines.contains { items[$0].isArea } && box.height > box.width * 0.42
                part.mouth = isOpen ? .open : .line
                if !isOpen, !mouths.contains(face), let (picture, place) = hole(box, face, style, width: width, scale: scale) {
                    mouths.insert(face)
                    let texture = SKTexture(cgImage: picture)
                    texture.filteringMode = style.moving.isSharp ? .nearest : .linear
                    let own = Part(SKSpriteNode(texture: texture, size: CGSize(width: place.width * k, height: place.height * k)), image: picture, actor: id, limb: run.limb, face: face, box: place.insetBy(dx: 8, dy: 8), room: place, alive: part.alive, seed: part.seed)
                    (own.mouth, own.frame, own.whole, own.beat, own.isLeft) = (.hole, part.frame, part.whole, part.beat, part.isLeft)
                    scene.add(own, at: n, body: people[id]?.box, k: k)
                    own.outer.zPosition += 0.5
                }
            }
            await Task.yield()
            if Task.isCancelled { return nil }
        }
        return scene
    }
    /// An open mouth in the middle of the one that is drawn, painted in the art of the page.
    private static func hole(_ mouth: CGRect, _ face: Face, _ style: DrawingStyle, width: CGFloat, scale: CGFloat) -> (CGImage, CGRect)? {
        let w = min(34, max(7, mouth.width * 0.5)), h = w * 0.8, k = width / Pad.wide, middle = CGPoint(x: mouth.midX, y: mouth.midY)
        var item = PadItem(shape: .box(CGRect(x: (middle.x - w / 2) / Pad.wide, y: (middle.y - h / 2) / Pad.wide, width: w / Pad.wide, height: h / Pad.wide), round: true), text: "", color: .red, isQuiet: false)
        (item.strong, item.solid) = (true, true)
        if let art = style.art {
            // The darkest red the art has.
            let wish = Shade(118, 32, 42), known = art.guide.colors.min { a, b in Shade(hex: a.hex).distance(wish) < Shade(hex: b.hex).distance(wish) }
            item.paint = Paint(tint: known?.hex ?? 0x76202A, name: known?.name ?? "#76202A")
        }
        let room = CGRect(x: middle.x - w / 2 - 8, y: middle.y - h / 2 - 8, width: w + 16, height: h + 16)
        let r = ImageRenderer(content: Pieces(page: BoardPage(steps: [Step(id: 1, sketch: [item])]), show: [.line(0)], style: style, width: width).offset(x: -room.minX * k, y: -room.minY * k).frame(width: room.width * k, height: room.height * k, alignment: .topLeading).clipped().environment(\.colorScheme, .light))
        r.scale = scale
        return r.cgImage.map { ($0, room) }
    }
    private func on(_ p: CGPoint, _ k: CGFloat) -> CGPoint { CGPoint(x: p.x * k, y: size.height - p.y * k) }
    /// The holder stands at the feet of the whole thing, the joint in it where the limb is fixed, and the picture hangs on that.
    private func add(_ part: Part, at n: Int, body: CGRect?, k: CGFloat) {
        let body = body.map { CGRect(x: $0.minX * Pad.wide, y: $0.minY * Pad.wide, width: $0.width * Pad.wide, height: $0.height * Pad.wide) } ?? part.box
        let feet = on(part.alive.isCentred ? CGPoint(x: body.midX, y: body.midY) : CGPoint(x: body.midX, y: body.maxY), k), pivot = part.limb.map { on(CGPoint(x: $0.pivot.x * Pad.wide, y: $0.pivot.y * Pad.wide), k) } ?? feet, middle = on(CGPoint(x: part.room.midX, y: part.room.midY), k)
        part.holder.position = feet
        part.holder.userData = ["home": NSValue(point: feet)]
        part.joint.position = CGPoint(x: pivot.x - feet.x, y: pivot.y - feet.y)
        part.joint.userData = ["home": NSValue(point: part.joint.position)]
        part.sprite.position = CGPoint(x: middle.x - pivot.x, y: middle.y - pivot.y)
        part.holder.zPosition = CGFloat(n)
        if isLive, part.alive == .gust {
            part.gleam = SKUniform(name: "u_at", float: -1)
            part.sprite.shader = SKShader(source: Self.gleam, uniforms: [part.gleam!])
            part.joint.addChild(part.sprite)
        } else if isLive, part.alive == .fall {
            // Only a part of the wind is seen at a time; snow does not fall out of its sky.
            let crop = SKCropNode(), mask = SKSpriteNode(color: .white, size: part.sprite.size)
            mask.position = part.sprite.position
            crop.maskNode = mask
            crop.addChild(part.sprite)
            do { let twin = SKSpriteNode(texture: part.sprite.texture, size: part.sprite.size); twin.position = part.sprite.position; crop.addChild(twin); part.twin = twin }
            part.joint.addChild(crop)
        } else { part.joint.addChild(part.sprite) }
        part.sprite.userData = ["home": NSValue(point: part.sprite.position)]
        part.holder.addChild(part.joint)
        if let f = part.frame {
            // One for each part: what lies in a frame counts as one layer, and what is painted between two of them would cover both.
            let r = CGRect(x: f.minX * wide, y: size.height - f.maxY * wide, width: f.width * wide, height: f.height * wide), crop = SKCropNode(), mask = SKSpriteNode(color: .white, size: r.size)
            mask.position = CGPoint(x: r.midX, y: r.midY)
            (crop.maskNode, crop.zPosition, part.holder.zPosition) = (mask, CGFloat(n), 0)
            crop.addChild(part.holder)
            part.crop = crop
            addChild(crop)
        } else { addChild(part.holder) }
        parts.append(part)
    }
    /// Seen around the place `u_at`, and running out softly to both sides.
    private static let gleam = "void main() { vec4 c = texture2D(u_texture, v_tex_coord); float d = abs(v_tex_coord.x - u_at); gl_FragColor = c * (1.0 - smoothstep(0.22, 0.46, d)) * v_color_mix.a; }"

    // MARK: For a movie

    /// Under and over all that moves: the paper, the title. And what was seen before, which fades away over it.
    func lay(_ image: CGImage, at z: CGFloat) -> SKSpriteNode {
        let s = SKSpriteNode(texture: SKTexture(cgImage: image), size: size)
        (s.position, s.zPosition) = (CGPoint(x: size.width / 2, y: size.height / 2), z)
        addChild(s)
        return s
    }
    /// The film begins so many seconds after the page is seen; what moves by itself begins at once.
    var filmAt = 0.0
    /// Its own clock, and no screen it waits for.
    var isMovie = false { didSet { scaleMode = .fill } }
    func turn(to t: Double) { pose((t * moving.rate + 0.001).rounded(.down) / moving.rate) }
    /// One part for the page that lives in a browser: its picture, where that lies, and what it does by itself.
    struct Piece { var image: CGImage, room: CGRect, box: CGRect, alive: Alive, seed: Double, bends: Bool, isHung: Bool, isRight: Bool, isLeft: Bool, frame: CGRect? }
    var pieces: [Piece] {
        if let painted { return painted.pieces }
        return parts.map { p in
            let isCloth = p.limb?.kind == .cloth || p.limb?.kind == .hair, kind: Alive = isCloth ? .flutter : p.alive, bends = isLive && moving.bends && kind.bends && (isCloth || p.limb == nil)
            return Piece(image: p.image, room: p.room, box: p.box, alive: isLive && (bends || [.gust, .fall].contains(p.alive)) ? kind : .still, seed: p.seed, bends: bends, isHung: Self.isHung(p.limb, p.box), isRight: Self.isRight(p.limb, p.box, p.isLeft), isLeft: p.isLeft, frame: p.frame)
        }
    }
    /// How far the eyes of somebody are open at a moment.
    func eyes(of who: Int, at t: Double) -> [Double] { pose(t); return parts.filter { $0.actor == who && $0.face?.kind == .eyes }.map { Double($0.sprite.yScale) } }
    /// Whose each part is, in the order of `places`.
    var owners: [(who: Int?, limb: Limb.Kind?)] { parts.map { ($0.actor, $0.limb?.kind) } }
    /// Where every part is at a moment: two directions and a place, in points of the page counted from its top left corner, then how much of it is seen, how dark it is, and its layer.
    func places(at t: Double) -> [[Double]] {
        pose(t)
        if let painted { return painted.places() }
        let k = wide / Pad.wide, all = film?.poses(at: t - filmAt)
        return parts.map { p in
            // A face opens and closes in itself; snow and wind are moved by the player.
            let c = p.face == nil ? p.sprite.userData.flatMap { ($0["home"] as? NSValue)?.pointValue } ?? .zero : p.sprite.position, sx = p.face == nil ? 1 : p.sprite.xScale, sy = p.face == nil ? 1 : p.sprite.yScale
            // The page in a browser has one picture of a wing: there it is made narrower as a whole.
            let shut = p.folded.firstIndex { $0 === p.sprite.texture }.map { Self.folds[$0] } ?? 1
            func on(_ x: CGFloat, _ y: CGFloat) -> CGPoint { let q = p.joint.convert(CGPoint(x: (c.x + x * sx) * shut, y: c.y + y * sy), to: self); return CGPoint(x: q.x / k, y: (size.height - q.y) / k) }
            let o = on(0, 0), x = on(10 * k, 0), y = on(0, -10 * k), w = p.room.width / 2, h = p.room.height / 2
            let a = (x.x - o.x) / 10, b = (x.y - o.y) / 10, cc = (y.x - o.x) / 10, d = (y.y - o.y) / 10
            let dark = p.actor.flatMap { all?[$0]?.dark } ?? 0
            let out: [Double] = [a, b, cc, d, o.x - a * w - cc * h, o.y - b * w - d * h, p.holder.alpha * p.sprite.alpha, dark, p.outer.zPosition]
            return out
        }
    }
    /// How wide a wing is seen, from 1 open to nearly shut: slowly, as it is looked at for long. Whole beats in one round of the page.
    static func flap(_ t: Double, _ soft: Double) -> Double { 1 - 0.36 * soft * (0.5 - 0.5 * cos(t * 5.25)) }
    /// On a grid of squares a wing is seen in three widths, each with whole squares.
    static let folds: [CGFloat] = [1, 0.82, 0.64]
    static func fold(_ t: Double, _ soft: Double) -> Int { let f = flap(t, soft); return folds.indices.min { abs(folds[$0] - f) < abs(folds[$1] - f) } ?? 0 }
    /// The same picture with everything `by` as far from the line at `about`, square for square. All in points of the page; `from`: where the picture begins on it.
    nonisolated static func folded(_ i: CGImage, _ by: CGFloat, about: CGFloat, wide: CGFloat, from: CGFloat, grid: CGFloat) -> CGImage? {
        let w = i.width, h = i.height, k = CGFloat(w) / max(1, wide), space = CGColorSpace(name: CGColorSpace.sRGB)!, info = CGImageAlphaInfo.premultipliedLast.rawValue
        var d = [UInt32](repeating: 0, count: w * h), out = d
        guard grid > 0, let c = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: info) else { return nil }
        c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        let hinge = ((about + from) / grid).rounded() * grid
        for x in 0..<w {
            // Which square of the page this column lies in, and which one comes there.
            let at = (CGFloat(x) + 0.5) / k + from, square = (at / grid).rounded(.down), within = at - square * grid, middle = (square + 0.5) * grid, source = ((hinge + (middle - hinge) / by) / grid).rounded(.down) * grid + within
            let s = Int(((source - from) * k).rounded(.down))
            guard s >= 0, s < w else { continue }
            for y in 0..<h { out[y * w + x] = d[y * w + s] }
        }
        return CGContext(data: &out, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: info)?.makeImage()
    }
    static func isHung(_ limb: Limb?, _ box: CGRect) -> Bool { limb.map { abs($0.pivot.y * Pad.wide - box.minY) < abs($0.pivot.x * Pad.wide - box.minX) } ?? (box.height > box.width * 0.9) }
    static func isRight(_ limb: Limb?, _ box: CGRect, _ isLeft: Bool) -> Bool { limb.map { $0.pivot.x * Pad.wide > box.midX } ?? isLeft }

    override func update(_ now: TimeInterval) {
        if isMovie { return }
        if began == nil { began = now }
        let exact = now - (began ?? now) + from, t = (exact * moving.rate).rounded(.down) / moving.rate
        pose(t)
        frames += 1
        // The first picture is on the screen by then.
        if frames == 3 { onShown() }
        if film != nil, !ended, exact > lasts + 0.05 { ended = true; onEnd() }
    }
    private func pose(_ t: Double) {
        if let painted { return painted.pose(t, isLive: isLive, talk: speaking(t)) }
        let all = film?.poses(at: t - filmAt), k = wide / Pad.wide, soft = min(1, (t - from) / 0.9), talk = speaking(t)
        // Behind the one who sits on it, before the one who holds it: every part has its place, and some change them.
        let lifts = film?.lifts(at: t - filmAt) ?? [], ranks: [CGFloat] = lifts.isEmpty ? parts.indices.map(CGFloat.init) : { var r = parts.map { _ in CGFloat(0) }; for (n, i) in Choreography.stacked(parts.map(\.actor), lifts).enumerated() { r[i] = CGFloat(n) }; return r }()
        for (n, part) in parts.enumerated() {
            var p = part.actor.flatMap { all?[$0] } ?? Pose()
            let acts = p != Pose(), box = CGRect(x: part.box.minX / Pad.wide, y: part.box.minY / Pad.wide, width: part.box.width / Pad.wide, height: part.box.height / Pad.wide)
            // Who walks does not float at the same time, but breathes all the while.
            let breathes = acts && film?.isCalm == true && (part.alive == .breathe && !moving.isSharp || part.alive == .float && !p.rest.isSeated)
            if isLive, part.alive != .still, !acts || part.alive.bends || breathes {
                let l = part.alive.pose(t, part.whole ?? box, seed: part.whole == nil ? part.seed : part.beat, strength: soft)
                if let w = part.whole, !acts { p.about = CGPoint(x: w.midX, y: w.maxY) }
                let ground = part.whole.map { CGPoint(x: $0.midX, y: $0.maxY) } ?? CGPoint(x: box.midX, y: box.maxY), own = CGPoint(x: home(part.holder).x / wide, y: (size.height - home(part.holder).y) / wide), stood = p.place(ground, feet: own)
                p.by.x += l.by.x; p.by.y += l.by.y; p.turn += l.turn; p.wide *= l.wide; p.high *= l.high; p.alpha *= l.alpha
                // All that belongs to one body breathes around the same place on the ground, wherever it has gone.
                if breathes { let q = p.place(ground, feet: own); p.by.x += stood.x + l.by.x - q.x; p.by.y += stood.y + l.by.y - q.y }
            }
            let held = part.limb.map { p.bend($0) } ?? Bend()
            var bend = part.flaps ? 0 : held.turn
            if isLive, bend == 0, let limb = part.limb {
                switch limb.kind {
                // The fan of a peacock is as wide as the page: turned as far as the tail of a dog it would sweep over everything.
                case .tail: bend = sin(t * 2 + part.seed * 9) * 0.075 * min(1, 190 / max(part.box.width, part.box.height, 1)) * soft
                case .cloth, .hair: if !moving.bends { bend = sin(t * 3.5 + part.seed * 9) * 0.06 * soft }
                case .arm where part.alive == .bounce && swings: bend = (limb.number % 2 == 0 ? 1 : -1) * abs(p.by.y) / max(0.01, box.height) * 2.2
                default: break
                }
            }
            if isLive, !moving.bends, part.alive == .sway || part.alive == .flutter { p.turn += sin(t * (part.alive == .sway ? 1.25 : 3.5) + part.seed * 7) * (part.alive == .sway ? 0.016 : 0.045) * soft }
            let foot = home(part.holder), feet = CGPoint(x: foot.x / wide, y: (size.height - foot.y) / wide), now = { var q = p; if !moving.turns { (q.turn, q.rest.turn, q.rest.lean) = (0, 0, 0) }; if moving.isSharp, !acts { (q.wide, q.high) = (1, 1) }; return q.place(feet, feet: feet) }()
            var at = CGPoint(x: now.x * wide, y: size.height - now.y * wide), joint = home(part.joint)
            if !part.folded.isEmpty { part.sprite.texture = part.folded[isLive || acts ? Self.fold(t, soft) : 0] }
            if moving.turns {
                part.holder.zRotation = -p.tilt
                part.joint.zRotation = -bend
                // Both wings close towards the body at the same moment, and all that is on them with them.
                (part.joint.xScale, part.joint.yScale) = (held.wide * (part.flaps && (isLive || acts) ? Self.flap(t, soft) : 1), held.high)
            } else if bend != 0 || held != Bend() {
                // It cannot be turned on its grid, so a leg goes forward and up as a whole.
                let s = home(part.sprite), a = -bend, x = s.x * held.wide, y = s.y * held.high
                joint.x += x * cos(a) - y * sin(a) - s.x; joint.y += x * sin(a) + y * cos(a) - s.y
            }
            joint.x += held.by.x * wide; joint.y -= held.by.y * wide
            if moving.grid > 0 { let g = moving.grid * k; at = CGPoint(x: home(part.holder).x + ((at.x - home(part.holder).x) / g).rounded() * g, y: home(part.holder).y + ((at.y - home(part.holder).y) / g).rounded() * g); joint = CGPoint(x: home(part.joint).x + ((joint.x - home(part.joint).x) / g).rounded() * g, y: home(part.joint).y + ((joint.y - home(part.joint).y) / g).rounded() * g) }
            part.holder.position = at
            part.joint.position = joint
            let steady = moving.isSharp && !acts
            part.holder.xScale = (steady ? 1 : p.wide) * (p.isFlipped ? -1 : 1)
            part.holder.yScale = steady ? 1 : p.high * p.rest.high
            part.holder.alpha = part.isShade ? (p.air > 0 ? p.alpha * (1 - p.air) : p.rest.castsNone ? 0 : p.alpha) : p.alpha
            part.outer.zPosition = ranks[n]
            if let arm = p.over, part.limb == arm, let id = part.actor { part.outer.zPosition = (parts.indices.filter { parts[$0].actor == id }.map { ranks[$0] }.max() ?? 0) + 0.3 + ranks[n] * 0.0001 }
            if let id = part.actor, let pair = pairs.last(where: { t - filmAt >= $0.at && ($0.small.contains(id) || $0.large.contains(id)) }) {
                let top = parts.indices.filter { i in parts[i].actor.map(pair.large.contains) == true }.map { ranks[$0] }.max() ?? 0, own = ranks[n]
                part.outer.zPosition = pair.small.contains(id) ? max(own, top + 0.1 + own * 0.001) : part.limb?.kind == .arm ? max(own, top + 0.6) : own
            }
            shade(part, p.dark)
            if let face = part.face { look(part, face, t, talk, k, chew: p.chew, gaze: p.rest.gaze) } else if isLive { live(part, t, soft, k) }
        }
    }
    /// Eyes close for a moment, and a mouth opens as far as its owner is loud: both around the middle of the eyes or the mouth.
    private func look(_ part: Part, _ face: Face, _ t: Double, _ talk: (who: Int, level: Double)?, _ k: CGFloat, chew: Double?, gaze: CGPoint) {
        let home = (part.sprite.userData?["home"] as? NSValue)?.pointValue ?? .zero, seed = Double((part.actor ?? 0) % 11) / 11
        var high = 1.0, wide = 1.0
        switch face.kind {
        // A closed eye is still seen as a line: a small dot would be gone.
        case .eyes: high = isLive && !part.isFixed ? max(0.08 + 0.92 * Alive.open(t, seed: seed), min(1, 1.8 / max(0.1, part.box.height))) : 1
        case .mouth:
            // Who speaks while eating is seen speaking.
            let speaks = talk?.who == part.actor
            var l = speaks ? talk?.level ?? 0 : chew ?? 0
            if moving.isSharp { l = (l * 2).rounded() / 2 }
            switch part.mouth {
            case .line: part.sprite.alpha = l > 0.12 ? 0 : 1
            case .hole: part.sprite.alpha = l > 0.12 ? 1 : 0; (high, wide) = (0.35 + 0.65 * l, 0.8 + 0.2 * l)
            default: high = speaks || chew != nil ? 0.45 + 0.65 * l : 1
            }
        }
        let pivot = face.kind == .mouth ? on(CGPoint(x: part.box.midX, y: part.box.midY), k) : on(CGPoint(x: face.pivot.x * Pad.wide, y: face.pivot.y * Pad.wide), k), base = CGPoint(x: self.home(part.holder).x + self.home(part.joint).x, y: self.home(part.holder).y + self.home(part.joint).y), at = CGPoint(x: pivot.x - base.x, y: pivot.y - base.y)
        (part.sprite.xScale, part.sprite.yScale) = (wide, high)
        part.sprite.position = CGPoint(x: at.x + (home.x - at.x) * wide, y: at.y + (home.y - at.y) * high)
        if face.kind == .eyes { part.sprite.position.x += gaze.x * self.wide; part.sprite.position.y -= gaze.y * self.wide }
    }
    private func home(_ n: SKNode) -> CGPoint { (n.userData?["home"] as? NSValue)?.pointValue ?? .zero }
    private func shade(_ part: Part, _ dark: Double) {
        guard dark > 0 || part.sprite.colorBlendFactor > 0 else { return }
        let s = Shade(255, 255, 255).mixed(dark, of: Shade(46, 58, 118))
        for sprite in [part.sprite, part.twin].compactMap({ $0 }) { (sprite.color, sprite.colorBlendFactor) = (NSColor(srgbRed: s.r / 255, green: s.g / 255, blue: s.b / 255, alpha: 1), dark > 0 ? 1 : 0) }
    }
    /// What goes on inside a picture: it bends in the wind, snow falls through it, a gust runs along it.
    private func live(_ part: Part, _ t: Double, _ soft: Double, _ k: CGFloat) {
        let home = (part.sprite.userData?["home"] as? NSValue)?.pointValue ?? .zero
        switch part.alive {
        case .fall:
            guard let twin = part.twin else { break }
            let h = part.box.height * k, far = Alive.fallen(t, part.seed, high: part.box.height / Pad.wide) * h, aside = sin(t + part.seed * 5) * 5 * k, g = moving.grid > 0 ? moving.grid * k : 0.01
            let y = (far / g).rounded() * g, x = (aside / g).rounded() * g
            part.sprite.position = CGPoint(x: home.x + x, y: home.y - y)
            twin.position = CGPoint(x: home.x + x, y: home.y - y + h)
        case .gust:
            let q = Alive.gust(t, part.seed), w = part.sprite.size.width
            part.gleam?.floatValue = Float(0.5 + (part.isLeft ? -1 : 1) * (q * 2.1 - 1.05))
            part.sprite.position = CGPoint(x: home.x + (part.isLeft ? -1 : 1) * (q - 0.5) * w * 0.12, y: home.y + sin(t * 2 + part.seed * 6) * 2 * k)
        default:
            let isCloth = part.limb?.kind == .cloth || part.limb?.kind == .hair, kind: Alive = isCloth ? .flutter : part.alive
            guard moving.bends, kind.bends, isCloth || part.limb == nil else { break }
            // A flag is wider than high and fixed at its pole; a cape hangs from the shoulders.
            let isHung = Self.isHung(part.limb, part.box), across = kind == .flow ? 8 : 4, up = 7
            let from = Self.grid(across, up)
            var to: [vector_float2] = []
            to.reserveCapacity(from.count)
            for p in from {
                // In shares of what is drawn, without the empty margin around it.
                let x = (part.room.minX + CGFloat(p.x) * part.room.width - part.box.minX) / max(1, part.box.width), y = (CGFloat(p.y) * part.room.height - (part.room.maxY - part.box.maxY)) / max(1, part.box.height)
                let b = kind.bend(min(1, max(0, x)), min(1, max(0, y)), t, seed: part.seed, isHung: isHung, isRight: Self.isRight(part.limb, part.box, part.isLeft), strength: soft)
                to.append(vector_float2(p.x + Float(b.x * part.box.width / part.room.width), p.y + Float(b.y * part.box.height / part.room.height)))
            }
            part.sprite.warpGeometry = SKWarpGeometryGrid(columns: across, rows: up, sourcePositions: from, destinationPositions: to)
        }
    }
    private static var grids: [Int: [vector_float2]] = [:]
    private static func grid(_ across: Int, _ up: Int) -> [vector_float2] {
        if let g = grids[across * 100 + up] { return g }
        let new = (0...up).flatMap { y in (0...across).map { vector_float2(Float($0) / Float(across), Float(y) / Float(up)) } }
        grids[across * 100 + up] = new
        return new
    }
    /// For a picture of one moment, in tests.
    func still(at t: Double) { pose(t) }
}

/// Shows a stage over the page, and says when it is seen.
struct StageView: NSViewRepresentable {
    let scene: StageScene
    func makeNSView(context: Context) -> SKView {
        let v = SKView()
        (v.allowsTransparency, v.preferredFramesPerSecond, v.ignoresSiblingOrder) = (true, 60, true)
        v.presentScene(scene)
        return v
    }
    func updateNSView(_ v: SKView, context: Context) { if v.scene !== scene { v.presentScene(scene) } }
    static func dismantleNSView(_ v: SKView, coordinator: ()) { v.presentScene(nil) }
}

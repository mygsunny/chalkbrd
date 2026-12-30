import SpriteKit

/// A painted page on the stage: the place behind, the ones in front, and what falls between us and them. The camera comes slowly nearer and goes back, those in front move a little
/// more than what is far away; they breathe, the wind is in their hair, they blink, and the mouth is open while they speak.
@MainActor final class PaintedLayers {
    private let page: Painted, size: CGSize, back: SKSpriteNode, front: SKSpriteNode?, cover: SKSpriteNode?
    /// Each face by itself: its closed eyes and its open mouth, and when it blinks.
    private struct Face { var who: Painted.Who, shut: SKSpriteNode?, talk: SKSpriteNode?, seed: Double }
    private let faces: [Face]
    private var flakes: [(node: SKSpriteNode, x: Double, y: Double, big: Double, fast: Double, turn: Double)] = []
    private static let across = 22, up = 14
    private let grid: [vector_float2]
    /// After so long everything is where it was.
    static let round = Alive.round
    private let face: CGRect, heads: [CGRect]
    /// The picture of every node, for the page that lives in a browser.
    private var images: [ObjectIdentifier: CGImage] = [:]

    init?(_ page: Painted, in scene: SKScene, width: CGFloat, photo: (UUID) -> NSImage?) {
        var images: [ObjectIdentifier: CGImage] = [:]
        func sprite(_ id: UUID?) -> SKSpriteNode? {
            guard let id, let image = photo(id)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
            let t = SKTexture(cgImage: image)
            t.filteringMode = .linear
            let node = SKSpriteNode(texture: t)
            images[ObjectIdentifier(node)] = image
            return node
        }
        let isCut = page.back != nil && page.front != nil
        guard let back = sprite(isCut ? page.back : page.full) else { return nil }
        (self.page, self.back, size) = (page, back, CGSize(width: width, height: width * Pad.height))
        front = isCut ? sprite(page.front) : nil
        cover = isCut ? sprite(page.cover) : nil
        faces = page.everyone.enumerated().map { i, w in Face(who: w, shut: sprite(w.shut?.file), talk: sprite(w.talk?.file), seed: (0.37 + Double(i) * 0.291).truncatingRemainder(dividingBy: 1)) }
        face = page.face ?? CGRect(x: 0.4, y: 0.15, width: 0.2, height: 0.25)
        heads = page.everyone.map(\.head).filter { $0.width > 0 }.isEmpty ? [face] : page.everyone.map(\.head).filter { $0.width > 0 }
        grid = (0...Self.up).flatMap { y in (0...Self.across).map { vector_float2(Float($0) / Float(Self.across), Float(y) / Float(Self.up)) } }
        for (z, node) in ([back, front] + faces.map(\.shut) + faces.map(\.talk)).enumerated() { if let node { node.zPosition = z < 2 ? CGFloat(z) : 2 + CGFloat(z) * 0.01; scene.addChild(node) } }
        if let cover { cover.zPosition = 4; scene.addChild(cover) }
        self.images = images
        fall(scene)
    }
    private var nodes: [SKSpriteNode] { ([back, front] + faces.map(\.shut) + faces.map(\.talk) + [cover]).compactMap { $0 } + flakes.map(\.node) }
    /// As the parts of a drawn page are handed over: a picture and the room it has, and where that is at a moment.
    var pieces: [StageScene.Piece] {
        nodes.compactMap { n in images[ObjectIdentifier(n)].map { i in let r = room(n, i); return .init(image: i, room: r, box: r, alive: .still, seed: 0, bends: false, isHung: false, isRight: false, isLeft: false, frame: nil) } }
    }
    private func room(_ n: SKSpriteNode, _ i: CGImage) -> CGRect { let own = faces.first { $0.shut === n }?.who.shut ?? faces.first { $0.talk === n }?.who.talk, w = flakes.contains { $0.node === n } ? 12 : Pad.wide * (own?.box.width ?? page.box.width); return CGRect(x: 0, y: 0, width: w, height: w * CGFloat(i.height) / CGFloat(i.width)) }
    func places() -> [[Double]] {
        let k = size.width / Pad.wide
        return nodes.compactMap { n in images[ObjectIdentifier(n)].map { i in
            let r = room(n, i), x = n.size.width / k / r.width, y = n.size.height / k / r.height, c = cos(n.zRotation), s = sin(n.zRotation), at = CGPoint(x: n.position.x / k, y: (size.height - n.position.y) / k), a = x * c, b = -x * s, e = y * s, d = y * c
            return [a, b, e, d, at.x - a * r.width / 2 - e * r.height / 2, at.y - b * r.width / 2 - d * r.height / 2, n.isHidden ? 0 : n.alpha, 0, n.zPosition]
        } }
    }
    private func on(_ r: CGRect) -> CGRect { CGRect(x: r.minX * size.width, y: size.height - r.maxY * size.width, width: r.width * size.width, height: r.height * size.width) }
    private func lay(_ node: SKSpriteNode, _ r: CGRect, _ k: CGFloat, _ by: CGPoint) {
        let b = on(r), c = CGPoint(x: face.midX * size.width, y: size.height - face.midY * size.width)
        node.size = CGSize(width: b.width * k, height: b.height * k)
        node.position = CGPoint(x: c.x + (b.midX - c.x) * k + by.x, y: c.y + (b.midY - c.y) * k + by.y)
    }
    /// `talk`: whose sentence is heard, by its step, and how loud it is just now.
    func pose(_ t: Double, isLive: Bool, talk: (who: Int, level: Double)?) {
        let near = isLive ? 0.5 - 0.5 * cos(t / Self.round * 2 * .pi) : 0, w = size.width
        lay(back, page.box, 1.02 + 0.03 * near, CGPoint(x: -w * 0.004 * near, y: 0))
        // Without anybody cut out all of it moves as one, and so does who stands behind a table, or would slide along its edge.
        let isOne = front == nil || cover != nil, k = 1.02 + (isOne ? 0.03 : 0.06) * near, by = CGPoint(x: w * (isOne ? -0.004 : 0.003) * near, y: 0)
        if let cover { lay(cover, page.box, 1.02 + 0.03 * near, CGPoint(x: -w * 0.004 * near, y: 0)) }
        if let front { lay(front, page.box, k, by); if isLive { front.warpGeometry = warp(t) } }
        for f in faces {
            if let node = f.shut, let p = f.who.shut { lay(node, p.box, k, by); node.isHidden = !(isLive && Alive.open(t, seed: f.seed) < 0.45) }
            // Open and closed in turn while there is a voice, as in every such film. A page that knows only one face lets that one speak.
            if let node = f.talk, let p = f.who.talk { lay(node, p.box, k, by); node.isHidden = !(talk.map { $0.level > 0.3 && (page.faces == nil || f.who.says.contains($0.who)) } ?? false) }
        }
        guard isLive else { return }
        for (i, f) in flakes.enumerated() { move(f.node, f, t, i) }
    }
    static func ease(_ x: Double) -> Double { let p = min(1, max(0, x)); return p * p * (3 - 2 * p) }
    /// How far a point is moved by wind and breath, in shares of the width of the page. `x`, `y` in places of the page. The face itself keeps still.
    static func breath(_ x: Double, _ y: Double, _ t: Double, face f: CGRect) -> CGPoint {
        let a = 2 * .pi / round, dx = (x - f.midX) / max(0.01, f.width), dy = (f.midY - y) / max(0.01, f.height), far = hypot(dx, dy)
        let hair = ease((far - 0.62) / 0.9) * ease((f.maxY + f.height * 0.55 - y) / (f.height * 0.5)), low = ease((y - f.maxY) / (f.height * 1.4)), reach = min(1, f.width / 0.12)
        let sway = sin(t * a * 6 - dx * 1.6) * 0.6 + sin(t * a * 10 - dx * 3 + dy * 2) * 0.4
        return CGPoint(x: hair * sway * 0.0052 * reach, y: (hair * sin(t * a * 7 - dx * 2) * 0.35 + low * sin(t * a * 5) * 0.32) * 0.0052 * reach)
    }
    /// With several of them the nearest one counts, and no face is moved by the wind in the hair of another.
    static func breath(_ x: Double, _ y: Double, _ t: Double, faces: [CGRect]) -> CGPoint {
        func far(_ f: CGRect) -> Double { hypot((x - f.midX) / max(0.01, f.width), (y - f.midY) / max(0.01, f.height)) }
        guard let near = faces.min(by: { far($0) < far($1) }) else { return .zero }
        let d = breath(x, y, t, face: near), calm = faces.map { ease((far($0) - 0.5) / 0.25) }.min() ?? 1
        return faces.count == 1 ? d : CGPoint(x: d.x * calm, y: d.y * calm)
    }
    private func warp(_ t: Double) -> SKWarpGeometryGrid {
        let b = page.box
        return SKWarpGeometryGrid(columns: Self.across, rows: Self.up, sourcePositions: grid, destinationPositions: grid.map { p in
            let x = b.minX + Double(p.x) * b.width, y = b.maxY - Double(p.y) * b.height, d = Self.breath(x, y, t, faces: heads)
            return vector_float2(p.x + Float(d.x / b.width), p.y + Float(d.y / b.height))
        })
    }

    // MARK: What falls

    private func fall(_ scene: SKScene) {
        let count = switch page.weather { case .none: 0; case .rain: 90; case .snow: 70; case .petals, .leaves: 26; case .dust, .stars: 34 }
        guard count > 0, let texture = Self.flake(page.weather) else { return }
        func chance(_ i: Int, _ k: Int) -> Double { let x = sin(Double(i * 13 + k * 7) * 12.9898 + 4.1) * 43758.5453; return x - x.rounded(.down) }
        for i in 0..<count {
            let node = SKSpriteNode(texture: texture)
            images[ObjectIdentifier(node)] = texture.cgImage()
            node.zPosition = i % 4 == 0 ? 0.5 : 10
            scene.addChild(node)
            // Whole rounds in one round of the page, so that it goes on without a jump.
            flakes.append((node, chance(i, 1), chance(i, 2), 0.6 + chance(i, 3) * 0.8, Double(page.weather == .rain ? 18 + i % 7 : page.weather == .snow ? 2 + i % 2 : 1 + i % 2), chance(i, 4) * 6))
        }
    }
    private func move(_ node: SKSpriteNode, _ f: (node: SKSpriteNode, x: Double, y: Double, big: Double, fast: Double, turn: Double), _ t: Double, _ i: Int) {
        let p = t / Self.round, k = size.width / 1000, a = p * 2 * .pi
        switch page.weather {
        case .dust, .stars:
            node.position = CGPoint(x: (f.x + 0.012 * sin(a * 2 + f.turn)) * size.width, y: (f.y + 0.02 * sin(a * f.fast + f.turn * 2)) * size.height)
            node.alpha = 0.25 + 0.65 * (0.5 + 0.5 * sin(a * (4 + Double(i % 5)) + f.turn))
            node.size = CGSize(width: 9 * f.big * k, height: 9 * f.big * k)
        default:
            let y = (f.y + p * f.fast).truncatingRemainder(dividingBy: 1), drift = page.weather == .rain ? 0.05 : 0.22, side = sin(a * (3 + Double(i % 3)) + f.turn) * (page.weather == .rain ? 0 : 0.018)
            node.position = CGPoint(x: ((f.x + y * drift + side).truncatingRemainder(dividingBy: 1.1) - 0.05) * size.width, y: (1.08 - y * 1.16) * size.height)
            let big = (page.weather == .rain ? 26 : page.weather == .snow ? 8 : 17) * f.big * k
            node.size = page.weather == .rain ? CGSize(width: big * 0.09, height: big) : CGSize(width: big, height: page.weather == .snow ? big : big * (0.35 + 0.35 * abs(sin(a * (5 + Double(i % 3)) + f.turn))))
            node.zRotation = page.weather == .rain ? -0.08 : page.weather == .snow ? 0 : a * Double(2 + i % 3) + f.turn
            node.alpha = page.weather == .rain ? 0.45 : 0.92
        }
    }
    private static func flake(_ w: Painted.Weather) -> SKTexture? {
        let n = 48.0, c = CGContext(data: nil, width: 48, height: 48, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let c else { return nil }
        switch w {
        case .petals, .leaves:
            c.setFillColor(w == .petals ? CGColor(srgbRed: 1, green: 0.84, blue: 0.9, alpha: 1) : CGColor(srgbRed: 0.93, green: 0.6, blue: 0.24, alpha: 1))
            c.move(to: CGPoint(x: 2, y: n / 2)); c.addQuadCurve(to: CGPoint(x: n - 2, y: n / 2), control: CGPoint(x: n / 2, y: n * 1.25)); c.addQuadCurve(to: CGPoint(x: 2, y: n / 2), control: CGPoint(x: n / 2, y: -n * 0.25)); c.fillPath()
        case .rain: c.setFillColor(CGColor(srgbRed: 0.88, green: 0.94, blue: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: n, height: n))
        default:
            let warm = w == .dust ? CGColor(srgbRed: 1, green: 0.95, blue: 0.75, alpha: 1) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
            guard let g = CGGradient(colorsSpace: nil, colors: [warm, warm.copy(alpha: 0)!] as CFArray, locations: [w == .snow ? 0.55 : 0.12, 1]) else { return nil }
            c.drawRadialGradient(g, startCenter: CGPoint(x: n / 2, y: n / 2), startRadius: 0, endCenter: CGPoint(x: n / 2, y: n / 2), endRadius: n / 2, options: [])
        }
        return c.makeImage().map { SKTexture(cgImage: $0) }
    }
}

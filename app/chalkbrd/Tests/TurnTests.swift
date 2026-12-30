import SwiftUI
import Testing
@testable import chalkbrd

@Suite struct TurnTests {
    /// A thing of every kind of stroke, a photo and a drawing by hand.
    private func page() -> BoardPage {
        func item(_ s: PadItem.Shape, _ text: String = "") -> PadItem { PadItem(shape: s, text: text, color: .blue, isQuiet: false) }
        var arm = item(.line([CGPoint(x: 0.32, y: 0.2), CGPoint(x: 0.4, y: 0.24)], tip: false, closed: false, smooth: false))
        arm.limb = Limb(kind: .arm, number: 1, pivot: CGPoint(x: 0.32, y: 0.2))
        var p = BoardPage(steps: [Step(id: 1, name: "house", sketch: [
            item(.box(CGRect(x: 0.2, y: 0.15, width: 0.2, height: 0.1), round: false)), item(.box(CGRect(x: 0.22, y: 0.16, width: 0.05, height: 0.03), round: true)), arm,
            item(.box(CGRect(x: 0.28, y: 0.16, width: 0.1, height: 0.04), round: false), "Shop"), item(.text(at: CGPoint(x: 0.22, y: 0.22), centred: false, big: false), "Open"),
            Repeat(["k": "rows", "p": [300, 200, 380, 240], "n": [3, 2], "f": "box"], in: nil).map { item(.many($0)) } ?? item(.text(at: .zero, centred: true, big: false), "missing")], faces: .left)])
        p.photos = [Photo(box: CGRect(x: 0.6, y: 0.1, width: 0.2, height: 0.1))]
        p.ink = [HandLine(ink: .red, points: [CGPoint(x: 0.1, y: 0.4), CGPoint(x: 0.3, y: 0.45), CGPoint(x: 0.2, y: 0.5)], sheet: UUID(), number: 1)]
        return p
    }
    private func near(_ a: CGRect, _ b: CGRect, _ by: Double = 0.003) -> Bool { abs(a.minX - b.minX) < by && abs(a.minY - b.minY) < by && abs(a.maxX - b.maxX) < by && abs(a.maxY - b.maxY) < by }

    @Test func aQuarterTurnStandsItUpAndFourBringItBack() throws {
        for n in 0..<3 {
            var p = page()
            let before = p, l = p.layers[n], c = l.box.middle
            p.turn(l.id, by: .pi / 2)
            let b = try #require(p.layers.first { $0.id == l.id }).box
            #expect(near(b, CGRect(x: c.x - l.box.height / 2, y: c.y - l.box.width / 2, width: l.box.height, height: l.box.width), 0.006), "\(l.name) \(l.box) \(b)")
            for other in p.layers where other.id != l.id { #expect(other == before.layers.first { $0.id == other.id }) }
            for _ in 0..<3 { p.turn(l.id, by: .pi / 2) }
            #expect(near(try #require(p.layers.first { $0.id == l.id }).box, l.box, 0.006))
            #expect(p.items.allSatisfy { $0.turn == nil } && p.photos[0].turn == nil)
        }
    }
    /// Its joints go along, or an arm would wave beside the body.
    @Test func jointsAndWordsTurnWithIt() throws {
        var p = page()
        let l = p.layers.first { $0.name == "house" }!, c = l.box.middle, old = p.items
        p.turn(l.id, by: 0.7)
        let q = old[2].limb!.pivot.turned(0.7, about: c), now = p.items[2].limb!.pivot
        #expect(hypot(q.x - now.x, q.y - now.y) < 1e-9 && p.items[2].bounds.contains(now))
        #expect([3, 4, 5].allSatisfy { abs((p.items[$0].turn ?? 0) - 0.7) < 1e-9 } && p.items[3].text == "Shop")
        // Where it is seen it is taken hold of.
        #expect(p.layer(at: p.items[3].hub) == l.id)
        // Larger afterwards, it keeps its turn; and it is kept in the file.
        p.transform(l.id, by: .zero, scale: 1.5)
        #expect(abs((p.items[3].turn ?? 0) - 0.7) < 1e-9)
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(p)) == p)
        #expect(p.told(1).contains("turned 40 degrees"))
    }
    @Test func flippedTwiceItIsAsItWas() throws {
        for (n, down) in [(0, false), (0, true), (1, false), (1, true), (2, false), (2, true)] {
            var p = page()
            let before = p, l = p.layers[n]
            p.flip(l.id, isUpsideDown: down)
            #expect(p != before && near(p.layers.first { $0.id == l.id }!.box, l.box, 0.006), "\(l.name)")
            if l.id.step != nil { #expect(p.steps[0].faces == .right && p.items[3].text == "Shop" && p.items[3].turn == nil && p.items[4].turn == nil, "words stay as they are read") }
            p.flip(l.id, isUpsideDown: down)
            #expect(near(p.layers.first { $0.id == l.id }!.box, l.box, 0.001) && p.steps[0].faces == .left && p.photos[0].isFlipped == nil && p.photos[0].turn == nil)
            for (a, b) in zip(p.items, before.items) { #expect(near(a.bounds, b.bounds, 0.0001)) }
        }
    }
    /// It is painted the way it is kept: a lying box with a word stands, and nothing is cut off, also where things move.
    @Test func turnedWordsAreSeenTurned() throws {
        var p = BoardPage(steps: [Step(id: 1, name: "sign", sketch: [PadItem(shape: .box(CGRect(x: 0.3, y: 0.25, width: 0.4, height: 0.06), round: false), text: "SHOP", color: .red, isQuiet: false)])])
        func ink(_ p: BoardPage) throws -> CGRect {
            let r = ImageRenderer(content: Pieces(page: p, show: p.pieces, style: .finePen, width: 600)); r.scale = 1
            let i = try #require(r.cgImage), w = i.width, h = i.height, c = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
            let d = c.data!.assumingMemoryBound(to: UInt8.self)
            var box = CGRect.null
            for y in stride(from: 0, to: h, by: 2) { for x in stride(from: 0, to: w, by: 2) where d[(y * w + x) * 4 + 3] > 60 { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) } }
            return box
        }
        let flat = try ink(p)
        p.turn(.step(1), by: .pi / 2)
        let up = try ink(p)
        #expect(flat.width > flat.height * 4 && abs(up.width - flat.height) < 8 && abs(up.height - flat.width) < 8 && hypot(up.midX - flat.midX, up.midY - flat.midY) < 4, "\(flat) \(up)")
    }
    /// Turned by 20 degrees and taken hold of again it stands upright at none, and not at the 20 it was left at.
    @Test func itRestsWhereItFirstStood() throws {
        let deg = Double.pi / 180
        for n in 0..<3 {
            var p = page()
            let id = p.layers[n].id
            #expect(p.tilt(id) == 0)
            p.turn(id, by: 20 * deg)
            #expect(abs(p.tilt(id) - 20 * deg) < 1e-9)
            // Back to within two degrees of upright: it stands. Near where it was left it does not rest.
            #expect(abs(LayerHandles.rested(-18 * deg, from: p.tilt(id)) + 20 * deg) < 1e-9)
            #expect(LayerHandles.rested(1 * deg, from: p.tilt(id)) == 1 * deg && abs(LayerHandles.rested(71 * deg, from: p.tilt(id)) - 70 * deg) < 1e-9)
            p.turn(id, by: LayerHandles.rested(-18 * deg, from: p.tilt(id)))
            let now = p.layers.first { $0.id == id }!.box, was = page().layers[n].box
            #expect(abs(p.tilt(id)) < 1e-9 && abs(now.width - was.width) < 0.006 && abs(now.height - was.height) < 0.006)
            // In the mirror it leans to the other side.
            p.turn(id, by: 0.3); p.flip(id)
            #expect(abs(p.tilt(id) + 0.3) < 1e-9)
            #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(p)) == p)
        }
        var p = page()
        let two = [p.layers[0].id, p.layers[1].id]
        p.turn(two, by: 0.4)
        #expect(abs(p.tilt(two) - 0.4) < 1e-9)
        p.turn(two[0], by: 0.2)
        #expect(p.tilt(two) == 0)
    }
    @Test func itRestsAtEveryEighth() { #expect(LayerHandles.rested(0.03) == 0 && LayerHandles.rested(.pi / 2 - 0.04) == .pi / 2 && LayerHandles.rested(0.4) == 0.4)
        let deg = Double.pi / 180
        for n in -8...8 { for off in [-5.5, 0, 5.5] { #expect(abs(LayerHandles.rested((Double(n) * 45 + off - 20) * deg, from: 20 * deg) - (Double(n) * 45 - 20) * deg) < 1e-9) }; #expect(LayerHandles.rested((Double(n) * 45 + 7) * deg) == (Double(n) * 45 + 7) * deg) }
    }

    // MARK: The drawing it was made of

    private func drawn() -> (BoardPage, [HandLine]) {
        func ring(_ x: Double, _ y: Double, _ r: Double) -> HandLine { HandLine(ink: .blue, points: (0...20).map { let a = Double($0) / 10 * .pi; return CGPoint(x: x + r * cos(a), y: y + r * sin(a)) }) }
        // A head on a body, and a ball beside it: all in one colour.
        let head = ring(0.25, 0.15, 0.05), body = HandLine(ink: .blue, points: [CGPoint(x: 0.25, y: 0.2), CGPoint(x: 0.25, y: 0.28), CGPoint(x: 0.25, y: 0.4)]), ball = ring(0.5, 0.35, 0.06)
        func box(_ r: CGRect) -> PadItem { PadItem(shape: .box(r, round: true), text: "", color: .orange, isQuiet: false) }
        let p = BoardPage(steps: [Step(id: 1, name: "floor", sketch: [box(CGRect(x: 0, y: 0.4, width: 1, height: 0.2))]), Step(id: 2, name: "boy", sketch: [box(CGRect(x: 0.19, y: 0.1, width: 0.13, height: 0.31))]), Step(id: 3, name: "ball", sketch: [box(CGRect(x: 0.4, y: 0.28, width: 0.12, height: 0.12))])])
        return (p, [head, body, ball])
    }
    @Test func everyThingKeepsItsOwnChalk() throws {
        var (p, lines) = drawn()
        p.remember(lines, for: [.step(1), .step(2), .step(3)])
        #expect(p.steps.map { $0.drawn?.lines.map(\.id) ?? [] } == [[], [lines[0].id, lines[1].id], [lines[2].id]])
        #expect(p.layers.map(\.hasDrawing) == [false, true, true])
        // Shown, it is the chalk that is seen, picked and framed, in the same place among the layers.
        p.showDrawing(.step(3), true)
        #expect(p.pieces.last == .drawn(3) && !p.pieces.contains(.line(2)) && p.pieces.contains(.line(1)) && near(p.layers[2].box, HandLine.box([lines[2]]), 1e-9))
        #expect(p.layer(at: CGPoint(x: 0.56, y: 0.35)) == .step(3))
        p.arrange(.step(3), to: 1)
        #expect(p.pieces == [.line(0), .drawn(3), .line(1)])
        // It goes along with whatever is done to the thing, whichever of the two is seen.
        let was = p.steps[2], chalk = p.original(3)!
        p.transform(.step(3), by: CGPoint(x: 0.1, y: -0.05), scale: 1.2); p.turn(.step(3), by: 0.5); p.flip(.step(3))
        p.showDrawing(.step(3), false)
        #expect(p.asDrawn == nil && p.pieces.contains(.line(2)))
        let a = was.sketch[0].bounds.middle, b = chalk[0].box.middle, a2 = p.steps[2].sketch[0].bounds.middle, b2 = p.original(3)![0].box.middle
        #expect(abs(hypot(a.x - b.x, a.y - b.y) * 1.2 - hypot(a2.x - b2.x, a2.y - b2.y)) < 0.004 && a2 != a)
        p.setHidden(.step(3), true); p.showDrawing(.step(3), true)
        #expect(!p.pieces.contains(.drawn(3)))
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(p)) == p)
        // Nothing to show where nothing was drawn.
        p.showDrawing(.step(1), true)
        #expect(p.asDrawn == [.step(3)])
    }
    /// Walked, moved by the AI or changed: the chalk is where the thing is, and what is new is seen.
    @Test func theChalkFollowsItsThing() {
        var (p, lines) = drawn()
        p.remember(lines, for: [.step(2), .step(3)])
        func at(_ p: BoardPage) -> CGPoint { HandLine.box(p.original(3)!).middle }
        let old = at(p)
        p.showDrawing(.step(3), true)
        p.steps[2].sketch[0] = p.steps[2].sketch[0].mapped(1) { CGPoint(x: $0.x + 0.2, y: $0.y - 0.1) }
        #expect(abs(at(p).x - old.x - 0.2) < 1e-6 && abs(at(p).y - old.y + 0.1) < 1e-6)
        p.play([Deed(verb: .hop, who: [3], at: 0, lasts: 1)])
        #expect(p.asDrawn == nil)
        // A stripe on the ball.
        p.showDrawing(.step(3), true)
        let was = p
        p.steps.append(Step(id: 4, name: "stripe", sketch: [PadItem(shape: .line([CGPoint(x: 0.6, y: 0.2), CGPoint(x: 0.7, y: 0.2)], tip: false, closed: false, smooth: false), text: "", color: .red, isQuiet: false)], on: 3))
        p.uncover(since: was)
        #expect(p.asDrawn == nil)
        // The ball becomes a melon and keeps the drawing.
        p.steps[2].sketch[0] = p.steps[2].sketch[0]; p.steps.removeLast()
        var wipe = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false); wipe.erases = [2]
        p.steps.append(Step(id: 5, name: "melon", sketch: [wipe, PadItem(shape: .box(CGRect(x: 0.6, y: 0.2, width: 0.2, height: 0.1), round: true), text: "", color: .green, isQuiet: false)]))
        p.inherit([5])
        #expect(p.original(5)?.map(\.id) == [lines[2].id] && p.steps[2].drawn == nil && p.layers.last?.hasDrawing == true)
    }
    /// What goes over nearly the whole page was drawn by hand as well; and chalk that fits nothing is given to nobody.
    @Test func aLargeDrawingHasItsChalkToo() {
        func box(_ r: CGRect) -> PadItem { PadItem(shape: .box(r, round: false), text: "", color: .green, isQuiet: false) }
        var p = BoardPage(steps: [Step(id: 1, name: "train", sketch: [box(CGRect(x: 0.02, y: 0.2, width: 0.95, height: 0.25))]), Step(id: 2, name: "ball", sketch: [box(CGRect(x: 0.45, y: 0.5, width: 0.05, height: 0.05))])])
        let train = HandLine(ink: .blue, points: [CGPoint(x: 0.03, y: 0.2), CGPoint(x: 0.95, y: 0.21), CGPoint(x: 0.95, y: 0.44), CGPoint(x: 0.03, y: 0.45)])
        p.remember([train], for: [.step(2)], isSure: true)
        #expect(p.steps[1].drawn == nil)
        p.remember([train], for: [.step(1), .step(2)])
        #expect(p.steps[0].drawn?.lines == [train] && p.steps[1].drawn == nil)
    }
    @Test func aTurnedPhotoReachesTheEdge() {
        var p = BoardPage(); p.photos = [Photo(box: CGRect(x: 0.2, y: 0.15, width: 0.6, height: 0.3))]
        let id = LayerID.photo(p.photos[0].id)
        p.turn(id, by: .pi / 2)
        p.transform(id, by: CGPoint(x: -0.6, y: -0.6))
        #expect(near(p.layers[0].box, CGRect(x: 0, y: 0, width: 0.3, height: 0.6), 0.001))
    }
}

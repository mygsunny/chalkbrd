import CoreGraphics
import Foundation
import Testing
@testable import chalkbrd

/// Nothing of a creature moves without the rest: the butterfly over the city, whose body went up and down between still wings, and whose dots slid over them.
@Suite struct GlueTests {
    private let left = Limb(kind: .wing, number: 1, pivot: CGPoint(x: 0.48, y: 0.3)), right = Limb(kind: .wing, number: 2, pivot: CGPoint(x: 0.52, y: 0.3)), head = Limb(kind: .head, number: 1, pivot: CGPoint(x: 0.5, y: 0.25))
    private func area(_ r: CGRect, _ limb: Limb?) -> PadItem { var i = PadItem(shape: .box(r, round: true), text: "", color: nil, isQuiet: false); i.limb = limb; return i }
    private func line(_ p: [CGPoint], dots: Bool = false, _ limb: Limb? = nil) -> PadItem { var i = PadItem(shape: .line(p, tip: false, closed: false, smooth: !dots), text: "", color: nil, isQuiet: false); i.limb = limb; if dots { i.paint = Paint(tint: 0xFFFFFF, name: "paper", manner: "dot") }; return i }
    /// Wings, a row of dots over both, a vein nobody named, the trunk, the head and a face.
    private func butterfly(alive: Alive? = .flutter, over: PadItem? = nil) -> BoardPage {
        let dots = line([0.3, 0.33, 0.36, 0.64, 0.67].map { CGPoint(x: $0, y: 0.24) }, dots: true)
        var eyes = area(CGRect(x: 0.49, y: 0.21, width: 0.01, height: 0.01), head); eyes.face = Face(kind: .eyes, pivot: CGPoint(x: 0.5, y: 0.21))
        let sketch = [area(CGRect(x: 0.25, y: 0.15, width: 0.24, height: 0.2), left), area(CGRect(x: 0.51, y: 0.15, width: 0.24, height: 0.2), right), over ?? dots, line([CGPoint(x: 0.44, y: 0.27), CGPoint(x: 0.36, y: 0.22)]),
                      line([CGPoint(x: 0.5, y: 0.26), CGPoint(x: 0.5, y: 0.3), CGPoint(x: 0.5, y: 0.4)]), area(CGRect(x: 0.48, y: 0.19, width: 0.04, height: 0.06), head), eyes]
        return BoardPage(steps: [Step(id: 1, name: "Hill", sketch: [area(CGRect(x: 0, y: 0.5, width: 1, height: 0.2), nil)]), Step(id: 2, name: "Butterfly", sketch: sketch, alive: alive), Step(id: 3, name: "Flag", sketch: [area(CGRect(x: 0.8, y: 0.1, width: 0.1, height: 0.06), nil)], alive: .flutter)])
    }
    @Test func aCreatureIsNoCloth() {
        let p = butterfly().glued()
        #expect(p.steps[1].alive == .float && p.steps[2].alive == .flutter && p.steps[0].alive == nil)
        #expect(butterfly(alive: .breathe).glued().steps[1].alive == .breathe && butterfly(alive: nil).glued().steps[1].alive == nil)
    }
    @Test func theDotsBelongToTheWingTheyLieOn() {
        let before = butterfly(), p = before.glued()
        // Two rows now, with all five dots, one for each wing; the vein goes with its wing, and the trunk stays the trunk.
        let rows = p.steps.flatMap(\.sketch).filter { $0.paint?.manner == "dot" }
        #expect(rows.count == 2 && Set(rows.compactMap(\.limb)) == [left, right] && rows.map(\.outline.count).reduce(0, +) == 5)
        for r in rows { #expect(r.outline.allSatisfy { ($0.x < 0.5) == (r.limb == left) }) }
        #expect(p.steps[1].sketch[3].limb == left && p.steps[1].sketch[4].limb == nil && p.flapping == [left, right])
        // Every line keeps its number, and the page itself is not touched.
        #expect(Array(p.items.prefix(before.items.count)).count == before.items.count && p.steps[2] == before.steps[2] && p.root(p.steps[3]) == 2)
        #expect(p.glued().items.count == p.items.count)
    }
    /// A brush stroke over both wings cannot be parted: then they keep still.
    @Test func whatHoldsTwoWingsTogetherHoldsThemStill() {
        let p = butterfly(over: line([CGPoint(x: 0.3, y: 0.2), CGPoint(x: 0.4, y: 0.19), CGPoint(x: 0.6, y: 0.19), CGPoint(x: 0.7, y: 0.2)])).glued()
        #expect(p.flapping.isEmpty && !p.steps[1].sketch.contains { $0.limb?.kind == .wing } && p.steps[1].sketch.contains { $0.limb?.kind == .head })
    }
    /// A thick trunk of clay lies on the roots of all wings, and is no strap around them.
    @Test func aThickTrunkDoesNotHoldTheWings() {
        var p = butterfly(); p.steps[1].sketch[4] = area(CGRect(x: 0.44, y: 0.2, width: 0.12, height: 0.18), nil)
        #expect(p.glued().flapping == [left, right] && p.glued().steps[1].sketch[4].limb == nil)
    }
    /// Seen from the side a bird has both wings on one side: they are not squeezed.
    @Test func aBirdFromTheSideDoesNotFlapLikeAButterfly() {
        let a = Limb(kind: .wing, number: 1, pivot: CGPoint(x: 0.5, y: 0.3)), b = Limb(kind: .wing, number: 2, pivot: CGPoint(x: 0.51, y: 0.3))
        let p = BoardPage(steps: [Step(id: 1, sketch: [area(CGRect(x: 0.3, y: 0.1, width: 0.2, height: 0.2), a), area(CGRect(x: 0.32, y: 0.12, width: 0.2, height: 0.2), b), area(CGRect(x: 0.4, y: 0.28, width: 0.25, height: 0.1), nil)])])
        #expect(p.flapping.isEmpty)
    }
    /// A peacock on the ground is no butterfly: it keeps its feet down and its wings still.
    @Test func whoStandsDoesNotFlap() async throws {
        var p = butterfly(alive: .sway)
        p.steps[1].sketch.append(area(CGRect(x: 0.49, y: 0.38, width: 0.02, height: 0.08), Limb(kind: .leg, number: 1, pivot: CGPoint(x: 0.5, y: 0.38))))
        #expect(p.glued().steps[1].alive == .breathe)
        for (alive, moves) in [(Alive.breathe, false), (.float, true)] {
            var q = butterfly(alive: alive); q.steps[2].alive = nil
            for style in [DrawingStyle.glass, .pixel] {
                let s = try #require(await StageScene.make(q, film: nil, isLive: true, style: style, width: 400, scale: 1) { _ in nil }), wing = try #require(s.owners.firstIndex { $0.limb == .wing })
                let wide = stride(from: 1.0, to: 4, by: 0.1).map { s.places(at: $0)[wing] }.map { hypot($0[0], $0[1]) }
                #expect(((wide.max()! - wide.min()!) > 0.25) == moves, "\(style) \(alive)")
            }
        }
    }
    /// A wing on a grid of squares is folded square for square: no half ones, and what lies at the body stays there.
    @Test func aWingOfSquaresIsFoldedInWholeSquares() throws {
        let c = try #require(CGContext(data: nil, width: 120, height: 12, bitsPerComponent: 8, bytesPerRow: 480, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        // Twenty squares of 6 dots, each lighter than the last; one point is two dots, and the wing hangs at its right end.
        for i in 0..<20 { c.setFillColor(CGColor(srgbRed: Double(i + 1) / 20, green: 0, blue: 0, alpha: 1)); c.fill(CGRect(x: i * 6, y: 0, width: 6, height: 12)) }
        let whole = try #require(c.makeImage()), i = try #require(StageScene.folded(whole, 0.64, about: 60, wide: 60, from: 0, grid: 3))
        var d = [UInt8](repeating: 0, count: 120 * 12 * 4)
        CGContext(data: &d, width: 120, height: 12, bitsPerComponent: 8, bytesPerRow: 480, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: 120, height: 12))
        let squares = (0..<20).map { s in (0..<6).map { d[(s * 6 + $0) * 4] } }
        #expect(squares.allSatisfy { Set($0).count == 1 } && squares[19][0] > 240)
        #expect(squares.filter { $0[0] > 0 }.count == 13 || squares.filter { $0[0] > 0 }.count == 12, "\(squares.map { $0[0] })")
    }
    /// The whole way: at every moment the dots lie on the wing where they were drawn, and trunk and head move by the same.
    @Test(arguments: [false, true]) func nothingIsLeftBehind(flies: Bool) async throws {
        var page = butterfly()
        if flies { page.film = Film(acts: [Deed(verb: .fly, who: [2], at: 0, lasts: 3, to: CGPoint(x: 0.6, y: 0.45))], start: page.steps, order: nil, hidden: nil) }
        let s = try #require(await StageScene.make(page, film: page.film, isLive: true, style: .inkBrush, width: 500, scale: 1) { _ in nil })
        #expect(s.pieces.enumerated().allSatisfy { i, p in s.owners[i].who != 2 || !p.bends })
        let mine = s.owners.indices.filter { s.owners[$0].who == 2 }, wings = mine.filter { s.owners[$0].limb == .wing }, rest = mine.filter { s.owners[$0].limb != .wing }
        #expect(wings.count >= 2 && rest.count >= 2)
        let rooms = s.pieces.map(\.room)
        /// Where a point of the page is at that moment, as this part sees it.
        func at(_ m: [Double], _ room: CGRect, _ q: CGPoint) -> CGPoint { let x = q.x - room.minX, y = q.y - room.minY; return CGPoint(x: m[4] + m[0] * x + m[2] * y, y: m[5] + m[1] * x + m[3] * y) }
        var widest = 0.0, narrowest = 9.0
        for t in stride(from: 0.0, through: 6, by: 0.13) {
            let m = s.places(at: t)
            for q in [CGPoint(x: 300, y: 125), CGPoint(x: 300, y: 230)] {
                let all = rest.filter { s.owners[$0].limb == nil }.map { at(m[$0], rooms[$0], q) }, h = rest.filter { s.owners[$0].limb == .head }.map { at(m[$0], rooms[$0], q) }
                if let a = all.first, let b = h.first { #expect(hypot(a.x - b.x, a.y - b.y) < 1, "\(t)") }
            }
            // All pieces of one wing, its dots and its vein, see a point of it at the same place.
            for side in [-1.0, 1] {
                let own = wings.filter { (rooms[$0].midX - 300) * side > 0 }, seen = own.map { at(m[$0], rooms[$0], CGPoint(x: 300 + side * 90, y: 144)) }
                for (n, a) in seen.enumerated() { #expect(hypot(a.x - seen[0].x, a.y - seen[0].y) < 0.5, "\(t) \(own[n]) \(m[own[n]].map { ($0 * 1000).rounded() / 1000 }) \(rooms[own[n]]) against \(own[0]) \(m[own[0]].map { ($0 * 1000).rounded() / 1000 }) \(rooms[own[0]])") }
            }
            let k = hypot(m[wings[0]][0], m[wings[0]][1]); widest = max(widest, k); narrowest = min(narrowest, k)
        }
        #expect(widest > 0.97 && narrowest < 0.72 && narrowest > 0.55, "they open and close: \(narrowest) \(widest)")
    }
}

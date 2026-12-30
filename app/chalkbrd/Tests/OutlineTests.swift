import CoreGraphics
import Foundation
import SwiftUI
import Testing

/// The line around a shape comes before what is inside it, in every style that has one.
@Suite struct OutlineTests {
    private func colours(_ style: DrawingStyle, _ entry: [String: Any], drawn: Double) throws -> (inside: Bool, rim: Bool) {
        let art = style.art, item = PadItem.all(entry, art: art?.guide)[0], size = CGSize(width: 600, height: 375)
        func shot(_ d: Double) throws -> CGImage {
            let v = Canvas { c, _ in if d > 0 { art?.paint(ArtStroke(item: item, frame: nil, drawn: d), &c) } }.frame(width: size.width, height: size.height).background(.white)
            let r = ImageRenderer(content: v); r.scale = 1
            return try #require(r.cgImage)
        }
        func dots(_ i: CGImage) -> [UInt8] { var d = [UInt8](repeating: 0, count: 600 * 375 * 4); let c = CGContext(data: &d, width: 600, height: 375, bitsPerComponent: 8, bytesPerRow: 2400, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!; c.draw(i, in: CGRect(origin: .zero, size: size)); return d }
        let bare = dots(try shot(0)), now = dots(try shot(drawn))
        func changed(_ r: CGRect) -> Bool { var n = 0; for y in Int(r.minY)..<Int(r.maxY) { for x in Int(r.minX)..<Int(r.maxX) { let k = (y * 600 + x) * 4; if (0..<3).contains(where: { abs(Int(bare[k + $0]) - Int(now[k + $0])) > 24 }) { n += 1 } } }; return n > 20 }
        return (changed(CGRect(x: 270, y: 160, width: 60, height: 50)), changed(CGRect(x: 110, y: 70, width: 380, height: 20)))
    }
    @Test func theLineComesFirst() throws {
        let box: [String: Any] = ["k": "b", "p": [200, 133, 800, 500], "f": "rect"]
        let all: [(DrawingStyle, [String: Any])] = [(.copied, ["c": "#3377CC", "d": "#112244", "m": "lined", "s": 6]), (.anime, ["c": "#3377CC", "d": "#112244", "m": "lined", "s": 6]), (.comic, ["c": "blue", "d": "", "m": "dots"]), (.pixel, ["c": "red", "d": "", "m": "sprite"])]
        for (style, more) in all {
            let entry = box.merging(more) { $1 }, half = try colours(style, entry, drawn: style == .pixel ? 0.4 : 0.5), whole = try colours(style, entry, drawn: 1)
            #expect(half.rim && !half.inside && whole.rim, "\(style)")
            #expect(whole.inside, "\(style)")
        }
    }
    @Test func anOutlineOfItsOwnIsDrawnBeforeTheCrayon() {
        let art = PictureArt().guide, p = [200, 200, 400, 200, 400, 400, 200, 400]
        func item(_ m: String, _ p: [Int]) -> PadItem { PadItem.all(["k": "l", "p": p, "f": "c", "c": "#CC3322", "d": "", "m": m, "s": 5], art: art)[0] }
        let items = [item("crayon", p), item("pen", p), item("crayon", [600, 200, 700, 200, 700, 300, 600, 300])]
        #expect(Pad.rims(items) == [0: 1] && Pad.grounds(items)[0]?.contains(1) == true && Pad.grounds(items)[1]?.contains(0) != true)
        // The pen takes the outline first, then the colour, also when the voice tells of it.
        for speaks in [false, true] {
            let lines = items.enumerated().map { PenSchedule.Line(id: $0.offset, mark: 1, item: $0.element, pause: 0.2) }, sheet = PenSchedule.Sheet(lines, frames: [nil, nil, nil], gone: [:], said: speaks ? [1] : [], speaks: speaks, together: !speaks)
            var pen = PenSchedule(), now = ContinuousClock.now, order: [Int] = []
            for _ in 0..<60 { switch pen.next(sheet, .init(now: now, isNow: { _ in speaks }), sticks: { _ in }) { case .wait(let t): now = max(t, now + .milliseconds(1)); case .begin(let i): order.append(i); case .done: break; default: break } }
            #expect(order.firstIndex(of: 1)! < order.firstIndex(of: 0)! && Set(order) == [0, 1, 2], "\(order)")
        }
    }
    /// It gets dark for all of them, and only the sun goes down.
    @Test func theHillsDoNotSinkWithTheSun() {
        func actor(_ r: CGRect) -> Choreography.Actor { .init(box: r, faces: .front) }
        let people = [1: actor(CGRect(x: 0, y: 0, width: 1, height: 0.625)), 2: actor(CGRect(x: 0.4, y: 0.1, width: 0.2, height: 0.2)), 3: actor(CGRect(x: 0, y: 0.4, width: 1, height: 0.2))]
        let acts = [Deed(verb: .set, who: [2], at: 0, lasts: 5), Deed(verb: .darken, who: [1, 2, 3], at: 0, lasts: 5)]
        for t in [2.5, 6] { let p = Choreography(actors: people, acts: acts).poses(at: t); #expect(p[1]!.by == .zero && p[3]!.by == .zero && p[1]!.dark > 0.2 && p[2]!.by.y > 0.05) }
    }
    /// A cake as large as the child that brings it lies on the blanket and not under it.
    @Test func theCakeLiesOnTheBlanket() {
        func actor(_ r: CGRect, _ name: String, legs: Bool = false) -> Choreography.Actor { var a = Choreography.Actor(box: r, faces: .front, name: name); if legs { for n in 1...2 { a.limbs[Limb(kind: .leg, number: n, pivot: CGPoint(x: r.midX, y: r.maxY - 0.03))] = CGPoint(x: r.midX, y: r.maxY) } }; return a }
        let people = [1: actor(CGRect(x: 0.27, y: 0.41, width: 0.46, height: 0.15), "blanket"), 2: actor(CGRect(x: 0.87, y: 0.34, width: 0.08, height: 0.15), "child", legs: true), 3: actor(CGRect(x: 0.7, y: 0.32, width: 0.15, height: 0.12), "strawberry cake")]
        let acts = [Deed(verb: .take, who: [2], at: 0, lasts: 1, with: 3), Deed(verb: .walk, who: [2], at: 1, lasts: 3, to: CGPoint(x: 0.66, y: 0.49)), Deed(verb: .put, who: [2], at: 5, lasts: 2, to: CGPoint(x: 0.5, y: 0.51), with: 3)]
        let c = Choreography(actors: people, acts: acts)
        for t in [0.8, 2.5, 5.2, 6, 8.0] {
            let order = Choreography.stacked([1, 2, 3], c.lifts(at: t)).map { [1, 2, 3][$0] }
            #expect(order.firstIndex(of: 3)! > order.firstIndex(of: 1)!, "\(t) \(order)")
        }
    }
}

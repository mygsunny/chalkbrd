import CoreGraphics
import Foundation
import Testing

/// What moves on a page keeps its place before and behind the others.
@Suite struct OutlineTests {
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

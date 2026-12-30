import CoreGraphics
import Foundation

/// An arm, a leg, the head, a tail or a wing of somebody, as one takes hold of it.
nonisolated struct Joint: Equatable, Identifiable {
    var kind: Limb.Kind, number: Int
    /// Where it is fixed, and its end: the hand, the foot, the top of the head.
    var pivot: CGPoint, tip: CGPoint
    /// All strokes that go with it, as the page counts them.
    var lines: Set<Int>
    var id: String { "\(kind.rawValue) \(number)" }
    static let kinds: [Limb.Kind] = [.leg, .tail, .wing, .arm, .head]
}
/// A limb that is being moved just now.
nonisolated struct Bent: Equatable { var id: LayerID, joint: Joint, by: Double, lines: Set<Int> }

extension BoardPage {
    /// What can be moved of a thing. Nothing where there are no limbs, or while its chalk is seen.
    func joints(_ id: LayerID) -> [Joint] {
        guard let step = id.step, let l = layers.first(where: { $0.id == id }), !l.isAsDrawn, !l.isHidden else { return [] }
        // Dots on a wing that were not named with it belong to it all the same.
        let items = items, glued = glued().items, limbs = items.indices.map { items[$0].limb ?? (glued.indices.contains($0) && glued[$0].shape == items[$0].shape ? glued[$0].limb : nil) }, of = steps.flatMap { s in s.sketch.map { _ in s.id } }
        struct Part { var limb: Limb, step: Int, lines: Set<Int>, points: [CGPoint] }
        var parts: [Part] = []
        for i in l.lines { if let limb = limbs[i], Joint.kinds.contains(limb.kind) {
            let p = items[i].edge
            if let k = parts.firstIndex(where: { $0.limb == limb && $0.step == of[i] }) { parts[k].lines.insert(i); parts[k].points += p } else { parts.append(Part(limb: limb, step: of[i], lines: [i], points: p)) }
        } }
        func gap(_ a: [CGPoint], _ b: [CGPoint]) -> Double { a.reduce(.infinity) { m, p in min(m, b.reduce(.infinity) { min($0, hypot($1.x - p.x, $1.y - p.y)) }) } }
        func way(_ p: Part) -> (long: Double, turn: Double) { let far = p.points.max { hypot($0.x - p.limb.pivot.x, $0.y - p.limb.pivot.y) < hypot($1.x - p.limb.pivot.x, $1.y - p.limb.pivot.y) } ?? p.limb.pivot; return (hypot(far.x - p.limb.pivot.x, far.y - p.limb.pivot.y), atan2(far.y - p.limb.pivot.y, far.x - p.limb.pivot.x)) }
        // A second tail begins where the first one does and goes its own way; a shoe sits at the other end, and a sleeve lies along the arm.
        func isPart(_ p: Part, of m: Part) -> Bool {
            // The face is often drawn after the head, and is no second one.
            if p.limb.kind == .head { return true }
            let a = way(p), b = way(m), turn = atan2(sin(a.turn - b.turn), cos(a.turn - b.turn))
            return hypot(p.limb.pivot.x - m.limb.pivot.x, p.limb.pivot.y - m.limb.pivot.y) > b.long * 0.5 || a.long < b.long * 0.4 || abs(turn) < 0.35
        }
        // What was drawn in a later step, such as a shoe, belongs to the limb it is on.
        var main: [Part] = []
        // Head and face are one piece, however they were drawn: eyes in the middle of a large head are far from its edge.
        func isFace(_ p: Part, of m: Part) -> Bool { let b = CGRect.around(m.points); return p.limb.kind == .head && m.limb.kind == .head && b.insetBy(dx: -b.width * 0.15, dy: -b.height * 0.15).contains(CGRect.around(p.points).middle) }
        for p in parts.sorted(by: { ($0.step == step ? 0 : 1, $0.step) < ($1.step == step ? 0 : 1, $1.step) }) {
            let near = main.indices.filter { main[$0].limb.kind == p.limb.kind && main[$0].step != p.step }.map { ($0, gap(main[$0].points, p.points)) }.min { $0.1 < $1.1 }
            if let k = main.indices.first(where: { isFace(p, of: main[$0]) || isFace(main[$0], of: p) }) { main[k].lines.formUnion(p.lines); main[k].points += p.points } else if let near, near.1 < 0.03, isPart(p, of: main[near.0]) { main[near.0].lines.formUnion(p.lines) } else { main.append(p) }
        }
        return main.enumerated().compactMap { n, p in
            let o = p.limb.pivot, box = CGRect.around(p.points)
            var lines = p.lines
            if p.limb.kind == .head {
                // Its hair, and what was put on it later, such as glasses.
                let room = box.insetBy(dx: -box.width * 0.12, dy: -box.height * 0.25)
                for i in l.lines where !lines.contains(i) { let b = items[i].bounds; if items[i].face != nil && room.insetBy(dx: -box.width * 0.2, dy: 0).contains(b.middle) || limbs[i]?.kind == .hair || limbs[i] == nil && of[i] != p.step && room.contains(b.middle) && b.width < box.width * 1.6 && b.height < box.height { lines.insert(i) } }
            }
            func far(_ q: CGPoint) -> Double { hypot(q.x - o.x, q.y - o.y) }
            guard let most = p.points.map(far).max(), most > 0.012 else { return nil }
            let tip: CGPoint
            if p.limb.kind == .head {
                let c = box.middle, d = far(c), up = d > 0.004 ? CGPoint(x: (c.x - o.x) / d, y: (c.y - o.y) / d) : CGPoint(x: 0, y: -1), long = p.points.map { ($0.x - o.x) * up.x + ($0.y - o.y) * up.y }.max() ?? most
                tip = CGPoint(x: o.x + up.x * long, y: o.y + up.y * long)
            } else {
                let end = p.points.filter { far($0) > most * 0.88 }
                tip = CGPoint(x: end.map(\.x).reduce(0, +) / Double(end.count), y: end.map(\.y).reduce(0, +) / Double(end.count))
            }
            return Joint(kind: p.limb.kind, number: main[..<n].count { $0.limb.kind == p.limb.kind } + 1, pivot: o, tip: tip, lines: lines)
        }
    }
    /// The strokes that go with a limb, also those of a thing in its hand.
    func lines(of j: Joint, _ id: LayerID) -> Set<Int> {
        guard j.kind == .arm, let who = id.step, let limb = j.lines.compactMap({ items[$0].limb }).first(where: { $0.kind == .arm && $0.pivot == j.pivot }) else { return j.lines }
        let held = Set(steps.filter { $0.held.map { $0.by == who && $0.arms.contains(limb.number) } == true }.map(root))
        return layers.filter { $0.id.step.map(held.contains) == true }.reduce(j.lines) { $0.union($1.lines) }
    }
    /// Turned at its joint, clockwise, in radians.
    mutating func bend(_ id: LayerID, _ j: Joint, by a: Double) {
        guard a.isFinite, abs(a) > 1e-6 else { return }
        let own = lines(of: j, id)
        // The chalk they were made of stays as it was drawn.
        let chalk = steps.indices.filter { steps[$0].drawn != nil }.map { ($0, original(steps[$0].id) ?? []) }
        var n = 0, touched: Set<Int> = []
        // The same joint in somebody who sits, as they were drawn standing.
        let items = items, stand = own.lazy.compactMap { i -> CGPoint? in guard items[i].limb?.pivot == j.pivot, let s = items[i].seated, let p = s.limb else { return nil }; return CGPoint(x: p.x + (s.bend?.by.x ?? 0), y: p.y + (s.bend?.by.y ?? 0)) }.first
        for i in steps.indices { for k in steps[i].sketch.indices {
            if own.contains(n) {
                let old = steps[i].sketch[k]
                var new = old
                // Who sits, or holds something, stays so with the limb where it is put now, also in the next film; and gets up as they were drawn.
                new.seated = nil
                new = new.turned(a, about: j.pivot)
                new.seated = old.seated
                if let o = stand, let v = old.seated?.limb {
                    var b = old.seated?.bend ?? Bend()
                    let q = CGPoint(x: v.x + b.by.x, y: v.y + b.by.y).turned(a, about: o)
                    (b.turn, b.by) = (b.turn + a, CGPoint(x: q.x - v.x, y: q.y - v.y))
                    new.seated?.bend = b
                }
                steps[i].sketch[k] = new
                touched.insert(root(steps[i]))
            }
            n += 1
        } }
        for (i, lines) in chalk where touched.contains(steps[i].id) { steps[i].drawn = Original(lines: lines, box: room(of: i), faces: steps[i].faces) }
    }
}
nonisolated extension PadItem {
    /// Points along its edge.
    var edge: [CGPoint] {
        let p: [CGPoint] = switch shape {
        case .line(let p, _, let closed, let smooth): smooth && p.count > 2 ? Brush.curve(p, closed: closed) : p
        case .box(let r, true): (0..<12).map { let w = Double($0) / 6 * .pi; return CGPoint(x: r.midX + r.width / 2 * cos(w), y: r.midY + r.height / 2 * sin(w)) }
        case .box(let r, false): Repeat.corners(r)
        case .many(let r): r.area
        case .text(let at, _, _): [at]
        }
        return turn.map { a in p.map { $0.turned(a, about: hub) } } ?? p
    }
}

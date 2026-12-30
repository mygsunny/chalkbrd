import CoreGraphics
import Foundation

/// How a part is held for longer than one movement, against how it was drawn: turned and made shorter where it is fixed, and put aside by so much.
nonisolated struct Bend: Codable, Equatable {
    var turn = 0.0, wide = 1.0, high = 1.0, by = CGPoint.zero
    func on(_ p: CGPoint, _ pivot: CGPoint) -> CGPoint {
        let x = (p.x - pivot.x) * wide, y = (p.y - pivot.y) * high
        return CGPoint(x: pivot.x + x * cos(turn) - y * sin(turn) + by.x, y: pivot.y + x * sin(turn) + y * cos(turn) + by.y)
    }
    /// The same around another point than the one it is fixed at.
    func around(_ q: CGPoint, _ pivot: CGPoint) -> Bend { var out = self; let p = on(q, pivot); out.by = CGPoint(x: by.x + q.x - p.x, y: by.y + q.y - p.y); return out }
    static func mix(_ a: Bend, _ b: Bend, _ k: Double) -> Bend {
        k <= 0 ? a : k >= 1 ? b : Bend(turn: a.turn + (b.turn - a.turn) * k, wide: a.wide + (b.wide - a.wide) * k, high: a.high + (b.high - a.high) * k, by: CGPoint(x: a.by.x + (b.by.x - a.by.x) * k, y: a.by.y + (b.by.y - a.by.y) * k))
    }
    var mirrored: Bend { Bend(turn: -turn, wide: wide, high: high, by: CGPoint(x: -by.x, y: by.y)) }
}
/// What somebody stays in until something else is done: seated, a thing in the hand, the head turned to the television.
nonisolated struct Rest: Codable, Equatable {
    var isSeated = false
    /// On a chair that is seen from the side one cannot turn round.
    var isFixed = false
    /// With the feet on the floor, so that the shadow stays.
    var isLow: Bool?
    var castsNone: Bool { isSeated && isLow != true }
    /// Of the whole body, against how it stands.
    var by = CGPoint.zero, turn = 0.0, high = 1.0
    var limbs: [Limb: Bend] = [:]
    /// Where it looks: how far the head is turned, or without one how far the eyes go and the body leans.
    var look = 0.0, lean = 0.0, gaze = CGPoint.zero
    static func mix(_ a: Rest, _ b: Rest, _ k: Double) -> Rest {
        if k <= 0 { return a }; if k >= 1 { return b }
        func on(_ x: Double, _ y: Double) -> Double { x + (y - x) * k }
        func on(_ p: CGPoint, _ q: CGPoint) -> CGPoint { CGPoint(x: on(p.x, q.x), y: on(p.y, q.y)) }
        var out = Rest(isSeated: a.isSeated || b.isSeated, isFixed: b.isFixed, isLow: b.isSeated ? b.isLow : a.isLow, by: on(a.by, b.by), turn: on(a.turn, b.turn), high: on(a.high, b.high), look: on(a.look, b.look), lean: on(a.lean, b.lean), gaze: on(a.gaze, b.gaze))
        for l in Set(a.limbs.keys).union(b.limbs.keys) { out.limbs[l] = .mix(a.limbs[l] ?? Bend(), b.limbs[l] ?? Bend(), k) }
        return out
    }
}
/// Of a line of somebody who sits: how it was drawn, and what has become of it. So the legs come back as they were, on this page or another.
nonisolated struct Seated: Codable, Equatable {
    var shape: PadItem.Shape, limb: CGPoint?, face: CGPoint?
    /// The point the body turns around.
    var about: CGPoint
    /// Without its limbs: only the one of this line counts.
    var rest: Rest, bend: Bend?
}
/// Who holds a thing, and how.
nonisolated struct Grasp: Codable, Equatable {
    var by: Int
    /// The arms that hold it, by their numbers. None: it is carried in the mouth, or before the body.
    var arms: [Int]
    var isBig: Bool
    /// Where it is held, in shares of its box.
    var grip: CGPoint
    /// It lies the other way round than the one who holds it.
    var isTurned = false
    /// On which side of somebody a chair floats along, in their own drawing: -1 left, 1 right.
    var side: Double?
}
/// Where one sits on a thing: the surface, and the side of its back.
/// `deep`: how far down the surface goes that is seen from above.
nonisolated struct Seat: Equatable { var left: Double, right: Double, y: Double, back: Faces?, deep = 0.0
    /// Of a table: all of its top, where one stands.
    var stand: ClosedRange<Double>?
}

/// Something long and thin: its two ends, and which of them is the thinner one.
nonisolated struct Rod: Equatable {
    var a: CGPoint, b: CGPoint, thin: Int?
    /// Nil when it is as broad as it is long.
    init?(_ p: [CGPoint]) {
        guard p.count > 2 else { return nil }
        let n = Double(p.count), m = CGPoint(x: p.map(\.x).reduce(0, +) / n, y: p.map(\.y).reduce(0, +) / n)
        let xx = p.reduce(0) { $0 + ($1.x - m.x) * ($1.x - m.x) }, yy = p.reduce(0) { $0 + ($1.y - m.y) * ($1.y - m.y) }, xy = p.reduce(0) { $0 + ($1.x - m.x) * ($1.y - m.y) }, angle = atan2(2 * xy, xx - yy) / 2, u = CGPoint(x: cos(angle), y: sin(angle))
        let along = p.map { ($0.x - m.x) * u.x + ($0.y - m.y) * u.y }, across = p.map { ($0.y - m.y) * u.x - ($0.x - m.x) * u.y }, low = along.min()!, high = along.max()!, broad = across.max()! - across.min()!
        guard high - low > broad * 2, high - low > 0.01 else { return nil }
        (a, b) = (CGPoint(x: m.x + u.x * low, y: m.y + u.y * low), CGPoint(x: m.x + u.x * high, y: m.y + u.y * high))
        func spread(_ on: (Double) -> Bool) -> Double { let q = zip(along, across).filter { on($0.0) }.map(\.1); return (q.max() ?? 0) - (q.min() ?? 0) }
        let x = spread { $0 < low + (high - low) * 0.35 }, y = spread { $0 > high - (high - low) * 0.35 }
        thin = x > y * 1.5 + 0.001 ? 1 : y > x * 1.5 + 0.001 ? 0 : nil
    }
}

nonisolated extension Limb { var isArm: Bool { kind == .arm } }

// MARK: Sitting, taking, eating

nonisolated extension Choreography.Actor {
    /// The end of a limb: the hand, the foot.
    func tip(_ l: Limb) -> CGPoint { tips[l] ?? limbs[l].map { CGPoint(x: l.pivot.x + ($0.x - l.pivot.x) * 1.8, y: l.pivot.y + ($0.y - l.pivot.y) * 1.8) } ?? l.pivot }
    /// The body without what hangs on it.
    var middle: CGRect { trunk ?? { let legs = limbs.keys.filter { $0.kind == .leg }, low = legs.isEmpty ? box.maxY : min(box.maxY, legs.map(\.pivot.y).max()! + box.height * 0.04); return CGRect(x: box.minX + box.width * 0.15, y: box.minY, width: box.width * 0.7, height: low - box.minY) }() }
    /// Of a long thing: the end at which it is held, and the other one.
    func ends(_ grip: CGPoint) -> (near: CGPoint, far: CGPoint)? {
        guard let s = rod else { return nil }
        let p = CGPoint(x: box.minX + grip.x * box.width, y: box.minY + grip.y * box.height)
        return hypot(s.a.x - p.x, s.a.y - p.y) <= hypot(s.b.x - p.x, s.b.y - p.y) ? (s.a, s.b) : (s.b, s.a)
    }
    var arms: [Limb] { limbs.keys.filter(\.isArm).sorted { ($0.number, $0.pivot.x) < ($1.number, $1.pivot.x) } }
    var legs: [Limb] { limbs.keys.filter { $0.kind == .leg }.sorted { ($0.pivot.x, $0.number) < ($1.pivot.x, $1.number) } }
    var head: Limb? { limbs.keys.filter { $0.kind == .head }.min { $0.number < $1.number } }
    /// It does things by itself, and is not only worn.
    var isSomebody: Bool { mouth != nil || limbs.keys.contains { [.arm, .leg, .head].contains($0.kind) } }
    /// In its own drawing: 1 it looks to the right, -1 to the left, 0 at us.
    var ahead: Double { faces == .right ? 1 : faces == .left ? -1 : 0 }
    /// Where it eats.
    var lips: CGPoint { mouth ?? skull.map { CGPoint(x: $0.midX + ahead * $0.width * 0.2, y: $0.minY + $0.height * 0.74) } ?? head.flatMap { limbs[$0] }.map { CGPoint(x: $0.x + ahead * box.width * 0.12, y: $0.y + box.height * 0.06) } ?? CGPoint(x: box.midX + ahead * box.width * 0.3, y: box.minY + box.height * 0.3) }
    func length(_ l: Limb) -> Double { max(0.004, hypot(tip(l).x - l.pivot.x, tip(l).y - l.pivot.y)) }
}

nonisolated extension Choreography {
    /// What can be gone on with while one sits or holds something.
    static func isSmooth(_ v: Deed.Verb) -> Bool { [.sit, .stand, .take, .put, .eat, .reach, .look].contains(v) }
    /// A chair is carried before the body, a spoon in the hand.
    static func isBig(_ t: Actor, for a: Actor) -> Bool { t.isFurniture || t.box.height > a.box.height * 0.36 || t.box.width > a.box.height * 0.5 }

    /// Each one who does things by itself, with what it wears. Two friends who touch are still two.
    func persons(_ who: [Int]) -> [[Int]] {
        var out: [[Int]] = []
        let all = who.filter { actors[$0] != nil }
        for id in all where actors[id]!.isSomebody {
            let a = actors[id]!
            // One who was drawn in two steps.
            if !a.name.isEmpty, let k = out.firstIndex(where: { g in actors[g[0]]!.name == a.name && actors[g[0]]!.box.intersects(a.box) }) { out[k].append(id) } else { out.append([id]) }
        }
        guard !out.isEmpty else { return Self.bodies(who, actors) }
        for id in all where !actors[id]!.isSomebody {
            let r = actors[id]!.box.insetBy(dx: -0.012, dy: -0.012), over = out.map { g in g.reduce(0.0) { let i = actors[$1]!.box.intersection(r); return max($0, i.isNull ? 0 : i.width * i.height + 1e-9) } }
            if let most = over.max(), most > 0 { out[over.firstIndex(of: most)!].append(id) } else { out.append([id]) }
        }
        return out
    }
    /// Where a point of the page lies for an arm: how it is turned and stretched so that the hand is there. An arm has no elbow, so it gets a little shorter instead.
    func aim(_ a: Actor, _ arm: Limb, at p: CGPoint, near turn: Double = 0, least: Double = 0.55) -> Bend {
        let t = a.tip(arm), v = CGPoint(x: t.x - arm.pivot.x, y: t.y - arm.pivot.y), d = CGPoint(x: p.x - arm.pivot.x, y: p.y - arm.pivot.y), k = min(1.3, max(least, hypot(d.x, d.y) / a.length(arm)))
        var angle = Self.way(atan2(v.y, v.x), atan2(d.y, d.x))
        angle += ((turn - angle) / (2 * .pi)).rounded() * 2 * .pi
        return Bend(turn: angle, wide: k, high: k)
    }
    /// The nearest arm that is free.
    private func arm(_ a: Actor, _ pose: Pose, to p: CGPoint, busy: Set<Limb>) -> Limb? {
        a.arms.filter { !busy.contains($0) }.min { x, y in func far(_ l: Limb) -> Double { let q = pose.place(l.pivot, feet: a.feet); return hypot(q.x - p.x, q.y - p.y) }; return far(x) < far(y) }
    }
    /// How a hand holds something small: before the body, a little below the shoulder.
    private func grasp(_ a: Actor, _ arm: Limb) -> Bend {
        let side = a.ahead != 0 ? a.ahead : arm.pivot.x < a.middle.midX ? -1 : 1, down = a.ahead != 0 ? 0.35 : 0.6
        return aim(a, arm, at: CGPoint(x: arm.pivot.x + side * cos(down) * a.length(arm), y: arm.pivot.y + sin(down) * a.length(arm)))
    }
    /// Where the lower edge of a big thing is while it is carried, in the drawing of the one who carries it.
    private func load(_ a: Actor, _ t: Actor) -> CGPoint {
        let m = a.middle, y = a.feet.y - a.box.height * 0.13
        // The back of a chair is not held through the face, which may stand out farther than the belly.
        var front = 0.0
        if let s = a.skull, s.maxY > y - t.box.height { front = min(s.width / 2 + a.ahead * (s.midX - m.midX), m.width * 0.5 + a.box.width * 0.15) }
        return CGPoint(x: m.midX + a.ahead * (max(m.width * 0.5, front) + t.box.width * 0.48), y: y)
    }
    private func clasp(_ a: Actor, _ t: Actor, _ arm: Limb) -> Bend { let p = load(a, t), side = a.ahead != 0 ? -a.ahead * 0.35 : arm.pivot.x < a.middle.midX ? -0.3 : 0.3; return aim(a, arm, at: CGPoint(x: p.x + side * t.box.width, y: p.y - t.box.height * 0.45)) }
    /// A thing goes where the one who holds it goes, and with the hand when the arm turns.
    func carried(_ id: Int, _ h: Grasp, by m: Pose, was: Pose) -> Pose {
        guard let t = actors[id], let a = actors[h.by] else { return was }
        if isCalm { return beside(t, h, a, m, was) }
        var p = was
        (p.about, p.turn, p.rest, p.by, p.isFlipped, p.limbs) = (nil, 0, Rest(), .zero, h.isTurned != m.isFlipped, [:])
        var goal = m.place(load(a, t), feet: a.feet)
        if !h.isBig {
            if let arm = a.arms.first(where: { h.arms.contains($0.number) }) {
                let b = m.bend(arm), hand = m.place(b.on(a.tip(arm), arm.pivot), feet: a.feet), from = m.place(b.on(arm.pivot, arm.pivot), feet: a.feet)
                goal = hand
                // A spoon points on from the hand, a little up; a cup stays level.
                if turns, let (near, far) = t.ends(h.grip) {
                    let start = atan2(far.y - near.y, (far.x - near.x) * (p.isFlipped ? -1 : 1)), way = atan2(hand.y - from.y, hand.x - from.x)
                    p.rest.turn = Self.way(start, way - (cos(way) >= 0 ? 0.5 : -0.5))
                    if let r = m.rod { p.rest.turn = Self.way(start, r) }
                }
            } else { let l = m.head.map { m.bend($0).on(a.lips, $0.pivot) } ?? a.lips; goal = m.place(l, feet: a.feet) }
        }
        let grip = CGPoint(x: t.box.minX + h.grip.x * t.box.width, y: t.box.minY + h.grip.y * t.box.height), now = p.place(grip, feet: t.feet)
        p.by = CGPoint(x: goal.x - now.x, y: goal.y - now.y)
        return p
    }
    /// The arms of somebody that hold something.
    func busy(_ id: Int, _ held: [Int: Grasp]) -> Set<Limb> { let n = Set(held.values.filter { $0.by == id }.flatMap(\.arms)); return Set(actors[id]?.arms.filter { n.contains($0.number) } ?? []) }

    /// The body on the seat. `at`: the middle of the seat, `ground`: how it stands there.
    func seated(_ a: Actor, _ stand: Pose, on at: CGPoint, isGround: Bool, busy: Set<Limb>, was: Rest, isFixed: Bool = false) -> Rest {
        var out = Rest(isSeated: true, isFixed: isFixed), still = stand
        still.rest = Rest(); still.turn = 0; still.limbs = [:]
        let m = a.middle, legs = a.legs, low = min(a.feet.y, m.maxY), d = a.ahead, page = d * (still.isFlipped ? -1 : 1), drop = isGround ? 0 : a.box.height * 0.012
        for l in busy { out.limbs[l] = was.limbs[l] }
        if turns, d != 0, var four = four(a, still, at, legs) { four.isFixed = isFixed; return four }
        // Hardly any leg is seen below the body, as of a penguin, a ghost or a long robe.
        let isLow = legs.isEmpty || a.feet.y - low < a.box.height * 0.06
        if isLow { out.high = legs.isEmpty ? 0.9 : 0.94 }
        still.rest.high = out.high
        let now = still.place(CGPoint(x: m.midX, y: legs.isEmpty ? a.feet.y : low), feet: a.feet)
        out.by = CGPoint(x: at.x - now.x - page * m.width * 0.06, y: at.y + drop - now.y)
        for l in legs {
            let root = a.roots[l] ?? l.pivot, t = a.tip(l), long = max(0.004, hypot(t.x - root.x, t.y - root.y)), under = max(0, low - root.y)
            if d != 0 {
                // On the ground the feet lie on it; from a chair they hang a little.
                let deep = isGround ? asin(min(0.45, under / long)) : 0.42, k = l.number % 2 == 0 ? 0.1 : 0
                // Below a round belly short legs would not be seen, so they begin farther in front.
                let edge = m.midX + d * m.width / 2, out2 = d * (edge - root.x) + long * 0.55 - long * cos(deep), shift = min(max(0, out2), max(0, d * (edge - root.x) - m.width * 0.12))
                var b = Bend(turn: Self.way(atan2(t.y - root.y, t.x - root.x), d > 0 ? deep + k : .pi - deep - k)).around(root, l.pivot)
                b.by.x += d * shift
                out.limbs[l] = b
            } else {
                let side: Double = root.x < m.midX - 0.001 ? -1 : root.x > m.midX + 0.001 ? 1 : l.number % 2 == 0 ? 1 : -1
                out.limbs[l] = Bend(turn: turns ? -side * 0.38 : 0, high: isGround ? 0.36 : 0.62).around(root, l.pivot)
            }
        }
        // The arms come to lie in the lap.
        if turns, d != 0 { for l in a.arms where !busy.contains(l) { let t = a.tip(l), way = Self.way(atan2(t.y - l.pivot.y, t.x - l.pivot.x), d > 0 ? 0.9 : .pi - 0.9); out.limbs[l] = Bend(turn: min(0.5, max(-0.5, way))) } }
        return out
    }
    /// An animal on four legs, seen from the side: the hind part goes down, the front legs stay where they stand.
    private func four(_ a: Actor, _ still: Pose, _ at: CGPoint, _ legs: [Limb]) -> Rest? {
        let d = a.ahead, along = legs.sorted { d * $0.pivot.x > d * $1.pivot.x }
        guard along.count >= 4 else { return nil }
        let front = Array(along.prefix(along.count / 2)), hind = Array(along.suffix(along.count / 2))
        func mean(_ l: [Limb]) -> CGPoint { CGPoint(x: l.map(\.pivot.x).reduce(0, +) / Double(l.count), y: l.map(\.pivot.y).reduce(0, +) / Double(l.count)) }
        let f = mean(front), r = mean(hind), span = hypot(f.x - r.x, f.y - r.y), long = a.feet.y - r.y
        guard span > a.box.width * 0.22, long > a.box.height * 0.08 else { return nil }
        let up = asin(min(0.6, long * 0.6 / span)), left = max(0, long - sin(up) * span)
        var out = Rest(isSeated: true), p = still
        out.turn = -d * (still.isFlipped ? -1 : 1) * up
        p.rest = out
        let here = still.place(f, feet: a.feet), there = p.place(f, feet: a.feet), feet = still.place(a.feet, feet: a.feet)
        out.by = CGPoint(x: here.x - there.x + at.x - feet.x, y: here.y - there.y + at.y - feet.y)
        for l in front { out.limbs[l] = Bend(turn: d * up) }
        for l in hind { let t = a.tip(l), deep = asin(min(0.7, left / a.length(l))); out.limbs[l] = Bend(turn: Self.way(atan2(t.y - l.pivot.y, t.x - l.pivot.x), d > 0 ? deep : .pi - deep) + d * up) }
        if let h = a.head { out.limbs[h] = Bend(turn: d * up * 0.85) }
        return out
    }
    /// What stays when it gets up: only what is in the hands.
    static func upright(_ r: Rest, _ busy: Set<Limb>) -> Rest { Rest(limbs: r.limbs.filter { busy.contains($0.key) }) }

    /// The last steps up to a thing.
    func go(_ out: inout Pose, _ a: Actor, _ from: CGPoint, _ to: CGPoint, _ p: Double, _ busy: Set<Limb>) {
        let e = Self.ease(p), far = hypot(to.x - from.x, to.y - from.y), right = to.x > from.x, size = max(0.03, a.box.height * out.high)
        out.by = CGPoint(x: from.x + (to.x - from.x) * e - a.feet.x, y: from.y + (to.y - from.y) * e - a.feet.y)
        guard p > 0, p < 1, far > 0.004 else { return }
        if abs(to.x - from.x) > 0.02, a.faces != .front { out.isFlipped = right != (a.faces == .right) }
        let phase = p * max(2, (far / (size * 0.6)).rounded()) * .pi, live = min(1, min(p, 1 - p) * 9), hasLegs = !a.legs.isEmpty
        out.by.y -= abs(sin(phase)) * size * (hasLegs ? 0.03 : 0.05) * live
        out.turn += (sin(phase) * (hasLegs ? 0.022 : 0.085) + (right ? 1 : -1) * 0.025) * live
        swing(&out, a, phase, legs: 0.4 * live, arms: 0.35 * live, busy)
    }
    /// It turns round, thin for a moment, as paper does.
    private func turned(_ out: inout Pose, _ on: Bool, _ time: Double) {
        guard out.isFlipped != on else { return }
        let q = min(1, max(0, time / 0.3))
        if q >= 0.5 { out.isFlipped = on; if out.rest.turn != 0 { out.rest.turn *= -1; out.rest.by.x *= -1 } }
        if q < 1 { out.wide *= max(0.08, abs(cos(q * .pi))) }
    }
    /// Which part of the time it is still on its way.
    private func share(_ far: Double, _ size: Double, _ lasts: Double) -> Double { far < 0.012 || lasts <= 0 ? 0 : min(0.6, max(0.25, far / (size * 1.5) / lasts)) }

    /// Whoever sat on a thing before the film and has not got up until then: where, and how broad they are.
    func sitters(on t: Actor, _ pose: Pose, before act: Deed) -> [(x: Double, wide: Double)] {
        let r = pose.place(CGPoint(x: t.box.minX, y: t.box.minY), feet: t.feet), l = pose.place(CGPoint(x: t.box.maxX, y: t.box.maxY), feet: t.feet)
        return actors.sorted { $0.key < $1.key }.compactMap { id, o in
            guard o.rest.isSeated, !act.who.contains(id), !acts.contains(where: { $0.at <= act.at && $0.who.contains(id) && ($0.verb.rises || $0.verb == .stand || $0.verb == .sit) }) else { return nil }
            var p = Pose(); (p.rest, p.about) = (o.rest, o.about)
            let at = p.place(CGPoint(x: o.middle.midX, y: o.middle.maxY), feet: o.feet)
            return at.x > min(l.x, r.x) && at.x < max(l.x, r.x) && at.y > r.y - 0.02 && at.y < l.y + 0.02 ? (at.x, o.middle.width) : nil
        }
    }
    /// The middle of the table a chair is put down beside.
    func desk(near x: Double, _ wide: Double, but chair: Int, _ all: [Int: Pose], _ held: [Int: Grasp]) -> Double? {
        actors.compactMap { id, o -> (Double, Double)? in
            guard id != chair, held[id] == nil, ["table", "desk", "桌"].contains(where: { o.name.contains($0) }) else { return nil }
            let b = moved(o, all[id] ?? Pose()), far = abs(b.midX - x)
            return far > b.width * 0.3 && far < b.width / 2 + wide * 1.6 ? (far, b.midX) : nil
        }.min { $0.0 < $1.0 }?.1
    }
    /// The place of number `n` of those who come, as far as can be from everybody who sits there already.
    func free(_ n: Int, _ left: Double, _ right: Double, _ size: Double, _ others: [(x: Double, wide: Double)], wish: Double = 0.1) -> Double {
        var all = others, out = (left + right) / 2
        let room = min(size / 2, abs(right - left) / 2), a = min(left, right) + room, b = max(left, right) - room
        for _ in 0...n {
            func gap(_ x: Double) -> Double { all.map { abs($0.x - x) - ($0.wide + size) / 2 }.min() ?? 0 }
            out = (0...12).map { a + (b - a) * Double($0) / 12 }.max { min(gap($0), size * wish) < min(gap($1), size * wish) } ?? out
            all.append((out, size))
        }
        return out
    }

    /// One of the movements after which somebody stays as they are. Things that are used with it are moved in `all`.
    func doing(_ act: Deed, _ id: Int, _ a: Actor, _ was: Pose, _ p: Double, _ time: Double, slot: (Int, Int), _ all: inout [Int: Pose], _ held: inout [Int: Grasp]) -> Pose {
        var out = was
        let busy = busy(id, held), size = max(0.03, a.box.height * was.high), at = CGPoint(x: a.feet.x + was.by.x, y: a.feet.y + was.by.y), isSeated = was.rest.isSeated, half = a.box.width * was.wide / 2, room = a.room.insetBy(dx: min(half, a.room.width / 2), dy: 0)
        let thing = act.with.flatMap { w in w == id ? nil : actors[w].map { (id: w, a: $0, pose: all[w] ?? Pose()) } }
        func inside(_ x: Double) -> Double { min(max(x, min(room.minX, at.x)), max(room.maxX, at.x)) }
        /// Towards a point of the page, unless the back of a chair is there.
        func face(_ x: Double, _ time: Double) { if a.faces != .front, !was.rest.isFixed, abs(x - at.x) > a.box.width * 0.2 { turned(&out, (x > at.x) != (a.faces == .right), time) } }
        /// How it stands once it has turned to there, for an arm that is on its way meanwhile: it goes to one place, and not to another in every picture.
        func settled(_ x: Double? = nil) -> Pose { var p = out; (p.wide, p.turn) = (was.wide, was.turn); if let x, a.faces != .front, !was.rest.isFixed, abs(x - at.x) > a.box.width * 0.2 { p.isFlipped = (x > at.x) != (a.faces == .right) }; return p }
        let long = a.arms.map(a.length).max() ?? a.box.width * 0.3
        switch act.verb {
        case .sit:
            // Still in its own hands: it is put down first.
            if let t = thing, held[t.id]?.by == id {
                let q = act.lasts * 0.45
                var first = act, then = act
                (first.verb, first.lasts, first.to, then.lasts) = (.put, q, nil, act.lasts - q)
                let stood = doing(first, id, a, was, p >= 1 ? 1 : min(1, time / q), time, slot: slot, &all, &held)
                return p < 1 && time < q ? stood : doing(then, id, a, stood, p >= 1 ? 1 : (time - q) / then.lasts, time - q, slot: slot, &all, &held)
            }
            var goal = CGPoint(x: act.to?.x ?? at.x, y: thing == nil ? act.to?.y ?? at.y : at.y), top = goal.y, back: Faces?
            if let t = thing {
                let s = t.a.seat ?? Seat(left: t.a.box.minX, right: t.a.box.maxX, y: t.a.box.minY + t.a.box.height * 0.5, back: nil), l = t.pose.place(CGPoint(x: s.left, y: s.y), feet: t.a.feet), r = t.pose.place(CGPoint(x: s.right, y: s.y), feet: t.a.feet)
                goal = CGPoint(x: act.to?.x ?? l.x + (r.x - l.x) * (Double(t.pose.isFlipped ? slot.1 - 1 - slot.0 : slot.0) + 0.5) / Double(max(1, slot.1)), y: t.pose.place(t.a.feet, feet: t.a.feet).y)
                (top, back) = (l.y, t.pose.isFlipped ? s.back?.other : s.back)
                if act.to == nil { let there = sitters(on: t.a, t.pose, before: act); if !there.isEmpty { goal.x = free(slot.0, l.x, r.x, a.middle.width * was.wide, there) } }
            }
            goal.x = inside(goal.x)
            let far = hypot(goal.x - at.x, goal.y - at.y), g = share(far, size, act.lasts)
            if p < g {
                if isSeated { out.rest = .mix(was.rest, Self.upright(was.rest, busy), Self.ease(p / g * 2.5)) }
                go(&out, a, at, goal, p / g, busy)
                return out
            }
            if far > 0.012 { go(&out, a, at, goal, 1, busy); if a.faces != .front, abs(goal.x - at.x) > 0.02 { out.isFlipped = (goal.x > at.x) != (a.faces == .right) } }
            let e = p >= 1 ? 1 : Self.ease((p - g) / (1 - g)), start = isSeated && far > 0.012 && g > 0 ? Self.upright(was.rest, busy) : was.rest
            var final = out
            // With the back to the back of the chair.
            if let back, a.faces != .front { final.isFlipped = back.other != a.faces; turned(&out, final.isFlipped, p >= 1 ? 1 : time - g * act.lasts) }
            out.rest = .mix(start, seated(a, final, on: CGPoint(x: goal.x, y: top), isGround: thing == nil, busy: busy, was: was.rest, isFixed: back != nil && a.faces != .front), e)
            // Up on a seat that is higher than it: with a little jump.
            if e < 1, out.rest.by.y < -0.01 { out.rest.by.y -= sin(e * .pi) * size * 0.08 }
        case .stand: out.rest = .mix(was.rest, Self.upright(was.rest, busy), Self.ease(p))
        case .take:
            guard let t = thing, held[t.id]?.by != id else { break }
            let big = Self.isBig(t.a, for: a)
            // Nobody carries a chair sitting, least of all the one they sit on.
            if big, isSeated {
                let up = min(0.7, act.lasts * 0.4)
                var stood = was, then = act
                stood.rest = .mix(was.rest, Self.upright(was.rest, busy), p >= 1 ? 1 : Self.ease(time / up))
                then.lasts = act.lasts - up
                return p < 1 && time < up ? stood : doing(then, id, a, stood, p >= 1 ? 1 : (time - up) / then.lasts, time - up, slot: slot, &all, &held)
            }
            let giver = held[t.id]
            held[t.id] = nil
            let c = t.pose.place(CGPoint(x: t.a.box.midX, y: t.a.box.midY), feet: t.a.feet), wide = t.a.box.width * t.pose.wide / 2, side: Double = at.x <= c.x ? 1 : -1, gap = abs(c.x - at.x) - wide - a.middle.width * was.wide / 2
            var goal = at
            if !isSeated, gap > long * 0.7 { goal = CGPoint(x: inside(c.x - side * (wide + half * 0.95)), y: big ? t.pose.place(t.a.feet, feet: t.a.feet).y : at.y) }
            let far = hypot(goal.x - at.x, goal.y - at.y), g = share(far, size, act.lasts)
            go(&out, a, at, goal, g > 0 ? min(1, p / g) : 1, busy)
            if p < g { return out }
            if far > 0.02, a.faces != .front { out.isFlipped = (goal.x > at.x) != (a.faces == .right) } else { face(c.x, time - g * act.lasts) }
            let arms = big ? a.arms.filter { !busy.contains($0) } : arm(a, out, to: c, busy: busy).map { [$0] } ?? [], up = p >= 1 ? 1 : Self.ease((p - g) / (1 - g) * 2), on = p >= 1 ? 1 : Self.ease((p - g) / (1 - g) * 2 - 1)
            var h = Grasp(by: id, arms: arms.map(\.number), isBig: big, grip: CGPoint(x: 0.5, y: big ? 1 : 0.5))
            h.isTurned = t.pose.isFlipped != out.isFlipped
            if !big, let l = arms.first {
                // A long thing is held at its thin end, such as the handle of a spoon, or else at the nearer one.
                let hand = t.pose.back(out.place(l.pivot, feet: a.feet), feet: t.a.feet), b = t.a.box
                if let s = t.a.rod { let isFirst = s.thin.map { $0 == 0 } ?? (hypot(s.a.x - hand.x, s.a.y - hand.y) < hypot(s.b.x - hand.x, s.b.y - hand.y)), p = isFirst ? s.a : s.b, q = isFirst ? s.b : s.a; h.grip = CGPoint(x: (p.x + (q.x - p.x) * 0.15 - b.minX) / max(0.001, b.width), y: (p.y + (q.y - p.y) * 0.15 - b.minY) / max(0.001, b.height)) }
            }
            let grip = t.pose.place(CGPoint(x: t.a.box.minX + h.grip.x * t.a.box.width, y: t.a.box.minY + (big ? 0.55 : h.grip.y) * t.a.box.height), feet: t.a.feet)
            let plain = settled(far > 0.02 ? nil : c.x)
            for l in arms { out.rest.limbs[l] = .mix(.mix(was.rest.limbs[l] ?? Bend(), aim(a, l, at: plain.back(grip, feet: a.feet)), up), big ? clasp(a, t.a, l) : grasp(a, l), on) }
            if p < 1 { out.turn += side * 0.07 * sin(min(1, (p - g) / (1 - g)) * .pi) }
            let to = carried(t.id, h, by: out, was: t.pose)
            if p >= 1 { held[t.id] = h; all[t.id] = to } else { all[t.id] = Self.between(t.pose, to, on) }
            // Who gave it away lets the arm down again.
            if let g = giver, let o = actors[g.by] { let free = o.arms.filter { g.arms.contains($0.number) && !self.busy(g.by, held).contains($0) }; for l in free { let b = Bend.mix(all[g.by]?.rest.limbs[l] ?? Bend(), Bend(), on); all[g.by]?.rest.limbs[l] = b == Bend() ? nil : b } }
        case .put:
            guard let w = thing?.id ?? held.filter({ $0.value.by == id }).keys.min(), let h = held[w], h.by == id, let t = actors[w] else { break }
            let now = all[w] ?? Pose(), here = now.place(t.feet, feet: t.feet), ground = t.feet.y - at.y
            // Without a place: a big thing on the ground, a small one back where it was, if that is near, or on the table below the hand.
            let table = actors.filter { $0.key != w && !$0.value.isSomebody && $0.value.box.width > t.box.width * 1.3 && $0.value.box.width < a.room.width * 0.7 && held[$0.key] == nil }.compactMap { id, o -> Double? in let p = all[id] ?? Pose(), l = p.place(CGPoint(x: o.box.minX, y: o.box.minY), feet: o.feet), r = p.place(CGPoint(x: o.box.maxX, y: o.box.minY), feet: o.feet); return min(l.x, r.x) < here.x && max(l.x, r.x) > here.x && l.y > here.y - a.box.height * 0.2 && l.y < at.y - 0.02 ? l.y : nil }.min()
            let isNear = a.held == nil && t.held == nil && hypot(t.feet.x - at.x, ground) < a.box.height + long && abs(ground) > 0.01
            var to = act.to ?? (h.isBig ? CGPoint(x: here.x, y: at.y) : isNear ? t.feet : CGPoint(x: here.x, y: table ?? at.y))
            let wide = t.box.width * now.wide / 2, side: Double = at.x <= to.x ? 1 : -1, gap = abs(to.x - at.x) - wide - a.middle.width * was.wide / 2
            to.x = min(max(to.x, a.room.minX + min(wide, a.room.width / 2)), a.room.maxX - min(wide, a.room.width / 2))
            var goal = at
            if !isSeated, gap > long * 0.7 { goal = CGPoint(x: inside(to.x - side * (wide + half * 0.9)), y: h.isBig ? to.y : at.y) }
            let g = share(hypot(goal.x - at.x, goal.y - at.y), size, act.lasts)
            go(&out, a, at, goal, g > 0 ? min(1, p / g) : 1, busy)
            if p < g { return out }
            if abs(goal.x - at.x) > 0.02, a.faces != .front { out.isFlipped = (goal.x > at.x) != (a.faces == .right) } else if !h.isBig { face(to.x, time - g * act.lasts) }
            let down = p >= 1 ? 1 : Self.ease((p - g) / (1 - g) / 0.6), off = p >= 1 ? 1 : Self.ease(((p - g) / (1 - g) - 0.6) / 0.4)
            var still = out
            still.wide = was.wide
            let from = carried(w, h, by: still, was: now)
            var end = now
            (end.about, end.turn, end.rest, end.isFlipped, end.by) = (nil, 0, Rest(), from.isFlipped, CGPoint(x: to.x - t.feet.x, y: to.y - t.feet.y))
            // A chair stands with its back away from the table, whichever way it was carried there.
            if h.isBig, let back = t.seat?.back, let x = desk(near: to.x, t.box.width, but: w, all, held) { end.isFlipped = (back == .left) != (x > to.x) }
            let grip = end.place(CGPoint(x: t.box.minX + h.grip.x * t.box.width, y: t.box.minY + (h.isBig ? 0.55 : h.grip.y) * t.box.height), feet: t.feet)
            let plain = settled(h.isBig || abs(goal.x - at.x) > 0.02 ? nil : to.x)
            for l in a.arms where h.arms.contains(l.number) { let hold = was.rest.limbs[l] ?? Bend(); out.rest.limbs[l] = off >= 1 && !isSeated ? nil : .mix(.mix(hold, aim(a, l, at: plain.back(grip, feet: a.feet), near: hold.turn), down), Bend(), off) }
            held[w] = nil
            var there = Self.between(from, end, down)
            if from.isFlipped != end.isFlipped { there.isFlipped = down < 0.5 ? from.isFlipped : end.isFlipped; there.wide *= max(0.08, abs(cos(down * .pi))) }
            all[w] = there
        case .eat:
            let n = max(1, (act.lasts / 1.6).rounded()), isWhole = act.lasts >= 3
            // With its back to the plate it turns round first, unless a chair holds it.
            if let t = thing, held[t.id] == nil, a.ahead != 0, !was.rest.isFixed {
                let x = t.pose.place(t.a.feet, feet: t.a.feet).x - at.x, looks = a.ahead * (was.isFlipped ? -1 : 1)
                if x * looks < -a.box.width * 0.2 {
                    var there = was
                    turned(&there, !was.isFlipped, 1)
                    var out = doing(act, id, a, there, p, time, slot: slot, &all, &held)
                    if time < 0.3, p < 1 { if time < 0.15 { (out.isFlipped, out.rest) = (was.isFlipped, was.rest) }; out.wide *= max(0.08, abs(cos(time / 0.3 * .pi))) }
                    return out
                }
            }
            var food = thing
            if let f = food, let h = held[f.id], h.by == id { food!.pose = carried(f.id, h, by: was, was: f.pose) }
            let inHand = thing.map { held[$0.id]?.by == id } ?? false, drinks = thing?.a.isVessel == true
            // Eaten out of the hand: nothing is left in it, and the arm goes down.
            let isEmptied = inHand && isWhole && !drinks
            guard p < 1 else {
                if isEmptied, let w = thing?.id { for l in a.arms where held[w]!.arms.contains(l.number) { out.rest.limbs[l] = nil }; held[w] = nil }
                if let f = food, !drinks { all[f.id]!.alpha = isWhole ? 0 : f.pose.alpha; if !isWhole { all[f.id]!.wide *= 0.6; all[f.id]!.high *= 0.6 } }
                break
            }
            let x = p * n, i = min(n - 1, x.rounded(.down)), q = x - i, up = q < 0.3 ? 0 : q < 0.55 ? Self.ease((q - 0.3) / 0.25) : q < 0.75 || i == n - 1 && !drinks ? 1 : 1 - Self.ease((q - 0.75) / 0.25), k = Self.hold(p, 0.25 / n, 1 - 0.34 / n)
            let plate = food.map { $0.pose.place(CGPoint(x: $0.a.box.midX, y: $0.a.box.minY + $0.a.box.height * (drinks ? 0.5 : 0.35)), feet: $0.a.feet) } ?? was.place(CGPoint(x: a.middle.midX + a.ahead * a.middle.width * 0.8, y: a.middle.minY + a.middle.height * 0.75), feet: a.feet)
            // The hand with the spoon, or the one that has the food in it.
            let own = busy.filter { l in held.contains { $0.value.by == id && $0.value.arms.contains(l.number) && (inHand ? $0.key == thing?.id : !$0.value.isBig) } }.min { $0.number < $1.number }
            if let l = own ?? arm(a, was, to: plate, busy: busy) {
                // The spoon goes to the plate and to the mouth, and the hand stays that far away.
                let spoon = own == nil || inHand ? nil : held.first { $0.value.by == id && $0.value.arms.contains(l.number) }.flatMap { actors[$0.key]?.rod }, tool = turns ? spoon.map { hypot($0.a.x - $0.b.x, $0.a.y - $0.b.y) * 0.8 } ?? 0 : 0
                let side = a.ahead != 0 ? a.ahead : l.pivot.x < a.middle.midX ? -1.0 : 1, dish = was.back(plate, feet: a.feet)
                let rest = was.rest.limbs[l] ?? Bend(), low = inHand ? rest : aim(a, l, at: CGPoint(x: dish.x - side * tool * 0.5, y: dish.y - tool * 0.6), near: rest.turn), high = aim(a, l, at: CGPoint(x: a.lips.x + side * tool * 0.75, y: a.lips.y + a.box.height * 0.025 + tool * 0.4), near: low.turn, least: 0.4), b = Bend.mix(low, high, up)
                if tool > 0 {
                    // Towards the soup and then the mouth. Worked out between fixed directions, so that it never turns the other way all at once.
                    func wound(_ w: Double) -> Double { var w = side > 0 ? w : .pi - w; while w < -2.3 { w += 2 * .pi }; while w >= 2 * .pi - 2.3 { w -= 2 * .pi }; return w }
                    func way(_ b: Bend, _ to: CGPoint) -> Double { let h = b.on(a.tip(l), l.pivot); return wound(atan2(to.y - h.y, to.x - h.x)) }
                    let h = rest.on(a.tip(l), l.pivot), o = rest.on(l.pivot, l.pivot), w = atan2(h.y - o.y, h.x - o.x), still = wound(w - (cos(w) >= 0 ? 0.5 : -0.5)), from = way(low, dish), to = way(high, a.lips), now = still + (from + (to - from) * up - still) * k, own = side > 0 ? now : .pi - now
                    out.rod = (was.isFlipped ? .pi - own : own) + was.tilt
                }
                out.rest.limbs[l] = .mix(isEmptied && i == n - 1 ? Bend() : rest, b, k)
                if up > 0.02, k > 0.02 { out.over = l }
                // A cup goes along to the mouth and back.
                if let f = food, drinks, !inHand { let s = was.place(low.on(a.tip(l), l.pivot), feet: a.feet), e = was.place(b.on(a.tip(l), l.pivot), feet: a.feet); all[f.id]!.by.x += e.x - s.x; all[f.id]!.by.y += e.y - s.y }
            }
            let side = food.map { $0.pose.place($0.a.feet, feet: $0.a.feet).x >= at.x ? 1.0 : -1 } ?? a.ahead * (was.isFlipped ? -1 : 1)
            out.turn += side * 0.03 * (1 - up) * k
            if let h = a.head { out.limbs[h] = (a.ahead != 0 ? a.ahead : side * (was.isFlipped ? -1 : 1)) * 0.09 * up * k }
            if let f = food, !drinks {
                // Another piece is gone each time the hand leaves the plate, or the mouth when it is held.
                let bites = (i + Self.ease((q - (inHand ? 0.62 : 0.28)) / 0.08)) / n, s = max(0.02, isWhole ? 1 - bites : 1 - bites * 0.4)
                all[f.id]!.wide *= s; all[f.id]!.high *= s
                if isWhole { all[f.id]!.alpha = f.pose.alpha * min(1, s * 12) }
            }
            // Open for the spoon, then it chews until the next one comes.
            let since = q >= 0.6 ? q - 0.6 : i > 0 ? q + 0.4 : 9, bite = q < 0.6 ? Self.ease((q - 0.42) / 0.13) : 1 - Self.ease((q - 0.6) / 0.07)
            out.chew = max(bite * 0.95, drinks || since > 0.75 ? 0 : (0.5 - 0.5 * cos(since * act.lasts / n * 2 * .pi * 2.6)) * 0.5) * (p > 0.98 ? (1 - p) * 50 : 1)
        case .reach:
            let to = thing.map { $0.pose.place(CGPoint(x: $0.a.box.midX, y: $0.a.box.midY), feet: $0.a.feet) } ?? act.to ?? out.place(CGPoint(x: a.box.midX + (a.ahead == 0 ? 1 : a.ahead) * a.box.width, y: a.middle.minY + a.middle.height * 0.3), feet: a.feet)
            face(to.x, p >= 1 ? 1 : time)
            guard p < 1 else { break }
            let k = Self.hold(p, 0.35, 0.68), side: Double = to.x >= at.x ? 1 : -1
            if let l = arm(a, out, to: to, busy: busy) { let plain = settled(to.x), rest = was.rest.limbs[l] ?? Bend(); out.rest.limbs[l] = .mix(rest, aim(a, l, at: plain.back(to, feet: a.feet), near: rest.turn), k) }
            out.turn += side * (a.arms.isEmpty ? 0.12 : 0.06) * k
        case .look:
            let to = thing.map { $0.pose.place(CGPoint(x: $0.a.box.midX, y: $0.a.box.midY), feet: $0.a.feet) } ?? act.to, e = act.lasts <= 0 || p >= 1 ? 1 : Self.ease(time / min(0.6, act.lasts))
            var final = was
            if let to, a.faces != .front, !was.rest.isFixed, abs(to.x - at.x) > a.box.width * 0.5 { final.isFlipped = (to.x > at.x) != (a.faces == .right); turned(&out, final.isFlipped, p >= 1 ? 1 : time) }
            let start = out.rest
            var r = start
            (r.look, r.lean, r.gaze) = (0, 0, .zero)
            if let to {
                let eye = a.head.flatMap { a.limbs[$0] } ?? CGPoint(x: a.box.midX, y: a.box.minY + a.box.height * 0.3), v = { let q = final.back(to, feet: a.feet); return CGPoint(x: q.x - eye.x, y: q.y - eye.y) }(), far = max(0.001, hypot(v.x, v.y))
                if a.head != nil, turns {
                    // From the side the head goes up and down; from the front it leans to where it looks.
                    r.look = a.ahead != 0 ? (a.ahead * v.x < 0 && abs(v.x) > abs(v.y) ? 0 : a.ahead * min(0.4, max(-0.45, atan2(v.y, max(0.02, a.ahead * v.x)) * 0.7))) : min(0.24, max(-0.24, v.x / far * 0.24))
                } else {
                    let most = min(0.008, a.box.height * 0.03)
                    r.gaze = CGPoint(x: v.x / far * most, y: v.y / far * most)
                    r.lean = turns ? (to.x >= at.x ? 0.045 : -0.045) : 0
                }
            }
            out.rest = .mix(start, r, e)
        default: break
        }
        return out
    }
    /// On its way from one place to another.
    static func between(_ a: Pose, _ b: Pose, _ k: Double) -> Pose {
        if k <= 0 { return a }; if k >= 1 { return b }
        var out = b
        out.about = nil
        out.by = CGPoint(x: a.by.x + (b.by.x - a.by.x) * k, y: a.by.y + (b.by.y - a.by.y) * k - sin(k * .pi) * 0.012)
        out.rest = .mix(a.rest, b.rest, k)
        out.turn = a.turn + (b.turn - a.turn) * k
        return out
    }

    // MARK: What lies before what

    /// Who is put before or behind whom. Nobody after it: before everything.
    struct Lift: Equatable { var what: [Int], isBefore: Bool, of: [Int] }
    /// A chair goes behind the one who sits on it, what is held before the one who holds it, and what is put on a table lies on it.
    func lifts(at t: Double) -> [Lift] {
        acts.enumerated().flatMap { n, d -> [Lift] in
            if t >= d.at, let l = passes[n] { return l }
            // On top of a thing, and before it from the moment one is above it.
            if isCalm, t >= d.at + d.lasts * 0.45, let first = d.who.first, let a = actors[first], let m = mount(d, a, [:]) { return [Lift(what: d.who, isBefore: true, of: [m.id])] }
            guard t >= d.at || d.verb == .sit, let w = d.with, let thing = actors[w], let first = d.who.first(where: { $0 != w }), let a = actors[first] else { return [] }
            let who = d.who.filter { $0 != w }
            switch d.verb {
            case .sit: return t >= d.at || !isMet(w, who, before: d) ? [Lift(what: [w], isBefore: false, of: who)] : []
            // A chair that floats along is right behind the one who has it: it never covers them, and no table stands between the two.
            case .take where isCalm && Self.isBig(thing, for: a) && t < d.at + d.lasts * 0.5: return []
            // A big cake is no chair: it lies before what it comes to stand on, a blanket or a table, all the way there.
            case .take where isCalm && Self.isBig(thing, for: a) && !thing.isFurniture: return [Lift(what: [w], isBefore: true, of: who)]
            case .put where isCalm && Self.isBig(thing, for: a) && !thing.isFurniture: return [Lift(what: [w], isBefore: true, of: who + grounds(of: w, at: d.to ?? thing.feet))]
            case .take where isCalm && Self.isBig(thing, for: a), .put where isCalm && Self.isBig(thing, for: a): return [Lift(what: [w], isBefore: true, of: who), Lift(what: [w], isBefore: false, of: around(who, but: w))]
            case .take: return [Lift(what: [w], isBefore: true, of: who)]
            case .put: return Self.isBig(thing, for: a) ? [] : [Lift(what: [w], isBefore: true, of: [])]
            case .eat: return thing.isVessel ? [Lift(what: [w], isBefore: true, of: who)] : []
            default: return []
            }
        }
    }
    /// What a thing comes to stand on: wider than it, and there where it is put.
    private func grounds(of w: Int, at p: CGPoint) -> [Int] {
        guard let thing = actors[w] else { return [] }
        return actors.filter { id, o in id != w && !o.isSomebody && o.box.width > thing.box.width * 1.15 && o.box.insetBy(dx: -0.01, dy: -0.03).contains(p) }.map(\.key).sorted()
    }
    /// Whether a seat lay on somebody from the start, or is brought first. Otherwise it is behind them all the time, and they do not walk behind it.
    private func isMet(_ w: Int, _ who: [Int], before d: Deed) -> Bool { acts.contains { $0.at < d.at && $0.with == w && $0.verb != .sit } || who.contains { actors[$0].map { $0.box.intersects(actors[w]!.box) } == true } }
    /// The places in a new order, from the back. `owners`: whom each of them belongs to.
    static func stacked(_ owners: [Int?], _ lifts: [Lift]) -> [Int] {
        var all = Array(owners.indices)
        for l in lifts {
            let others = all.indices.filter { i in owners[all[i]].map { l.of.contains($0) } == true }
            guard let edge = l.of.isEmpty ? all.count - 1 : l.isBefore ? others.last : others.first else { continue }
            let moved = all.indices.filter { i in owners[all[i]].map { l.what.contains($0) } == true && (l.isBefore ? i < edge : i > edge) }
            guard !moved.isEmpty else { continue }
            let numbers = moved.map { all[$0] }, at = all[edge], gone = Set(numbers)
            all.removeAll { gone.contains($0) }
            guard let k = all.firstIndex(of: at) else { all += numbers; continue }
            all.insert(contentsOf: numbers, at: l.isBefore ? k + 1 : k)
        }
        return all
    }
}

// MARK: On a page

nonisolated extension [CGPoint] {
    /// Whether a point lies inside this outline, so far from its edge.
    func holds(_ q: CGPoint, _ deep: Double) -> Bool {
        var isIn = false, near = Double.infinity, b = self[count - 1]
        for a in self {
            if (a.y > q.y) != (b.y > q.y), q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x { isIn.toggle() }
            let x = b.x - a.x, y = b.y - a.y, k = Swift.min(1, Swift.max(0, ((q.x - a.x) * x + (q.y - a.y) * y) / Swift.max(1e-12, x * x + y * y)))
            near = Swift.min(near, hypot(a.x + x * k - q.x, a.y + y * k - q.y))
            b = a
        }
        return isIn && near >= deep
    }
}

nonisolated extension PadItem {
    /// The shadow somebody casts on the floor: on a chair there is none.
    var isShade: Bool { paint?.manner == "see" && limb == nil && face == nil && isArea }
    /// As it was drawn, standing.
    var upright: PadItem {
        guard let s = seated else { return self }
        var out = self
        (out.shape, out.seated) = (s.shape, nil)
        if let p = s.limb { out.limb?.pivot = p }
        if let p = s.face { out.face?.pivot = p }
        return out
    }
    /// The same with its standing drawing changed in the same way. `k`: how many times as large.
    func reseated(_ old: PadItem, _ k: Double, isMirrored: Bool = false, _ on: (CGPoint) -> CGPoint, _ change: (PadItem) -> PadItem) -> PadItem {
        guard var s = old.seated else { return self }
        let new = change(old.upright), side: Double = isMirrored ? -1 : 1
        (s.shape, s.limb, s.face, s.about) = (new.shape, new.limb?.pivot, new.face?.pivot, on(s.about))
        s.rest.by = CGPoint(x: s.rest.by.x * k * side, y: s.rest.by.y * k)
        s.rest.gaze = CGPoint(x: s.rest.gaze.x * k * side, y: s.rest.gaze.y * k)
        (s.rest.turn, s.rest.lean, s.rest.look) = (s.rest.turn * side, s.rest.lean * side, s.rest.look * side)
        if let b = s.bend { s.bend = isMirrored ? b.mirrored : b; s.bend!.by = CGPoint(x: s.bend!.by.x * k, y: s.bend!.by.y * k) }
        var out = self
        out.seated = s
        return out
    }
    /// Every point somewhere else, also turned: a box that is turned is no box any more, but an outline.
    func reshaped(_ isTurned: Bool, _ on: (CGPoint) -> CGPoint) -> PadItem {
        guard isTurned, case .box(let r, let round) = shape else { return mapped(1, keepsTrace: true, on) }
        if !text.isEmpty { let c = CGPoint(x: r.midX, y: r.midY), q = on(c); return mapped(1, keepsTrace: true) { CGPoint(x: $0.x + q.x - c.x, y: $0.y + q.y - c.y) } }
        var out = self
        let edge = round ? (0..<12).map { let a = Double($0) / 12 * 2 * .pi; return CGPoint(x: r.midX + r.width / 2 * cos(a), y: r.midY + r.height / 2 * sin(a)) } : [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        out.shape = .line(edge, tip: false, closed: true, smooth: round)
        return out.mapped(1, keepsTrace: true, on)
    }
    /// This line of somebody who stands, as it is when they sit, hold something or look somewhere. `turns`: an art that cannot turn a part moves it as a whole.
    func seated(_ rest: Rest, _ bend: Bend?, about o: CGPoint, turns: Bool) -> PadItem {
        var out = self, own = rest
        own.limbs = [:]
        let s = Seated(shape: shape, limb: limb?.pivot, face: face?.pivot, about: o, rest: own, bend: bend)
        if let b = bend, let pivot = limb?.pivot {
            if turns { out = out.reshaped(b.turn != 0) { b.on($0, pivot) } } else { let c = CGPoint(x: bounds.midX, y: bounds.midY), q = b.on(c, pivot); out = out.mapped(1, keepsTrace: true) { CGPoint(x: $0.x + q.x - c.x, y: $0.y + q.y - c.y) } }
        }
        if rest.look != 0, let l = limb, l.kind == .head { let b = Bend(turn: rest.look), pivot = bend?.on(l.pivot, l.pivot) ?? l.pivot; out = out.reshaped(true) { b.on($0, pivot) } }
        if face?.kind == .eyes, rest.gaze != .zero { out = out.mapped(1, keepsTrace: true) { CGPoint(x: $0.x + rest.gaze.x, y: $0.y + rest.gaze.y) } }
        let body = Bend(turn: rest.turn + rest.lean, high: rest.high, by: rest.by)
        out = out.reshaped(body.turn != 0) { body.on($0, o) }
        out.seated = s
        return out
    }
}

extension BoardPage {
    /// The page and everybody on it as a film needs them: those who take part stand as they were drawn, and are told how they sit and what they hold.
    func cast(_ acts: [Deed]) -> (page: BoardPage, people: [Int: Choreography.Actor]) {
        var who = Set(acts.flatMap { $0.who + ($0.with.map { [$0] } ?? []) })
        for s in steps { if let h = s.held { let id = root(s); if who.contains(id) { who.insert(h.by) } else if who.contains(h.by) { who.insert(id) } } }
        // Who sits down has to know who sits there already.
        if acts.contains(where: { $0.verb == .sit }) { for s in steps where s.isSeated { who.insert(root(s)) } }
        var out = self, rests: [Int: (rest: Rest, about: CGPoint)] = [:]
        for s in steps where who.contains(root(s)) { for i in s.sketch { if let q = i.seated {
            let id = root(s)
            if rests[id] == nil { rests[id] = (q.rest, q.about) }
            if let b = q.bend, var l = i.limb, let p = q.limb { l.pivot = p; rests[id]!.rest.limbs[l] = b }
        } } }
        for i in out.steps.indices { if let r = rests[root(steps[i])] { for j in out.steps[i].sketch.indices {
            let item = out.steps[i].sketch[j]
            if item.seated != nil { out.steps[i].sketch[j] = item.upright; continue }
            // What came to it while it sat, such as a hat.
            guard !item.isEraser else { continue }
            let a = -(r.rest.turn + r.rest.lean), o = r.about
            out.steps[i].sketch[j] = item.reshaped(a != 0) { let x = $0.x - o.x - r.rest.by.x, y = $0.y - o.y - r.rest.by.y; return CGPoint(x: o.x + x * cos(a) - y * sin(a), y: o.y + (x * sin(a) + y * cos(a)) / max(0.1, r.rest.high)) }
        } } }
        var people = out.actors
        for (id, r) in rests { people[id]?.rest = r.rest; people[id]?.about = r.about }
        for s in steps { if let h = s.held, let id = people[root(s)] == nil ? nil : root(s), people[h.by] != nil, who.contains(id) { people[id]!.held = h } }
        return (out, people)
    }
    /// Where one sits on a thing, by its lines: a broad flat one with something above it, or else the top of a stool.
    static func seat(_ parts: [CGRect], _ box: CGRect, name: String, faces: Faces) -> Seat {
        let n = name.lowercased(), words = Set(n.split { !$0.isLetter }.map(String.init)), h = max(0.001, box.height), w = max(0.001, box.width)
        func isNamed(_ all: [String]) -> Bool { all.contains { words.contains($0) || $0.first!.isASCII == false && n.contains($0) } }
        let flat = parts.filter { $0.width >= w * 0.42 && $0.height <= h * 0.38 && $0.midY < box.minY + h * 0.88 }, low = flat.filter { $0.minY > box.minY + h * 0.24 && $0.minY < box.minY + h * 0.8 }
        let hasBack = isNamed(["chair", "armchair", "sofa", "couch", "throne", "椅子", "沙发"])
        var y = box.minY + h * 0.52, deep = 0.0, room = box.insetBy(dx: w * 0.08, dy: 0)
        if let s = low.max(by: { ($0.width, -$0.minY) < ($1.width, -$1.minY) }) { (y, deep) = (s.minY, s.height); if s.width < w * 0.9 { room = s } } else if !hasBack { y = flat.map(\.minY).min() ?? (isNamed(["stool", "bench", "box", "rock", "stone", "log", "stump", "pouf", "cushion", "pillow", "bed", "crate", "凳子", "长凳"]) || h < w * 1.1 ? box.minY + h * 0.06 : y) }
        if deep == 0, let s = flat.first(where: { $0.minY == y }) { deep = s.height }
        // The back of a chair that is seen from the side is narrow and rises at one end of it.
        let tall = parts.filter { $0.width < w * 0.45 && $0.minY < y - h * 0.2 && $0.height > h * 0.2 }
        var back: Faces?
        if faces != .front { back = faces.other } else if let l = tall.map(\.minX).min(), let r = tall.map(\.maxX).max() {
            if r < box.midX + w * 0.05 { back = .left } else if l > box.midX - w * 0.05 { back = .right }
        }
        var out = Seat(left: room.minX, right: room.maxX, y: y, back: back, deep: deep)
        // One sits at the front edge of a table, but stands on the broad surface behind it.
        if !hasBack, !isNamed(["bed", "bench", "床"]), let top = flat.min(by: { $0.minY < $1.minY }), top.width > w * 0.8, top.minY < y { out.stand = top.minY...max(top.maxY, y) }
        return out
    }
    /// What is drunk from, or eaten out of, stays.
    static func isVessel(_ name: String) -> Bool {
        let first = name.lowercased().replacing(/\ (of|with) .*/, with: "").split { !$0.isLetter }.last.map(String.init) ?? ""
        return ["cup", "mug", "glass", "bottle", "teacup", "goblet", "can", "bowl", "plate", "jug", "teapot", "straw"].contains(first) || ["杯", "碗", "盘", "瓶"].contains { name.hasSuffix($0) || name.hasSuffix($0 + "子") }
    }
    var held: [Int: Grasp] { Dictionary(steps.compactMap { s in s.held.map { (root(s), $0) } }) { a, _ in a } }
}

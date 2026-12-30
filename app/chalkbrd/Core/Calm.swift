import CoreGraphics
import Foundation

/// The calm way to move, which is the usual one: a figure glides softly as a whole, as it was drawn. Hands, feet and head stay where they are on the body; a part turns only where
/// it is fixed so well that nothing comes apart, and then by a few degrees. What cannot be shown rightly that way is not shown.
nonisolated enum Calm {
    /// How far a part turns at most.
    static let leg = 0.12, head = 0.07, arm = 0.75, wing = 0.2, lean = 0.05
    /// How far one goes in a second, in shares of the page, so that the eye can follow. Running and flying are quicker.
    static func speed(_ v: Deed.Verb) -> Double { [.run, .fly, .slide].contains(v) ? 0.42 : 0.3 }
    /// So far below the seat's own ground feet may stand: a little nearer to us than the chair.
    static let nearer = 0.045
    static func most(_ k: Limb.Kind) -> Double { switch k { case .leg: leg; case .head: head * 1.5; case .arm: arm + 0.12; case .wing: wing; default: 0 } }
    /// Up and down again, and at rest at both ends.
    static func wave(_ p: Double) -> Double { let s = sin(min(1, max(0, p)) * .pi); return s * s }
    /// What one can stand on, besides furniture.
    static let grounds = ["bed", "rock", "stone", "log", "stump", "box", "crate", "step", "stairs", "platform", "stage", "cabinet", "counter", "worktop", "shelf", "roof", "床", "石", "箱", "台"]

    /// Everything gets the time it needs: a way that is too far for its seconds takes longer, and what comes after it waits.
    static func paced(_ acts: [Deed], _ people: [Int: Choreography.Actor], turns: Bool) -> [Deed] {
        guard acts.contains(where: { $0.verb.travels || $0.verb == .jump }) else { return acts }
        let c = Choreography(actors: people, acts: acts, turns: turns)
        var out = acts, extra: [(at: Double, by: Double)] = []
        for i in acts.indices.sorted(by: { (acts[$0].ends, $0) < (acts[$1].ends, $1) }) where (acts[i].verb.travels || acts[i].verb == .jump) && acts[i].lasts < 4.5 {
            let d = acts[i], a = c.poses(at: d.at), b = c.poses(at: d.verb == .leave ? d.ends - 0.001 : d.ends)
            var far = d.who.compactMap { w in a[w].flatMap { p in b[w].map { hypot($0.by.x - p.by.x, $0.by.y - p.by.y) } } }.max() ?? 0
            if d.verb == .enter, let p = d.who.first.flatMap({ people[$0] }) { far = min(p.box.maxX - p.room.minX, p.room.maxX - p.box.minX) }
            let need = min(4.5, far / speed(d.verb)), span = d.lasts + extra.filter { $0.at > d.at + 0.05 && $0.at <= d.ends }.reduce(0) { $0 + $1.by }
            guard need > d.lasts + 0.2 else { continue }
            out[i].lasts = need
            if need > span { extra.append((d.ends, need - span)) }
        }
        guard !extra.isEmpty else { return out }
        for i in out.indices { out[i].at += extra.filter { $0.at <= acts[i].at + 0.05 }.reduce(0) { $0 + $1.by } }
        // A film has its longest; before that, better a little quicker than cut off.
        return (out.map(\.ends).max() ?? 0) > Film.longest ? acts : out
    }
}

nonisolated extension Choreography.Actor {
    /// How somebody who was left in the lively way begins: on the same seat, but with arms and legs as they were drawn.
    var calmed: Rest {
        if rest == Rest() || rest.turn == 0 && rest.high == 1 && rest.gaze == .zero && abs(rest.look) <= Calm.head && abs(rest.lean) <= Calm.lean && rest.limbs.allSatisfy({ $0.key.kind == .leg && $0.value.turn == 0 && $0.value.high == 1 }) { return rest }
        var out = Rest(isSeated: rest.isSeated, isFixed: rest.isFixed)
        if let h = head, sound.contains(h) { out.look = min(Calm.head, max(-Calm.head, rest.look)) }
        guard rest.isSeated, legs.count < 4 || ahead == 0 else { return out }
        let m = middle, low = legs.isEmpty ? feet.y : min(feet.y, m.maxY)
        var p = Pose(); (p.rest, p.about) = (rest, about)
        let s = p.place(CGPoint(x: m.midX, y: low), feet: feet)
        out.by = CGPoint(x: s.x - m.midX, y: s.y - low)
        // On the ground the body goes down behind its own legs, as far as it can.
        if out.by.y > 0 { out.isLow = true; let k = min(out.by.y, tuck); out.by.y = k; if k > 0 { for l in legs { out.limbs[l] = Bend(by: CGPoint(x: 0, y: -k)) } } }
        return out
    }
    /// Its legs may swing: seen from the side, and each of them well fixed.
    var strides: Bool { ahead != 0 && [2, 4].contains(legs.count) && legs.allSatisfy(sound.contains) }
}

nonisolated extension Choreography {
    /// The middle of the body, which stays where it is when somebody turns round.
    private func centre(_ a: Actor, _ p: Pose) -> Double { p.place(CGPoint(x: a.middle.midX, y: a.feet.y), feet: a.feet).x }
    private func shift(_ out: inout Pose, _ a: Actor, to x: Double) { out.by.x += x - centre(a, out) }
    /// From one picture to the next it looks the other way, as a cut-out does: never thin in between.
    private func turn(_ out: inout Pose, _ a: Actor, _ isFlipped: Bool) { guard out.isFlipped != isFlipped else { return }; let x = centre(a, out); out.isFlipped = isFlipped; shift(&out, a, to: x) }
    private func turn(_ out: inout Pose, _ a: Actor, towards x: Double, unless far: Double) { let c = centre(a, out); if a.faces != .front, abs(x - c) > far { turn(&out, a, (x > c) != (a.faces == .right)) } }

    /// The top of a thing: `y` is where the feet stand on it, `floor` where the thing itself stands.
    struct Perch { var id: Int, y: Double, left: Double, right: Double, top: Double, deep: Double, floor: Double }
    /// Where one comes to stand on a thing.
    func mount(_ act: Deed, _ a: Actor, _ all: [Int: Pose]) -> Perch? {
        guard act.verb == .jump || [.walk, .run, .hop].contains(act.verb) && act.to != nil else { return nil }
        /// Where it was asked for, when that lies on the top; else a little behind its front edge.
        func on(_ m: Perch) -> Perch { var m = m; if let y = act.to?.y, y >= m.top, y <= m.top + m.deep { m.y = y }; return m }
        if act.verb == .jump, let w = act.with, !act.who.contains(w), let t = actors[w] { return top(w, t, all).flatMap { $0.right - $0.left > a.middle.width * 0.4 ? on($0) : nil } }
        guard let to = act.to else { return nil }
        let ground = a.feet.y + (act.who.compactMap { all[$0]?.by.y }.first ?? 0)
        return actors.compactMap { id, t -> Perch? in
            // Who walks behind a table does not climb it.
            guard !act.who.contains(id), t.isFurniture || Calm.grounds.contains(where: { t.name.contains($0) }), t.box.width < a.room.width * 0.85, act.verb == .jump || a.rank > t.rank, let m = top(id, t, all) else { return nil }
            return to.x > m.left && to.x < m.right && to.y > m.top - 0.045 && to.y < m.top + max(0.03, m.deep) && abs(ground - m.top) > 0.03 ? m : nil
        }.min { ($0.right - $0.left, $0.id) < ($1.right - $1.left, $1.id) }.map(on)
    }
    private func top(_ id: Int, _ t: Actor, _ all: [Int: Pose]) -> Perch? {
        guard let s = t.seat, !t.isSomebody, t.held == nil else { return nil }
        let p = all[id] ?? Pose(), l = p.place(CGPoint(x: s.left, y: s.stand?.lowerBound ?? s.y), feet: t.feet), r = p.place(CGPoint(x: s.right, y: s.stand?.upperBound ?? s.y + s.deep), feet: t.feet), deep = max(0, r.y - l.y)
        return Perch(id: id, y: l.y + min(0.03, deep * 0.4), left: min(l.x, r.x), right: max(l.x, r.x), top: l.y, deep: deep, floor: p.place(t.feet, feet: t.feet).y)
    }
    /// The thing somebody stands on, who is to go away from it.
    private func perch(_ act: Deed, _ id: Int, _ a: Actor, _ at: CGPoint, _ all: [Int: Pose]) -> Perch? {
        actors.compactMap { w, t -> Perch? in
            guard w != id, t.isFurniture || Calm.grounds.contains(where: { t.name.contains($0) }), let m = top(w, t, all), at.x > m.left - 0.01, at.x < m.right + 0.01, at.y > m.top - 0.005, at.y < m.top + max(m.deep, 0.03) + 0.005, m.floor > at.y + 0.04 else { return nil }
            // One who stands behind a table has it before them.
            return a.rank > t.rank || acts.contains { $0.at < act.at && $0.who.contains(id) && mount($0, a, [:])?.id == w } ? m : nil
        }.min { $0.id < $1.id }
    }
    /// A free place on it, as near to the middle as can be: not on the cake, nor on somebody who is there already.
    private func free(_ m: Perch, _ who: [Int], _ wide: Double, _ all: [Int: Pose]) -> Double {
        let half = min(wide, m.right - m.left) / 2, middle = (m.left + m.right) / 2
        let taken = actors.compactMap { id, o -> (Double, Double)? in
            guard id != m.id, !who.contains(id), let p = all[id], p.alpha > 0.05 else { return nil }
            let b = moved(o, p).offsetBy(dx: p.rest.by.x, dy: 0), low = p.rest.isSeated ? p.place(CGPoint(x: o.middle.midX, y: o.middle.maxY), feet: o.feet).y : b.maxY
            return b.width < (m.right - m.left) * 0.7 && b.maxX > m.left && b.minX < m.right && low > m.top - 0.012 && low < m.top + max(m.deep, 0.02) + 0.012 ? (b.minX - 0.004, b.maxX + 0.004) : nil
        }
        func cost(_ x: Double) -> Double { taken.reduce(abs(x - middle)) { $0 + max(0, min(x + half, $1.1) - max(x - half, $1.0)) * 20 } }
        return (0...40).map { m.left + half + (m.right - m.left - half * 2) * Double($0) / 40 }.min { cost($0) < cost($1) } ?? middle
    }

    /// A soft way from here to there. `up`: how high it floats on the way. `isBody`: the middle of the body goes there, whichever way the tail lies.
    private func glide(_ out: inout Pose, _ a: Actor, to goal: CGPoint, _ p: Double, up: Double = 0, isBody: Bool = false) {
        var end = out
        end.by = CGPoint(x: goal.x - a.feet.x, y: goal.y - a.feet.y)
        if isBody { shift(&end, a, to: goal.x) }
        let from = CGPoint(x: centre(a, out), y: out.by.y), to = centre(a, end), rises = up > 0 && end.by.y < from.y - 0.02, falls = up > 0 && end.by.y > from.y + 0.02
        guard p < 1 else { out.by = end.by; return }
        // First up and then over it, or over the edge and then down.
        let x = Self.ease(rises ? (p - 0.12) / 0.88 : falls ? p / 0.85 : p), y = Self.ease(rises ? p / 0.8 : falls ? (p - 0.15) / 0.85 : p)
        shift(&out, a, to: from.x + (to - from.x) * x)
        out.by.y = from.y + (end.by.y - from.y) * y - Calm.wave(p) * up
        if up > 0 { out.air = max(out.air, min(1, Calm.wave(min(p * 2, 1) / 2 + (p > 0.8 ? (p - 0.8) * 2.5 : 0)))) }
    }

    /// One thing that somebody does, for the calm way.
    func calm(_ act: Deed, _ id: Int, _ a: Actor, _ was: Pose, _ other: (id: Int, a: Actor, pose: Pose)?, _ q: Double, _ since: Double, slot: (Int, Int), aside: Double, _ all: inout [Int: Pose], _ held: inout [Int: Grasp]) -> Pose {
        var out = was, p = q, time = since
        let isNow = q < 1
        // First on its feet, then on its way.
        if act.verb.rises, was.rest != Rest() {
            let up = min(0.8, act.lasts * 0.4)
            out.rest = .mix(was.rest, Rest(), !isNow || up <= 0 ? 1 : Self.ease(since / up))
            if was.rest.castsNone, since < up { out.air = 1 - Self.ease(since / up) }
            if isNow { (p, time) = (max(0, (since - up) / (act.lasts - up)), max(0, since - up)) }
            if p <= 0, act.verb != .enter { return out }
        }
        let box = moved(a, out), size = max(0.03, box.height), at = CGPoint(x: a.feet.x + out.by.x, y: a.feet.y + out.by.y), isSeated = was.rest.isSeated, half = box.width / 2, room = a.room.insetBy(dx: min(half, a.room.width / 2), dy: 0)
        let thing = other.map { (id: $0.id, a: $0.a, pose: $0.pose) }, wide = a.middle.width * out.wide
        func inside(_ x: Double) -> Double { min(max(x, min(room.minX, at.x)), max(room.maxX, at.x)) }
        /// Who sits on a chair with a back cannot turn round.
        func face(_ x: Double) { if !was.rest.isFixed { turn(&out, a, towards: x, unless: a.box.width * 0.2) } }
        let head = a.head.flatMap { a.sound.contains($0) && turns ? $0 : nil }

        switch act.verb {
        case .walk, .run, .hop, .fly, .swim, .slide, .enter, .leave:
            var goal = CGPoint(x: act.to?.x ?? box.midX, y: act.to?.y ?? box.maxY), up = 0.0, isBody = act.to != nil && act.verb != .slide
            let stood = [.walk, .run, .hop, .leave].contains(act.verb) ? perch(act, id, a, at, all) : nil
            if act.verb == .enter {
                // It ends where it is drawn, and comes in from the edge that is nearer.
                (goal, isBody) = (a.feet, false)
                out.by = CGPoint(x: (a.box.midX < a.room.midX ? a.room.minX - a.box.width * 0.6 : a.room.maxX + a.box.width * 0.6) - a.feet.x, y: 0)
                out.alpha = 1
            } else if act.verb == .leave {
                var isRight = act.to.map { $0.x > a.room.midX } ?? (a.faces == .front ? box.midX > a.room.midX : (a.faces == .right) != was.isFlipped)
                // Not through somebody, when the other way is free.
                func isFree(_ right: Bool) -> Bool { !actors.contains { w, o in w != id && o.isSomebody && !act.who.contains(w) && (all[w]?.alpha ?? 0) > 0.05 && { let b = moved(o, all[w]!); return (right ? b.midX > box.midX : b.midX < box.midX) && b.midX > a.room.minX && b.midX < a.room.maxX && b.minY < box.maxY && b.maxY > box.minY }() } }
                if act.to == nil, !isFree(isRight), isFree(!isRight) { isRight.toggle() }
                (goal.x, isBody) = (isRight ? a.room.maxX + box.width * 0.6 : a.room.minX - box.width * 0.6, false)
                // From the sofa it comes down first, beside it, and then goes.
                if let m = stood {
                    let h = min(0.5, 1.4 / max(0.1, act.lasts))
                    turn(&out, a, towards: goal.x, unless: 0)
                    glide(&out, a, to: CGPoint(x: min(max(isRight ? m.right + half : m.left - half, room.minX), room.maxX), y: m.floor + 0.01), isNow ? min(1, p / h) : 1, up: size * 0.1)
                    if isNow, p < h { return out }
                    if isNow { p = (p - h) / (1 - h) }
                    goal.y = m.floor + 0.01
                }
                if p >= 1 { out.alpha = 0 }
            } else if let m = mount(act, a, all) {
                goal = CGPoint(x: min(max(goal.x, m.left), m.right), y: m.y); up = size * 0.1
            } else if let o = other {
                // Beside whom it goes to, on the side it comes from, and on the same ground, unless that hangs on a wall.
                let b = moved(o.a, o.pose), side: Double = box.midX <= b.midX ? -1 : 1
                goal = CGPoint(x: b.midX + side * ((b.width + box.width) * 0.5 + 0.004), y: act.verb == .fly && abs(b.maxY - box.maxY) >= 0.12 ? b.midY : o.a.isSomebody || abs(b.maxY - box.maxY) < 0.07 ? b.maxY : stood?.floor ?? box.maxY)
                (isBody, up) = (false, stood != nil && goal.y > at.y + 0.02 ? size * 0.1 : 0)
            }
            if act.verb != .enter, act.verb != .leave { goal.x += aside }
            let aside = (a.middle.midX - a.feet.x) * out.wide * (out.isFlipped ? -1 : 1), x = isBody ? goal.x : goal.x + aside, far = hypot(x - centre(a, out), goal.y - a.feet.y - out.by.y)
            if act.verb != .slide { turn(&out, a, towards: x, unless: 0.02) }
            glide(&out, a, to: goal, p, up: up, isBody: isBody)
            guard isNow, far > 0.004 || act.verb == .fly else { break }
            // A small even bob, still at both ends.
            let n = max(1, (act.lasts / 0.95).rounded()), phase = p * n * 2 * .pi, live = min(1, min(p, 1 - p) * 6), bob = (0.5 - 0.5 * cos(phase)) * live
            switch act.verb {
            case .hop: out.by.y -= bob * size * 0.06
            case .fly: out.by.y -= Calm.wave(p) * max(0.02, far * 0.08) + bob * size * 0.03
            case .swim: out.by.y += sin(phase) * live * size * 0.02
            case .slide: break
            default: out.by.y -= bob * size * (act.verb == .run ? 0.02 : 0.013)
            }
            guard turns, up == 0 else { break }
            if [.walk, .run, .hop, .enter, .leave].contains(act.verb), a.strides { for l in a.legs { out.limbs[l] = sin(phase) * live * Calm.leg * (l.number % 2 == 0 ? 1 : -1) * (a.legs.count == 4 && l.number > 2 ? -1 : 1) } }
            if act.verb == .fly { for l in a.limbs.keys where l.kind == .wing && a.sound.contains(l) { out.limbs[l] = sin(time * 6) * Calm.wing * live * (l.number % 2 == 0 ? 1 : -1) } }
        case .jump:
            if let m = mount(act, a, all) {
                let x = act.to.map { Double($0.x) } ?? free(m, act.who, max(wide, box.width * 0.9), all)
                glide(&out, a, to: CGPoint(x: m.left + wide / 2 < m.right - wide / 2 ? min(max(x + aside, m.left + wide / 2), m.right - wide / 2) : (m.left + m.right) / 2, y: m.y), p, up: size * 0.12, isBody: true)
            } else if let to = act.to {
                turn(&out, a, towards: to.x, unless: 0.03)
                glide(&out, a, to: CGPoint(x: to.x + aside, y: to.y), p, up: size * 0.16, isBody: true)
            } else if isNow {
                let n = max(1, (act.lasts / 1.4).rounded()), s = Calm.wave((p * n).truncatingRemainder(dividingBy: 1))
                out.by.y -= s * size * 0.13; out.air = max(out.air, s * 0.6)
            }
        case .hug, .kiss: if let o = other { near(&out, a, o.a, o.pose, p, leads: true) }
        case .wave:
            guard isNow else { break }
            let k = Self.hold(p, 0.25, 0.75), busy = busy(id, held)
            // An arm that hangs down is lifted a little to its own side, away from the body and from who stands there; one that is up already only sways.
            let ways = !turns ? [] : a.arms.filter { a.sound.contains($0) && !busy.contains($0) }.map { arm -> (arm: Limb, side: Double, by: Double, cost: Double) in
                let t = a.tip(arm), off = arm.pivot.x - a.middle.midX, side: Double = a.ahead != 0 && abs(off) < a.middle.width * 0.2 ? a.ahead : off < 0 ? -1 : 1
                let low = atan2(t.y - arm.pivot.y, side * (t.x - arm.pivot.x)), by = min(Calm.arm, max(0, low + 0.35)), hand = out.place(Bend(turn: -side * by).on(t, arm.pivot), feet: a.feet)
                let isIn = actors.contains { w, o in w != id && o.isSomebody && (all[w]?.alpha ?? 0) > 0.05 && moved(o, all[w]!).offsetBy(dx: all[w]!.rest.by.x, dy: all[w]!.rest.by.y).contains(hand) }
                return (arm, side, by, low - by + (isIn ? 1 : 0))
            }
            // A hand that would only cross the belly stays where it is.
            guard let w = ways.min(by: { $0.cost < $1.cost }), w.cost < 2.2 else { out.turn += sin(time * 3.4) * 0.03 * k; break }
            out.limbs[w.arm] = -w.side * (w.by + sin(time * 5) * 0.1) * k
        case .nod, .shake:
            guard isNow else { break }
            let k = Self.hold(p, 0.2, 0.8) * sin(time * (act.verb == .nod ? 5 : 7))
            if let head { out.limbs[head] = k * Calm.head * (act.verb == .nod ? 0.8 : 0.6) } else { out.turn += k * 0.018 }
        case .dance:
            guard isNow else { break }
            let k = Self.hold(p, 0.15, 0.85)
            out.turn += sin(time * 3.4) * 0.045 * k; out.by.x += sin(time * 1.7) * size * 0.04 * k; out.by.y -= (0.5 - 0.5 * cos(time * 3.4)) * size * 0.02 * k
        case .turn: if p >= 0.5 { turn(&out, a, !was.isFlipped) }
        case .spin:
            // Round and back, seen from both sides.
            guard isNow else { break }
            let n = 2 * max(1, (act.lasts / 1.6).rounded())
            if Int(p * n) % 2 == 1 { turn(&out, a, !was.isFlipped) }
            out.by.y -= Calm.wave(p) * size * 0.03
        case .fall:
            let deep = max(0, (act.to?.y ?? box.maxY) - box.maxY)
            out.by.y += deep * Self.ease(p)
            if isNow { out.turn += Calm.wave(p) * 0.07 * (out.isFlipped ? -1 : 1) }
        case .sit: return sit(act, id, a, out, thing, p, time, at, inside, slot, &all, &held)
        case .stand:
            out.rest = .mix(was.rest, Rest(), Self.ease(p))
            if isNow, was.rest.castsNone { out.rest.by.y -= Calm.wave(p) * 0.012; out.air = 1 - Self.ease(p) }
        case .take:
            guard let t = thing, held[t.id]?.by != id else { break }
            let isBig = Self.isBig(t.a, for: a)
            // Nobody carries a chair sitting, least of all the one they sit on.
            if isBig, isSeated {
                let up = min(0.8, act.lasts * 0.4)
                var stood = was, then = act
                stood.rest = .mix(was.rest, Rest(), !isNow ? 1 : Self.ease(time / up))
                then.lasts = act.lasts - up
                return isNow && time < up ? stood : calm(then, id, a, stood, other, !isNow ? 1 : (time - up) / then.lasts, time - up, slot: slot, aside: 0, &all, &held)
            }
            held[t.id] = nil
            let b = moved(t.a, t.pose), c = t.pose.place(CGPoint(x: t.a.box.midX, y: t.a.box.midY), feet: t.a.feet), side: Double = at.x <= c.x ? 1 : -1, gap = abs(c.x - at.x) - b.width / 2 - wide / 2
            var goal = at
            if !isSeated, gap > (isBig ? 0.08 : 0.14) { goal = CGPoint(x: inside(c.x - side * (b.width / 2 + half + 0.02)), y: at.y) }
            let g = way(act, at, goal, size)
            face(c.x)
            if g > 0 { glide(&out, a, to: goal, isNow ? p / g : 1) }
            if isNow, p < g { return out }
            var h = Grasp(by: id, arms: [], isBig: isBig, grip: CGPoint(x: 0.5, y: isBig ? 1 : 0.5), isTurned: t.pose.isFlipped != out.isFlipped)
            // It stays on the side it was on, seen in its own drawing.
            h.side = (c.x < centre(a, out) ? -1 : 1) * (out.isFlipped ? -1 : 1)
            // The nearer hand, but not one that is behind the body: it would hang in the air there.
            if !isBig, let l = a.arms.filter({ !busy(id, held).contains($0) }).min(by: { x, y in func far(_ l: Limb) -> Double { let q = out.place(a.tip(l), feet: a.feet); return hypot(q.x - c.x, q.y - c.y) + (a.hidden.contains(l) ? 1 : 0) }; return far(x) < far(y) }) {
                h.arms = [l.number]
                // A long thing is held at its thin end and points away from the body.
                if let s = t.a.rod {
                    let hand = t.pose.back(out.place(a.tip(l), feet: a.feet), feet: t.a.feet), isFirst = s.thin.map { $0 == 0 } ?? (hypot(s.a.x - hand.x, s.a.y - hand.y) < hypot(s.b.x - hand.x, s.b.y - hand.y)), n = isFirst ? s.a : s.b, f = isFirst ? s.b : s.a, r = t.a.box
                    h.grip = CGPoint(x: (n.x + (f.x - n.x) * 0.15 - r.minX) / max(0.001, r.width), y: (n.y + (f.y - n.y) * 0.15 - r.minY) / max(0.001, r.height))
                    let out2 = a.ahead != 0 ? a.ahead : a.tip(l).x < a.middle.midX ? -1.0 : 1
                    if abs(f.x - n.x) > r.height * 0.3 { h.isTurned = (f.x > n.x) != (out2 > 0) }
                }
            }
            let to = carried(t.id, h, by: out, was: t.pose), e = isNow ? Self.ease((p - g) / (1 - g)) : 1
            if isNow { all[t.id] = drifting(t.pose, to, e, t.a) } else { held[t.id] = h; all[t.id] = to }
        case .put:
            guard let w = thing?.id ?? held.filter({ $0.value.by == id }).keys.min(), let h = held[w], h.by == id, let t = actors[w] else { break }
            let now = all[w] ?? Pose(), to = place(w, t, h, a, act, at, now, all, held), b = moved(t, now), side: Double = at.x <= to.x ? 1 : -1
            var goal = at
            if !isSeated, abs(to.x - at.x) - b.width / 2 - wide / 2 > (h.isBig ? 0.1 : 0.16) { goal = CGPoint(x: inside(to.x - side * (b.width / 2 + half + 0.02)), y: at.y) }
            let g = way(act, at, goal, size)
            if goal != at { face(to.x) }
            if g > 0 { glide(&out, a, to: goal, isNow ? p / g : 1) }
            if isNow, p < g { return out }
            if goal == at, !h.isBig { face(to.x) }
            let from = carried(w, h, by: out, was: now)
            var end = now
            (end.about, end.turn, end.rest, end.isFlipped, end.by) = (nil, 0, Rest(), from.isFlipped, CGPoint(x: to.x - t.feet.x, y: to.y - t.feet.y))
            // A chair stands with its back away from the table, whichever way it was carried there.
            if h.isBig, let back = t.seat?.back, let x = desk(near: to.x, t.box.width, but: w, all, held) { end.isFlipped = (back == .left) != (x > to.x) }
            held[w] = nil
            all[w] = drifting(from, end, isNow ? Self.ease((p - g) / (1 - g)) : 1, t)
        case .eat:
            let n = max(1, (act.lasts / 1.6).rounded()), isWhole = act.lasts >= 3
            if let t = thing, held[t.id] == nil, !was.rest.isFixed, a.ahead != 0 {
                // With its back to the plate it turns round first.
                let x = t.pose.place(t.a.feet, feet: t.a.feet).x - at.x
                if x * a.ahead * (out.isFlipped ? -1 : 1) < -a.box.width * 0.2 { turn(&out, a, !out.isFlipped) }
            }
            let inHand = thing.map { held[$0.id]?.by == id } ?? false, drinks = thing?.a.isVessel == true
            guard isNow else {
                guard let f = thing, !drinks else { break }
                all[f.id]!.alpha = isWhole ? 0 : f.pose.alpha
                if !isWhole { all[f.id]!.wide *= 0.6; all[f.id]!.high *= 0.6 }
                // Eaten out of the hand: nothing is left in it.
                if inHand, isWhole { held[f.id] = nil }
                break
            }
            let x = p * n, i = min(n - 1, x.rounded(.down)), c = x - i, up = Calm.wave(c / 0.8), k = Self.hold(p, 0.2 / n, 1 - 0.25 / n)
            // The hand goes up a little with what it eats with, and comes down again.
            if turns, let n = held.values.first(where: { $0.by == id && !$0.isBig })?.arms.first, let l = a.arms.first(where: { $0.number == n && a.sound.contains($0) }) { out.limbs[l] = (a.tip(l).x < l.pivot.x ? 1 : -1) * 0.16 * up * k }
            if let f = thing, drinks, !inHand { all[f.id]!.by.y -= up * k * min(0.022, a.box.height * 0.09) }
            if let f = thing, !drinks {
                let bites = (i + Self.ease((c - 0.45) / 0.15)) / n, s = max(0.02, isWhole ? 1 - bites : 1 - bites * 0.4)
                all[f.id]!.wide *= s; all[f.id]!.high *= s
                if isWhole { all[f.id]!.alpha = f.pose.alpha * min(1, s * 12) }
            }
            if let head { out.limbs[head] = (a.ahead != 0 ? a.ahead : 0.5) * Calm.head * 0.6 * up * k }
            // Open for the bite, then it chews until the next one comes.
            let after = c >= 0.6 ? c - 0.6 : i > 0 ? c + 0.4 : 9, bite = c < 0.6 ? Self.ease((c - 0.35) / 0.15) : 1 - Self.ease((c - 0.6) / 0.08)
            out.chew = max(bite * 0.8, drinks || after > 0.75 ? 0 : (0.5 - 0.5 * cos(after * act.lasts / n * 2 * .pi * 2.2)) * 0.45) * (p > 0.98 ? (1 - p) * 50 : 1)
        case .reach:
            let to = thing.map { $0.pose.place(CGPoint(x: $0.a.box.midX, y: $0.a.box.midY), feet: $0.a.feet) } ?? act.to
            if let to { face(to.x) }
            guard isNow else { break }
            // All of it leans over, a little nearer; a thing in its hand comes along.
            let c = centre(a, out), side: Double = to.map { $0.x >= c ? 1 : -1 } ?? (a.ahead == 0 ? 1 : a.ahead) * (out.isFlipped ? -1 : 1), k = Self.hold(p, 0.4, 0.62)
            out.turn += side * Calm.lean * k; out.by.x += side * 0.012 * k
        case .look:
            let to = thing.map { $0.pose.place(CGPoint(x: $0.a.box.midX, y: $0.a.box.midY), feet: $0.a.feet) } ?? act.to
            var r = was.rest
            (r.look, r.lean, r.gaze) = (0, 0, .zero)
            if let to {
                face(to.x)
                let eye = a.head.flatMap { a.limbs[$0] } ?? CGPoint(x: a.box.midX, y: a.box.minY + a.box.height * 0.3), v = { let q = out.back(to, feet: a.feet); return CGPoint(x: q.x - eye.x, y: q.y - eye.y) }(), far = max(0.001, hypot(v.x, v.y))
                if head != nil { r.look = a.ahead != 0 ? (a.ahead * v.x < 0 ? 0 : a.ahead * min(1, max(-1, atan2(v.y, max(0.02, a.ahead * v.x)))) * Calm.head) : v.x / far * Calm.head } else if turns { r.lean = (to.x >= at.x ? 1 : -1) * 0.02 }
            }
            out.rest = .mix(was.rest, r, act.lasts <= 0 || !isNow ? 1 : Self.ease(time / min(1, act.lasts)))
        case .grow, .shrink:
            let k = 1 + ((act.verb == .grow ? 1.5 : 0.6) - 1) * Self.ease(p)
            out.wide *= k; out.high *= k
        case .appear: out.alpha = Self.ease(p)
        case .vanish: out.alpha = was.alpha * (1 - Self.ease(p))
        case .rise: out.alpha = 1; out.by.y += max(0.06, a.room.maxY + a.box.height * 0.1 - a.box.minY) * (1 - Self.ease(p))
        case .set:
            out.by.y += max(0.06, (act.to?.y ?? a.room.maxY + box.height * 0.1) - box.minY) * Self.ease(p)
            if p >= 1 { out.alpha = 0 }
        case .darken: out.dark = was.dark + (0.62 - was.dark) * Self.ease(p)
        case .brighten: out.dark = was.dark * (1 - Self.ease(p))
        }
        return out
    }
    /// Which part of the time it is still on its way to a thing.
    private func way(_ act: Deed, _ from: CGPoint, _ to: CGPoint, _ size: Double) -> Double { let far = hypot(to.x - from.x, to.y - from.y); return far < 0.012 || act.lasts <= 0 ? 0 : min(0.65, max(0.35, far / 0.3 / act.lasts)) }
    /// A thing on its way by itself: it floats, and looks the other way from the middle on.
    private func drifting(_ a: Pose, _ b: Pose, _ k: Double, _ t: Actor) -> Pose {
        if k <= 0 { return a }; if k >= 1 { return b }
        var out = Self.between(a, b, k), side = k < 0.5 ? a : b
        side.turn = 0; side.rest = Rest()
        // The middle of its box goes straight, whichever side is seen.
        let x = { (p: Pose) in p.place(CGPoint(x: t.box.midX, y: t.box.maxY), feet: t.feet).x }, to = x(a) + (x(b) - x(a)) * k
        out.isFlipped = side.isFlipped
        out.by.x += to - x(out)
        return out
    }
    /// It floats over to the seat and comes down until the body rests on it. The legs hang in front of it, as they were drawn.
    private func sit(_ act: Deed, _ id: Int, _ a: Actor, _ was: Pose, _ thing: (id: Int, a: Actor, pose: Pose)?, _ p: Double, _ time: Double, _ at: CGPoint, _ inside: (Double) -> Double, _ slot: (Int, Int), _ all: inout [Int: Pose], _ held: inout [Int: Grasp]) -> Pose {
        // Still in its own hands: it is put down first.
        if let t = thing, held[t.id]?.by == id {
            let q = act.lasts * 0.45, isNow = p < 1
            var first = act, then = act
            (first.verb, first.lasts, first.to, then.lasts) = (.put, q, nil, act.lasts - q)
            let stood = calm(first, id, a, was, thing, isNow ? min(1, time / q) : 1, time, slot: slot, aside: 0, &all, &held)
            return isNow && time < q ? stood : sit(then, id, a, stood, (t.id, t.a, all[t.id]!), isNow ? (time - q) / then.lasts : 1, time - q, at, inside, slot, &all, &held)
        }
        var goal = CGPoint(x: act.to.map { Double($0.x) } ?? centre(a, was), y: thing == nil ? act.to.map { Double($0.y) } ?? at.y : at.y), top: Double?, back: Faces?
        if let t = thing {
            let s = t.a.seat ?? Seat(left: t.a.box.minX, right: t.a.box.maxX, y: t.a.box.minY + t.a.box.height * 0.5, back: nil), l = t.pose.place(CGPoint(x: s.left, y: s.y), feet: t.a.feet), r = t.pose.place(CGPoint(x: s.right, y: s.y), feet: t.a.feet)
            goal = CGPoint(x: act.to?.x ?? l.x + (r.x - l.x) * (Double(t.pose.isFlipped ? slot.1 - 1 - slot.0 : slot.0) + 0.5) / Double(max(1, slot.1)), y: t.pose.place(t.a.feet, feet: t.a.feet).y)
            (top, back) = (l.y, t.pose.isFlipped ? s.back?.other : s.back)
            if act.to == nil {
                // Who sat there before, and who came first and had a place of their own.
                let came = acts.filter { d in d.verb == .sit && d.with == t.id && d.to != nil && d.at <= act.at && !d.who.contains(id) && !acts.contains { $0.at > d.at && $0.at <= act.at && ($0.verb.rises || $0.verb == .stand) && !Set($0.who).isDisjoint(with: d.who) } }.compactMap { d in lead(d.who).map { (x: Double(d.to!.x), wide: Double(actors[$0]!.box.width)) } }
                let there = sitters(on: t.a, t.pose, before: act) + came
                if !there.isEmpty { goal.x = free(slot.0, l.x, r.x, a.box.width * was.wide, there, wish: 0.5) }
            }
        }
        goal.x = inside(goal.x)
        var out = was, end = was
        let from = centre(a, was), far = abs(goal.x - from)
        // On its way it looks where it goes; on the chair its back is at the back of the chair.
        if !was.rest.isFixed { turn(&out, a, towards: goal.x, unless: 0.06) }
        end.isFlipped = back != nil && a.faces != .front ? back!.other != a.faces : out.isFlipped
        if far < 0.12 || p > 0.6 { turn(&out, a, end.isFlipped) }
        end.by.y = goal.y - a.feet.y
        end.rest = resting(a, high: was.high, top: top, ground: goal.y)
        end.rest.isFixed = back != nil && a.faces != .front
        shift(&end, a, to: goal.x)
        guard p < 1 else { return end }
        let x = Self.ease(p / 0.8), y = Self.ease(far > 0.03 ? (p - 0.1) / 0.9 : p), start = was.by.y + was.rest.by.y, stop = end.by.y + end.rest.by.y
        out.rest = .mix(was.rest, end.rest, y)
        out.rest.by.y = was.rest.by.y + (end.rest.by.y - was.rest.by.y) * y
        out.by.y = was.by.y + (end.by.y - was.by.y) * y - (top == nil || abs(stop - start) + far < 0.005 ? 0 : Calm.wave(p) * (0.012 + abs(stop - start) * 0.2))
        shift(&out, a, to: from + (goal.x - from) * x)
        if top != nil, end.rest.castsNone { out.air = max(out.air, was.rest.castsNone ? 1 : Self.ease(p * 1.6)) }
        return out
    }
    /// How somebody is on a seat, or on the ground: nothing is bent. Legs that are too long for it stay on the floor, and as much of them as can goes behind the body.
    private func resting(_ a: Actor, high: Double, top: Double?, ground: Double) -> Rest {
        var out = Rest(isSeated: true)
        let long = a.legs.isEmpty ? 0 : (a.feet.y - min(a.feet.y, a.middle.maxY)) * high
        func tuck(_ k: Double) { if k > 0 { for l in a.legs { out.limbs[l] = Bend(by: CGPoint(x: 0, y: -k / high)) } } }
        guard let top else { let k = a.tuck * high; out.isLow = true; out.by.y = k; tuck(k); return out }
        out.by.y = top + a.box.height * high * 0.012 - (ground - long)
        let over = out.by.y - Calm.nearer
        guard over > 0 else { return out }
        let k = min(a.tuck * high, over)
        // Much too long: it stands before the seat.
        if over - k > 0.03 { out.by.y = 0.01; out.isLow = true } else { tuck(k); out.by.y -= over - k }
        return out
    }
    /// Where a thing is put down: where it was said, or else a big one on the ground, and a small one where it was, on the table below the hand, or on the ground.
    private func place(_ w: Int, _ t: Actor, _ h: Grasp, _ a: Actor, _ act: Deed, _ at: CGPoint, _ now: Pose, _ all: [Int: Pose], _ held: [Int: Grasp]) -> CGPoint {
        let here = now.place(t.feet, feet: t.feet), half = min(t.box.width * now.wide / 2, a.room.width / 2)
        let table: Double? = actors.filter { $0.key != w && !$0.value.isSomebody && $0.value.box.width > t.box.width * 1.3 && $0.value.box.width < a.room.width * 0.7 && held[$0.key] == nil }.compactMap { id, o -> Double? in let b = moved(o, all[id] ?? Pose()); return b.minX < here.x && b.maxX > here.x && b.minY > here.y - a.box.height * 0.2 && b.minY < at.y - 0.02 ? b.minY : nil }.min()
        let isNear = a.held == nil && t.held == nil && hypot(t.feet.x - at.x, t.feet.y - at.y) < a.box.height * 1.4 && abs(t.feet.y - at.y) > 0.01
        var to = act.to ?? (h.isBig ? CGPoint(x: here.x, y: at.y) : isNear ? t.feet : CGPoint(x: here.x, y: table ?? at.y))
        to.x = min(max(to.x, a.room.minX + half), a.room.maxX - half)
        return to
    }
    /// What is held floats beside the one who has it: a small thing at the hand, a chair just above the floor.
    func beside(_ t: Actor, _ h: Grasp, _ a: Actor, _ m: Pose, _ was: Pose) -> Pose {
        var p = was
        (p.about, p.turn, p.rest, p.by, p.isFlipped, p.limbs) = (nil, 0, Rest(), .zero, h.isTurned != m.isFlipped, [:])
        let b = a.middle, side = h.isBig ? h.side ?? (a.ahead != 0 ? a.ahead : 1) : a.ahead != 0 ? a.ahead : h.side ?? 1
        var goal: CGPoint
        if h.isBig {
            // The face may stand out farther than the belly.
            let front = max(b.width / 2, a.skull.map { side > 0 ? $0.maxX - b.midX : b.midX - $0.minX } ?? 0)
            goal = m.place(CGPoint(x: b.midX + side * front, y: a.feet.y), feet: a.feet)
            goal.x += side * (m.isFlipped ? -1 : 1) * t.box.width * was.wide * 0.52; goal.y -= 0.018
        } else if let arm = a.arms.first(where: { h.arms.contains($0.number) }) { goal = m.place(m.bend(arm).on(a.tip(arm), arm.pivot), feet: a.feet) } else {
            goal = m.place(a.legs.count > 3 ? a.lips : CGPoint(x: b.midX + side * (b.width / 2 + t.box.width * 0.4), y: b.minY + b.height * 0.6), feet: a.feet)
        }
        let now = p.place(CGPoint(x: t.box.minX + h.grip.x * t.box.width, y: t.box.minY + h.grip.y * t.box.height), feet: t.feet)
        p.by = CGPoint(x: goal.x - now.x, y: goal.y - now.y)
        return p
    }
    /// People who pass each other: who walks nearer to us goes before the others, and who walks farther away behind them. Not when that would bring them before a table that is nearer still, or behind one that is farther away.
    func passing() -> [Int: [Lift]] {
        let people = actors.filter(\.value.isSomebody)
        guard people.count > 1 else { return [:] }
        var out: [Int: [Lift]] = [:]
        for (n, d) in acts.enumerated() where [.walk, .run, .hop, .enter, .leave, .jump].contains(d.verb) {
            guard let w = lead(d.who), let a = people[w], mount(d, a, [:]) == nil else { continue }
            let from = state(at: d.at + 0.001), to = state(at: d.verb == .leave ? d.ends - 0.001 : d.ends)
            guard let f = from.poses[w], let g = to.poses[w], f.alpha > 0.05 || d.verb.brings else { continue }
            let way = moved(a, f).union(moved(a, g)), low = a.feet.y + g.by.y, what = d.who + to.held.filter { d.who.contains($0.value.by) }.keys.sorted()
            for (id, o) in people.sorted(by: { $0.key < $1.key }) where !d.who.contains(id) {
                guard let p = to.poses[id], p.alpha > 0.05, moved(o, p).intersects(way), abs(low - o.feet.y - p.by.y) > 0.015 else { continue }
                // Who comes from before them and ends behind them has no one place.
                guard let q = from.poses[id], (a.feet.y + f.by.y - o.feet.y - q.by.y) * (low - o.feet.y - p.by.y) > -0.0001 else { continue }
                let isBefore = low > o.feet.y + p.by.y
                if actors.contains(where: { w, t in t.isFurniture && t.rank > min(a.rank, o.rank) && t.rank < max(a.rank, o.rank) && t.box.intersects(way) && { let floor = t.feet.y + (to.poses[w]?.by.y ?? 0); return isBefore ? floor > low - 0.005 : floor < low + 0.005 }() }) { continue }
                // With all that they wear.
                out[n, default: []].append(Lift(what: what, isBefore: isBefore, of: Set(acts.filter { $0.who.contains(id) }.flatMap(\.who).filter { actors[$0]?.isSomebody == false } + [id]).subtracting(what).sorted()))
            }
        }
        return out
    }
    /// Who stands right behind the one who carries a chair, with no furniture in between: the chair goes behind them as well, and covers nobody's face.
    func around(_ who: [Int], but chair: Int) -> [Int] {
        guard let r = who.compactMap({ actors[$0]?.rank }).max() else { return who }
        let moves = Set(acts.filter { $0.verb == .take || $0.verb == .sit }.compactMap(\.with)), low = actors.filter { $0.key != chair && $0.value.isFurniture && !moves.contains($0.key) && $0.value.rank < r }.map(\.value.rank).max() ?? -1
        return who + actors.filter { !who.contains($0.key) && $0.value.isSomebody && $0.value.rank > low && $0.value.rank < r }.keys.sorted()
    }
    /// A hug and a kiss: close to each other, and both lean over a little.
    func near(_ out: inout Pose, _ a: Actor, _ other: Actor, _ q: Pose, _ p: Double, leads: Bool) {
        let box = moved(a, out).offsetBy(dx: out.rest.by.x, dy: 0), b = moved(other, q).offsetBy(dx: q.rest.by.x, dy: 0), side: Double = box.midX <= b.midX ? 1 : -1
        if leads, !out.rest.isSeated {
            if a.faces != .front { turn(&out, a, (side > 0) != (a.faces == .right)) }
            let now = moved(a, out), gap = side > 0 ? b.minX - now.maxX : now.minX - b.maxX
            // Never away from each other: who stands closer already stays there.
            out.by.x += side * max(0, gap + min(box.width, b.width) * 0.07) * Self.ease(p / 0.35)
        }
        if p < 1 { out.turn += side * 0.035 * Self.hold(p, 0.35, 0.8) }
    }
}

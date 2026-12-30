import CoreGraphics
import Foundation

/// A part of a character that turns by itself: every stroke of it knows which part it is and where that is fixed to the body, so it goes along when the character
/// is moved, made larger or carried to another page.
nonisolated struct Limb: Codable, Equatable, Hashable {
    enum Kind: String, Codable, CaseIterable { case arm, leg, head, tail, wing, cloth, hair }
    var kind: Kind
    /// Two arms are two limbs.
    var number: Int
    var pivot: CGPoint
}

/// The eyes or the mouth of a character: they stay where the head is, and besides close and open.
nonisolated struct Face: Codable, Equatable, Hashable { enum Kind: String, Codable, CaseIterable { case eyes, mouth }; var kind: Kind, pivot: CGPoint }

/// How somebody sounds, against the voice that tells the story: in hundredths of a semitone.
nonisolated enum Timbre: String, Codable, CaseIterable {
    case deep, low, normal, high, tiny
    var cents: Double { switch self { case .deep: -520; case .low: -260; case .normal: 90; case .high: 380; case .tiny: 680 } }
}

/// How a thing moves by itself, again and again, as long as its page is looked at.
nonisolated enum Alive: String, Codable, CaseIterable {
    case still, sway, flutter, flow, drift, gust, bounce, float, fall, twinkle, glow, flicker, spin, breathe
}
nonisolated enum Faces: String, Codable, CaseIterable { case left, right, front; var other: Faces { self == .left ? .right : self == .right ? .left : .front } }

/// One thing that happens on a page: the fox walks to the bear.
nonisolated struct Deed: Codable, Equatable {
    enum Verb: String, Codable, CaseIterable {
        case walk, run, hop, fly, swim, slide, enter, leave, jump, hug, kiss, wave, nod, shake, dance, turn, spin, fall, grow, shrink, appear, vanish, rise, set, darken, brighten, sit, stand, take, put, eat, reach, look
        /// What does this is not there before.
        var brings: Bool { [.appear, .rise, .enter].contains(self) }
        /// What does this is gone afterwards.
        var takes: Bool { [.vanish, .set, .leave].contains(self) }
        /// Nobody does this sitting: who sits gets up first.
        var rises: Bool { [.walk, .run, .hop, .jump, .dance, .enter, .leave].contains(self) }
        var travels: Bool { [.walk, .run, .hop, .fly, .swim, .slide, .enter, .leave].contains(self) }
    }
    var verb: Verb
    /// The things that do it, by the first step of each.
    var who: [Int]
    /// When it begins, and how long it takes, in seconds.
    var at: Double, lasts: Double
    /// Where the feet come to stand; or whom it is done with.
    var to: CGPoint?, with: Int?
    /// The scene of a storyboard it happens in.
    var tile: Int?
    var ends: Double { at + lasts }
}
/// What happens on a page after something was asked for, to be seen again.
nonisolated struct Film: Codable, Equatable {
    var id = UUID()
    var acts: [Deed]
    /// The page as it was before.
    var start: [Step], order: [LayerID]?, hidden: Set<LayerID>?
    var lasts: Double { acts.map(\.ends).max() ?? 0 }
    static let longest = 40.0, most = 80
    /// Of a storyboard, whose scenes play one after the other: from where on it is new.
    var fresh: Double?
    /// Which way it was played, and the page left by it. Films from before there were two are shown calm too.
    var isCalm: Bool?
    var calm: Bool { isCalm ?? true }
}

/// Where a thing is at one moment, against where it was drawn. Rightwards, downwards and clockwise count up; it turns and grows around the middle of its feet.
nonisolated struct Pose: Equatable {
    var by = CGPoint.zero, turn = 0.0, wide = 1.0, high = 1.0, alpha = 1.0, dark = 0.0, isFlipped = false
    /// How far each limb is turned.
    var limbs: [Limb: Double] = [:]
    /// How it stays between two movements: seated, with something in its hand. And how far its mouth is open while it eats.
    var rest = Rest(), chew: Double?
    /// How far it is off the ground, where it casts no shadow: from 0 to 1.
    var air = 0.0
    /// Which way the spoon in its hand points while it eats.
    var rod: Double?
    /// The arm whose hand is at the mouth: it lies over the head, however it was drawn, or the spoon would be there by itself.
    var over: Limb?
    /// The point it turns and grows around, when it is not the middle of its own feet: a boy, his cape and his balloon are one body.
    var about: CGPoint?
    /// Where a point of it is now.
    func place(_ p: CGPoint, feet: CGPoint) -> CGPoint {
        let o = about ?? feet, x = (p.x - o.x) * wide * (isFlipped ? -1 : 1), y = (p.y - o.y) * high * rest.high, a = tilt
        return CGPoint(x: o.x + x * cos(a) - y * sin(a) + by.x + rest.by.x, y: o.y + x * sin(a) + y * cos(a) + by.y + rest.by.y)
    }
    /// How far all of it is turned.
    var tilt: Double { turn + rest.turn + rest.lean }
    /// Which point of the drawing is at this place now.
    func back(_ p: CGPoint, feet: CGPoint) -> CGPoint {
        let o = about ?? feet, u = p.x - o.x - by.x - rest.by.x, v = p.y - o.y - by.y - rest.by.y, a = -tilt
        return CGPoint(x: o.x + (u * cos(a) - v * sin(a)) / max(0.02, wide) * (isFlipped ? -1 : 1), y: o.y + (u * sin(a) + v * cos(a)) / max(0.02, high * rest.high))
    }
    /// The same, turning around its own feet.
    func rebased(_ feet: CGPoint) -> Pose {
        guard let o = about, o != feet else { return self }
        var plain = self, out = self
        plain.rest = Rest()
        let a = plain.place(feet, feet: feet), b = place(feet, feet: feet)
        (out.about, out.by, out.rest.by) = (nil, CGPoint(x: a.x - feet.x, y: a.y - feet.y), CGPoint(x: b.x - a.x, y: b.y - a.y))
        return out
    }
    /// How a limb is held in all.
    func bend(_ l: Limb) -> Bend { var out = rest.limbs[l] ?? Bend(); out.turn += (limbs[l] ?? 0) + (l.kind == .head ? rest.look : 0); return out }
    var head: Limb? { Set(limbs.keys).union(rest.limbs.keys).first { $0.kind == .head } }
    /// What sits on a part that turns goes along with it, such as a hat on the head.
    func riding(_ b: Bend, _ pivot: CGPoint, feet: CGPoint) -> Pose {
        guard b != Bend() else { return self }
        var out = self
        out.turn += isFlipped ? -b.turn : b.turn
        let to = place(b.on(pivot, pivot), feet: feet), now = out.place(pivot, feet: feet)
        out.by.x += to.x - now.x; out.by.y += to.y - now.y
        return out
    }
}

/// Works out all poses of a film. Nothing is drawn here, so that it can be tested.
nonisolated struct Choreography {
    struct Actor {
        var box: CGRect, faces: Faces, limbs: [Limb: CGPoint] = [:]
        /// Where it can be seen: the page, or its tile of a storyboard. Over its edges it comes and goes.
        var room = CGRect(x: 0, y: 0, width: 1, height: Pad.height)
        var name = ""
        /// Its body without limbs and head, the hands and feet, and where a limb really begins when that is far from where it is fixed.
        var trunk: CGRect?, tips: [Limb: CGPoint] = [:], roots: [Limb: CGPoint] = [:]
        var skull: CGRect?, mouth: CGPoint?, seat: Seat?, rod: Rod?, isVessel = false, isFurniture = false
        /// How the film finds it: seated, in somebody's hand.
        var rest = Rest(), about: CGPoint?, held: Grasp?
        /// Its place from the back, the limbs that are fixed so well that they can turn, and how far the body can go down in front of its legs.
        var rank = 0, sound: Set<Limb> = [], tuck = 0.0
        /// Arms whose hand is behind the body.
        var hidden: Set<Limb> = []
        var feet: CGPoint { CGPoint(x: box.midX, y: box.maxY) }
    }
    let actors: [Int: Actor], acts: [Deed]
    /// Whether the art can turn a part.
    let turns: Bool
    /// Everybody glides as they were drawn, instead of swinging arms and legs.
    let isCalm: Bool
    /// Who goes before and behind whom on the way, by the number of the act.
    private(set) var passes: [Int: [Lift]] = [:]
    init(actors: [Int: Actor], acts: [Deed], turns: Bool = true, calm: Bool = true) { (self.turns, self.isCalm, self.actors, self.acts) = (turns, calm, calm ? actors.mapValues { var a = $0; a.rest = a.calmed; return a } : actors, acts.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)); if calm { passes = passing() } }

    static func ease(_ p: Double) -> Double { let p = min(1, max(0, p)); return p * p * (3 - 2 * p) }
    /// Up at the beginning, down at the end, and all the way there in between.
    static func hold(_ p: Double, _ up: Double = 0.3, _ down: Double = 0.82) -> Double { p < up ? ease(p / up) : p > down ? 1 - ease((p - down) / (1 - down)) : 1 }
    /// The shortest way from one direction to the other.
    static func way(_ a: Double, _ b: Double) -> Double { atan2(sin(b - a), cos(b - a)) }

    /// In a hug the smaller one stands before the larger one, and the arms of the larger one lie over it.
    static func pairs(_ acts: [Deed], _ actors: [Int: Actor]) -> [(small: [Int], large: [Int], at: Double)] {
        acts.compactMap { d in
            guard d.verb == .hug, let w = d.with, let b = actors[w] else { return nil }
            let who = d.who.filter { actors[$0] != nil && $0 != w }, size = { (a: Actor) in a.box.width * a.box.height }
            guard let most = who.map({ size(actors[$0]!) }).max() else { return nil }
            return most <= size(b) ? (who, [w], d.at) : ([w], who, d.at)
        }
    }
    /// Those of them that touch each other, one after the other: who wears and holds what.
    static func bodies(_ who: [Int], _ actors: [Int: Actor]) -> [[Int]] {
        var out: [[Int]] = []
        for id in who where actors[id] != nil {
            let box = actors[id]!.box.insetBy(dx: -0.012, dy: -0.012), near = out.indices.filter { out[$0].contains { actors[$0]!.box.intersects(box) } }
            let all = near.flatMap { out[$0] } + [id]
            for i in near.reversed() { out.remove(at: i) }
            out.append(all)
        }
        return out
    }
    func lead(_ body: [Int]) -> Int? { body.filter { actors[$0] != nil }.max { let a = actors[$0]!, b = actors[$1]!; return (a.isSomebody ? 1 : 0, a.limbs.count, a.box.width * a.box.height) < (b.isSomebody ? 1 : 0, b.limbs.count, b.box.width * b.box.height) } }
    /// All of a body as one actor.
    func one(_ body: [Int]) -> Actor? {
        let all = body.compactMap { actors[$0] }
        // Who it is about: the one with arms and legs, not the cape that flies far behind.
        guard var lead = lead(body).flatMap({ actors[$0] }) else { return nil }
        let own = lead.box
        for a in all where a.box != own {
            lead.limbs.merge(a.limbs) { x, _ in x }
            lead.tips.merge(a.tips) { x, _ in x }; lead.roots.merge(a.roots) { x, _ in x }
            lead.mouth = lead.mouth ?? a.mouth; lead.sound.formUnion(a.sound)
            if a.isSomebody { continue }
            // A hand that holds something does not let go of it.
            lead.limbs = lead.limbs.filter { limb, hand in limb.kind != .arm || !a.box.insetBy(dx: -0.012, dy: -0.012).contains(CGPoint(x: hand.x + (hand.x - limb.pivot.x) * 0.8, y: hand.y + (hand.y - limb.pivot.y) * 0.8)) }
        }
        return lead
    }
    /// `t` counts from the beginning of the film.
    func poses(at t: Double) -> [Int: Pose] { state(at: t).poses }
    /// Where everybody is, and who holds what.
    func state(at t: Double) -> (poses: [Int: Pose], held: [Int: Grasp]) {
        var out = actors.mapValues { a in var p = Pose(); (p.rest, p.about) = (a.rest, a.about); return p }, held = actors.compactMapValues(\.held)
        func carry() { for (id, h) in held { if let m = out[h.by], let a = actors[h.by] { out[id] = carried(id, h, by: m.rebased(a.feet), was: out[id]!) } } }
        for (id, _) in actors { if acts.first(where: { $0.who.contains(id) && ![.darken, .brighten].contains($0.verb) })?.verb.brings == true { out[id]!.alpha = 0 } }
        carry()
        for act in acts where t >= act.at {
            let p = act.lasts <= 0 ? 1 : min(1, (t - act.at) / act.lasts), isNow = p < 1, isDoing = Self.isSmooth(act.verb)
            // What is held goes where its bearer goes, whoever is named.
            let who = act.who.filter { (held[$0] == nil || act.verb.brings || act.verb.takes || [.darken, .brighten].contains(act.verb)) && !(isDoing && $0 == act.with) }
            let isApart = isDoing || who.contains { out[$0]?.rest != Rest() } || held.values.contains { who.contains($0.by) }, groups = Self.isEachAlone(act.verb) ? who.filter { actors[$0] != nil }.map { [$0] } : isApart || isCalm && !ride(who) ? persons(who) : Self.bodies(who, actors), crowd = groups.count > 1 && (act.verb.travels || isCalm && act.verb == .jump && (act.to != nil || act.with != nil)) ? self.crowd(act, groups, out) : []
            for (n, body) in groups.enumerated() {
                guard let first = lead(body), let a = one(body) else { continue }
                let was = out[first]!.rebased(a.feet)
                let with = act.with.flatMap { w in body.contains(w) ? nil : actors[w].map { (id: w, a: $0, pose: out[w]!.rebased($0.feet)) } }
                // Things that only turn or fall have no arms and legs that could come apart.
                var new = isCalm && (a.isSomebody || ![.spin, .fall].contains(act.verb)) ? calm(act, first, a, Self.settled(was, act, t), with, p, t - act.at, slot: act.verb == .sit ? slot(act, first) : (0, 1), aside: crowd.isEmpty ? 0 : crowd[n], &out, &held)
                    : isDoing ? doing(act, first, a, Self.settled(was, act, t), p, t - act.at, slot: act.verb == .sit ? slot(act, first) : (0, 1), &out, &held)
                    : pose(act, a, was, with.map { ($0.a, $0.pose) }, p, isNow, t - act.at, busy: busy(first, held), aside: crowd.isEmpty ? 0 : crowd[n])
                if body.count > 1 { new.about = a.feet }
                for id in body {
                    let was = out[id]!, own = actors[id]!
                    out[id] = new
                    // A hat of its own goes along with the head.
                    if id != first, let h = a.head, let c = a.limbs[h], !own.isSomebody, own.box.midY < h.pivot.y, hypot(own.box.midX - c.x, own.box.midY - c.y) < a.box.height * 0.3 { out[id] = new.riding(new.bend(h), h.pivot, feet: a.feet) }
                    if !act.verb.brings, !act.verb.takes { out[id]!.alpha = max(was.alpha, new.alpha == 1 ? was.alpha : 0) }; if act.verb != .darken, act.verb != .brighten { out[id]!.dark = was.dark }
                }
            }
            // Two are needed for it.
            if [.hug, .kiss].contains(act.verb), let w = act.with, let other = actors[w], let first = act.who.first, !act.who.contains(w), let a = one(Self.bodies(act.who, actors).first { $0.contains(first) } ?? [first]) {
                if isCalm { near(&out[w]!, other, a, out[first]!, p, leads: false) } else { embrace(&out[w]!, other, a, out[first]!, p, isNow, act.verb, leads: false) }
            }
            carry()
        }
        // It is gone, and comes back, with the one who holds it.
        for (id, h) in held { if let by = out[h.by] { out[id]!.alpha = min(out[id]!.alpha, by.alpha) } }
        return (out, held)
    }
    /// The light goes and things come and go where they are: the hills do not sink with the sun because it gets dark for all of them.
    static func isEachAlone(_ v: Deed.Verb) -> Bool { [.darken, .brighten, .appear, .vanish].contains(v) }
    /// Friends in a boat stay in it: something larger than each of them goes along.
    private func ride(_ who: [Int]) -> Bool {
        func size(_ id: Int) -> Double { let b = actors[id]!.box; return b.width * b.height }
        let all = who.filter { actors[$0] != nil }
        return all.contains { t in !actors[t]!.isSomebody && all.allSatisfy { !actors[$0]!.isSomebody || size($0) < size(t) } }
    }
    /// Who looked somewhere does not any more once something else begins.
    private static func settled(_ p: Pose, _ act: Deed, _ t: Double) -> Pose {
        guard act.verb != .look, ![.darken, .brighten].contains(act.verb), p.rest.look != 0 || p.rest.lean != 0 || p.rest.gaze != .zero else { return p }
        var out = p, r = p.rest
        (r.look, r.lean, r.gaze) = (0, 0, .zero)
        out.rest = .mix(p.rest, r, act.lasts <= 0 ? 1 : ease((t - act.at) / min(0.35, act.lasts)))
        return out
    }
    /// Which place on a sofa is whose, when several sit down on it and nobody said where.
    private func slot(_ act: Deed, _ id: Int) -> (Int, Int) {
        let all = acts.filter { $0.verb == .sit && $0.with == act.with && act.with != nil && $0.to == nil }.flatMap { persons($0.who).compactMap(lead) }.reduce(into: [Int]()) { if !$0.contains($1) { $0.append($1) } }.sorted { actors[$0]!.box.midX < actors[$1]!.box.midX }
        return (all.firstIndex(of: id) ?? 0, max(1, all.count))
    }
    /// Several who go to one place do not end in each other: they keep their distances, or stand in a row.
    private func crowd(_ act: Deed, _ groups: [[Int]], _ out: [Int: Pose]) -> [Double] {
        let boxes = groups.map { g in lead(g).flatMap { id in one(g).map { moved($0, out[id]!.rebased($0.feet)) } } ?? .zero }
        if let w = act.with, let o = actors[w], act.verb != .leave {
            let x = moved(o, out[w]!).midX
            return boxes.indices.map { i in let left = boxes[i].midX <= x; return boxes.indices.filter { k in k != i && (boxes[k].midX <= x) == left && (abs(boxes[k].midX - x), k) < (abs(boxes[i].midX - x), i) }.reduce(0) { $0 + boxes[$1].width * 0.9 } * (left ? -1 : 1) }
        }
        guard act.to != nil, act.verb != .leave, act.verb != .enter else { return boxes.map { _ in 0 } }
        let order = boxes.indices.sorted { boxes[$0].midX < boxes[$1].midX }, middle = boxes.map(\.midX).reduce(0, +) / Double(boxes.count)
        var at = boxes.map { $0.midX - middle }
        // No farther apart than they need to be.
        for (a, b) in zip(order, order.dropFirst()) { at[b] = at[a] + min(boxes[b].midX - boxes[a].midX, (boxes[a].width + boxes[b].width) * 0.6) }
        let mean = at.reduce(0, +) / Double(at.count)
        return at.map { $0 - mean }
    }
    func moved(_ a: Actor, _ p: Pose) -> CGRect { let w = a.box.width * p.wide, h = a.box.height * p.high; return CGRect(x: a.box.midX - w / 2 + p.by.x, y: a.box.maxY - h + p.by.y, width: w, height: h) }

    /// As it is seen, also seated.
    private func seen(_ a: Actor, _ p: Pose) -> CGRect { moved(a, p).offsetBy(dx: p.rest.by.x, dy: p.rest.by.y) }
    /// The swing of its limbs. Who sits keeps the legs still, and who holds something that arm.
    func swing(_ out: inout Pose, _ a: Actor, _ phase: Double, legs: Double, arms: Double, _ busy: Set<Limb>) {
            for (limb, _) in a.limbs where !busy.contains(limb) && !(out.rest.isSeated && limb.kind == .leg) {
                let side = limb.number % 2 == 0 ? 1.0 : -1.0
                switch limb.kind {
                case .leg: out.limbs[limb] = sin(phase) * side * legs * (limb.number > 1 && a.limbs.keys.count { $0.kind == .leg } == 4 && limb.number > 2 ? -1 : 1)
                case .arm: out.limbs[limb] = -sin(phase) * side * arms
                case .tail: out.limbs[limb] = sin(phase * 0.5 + 0.6) * 0.16
                case .head: out.limbs[limb] = sin(phase * 2 + 0.4) * 0.025
                case .wing: out.limbs[limb] = sin(phase * 1.6) * 0.5 * side
                case .cloth, .hair: out.limbs[limb] = 0.1 + sin(phase + 1) * 0.07
                }
            }
    }
    /// `aside`: how far beside its goal it stops, as others go there too.
    private func pose(_ act: Deed, _ a: Actor, _ before: Pose, _ other: (Actor, Pose)?, _ q: Double, _ isNow: Bool, _ since: Double, busy: Set<Limb>, aside: Double) -> Pose {
        let was = Self.settled(before, act, act.at + since)
        var out = was, p = q, time = since
        // First on its feet, then on its way.
        if act.verb.rises, was.rest != Self.upright(was.rest, busy) {
            let up = min(0.7, act.lasts * 0.4)
            out.rest = .mix(was.rest, Self.upright(was.rest, busy), up <= 0 ? 1 : Self.ease(since / up))
            if isNow { (p, time) = (max(0, (since - up) / (act.lasts - up)), max(0, since - up)) }
            if p <= 0, act.verb != .enter { return out }
        }
        let box = moved(a, was), size = max(0.03, box.height), e = Self.ease(p)
        func swing(_ phase: Double, legs: Double, arms: Double) { self.swing(&out, a, phase, legs: legs, arms: arms, busy) }
        switch act.verb {
        case .walk, .run, .hop, .fly, .swim, .slide, .enter, .leave:
            var goal = CGPoint(x: act.to?.x ?? box.midX, y: act.to?.y ?? box.maxY)
            var from = CGPoint(x: box.midX, y: box.maxY)
            if act.verb == .enter {
                // It ends where it is drawn, and comes in from the edge that is nearer.
                goal = a.feet
                from = CGPoint(x: a.box.midX < a.room.midX ? a.room.minX - a.box.width * 0.6 : a.room.maxX + a.box.width * 0.6, y: a.feet.y)
                out.alpha = 1
            } else if act.verb == .leave {
                if act.to == nil { goal.x = (a.faces == .right) != was.isFlipped && a.faces != .front || a.faces == .front && box.midX > a.room.midX ? a.room.maxX + box.width * 0.6 : a.room.minX - box.width * 0.6 }
                else { goal.x = goal.x > a.room.midX ? a.room.maxX + box.width * 0.6 : a.room.minX - box.width * 0.6 }
                if p >= 1 { out.alpha = 0 }
            } else if let (o, q) = other {
                // Beside whom it goes to, on the side it comes from, and on the same ground.
                let b = moved(o, q), side: Double = box.midX <= b.midX ? -1 : 1
                goal = CGPoint(x: b.midX + side * (b.width + box.width) * 0.46, y: abs(b.maxY - box.maxY) < 0.12 || act.verb != .fly ? b.maxY : b.midY)
            }
            if act.verb != .enter, act.verb != .leave { goal.x += aside }
            let far = hypot(goal.x - from.x, goal.y - from.y), right = goal.x > from.x
            if act.verb != .slide, abs(goal.x - from.x) > 0.02, a.faces != .front { out.isFlipped = right != (a.faces == .right) }
            let at = CGPoint(x: from.x + (goal.x - from.x) * e, y: from.y + (goal.y - from.y) * e)
            out.by = CGPoint(x: at.x - a.feet.x, y: at.y - a.feet.y)
            guard isNow, far > 0.004 || act.verb == .fly else { if !isNow { out.limbs = [:]; out.turn = 0 }; break }
            let strides = max(2, (far / (size * (act.verb == .run ? 0.95 : 0.6))).rounded()), phase = p * strides * .pi, ahead = right ? 1.0 : -1.0
            // At its ends it stands on both feet.
            let live = min(1, min(p, 1 - p) * 9)
            let hasLegs = a.limbs.keys.contains { $0.kind == .leg }
            switch act.verb {
            case .hop: out.by.y -= abs(sin(phase)) * size * 0.32 * live; out.high *= 1 + (abs(sin(phase)) - 0.5) * 0.1 * live; swing(phase, legs: 0.35, arms: 0.4)
            case .fly: out.by.y -= sin(p * .pi) * max(0.03, far * 0.16) + sin(time * 5) * size * 0.04 * live; out.turn += ahead * 0.1 * live; swing(time * 9, legs: 0.1, arms: 0.7)
            case .swim: out.by.y += sin(time * 3.2) * size * 0.05 * live; out.turn += sin(time * 3.2 + 1) * 0.06 * live; swing(time * 4, legs: 0.3, arms: 0.4)
            case .slide: break
            default:
                let runs = act.verb == .run
                out.by.y -= abs(sin(phase)) * size * (runs ? 0.09 : hasLegs ? 0.03 : 0.05) * live
                // Without legs of its own it goes as a puppet does, from one side to the other.
                out.turn += (sin(phase) * (hasLegs ? 0.022 : 0.085) + ahead * (runs ? 0.1 : 0.025)) * live
                swing(phase, legs: (runs ? 0.62 : 0.4) * live, arms: (runs ? 0.7 : 0.35) * live)
            }
        case .jump:
            guard isNow else { break }
            let n = max(1, (act.lasts / 0.9).rounded()), q = (p * n).truncatingRemainder(dividingBy: 1), up = sin(min(1, max(0, (q - 0.18) / 0.64)) * .pi), low = q < 0.18 ? sin(q / 0.18 * .pi) : q > 0.82 ? sin((q - 0.82) / 0.18 * .pi) : 0
            out.by.y -= up * size * 0.3
            (out.high, out.wide) = (was.high * (1 + up * 0.07 - low * 0.16), was.wide * (1 - up * 0.04 + low * 0.1))
            for (limb, _) in a.limbs { let side = limb.number % 2 == 0 ? 1.0 : -1.0; if limb.kind == .arm { if !busy.contains(limb) { out.limbs[limb] = up * 1.3 * side } } else if limb.kind == .leg { out.limbs[limb] = up * 0.3 * side } }
        case .hug, .kiss: if let (o, q) = other { embrace(&out, a, o, q, p, isNow, act.verb, leads: true) }
        case .wave:
            guard isNow, let arm = a.limbs.keys.filter({ $0.kind == .arm && !busy.contains($0) }).min(by: { ($0.number, $0.pivot.x) < ($1.number, $1.pivot.x) }), let hand = a.limbs[arm] else { if isNow { out.turn += sin(time * 7) * 0.05 }; break }
            let now = atan2(hand.y - arm.pivot.y, hand.x - arm.pivot.x), up = hand.x >= arm.pivot.x ? -1.1 : -2.04
            out.limbs[arm] = (Self.way(now, up) - (out.rest.limbs[arm]?.turn ?? 0)) * Self.hold(p, 0.18, 0.85) + sin(time * 11) * 0.3 * Self.hold(p, 0.18, 0.85)
        case .nod, .shake:
            guard isNow else { break }
            let k = Self.hold(p, 0.15, 0.85)
            if let head = a.limbs.keys.first(where: { $0.kind == .head }) { out.limbs[head] = sin(time * 9) * (act.verb == .nod ? 0.13 : 0.09) * k } else { out.turn += sin(time * (act.verb == .nod ? 7 : 26)) * 0.05 * k }
            if act.verb == .shake { out.by.x += sin(time * 34) * size * 0.012 * k }
        case .dance:
            guard isNow else { break }
            let k = Self.hold(p, 0.08, 0.92)
            out.turn += sin(time * 5.4) * 0.11 * k; out.by.y -= abs(sin(time * 5.4)) * size * 0.07 * k; out.by.x += sin(time * 2.7) * size * 0.07 * k
            swing(time * 5.4, legs: 0.3 * k, arms: 0.8 * k)
        case .turn: if p >= 0.5 { out.isFlipped = !was.isFlipped }; if isNow { out.wide = was.wide * max(0.06, abs(cos(p * .pi))) }
        case .spin: if isNow { out.turn += e * 2 * .pi * max(1, (act.lasts / 1.2).rounded()) }
        case .fall:
            let to = act.to.map { $0.y } ?? box.maxY
            out.by.y = was.by.y + (to - box.maxY) * p * p
            if isNow { out.turn += sin(p * .pi) * 0.5 + (to - box.maxY > 0.04 ? 0 : sin(p * .pi) * 0.9) }
        case .grow, .shrink:
            let k = act.verb == .grow ? 1.5 : 0.6
            (out.wide, out.high) = (was.wide * (1 + (k - 1) * e), was.high * (1 + (k - 1) * e))
            if isNow { let q = sin(p * 5 * .pi) * 0.04 * (1 - p); out.wide += q; out.high -= q }
        case .appear: out.alpha = e
        case .vanish: out.alpha = was.alpha * (1 - e)
        case .rise:
            // From behind what lies before it, or from below the page, to where it is drawn.
            out.alpha = 1
            let deep = max(0.06, a.room.maxY + a.box.height * 0.1 - a.box.minY)
            out.by.y = was.by.y + deep * (1 - Self.ease(p))
        case .set:
            let deep = max(0.06, (act.to?.y ?? a.room.maxY + box.height * 0.1) - box.minY)
            out.by.y = was.by.y + deep * e
            if p >= 1 { out.alpha = 0 }
        case .sit, .stand, .take, .put, .eat, .reach, .look: break
        case .darken: out.dark = was.dark + (0.62 - was.dark) * e
        case .brighten: out.dark = was.dark * (1 - e)
        }
        // A dog that sits leans the other way when it is seen from the other side.
        if out.isFlipped != was.isFlipped, out.rest.turn != 0 { out.rest.turn *= -1; out.rest.by.x *= -1 }
        return out
    }
    /// Closer to each other, leaning in, the arms around the other one, and a squeeze.
    private func embrace(_ out: inout Pose, _ a: Actor, _ other: Actor, _ q: Pose, _ p: Double, _ isNow: Bool, _ verb: Deed.Verb, leads: Bool) {
        let box = seen(a, out), b = seen(other, q), side: Double = box.midX <= b.midX ? 1 : -1, near = Self.ease(p / 0.3)
        if leads, !out.rest.isSeated {
            // Only the one who hugs goes the last bit.
            let gap = side > 0 ? b.minX - box.maxX : box.minX - b.maxX, over = min(box.width, b.width) * (verb == .hug ? 0.16 : 0.06)
            out.by.x += side * (gap + over) * near
        }
        guard isNow else { return }
        let k = Self.hold(p), squeeze = sin(max(0, p - 0.3) * 4 * .pi) * 0.5 + 0.5
        out.turn += side * (verb == .hug ? 0.07 : 0.05) * k
        out.wide *= 1 - (verb == .hug ? 0.05 * k * (0.5 + squeeze * 0.5) : 0)
        out.high *= 1 + (verb == .hug ? 0.02 * k * squeeze : 0)
        for (limb, hand) in a.limbs {
            switch limb.kind {
            case .arm where verb == .hug:
                // Round the body of the other one, below the face.
                let goal = CGPoint(x: b.midX - (box.midX - a.box.midX), y: b.minY + b.height * 0.76 - (box.minY - a.box.minY)), mirrored = out.isFlipped
                // In its own drawing, before it is turned round.
                let g = mirrored ? CGPoint(x: 2 * a.box.midX - goal.x, y: goal.y) : goal
                out.limbs[limb] = Self.way(atan2(hand.y - limb.pivot.y, hand.x - limb.pivot.x), atan2(g.y - limb.pivot.y, g.x - limb.pivot.x)) * 0.92 * k - (out.rest.limbs[limb]?.turn ?? 0) * k
            case .head: out.limbs[limb] = (out.isFlipped ? -side : side) * 0.1 * k
            case .tail: out.limbs[limb] = sin(p * 40) * 0.2 * k
            default: break
            }
        }
    }
}

nonisolated extension Alive {
    /// After so many seconds everything that moves by itself is where it was: all its speeds are a quarter or a multiple of it. A page can go on for ever then.
    static let round = 8 * Double.pi
    private static let hop = round / 26, blow = 8 / round
    /// How far a gust has come, from 0 to 1, and how far down snow has fallen, in shares of its height.
    static func gust(_ t: Double, _ seed: Double) -> Double { (t * blow + seed).truncatingRemainder(dividingBy: 1) }
    static func fallen(_ t: Double, _ seed: Double, high: Double) -> Double { (t * max(1, (0.047 / max(0.02, high) * round).rounded()) / round + seed).truncatingRemainder(dividingBy: 1) }
    /// What it does at a moment, for something in this box. `strength` lets it begin softly.
    func pose(_ t: Double, _ box: CGRect, seed: Double, strength k: Double = 1) -> Pose {
        var out = Pose()
        let s = t + seed * 7
        switch self {
        case .bounce:
            let q = (s / Self.hop).truncatingRemainder(dividingBy: 1), up = max(0, sin((q - 0.16) / 0.72 * .pi)) * (q > 0.16 && q < 0.88 ? 1 : 0), low = q <= 0.16 ? sin(q / 0.16 * .pi) : 0
            out.by.y = -up * box.height * 0.2 * k; out.high = 1 + (up * 0.05 - low * 0.12) * k; out.wide = 1 + (low * 0.08 - up * 0.03) * k
        case .float: out.by = CGPoint(x: sin(s * 0.75) * box.width * 0.025 * k, y: sin(s * 1.25) * max(0.004, box.height * 0.035) * k); out.turn = sin(s) * 0.03 * k
        case .drift: out.by.x = sin(s * 0.25) * 0.035 * k
        case .twinkle: out.alpha = 1 - (0.5 + 0.5 * sin(s * 2.5)) * 0.45 * k
        case .glow: let g = (0.5 + 0.5 * sin(s * 1.5)) * k; out.wide = 1 + g * 0.045; out.high = 1 + g * 0.045
        case .breathe: let b = sin(s * 2) * k; out.high = 1 + b * 0.012; out.wide = 1 - b * 0.006
        case .spin: out.turn = s * 1.5 * k
        case .still, .sway, .flutter, .flow, .gust, .fall, .flicker: break
        }
        return out
    }
    /// How far eyes are open, from 0 to 1: closed for a moment every few seconds, now and then twice, and never all at once.
    static func open(_ t: Double, seed: Double) -> Double {
        let every = round / 7, q = t / every + seed * 5.3, n = Int(q.rounded(.down)), chance = { (k: Int) in let x = sin(Double(((n % 7) + 7) % 7 * 13 + k) * 12.9898 + seed * 78.233) * 43758.5453; return x - x.rounded(.down) }
        let at = 0.15 + chance(1) * 0.6, s = (q - Double(n) - at) * every
        func shut(_ s: Double) -> Double { s < 0 || s > 0.2 ? 0 : sin(s / 0.2 * .pi) }
        return 1 - min(1, 1.25 * max(shut(s), chance(2) > 0.72 ? shut(s - 0.3) : 0))
    }
    /// Turns around its middle rather than its feet.
    var isCentred: Bool { [.spin, .glow, .twinkle].contains(self) }
    /// It bends in itself.
    var bends: Bool { [.sway, .flutter, .flow, .flicker].contains(self) }
    /// How far a point of it is bent, in shares of its box: `x` from the left, `y` from the bottom. `isHung`: fixed at its top, as a cape, and not at its left, as a flag.
    func bend(_ x: Double, _ y: Double, _ t: Double, seed: Double, isHung: Bool, isRight: Bool = false, strength k: Double = 1) -> CGPoint {
        let s = t + seed * 7
        switch self {
        // Fixed in the ground: the higher, the farther. A gust comes over it now and then.
        case .sway: let gust = 0.65 + 0.35 * sin(s * 0.25 + 1), far = y * y; return CGPoint(x: (sin(s * 1.25) * 0.032 + sin(s * 3 + x * 5) * 0.009) * far * gust * k, y: -abs(sin(s * 1.25)) * 0.006 * far * k)
        case .flutter:
            // `isRight`: it is fixed at its right side and blows to the left.
            let far = isHung ? 1 - y : isRight ? 1 - x : x
            let wave = sin(s * 5.25 - far * 6) * 0.08 + sin(s * 3 - far * 3.5) * 0.045
            return isHung ? CGPoint(x: wave * far * k, y: abs(wave) * far * 0.35 * k) : CGPoint(x: (isRight ? 1 : -1) * abs(wave) * far * 0.2 * k, y: wave * far * 1.6 * k)
        case .flow: return CGPoint(x: sin(s + y * 9) * 0.006 * k, y: sin(s * 1.5 + x * 14 + y * 5) * 0.012 * k)
        case .flicker: let far = y * y; return CGPoint(x: (sin(s * 9 + y * 5) * 0.05 + sin(s * 14.25) * 0.025) * far * k, y: (sin(s * 11) * 0.06 + sin(s * 6.75) * 0.05) * far * k)
        default: return .zero
        }
    }
}

// MARK: On a page

nonisolated extension PadItem {
    /// Seen from the other side: left and right change places around `x`. Words stay as they are read.
    func mirrored(at x: Double) -> PadItem {
        let on = { (p: CGPoint) in CGPoint(x: 2 * x - p.x, y: p.y) }
        var out = self
        switch shape {
        case .text(let at, let centred, let big): out.shape = .text(at: centred ? on(at) : at, centred: centred, big: big)
        case .box(let r, let round): out.shape = .box(CGRect(x: 2 * x - r.maxX, y: r.minY, width: r.width, height: r.height), round: round)
        case .line(let path, let tip, let closed, let smooth): out.shape = .line(path.map(on), tip: tip, closed: closed, smooth: smooth)
        case .many(let r): out.shape = .many(r.scaled(1, on))
        }
        if let turn { out.turn = -turn }
        if let limb { out.limb?.pivot = on(limb.pivot) }
        if let face { out.face?.pivot = on(face.pivot) }
        return seated == nil ? out : out.reseated(self, 1, isMirrored: true, on) { $0.mirrored(at: x) }
    }
}
extension BoardPage {
    /// Everybody on the page as the choreography needs them, by the first step of each.
    var actors: [Int: Choreography.Actor] {
        let items = items
        var out: [Int: Choreography.Actor] = [:]
        for (n, l) in layers.enumerated() {
            guard let id = l.id.step else { continue }
            var rooms: [Limb: CGRect] = [:]
            for i in l.lines { if let limb = items[i].limb { rooms[limb] = (rooms[limb] ?? .null).union(items[i].bounds) } }
            // The farthest part of it from where it is fixed, such as the hand.
            let far = Dictionary(uniqueKeysWithValues: rooms.map { limb, r in (limb, CGPoint(x: r.midX, y: r.midY)) })
            let own = steps.first { $0.id == id }
            out[id] = .init(box: l.box, faces: own?.faces ?? .front, limbs: far)
            fill(&out[id]!, l, items)
            out[id]!.rank = n
            if let tile = own?.tile, let r = tiles?.first(where: { $0.id == tile })?.box { out[id]!.room = r }
        }
        return out
    }
    static func isFurniture(_ name: String) -> Bool { let n = name.lowercased(); return ["chair", "stool", "bench", "sofa", "couch", "table", "椅", "凳", "沙发", "桌"].contains { n.contains($0) } }
    /// What sitting and holding need to know of a body: its trunk, its hands and feet, its mouth; and of a thing, where one sits on it.
    private func fill(_ a: inout Choreography.Actor, _ l: Layer, _ items: [PadItem]) {
        func points(_ i: PadItem) -> [CGPoint] {
            switch i.shape {
            case .line(let p, _, let closed, let smooth): smooth && p.count > 2 ? Brush.curve(p, closed: closed) : p
            case .box(let r, true): (0..<12).map { let w = Double($0) / 6 * .pi; return CGPoint(x: r.midX + r.width / 2 * cos(w), y: r.midY + r.height / 2 * sin(w)) }
            case .box(let r, false): [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
            case .many(let r): r.area
            case .text: []
            }
        }
        (a.name, a.isVessel) = (l.name.lowercased(), Self.isVessel(l.name))
        let own = l.lines.map { items[$0] }.filter { !$0.isWriting && !$0.isEraser }
        if a.limbs.isEmpty, own.count <= 12 {
            // Evenly along every line, so that the small end of a spoon does not count for more than its handle.
            a.rod = Rod(own.flatMap { i in let p = points(i), all = i.isArea ? p + p.prefix(1) : p; return zip(all, all.dropFirst()).flatMap { a, b in let n = max(1, min(60, Int(hypot(b.x - a.x, b.y - a.y) / 0.004))); return (0..<n).map { let k = Double($0) / Double(n); return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k) } } + all.suffix(1) })
        }
        a.isFurniture = Self.isFurniture(l.name)
        if a.limbs.isEmpty { a.seat = Self.seat(own.map(\.bounds), l.box, name: l.name, faces: a.faces) }
        if let m = own.last(where: { $0.face?.kind == .mouth }) { a.mouth = CGPoint(x: m.bounds.midX, y: m.bounds.midY) }
        var all: [Limb: [CGPoint]] = [:]
        for i in own { if let limb = i.limb { all[limb, default: []] += points(i) } }
        for (limb, p) in all where [.arm, .leg].contains(limb.kind) {
            func off(_ q: CGPoint) -> Double { hypot(q.x - limb.pivot.x, q.y - limb.pivot.y) }
            guard let most = p.map(off).max(), let least = p.map(off).min() else { continue }
            let end = p.filter { off($0) > most * 0.86 }
            a.tips[limb] = CGPoint(x: end.map(\.x).reduce(0, +) / Double(end.count), y: end.map(\.y).reduce(0, +) / Double(end.count))
            let b = p.dropFirst().reduce(CGRect(origin: p[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
            if least > max(b.width, b.height) * 0.35 + 0.008 { a.roots[limb] = CGPoint(x: b.midX, y: b.minY) }
        }
        if let h = a.head { let b = own.filter { $0.limb == h }.map(\.bounds); if let first = b.first { a.skull = b.dropFirst().reduce(first) { $0.union($1) } } }
        // Flat on the ground below it lies its shadow, which is no part of the body.
        let legs = all.keys.filter { $0.kind == .leg }, hip = legs.map(\.pivot.y).max() ?? 2
        let body = own.filter { $0.limb == nil && $0.face == nil }.map(\.bounds).filter { !($0.width > $0.height * 3 && $0.midY > hip + (l.box.maxY - hip) * 0.4) }
        if !all.isEmpty, let first = body.first { a.trunk = body.dropFirst().reduce(first) { $0.union($1) } }
        // A part can turn when it reaches the place where it is fixed, and that lies well inside the body.
        let solid = own.enumerated().filter { $0.element.isArea && $0.element.limb == nil && $0.element.face == nil && !$0.element.isShade }.map { (n: $0.offset, p: points($0.element)) }.filter { $0.p.count > 2 }
        for (limb, p) in all where limb.kind != .cloth && limb.kind != .hair && solid.contains(where: { $0.p.holds(limb.pivot, 0.004) }) {
            let b = p.dropFirst().reduce(CGRect(origin: p[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
            if b.insetBy(dx: -0.008, dy: -0.008).contains(limb.pivot) { a.sound.insert(limb) }
        }
        for l in a.arms { if let hand = a.tips[l], let n = own.lastIndex(where: { $0.limb == l }), own[(n + 1)...].contains(where: { $0.isArea && $0.limb != l && !$0.isShade && points($0).count > 2 && points($0).holds(hand, 0) }) { a.hidden.insert(l) } }
        // The body can go down in front of legs that were drawn before it, as long as they do not come out above.
        let feet = legs.flatMap { all[$0] ?? [] }, last = own.indices.last { own[$0].limb?.kind == .leg } ?? .max
        if let t = a.trunk, let low = feet.map(\.y).max(), !solid.isEmpty {
            let over = solid.filter { $0.n > last }.map(\.p), long = min(low - t.maxY, t.height * 0.6)
            if long > 0.006 { a.tuck = [0.75, 0.6, 0.45, 0.3, 0.15].map { $0 * long }.first { k in feet.allSatisfy { q in q.y - k > t.maxY - 0.012 || over.contains { $0.holds(CGPoint(x: q.x, y: q.y - k), 0) } } } ?? 0 }
        }
    }
    /// {"k":"act","do":"walk","steps":[3],"to":[600,560],"with":0,"at":0,"for":2}. `own`: the step it stands in, which the number 0 means.
    func act(_ m: [String: Any], own: Int?) -> Deed? {
        guard let verb = (m["do"] as? String).flatMap(Deed.Verb.init) else { return nil }
        func number(_ k: String) -> Double? { (m[k] as? NSNumber)?.doubleValue }
        func id(_ n: Int) -> Int? { n == 0 ? own : steps.indices.contains(n - 1) ? root(steps[n - 1]) : nil }
        let numbers = (m["steps"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { Int(min(9999, max(0, $0))) }
        var who = numbers.compactMap(id).reduce(into: [Int]()) { if !$0.contains($1) { $0.append($1) } }
        // The light changes for all that is there.
        if numbers.isEmpty, [.darken, .brighten].contains(verb) { let tile = own.flatMap { o in steps.first { $0.id == o }?.tile }; who = layers.compactMap(\.id.step).filter { w in w != own && (tile == nil || steps.first { $0.id == w }?.tile == tile) } }
        // One who was drawn in two steps goes as a whole.
        let all = layers
        for l in all { if let id = l.id.step, !who.contains(id), !l.name.isEmpty, all.contains(where: { o in o.id.step.map(who.contains) == true && o.name.lowercased() == l.name.lowercased() && o.box.insetBy(dx: -0.012, dy: -0.012).intersects(l.box) }) { who.append(id) } }
        // A scarf does not hang in the air before the one who wears it is there: what lies on somebody who comes, and was drawn just before or after, comes along.
        if verb.brings || verb.takes, ![.rise, .set].contains(verb) {
            let place = Dictionary(steps.enumerated().map { ($0.element.id, $0.offset) }) { a, _ in a }
            for w in who { guard let one = all.first(where: { $0.id == .step(w) }), let at = place[w] else { continue }
                for l in all { if let id = l.id.step, !who.contains(id), let n = place[id], abs(n - at) <= 3, id != own || own == w, !(steps.first { $0.id == id }?.sketch.contains { $0.face != nil || $0.limb?.kind == .leg } ?? false), !Self.isFurniture(l.name), one.box.insetBy(dx: -one.box.width * 0.2, dy: -0.02).contains(l.box), l.box.width * l.box.height < one.box.width * one.box.height * 0.4 { who.append(id) } }
            }
        }
        // A scarf sits down with the one who wears it, also when nobody names it.
        if [.sit, .stand, .take, .put, .eat, .reach, .look].contains(verb) {
            let worn = ["scarf", "hat", "cap", "cape", "glasses", "crown", "coat", "dress", "bow", "necklace", "backpack", "围巾", "帽子", "眼镜", "披风"]
            for w in who { guard let one = all.first(where: { $0.id == .step(w) }) else { continue }
                for l in all { if let id = l.id.step, !who.contains(id), steps.contains(where: { root($0) == id && $0.sketch.contains { $0.limb?.kind == .cloth } && !$0.sketch.contains { $0.limb?.kind == .leg } }) || worn.contains(where: { l.name.lowercased().hasSuffix($0) }), l.box.width * l.box.height < one.box.width * one.box.height * 0.6, one.box.insetBy(dx: -one.box.width * 0.1, dy: -0.02).contains(CGPoint(x: l.box.midX, y: l.box.midY)) { if let id = l.id.step, !who.contains(id) { who.append(id) } } }
            }
        }
        guard !who.isEmpty, verb != .take || (number("with") ?? 0) > 0 else { return nil }
        let isAtOnce = [.sit, .stand, .take, .put, .look].contains(verb)
        let at = min(Film.longest - 1, max(0, number("at") ?? 0)), lasts = min(Film.longest - at, max(isAtOnce && (number("for") ?? 1) < 0.1 ? 0 : 0.3, number("for") ?? 1.5))
        let to = (m["to"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
        return Deed(verb: verb, who: who, at: at, lasts: lasts, to: to.count == 2 ? CGPoint(x: min(1.3, max(-0.3, to[0] / Pad.scale)), y: min(0.9, max(-0.2, to[1] / Pad.scale))) : nil,
                   with: number("with").flatMap { $0 > 0 ? id(Int(min(9999, $0))) : nil }, tile: who.first.flatMap { w in steps.first { $0.id == w }?.tile })
    }
    /// The page after a film: everybody stands where the film left them, and can be asked for from there.
    /// `turns`: whether the art of the board can turn a part.
    mutating func play(_ acts: [Deed], turns: Bool = true, calm: Bool = true) {
        guard !acts.isEmpty else { return }
        // Who does something is seen as what it became: chalk has no legs to walk on.
        for d in acts { for w in d.who + (d.with.map { [$0] } ?? []) { showDrawing(.step(w), false) } }
        // Every scene of a storyboard counts from its own beginning, and they play one after the other, behind those that were seen before.
        var acts = Array(acts.prefix(Film.most)), old = isStoryboard && film?.calm == calm ? film : nil
        if calm { let all = self.cast(acts).people; acts = isStoryboard ? Dictionary(grouping: acts) { $0.tile ?? 0 }.sorted { $0.key < $1.key }.flatMap { Calm.paced($0.value, all, turns: turns) } : Calm.paced(acts, all, turns: turns) }
        if isStoryboard {
            if let o = old, !Set(o.acts.compactMap(\.tile)).isDisjoint(with: acts.compactMap(\.tile)) || o.acts.count + acts.count > Film.most * 2 { old = nil }
            var at = old.map { $0.lasts + 0.4 } ?? 0
            for tile in Set(acts.map { $0.tile ?? 0 }).sorted() {
                let mine = acts.indices.filter { (acts[$0].tile ?? 0) == tile }, first = mine.map { acts[$0].at }.min() ?? 0, long = (mine.map { acts[$0].ends }.max() ?? 0) - first
                // Its first movement begins the scene, also when it was counted on from the scene before.
                for i in mine { acts[i].at += at - first }
                at += long + 0.4
            }
        }
        // What was there before the first of them is what it all begins with.
        let start = old.map { o in steps.map { s in o.start.first { $0.id == s.id } ?? s } } ?? steps, (flat, people) = cast(acts), motion = Choreography(actors: people, acts: acts, turns: turns, calm: calm)
        self.film = Film(acts: (old?.acts ?? []) + acts, start: start, order: old == nil ? order : old?.order, hidden: old == nil ? hidden : old?.hidden)
        self.film?.isCalm = calm
        if let old { self.film?.fresh = old.lasts + 0.4 }
        let now = layers.map(\.id), new = Choreography.stacked(now.map(\.step), motion.lifts(at: .infinity))
        if new != Array(now.indices) { order = new.map { now[$0] } }
        for p in calm ? [] : Choreography.pairs(acts, people) {
            let ids = layers.map(\.id), top = ids.lastIndex { p.large.map(LayerID.step).contains($0) } ?? 0
            if let low = ids.firstIndex(where: { p.small.map(LayerID.step).contains($0) }), low < top { var rest = ids.filter { !p.small.map(LayerID.step).contains($0) }; rest.insert(contentsOf: ids.filter { p.small.map(LayerID.step).contains($0) }, at: (rest.lastIndex { p.large.map(LayerID.step).contains($0) } ?? rest.count - 1) + 1); order = rest }
        }
        let all = layers, (poses, held) = motion.state(at: .infinity), steps = steps
        var number = 0, place: [Int: (Int, Int)] = [:]
        for i in steps.indices { for j in steps[i].sketch.indices { place[number] = (i, j); number += 1 } }
        for l in all {
            guard let id = l.id.step, let a = people[id], let p = poses[id] else { continue }
            // Gone, or gone over the edge.
            let now = CGRect(x: a.box.minX + p.by.x + p.rest.by.x, y: a.box.minY + p.by.y + p.rest.by.y, width: a.box.width, height: a.box.height)
            if p.alpha < 0.05 || !now.intersects(a.room) { setHidden(l.id, true) } else if acts.contains(where: { d in d.verb.brings && (d.who.contains(id) || a.held.map { d.who.contains($0.by) } == true) }) { setHidden(l.id, false) }
            for i in self.steps.indices where root(self.steps[i]) == id {
                if p.isFlipped, p.alpha >= 0.05, let f = self.steps[i].faces { self.steps[i].faces = f.other }
                self.steps[i].shade = p.dark > 0.02 ? p.dark : nil
                // As it lies in the hand from now on: the next film begins with both of them the way they are.
                self.steps[i].held = held[id].flatMap { h in self.steps[i].id != id || poses[h.by] == nil ? nil : { var h = h; h.isTurned = false; if p.isFlipped, p.alpha >= 0.05 { h.grip.x = 1 - h.grip.x }; return h }() }
            }
            // Who is gone keeps the place it was drawn at, and comes back to it.
            guard p.alpha >= 0.05, p.by != .zero || p.isFlipped || p.wide != 1 || p.high != 1 || p.rest != a.rest else { continue }
            let o = p.about ?? a.feet, on = { (q: CGPoint) in CGPoint(x: o.x + (q.x - o.x) * p.wide + p.by.x, y: o.y + (q.y - o.y) * p.high + p.by.y) }, k = (p.wide + p.high) / 2
            for n in l.lines { if let (i, j) = place[n] {
                // It stands before it sits: the way back is kept with every line.
                var item = flat.steps[i].sketch[j]
                var bend = item.limb.flatMap { p.rest.limbs[$0] }
                if p.isFlipped { item = item.mirrored(at: o.x); bend = bend?.mirrored }
                item = item.mapped(k, keepsTrace: true, on)
                if p.rest != Rest() {
                    if let b = bend { bend!.by = CGPoint(x: b.by.x * k, y: b.by.y * k) }
                    var rest = p.rest
                    if p.isFlipped { rest.look = -rest.look; rest.gaze.x = -rest.gaze.x }
                    item = item.seated(rest, bend, about: CGPoint(x: o.x + p.by.x, y: o.y + p.by.y), turns: turns)
                }
                self.steps[i].sketch[j] = item
            } }
        }
    }
    /// A page whose film is from before there was a calm way: left by it as it is seen now, when nothing has been changed since.
    mutating func renew(turns: Bool) {
        guard let film, film.isCalm == nil, let before = beforeFilm else { return }
        var old = before, new = before
        (old.film, new.film) = (nil, nil)
        old.play(film.acts, turns: turns, calm: false)
        guard old.steps == steps, old.order == order, old.hidden == hidden else { return }
        new.play(film.acts, turns: turns)
        self = new
    }
    /// The page as it was when its film began.
    var beforeFilm: BoardPage? { film.map { f in var out = self; (out.steps, out.order, out.hidden) = (f.start, f.order, f.hidden); for l in hidden ?? [] where l.ink != nil { out.setHidden(l, true) }; return out } }
    /// How much higher or deeper a sentence is said, by who says it.
    func cents(_ step: Step) -> Double { if painted != nil { return step.tone?.cents ?? 0 }; return step.by.map { who in (steps.first { $0.id == who }?.tone ?? .normal).cents } ?? 0 }
    /// How dark each step is, by its number.
    var shades: [Int: Double] { Dictionary(steps.compactMap { s in s.shade.map { (s.id, $0) } }) { $1 } }
    var isAlive: Bool { painted != nil || steps.contains { $0.alive != nil && $0.alive != .still } || steps.contains { $0.sketch.contains { $0.limb?.kind == .cloth || $0.limb?.kind == .hair || $0.face != nil } } }
}

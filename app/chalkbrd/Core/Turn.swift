import CoreGraphics
import Foundation

nonisolated extension CGPoint {
    /// Turned around another point, clockwise on the page, in radians.
    func turned(_ a: Double, about c: CGPoint) -> CGPoint { CGPoint(x: c.x + (x - c.x) * cos(a) - (y - c.y) * sin(a), y: c.y + (x - c.x) * sin(a) + (y - c.y) * cos(a)) }
}
nonisolated extension CGRect {
    var middle: CGPoint { CGPoint(x: midX, y: midY) }
    /// The upright box around it when it is turned.
    func turned(_ a: Double?, about c: CGPoint) -> CGRect {
        guard let a, a != 0, !isNull else { return self }
        return Self.around(Repeat.corners(self).map { $0.turned(a, about: c) })
    }
    static func around(_ p: [CGPoint]) -> CGRect { p.dropFirst().reduce(CGRect(origin: p.first ?? .zero, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) } }
}

nonisolated extension PadItem {
    /// What cannot be turned point by point keeps its shape and says how far it is turned: words around where they stand, a box with words and many small things around their middle.
    var hub: CGPoint { switch shape { case .text(let at, _, _): at; case .box(let r, _): r.middle; case .many(let r): r.bounds.middle; case .line: bounds.middle } }
    /// With its words where they are seen: `frame` in the points of the layout.
    func laid(_ frame: CGRect?) -> PadItem {
        guard let frame, !text.isEmpty else { return self }
        var out = self
        switch shape {
        case .text(_, let centred, let big): out.shape = .text(at: CGPoint(x: (centred ? frame.midX : frame.minX) / Pad.wide, y: frame.midY / Pad.wide), centred: centred, big: big)
        case .box(_, let round): out.shape = .box(CGRect(x: frame.minX / Pad.wide, y: frame.minY / Pad.wide, width: frame.width / Pad.wide, height: frame.height / Pad.wide), round: round)
        case .line, .many: break
        }
        return out
    }
    /// The same without its turn, as it is painted before it is turned.
    var level: PadItem { var out = self; out.turn = nil; return out }
    /// Between half a turn to the left and half a turn to the right; nothing for none.
    static func plain(_ a: Double) -> Double? { let x = atan2(sin(a), cos(a)); return abs(x) < 1e-6 ? nil : x }

    /// Turned around a point of the page.
    func turned(_ a: Double, about c: CGPoint) -> PadItem {
        let on = { (p: CGPoint) in p.turned(a, about: c) }
        var out = self
        out.seated = nil
        switch shape {
        case .text:
            out = out.mapped(1, keepsTrace: true, on)
            out.turn = Self.plain((turn ?? 0) + a)
        case .box where !text.isEmpty, .many:
            let m = hub, q = on(m)
            out = out.mapped(1, keepsTrace: true) { CGPoint(x: $0.x + q.x - m.x, y: $0.y + q.y - m.y) }
            if let p = limb?.pivot { out.limb?.pivot = on(p) }
            if let p = face?.pivot { out.face?.pivot = on(p) }
            out.turn = Self.plain((turn ?? 0) + a)
        default: out = out.reshaped(true, on)
        }
        guard seated != nil else { return out }
        out = out.reseated(self, 1, on) { $0.turned(a, about: c) }
        let way = { (p: CGPoint) in p.turned(a, about: .zero) }
        if var s = out.seated { (s.rest.by, s.rest.gaze) = (way(s.rest.by), way(s.rest.gaze)); if let b = s.bend { s.bend?.by = way(b.by) }; out.seated = s }
        return out
    }
    /// Seen in a mirror that stands upright at `c`, or lies there. Words change their place and stay as they are read. `wide`: how long they are.
    func flipped(_ isUpsideDown: Bool, about c: CGPoint, wide: Double) -> PadItem {
        let hasWords = if case .text = shape { true } else { !text.isEmpty }
        guard hasWords else { let out = mirrored(at: c.x); return isUpsideDown ? out.turned(.pi, about: c) : out }
        let isLeft = if case .text(_, let centred, _) = shape { !centred } else { false }, half = isLeft ? wide / 2 : 0, a = turn ?? 0
        // By their middle, wherever they are held.
        let m = CGPoint(x: hub.x + half * cos(a), y: hub.y + half * sin(a)), q = isUpsideDown ? CGPoint(x: m.x, y: 2 * c.y - m.y) : CGPoint(x: 2 * c.x - m.x, y: m.y)
        let to = CGPoint(x: q.x - half * cos(-a), y: q.y - half * sin(-a)), from = hub
        var out = mapped(1, keepsTrace: true) { CGPoint(x: $0.x + to.x - from.x, y: $0.y + to.y - from.y) }
        out.turn = Self.plain(-a)
        // The joint is that of the whole part, or the letters would come off the arm they are on.
        let on = { (p: CGPoint) in isUpsideDown ? CGPoint(x: p.x, y: 2 * c.y - p.y) : CGPoint(x: 2 * c.x - p.x, y: p.y) }
        if let p = limb?.pivot { out.limb?.pivot = on(p) }
        if let p = face?.pivot { out.face?.pivot = on(p) }
        if let s = seated { out.seated?.about = on(s.about); out.seated?.limb = s.limb.map(on); out.seated?.face = s.face.map(on) }
        return out
    }
}

nonisolated extension HandLine {
    func mapped(_ on: (CGPoint) -> CGPoint) -> HandLine { var out = self; out.points = points.map(on); return out }
    static func box(_ lines: [HandLine]) -> CGRect { lines.reduce(CGRect.null) { $0.union($1.box) }.insetBy(dx: -width / 2, dy: -width / 2) }
}
/// The chalk a thing was made of, and how large and where the thing was then. Wherever the thing goes later, walking in a film or moved by the AI, the chalk is found there too.
nonisolated struct Original: Codable, Equatable {
    var lines: [HandLine], box: CGRect, faces: Faces?
    /// Where they are now that the thing takes this room and looks that way.
    func lines(in now: CGRect, _ look: Faces?) -> [HandLine] {
        guard !now.isNull, !box.isNull, box.width + box.height > 1e-6 else { return lines }
        let k = min(20, max(0.05, (now.width + now.height) / (box.width + box.height))), a = box.middle, b = now.middle, side: Double = look != nil && look == faces?.other && look != .front ? -1 : 1
        if abs(k - 1) < 1e-9, side == 1, hypot(a.x - b.x, a.y - b.y) < 1e-9 { return lines }
        return lines.map { $0.mapped { CGPoint(x: b.x + ($0.x - a.x) * k * side, y: b.y + ($0.y - a.y) * k) } }
    }
}
nonisolated extension Photo {
    /// The upright box around it as it lies there.
    var outer: CGRect { box.turned(turn, about: box.middle) }
    /// In this box, kept on the page as it is seen: turned, it takes other room.
    mutating func fit(_ r: CGRect) {
        guard let turn, turn != 0 else { box = Self.fitted(r); return }
        let o = r.turned(turn, about: r.middle), k = min(1, min(1 / max(0.001, o.width), Pad.height / max(0.001, o.height))) * max(1, Self.least / max(0.001, min(o.width, o.height)))
        let w = o.width * k / 2, h = o.height * k / 2, c = CGPoint(x: min(max(o.midX, w), max(w, 1 - w)), y: min(max(o.midY, h), max(h, Pad.height - h)))
        box = CGRect(x: c.x - r.width * k / 2, y: c.y - r.height * k / 2, width: r.width * k, height: r.height * k)
    }
}

extension BoardPage {
    /// How far it is turned from its upright place. What was turned before this was kept is known from its photo or its words.
    func tilt(_ id: LayerID) -> Double {
        if let t = tilts?[id] { return t }
        if let p = id.photo { return photos.first { $0.id == p }?.turn ?? 0 }
        guard id.step != nil, let l = layers.first(where: { $0.id == id }) else { return 0 }
        let items = items
        return l.lines.lazy.compactMap { items[$0].turn }.first ?? 0
    }
    /// Of several only when all are turned alike.
    func tilt(_ ids: [LayerID]) -> Double {
        let all = ids.map { tilt($0) }
        guard let a = all.first, all.allSatisfy({ PadItem.plain($0 - a) == nil }) else { return 0 }
        return a
    }
    private mutating func lean(_ id: LayerID, _ a: Double) { var now = tilts ?? [:]; now[id] = PadItem.plain(a) ?? 0; tilts = now }
    /// Turned around its own middle, clockwise, in radians.
    mutating func turn(_ id: LayerID, by a: Double) {
        guard a.isFinite, PadItem.plain(a) != nil, let c = layers.first(where: { $0.id == id })?.box.middle else { return }
        let was = tilt(id)
        defer { lean(id, was + a) }
        pose(id, { $0.turned(a, about: c) }, { $0.turned(a, about: c) }) { p in p.turn = PadItem.plain((p.turn ?? 0) + a) }
    }
    /// Left and right change places, or top and bottom.
    mutating func flip(_ id: LayerID, isUpsideDown: Bool = false) {
        guard let c = layers.first(where: { $0.id == id })?.box.middle else { return }
        let was = tilt(id)
        defer { lean(id, -was) }
        pose(id, { i in i.flipped(isUpsideDown, about: c, wide: Self.room(i.level).width) }, { isUpsideDown ? CGPoint(x: $0.x, y: 2 * c.y - $0.y) : CGPoint(x: 2 * c.x - $0.x, y: $0.y) }) { p in
            p.isFlipped = p.isFlipped == true ? nil : true
            p.turn = PadItem.plain(-(p.turn ?? 0) + (isUpsideDown ? .pi : 0))
        }
        // Who looked to the left looks to the right now, also when they walk on.
        for i in steps.indices where root(steps[i]) == id.step { let look = steps[i].faces?.other; steps[i].faces = look; if steps[i].id == id.step { steps[i].drawn?.faces = look } }
    }
    private mutating func pose(_ id: LayerID, _ item: (PadItem) -> PadItem, _ point: (CGPoint) -> CGPoint, _ photo: (inout Photo) -> Void) {
        if let p = id.photo { if let i = photos.firstIndex(where: { $0.id == p }) { photo(&photos[i]) }; return }
        if let s = id.ink { for i in (ink ?? []).indices where ink![i].onSheet == s { ink![i] = ink![i].mapped(point) }; return }
        guard let own = layers.first(where: { $0.id == id }).map({ Set($0.lines) }) else { return }
        // Words that were put aside so that they can be read are turned from where they are seen.
        let items = items, frames = own.contains(where: { !items[$0].text.isEmpty }) ? Pad.frames(items, width: Pad.wide) : [], chalk = id.step.flatMap { original($0) }
        var n = 0
        for i in steps.indices { for j in steps[i].sketch.indices { if own.contains(n) { steps[i].sketch[j] = item(steps[i].sketch[j].laid(frames.indices.contains(n) ? frames[n] : nil)) }; n += 1 } }
        if let chalk, let i = steps.firstIndex(where: { $0.id == id.step }) { steps[i].drawn = Original(lines: chalk.map { $0.mapped(point) }, box: room(of: i), faces: steps[i].faces) }
    }

    // MARK: The drawing it was made of

    /// What the strokes of a step take, also of one that was wiped off.
    func room(of i: Int) -> CGRect {
        let mine = lines[i], items = items
        return (mine.isEmpty ? steps[i].sketch.filter { !$0.isEraser }.map(\.bounds) : mine.map { items[$0].bounds }).reduce(CGRect.null) { $0.union($1) }
    }
    /// The chalk a thing was made of, where the thing is now.
    func original(_ id: Int) -> [HandLine]? { steps.firstIndex { $0.id == id }.flatMap { i in steps[i].drawn.map { $0.lines(in: room(of: i), steps[i].faces) } } }
    /// The chalk that is seen in place of these things.
    func byHand(_ piece: Piece) -> [HandLine]? {
        switch piece {
        case .ink(let s): (ink ?? []).filter { $0.onSheet == s }
        case .drawn(let id): original(id) ?? []
        case .line, .photo: nil
        }
    }
    /// Something was added to a thing or changed on it: that is to be seen, and not the chalk before it.
    mutating func uncover(since old: BoardPage?) {
        guard let shown = asDrawn, let old else { return }
        let was = Dictionary(old.layers.map { ($0.id, $0.lines) }) { a, _ in a }, now = Dictionary(layers.map { ($0.id, $0.lines) }) { a, _ in a }
        let left = shown.filter { was[$0] == now[$0] }
        if left.count != shown.count { asDrawn = left.isEmpty ? nil : left }
    }
    /// A thing became another one, a cat a dog: the dog has the chalk of the cat, and what was drawn to it now.
    mutating func inherit(_ own: Set<Int>) {
        let there = Set(layers.compactMap(\.id.step)), old = steps.filter { $0.drawn != nil && !there.contains($0.id) && !isGone($0) }
        guard !old.isEmpty else { return }
        let new = steps.indices.filter { own.contains(steps[$0].id) && steps[$0].on == nil && there.contains(steps[$0].id) }
        for s in old {
            if let i = new.first(where: { !s.name.isEmpty && steps[$0].name.lowercased() == s.name.lowercased() }) ?? (new.count == 1 ? new[0] : nil), let chalk = original(s.id) {
                steps[i].drawn = Original(lines: chalk + (original(steps[i].id) ?? []), box: room(of: i), faces: steps[i].faces)
            }
            // Nobody else gets it later.
            if let i = steps.firstIndex(where: { $0.id == s.id }) { steps[i].drawn = nil }
        }
    }
    mutating func showDrawing(_ id: LayerID, _ on: Bool) {
        guard !on || layers.first(where: { $0.id == id })?.hasDrawing == true else { return }
        var now = asDrawn ?? []
        if on { now.insert(id) } else { now.remove(id) }
        asDrawn = now.isEmpty ? nil : now
    }
    /// Which lines each of the new things was made of. Lines that touch each other are one drawing, and it belongs to the thing that lies most where it was drawn.
    /// `isSure`: more things are still to come, so only what plainly fits is given away.
    mutating func remember(_ lines: [HandLine], for new: [LayerID], isSure: Bool = false) {
        let things = layers.filter { new.contains($0.id) }, known = Set(things.compactMap { l in steps.first { $0.id == l.id.step }?.drawn }.flatMap(\.lines).map(\.id))
        guard !things.isEmpty else { return }
        var groups: [[HandLine]] = []
        for l in lines where l.points.count > 2 || HandShape.length(l.points) > 0.01 {
            let near = l.box.insetBy(dx: -0.012, dy: -0.012), way = HandShape.dense(l.points, step: 0.008)
            func touches(_ g: [HandLine]) -> Bool { g.contains { o in o.box.insetBy(dx: -0.012, dy: -0.012).intersects(near) && HandShape.dense(o.points, step: 0.008).contains { p in way.contains { hypot($0.x - p.x, $0.y - p.y) < 0.018 } } || o.box.contains(l.box) || l.box.contains(o.box) } }
            let own = groups.indices.filter { touches(groups[$0]) }, all = own.flatMap { groups[$0] } + [l]
            for i in own.reversed() { groups.remove(at: i) }
            groups.append(all)
        }
        var of: [Int: [HandLine]] = [:]
        for g in groups where !g.contains(where: { known.contains($0.id) }) {
            let b = HandLine.box(g)
            func fits(_ l: Layer) -> Double { let i = b.intersection(l.box), both = i.isNull ? 0 : i.width * i.height; return both / max(1e-6, b.width * b.height + l.box.width * l.box.height - both) - hypot(b.midX - l.box.midX, b.midY - l.box.midY) * 0.5 }
            if let best = things.max(by: { fits($0) < fits($1) }), fits(best) > (isSure ? 0.35 : -0.3), let id = best.id.step { of[id, default: []] += g }
        }
        for i in steps.indices { if let own = of[steps[i].id] { steps[i].drawn = Original(lines: (original(steps[i].id) ?? []) + own, box: room(of: i), faces: steps[i].faces) } }
    }
}

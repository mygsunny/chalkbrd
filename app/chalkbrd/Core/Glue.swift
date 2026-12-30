import CoreGraphics
import Foundation

/// Nothing of a living creature is left behind when it moves. Worked out for the stage alone, from what was drawn; the page itself stays as it is.
nonisolated extension BoardPage {
    /// 1. A creature is no cloth: the wind does not bend its trunk while its head and wings keep still. It goes up and down, or breathes, as a whole; who has legs stays on them.
    /// 2. What lies on a wing, a head or a leg belongs to it, also when nobody said so: the dots of a butterfly go with its wings. A row of dots over two wings becomes two rows.
    /// 3. Where a line lies on two wings and cannot be parted, those wings do not turn.
    func glued() -> BoardPage {
        var out = self, new = (steps.map(\.id).max() ?? 0) + 1
        var added: [Step] = []
        let replaced = Set(items.compactMap(\.replaces))
        var start: [Int: Int] = [:], n = 0
        for s in steps { start[s.id] = n; n += s.sketch.count }
        for (body, all) in Dictionary(grouping: steps.indices, by: { root(steps[$0]) }) {
            let lines = all.flatMap { steps[$0].sketch }
            let limbs = Set(lines.compactMap(\.limb)).filter { ![.cloth, .hair].contains($0.kind) }
            guard !limbs.isEmpty || lines.contains(where: { $0.face != nil }) else { continue }
            for i in all { if let a = steps[i].alive, a.bends { out.steps[i].alive = limbs.contains { $0.kind == .wing } && !limbs.contains { $0.kind == .leg } ? .float : .breathe } }
            // The filled parts of every limb, and of the trunk.
            var areas: [Limb: [[CGPoint]]] = [:]
            for l in lines where l.isArea && !l.isEraser { if let limb = l.limb, limbs.contains(limb) { areas[limb, default: []].append(l.outline) } }
            guard !areas.isEmpty else { continue }
            var locked: Set<Limb> = []
            for i in all { for (j, l) in steps[i].sketch.enumerated() {
                let number = (start[steps[i].id] ?? 0) + j
                guard l.limb == nil, l.face == nil, !l.isEraser, !l.isWriting, !l.isChart, l.replaces == nil, !replaced.contains(number) else { continue }
                let p = l.outline
                guard !p.isEmpty else { continue }
                /// On which limb each point lies. Near the place where a limb is fixed lies the trunk.
                let on = p.map { q in areas.first { limb, shapes in hypot(q.x - limb.pivot.x, q.y - limb.pivot.y) > 0.012 && shapes.contains { $0.holds(q, 0) } }?.key }
                let isNear = limbs.contains { limb in areas[limb] != nil && (p.contains { hypot($0.x - limb.pivot.x, $0.y - limb.pivot.y) < 0.014 } || l.isArea && p.holds(limb.pivot, 0)) }
                let counts = Dictionary(on.compactMap { $0 }.map { ($0, 1) }, uniquingKeysWith: +), most = counts.max { ($0.value, $0.key.number) < ($1.value, $1.key.number) }
                guard let most, !isNear else { continue }
                if most.value * 100 >= p.count * 85 { out.steps[i].sketch[j].limb = most.key; continue }
                let wings = counts.filter { $0.key.kind == .wing }
                // A filled shape over several wings is the trunk they are fixed to.
                guard !l.isArea, wings.count > 1, on.allSatisfy({ $0?.kind == .wing }) || wings.values.reduce(0, +) * 100 >= p.count * 60 else { continue }
                // A row of single dots is the same in two pieces.
                if case .line(let q, let tip, false, let smooth) = l.shape, l.paint?.manner == "dot", q.count == p.count {
                    // One between two wings goes with the nearer.
                    let whose = q.enumerated().map { k, c in on[k] ?? wings.keys.min { a, b in hypot(a.pivot.x - c.x, a.pivot.y - c.y) < hypot(b.pivot.x - c.x, b.pivot.y - c.y) }! }
                    for (k, limb) in wings.keys.sorted(by: { $0.number < $1.number }).enumerated() {
                        var piece = l
                        (piece.limb, piece.shape) = (limb, .line(zip(q, whose).filter { $0.1 == limb }.map(\.0), tip: tip, closed: false, smooth: smooth))
                        if k == 0 { out.steps[i].sketch[j] = piece } else { added.append(Step(id: new, sketch: [piece], tile: steps[i].tile, on: body, alive: nil)); new += 1 }
                    }
                } else { locked.formUnion(wings.keys) }
            } }
            if !locked.isEmpty { for i in all { for j in out.steps[i].sketch.indices where out.steps[i].sketch[j].limb.map(locked.contains) == true { out.steps[i].sketch[j].limb = nil } } }
        }
        // Behind all others: every line keeps its number.
        out.steps += added
        return out
    }
    /// The wings of those who have one on each side, seen from above or from the front: they open and close together, towards the body.
    var flapping: Set<Limb> {
        var out: Set<Limb> = []
        for (_, all) in Dictionary(grouping: steps, by: { root($0) }) {
            var boxes: [Limb: CGRect] = [:]
            for l in all.flatMap(\.sketch) where !l.isEraser { if let limb = l.limb, limb.kind == .wing { boxes[limb] = boxes[limb]?.union(l.bounds) ?? l.bounds } }
            guard boxes.count > 1 else { continue }
            let middle = boxes.keys.map(\.pivot.x).reduce(0, +) / Double(boxes.count)
            func side(_ l: Limb, _ b: CGRect) -> Int { abs(b.midX - middle) < b.width * 0.22 ? 0 : b.midX < middle ? -1 : 1 }
            let sides = boxes.map { side($0.key, $0.value) }
            if sides.contains(-1), sides.contains(1), !sides.contains(0) { out.formUnion(boxes.keys) }
        }
        return out
    }
}
nonisolated extension PadItem {
    /// Points of it: along a line, or around an area.
    var outline: [CGPoint] {
        switch shape {
        case .line(let p, _, let closed, let smooth): paint?.manner == "dot" ? p : smooth && p.count > 2 ? Brush.curve(p, closed: closed) : p
        case .box(let r, true): (0..<16).map { let w = Double($0) / 8 * .pi; return CGPoint(x: r.midX + r.width / 2 * cos(w), y: r.midY + r.height / 2 * sin(w)) }
        case .box(let r, false): [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        case .many(let r): r.area
        case .text: []
        }
    }
}

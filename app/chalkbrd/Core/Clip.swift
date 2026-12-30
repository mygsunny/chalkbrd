import CoreGraphics
import Foundation

/// Things that were copied: they can be put on the same page again, on another one, on another board, or into the other copy of the app.
nonisolated struct Clip: Codable, Equatable {
    static let kind = "com.chalkbrd.things"
    var steps: [Step] = [], photos: [Photo] = [], ink: [HandLine] = []
    /// From the back to the front.
    var order: [LayerID] = []
    var tilts: [LayerID: Double] = [:], asDrawn: Set<LayerID> = []
    /// The photos themselves, by the name of their file.
    var files: [UUID: Data] = [:]
    var style = DrawingStyle.finePen
    /// It is from the instructions on an empty page.
    var isGuide: Bool?
    var isEmpty: Bool { order.isEmpty }
}

extension BoardPage {
    /// Only what is seen of these things, without all that was wiped off or changed on the way there.
    func clip(_ ids: [LayerID]) -> Clip {
        let all = Set(ids), items = items, lines = lines
        var out = Clip()
        out.order = layers.map(\.id).filter(all.contains)
        for id in out.order {
            guard let root = id.step else { continue }
            for i in steps.indices where self.root(steps[i]) == root {
                var s = steps[i]
                s.sketch = lines[i].map { n in var item = items[n].mapped(1) { $0 }; item.isApart = true; return item }
                // The chalk goes along, and nothing is said again.
                (s.say, s.by, s.tile) = ("", nil, nil)
                if !s.sketch.isEmpty || s.id == root { out.steps.append(s) }
            }
        }
        out.photos = photos.filter { all.contains(.photo($0.id)) && $0.isPage != true }
        out.ink = (ink ?? []).filter { all.contains(.ink($0.onSheet)) }
        out.order.removeAll { id in id.photo.map { p in !out.photos.contains { $0.id == p } } ?? false }
        out.tilts = (tilts ?? [:]).filter { all.contains($0.key) }
        out.asDrawn = (asDrawn ?? []).intersection(all)
        return out
    }
    /// Put on this page in front of everything, each with a number of its own. Gives back what they are called here.
    mutating func paste(_ c: Clip, by: CGPoint, next: () -> Int) -> [LayerID] {
        var steps: [Int: Int] = [:], names: [LayerID: LayerID] = [:]
        for s in c.steps { steps[s.id] = next() }
        for id in c.order {
            if let s = id.step { names[id] = steps[s].map(LayerID.step) } else { names[id] = id.photo != nil ? .photo(UUID()) : .ink(UUID()) }
        }
        let before = layers.map(\.id)
        self.steps += c.steps.map { s in
            var s = s
            // A tail whose fox was not copied is a thing of its own.
            (s.id, s.on) = (steps[s.id]!, s.on.flatMap { steps[$0] })
            s.held = s.held.flatMap { h in steps[h.by].map { var h = h; h.by = $0; return h } }
            return s
        }
        photos += c.photos.compactMap { p in names[.photo(p.id)]?.photo.map { var q = p; (q.id, q.of) = ($0, p.file); return q } }
        var number = (ink ?? []).compactMap(\.number).max() ?? 0, numbers: [UUID: Int] = [:]
        let lines = c.ink.compactMap { l -> HandLine? in
            guard let sheet = names[.ink(l.onSheet)]?.ink else { return nil }
            if numbers[sheet] == nil { number += 1; numbers[sheet] = number }
            return HandLine(ink: l.ink, points: l.points, sheet: sheet, number: numbers[sheet])
        }
        if !lines.isEmpty { ink = (ink ?? []) + lines }
        let new = c.order.compactMap { names[$0] }
        if before + new != layers.map(\.id) { order = before + new }
        for (id, a) in c.tilts { if let n = names[id] { tilts = (tilts ?? [:]).merging([n: a]) { $1 } } }
        for id in c.asDrawn { if let n = names[id] { asDrawn = (asDrawn ?? []).union([n]) } }
        if by != .zero { transform(new, by: by) }
        // Each scene has its own things.
        if tiles != nil { for id in new { if let s = id.step, let m = layers.first(where: { $0.id == id })?.box.middle {
            var tile = tiles?.first { $0.box.contains(m) }?.id
            // On an empty place of the grid it begins a scene, or the next one would be drawn over it.
            if tile == nil, let cell = (1...Tile.rows).flatMap({ r in (1...Tile.columns).map { [$0, r, 1, 1] } }).min(by: { a, b in func far(_ c: [Int]) -> Double { let q = Tile.box(c[0], c[1]).middle; return hypot(q.x - m.x, q.y - m.y) }; return far(a) < far(b) }), let fresh = Tile(id: (tiles?.map(\.id).max() ?? 0) + 1, cell) {
                if let there = tiles?.first(where: { !$0.cells.isDisjoint(with: fresh.cells) }) { tile = there.id } else { tiles?.append(fresh); tile = fresh.id }
            }
            for i in self.steps.indices where root(self.steps[i]) == s { self.steps[i].tile = tile } } } }
        return new
    }
    /// How far aside a copy goes so that it does not lie exactly on what is there: a little further each time.
    func aside(_ c: Clip) -> CGPoint {
        let there = layers.map(\.box)
        var probe = BoardPage()
        (probe.steps, probe.photos, probe.ink) = (c.steps, c.photos, c.ink.isEmpty ? nil : c.ink)
        let own = probe.layers.map(\.box)
        for n in 0..<12 {
            let d = Double(n) * 0.03
            if !own.contains(where: { a in there.contains { b in abs(a.minX + d - b.minX) < 0.006 && abs(a.minY + d - b.minY) < 0.006 && abs(a.width - b.width) < 0.006 && abs(a.height - b.height) < 0.006 } }) { return CGPoint(x: d, y: d) }
        }
        return CGPoint(x: 0.03, y: 0.03)
    }
}

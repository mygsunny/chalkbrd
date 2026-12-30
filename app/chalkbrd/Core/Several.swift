import CoreGraphics
import Foundation

/// Several things that are picked at once: they are moved, made larger, turned and flipped as if they were one.
extension BoardPage {
    /// The box around all of them.
    func frame(_ ids: [LayerID]) -> CGRect { let ids = Set(ids); return layers.filter { ids.contains($0.id) }.reduce(CGRect.null) { $0.union($1.box) } }
    /// How much of what is seen of a thing has to lie in the rectangle: it only has to be touched by a little more than its edge.
    static let touched = 0.07
    /// What a rectangle that is drawn over the page takes hold of. Not a meadow or a sky that goes over the whole page, nor what is hidden.
    func things(in r: CGRect) -> [LayerID] {
        let items = items
        return layers.filter { l in
            guard !l.isHidden, l.box.insetBy(dx: -0.002, dy: -0.002).intersects(r), !isGround(l.id), l.id.photo.map({ p in photos.first { $0.id == p }?.isPage == true }) != true else { return false }
            if r.contains(l.box) { return true }
            // By what is drawn and not by its box: beside an arm that is stretched out there is nobody.
            let step = max(0.004, max(l.box.width, l.box.height) / 24)
            let points = l.id.photo != nil ? Self.grid(l.box) : (l.id.ink.map { byHand(.ink($0)) ?? [] } ?? (l.isAsDrawn ? l.id.step.flatMap { byHand(.drawn($0)) } : nil)).map { $0.flatMap { HandShape.dense($0.points, step: step) } } ?? l.lines.flatMap { Self.seen(items[$0], step: step) }
            return Double(points.count(where: r.contains)) >= max(1, Double(points.count) * Self.touched)
        }.map(\.id)
    }
    /// A meadow, a floor or a sky, on which one draws a rectangle as on bare paper. A train or a line of words may be as wide and is still a thing.
    func isGround(_ id: LayerID) -> Bool {
        guard isBackdrop(id), id.ink == nil, let l = layers.first(where: { $0.id == id }) else { return false }
        return l.box.maxY > Pad.height - 0.03 || l.box.minY < 0.03 || l.box.height > 0.35 || Self.isFar(l.name)
    }
    private func middle(_ id: LayerID) -> CGPoint? { layers.first { $0.id == id }?.box.middle }
    mutating func transform(_ ids: [LayerID], by: CGPoint, scale: Double = 1) {
        guard ids.count > 1 else { return ids.first.map { transform($0, by: by, scale: scale) } ?? () }
        let c = frame(ids).middle, boxes = layers.filter { Set(ids).contains($0.id) }.map(\.box), least = 0.03
        let k = min(12, max(0.08, max(scale, min(1, ids.contains { $0.photo != nil } ? photos.filter { p in ids.contains(.photo(p.id)) }.map { Photo.least / max(0.001, $0.box.width) }.max() ?? 0 : 0))))
        // As far as the one that comes to the edge first: a little of each stays on the page, and they keep their places to each other.
        func kept(_ v: Double, _ all: [(at: Double, half: Double)], _ long: Double) -> Double {
            let low = all.map { least - $0.half - $0.at }.max() ?? v, high = all.map { long - least + $0.half - $0.at }.min() ?? v
            return low > high ? v : min(max(v, low), high)
        }
        let x = kept(by.x, boxes.map { (c.x + ($0.midX - c.x) * k, $0.width * k / 2) }, 1), y = kept(by.y, boxes.map { (c.y + ($0.midY - c.y) * k, $0.height * k / 2) }, Pad.height)
        for id in ids { if let m = middle(id) { transform(id, by: CGPoint(x: (m.x - c.x) * (k - 1) + x, y: (m.y - c.y) * (k - 1) + y), scale: k, isFree: true) } }
    }
    mutating func turn(_ ids: [LayerID], by a: Double) {
        guard ids.count > 1 else { return ids.first.map { turn($0, by: a) } ?? () }
        let c = frame(ids).middle
        // Each around itself, and then to where it comes when all go round.
        for id in ids { if let m = middle(id) { turn(id, by: a); let q = m.turned(a, about: c); transform(id, by: CGPoint(x: q.x - m.x, y: q.y - m.y), isFree: true) } }
    }
    mutating func flip(_ ids: [LayerID], isUpsideDown: Bool = false) {
        guard ids.count > 1 else { return ids.first.map { flip($0, isUpsideDown: isUpsideDown) } ?? () }
        let c = frame(ids).middle
        for id in ids { if let m = middle(id) { flip(id, isUpsideDown: isUpsideDown); transform(id, by: isUpsideDown ? CGPoint(x: 0, y: 2 * (c.y - m.y)) : CGPoint(x: 2 * (c.x - m.x), y: 0), isFree: true) } }
    }
    /// Before or behind others, and among each other as they were. `to`: where one that is at the first place goes, of so many.
    mutating func arrange(_ ids: [LayerID], _ to: (Int, Int) -> Int) {
        let own = layers.map(\.id).filter(Set(ids).contains), isUp = to(1, 9) > 1, isFar = isUp ? to(1, 9) == 8 : to(7, 9) == 0
        for id in isUp == isFar ? own : own.reversed() {
            let all = layers.map(\.id)
            guard let i = all.firstIndex(of: id) else { continue }
            let n = min(all.count - 1, max(0, to(i, all.count)))
            // At the edge already: the others do not climb over it.
            if !isFar, own.contains(all[n]), all[n] != id { continue }
            arrange(id, to: n)
        }
    }
}

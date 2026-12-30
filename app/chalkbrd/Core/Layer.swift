import CoreGraphics
import Foundation

/// One thing on a page, such as the fox, the tree, the snow or a photo: it lies before or behind the others, and is moved, made larger, hidden or taken away as a whole.
nonisolated struct LayerID: Codable, Hashable {
    /// The step that drew it first, or the photo, or what was drawn by hand at one go.
    var step: Int?, photo: UUID?, ink: UUID?
    static func step(_ id: Int) -> LayerID { LayerID(step: id) }
    static func photo(_ id: UUID) -> LayerID { LayerID(photo: id) }
    static func ink(_ sheet: UUID) -> LayerID { LayerID(ink: sheet) }
}
nonisolated struct Layer: Equatable, Identifiable {
    var id: LayerID, name: String
    /// The lines of it that are seen, as the page counts them. None for a photo.
    var lines: [Int] = []
    var box: CGRect
    var isHidden = false
    /// It was made of a drawing by hand, and that is what is seen now.
    var hasDrawing = false, isAsDrawn = false
}

extension BoardPage {
    /// The step a step belongs to: what is added to the fox is on the layer of the fox.
    nonisolated func root(_ step: Step) -> Int { step.on ?? step.id }
    /// What there is, from the back to the front. A thing that nobody has put anywhere lies where it was drawn: photos at the back, the last thing in front.
    var layers: [Layer] { laid.layers }
    /// What was drawn by hand, each time the keys were held.
    var sheets: [(id: UUID, lines: [HandLine])] {
        var out: [(id: UUID, lines: [HandLine])] = []
        for l in ink ?? [] { if let i = out.firstIndex(where: { $0.id == l.onSheet }) { out[i].lines.append(l) } else { out.append((l.onSheet, [l])) } }
        return out
    }
    /// The drawings by hand that something else lies on. Those are painted among the things; all others lie on top of everything, where the chalk draws them.
    private func sunken(_ layers: [Layer]) -> Set<UUID> {
        guard ink != nil, let top = layers.lastIndex(where: { $0.id.ink == nil && !$0.isHidden }) else { return [] }
        return Set(layers[..<top].compactMap(\.id.ink))
    }
    /// The lines on top of everything, from the back to the front and without what is hidden; and those that lie below something.
    var inkOnTop: [HandLine] {
        guard let ink, order != nil || hidden != nil else { return ink ?? [] }
        let all = layers, away = sunken(all)
        return all.filter { !$0.isHidden }.compactMap(\.id.ink).filter { !away.contains($0) }.flatMap { s in ink.filter { $0.onSheet == s } }
    }
    var inkBelow: [HandLine] { guard let ink, order != nil else { return [] }; let away = sunken(layers); return ink.filter { away.contains($0.onSheet) } }
    /// `isMoved`: something far away was drawn late, and lies farther back than its turn.
    private var laid: (layers: [Layer], isMoved: Bool) {
        let items = items, lists = lines
        var out = photos.map { Layer(id: .photo($0.id), name: "Photo", box: $0.outer) }, at: [Int: Int] = [:]
        for (i, s) in steps.enumerated() where !lists[i].isEmpty {
            let box = lists[i].reduce(CGRect.null) { $0.union(Self.room(items[$1])) }, root = root(s)
            if let k = at[root] { out[k].lines += lists[i]; out[k].box = out[k].box.union(box); if out[k].name.isEmpty { out[k].name = s.name } } else {
                at[root] = out.count
                out.append(Layer(id: .step(root), name: s.name, lines: lists[i], box: box))
            }
        }
        for i in out.indices { if let id = out[i].id.step, let d = steps.first(where: { $0.id == id })?.drawn, !d.lines.isEmpty { out[i].hasDrawing = true; if asDrawn?.contains(out[i].id) == true { (out[i].isAsDrawn, out[i].box) = (true, HandLine.box(original(id) ?? d.lines)) } } }
        out += sheets.map { s in Layer(id: .ink(s.id), name: s.lines[0].number.map { "Drawing \($0)" } ?? "Drawing", box: s.lines.reduce(CGRect.null) { $0.union($1.box) }.insetBy(dx: -HandLine.width / 2, dy: -HandLine.width / 2)) }
        if let order {
            let place = Dictionary(order.enumerated().map { ($0.element, $0.offset) }) { a, _ in a }
            // What came since lies in front.
            out = out.enumerated().sorted { (place[$0.element.id] ?? order.count + $0.offset, $0.offset) < (place[$1.element.id] ?? order.count + $1.offset, $1.offset) }.map(\.element)
        }
        if let hidden { for i in out.indices where hidden.contains(out[i].id) { out[i].isHidden = true } }
        let isMoved = farBehind(&out, items)
        return (out, isMoved)
    }
    /// Clouds, the sun, a mountain: what is far away never lies before a face, also when it was drawn last and the dog only runs into it later. Not what somebody has put in its place.
    private func farBehind(_ all: inout [Layer], _ items: [PadItem]) -> Bool {
        guard steps.contains(where: { Self.isFar($0.name) }) else { return false }
        let placed = Set(order ?? [])
        /// Who has a face or a head, and where that is.
        var heads: [Int: CGRect] = [:]
        for s in steps { for l in s.sketch where l.face != nil || l.limb?.kind == .head { heads[root(s)] = (heads[root(s)] ?? .null).union(l.bounds) } }
        guard !heads.isEmpty else { return false }
        func tile(_ l: Layer) -> Int? { steps.first { $0.id == l.id.step }?.tile }
        var isMoved = false
        for far in all where !placed.contains(far.id) && Self.isFar(far.name) && far.id.step.map({ heads[$0] == nil }) == true {
            guard let now = all.firstIndex(where: { $0.id == far.id }) else { continue }
            let own = far.lines.map { items[$0].bounds }, there = tile(far)
            let to = all[..<now].firstIndex { l in
                guard let head = l.id.step.flatMap({ heads[$0] }), tile(l) == there else { return false }
                // Somebody sits in a cloud: it covers the legs, not the face, and that was meant.
                return own.contains { $0.intersects(head) } || !l.lines.contains { i in own.contains { $0.intersects(items[i].bounds) } }
            }
            if let to { all.insert(all.remove(at: now), at: to); isMoved = true }
        }
        return isMoved
    }
    /// By the last word of its name: a cloud and the crescent moon, but no cloud of dust and no reflection of the moon.
    static func isFar(_ name: String) -> Bool {
        let words = name.lowercased().split { !$0.isLetter }.map(String.init)
        if let last = words.last, ["cloud", "clouds", "sun", "moon", "sky", "rainbow", "mountain", "mountains"].contains(last) { return Set(words).isDisjoint(with: ["dust", "smoke", "steam", "thought", "speech", "toy", "paper"]) }
        return ["云", "雲", "太阳", "太陽", "月亮", "天空", "彩虹", "山"].contains { name.hasSuffix($0) }
    }
    /// The room a line takes, of words also how wide they are.
    static func room(_ item: PadItem) -> CGRect {
        guard case .text(let at, let centred, let big) = item.shape else { return item.bounds }
        let w = item.measured ?? Double(Pad.width(item.text, Pad.font(big, item)) / Pad.wide), h = Double(Pad.font(big, item) / Pad.wide) * 1.4
        return CGRect(x: at.x - (centred ? w / 2 : 0), y: at.y - h / 2, width: w, height: h).turned(item.turn, about: at)
    }

    /// What is drawn, one on top of the other.
    enum Piece: Hashable { case line(Int), photo(UUID), ink(UUID), drawn(Int) }
    var pieces: [Piece] {
        var natural = photos.map { Piece.photo($0.id) } + Pad.order(items).map(Piece.line)
        if gone != nil {
            let away = steps.flatMap { s in let isAway = isGone(s); return s.sketch.map { _ in isAway } }, base = Pad.layers(items)
            natural.removeAll { if case .line(let i) = $0 { away[base[i]] } else { false } }
        }
        guard order != nil || hidden != nil || asDrawn != nil || steps.contains(where: { Self.isFar($0.name) }) else { return natural }
        let (layers, isMoved) = laid
        guard order != nil || hidden != nil || asDrawn != nil || isMoved else { return natural }
        natural += sunken(layers).map(Piece.ink)
        let items = items, below = Pad.layers(items)
        var rank: [Piece: Int] = [:], away: Set<Piece> = []
        for (n, l) in layers.enumerated() {
            let own = l.id.photo.map { [Piece.photo($0)] } ?? l.id.ink.map { [Piece.ink($0)] } ?? l.lines.map(Piece.line)
            for p in own { rank[p] = n; if l.isHidden || l.isAsDrawn { away.insert(p) } }
            if l.isAsDrawn, !l.isHidden, let id = l.id.step { natural.append(.drawn(id)); rank[.drawn(id)] = n }
        }
        // What is wiped off just now goes where the thing was that it belongs to.
        let owner = steps.flatMap { s in s.sketch.map { _ in root(s) } }, place = Dictionary(layers.enumerated().compactMap { n, l in l.id.step.map { ($0, n) } }) { a, _ in a }
        func key(_ p: Piece) -> (Int, Int, Int, Int) {
            switch p {
            case .photo, .ink, .drawn: (rank[p] ?? 0, 0, 0, 0)
            case .line(let i): (rank[p] ?? place[owner[below[i]]] ?? layers.count, items[i].isWriting ? 1 : 0, below[i], i)
            }
        }
        return natural.filter { !away.contains($0) }.map { ($0, key($0)) }.sorted { $0.1 < $1.1 }.map(\.0)
    }

    // MARK: Changes by hand, or asked for

    /// `to`: its place from the back, 0 is the lowest.
    mutating func arrange(_ id: LayerID, to place: Int) {
        var all = layers.map(\.id)
        guard let i = all.firstIndex(of: id) else { return }
        all.remove(at: i)
        all.insert(id, at: min(all.count, max(0, place)))
        order = all
    }
    mutating func setHidden(_ id: LayerID, _ on: Bool) {
        var now = hidden ?? []
        if on { now.insert(id) } else { now.remove(id) }
        hidden = now.isEmpty ? nil : now
    }
    /// Moved by so much and made so many times as large, around its middle. It stays on the page with at least a corner.
    /// `isFree`: one of several, for all of which the limits were worked out together.
    mutating func transform(_ id: LayerID, by: CGPoint, scale: Double = 1, isFree: Bool = false) {
        guard let layer = layers.first(where: { $0.id == id }), by.x.isFinite, by.y.isFinite, scale.isFinite, scale > 0 else { return }
        if let p = id.photo {
            guard let k = photos.firstIndex(where: { $0.id == p }) else { return }
            let b = photos[k].box, w = b.width * scale, h = b.height * scale
            let to = CGRect(x: b.midX - w / 2 + by.x, y: b.midY - h / 2 + by.y, width: w, height: h)
            if isFree { photos[k].box = to } else { photos[k].fit(to) }
            return
        }
        let b = layer.box, k = min(12, max(0.08, scale)), c = CGPoint(x: b.midX, y: b.midY), w = b.width * k / 2, h = b.height * k / 2, least = 0.03
        let to = isFree ? CGPoint(x: c.x + by.x, y: c.y + by.y) : CGPoint(x: min(max(c.x + by.x, least - w), 1 - least + w), y: min(max(c.y + by.y, least - h), Pad.height - least + h)), own = Set(layer.lines)
        // Words that were put aside so that they can be read grow from where they are seen.
        let items = items, frames = k != 1 && own.contains(where: { items[$0].size == nil && !items[$0].isChart && !items[$0].text.isEmpty }) ? Pad.frames(items, width: Pad.wide) : []
        var n = 0
        for i in steps.indices { for j in steps[i].sketch.indices {
            if own.contains(n) {
                let item = steps[i].sketch[j], isSized = k != 1 && item.size == nil && !item.isChart && !item.text.isEmpty, old = isSized && item.turn == nil && frames.indices.contains(n) ? item.laid(frames[n]) : item
                steps[i].sketch[j] = old.mapped(k, keepsTrace: true) { CGPoint(x: to.x + ($0.x - c.x) * k, y: to.y + ($0.y - c.y) * k) }
                // Words grow with it.
                if isSized { steps[i].sketch[j].size = k }
            }
            n += 1
        } }
        if let s = id.ink { for i in (ink ?? []).indices where ink![i].onSheet == s { ink![i].points = ink![i].points.map { CGPoint(x: to.x + ($0.x - c.x) * k, y: to.y + ($0.y - c.y) * k) } } }
        // A scene's thing that was put on another tile belongs to that scene.
        if let tiles, let tile = tiles.first(where: { $0.box.contains(to) }) { for i in steps.indices where id.step == root(steps[i]) { steps[i].tile = tile.id } }
    }
    /// So many times as large, standing where it stands: a tree grows up and to both sides, and its foot stays in the ground. As large as the page has room for.
    mutating func grow(_ id: LayerID, _ k: Double) {
        guard let b = layers.first(where: { $0.id == id })?.box, k > 0 else { return }
        // What grows over the edges would only be seen in part.
        let k = k > 1 ? max(1, min(k, 0.98 / max(0.01, b.width), max(b.maxY - 0.01, b.height) / max(0.01, b.height))) : k, w = b.width * k
        let x = k > 1 ? min(max(b.midX, w / 2 + 0.005), max(w / 2 + 0.005, 0.995 - w / 2)) : b.midX
        transform(id, by: CGPoint(x: x - b.midX, y: -(k - 1) * b.height / 2), scale: k)
    }
    mutating func remove(_ id: LayerID) {
        if let p = id.photo { photos.removeAll { $0.id == p }; return }
        if let s = id.ink { let left = (ink ?? []).filter { $0.onSheet != s }; ink = left.isEmpty ? nil : left; setHidden(id, false); return }
        guard id.step != nil, layers.contains(where: { $0.id == id }) else { return }
        // Kept, but seen nowhere: the numbers of all other lines stay.
        gone = (gone ?? []).union(steps.filter { root($0) == id.step }.map { LayerID.step($0.id) } + [id])
        freeTiles(keeping: nil)
    }
    /// A new step finds its layer: more of a thing that is there is on the layer of that thing; a thing that is drawn anew takes the place of the old one.
    mutating func settle(_ step: Int, was old: [Layer]) {
        guard let i = steps.firstIndex(where: { $0.id == step }), !steps[i].name.isEmpty, let mine = layers.first(where: { $0.id == .step(step) }) else { return }
        let name = steps[i].name.lowercased(), tile = steps[i].tile, now = Set(layers.map(\.id))
        let same = old.filter { l in l.name.lowercased() == name && l.id.step.flatMap { s in steps.first { $0.id == s } }?.tile == tile }
        if let gone = same.last(where: { !now.contains($0.id) }) { order = old.map { $0.id == gone.id ? .step(step) : $0.id }; return }
        // Beside it, it is another one of its kind, such as a second mouse.
        if let there = same.last(where: { now.contains($0.id) && (Self.lies(mine.box, on: $0.box) || completes(steps[i], mine.box, $0)) }) { steps[i].on = there.id.step }
    }
    /// Somebody who is drawn in several steps, the body and then the head, is one thing: what touches it and is what it still lacks belongs to it. Whoever is
    /// whole already gets nothing more this way: beside it a second one of its kind is begun.
    private func completes(_ part: Step, _ box: CGRect, _ there: Layer) -> Bool {
        func kinds(_ all: [Step]) -> (head: Bool, body: Bool) {
            let own = all.flatMap(\.sketch)
            return (own.contains { $0.limb?.kind == .head || $0.face != nil }, own.contains { [.arm, .leg, .tail, .wing].contains($0.limb?.kind) })
        }
        let new = kinds([part]), old = kinds(steps.filter { $0.id != part.id && root($0) == there.id.step })
        guard new.head != new.body, old.head != old.body, new.head != old.head else { return false }
        return box.insetBy(dx: -0.015, dy: -0.015).intersects(there.box.insetBy(dx: -0.015, dy: -0.015))
    }
    /// Boards from before that rule: a head that was a thing of its own, and could be dragged off its body, goes back to it.
    mutating func mend() {
        for i in steps.indices where steps[i].on == nil && !steps[i].name.isEmpty && !steps.contains(where: { $0.on == steps[i].id }) {
            let all = layers, name = steps[i].name.lowercased()
            guard let mine = all.first(where: { $0.id == .step(steps[i].id) }) else { continue }
            let there = all.last { l in l.id != mine.id && l.name.lowercased() == name && l.id.step.map { s in s < steps[i].id && steps.first { $0.id == s }?.tile == steps[i].tile } == true && completes(steps[i], mine.box, l) }
            if let there { steps[i].on = there.id.step }
        }
    }
    private static func lies(_ a: CGRect, on b: CGRect) -> Bool { let i = a.intersection(b.insetBy(dx: -0.01, dy: -0.01)); return !i.isNull && i.width * i.height > max(0.0001, a.width * a.height) * 0.5 }

    // MARK: Under the pointer

    /// The topmost thing at this place. Snow or grass strewn over everything is only taken where nothing else is.
    func layer(at p: CGPoint) -> LayerID? {
        let all = layers.filter { !$0.isHidden }, items = items
        for thin in [false, true] { for l in all.reversed() {
            // A painted page is no thing on a page: it is not picked, moved or taken away by a click.
            if let id = l.id.photo { if !thin, l.box.contains(p), photos.first(where: { $0.id == id })?.isPage != true { return l.id }; continue }
            if let lines = l.id.ink.flatMap({ byHand(.ink($0)) }) ?? (l.isAsDrawn ? l.id.step.flatMap { byHand(.drawn($0)) } : nil) { if !thin, lines.contains(where: { Self.hits(PadItem(shape: .line($0.points, tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false), p, thin: false) }) { return l.id }; continue }
            if l.box.insetBy(dx: -0.015, dy: -0.015).contains(p), l.lines.contains(where: { Self.hits(items[$0], p, thin: thin) }) { return l.id }
        } }
        return nil
    }
    /// What the mouse takes hold of here: what is drawn there, else the smallest thing whose border goes round the place, also where one sees through it.
    /// What goes over the whole page, such as a meadow, only when there is nothing else. `margin`: how far the border lies outside.
    func thing(at p: CGPoint, margin: Double = 0) -> LayerID? {
        let exact = layer(at: p)
        if let exact, !isBackdrop(exact) { return exact }
        func size(_ l: Layer) -> Double { l.box.width * l.box.height }
        return layers.filter { l in !l.isHidden && !isBackdrop(l.id) && !(l.id.photo.map { id in photos.first { $0.id == id }?.isPage == true } ?? false) && l.box.insetBy(dx: -margin, dy: -margin).contains(p) }.min { size($0) < size($1) }?.id ?? exact
    }
    /// What is dragged from here: the picked thing from anywhere inside its border.
    func handle(at p: CGPoint, picked: LayerID?, margin: Double = 0) -> LayerID? {
        if let picked, !isBackdrop(picked), let l = layers.first(where: { $0.id == picked }), !l.isHidden, l.box.insetBy(dx: -margin, dy: -margin).contains(p) { return picked }
        return thing(at: p, margin: margin)
    }
    private static func hits(_ item: PadItem, _ p: CGPoint, thin: Bool) -> Bool {
        let near = 0.012
        if let a = item.turn { return hits(item.level, p.turned(-a, about: item.hub), thin: thin) }
        switch item.shape {
        case .text: return !thin && room(item).insetBy(dx: -near, dy: -near).contains(p)
        case .box(let r, let round):
            guard !thin, r.insetBy(dx: -near / 2, dy: -near / 2).contains(p) else { return false }
            return !round || pow((p.x - r.midX) / max(0.001, r.width / 2 + near / 2), 2) + pow((p.y - r.midY) / max(0.001, r.height / 2 + near / 2), 2) <= 1
        case .many(let r): return thin && r.bounds.contains(p) && Repeat.holds(r.area, p)
        case .line(let path, _, let closed, let smooth):
            guard !thin else { return false }
            let way = smooth && path.count > 2 ? Brush.curve(path, closed: closed) : closed ? path + path.prefix(1) : path
            if closed, Repeat.holds(way, p) { return true }
            return zip(way, way.dropFirst()).contains { a, b in
                let d = CGPoint(x: b.x - a.x, y: b.y - a.y), l = d.x * d.x + d.y * d.y, t = l == 0 ? 0 : min(1, max(0, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / l))
                return hypot(p.x - a.x - t * d.x, p.y - a.y - t * d.y) < near
            }
        }
    }
    /// Only this thing, on a page of its own size: for its picture in the list.
    func only(_ id: LayerID) -> BoardPage {
        var out = self
        out.tiles = nil
        (out.title, out.guideKeys) = ("", nil)
        out.hidden = Set(layers.map(\.id)).subtracting([id])
        return out
    }
}

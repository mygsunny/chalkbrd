import CoreGraphics
import Foundation

/// One thing drawn on a page, such as a castle, with the sentence that is said while it is drawn.
nonisolated struct Step: Codable, Equatable, Identifiable {
    /// Its number on the whole board. It never comes again, also not after an undo.
    var id: Int
    var name = "", say = ""
    var sketch: [PadItem] = []
    /// The scene of a storyboard it belongs to.
    var tile: Int?
    /// The step whose thing it adds to. Nil: it is a thing of its own.
    var on: Int?
    /// How it moves by itself, and which way it looks.
    var alive: Alive?, faces: Faces?
    /// How it sounds when it speaks; and who says its sentence, by the first step of that one. Nil: the one who tells the story.
    var tone: Timbre?, by: Int?
    /// How dark it has become since it was drawn, from 0 to 1: the hills after the sun has set.
    var shade: Double?
    /// Of a thing: who has it in the hand.
    var held: Grasp?
    /// The chalk it was made of.
    var drawn: Original?
    var isSeated: Bool { sketch.contains { $0.seated?.rest.isSeated == true } }
}

/// One scene of a storyboard: which tiles of the page it takes, counted from 1, three across and two down.
nonisolated struct Tile: Codable, Equatable, Identifiable {
    var id: Int
    var column: Int, row: Int, across = 1, down = 1
    /// A scene at night is dark in its own tile, and the page around it stays as it is.
    var paper: PaperTone?
    static let columns = 3, rows = 2, gap = 0.015, edge = 0.02
    /// The whole grid lies below the title.
    private static var cell: CGSize { CGSize(width: (1 - 2 * edge - Double(columns - 1) * gap) / Double(columns), height: (Pad.height - Pad.head - 0.012 - edge - Double(rows - 1) * gap) / Double(rows)) }
    static func box(_ column: Int, _ row: Int, _ across: Int = 1, _ down: Int = 1) -> CGRect {
        CGRect(x: edge + Double(column - 1) * (cell.width + gap), y: Pad.head + 0.012 + Double(row - 1) * (cell.height + gap), width: Double(across) * cell.width + Double(across - 1) * gap, height: Double(down) * cell.height + Double(down - 1) * gap)
    }
    var box: CGRect { Self.box(column, row, across, down) }
    var cells: Set<Int> { Set((row..<row + down).flatMap { r in (column..<column + across).map { (r - 1) * Self.columns + $0 } }) }
    var at: [Int] { [column, row, across, down] }
    /// What was asked for, kept on the grid. Nil when it is no place at all.
    init?(id: Int, _ at: [Int]) {
        guard at.count == 4, at.allSatisfy({ $0 > 0 }), at[0] <= Self.columns, at[1] <= Self.rows else { return nil }
        (self.id, column, row, across, down, paper) = (id, at[0], at[1], min(at[2], Self.columns + 1 - at[0]), min(at[3], Self.rows + 1 - at[1]), nil)
    }
    /// The place nearest to what was wanted that nothing lies on: the same size elsewhere, or else smaller. Nil when the page is full.
    static func free(_ wanted: Tile, beside others: [Tile]) -> Tile? {
        let taken = others.filter { $0.id != wanted.id }.reduce(into: Set<Int>()) { $0.formUnion($1.cells) }
        if taken.isDisjoint(with: wanted.cells) { return wanted }
        let sizes = [(wanted.across, wanted.down), (wanted.across, 1), (1, wanted.down), (1, 1)]
        for (a, d) in sizes { for r in 1...(rows + 1 - d) { for c in 1...(columns + 1 - a) { if let t = Tile(id: wanted.id, [c, r, a, d]), taken.isDisjoint(with: t.cells) { return t } } } }
        return nil
    }
}

/// A picture somebody put on a page. The file lies beside the board; only where it is on the page is kept here.
nonisolated struct Photo: Codable, Equatable, Identifiable {
    var id = UUID()
    /// In the places of the page, 0 to 1 across and to `Pad.height` down.
    var box: CGRect
    /// The words that were read on it, for the AI.
    var words = ""
    /// Of a copy on a later page: the photo it shows. The file is there once.
    var of: UUID?
    /// A painted page: it is the page, and no print that lies on it.
    var isPage: Bool?
    /// How far it is turned around its middle, clockwise, in radians, and whether it is seen in a mirror.
    var turn: Double?, isFlipped: Bool?
    var file: UUID { of ?? id }
    /// Smaller than this it could not be taken hold of.
    static let least = 0.06
    /// Where a new one goes: on the left of an empty page, as large as fits below the title; in what room there is otherwise.
    static func place(width: Double, height: Double, on page: BoardPage) -> CGRect {
        // Clear of the title and of the place where the bar comes up.
        let k = max(0.01, height) / max(1, width), room = Pad.height - Pad.head - 0.08, isFree = page.isEmpty
        var w = isFree ? 0.44 : 0.3
        if w * k > (isFree ? room : room * 0.6) { w = (isFree ? room : room * 0.6) / k }
        w = max(least, min(0.9, w))
        let taken = page.steps.flatMap(\.sketch).filter { !$0.isEraser }.map(\.bounds) + page.photos.map(\.box)
        let spots = [0.03, 0.97 - w].flatMap { x in [Pad.head + 0.02, Pad.height - 0.06 - w * k].map { CGRect(x: x, y: $0, width: w, height: w * k) } }
        func covered(_ r: CGRect) -> Double { taken.reduce(0) { let i = $1.insetBy(dx: -0.002, dy: -0.002).intersection(r); return $0 + (i.isNull ? 0 : i.width * i.height) } }
        return spots.min { covered($0) < covered($1) }!
    }
    /// Kept on the page, and large enough.
    static func fitted(_ r: CGRect) -> CGRect {
        let k = r.height / max(0.0001, r.width)
        var w = min(1, max(least, r.width))
        if w * k > Pad.height { w = Pad.height / k }
        let h = w * k
        return CGRect(x: min(max(0, r.minX), 1 - w), y: min(max(0, r.minY), Pad.height - h), width: w, height: h)
    }
}

nonisolated struct BoardPage: Codable, Equatable, Identifiable {
    var id = UUID()
    var title = ""
    var steps: [Step] = [], photos: [Photo] = []
    /// A storyboard: the page is a grid, and each scene takes one tile or more. Nil: one large picture.
    var tiles: [Tile]?
    var isStoryboard: Bool { tiles != nil }
    /// What the page is made of as long as nothing drawn on it says otherwise. Nil: the cream paper.
    var base: PaperTone?
    /// The page that shows what can be done. It is there as long as nothing of one's own is, and is never kept.
    var isDemo: Bool?
    /// It has nothing on it, and shows what can be done: which instructions these are. Never kept.
    var guide: String?
    /// The keys on it, which are no things: nobody moves them.
    var guideKeys: [GuideLook.Cap]?
    /// What lies behind what, from the back, when somebody has put it so; and what is not shown.
    var order: [LayerID]?, hidden: Set<LayerID>?
    /// What somebody took away. It is kept with the page and not among the strokes: there it had to wait for the pen, and an answer that was written just then put the thing back.
    var gone: Set<LayerID>?
    /// Each step of it is named, as what lies close together is glued to one thing while it moves.
    func isGone(_ s: Step) -> Bool { gone.map { $0.contains(.step(s.id)) || $0.contains(.step(root(s))) } ?? false }
    /// Things of which the chalk is seen that they were made of.
    var asDrawn: Set<LayerID>?
    /// How far things are turned from how they were first drawn, clockwise, in radians.
    var tilts: [LayerID: Double]?
    /// What happened on it last.
    var film: Film?
    /// It was painted as a picture that lives.
    var painted: Painted?
    /// What somebody drew on it by hand and nothing was made of yet.
    var ink: [HandLine]?
    var items: [PadItem] { steps.flatMap(\.sketch) }
    var isEmpty: Bool { isGuide || steps.allSatisfy { $0.sketch.isEmpty } && photos.isEmpty && ink == nil }
    /// Something on it was not wiped off.
    var isSeen: Bool { !isGuide && (!photos.isEmpty || ink != nil || lines.contains { !$0.isEmpty }) }
    /// The paper of the page itself; a style may bring another.
    var paper: PaperTone { Pad.paper(items, base: base) }
    /// The paper below each step, by its number, where that is not the paper of the page.
    func papers(_ style: DrawingStyle) -> [Int: PaperTone] {
        guard style.paper == nil, let tiles, tiles.contains(where: { $0.paper != nil }) else { return [:] }
        let dark = Dictionary(uniqueKeysWithValues: tiles.compactMap { t in t.paper.map { (t.id, $0) } })
        return Dictionary(steps.compactMap { s in s.tile.flatMap { dark[$0] }.map { (s.id, $0) } }) { $1 }
    }
    /// Scenes that everything was wiped off have no tile any more. `keeping`: the one that is being drawn on.
    mutating func freeTiles(keeping id: Int?) {
        guard tiles != nil else { return }
        let lines = lines, used = Set(steps.indices.filter { !lines[$0].isEmpty }.compactMap { steps[$0].tile })
        tiles?.removeAll { $0.id != id && !used.contains($0.id) }
    }
    /// The tile a filled shape of a scene is cut to: a sky or a floor that runs a little over the edge. What goes over it by far is meant to.
    func cut(_ item: PadItem, tile id: Int?) -> CGRect? {
        guard let id, item.isArea || { if case .many = item.shape { true } else { false } }(), let box = tiles?.first(where: { $0.id == id })?.box else { return nil }
        let b = item.bounds, over = max(box.minX - b.minX, box.minY - b.minY, b.maxX - box.maxX, b.maxY - box.maxY)
        return over > -0.01 && over < 0.045 ? box : nil
    }
    /// The same page as one of its own.
    var copy: BoardPage { var out = bare; (out.id, out.isDemo) = (UUID(), nil); return out }

    /// The numbers of the lines of each step that are still there. What was moved or recoloured stays with the step that drew it.
    var lines: [[Int]] {
        let items = items, gone = Pad.replaced(items), layers = Pad.layers(items), owner = steps.enumerated().flatMap { i, s in s.sketch.map { _ in i } }
        var out = steps.map { _ in [Int]() }
        for i in items.indices.sorted(by: { (layers[$0], $0) < (layers[$1], $1) }) where gone[i] == nil && !items[i].isEraser { out[owner[layers[i]]].append(i) }
        if gone != nil { for i in steps.indices where isGone(steps[i]) { out[i] = [] } }
        return out
    }
    private func box(_ lines: [Int], _ items: [PadItem]) -> CGRect { lines.dropFirst().reduce(items[lines[0]].bounds) { $0.union(items[$1].bounds) } }

    // MARK: In words, for the AI

    static let longest = 9_000
    /// The page that is drawn on: every step with its number, its name and where it is, and its lines, numbered as the page counts them.
    /// `photoWords`: the words on its photos may go along.
    /// `isWhole`: of a page with hundreds of lines each thing is told of as a whole, and only simple ones line by line. A line that is not told of would be guessed at.
    @MainActor func told(_ number: Int, photoWords: Bool = true, isWhole: Bool = false) -> String {
        if isWhole { return told(number, most: Int.max, photoWords, isWhole: true) }
        // A very full page is told with fewer plain lines, never without a step.
        var out = ""
        for most in [Int.max, 10, 4, 0] { out = told(number, most: most, photoWords); if out.count <= Self.longest { break } }
        return out
    }
    @MainActor private func told(_ number: Int, most: Int, _ photoWords: Bool, isWhole: Bool = false) -> String {
        let items = items
        var out = ["PAGE \(number) \"\(title)\"\(paper == .night ? " on NIGHT paper" : ""):" + (isEmpty ? " empty" : "")]
        for p in photos { out.append(Self.told(p, words: photoWords)) }
        if let tiles {
            let free = (1...Tile.rows).flatMap { r in (1...Tile.columns).map { ($0, r) } }.filter { c, r in !tiles.contains { $0.cells.contains((r - 1) * Tile.columns + c) } }
            out.append("STORYBOARD. " + (tiles.isEmpty ? "No tile is used yet." : tiles.map { "TILE \($0.id)\($0.paper == .night ? " (NIGHT)" : "") takes \($0.at) in \(PadItem.corners($0.box))" }.joined(separator: "; ") + ".") + " FREE: " + (free.isEmpty ? "none" : free.map { "[\($0.0),\($0.1)] in \(PadItem.corners(Tile.box($0.0, $0.1)))" }.joined(separator: ", ")) + ".")
        }
        for (i, lines) in lines.enumerated() where !lines.isEmpty {
            let isPlain = isWhole && (lines.count > 12 || lines.contains { items[$0].limb != nil })
            let inks = lines.map { isPlain ? items[$0].hue : items[$0].ink }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            out.append("STEP \(i + 1) \"\(steps[i].name)\"\(steps[i].tile.map { " of TILE \($0)" } ?? "")\(steps[i].faces.map { $0 == .front ? "" : " facing \($0.rawValue)" } ?? "")\(steps[i].tone.map { " voice \($0.rawValue)" } ?? "")\(steps[i].alive.map { $0 == .still ? "" : " live \($0.rawValue)" } ?? "")\(steps[i].isSeated ? " sitting" : "")\(steps[i].held.flatMap { h in steps.firstIndex { $0.id == h.by } }.map { " held by step \($0 + 1)" } ?? "")\(isPlain ? "" : " " + Self.ranges(lines)) in \(PadItem.corners(box(lines, items))) \(inks.prefix(isPlain ? 6 : 99).joined(separator: ", "))\(isPlain ? ". Changed only as a whole" : ":")")
            if isPlain { continue }
            var left = most, more = 0
            for n in lines {
                guard let line = items[n].described else { continue }
                let isPlain = if case .line(_, _, let closed, _) = items[n].shape { !closed || most == 0 } else { items[n].text.isEmpty && most == 0 }
                if isPlain, items[n].chart == nil { if left == 0 { more += 1; continue }; left -= 1 }
                out.append("#\(n) \(line)")
            }
            if more > 0 { out.append("and \(more) more lines") }
        }
        // From the back to the front, when that is not simply the order of the steps.
        if order != nil || hidden != nil { out.append("LAYERS from back to front: " + layers.filter { $0.id.ink == nil }.map { l in (l.id.step.flatMap { s in steps.firstIndex { $0.id == s } }.map { "step \($0 + 1)" } ?? "photo") + (l.isHidden ? " (hidden)" : "") }.joined(separator: ", ")) }
        return out.joined(separator: "\n")
    }
    /// A page that is not drawn on: what is on it, so that it can be carried over.
    func short(_ number: Int) -> String {
        let items = items, names = lines.enumerated().filter { !$0.element.isEmpty }.map { "\($0.offset + 1) \"\(steps[$0.offset].name)\" \(PadItem.corners(box($0.element, items)))" }
        return "PAGE \(number) \"\(title)\": " + (photos.map { Self.told($0, words: false) } + (names.isEmpty ? [] : ["steps " + names.joined(separator: ", ")])).joined(separator: "; ") + (isEmpty ? "empty" : "")
    }
    private static func told(_ p: Photo, words: Bool) -> String { "REFERENCE PHOTO in \(PadItem.corners(p.box))" + (!words || p.words.isEmpty ? "" : ", words on it: \(p.words.prefix(300))") + (p.turn.map { ", turned \(Int(($0 * 180 / .pi).rounded())) degrees clockwise" } ?? "") }
    /// "#4-#11, #20".
    static func ranges(_ numbers: [Int]) -> String {
        var runs: [(Int, Int)] = []
        for n in numbers.sorted() { if let last = runs.last, last.1 == n - 1 { runs[runs.count - 1].1 = n } else { runs.append((n, n)) } }
        return runs.map { $0 == $1 ? "#\($0)" : "#\($0)-#\($1)" }.joined(separator: ", ")
    }

    /// Without these steps. The numbers by which lines name each other go on being right.
    func without(_ gone: Set<Int>) -> BoardPage {
        guard steps.contains(where: { gone.contains($0.id) }) else { return self }
        var out = self, to: [Int?] = [], n = 0
        for s in steps { for _ in s.sketch { if gone.contains(s.id) { to.append(nil) } else { to.append(n); n += 1 } } }
        func new(_ i: Int) -> Int? { to.indices.contains(i) ? to[i] : nil }
        out.steps = steps.compactMap { s in
            guard !gone.contains(s.id) else { return nil }
            var s = s
            for i in s.sketch.indices {
                if let e = s.sketch[i].erases { s.sketch[i].erases = e.compactMap(new) }
                if let r = s.sketch[i].replaces { s.sketch[i].replaces = new(r) }
            }
            if let on = s.on, gone.contains(on) { s.on = nil }
            return s
        }
        return out
    }

    // MARK: Changes

    /// What a step wipes off, moves or recolours, worked out on the lines that are there. Only the first `known` steps were there when the AI was asked:
    /// the numbers it gives are theirs.
    func changed(_ new: [PadItem], known: Int) -> [PadItem] {
        guard new.contains(where: { $0.change != nil }) else { return new }
        let earlier = Array(steps.prefix(known)), before = steps.dropFirst(known).flatMap(\.sketch)
        let there = earlier.flatMap(\.sketch), base = there.count + before.count, lists = BoardPage(steps: earlier).lines, fresh = new.filter { !$0.isEraser }
        var out: [PadItem] = []
        for item in new {
            guard let change = item.change else { out.append(item); continue }
            let now = there + before + out, gone = Pad.replaced(now)
            let whole = change.steps.flatMap { lists.indices.contains($0 - 1) ? lists[$0 - 1] : [] }
            // A number past what was there would take a line just drawn. One that this answer has moved already goes on from where it is now.
            var seen = Set<Int>(), lines: [(number: Int, from: Int)] = []
            for n in whole + change.items where n < there.count && !there[n].isEraser && seen.insert(n).inserted {
                if gone[n] == nil { lines.append((n, n)); continue }
                for i in now.indices.dropFirst(there.count) where gone[i] == nil {
                    var at = i
                    while at > n, let of = now[at].replaces { at = of }
                    if at == n { lines.append((i, n)) }
                }
            }
            // What fills a shape goes with it, also when only the shape was named: windows would stay in the air. Not when the shape is drawn anew in this step.
            if change.by != nil || change.wipes && fresh.isEmpty {
                for i in now.indices where gone[i] == nil {
                    guard case .many(let r) = now[i].shape, r.fills, let body = Pad.body(of: i, in: now, without: gone), lines.contains(where: { $0.number == body }) else { continue }
                    var at = i
                    while at >= there.count, let of = now[at].replaces { at = of }
                    if at < there.count, seen.insert(at).inserted { lines.append((i, at)) }
                }
            }
            // Named by its old number and by its new one, it is still one line.
            var once = Set<Int>()
            lines = lines.filter { once.insert($0.number).inserted }
            if change.wipes {
                guard !lines.isEmpty else { continue }
                // A thing that goes as a whole leaves nothing behind. Of a long line wiped off to change one part of it, the rest stays.
                let all = Set(change.items), given = Set(whole).union(lists.filter { $0.count > 1 && all.isSuperset(of: $0) }.joined())
                var wipe = item
                (wipe.erases, wipe.change) = (lines.map(\.number), nil)
                out.append(wipe)
                out += lines.filter { !given.contains($0.from) }.flatMap { line in (Pad.rest(of: now[line.number], beside: fresh) ?? []).map { var piece = $0; (piece.replaces, piece.moved) = (line.number, nil); return piece } }
                continue
            }
            // A whole thing takes another colour where it has its own: a bear that turns blue keeps its eyes and the light of its belly.
            if change.by == nil, !change.wipes, !change.steps.isEmpty {
                func own(_ n: Int) -> String { now[n].hue }
                for step in change.steps where lists.indices.contains(step - 1) {
                    let of = Set(lists[step - 1]), mine = lines.filter { of.contains($0.from) }
                    let sizes = Dictionary(grouping: mine.filter { now[$0.number].isArea }) { own($0.number) }.mapValues { $0.reduce(0.0) { let b = now[$1.number].bounds; return $0 + b.width * b.height } }
                    guard let most = sizes.max(by: { ($0.value, $0.key) < ($1.value, $1.key) })?.key else { continue }
                    lines.removeAll { of.contains($0.from) && own($0.number) != most && !change.items.contains($0.from) }
                }
            }
            // A chart is changed by giving it again, and words are always written in ink.
            lines = lines.filter { l in
                let old = now[l.number]
                if old.isChart { return false }
                guard change.by == nil else { return true }
                if case .text = old.shape { return false }
                if let tint = change.tint { return old.paint?.tint != tint }
                return old.color != change.color || old.isQuiet != change.isQuiet || (old.strong == true) != (change.strong && old.isArea)
            }
            guard let first = lines.first else { continue }
            var by = change.by
            if var b = by {
                // All of it stays on the page, and together.
                let box = lines.dropFirst().reduce(now[first.number].bounds) { $0.union(now[$1.number].bounds) }
                b.x = min(max(b.x, min(0, -box.minX)), max(0, 1 - box.maxX))
                b.y = min(max(b.y, min(0, -box.minY)), max(0, Pad.height - box.maxY))
                guard hypot(b.x, b.y) > 0.002 else { continue }
                by = b
            }
            func made(_ old: PadItem, _ number: Int) -> PadItem {
                var copy = old.copy(of: number, by: by)
                if by == nil { (copy.color, copy.isQuiet, copy.strong, copy.moved) = (change.color, change.isQuiet, change.strong && copy.isArea ? true : nil, nil) }
                if by == nil, let tint = change.tint { let to = Shade(hex: tint), was = old.paint
                    // What ran from one colour to another still does, by as much. Not where the art has a few fixed colours.
                    let second = was?.name.hasPrefix("#") == true ? was?.other.map { o -> Int in let a = Shade(hex: was!.tint), b = Shade(hex: o); func on(_ x: Double) -> Int { Int(min(255, max(0, x))) }; return on(to.r + b.r - a.r) << 16 | on(to.g + b.g - a.g) << 8 | on(to.b + b.b - a.b) } : nil
                    copy.paint = Paint(tint: tint, name: change.tintName, other: second, manner: old.paint?.manner, size: old.paint?.size); copy.color = Paint.chalk(tint) }
                return copy
            }
            // What this very step has moved already is changed where it is: the two are one change to the eye.
            for l in lines where l.number >= base {
                let old = out[l.number - base]
                var copy = made(old, old.replaces ?? l.number)
                if let a = old.moved { copy.moved = CGPoint(x: a.x + (by?.x ?? 0), y: a.y + (by?.y ?? 0)) }
                out[l.number - base] = copy
            }
            let others = lines.filter { $0.number < base }
            guard !others.isEmpty else { continue }
            var wipe = item
            (wipe.erases, wipe.change) = (others.map(\.number), nil)
            out.append(wipe)
            out += others.map { made(now[$0.number], $0.number) }
        }
        return out
    }
    static func way(from old: CGRect, to: CGRect) -> (CGPoint) -> CGPoint {
        let k = min(to.width / max(0.001, old.width), to.height / max(0.001, old.height)), near = 0.013
        return { p in
            var q = CGPoint(x: to.midX + (p.x - old.midX) * k, y: to.midY + (p.y - old.midY) * k)
            if abs(p.x - old.minX) < near { q.x = to.minX } else if abs(p.x - old.maxX) < near { q.x = to.maxX }
            if abs(p.y - old.minY) < near { q.y = to.minY } else if abs(p.y - old.maxY) < near { q.y = to.maxY }
            return q
        }
    }
    /// All that is drawn of a scene, where it goes when the scene takes other tiles: as large as fits there, in the same proportions.
    /// What reached to an edge of the old tile, such as the sky or the ground, reaches to that edge of the new one.
    func laid(_ tile: Tile, from old: CGRect) -> [PadItem] {
        let items = items, gone = Pad.replaced(items), own = steps.flatMap { s in s.sketch.map { _ in s.tile == tile.id } }, layers = Pad.layers(items), to = tile.box
        // By who drew it first: what another scene has recoloured still belongs here.
        let lines = items.indices.filter { own[layers[$0]] && gone[$0] == nil && !items[$0].isEraser }
        guard !lines.isEmpty, old.width > 0, old.height > 0 else { return [] }
        let k = min(to.width / old.width, to.height / old.height), way = Self.way(from: old, to: to)
        var wipe = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        wipe.erases = lines
        return [wipe] + lines.map { n in
            var new = items[n].mapped(k, way)
            let (a, b) = (items[n].bounds, new.bounds)
            (new.replaces, new.moved, new.grown) = (n, CGPoint(x: b.midX - a.midX, y: b.midY - a.midY), k)
            return new
        }
    }
    /// Steps of this page as they look now, to be drawn on another one. All of it stays on that page.
    func carried(_ numbers: [Int], by: CGPoint, scale: Double) -> [PadItem] {
        let items = items, lists = lines, taken = numbers.filter { lists.indices.contains($0 - 1) }.flatMap { lists[$0 - 1] }.filter { !items[$0].isChart }
        guard !taken.isEmpty else { return [] }
        let b = box(taken, items), k = min(max(0.2, scale), 4, 0.98 / max(0.01, b.width), (Pad.height - 0.02) / max(0.01, b.height)), c = CGPoint(x: b.midX, y: b.midY)
        let w = b.width * k / 2, h = b.height * k / 2
        var x = min(max(c.x + by.x, w + 0.005), 0.995 - w), y = min(max(c.y + by.y, h + 0.005), Pad.height - 0.005 - h)
        // A sky or a ground that is taken along as it is still reaches the edges.
        if abs(scale - 1) < 0.06, abs(by.x) < 0.02, abs(by.y) < 0.02, b.width > 0.9 || b.height > 0.55 { return taken.map { items[$0].scaled(1, around: c, by: .zero) } }
        if b.width > 0.99 { x = c.x }; if b.height > Pad.height - 0.01 { y = c.y }
        return taken.map { items[$0].scaled(k, around: c, by: CGPoint(x: x - c.x, y: y - c.y)) }
    }
}

/// A picture book: its pages in their order.
nonisolated struct Board: Codable, Equatable, Identifiable {
    /// One of a newer kind is not opened by an older app.
    static let format = 1
    var format = Board.format
    var id = UUID()
    var title = "", topic = ""
    var style = DrawingStyle.finePen
    var pages = [BoardPage()]
    /// The picture whose style and characters it goes on with.
    var likeness: Likeness?
    /// Characters, things and places that were painted once and are used again.
    var stock: Stock?
    /// All that was asked and told, in order. What was taken back with Undo is not told to the AI again.
    struct Said: Codable, Equatable { var text: String, isBack = false }
    var said: [Said] = []

    var isEmpty: Bool { pages.allSatisfy { $0.isEmpty || $0.isDemo == true } }
    /// Only what is one's own: no demo, and empty pages without the instructions.
    var withoutDemo: Board { guard hasDemo else { return self }; var out = self; out.pages.removeAll { $0.isDemo == true }; for i in out.pages.indices where out.pages[i].isGuide { out.pages[i] = out.pages[i].bare }; return out }
    var hasDemo: Bool { pages.contains { $0.isDemo == true || $0.isGuide } }
    subscript(id: UUID) -> BoardPage? {
        get { pages.first { $0.id == id } }
        set { if let new = newValue, let i = pages.firstIndex(where: { $0.id == id }) { pages[i] = new } }
    }
    func index(_ id: UUID) -> Int? { pages.firstIndex { $0.id == id } }
    var highest: Int { max(0, pages.flatMap(\.steps).map(\.id).max() ?? 0) }
    /// All that can be looked for.
    var words: String {
        var all = [title, topic]
        for p in pages {
            all.append(p.title)
            for s in p.steps { all += [s.name, s.say]; all += s.sketch.map(\.text) }
            all += p.photos.map(\.words)
        }
        all += said.map(\.text)
        return all.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// What a redo brings back when something else was drawn meanwhile: the steps, photos and pages that are missing now, behind what is there.
    func adding(_ old: Board, notIn before: Board) -> Board {
        var out = self
        for page in old.pages {
            let known = before[page.id]
            guard let i = out.index(page.id) else {
                // A page that came with it, unless it was thrown away since.
                if known == nil { out.pages.append(page) }
                continue
            }
            let there = Set(out.pages[i].steps.map(\.id)), knownSteps = Set(known?.steps.map(\.id) ?? [])
            // The lines get new numbers behind those that came since, and what refers to one goes along.
            var place: [Int: Int] = [:], at = 0, new = 0
            var starts: [Int: Int] = [:]
            for s in out.pages[i].steps { starts[s.id] = new; new += s.sketch.count }
            // A scene comes back with its tile. Its number, or its place, may be another scene's by now.
            var numbers: [Int: Int] = [:], moves: [Int: (from: CGRect, to: Tile)] = [:], homeless: Set<Int> = []
            for tile in page.tiles ?? [] where !(known?.tiles ?? []).contains(where: { $0.id == tile.id }) {
                let taken = out.pages[i].tiles ?? [], number = taken.contains { $0.id == tile.id } ? (taken + (page.tiles ?? [])).map(\.id).max()! + 1 : tile.id
                var wanted = tile
                wanted.id = number
                guard var place = Tile.free(wanted, beside: taken) else { homeless.insert(tile.id); continue }
                (place.paper, numbers[tile.id]) = (tile.paper, number)
                if place.at != tile.at { moves[tile.id] = (tile.box, place) }
                out.pages[i].tiles?.append(place)
            }
            // A scene that was there and had grown.
            for tile in page.tiles ?? [] { if let old = known?.tiles?.first(where: { $0.id == tile.id }), old.at != tile.at, let k = out.pages[i].tiles?.firstIndex(where: { $0.id == tile.id }), out.pages[i].tiles?[k].at == old.at { if Tile.free(tile, beside: out.pages[i].tiles ?? [])?.at == tile.at { out.pages[i].tiles?[k] = tile } } }
            if !homeless.isEmpty {
                // No room for it here: it goes on a page of its own behind this one.
                var own = BoardPage(title: page.title, tiles: (page.tiles ?? []).filter { homeless.contains($0.id) })
                own.steps = page.steps.filter { $0.tile.map(homeless.contains) == true && !there.contains($0.id) && !knownSteps.contains($0.id) }.map { s in var s = s; s.sketch = s.sketch.filter { !$0.isEraser }.map { var l = $0; (l.replaces, l.moved, l.grown) = (nil, nil, nil); return l }; return s }
                if !own.isEmpty { out.pages.insert(own, at: i + 1) }
            }
            for s in page.steps {
                for k in s.sketch.indices {
                    if let start = starts[s.id] { place[at] = start + k } else if !knownSteps.contains(s.id) { place[at] = new; new += 1 }
                    at += 1
                }
                guard !there.contains(s.id), !knownSteps.contains(s.id), s.tile.map(homeless.contains) != true else { continue }
                var s = s
                if let tile = s.tile, let move = moves[tile] { s.sketch = s.sketch.map { $0.isEraser ? $0 : $0.mapped(min(move.to.box.width / move.from.width, move.to.box.height / move.from.height), keepsTrace: true, BoardPage.way(from: move.from, to: move.to.box)) } }
                if let tile = s.tile { s.tile = numbers[tile] ?? tile }
                for k in s.sketch.indices {
                    s.sketch[k].erases = s.sketch[k].erases?.compactMap { place[$0] }
                    s.sketch[k].replaces = s.sketch[k].replaces.flatMap { place[$0] }
                }
                out.pages[i].steps.append(s)
            }
            if out.pages[i].title == known?.title ?? "" { out.pages[i].title = page.title }
            for k in out.pages[i].photos.indices { if let old = known?.photos.first(where: { $0.id == out.pages[i].photos[k].id }), old.box == out.pages[i].photos[k].box, let new = page.photos.first(where: { $0.id == old.id }) { out.pages[i].photos[k].box = new.box } }
            let photos = Set(out.pages[i].photos.map(\.id)), knownPhotos = Set(known?.photos.map(\.id) ?? [])
            out.pages[i].photos += page.photos.filter { !photos.contains($0.id) && !knownPhotos.contains($0.id) }
        }
        if out.style == before.style { out.style = old.style }
        // Pages that were taken away or put in another order, as long as that is still theirs.
        let there = Set(old.pages.map(\.id)), gone = Set(before.pages.map(\.id)).subtracting(there)
        let left = out.pages.filter { p in !(gone.contains(p.id) && before[p.id] == p) }
        if !left.isEmpty { out.pages = left }
        if pages.map(\.id) == before.pages.map(\.id), gone.isEmpty, there.count == before.pages.count { out.pages = old.pages.compactMap { out[$0.id] } }
        return out
    }
}

/// What can be gone back to.
nonisolated struct History: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var before: Board
        /// What was changed at one go, such as all that was drawn since somebody paused.
        var group: Int
        /// For the button.
        var name = ""
        /// Only after an undo: how it was with the change.
        var after: Board?
    }
    private(set) var past: [Entry] = [], future: [Entry] = []
    static let most = 40
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }
    /// Before something changes. `clears`: the person did it, so there is nothing to bring back any more; what the app draws by itself while someone talks leaves that be.
    mutating func note(_ board: Board, group: Int, name: String = "", clears: Bool = true) {
        if clears { future = [] }
        guard past.last?.group != group else { return }
        past.append(Entry(before: board, group: group, name: name))
        if past.count > Self.most { past.removeFirst(past.count - Self.most) }
    }
    mutating func clearFuture() { future = [] }
    /// What was tried out on the demo page is nothing to be taken back. `now`: the board without it.
    var hasDemo: Bool { past.contains { $0.before.hasDemo } || future.contains { $0.before.hasDemo || $0.after?.hasDemo == true } }
    mutating func forgetDemo(now: Board) {
        func same(_ a: Board, _ b: Board) -> Bool { a.pages == b.pages && a.style == b.style }
        let all = past.map { var e = $0; e.before = e.before.withoutDemo; e.after = e.after.map(\.withoutDemo); return e }
        past = all.indices.filter { i in !all[i].before.pages.isEmpty && !same(all[i].before, i + 1 < all.count ? all[i + 1].before : now) }.map { all[$0] }
        future = future.map { var e = $0; e.before = e.before.withoutDemo; e.after = e.after.map(\.withoutDemo); return e }.filter { e in e.after.map { !same(e.before, $0) } ?? true }
    }

    /// An answer goes on after somebody changed something by hand: taking that back must not take what was drawn since with it.
    /// `owners`: which change each step belongs to. What a later one has drawn itself is not there before it.
    mutating func absorb(_ page: BoardPage, at index: Int, since group: Int, owners: [Int: Int] = [:], order: Bool = false) {
        guard let first = past.lastIndex(where: { $0.group == group }) else { return }
        let whole = page
        for i in past.indices where i > first {
            let since = past[i].group, page = whole.without(Set(whole.steps.map(\.id).filter { id in owners[id].map { $0 >= since && $0 != group } == true }))
            if var old = past[i].before[page.id] { (old.steps, old.title) = (page.steps, page.title); if order { old.order = page.order }; if old.isStoryboard == page.isStoryboard { old.tiles = page.tiles }; past[i].before[page.id] = old }
            else { var new = page; new.photos = []; past[i].before.pages.insert(new, at: min(index, past[i].before.pages.count)) }
        }
    }
    /// An answer was given up: what `absorb` had put into later entries goes from there too.
    mutating func withdraw(_ steps: Set<Int>, now: Board, since group: Int) {
        guard let first = past.lastIndex(where: { $0.group == group }) else { return }
        let known = Set(past[first].before.pages.map(\.id))
        for i in past.indices where i > first {
            for k in past[i].before.pages.indices {
                past[i].before.pages[k] = past[i].before.pages[k].without(steps)
                if let page = now[past[i].before.pages[k].id], page.isStoryboard == past[i].before.pages[k].isStoryboard { past[i].before.pages[k].title = page.title; past[i].before.pages[k].tiles = page.tiles }
            }
            let left = past[i].before.pages.filter { !$0.isEmpty || known.contains($0.id) || now[$0.id] != nil }
            if !left.isEmpty { past[i].before.pages = left }
        }
    }
    /// Lines drawn by hand that something was made of meanwhile do not come back with a later change.
    mutating func lift(_ lines: Set<UUID>, from page: UUID, since group: Int) {
        guard let first = past.lastIndex(where: { $0.group == group }) else { return }
        for i in past.indices where i > first { past[i].before[page]?.lift(lines) }
    }
    /// They come back after all: nothing was made of them.
    mutating func lay(_ lines: [HandLine], on page: UUID, since group: Int) {
        guard let first = past.lastIndex(where: { $0.group == group }) else { return }
        for i in past.indices where i > first { past[i].before[page]?.lay(lines) }
    }
    /// The last change came to nothing.
    mutating func forget(_ group: Int, ifSame board: Board) { if let last = past.last, last.group == group, last.before.pages == (last.before.hasDemo ? board : board.withoutDemo).pages, last.before.style == board.style { past.removeLast() } }
    mutating func undo(_ now: Board) -> Board? {
        guard var last = past.popLast() else { return nil }
        last.after = now
        future.append(last)
        var out = last.before
        // What was said stays written down, but the AI is not told of it again.
        out.said = now.said
        for i in out.said.indices.dropFirst(last.before.said.count) { out.said[i].isBack = true }
        (out.title, out.topic) = (now.title, now.topic)
        return out
    }
    mutating func redo(_ now: Board, group: Int) -> Board? {
        guard let next = future.popLast(), let after = next.after else { return nil }
        past.append(Entry(before: now, group: group, name: next.name))
        var isSame = now.pages == next.before.pages && now.style == next.before.style
        if now.pages.count != next.before.pages.count { isSame = false }
        var out = isSame ? after : now.adding(after, notIn: next.before)
        if !now.title.isEmpty { out.title = now.title }
        if !now.topic.isEmpty { out.topic = now.topic }
        out.said = now.said
        for i in next.before.said.count..<max(next.before.said.count, min(after.said.count, out.said.count)) { out.said[i].isBack = after.said[i].isBack }
        return out
    }
    /// To be kept in a file: not all of it.
    func short(_ most: Int = 8) -> History { var out = self; (out.past, out.future) = (Array(past.suffix(most)), Array(future.suffix(most))); return out }
}

import CoreGraphics
import Foundation

/// One thing drawn on a page, such as a castle, with the sentence that is said while it is drawn.
nonisolated struct Step: Codable, Equatable, Identifiable {
    /// Its number on the whole board. It never comes again, also not after an undo.
    var id: Int
    var name = "", say = ""
    var sketch: [PadItem] = []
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
    var isSeated: Bool { sketch.contains { $0.seated?.rest.isSeated == true } }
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
    /// What the page is made of as long as nothing drawn on it says otherwise. Nil: the cream paper.
    var base: PaperTone?
    /// What lies behind what, from the back, when somebody has put it so; and what is not shown.
    var order: [LayerID]?, hidden: Set<LayerID>?
    /// What happened on it last.
    var film: Film?
    /// What somebody drew on it by hand and nothing was made of yet.
    var ink: [HandLine]?
    var items: [PadItem] { steps.flatMap(\.sketch) }
    var isEmpty: Bool { steps.allSatisfy { $0.sketch.isEmpty } && photos.isEmpty && ink == nil }
    /// Something on it was not wiped off.
    var isSeen: Bool { !photos.isEmpty || ink != nil || lines.contains { !$0.isEmpty } }
    /// The paper of the page itself; a style may bring another.
    var paper: PaperTone { Pad.paper(items, base: base) }
    /// The same page as one of its own.
    var copy: BoardPage { var out = self; out.id = UUID(); return out }

    /// The numbers of the lines of each step that are still there. What was moved or recoloured stays with the step that drew it.
    var lines: [[Int]] {
        let items = items, gone = Pad.replaced(items), layers = Pad.layers(items), owner = steps.enumerated().flatMap { i, s in s.sketch.map { _ in i } }
        var out = steps.map { _ in [Int]() }
        for i in items.indices.sorted(by: { (layers[$0], $0) < (layers[$1], $1) }) where gone[i] == nil && !items[i].isEraser { out[owner[layers[i]]].append(i) }
        return out
    }
    private func box(_ lines: [Int], _ items: [PadItem]) -> CGRect { lines.dropFirst().reduce(items[lines[0]].bounds) { $0.union(items[$1].bounds) } }

    // MARK: In words, for the AI

    static let longest = 9_000
    /// The page that is drawn on: every step with its number, its name and where it is, and its lines, numbered as the page counts them.
    /// `photoWords`: the words on its photos may go along.
    @MainActor func told(_ number: Int, photoWords: Bool = true) -> String {
        // A very full page is told with fewer plain lines, never without a step.
        var out = ""
        for most in [Int.max, 10, 4, 0] { out = told(number, most: most, photoWords); if out.count <= Self.longest { break } }
        return out
    }
    @MainActor private func told(_ number: Int, most: Int, _ photoWords: Bool) -> String {
        let items = items
        var out = ["PAGE \(number) \"\(title)\"\(paper == .night ? " on NIGHT paper" : ""):" + (isEmpty ? " empty" : "")]
        for p in photos { out.append(Self.told(p, words: photoWords)) }
        for (i, lines) in lines.enumerated() where !lines.isEmpty {
            let inks = lines.map { items[$0].ink }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            out.append("STEP \(i + 1) \"\(steps[i].name)\"\(steps[i].faces.map { $0 == .front ? "" : " facing \($0.rawValue)" } ?? "")\(steps[i].tone.map { " voice \($0.rawValue)" } ?? "")\(steps[i].alive.map { $0 == .still ? "" : " live \($0.rawValue)" } ?? "")\(steps[i].isSeated ? " sitting" : "")\(steps[i].held.flatMap { h in steps.firstIndex { $0.id == h.by } }.map { " held by step \($0 + 1)" } ?? "") \(Self.ranges(lines)) in \(PadItem.corners(box(lines, items))) \(inks.joined(separator: ", ")):")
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
        if order != nil || hidden != nil { out.append("LAYERS from back to front: " + layers.map { l in (l.id.step.flatMap { s in steps.firstIndex { $0.id == s } }.map { "step \($0 + 1)" } ?? "photo") + (l.isHidden ? " (hidden)" : "") }.joined(separator: ", ")) }
        return out.joined(separator: "\n")
    }
    /// A page that is not drawn on: what is on it, so that it can be carried over.
    func short(_ number: Int) -> String {
        let items = items, names = lines.enumerated().filter { !$0.element.isEmpty }.map { "\($0.offset + 1) \"\(steps[$0.offset].name)\" \(PadItem.corners(box($0.element, items)))" }
        return "PAGE \(number) \"\(title)\": " + (photos.map { Self.told($0, words: false) } + (names.isEmpty ? [] : ["steps " + names.joined(separator: ", ")])).joined(separator: "; ") + (isEmpty ? "empty" : "")
    }
    private static func told(_ p: Photo, words: Bool) -> String { "REFERENCE PHOTO in \(PadItem.corners(p.box))" + (!words || p.words.isEmpty ? "" : ", words on it: \(p.words.prefix(300))") }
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
    /// All that was asked and told, in order. What was taken back with Undo is not told to the AI again.
    struct Said: Codable, Equatable { var text: String, isBack = false }
    var said: [Said] = []

    var isEmpty: Bool { pages.allSatisfy(\.isEmpty) }
    subscript(id: UUID) -> BoardPage? {
        get { pages.first { $0.id == id } }
        set { if let new = newValue, let i = pages.firstIndex(where: { $0.id == id }) { pages[i] = new } }
    }
    func index(_ id: UUID) -> Int? { pages.firstIndex { $0.id == id } }
    var highest: Int { pages.flatMap(\.steps).map(\.id).max() ?? 0 }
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
            for s in page.steps {
                for k in s.sketch.indices {
                    if let start = starts[s.id] { place[at] = start + k } else if !knownSteps.contains(s.id) { place[at] = new; new += 1 }
                    at += 1
                }
                guard !there.contains(s.id), !knownSteps.contains(s.id) else { continue }
                var s = s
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
    /// An answer goes on after somebody changed something by hand: taking that back must not take what was drawn since with it.
    /// `owners`: which change each step belongs to. What a later one has drawn itself is not there before it.
    mutating func absorb(_ page: BoardPage, at index: Int, since group: Int, owners: [Int: Int] = [:], order: Bool = false) {
        guard let first = past.lastIndex(where: { $0.group == group }) else { return }
        let whole = page
        for i in past.indices where i > first {
            let since = past[i].group, page = whole.without(Set(whole.steps.map(\.id).filter { id in owners[id].map { $0 >= since && $0 != group } == true }))
            if var old = past[i].before[page.id] { (old.steps, old.title) = (page.steps, page.title); if order { old.order = page.order }; past[i].before[page.id] = old }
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
                if let page = now[past[i].before.pages[k].id] { past[i].before.pages[k].title = page.title }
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
    mutating func forget(_ group: Int, ifSame board: Board) { if let last = past.last, last.group == group, last.before.pages == board.pages, last.before.style == board.style { past.removeLast() } }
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

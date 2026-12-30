import CoreGraphics
import Foundation

/// Reads the answer while it is still being written: every finished field, and every finished entry of a list, once.
struct PartialObject {
    struct Piece: Equatable { var key: String; var json: String; /// The position in a list.
        var index: Int? }
    private var bytes: [UInt8] = [], at = 0, depth = 0, inString = false, escaped = false
    /// A number, true, false or null as the value of a field.
    private var inScalar = false
    private var key: String?, start: Int?, index: Int?
    /// The end of the last whole object in a list of the element that is still being written, such as a stroke of a step.
    private var inner: Int?
    /// A detailed drawing is long: hundreds of strokes.
    private static let limit = 600_000

    mutating func push(_ text: String) -> [Piece] {
        guard bytes.count < Self.limit else { return [] }
        bytes += Array(text.utf8)
        var out: [Piece] = []
        while at < bytes.count {
            let c = bytes[at]
            defer { at += 1 }
            if inString {
                if escaped { escaped = false } else if c == UInt8(ascii: "\\") { escaped = true } else if c == UInt8(ascii: "\"") {
                    inString = false
                    if depth == 1 || depth == 2 && index != nil { close(at, &out) }
                }
                continue
            }
            switch c {
            case UInt8(ascii: "\""):
                inString = true
                if start == nil, depth == 1 || depth == 2 && index != nil { start = at }
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                if depth == 1, c == UInt8(ascii: "["), key != nil { index = 0 } else if depth == 1 || depth == 2 && index != nil { start = at }
                depth += 1
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                if inScalar { inScalar = false; close(at - 1, &out) }
                depth -= 1
                if c == UInt8(ascii: "}"), depth == 4, start != nil { inner = at }
                if depth == 1, index != nil { (index, key) = (nil, nil) } else if depth == 1 || depth == 2 && index != nil { close(at, &out) }
            case UInt8(ascii: ","):
                if inScalar { inScalar = false; close(at - 1, &out) }
            case UInt8(ascii: " "), UInt8(ascii: ":"), UInt8(ascii: "\n"), UInt8(ascii: "\r"), UInt8(ascii: "\t"): break
            default:
                if depth == 1, key != nil, start == nil, index == nil { (start, inScalar) = (at, true) }
            }
        }
        return out
    }
    private mutating func close(_ end: Int, _ out: inout [Piece]) {
        guard let from = start else { return }
        (start, inner) = (nil, nil)
        let json = String(decoding: bytes[from...end], as: UTF8.self)
        if let key {
            out.append(Piece(key: key, json: json, index: index))
            if let i = index { index = i + 1 } else { self.key = nil }
        } else { key = Self.string(json) }
    }
    /// The step that is still being written, as far as its last whole stroke. Each stroke is given once.
    mutating func unfinished() -> Piece? {
        guard let key, let index, let from = start, let end = inner else { return nil }
        inner = nil
        return Piece(key: key, json: String(decoding: bytes[from...end], as: UTF8.self) + "]}", index: index)
    }
    /// The answer was closed: nothing more belongs to it.
    var isWhole: Bool { at > 0 && depth == 0 }
    static func value(_ json: String) -> Any? { try? JSONSerialization.jsonObject(with: Data(json.utf8), options: .fragmentsAllowed) }
    static func string(_ json: String) -> String? { value(json) as? String }
}

/// One answer while it comes in: puts each step on its page, stroke by stroke, and says what happened.
struct Reply {
    /// The pages as the AI was told of them, and how many steps each had then: the numbers it gives are theirs.
    let pages: [UUID], known: [UUID: Int], current: UUID
    /// Pages it gave a number to that was not there.
    private var made: [Int: UUID] = [:]
    /// The step that is still being written.
    private var open: (page: UUID, id: Int, tile: Int?, isPageNew: Bool)?
    /// The page that goes on where a full page of a storyboard ended.
    private var overflow: [UUID: UUID] = [:]
    /// What this answer has drawn, and how the pages it changed were called and laid out before: to take it all back when it is written again.
    private(set) var own: Set<Int> = []
    /// Its steps on each page in the order it wrote them. It counts on from what it was told of; another answer may have put a step between.
    private var mine: [UUID: [Int]] = [:]
    private var wishes: [Int: [Int]] = [:]
    private var pictures: Set<UUID> = [], before: [UUID: (title: String, tiles: [Tile]?, order: [LayerID]?)] = [:], heads: (title: String, topic: String)?
    private(set) var isFull = false, steps = 0
    /// What is to happen on each page once the answer is whole, and the steps that are only seen from then on.
    private(set) var acts: [UUID: [Deed]] = [:], staged: Set<Int> = []
    private(set) var act = Act.draw
    enum Act: String, CaseIterable { case draw, undo, redo, next, previous, page, newpage, board, read, stop, story, nothing }
    private var target = 0

    /// A step is written in part: its lines are still counted anew with each stroke.
    var isMidStep: Bool { open != nil }

    enum Event: Equatable {
        /// Strokes came in. `isNew`: the first of the step.
        case drawn(page: UUID, step: Int, isNew: Bool)
        case made(page: UUID)
        case command(Words.Command)
        /// A whole story was asked for: what is to be drawn on each page.
        case plan([String])
        case nothing
    }

    init(_ board: Board, current: UUID) {
        (pages, known, self.current) = (board.pages.map(\.id), Dictionary(uniqueKeysWithValues: board.pages.map { ($0.id, $0.steps.count) }), current)
    }
    /// What an answer may draw on one page at most: more would take longer than anyone waits.
    static let most = 260, mostPainted = 420
    /// A picture that was drawn again with all that is in it.
    static let mostCopied = 1_600

    mutating func take(_ piece: PartialObject.Piece, _ board: inout Board, next id: () -> Int) -> [Event] {
        let v = PartialObject.value(piece.json)
        switch piece.key {
        case "act":
            act = (v as? String).flatMap(Act.init) ?? .draw
            switch act {
            case .undo: return [.command(.undo)]
            case .redo: return [.command(.redo)]
            case .next: return [.command(.next)]
            case .previous: return [.command(.previous)]
            case .newpage: return [.command(.newPage)]
            case .read: return [.command(.readAloud)]
            case .board: return [.command(.newBoard)]
            case .stop: return [.command(.stop)]
            case .nothing: return [.nothing]
            case .page, .draw, .story: return []
            }
        case "to":
            target = Int(min(999, max(0, (v as? NSNumber)?.doubleValue ?? 0)))
            return act == .page && target > 0 ? [.command(.page(target))] : []
        case "plan":
            // One page comes at a time, each as a text of its own.
            guard act == .story, let text = v as? String else { return [] }
            let page = Words.clean(text, 700)
            return page.isEmpty ? [] : [.plan([page])]
        case "title": if heads == nil { heads = (board.title, board.topic) }; let t = Words.clean(v, 60); if !t.isEmpty, board.title.isEmpty { board.title = t }
        case "topic": if heads == nil { heads = (board.title, board.topic) }; let t = Words.clean(v, 30); if !t.isEmpty, board.topic.isEmpty { board.topic = t }
        case "marks": if let fields = v as? [String: Any], act == .draw { return step(fields, isWhole: true, &board, id) }
        default: break
        }
        return []
    }
    /// The step that is being written, as far as it has come.
    mutating func take(unfinished piece: PartialObject.Piece, _ board: inout Board, next id: () -> Int) -> [Event] {
        guard piece.key == "marks", act == .draw, let fields = PartialObject.value(piece.json) as? [String: Any] else { return [] }
        // What wipes off or changes lines depends on all that comes with it.
        if (fields["draw"] as? [[String: Any]] ?? []).contains(where: { ["erase", "move", "recolor", "paper", "chart", "carry", "photo", "order", "resize", "act", "live"].contains($0["k"] as? String ?? "") }) { return [] }
        return step(fields, isWhole: false, &board, id)
    }
    /// The answer broke off, or is written again from the start: half a step goes.
    mutating func dropOpen(_ board: inout Board) {
        guard let o = open else { return }
        open = nil
        steps -= 1
        own.remove(o.id)
        mine[o.page]?.removeAll { $0 == o.id }
        guard var page = board[o.page] else { return }
        page.steps.removeAll { $0.id == o.id }
        // Nor does its scene keep a tile, or its page stay in the book.
        if let tile = o.tile, !page.steps.contains(where: { $0.tile == tile }) { page.tiles?.removeAll { $0.id == tile } }
        board[o.page] = page
        if o.isPageNew, page.isEmpty, board.pages.count > 1 {
            board.pages.removeAll { $0.id == o.page }
            made = made.filter { $0.value != o.page }
            overflow = overflow.filter { $0.value != o.page }
        }
    }
    /// All that this answer has put on the board goes; what somebody did by hand meanwhile stays.
    mutating func takeBack(_ board: inout Board) {
        open = nil
        for i in board.pages.indices {
            board.pages[i] = board.pages[i].without(own)
            board.pages[i].photos.removeAll { pictures.contains($0.id) }
            if let old = before[board.pages[i].id] { (board.pages[i].title, board.pages[i].order) = (old.title, old.order); if board.pages[i].isStoryboard { board.pages[i].tiles = old.tiles ?? [] } }
        }
        let new = Set(made.values).union(overflow.values)
        let left = board.pages.filter { !(new.contains($0.id) && $0.isEmpty) }
        if !left.isEmpty { board.pages = left }
        if let heads { (board.title, board.topic) = heads }
    }

    /// Where the step with the number it uses lies now.
    private func placed(_ n: Int, _ page: BoardPage) -> Int {
        let there = known[page.id] ?? 0
        guard n > there, let all = mine[page.id], all.indices.contains(n - there - 1), let i = page.steps.firstIndex(where: { $0.id == all[n - there - 1] }) else { return n }
        return i + 1
    }
    private func numbered(_ m: [String: Any], _ page: BoardPage) -> [String: Any] {
        var out = m
        if let all = m["steps"] as? [Any] { out["steps"] = all.compactMap { ($0 as? NSNumber).map { placed(Int(min(9999, max(0, $0.doubleValue))), page) } } }
        for key in ["with", "of"] { if let n = m[key] as? NSNumber { out[key] = placed(Int(min(9999, max(0, n.doubleValue))), page) } }
        return out
    }
    private mutating func page(_ number: Int, title: String, _ board: inout Board) -> (id: UUID, isNew: Bool)? {
        if number <= 0 { return (current, false) }
        if pages.indices.contains(number - 1) { return board.index(pages[number - 1]) == nil ? nil : (pages[number - 1], false) }
        if let known = made[number] { return board.index(known) == nil ? nil : (known, false) }
        // Never past the next one: page 9 of a book with two pages is its third.
        var new = BoardPage()
        new.title = title
        // The book goes on in the way it is told.
        if board[current]?.isStoryboard == true { new.tiles = [] }
        new.base = board[current]?.base
        board.pages.append(new)
        made[number] = new.id
        return (new.id, true)
    }
    private mutating func step(_ m: [String: Any], isWhole: Bool, _ board: inout Board, _ id: () -> Int) -> [Event] {
        let title = Words.clean(m["title"], 40), number = Int(min(999, max(0, (m["page"] as? NSNumber)?.doubleValue ?? 0)))
        let guide = board.style.art?.guide
        // The page is only made once there is something to draw on it.
        var body: PadItem?, items: [PadItem] = [], photos: [Photo] = [], orders: [[String: Any]] = [], doings: [[String: Any]] = []
        /// Who was carried here: which way it looks and how it sounds is known, and need not be said right.
        var source: Step?
        let limbs = Self.limbs(m["joints"]), looks = Self.looks(m["joints"])
        var stroke = 0
        if let old = pages.indices.contains(number - 1) ? pages[number - 1] : made[number] ?? (number <= 0 ? current : nil) { body = board[old]?.steps.filter { $0.id != open?.id }.flatMap(\.sketch).last(where: \.isBody) }
        for v in (m["draw"] as? [Any] ?? []).prefix(DrawingStyle.mostStrokes) {
            guard let entry = v as? [String: Any] else { continue }
            if ["act", "live"].contains(entry["k"] as? String) { doings.append(entry); continue }
            if ["order", "resize"].contains(entry["k"] as? String) { orders.append(entry); continue }
            stroke += 1
            if entry["k"] as? String == "carry" { items += carried(entry, board); if source == nil { source = origin(entry, board) }; continue }
            if entry["k"] as? String == "photo" { if let copy = copied(entry, board) { photos.append(copy) }; continue }
            var new = PadItem.all(entry, in: body, art: guide)
            if let limb = limbs[stroke] { for i in new.indices where !new[i].isEraser && !new[i].isChart { new[i].limb = limb } }
            if let look = looks[stroke] { for i in new.indices where !new[i].isEraser { new[i].face = look } }
            if PadItem.isBody(entry) { body = new.last }
            items += new
        }
        let say = Words.clean(m["say"], 220), name = Words.clean(m["name"], 30)
        guard !items.isEmpty || !photos.isEmpty || !(orders.isEmpty && doings.isEmpty) && isWhole || isWhole && (open != nil || !say.isEmpty || m["tile"] != nil) else { return [] }
        let tile = Int(min(99, max(0, (m["tile"] as? NSNumber)?.doubleValue ?? 0))), place = (m["at"] as? [Any] ?? []).compactMap { ($0 as? NSNumber).map { Int(min(9, max(0, $0.doubleValue))) } }
        // What only changes something changes nothing on a page that is not there yet.
        let isThere = number <= 0 || pages.indices.contains(number - 1) || made[number] != nil
        guard isThere || !say.isEmpty || !photos.isEmpty || items.contains(where: { $0.change == nil && $0.paper == nil }) else { return [] }
        guard var (at, isMade) = page(number, title: title, &board), var page = board[at] else { return [] }
        var events: [Event] = isMade ? [.made(page: at)] : []
        // A scene that found no room goes on where the page went on.
        func isFree(_ page: BoardPage) -> Bool { page.tiles?.contains { $0.id == tile } == true || Tile.free(Tile(id: tile, [1, 1, 1, 1])!, beside: page.tiles ?? []) != nil }
        if page.isStoryboard, tile > 0, !isFree(page) {
            while let next = overflow[at], let there = board[next], !isFree(page) { (at, page) = (next, there) }
            if !isFree(page) {
                var new = BoardPage()
                (new.title, new.tiles, new.base) = ("", [], page.base)
                board.pages.insert(new, at: (board.index(at) ?? board.pages.count - 1) + 1)
                overflow[at] = new.id
                (at, page, isMade) = (new.id, new, true)
                events = [.made(page: at)]
            }
        }
        // What is new in a scene that takes other tiles is written for its new place: it is drawn once all of it is there.
        if !isWhole, open == nil, let there = page.tiles?.first(where: { $0.id == tile }), let new = Tile(id: tile, place), new.at != there.at { return [] }
        if before[at] == nil { before[at] = (page.title, page.tiles, page.order) }
        // Without the strokes of this very step that are there already.
        let had = open.flatMap { o in o.page == at ? page.steps.first { $0.id == o.id } : nil }
        if let o = open, o.page != at { dropOpen(&board) }
        let whole = page, newTile = open?.tile, wasPageNew = open?.isPageNew ?? isMade
        page.steps.removeAll { $0.id == had?.id }
        let was = page.layers
        var laid: [PadItem] = [], madeTile = newTile
        if let tiles = page.tiles, tile > 0 {
            if let i = tiles.firstIndex(where: { $0.id == tile }) {
                // The scene takes other tiles, if they are free: all that is on it goes along and grows or shrinks.
                // Not when it only says again what it wished for and did not get.
                if isWhole, var new = Tile(id: tile, place), new.at != tiles[i].at, wishes[tile] != new.at {
                    new.paper = tiles[i].paper
                    if let others = Self.room(for: new, among: tiles) {
                        // Those in its way take free tiles, one each.
                        for other in others { if let k = page.tiles?.firstIndex(where: { $0.id == other.id }), let old = page.tiles?[k] { laid += page.laid(other, from: old.box); page.tiles?[k] = other } }
                        laid += page.laid(new, from: tiles[i].box)
                        page.tiles?[i] = new
                    } else if let next = enlarged(new, from: tiles[i], of: page, &board, id) {
                        // No room for it here: it is told on, as large as it is wanted, on the next page.
                        events.append(.made(page: next))
                        (at, page) = (next, board[next]!)
                        before[at] = (page.title, page.tiles, page.order)
                    }
                }
            } else if let new = Tile.free(Tile(id: tile, place) ?? Tile(id: tile, [1, 1, 1, 1])!, beside: tiles) {
                page.tiles?.append(new)
                (madeTile, wishes[tile]) = (tile, Tile(id: tile, place)?.at)
            }
        }
        if !title.isEmpty, title != page.title, page.title.isEmpty || isWhole { page.title = title }
        let there = page.items, known = min(known[at] ?? 0, page.steps.count)
        // Only what is seen counts, and what is there can always be changed. The page is full: what was drawn of this step stays.
        let adds = items.count { !$0.isEraser }, seen = page.lines.reduce(0) { $0 + $1.count }
        if adds > 0, seen + adds > (board.likeness != nil ? Self.mostCopied : board.style.isArt ? Self.mostPainted : Self.most) {
            isFull = true
            board[at] = whole
            if isWhole { open = nil }
            return events
        }
        if page.isStoryboard, let i = page.tiles?.firstIndex(where: { $0.id == tile }) {
            if let tone = items.last(where: { $0.paper != nil })?.paper { page.tiles?[i].paper = tone == page.base ?? .light ? nil : tone }
        }
        if page.isStoryboard { items.removeAll { $0.paper != nil } }
        // What it wipes off or moves is meant where it lies now that its scene has other tiles.
        var now = page
        if !laid.isEmpty { now.steps.append(Step(id: -1, sketch: laid)) }
        var drawn = now.changed(Pad.drawn(items, after: there), known: known)
        drawn = laid + Pad.solid(drawn, named: name)
        drawn = Pad.lit(drawn, over: there)
        let copies = photos.map(\.id)
        page.photos += photos
        pictures.formUnion(copies)
        let paper = page.tiles.map { $0.first { $0.id == tile }?.paper ?? page.base ?? .light } ?? Pad.paper(there + drawn, base: page.base)
        for i in drawn.indices where drawn[i].inkedOn == nil && drawn[i].strong == true && drawn[i].color == nil && !drawn[i].isQuiet { drawn[i].inkedOn = paper }
        // What was drawn of it stays as it is: a line that is on the page does not become another one.
        if !isWhole, let had, drawn.count <= had.sketch.count || Array(drawn.prefix(had.sketch.count)) != had.sketch { return events }
        if drawn.isEmpty, isWhole { for o in orders { page.follow(numbered(o, page)) } }
        guard !drawn.isEmpty || !say.isEmpty || !photos.isEmpty || !doings.isEmpty || page.tiles != board[at]?.tiles else { open = nil; board[at] = page; for m in moved { events.append(.drawn(page: m.page, step: m.step, isNew: true)) }; moved = []; return events }
        let step = Step(id: had?.id ?? id(), name: name, say: say, sketch: drawn, tile: page.isStoryboard && tile > 0 ? tile : nil, alive: (m["live"] as? String).flatMap(Alive.init).flatMap { $0 == .still ? nil : $0 }, faces: source?.faces ?? (m["faces"] as? String).flatMap(Faces.init), tone: source?.tone ?? (limbs.isEmpty && looks.isEmpty ? nil : (m["voice"] as? String).flatMap(Timbre.init)))
        page.steps.append(step)
        if mine[at]?.contains(step.id) != true { mine[at, default: []].append(step.id) }
        if isWhole {
            page.settle(step.id, was: was)
            doings = doings.map { numbered($0, page) }
            orders = orders.map { numbered($0, page) }
            // Who says it: 0 is who tells the story, and its own number the one that is drawn here.
            if !say.isEmpty, let n = (m["by"] as? NSNumber).map({ Double(placed(Int(min(9999, max(0, $0.doubleValue))), page)) }), n >= 1, n <= Double(page.steps.count) { let who = page.root(page.steps[Int(n) - 1]); if page.steps.contains(where: { $0.id == who && $0.sketch.contains { $0.face != nil || $0.limb != nil } }) { page.steps[page.steps.count - 1].by = who } }
            for o in orders { page.follow(o, own: step.id) }
            // Things that are there take on how they move by themselves from now on.
            for d in doings where d["k"] as? String == "live" {
                guard let live = (d["is"] as? String).flatMap(Alive.init) else { continue }
                for n in (d["steps"] as? [Any] ?? []).compactMap({ ($0 as? NSNumber)?.doubleValue }).map({ Int(min(9999, max(0, $0))) }) where page.steps.indices.contains(n - 1) { let named = page.steps[n - 1].name.lowercased(); for root in Set(page.steps.filter { page.root($0) == page.root(page.steps[n - 1]) || !named.isEmpty && $0.name.lowercased() == named && $0.tile == page.steps[n - 1].tile }.map(page.root)) { if let k = page.steps.firstIndex(where: { $0.id == root }) { page.steps[k].alive = live == .still ? nil : live } } }
            }
            let new = doings.filter { $0["k"] as? String == "act" }.compactMap { page.act($0, own: page.steps.last.map { page.root($0) }) }
            if !new.isEmpty { acts[at, default: []] += new }
            // A night that comes, its stars and the moon lie behind everything but the sky that is there, whatever was said of it.
            if new.contains(where: { $0.verb.brings && $0.who.contains(step.id) }), Self.isSky(name) || Self.isMoon(name) {
                let others = page.layers.filter { $0.id != .step(step.id) }, sky = others.lastIndex { Self.isSky($0.name) }.map { $0 + 1 } ?? 0
                if (page.layers.firstIndex { $0.id == .step(step.id) } ?? 0) > sky { page.arrange(.step(step.id), to: sky) }
            }
            if new.contains(where: { $0.verb.brings && $0.who.contains(step.id) }) || drawn.isEmpty && !new.isEmpty { staged.insert(step.id) }
        }
        if isWhole { page.freeTiles(keeping: tile > 0 ? tile : nil) }
        page.uncover(since: board[at])
        board[at] = page
        open = isWhole ? nil : (at, step.id, madeTile, wasPageNew)
        own.insert(step.id)
        if had == nil { steps += 1 }
        for m in moved { events.append(.drawn(page: m.page, step: m.step, isNew: true)) }
        moved = []
        events.append(.drawn(page: at, step: step.id, isNew: had == nil))
        return events
    }
    /// Eyes and mouth are named beside the joints, and belong to the head as well.
    private static func looks(_ v: Any?) -> [Int: Face] {
        var out: [Int: Face] = [:]
        for j in (v as? [Any] ?? []).prefix(16) {
            guard let j = j as? [String: Any], let kind = (j["is"] as? String).flatMap(Face.Kind.init) else { continue }
            let at = (j["at"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
            guard at.count == 2 else { continue }
            for i in (j["n"] as? [Any] ?? []).compactMap({ ($0 as? NSNumber)?.doubleValue }).map({ Int(min(999, max(0, $0))) }) { out[i] = Face(kind: kind, pivot: CGPoint(x: min(1, max(0, at[0] / Pad.scale)), y: min(Pad.height, max(0, at[1] / Pad.scale)))) }
        }
        return out
    }
    static func isMoon(_ name: String) -> Bool { let n = name.lowercased(); return !n.contains("light") && ["moon", "sun", "月亮", "太阳"].contains { n.split(whereSeparator: { !$0.isLetter }).map(String.init).contains($0) || $0.count == 2 && n.contains($0) } }
    static func isSky(_ name: String) -> Bool { let n = name.lowercased(); return ["sky", "stars", "天空", "星空", "夜空"].contains { n.contains($0) } }
    /// [{"is":"leg","n":[3,4],"at":[420,500]}]: which strokes of the step are which part, by their place in its list, and where that turns.
    private static func limbs(_ v: Any?) -> [Int: Limb] {
        var out: [Int: Limb] = [:], count: [Limb.Kind: Int] = [:]
        for j in (v as? [Any] ?? []).prefix(16) {
            guard let j = j as? [String: Any], let kind = (j["is"] as? String).flatMap(Limb.Kind.init) else { continue }
            let at = (j["at"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }, n = (j["n"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { Int(min(999, max(0, $0))) }
            guard at.count == 2, !n.isEmpty else { continue }
            count[kind, default: 0] += 1
            let limb = Limb(kind: kind, number: count[kind]!, pivot: CGPoint(x: min(1, max(0, at[0] / Pad.scale)), y: min(Pad.height, max(0, at[1] / Pad.scale))))
            for i in n where out[i] == nil { out[i] = limb }
        }
        return out
    }
    /// The other scenes on single tiles, when this one takes theirs. Nil when there are not enough.
    static func room(for new: Tile, among tiles: [Tile]) -> [Tile]? {
        let blocked = tiles.filter { $0.id != new.id && !$0.cells.isDisjoint(with: new.cells) }
        var placed = tiles.filter { $0.id != new.id && $0.cells.isDisjoint(with: new.cells) } + [new], out: [Tile] = []
        for t in blocked.sorted(by: { ($0.row, $0.column) < ($1.row, $1.column) }) {
            guard var free = Tile.free(Tile(id: t.id, [t.column, t.row, 1, 1])!, beside: placed) else { return nil }
            free.paper = t.paper
            placed.append(free)
            out.append(free)
        }
        return out
    }
    private mutating func enlarged(_ new: Tile, from old: Tile, of page: BoardPage, _ board: inout Board, _ id: () -> Int) -> UUID? {
        let numbers = page.steps.indices.filter { page.steps[$0].tile == old.id && !page.lines[$0].isEmpty }
        guard !numbers.isEmpty, let at = board.index(page.id) else { return nil }
        var next = BoardPage(), items = page.items, way = BoardPage.way(from: old.box, to: new.box)
        let k = min(new.box.width / old.box.width, new.box.height / old.box.height), lists = page.lines
        (next.tiles, next.base) = ([new], page.base)
        for n in numbers {
            let step = Step(id: id(), name: page.steps[n].name, sketch: lists[n].map { items[$0].mapped(k, way) }, tile: new.id)
            next.steps.append(step)
            own.insert(step.id)
        }
        (items, way) = ([], { $0 })
        board.pages.insert(next, at: at + 1)
        overflow[page.id] = overflow[page.id] ?? next.id
        moved.append(contentsOf: next.steps.map { (next.id, $0.id) })
        return next.id
    }
    /// Steps that were put on a page all at once, to be told of.
    private var moved: [(page: UUID, step: Int)] = []
    /// A small copy of a reference photo, to point at a part of it on a later page.
    private func copied(_ m: [String: Any], _ board: Board) -> Photo? {
        let n = Int(min(999, max(0, (m["page"] as? NSNumber)?.doubleValue ?? 0))), b = (m["box"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { min(2, max(0, $0 / Pad.scale)) }
        guard b.count == 4, let from = (pages.indices.contains(n - 1) ? board[pages[n - 1]]?.photos.last : nil) ?? board.pages.last(where: { !$0.photos.isEmpty })?.photos.last else { return nil }
        let room = CGRect(x: min(b[0], b[2]), y: min(b[1], b[3]), width: max(Photo.least, abs(b[2] - b[0])), height: max(Photo.least, abs(b[3] - b[1]))), k = from.box.height / max(0.001, from.box.width)
        // In its own proportions, in the middle of the room it is given.
        let w = min(room.width, room.height / k)
        return Photo(box: Photo.fitted(CGRect(x: room.midX - w / 2, y: room.midY - w * k / 2, width: w, height: w * k)), of: from.file)
    }
    private func origin(_ m: [String: Any], _ board: Board) -> Step? {
        let n = Int(min(999, max(0, (m["page"] as? NSNumber)?.doubleValue ?? 0)))
        guard let from = pages.indices.contains(n - 1) ? pages[n - 1] : made[n], let page = board[from] else { return nil }
        let steps = (m["steps"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { Int(min(9999, max(0, $0))) - 1 }.filter(page.steps.indices.contains).map { k in page.steps.first { $0.id == page.root(page.steps[k]) } ?? page.steps[k] }
        return steps.first { s in s.sketch.contains { $0.limb != nil || $0.face != nil } } ?? steps.first
    }
    private func carried(_ m: [String: Any], _ board: Board) -> [PadItem] {
        func numbers(_ key: String) -> [Double] { (m[key] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.filter(\.isFinite) }
        let n = Int(min(999, max(0, (m["page"] as? NSNumber)?.doubleValue ?? 0))), by = numbers("by"), size = (m["size"] as? NSNumber)?.doubleValue ?? 100
        guard let from = pages.indices.contains(n - 1) ? pages[n - 1] : made[n], let page = board[from] else { return [] }
        // Also what this very answer has drawn there: it counts its own steps on behind the others.
        return page.carried(numbers("steps").map { Int(min(9999, max(0, $0))) }, by: by.count == 2 ? CGPoint(x: by[0] / Pad.scale, y: by[1] / Pad.scale) : .zero, scale: size / 100)
    }
}

extension BoardPage {
    /// {"k":"order","steps":[3],"photo":false,"to":"front","of":0}: puts things before or behind others, without drawing anything.
    mutating func follow(_ m: [String: Any], own: Int? = nil) {
        let all = layers, numbers = (m["steps"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { Int(min(9999, max(0, $0))) }
        func id(_ n: Int) -> LayerID? { steps.indices.contains(n - 1) ? .step(root(steps[n - 1])) : nil }
        // 0 is the step this stands in.
        let mine = numbers.contains(0) ? own.flatMap { o in steps.first { $0.id == o }.map { LayerID.step(root($0)) } } : nil
        var things = numbers.compactMap(id) + (mine.map { [$0] } ?? [])
        if m["photo"] as? Bool == true { things += all.compactMap { $0.id.photo == nil ? nil : $0.id } }
        let moved = all.map(\.id).filter(things.contains)
        guard !moved.isEmpty else { return }
        if m["k"] as? String == "resize" {
            let k = min(8, max(0.1, ((m["size"] as? NSNumber)?.doubleValue ?? 100) / 100))
            for id in moved { grow(id, k) }
            return
        }
        var rest = all.map(\.id).filter { !moved.contains($0) }
        let of = Int(min(9999, max(0, (m["of"] as? NSNumber)?.doubleValue ?? 0))), other = id(of).flatMap(rest.firstIndex) ?? (of == 0 ? rest.firstIndex { $0.photo != nil } : nil)
        switch m["to"] as? String {
        case "front": rest += moved
        case "back": rest.insert(contentsOf: moved, at: 0)
        case "before": guard let other else { return }; rest.insert(contentsOf: moved, at: other + 1)
        case "behind": guard let other else { return }; rest.insert(contentsOf: moved, at: other)
        default: return
        }
        order = rest
    }
}

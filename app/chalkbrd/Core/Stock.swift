import CoreGraphics
import Foundation

/// What was painted once and is used again: the characters and things, cut out, each in one pose, and the places without anybody. A scene that is put together from them needs no new picture.
nonisolated struct Stock: Codable, Equatable {
    /// `words`: how the painter was told of it.
    struct Place: Codable, Equatable { var id: String, words: String, file: UUID, fronts: [Front]? = nil }
    /// A thing of a place that somebody can stand behind, cut out of its picture. `box` in shares of the place.
    struct Front: Codable, Equatable { var what: String, file: UUID, box: CGRect }
    /// `who` is what the planner calls them, `pose` what they do in this picture. `cm` is how tall they are in it, from the crown to the lowest point. `isHalf`: seen down to the waist.
    /// `size` in dots; everything in `face` in shares of the cut-out.
    struct Figure: Codable, Equatable { var id: String, who: String, pose: String, isHalf = false, cm: Double, file: UUID, size: CGSize, face: Painted.Who?
        /// Its face was looked for: a cake has none.
        var isLooked: Bool?
        /// On a seat that was cut out with them.
        var sits: Bool { let p = pose.lowercased(); return ["chair", "stool", "bench", "seat", "armchair"].contains { p.contains($0) } && ["sitting", "seated", "sits"].contains { p.contains($0) } }
    }
    var places: [Place] = [], figures: [Figure] = []
    /// Where a figure stands on a page. `box` in the places of the page.
    struct Seat: Codable, Equatable { var id: String, box: CGRect, isTurned = false, light = Light.plain
        /// The cut-out it was made from.
        var file: UUID?
        /// Behind the thing that lies before the figures.
        var isBehind: Bool?
        /// Up in the sky, as a kite: it casts no shadow there.
        var isAloft: Bool?
    }
    enum Light: String, Codable, CaseIterable, Sendable {
        case plain, shade, evening, night
        var tint: (r: Double, g: Double, b: Double) { switch self { case .plain: (1, 1, 1); case .shade: (0.95, 0.925, 0.95); case .evening: (1, 0.9, 0.85); case .night: (0.5, 0.58, 0.84) } }
    }

    private static let small: Set = ["the", "a", "an", "with", "of", "in", "and", "on"]
    private static func parts(_ s: String) -> [String] { s.lowercased().split { !$0.isLetter }.map(String.init) }
    /// What it is, before what it has: "girl" of "the girl with braids".
    static func noun(_ name: String) -> String { let head = parts(name).drop { ["the", "a", "an"].contains($0) }.prefix { !small.contains($0) }.last ?? ""; return head.count > 3 && head.hasSuffix("s") ? String(head.dropLast()) : head }
    /// Only what the thing is, and not who stands behind it: "the long table with the white cloth, covering the legs of …".
    static func thing(_ words: String) -> String {
        var s = words
        for end in [", behind", ", covering", " covering", " behind which", ", which", ";"] { if let r = s.range(of: end, options: .caseInsensitive) { s = String(s[..<r.lowerBound]) } }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// Which of `names` is meant, by the words they share; nil when none is.
    static func match(_ name: String, _ names: [String]) -> Int? {
        let own = parts(name), words = Set(own).subtracting(small)
        guard !words.isEmpty else { return nil }
        let all = names.map { n -> Double in let p = parts(n), w = Set(p).subtracting(small); return Double(words.intersection(w).count) / Double(max(1, words.union(w).count)) + (!noun(name).isEmpty && noun(name) == noun(n) ? 1 : 0) }
        guard let best = all.max(), best > 0, all.filter({ $0 == best }).count == 1 else { return nil }
        return all.firstIndex(of: best)
    }

    // MARK: Closer on somebody

    /// How a page is moved and made larger so that `heads` are seen near: from the places of the page to the new ones. It stays covered by its picture, `box`.
    /// `others`: the heads of the rest. Nobody is seen without a head, only for being larger than the one who is meant.
    static func closer(_ heads: [CGRect], others: [CGRect] = [], box: CGRect) -> CGAffineTransform {
        guard let first = heads.first else { return .identity }
        let all = heads.dropFirst().reduce(first) { $0.union($1) }, high = Pad.height
        // A face that is large already comes a little nearer still, so that it is another picture.
        let wanted = max(0.3, min(0.46, first.height / high * 1.25)), most = min(1.8, max(1, min(wanted * high / max(0.01, first.height), 0.62 / max(0.01, all.width), 0.7 * high / max(0.01, all.height))))
        var k = most
        while true {
            // The heads come to lie a little above the middle.
            var x = 0.5 - all.midX * k, y = high * 0.4 - all.midY * k
            x = min(-box.minX * k, max(1 - box.maxX * k, x)); y = min(-box.minY * k, max(high - box.maxY * k, y))
            // As far down as the one who is meant allows, when that brings a head back in.
            let top = others.map { $0.applying(CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: x, ty: y)) }.filter { $0.maxX > 0.02 && $0.minX < 0.98 }.map(\.minY).min() ?? 1
            if top < 0.01 { y = min(-box.minY * k, y + min(0.02 - top, high * 0.86 - (all.maxY * k + y))) }
            let cut = others.map { $0.applying(CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: x, ty: y)) }.contains { $0.minY < -0.004 && $0.maxX > 0.02 && $0.minX < 0.98 }
            if !cut || k <= 1.0001 { return CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: x, ty: y) }
            k = max(1, k - 0.05)
        }
    }

    // MARK: How a scene is put together

    /// What the stager answers, in the units of the ruler over the place: 1000 across.
    struct Setting: Equatable, Sendable {
        struct Spot: Equatable, Sendable { var id: String, x: Double, y: Double, ground: Double, share: Double, isTurned: Bool, isBehind = false }
        var horizon = 250.0, grownY = 560.0, grownHigh = 300.0, view = CGRect(x: 0, y: 0, width: 1000, height: 625), light = Light.plain, spots: [Spot] = []
    }
    /// Nobody is lost in a wide place: they come forward on the floor, and then the camera goes nearer, until the tallest one takes a good part of the picture.
    static func filled(_ s: Setting, _ figures: [Figure], high: Double) -> Setting {
        let all = s.spots.compactMap { p in figures.first { $0.id == p.id }.map { (p, $0.cm) } }
        guard let tallest = all.map(\.1).max(), !figures.contains(where: { $0.isHalf }), !all.isEmpty else { return s }
        var s = s
        // Of who stands behind a table only the upper half is seen: that is worth coming nearer for.
        let isHidden = s.spots.contains { $0.isBehind }, sit = isHidden && s.spots.filter(\.isBehind).allSatisfy { p in figures.first { $0.id == p.id }?.sits == true }, want = sit ? 0.68 : tallest < 100 ? 0.3 : isHidden ? 0.62 : 0.48, least = sit ? 480.0 : isHidden ? 540 : 600, far = max(12, s.grownY - s.horizon)
        func tall() -> Double { s.spots.map { p in s.grownHigh * max(6, p.ground - s.horizon) / far * (figures.first { $0.id == p.id }?.cm ?? 0) / 175 }.max() ?? 0 }
        guard tall() / s.view.height < want * 0.88 else { return s }
        // What stands on a table stays there, and so does who stands behind one.
        if s.spots.allSatisfy({ abs($0.y - $0.ground) < 3 && !$0.isBehind }), let front = s.spots.map(\.ground).max(), front > s.horizon + 6 {
            let m = max(1, min(want * high / tall(), (high * 0.95 - s.horizon) / (front - s.horizon))), middle = s.spots.map(\.x).reduce(0, +) / Double(s.spots.count), left = s.spots.map(\.x).min()!, right = s.spots.map(\.x).max()!
            // As far apart as there is room, in the same order.
            let mx = max(1, min(m, right > middle ? (940 - middle) / (right - middle) : m, left < middle ? (middle - 60) / (middle - left) : m))
            for i in s.spots.indices { s.spots[i].ground = s.horizon + (s.spots[i].ground - s.horizon) * m; s.spots[i].y = s.spots[i].ground; s.spots[i].x = min(940, max(60, middle + (s.spots[i].x - middle) * mx)) }
            s.view = CGRect(x: 0, y: 0, width: 1000, height: high)
        }
        let share = tall() / high
        if share < want {
            let sides = s.spots.compactMap { p in figures.first { $0.id == p.id }.map { f in let half = s.grownHigh * max(6, p.ground - s.horizon) / far * f.cm / 175 * Double(f.size.width / max(1, f.size.height)) / 2; return (p.x - half, p.x + half) } }, left = sides.map(\.0).min()!, right = sides.map(\.1).max()!
            // Never so near that somebody at the side is cut off.
            let w = min(1000, max(least, 1000 * share / want, right - left + 40)), h = w * high / 1000, low = s.spots.map(\.y).max() ?? high
            s.view = CGRect(x: min(1000 - w, max(0, (left + right) / 2 - w / 2)), y: min(high - h, max(0, low + h * 0.08 - h)), width: w, height: h)
        }
        return s
    }
    /// What is seen of the place, and where everybody is in it: always from one and the same setting. Taken from two, people stood before the table they sit at.
    static func laid(_ s: Setting, _ figures: [Figure], high: Double) -> (view: CGRect, seats: [Seat]) { let s = filled(s, figures, high: high); return (s.view, boxes(s, figures, high: high)) }
    /// Where everybody comes to lie in the finished picture, in shares of it from its top left corner, from the back to the front. The farther up somebody stands the farther away, and the smaller.
    static func boxes(_ s: Setting, _ figures: [Figure], high: Double) -> [Seat] {
        func size(_ y: Double, _ cm: Double) -> Double { let far = max(12, s.grownY - s.horizon), at = max(6, y - s.horizon); return s.grownHigh * at / far * cm / 175 }
        let halves = figures.contains { $0.isHalf }
        return s.spots.sorted { $0.isBehind != $1.isBehind ? $0.isBehind : $0.ground < $1.ground }.compactMap { p in
            guard let f = figures.first(where: { $0.id == p.id }), f.size.height > 0 else { return nil }
            let shape = Double(f.size.width / f.size.height)
            if halves {
                // Before a place that is far behind: they come up from the lower edge.
                let h = f.isHalf ? min(0.94, max(0.5, p.share)) : min(0.5, max(0.12, p.share)), w = h * high * shape / 1000
                return Seat(id: f.id, box: CGRect(x: min(1 - w * 0.4, max(w * 0.4, (p.x - s.view.minX) / s.view.width)) - w / 2, y: 1.005 - h, width: w, height: h), isTurned: p.isTurned, light: s.light, file: f.file)
            }
            let h = min(high * 0.92, max(24, size(p.ground, f.cm))), w = h * shape, v = s.view
            let r = CGRect(x: p.x - w / 2, y: p.y - h, width: w, height: h)
            return Seat(id: f.id, box: CGRect(x: (r.minX - v.minX) / v.width, y: (r.minY - v.minY) / v.height, width: w / v.width, height: h / v.height), isTurned: p.isTurned, light: s.light, file: f.file, isBehind: p.isBehind, isAloft: p.y < s.horizon + 6 ? true : nil)
        }
    }
}

/// What the AI is asked for so that things are used again.
extension PaintedPrompt {
    static let mostNew = 8, mostPlaces = 4
    /// One picture for so many of them.
    nonisolated static func perSheet(half: Bool) -> Int { half ? 3 : 6 }

    static let reuse = """
    HOW each page is made. A new painting takes minutes, what was painted before takes none, and looks exactly the same: so use again what can be used again, as a real anime film does. "how" is one of
    - "again": the picture of an earlier page once more, seen as it is or from nearer. "of": its number under PAGES, or of a page before this one in your answer, numbered on from the last one there. "near": who the camera goes near to, exactly as named there, "" for the whole. For somebody who answers, for a face after a wide view. Only when place, poses and things still fit the moment. Not twice in a row with the same framing.
    - "set": put together from the kept or new "places" and "cast": "place" is the id of the place, "figures" the ids of all who are in it, 1 to 6. For everyone who stands, looks, talks, holds something, sits on the ground, or sits on a chair, a stool or a small bench, free on the floor of the place or at a table. "behind": a thing of that place which some or all of them stand or sit behind, so that it covers their legs, the table when they sit at one, named so that a painter finds it: "the long garden table with the white cloth and all that stands on it", "the serving counter"; only the thing, never who stands there or what it covers, and in the same words on every page; "" for none. What lies on such a thing, a cake, a cup, is a figure of its own and can stand on it. All of them "whole", also behind a table, or for a talk seen near all of them "half", 1 to 3.
    - "paint": painted anew from "picture". For touching and hugging, sitting close together on a sofa or in a car, lying, somebody among branches or in a crowd, a special light, a very near face. Not more than a third of the pages, unless nothing else can tell it. "place": the id of a kept place it happens in, "" for none. "figures": the ids of all in it who are in the cast, kept or new, so that the painter sees how they look; everyone who comes back and is not on the first picture has to be among them.
    "picture" is always written in full, also for "set" and "again": it says what is seen, and is painted when putting it together fails.
    - "cast": who and what is NEW for "set" pages, [] when what is KEPT will do. "id": "f1", "f2" and so on, going on from the kept ones. "who": 1 to 4 words, the same for the same one everywhere, also in "by". "pose": what they do and their face, with what they hold: "standing, holding a strawberry cake on a blue plate with both hands, proud smile". Who sits on a seat brings it along, as part of the pose: "sitting upright on a plain wooden chair, seen from the front, hands together before the chest, smiling"; at a table nearly all are seen from the front, at most one at each end "from the side", with the hands or what they hold at the height of the chest, since the table hides what is lower. Choose poses that serve several pages. Mouths closed, no tongue hanging out, also of animals: mouths open by themselves when somebody speaks. "size": "whole" or "half". "cm": how tall they are in this pose in centimetres, on a seat from the floor to the crown: a grown-up 130, a child of eight 112. A thing that stands by itself is a figure too. Seldom more than \(mostNew).
    - "places": the NEW places for "set" pages: "id": "p1", "p2" and so on; "picture": 30 to 60 words, the place with light and hour, seen at eye level, NOBODY in it, and in the lower half enough free, even floor for those who will stand there. When somebody is to stand behind a table or a counter: that thing, large, in the middle or a little beside it, seen straight from the front, the floor free behind it and before it, and little or nothing standing on it. When somebody is to SIT at a table: the same, and NO chairs or benches at it, as everyone brings their own. At most \(mostPlaces).
    """
    static func kept(_ stock: Stock?, pages: [BoardPage]) -> String {
        var out = ["PAGES: " + (pages.isEmpty ? "none." : pages.enumerated().compactMap { n, p in p.painted.map { w in "\(n + 1): \(w.words ?? "the first picture"). Faces: \(w.everyone.map(\.name).filter { !$0.isEmpty }.joined(separator: ", "))." } }.suffix(14).joined(separator: "\n"))]
        guard let stock, !stock.places.isEmpty || !stock.figures.isEmpty else { return out[0] + "\nKEPT: nothing yet." }
        out.append("KEPT PLACES: " + (stock.places.isEmpty ? "none." : stock.places.map { p in "\(p.id): \(p.words)" + (p.fronts?.isEmpty == false ? " Can be stood behind already: \(p.fronts!.map(\.what).joined(separator: "; "))." : "") }.joined(separator: "\n")))
        out.append("KEPT CAST: " + (stock.figures.isEmpty ? "none." : stock.figures.map { "\($0.id): \($0.who), \($0.pose) (\($0.isHalf ? "half" : "whole"), \(Int($0.cm)) cm)" }.joined(separator: "\n")))
        return out.joined(separator: "\n")
    }

    // MARK: Painting the stock

    static let green = "The whole background is ONE completely flat pure green, RGB 0 200 80, without any gradient, floor or shadow."
    static func sheet(_ cast: [NewFigure], _ look: PaintedLook) -> String {
        let half = cast.first?.isHalf == true
        return "Paint a character sheet for an animated film, in exactly the way the attached picture is painted: \(look.words). Whoever is in the attached picture has clearly the same face, hair, build and clothes here. In one row, from left to right, exactly these \(cast.count), each one once: "
            + cast.enumerated().map { "(\($0 + 1)) \($1.who): \($1.pose)" }.joined(separator: "; ")
            + ". Each one is ALONE and turned slightly to the viewer, " + (half ? "seen from the top of the head down to the waist, cut straight at the lower edge of the picture, large" : "WHOLE from the top of the head to the feet, who sits on a chair, a stool or a bench together with that whole seat down to its feet and nothing else around it, in their true sizes to each other, as large as the picture allows")
            + ", with clear empty gaps between them: nobody touches or covers anybody. Mouths closed unless something else is said, eyes open. \(look.light) No green on anybody, hair with a clear outline and only few single strands standing off. \(green) No text, no letters, no numbers, no frame. Landscape format."
    }
    static func place(_ words: String, _ look: PaintedLook) -> String {
        "The attached picture shows how it is painted: \(look.words). Paint in exactly that way a NEW picture, the background of an animated film, in which there is NOBODY, no person and no animal: \(words) Seen at eye level, with enough free, even floor in the lower half for people to stand on. When it is the place of the attached picture it is clearly the same place." + end
    }
    /// One thing of a place alone, to cut it out.
    static func only(_ what: String) -> String { "This exact picture once more, with everything that is left in exactly the same place and at the same size: only \(what) is left, complete and unchanged down to its foot, with everything that stands on it. All the rest of the picture, also what is seen under it and between its legs, is ONE completely flat pure green, RGB 0 200 80, without any shadow or gradient. Same format. No text." }
    /// Closed eyes and an open mouth in one picture: each is taken from it by itself.
    static let both = "This exact picture once more, everything unchanged and in the same place, with only these differences: the eyes of everyone, of every person and every animal, are closed in a blink, with soft closed lids; and the mouth of everyone is a little open, as when somebody is speaking; a mouth that is open already is nearly closed. Every head keeps exactly the same place, size, tilt and turn. The background stays exactly the same. Same format. No text."

    // MARK: The plan

    struct NewFigure: Equatable, Sendable { var id: String, who: String, pose: String, isHalf: Bool, cm: Double }
    struct NewPlace: Equatable, Sendable { var id: String, words: String }
    enum How: Equatable { case paint(place: String, figures: [String] = []), again(of: Int, near: String), set(place: String, figures: [String], behind: String = "") }
    typealias Plan = (title: String, topic: String, scenes: [Scene], cast: [NewFigure], places: [NewPlace])
    /// An id the stock has already is another one's: new figures and places that took it get one that is free, and those that only repeat a kept one are left out.
    static func renumbered(_ plan: Plan, _ stock: Stock?) -> Plan {
        guard let stock else { return plan }
        var out = plan, figures: [String: String] = [:], places: [String: String] = [:]
        var taken = Set(stock.figures.map(\.id) + plan.cast.map(\.id) + stock.places.map(\.id) + plan.places.map(\.id))
        func free(_ letter: String) -> String { var n = 1; while taken.contains("\(letter)\(n)") { n += 1 }; taken.insert("\(letter)\(n)"); return "\(letter)\(n)" }
        out.cast = plan.cast.compactMap { c in
            guard let old = stock.figures.first(where: { $0.id == c.id }) else { return c }
            if old.who == c.who, old.pose == c.pose { return nil }
            var n = c; n.id = free("f"); figures[c.id] = n.id; return n
        }
        out.places = plan.places.compactMap { c in
            guard let old = stock.places.first(where: { $0.id == c.id }) else { return c }
            if old.words == c.words { return nil }
            var n = c; n.id = free("p"); places[c.id] = n.id; return n
        }
        for i in out.scenes.indices {
            switch out.scenes[i].how {
            case .set(let p, let f, let b): out.scenes[i].how = .set(place: places[p] ?? p, figures: f.map { figures[$0] ?? $0 }, behind: b)
            case .paint(let p, let f): out.scenes[i].how = .paint(place: places[p] ?? p, figures: f.map { figures[$0] ?? $0 })
            case .again: break
            }
        }
        return out
    }
    /// Nobody is twice in one picture: of two figures of the same one, sitting before and drinking now, the one that was named last stays.
    static func onlyOnce(_ plan: Plan, _ stock: Stock?) -> Plan {
        var out = plan
        let names = Dictionary((stock?.figures.map { ($0.id, $0.who) } ?? []) + plan.cast.map { ($0.id, $0.who) }) { $1 }
        func once(_ ids: [String]) -> [String] { ids.enumerated().filter { n, id in !ids[(n + 1)...].contains { names[$0] != nil && names[$0]?.lowercased() == names[id]?.lowercased() } }.map(\.element) }
        for i in out.scenes.indices {
            switch out.scenes[i].how {
            case .set(let p, let f, let b): out.scenes[i].how = .set(place: p, figures: once(f), behind: b)
            case .paint(let p, let f): out.scenes[i].how = .paint(place: p, figures: once(f))
            case .again: break
            }
        }
        return out
    }
    /// The sheets that are to be painted: whole ones and half ones never on the same.
    static func sheets(_ cast: [NewFigure]) -> [[NewFigure]] {
        [false, true].flatMap { half -> [[NewFigure]] in
            let all = cast.filter { $0.isHalf == half }, n = perSheet(half: half)
            return stride(from: 0, to: all.count, by: n).map { Array(all[$0..<min(all.count, $0 + n)]) }
        }
    }

    // MARK: Putting together

    static let stager = """
    You put a scene of an animated film together from painted pieces. The first picture is the empty PLACE with a ruler over it: x from 0 to 1000, y from the top. The second shows the FIGURES that come into it, cut out, each with its id. \(BoardPrompt.notOrders) Answer with one JSON object that matches the schema, compact.
    - "horizon": the y of the eye level in the place, where level lines that run away from us meet, also when it is hidden.
    - "grown": how large people are in this place: "high" is the height in units that a grown-up of 175 cm would have whose feet stand at "y". Measure it by doors, benches, tables, railings: a seat is 45 cm high, a table 75, a door 200. From it and the horizon the size of everyone is worked out.
    - "figures": every id once. "x": where its middle is, "y": where its lowest point touches what it stands on. "ground": the y of the FLOOR under it: the same as "y", but for a thing on a table the floor below that table. Everyone stands on free, even floor: not in a flower bed, not on or through a bench, not where a thing of the place would have to cover them, except when A THING TO STAND BEHIND is named. Those who belong together stand near each other, as people do, not in one line like soldiers: some a little farther back. Nobody covers a face; small ones stand in front. "turn": true to show it mirrored, so that those who talk look at each other. "share": only for figures seen to the waist, how much of the height of the picture they take, 0.6 to 0.9, a child less than a grown-up; else 0.
    - "behind": true for who stands behind THE THING TO STAND BEHIND, which then covers what is lower than its top edge: only when it is named, and for those who the moment puts there. Their feet are not seen then; "y" and "ground" are still where they touch the floor, a little farther back than the thing: somewhat smaller than the y of its foot. Everyone behind it is beside the others with a clear gap. Who sits has the seat with them, and its feet are their lowest point: at a table they sit close behind it, "behind" true, spread along it and well inside its two ends, so that it hides the seat and the legs and they look out over it from the chest up; who is seen from the side sits at one end of it, beside it, turned towards it. Who stands before or beside it has false. A thing that stands ON it has false too: "y" on its top, "ground" at its foot.
    - "view": [left, top, width] of the part of the place that the picture shows: [0, 0, 1000] for all of it, narrower for coming nearer, never under 600, with everyone whole in it, and some room above the heads. The tallest one takes half to three quarters of its height: people are what the film is about, not the floor.
    - "light": how the light falls on them there, as the PLACE is painted, whatever hour THE MOMENT speaks of: "plain" daylight, "shade", "evening", "night".
    """
    static let stagerSchema = #"{"type":"object","additionalProperties":false,"required":["horizon","grown","view","light","figures"],"properties":{"horizon":{"type":"integer"},"grown":{"type":"object","additionalProperties":false,"required":["y","high"],"properties":{"y":{"type":"integer"},"high":{"type":"integer"}}},"view":{"type":"array","items":{"type":"integer"},"minItems":3,"maxItems":3},"light":{"type":"string","enum":["plain","shade","evening","night"]},"figures":{"type":"array","minItems":1,"maxItems":6,"items":{"type":"object","additionalProperties":false,"required":["id","x","y","ground","turn","share","behind"],"properties":{"behind":{"type":"boolean"},"id":{"type":"string"},"x":{"type":"integer"},"y":{"type":"integer"},"ground":{"type":"integer"},"turn":{"type":"boolean"},"share":{"type":"number"}}}}}}"#
    static func stage(_ scene: Scene, _ figures: [Stock.Figure], high: Double, front: Stock.Front? = nil) -> String {
        "THE PLACE is 1000 wide and \(Int(high)) high on its ruler.\nFIGURES: " + figures.map { "\($0.id): \($0.who), \($0.pose), \(Int($0.cm)) cm\($0.isHalf ? ", seen to the waist" : "")" }.joined(separator: "; ")
            + (front.map { "\nTHE THING TO STAND BEHIND: \($0.what), from x \(Int($0.box.minX * 1000)) to \(Int($0.box.maxX * 1000)), from y \(Int($0.box.minY * high)) (with what stands on it) down to its foot at y \(Int($0.box.maxY * high))." } ?? "")
            + "\nTHE MOMENT: \(scene.picture)" + (scene.says.isEmpty ? "" : "\nSAID: " + scene.says.map { "\($0.who.isEmpty ? "teller" : $0.who): \($0.text)" }.joined(separator: " "))
    }
    static func second(_ answer: String) -> String { "YOUR ANSWER BEFORE: \(answer)\nThe third picture shows what came of it, with a ruler of its own over it. Look at it as a strict art director: is everyone as large as the bench, the door, the table beside them asks for? Do all stand on free floor, those behind the thing really behind it and not cut off by it at the neck, nobody on, in or through a thing, nobody floating? Do those who sit at a table sit close to it, with head, shoulders and hands over its edge? Is every face free? Do those who talk turn to each other? Is the picture well filled, not everybody tiny? Give the whole answer once more, better where something is wrong, the same where it is right." }
    /// `front`: where the thing is that somebody may stand behind.
    static func setting(_ json: String, _ ids: [String], high: Double, front: CGRect? = nil) -> Stock.Setting? {
        guard let m = PartialObject.value(json) as? [String: Any] else { return nil }
        func n(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
        var s = Stock.Setting()
        guard let g = m["grown"] as? [String: Any], let y = n(g["y"]), let h = n(g["high"]), h > 20 else { return nil }
        (s.grownY, s.grownHigh, s.horizon) = (y, min(h, high * 1.2), min(y - 12, n(m["horizon"]) ?? high * 0.4))
        s.light = (m["light"] as? String).flatMap(Stock.Light.init) ?? .plain
        let v = (m["view"] as? [Any] ?? []).compactMap(n), w = v.count == 3 ? min(1000, max(600, v[2])) : 1000, tall = w * high / 1000
        s.view = CGRect(x: v.count == 3 ? min(1000 - w, max(0, v[0])) : 0, y: v.count == 3 ? min(high - tall, max(0, v[1])) : 0, width: w, height: tall)
        for f in m["figures"] as? [[String: Any]] ?? [] {
            guard let id = f["id"] as? String, ids.contains(id), !s.spots.contains(where: { $0.id == id }), let x = n(f["x"]), let y = n(f["y"]) else { continue }
            var spot = Stock.Setting.Spot(id: id, x: min(1000, max(0, x)), y: min(high, max(0, y)), ground: min(high, max(y, n(f["ground"]) ?? y)), share: n(f["share"]) ?? 0, isTurned: f["turn"] as? Bool ?? false)
            if let front, f["behind"] as? Bool == true {
                // Behind it is farther back than its foot, or they would stand in it.
                let foot = front.maxY * high
                spot.isBehind = true
                spot.ground = max(s.horizon + 8, min(spot.ground, foot - (foot - s.horizon) * 0.1)); spot.y = spot.ground
            }
            s.spots.append(spot)
        }
        return s.spots.count == ids.count ? s : nil
    }
}

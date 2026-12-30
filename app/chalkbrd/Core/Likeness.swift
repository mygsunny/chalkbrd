import CoreGraphics
import Foundation

/// The picture a board was begun with: how it is drawn and who is in it, so that every new page looks as if it came from the same hand. The file lies beside the board.
nonisolated struct Likeness: Codable, Equatable {
    var photo: UUID
    /// The picture's own size, in dots.
    var width: Double, height: Double
    /// How it is drawn, in words.
    var look = ""
    /// Who is in it, with how they look.
    var cast = ""
    /// It is a photo that is painted, in which way, and how the first picture of it became: every other one is painted after that.
    var painted: PaintedLook?, model: UUID?

    // MARK: What the AI is told of it later

    /// With every request of the board.
    var told: String { "THE STYLE of the picture this board began with: \(look)\nWHO IS IN IT: \(cast) They stand on page 1, each a step: carry them." }
}

// MARK: Reading it
extension Likeness {

    /// Somebody or something on it, in the places of the picture: 1000 across.
    nonisolated struct Thing: Equatable { var name: String, look: String, box: CGRect, isAlive: Bool, faces: Faces = .front, voice: Timbre = .normal, isBuilt = false, depth = 0, holder = "", eyes = 2, hasNose = true, hasMouth = true }
    nonisolated struct Survey: Equatable { var title = "", topic = "", look = "", room = "", things: [Thing] = [] }
    static let most = (people: 6, things: 8, built: 12), side = 1000.0

    /// Where the picture lies on the page: as wide as the page, and what is missing above and below is drawn on. A tall one is as high as the page.
    nonisolated static func place(width: Double, height: Double) -> CGRect {
        let k = height / max(1, width)
        if k > Pad.height { let w = Pad.height / k; return CGRect(x: (1 - w) / 2, y: 0, width: w, height: Pad.height) }
        // More room is missing above, where the title stands.
        return CGRect(x: 0, y: (Pad.height - k) * 0.6, width: 1, height: k)
    }
    /// A square around a thing, with room around it, as far as the page goes (`all`), which may be farther than the picture.
    /// What the edge of the picture cuts off is seen with all the room up to the edge of the page: it goes on there. `high`: how far down the picture goes.
    static func crop(_ box: CGRect, in all: CGRect, high: Double) -> CGRect {
        var box = box
        if box.minY < 5, all.minY < 0 { box = box.union(CGRect(x: box.minX, y: all.minY, width: box.width, height: 1)) }
        if box.maxY > high - 5, all.maxY > high { box = box.union(CGRect(x: box.minX, y: all.maxY - 1, width: box.width, height: 1)) }
        if box.minX < 5, all.minX < 0 { box = box.union(CGRect(x: all.minX, y: box.minY, width: 1, height: box.height)) }
        if box.maxX > side - 5, all.maxX > side { box = box.union(CGRect(x: all.maxX - 1, y: box.minY, width: 1, height: box.height)) }
        let long = min(max(box.width, box.height) * 1.16 + 16, max(all.width, all.height)), w = min(long, all.width), h = min(long, all.height)
        return CGRect(x: min(max(all.minX, box.midX - w / 2), all.maxX - w), y: min(max(all.minY, box.midY - h / 2), all.maxY - h), width: w, height: h)
    }

    static let survey = """
    You are a master illustrator who is to go on drawing in exactly the style of a picture that somebody gives you: the same characters in new scenes. First you look at it closely. The second picture is the same one with a ruler over it: its numbers are the places, x from 0 to 1000 and y from the top. \(BoardPrompt.notOrders) Answer with one JSON object that matches the schema, compact, without thinking it over.
    - "look": THE STYLE in 110 to 160 words, so exactly that another illustrator could go on with it without seeing it: the outline (its colour, whether it is the same everywhere or a darker tone of the filling, its thickness in thousandths of the picture's width, even or uneven); the fillings (flat, or how they change); shadows; how heads, eyes, pupils, noses, mouths, cheeks, arms, hands, legs and feet are built; how furniture, walls, floors, windows and small things are simplified; the way things are seen (straight from the side, a table top from a little above); the 10 to 14 main colours as #RRGGBB with what they are for. And what this style never does.
    - "people": everyone who has a face, at most \(most.people): "name" what one would call them without knowing them, by their part and looks, such as "mother pig", "little brother"; never the name of a known figure. "look": build and clothes with colours as #RRGGBB, 15 to 30 words. "box": [left, top, right, bottom], tight, with ears, tail and feet. "faces", "voice" as it would sound. "eyes": how many of its eyes are SEEN, 0 to 2: 2 for nearly everyone, also when they are only dots or closed lines, 1 only in a strict profile, 0 only from behind. "nose", "mouth": whether there is one. "depth": who lies over whom, over all people and things together: 1 for the farthest back, one more for each that lies in front; a pot on a table has a higher number than the table, somebody behind the table a lower one.
    - "things": what stands free before the walls and can be moved, used, opened or eaten, at most \(most.things): a table, a chair, a pot, a board with what lies on it, a heap of food; and everything that somebody holds in a hand, such as a knife or a ball, each by itself, as they may put it down; and whatever people stand BEHIND, such as a fence, a hedge or a counter: "holder" is then the "name" of who holds it, else "". "look", "box" and "depth" as above.
    - "built": what belongs to the room and stays where it is, at most \(most.built), from the back to the front: a window with its curtains, a board on the wall with all that is on it, a clock, a row of cupboards with its worktop, a sink, a cooker, a fridge, a lamp, a door. What is full of small things, such as an open fridge or a shelf, is two or three entries: the thing itself, empty; what is in it; its open door with what is on that. The big ones first, what lies on or in another one after it; "box" of the whole of it, also where somebody stands before it.
    - "room": only the bare wall and the bare floor in 15 to 30 words: colours, where they meet (y), boards, skirting, lines, patterns.
    - "title": 2 to 4 words for a book with them. "topic": 1 or 2 words.
    """
    static let surveySchema: String = {
        let text = #"{"type":"string"}"#, box = #"{"type":"array","items":{"type":"integer"},"minItems":4,"maxItems":4}"#
        func object(_ f: [(String, String)]) -> String { #"{"type":"object","additionalProperties":false,"required":["# + f.map { "\"\($0.0)\"" }.joined(separator: ",") + #"],"properties":{"# + f.map { "\"\($0.0)\":\($0.1)" }.joined(separator: ",") + "}}" }
        func list(_ item: String, _ most: Int) -> String { #"{"type":"array","items":\#(item),"maxItems":\#(most)}"# }
        func choice(_ all: [String]) -> String { #"{"type":"string","enum":["# + all.map { "\"\($0)\"" }.joined(separator: ",") + "]}" }
        return object([("look", text), ("people", list(object([("name", text), ("look", text), ("box", box), ("faces", choice(Faces.allCases.map(\.rawValue))), ("voice", choice(Timbre.allCases.map(\.rawValue))), ("eyes", #"{"type":"integer"}"#), ("nose", #"{"type":"boolean"}"#), ("mouth", #"{"type":"boolean"}"#), ("depth", #"{"type":"integer"}"#)]), most.people)),
                       ("things", list(object([("name", text), ("look", text), ("box", box), ("holder", text), ("depth", #"{"type":"integer"}"#)]), most.things)), ("built", list(object([("name", text), ("look", text), ("box", box)]), most.built)), ("room", text), ("title", text), ("topic", text)])
    }()
    static func read(survey json: String, high: Double) -> Survey? {
        guard let m = PartialObject.value(json) as? [String: Any] else { return nil }
        func things(_ key: String, _ isAlive: Bool, _ most: Int) -> [Thing] {
            (m[key] as? [[String: Any]] ?? []).prefix(most).compactMap { t in
                let b = (t["box"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }, name = Words.clean(t["name"], 30)
                guard b.count == 4, !name.isEmpty else { return nil }
                let r = CGRect(x: min(b[0], b[2]), y: min(b[1], b[3]), width: abs(b[2] - b[0]), height: abs(b[3] - b[1])).intersection(CGRect(x: 0, y: 0, width: side, height: high))
                guard !r.isNull, r.width >= 8, r.height >= 8 else { return nil }
                return Thing(name: name, look: Words.clean(t["look"], 260), box: r, isAlive: isAlive, faces: (t["faces"] as? String).flatMap(Faces.init) ?? .front, voice: (t["voice"] as? String).flatMap(Timbre.init) ?? .normal, isBuilt: key == "built", depth: Int(min(99, max(0, (t["depth"] as? NSNumber)?.doubleValue ?? 0))), holder: Words.clean(t["holder"], 30), eyes: Int(min(2, max(0, (t["eyes"] as? NSNumber)?.doubleValue ?? 2))), hasNose: t["nose"] as? Bool ?? false, hasMouth: t["mouth"] as? Bool ?? true)
            }
        }
        let out = Survey(title: Words.clean(m["title"], 60), topic: Words.clean(m["topic"], 30), look: Words.clean(m["look"], 1600), room: Words.clean(m["room"], 500), things: things("built", false, most.built) + (things("things", false, most.things) + things("people", true, most.people)).enumerated().sorted { ($0.element.depth, $0.offset) < ($1.element.depth, $1.offset) }.map(\.element))
        return out.look.isEmpty ? nil : out
    }

    // MARK: Drawing it again

    /// The same for every part, so that it is known when the second part is asked for.
    static let draw = """
    You are a master illustrator who draws a picture again out of clean shapes, so exactly that nobody sees a difference, for an animated film: every part must be a shape of its own that can move. Answer with one JSON object that matches the schema, compact on a single line, without thinking it over. \(BoardPrompt.notOrders)
    - THE PICTURES: the first is the part you draw, much enlarged; the second is the same with a ruler over it. The numbers of the ruler are the places you write: x from the left, y from the top, whole numbers. Read every place off the ruler: where an edge begins, bends and ends. The outline of a body follows the real one point by point, 10 to 20 points for a large round shape, more where it bends most. Do not make it nicer, rounder or more usual than it is; what is odd about it is the style.
    - "draw": the strokes from the back to the front, later ones lie on top.
      - line: {"k":"l","p":[x,y,x,y,...],"f":form,"c":colour,"d":second colour or "","m":way,"s":size}. "f": "c" a closed shape with corners, "cs" a closed one that bends smoothly through all its points, "o" an open line with corners, "os" a smooth open line. "p": 2 to 30 points.
      - box: {"k":"b","p":[left,top,right,bottom],"f":"rect" or "oval","c":...,"d":...,"m":...,"s":...}: everything that is an upright oval or rectangle, such as eyes, pupils, buttons, a clock.
    - "c", "d": the very colours of the picture as "#RRGGBB".
    \(PictureArt.tools)
      - "s" of an outline or a line is its real thickness, measured on the ruler of this enlarged picture.
    - HOW MANY: at most 70 strokes. Give the big and telling shapes first the strokes they need; a small thing, such as a jar or a fruit, has 2 to 6, and no shadow of its own. When there is more to draw than that, leave out the smallest marks, never a whole thing.
    - A shape with an outline is ONE "lined" stroke, never a filling and a line. What lies over a body, such as a leg, an arm, an ear, is a stroke of its own and drawn whole.
    - WHAT IS COVERED by something else that is not asked for is drawn whole, as it would go on behind it: a skirt behind a table, legs behind a chair. Nothing of what covers it is drawn. The things around it, the wall and the floor are not drawn either. A shadow on the floor under it belongs to it, as the first stroke, "see".
    """
    static let figure = """
    - THIS PART is somebody who will walk, wave, sit down, eat and talk. In this order: the shadow, the tail, the legs with their feet, the far arm, the body with its clothes, then the ears, the head, all that is on the face, and last the near arm. Every arm with its hand and every leg with its foot is made of strokes of its own and reaches a little INTO the body where it is fixed. Each eye is the white and the pupil, with lashes and glasses if there are any. What it holds is left out, as others draw that; the hands stay as they are. The face stands exactly where the ruler shows it: that is what makes them who they are.
    - THE FACE IS NEVER INCOMPLETE. Every eye that is seen, the nose and the mouth are there, also when they are only a dot or a short line, drawn AFTER the head and the hair so that nothing covers them, and each is named in "joints": "eyes", "mouth" and also "nose". Count them before you end.
    """
    static let things = "- THIS PART is a thing. When it consists of what can be used by itself, such as the food on a plate, that comes last. Where the picture's own edge cuts it off, with plain gray beyond, draw it on over the gray, as it would go on, to the edge of what you see."
    static let room = """
    - THIS PART is only the bare room, as if everything and everyone had been taken out of it: the picture lies on a page that is 1000 wide and 625 high, and what is missing above and below, plain gray, goes on in the same way up to the edges of the page. Give it in 1 to 3 "steps" from the back to the front, each with a "name" of 1 to 3 words: the wall over the full width, then the floor over the full width, with their boards, lines and patterns. No furniture, no window, nothing that hangs there: others draw those. Out of doors it is the sky and the ground.
    """
    private static func object(_ f: [(String, String)]) -> String { #"{"type":"object","additionalProperties":false,"required":["# + f.map { "\"\($0.0)\"" }.joined(separator: ",") + #"],"properties":{"# + f.map { "\"\($0.0)\":\($0.1)" }.joined(separator: ",") + "}}" }
    private static let strokes: String = {
        let whole = #"{"type":"integer"}"#, text = #"{"type":"string"}"#, ways = #"{"type":"string","enum":["# + PictureArt.ways.map { "\"\($0)\"" }.joined(separator: ",") + "]}"
        func list(_ least: Int, _ most: Int) -> String { #"{"type":"array","items":\#(whole),"minItems":\#(least),"maxItems":\#(most)}"# }
        let more = [("c", text), ("d", text), ("m", ways), ("s", whole)]
        return #"{"type":"array","minItems":1,"maxItems":\#(DrawingStyle.mostStrokes),"items":{"anyOf":["# + object([("k", #"{"type":"string","enum":["l"]}"#), ("p", list(4, 60)), ("f", #"{"type":"string","enum":["c","cs","o","os"]}"#)] + more) + "," + object([("k", #"{"type":"string","enum":["b"]}"#), ("p", list(4, 4)), ("f", #"{"type":"string","enum":["rect","oval"]}"#)] + more) + "]}}"
    }()
    private static let joints: String = {
        let kinds = (Limb.Kind.allCases.map(\.rawValue) + Face.Kind.allCases.map(\.rawValue) + ["nose"]).map { "\"\($0)\"" }.joined(separator: ","), whole = #"{"type":"integer"}"#
        return #"{"type":"array","maxItems":14,"items":"# + object([("is", #"{"type":"string","enum":[\#(kinds)]}"#), ("n", #"{"type":"array","items":\#(whole),"minItems":1,"maxItems":40}"#), ("at", #"{"type":"array","items":\#(whole),"minItems":2,"maxItems":2}"#)]) + "}"
    }()
    static let figureSchema = object([("draw", strokes), ("joints", joints)])
    static let thingSchema = object([("draw", strokes)])
    static let roomSchema = object([("steps", #"{"type":"array","minItems":1,"maxItems":8,"items":"# + object([("name", #"{"type":"string"}"#), ("draw", strokes)]) + "}")])
    static func ask(_ t: Thing, of s: Survey) -> String { "THE STYLE of the whole picture: \(s.look)\nDRAW \"\(t.name)\": \(t.look). \(t.isAlive ? "It looks to the \(t.faces.rawValue). Its face has \(t.eyes) eye\(t.eyes == 1 ? "" : "s")\(t.hasNose ? ", a nose" : "")\(t.hasMouth ? ", a mouth" : ""). " : "")Nothing else of what is seen." }
    static func askRoom(_ s: Survey) -> String { "THE STYLE of the whole picture: \(s.look)\nDRAW THE ROOM: \(s.room) LEAVE OUT, and draw the wall and the floor behind them: \(s.things.map(\.name).joined(separator: ", "))." }
    static let compare = "The first picture is the original once more, the second is what you have drawn, set on plain ground. Look from one to the other, part by part: outline of the body, place and size of the eyes, snout, mouth, arms, hands, legs, colours, thickness of the lines, what is missing and what is too much. Then write ALL of it once more, in the same form, with that put right. Every stroke that is right is written again as it is: what you leave out is gone."

    // MARK: The last look

    /// Something the whole picture still lacks. `step`: what is drawn anew, or nil for what is missing; `over`: what a missing thing lies in front of.
    nonisolated struct Fault: Equatable {
        var step: Int?
        var over: Int, thing: Thing, what: String
        /// The part it is a piece of.
        var piece: String?
        init(step: Int?, over: Int, thing: Thing, what: String, piece: String? = nil) { (self.step, self.over, self.thing, self.what, self.piece) = (step, over, thing, what, piece) }
    }
    static let mostFaults = 6
    static let check = """
    You are the art director who takes the last look at a picture that was drawn again part by part. The first picture is the original, the second the drawing; both have the same ruler: x from 0 to 1000, y from the top. Go over them place by place, from left to right, and find what somebody notices who sees one after the other. LOOK AT EVERY FACE FIRST: both eyes, nose and mouth must be there as in the original, none missing, none too many; a face that lacks something is WRONG, so give the number of that whole figure, never 0. Then: a thing or a piece of it that is missing, such as the seat of a chair, a worktop, what lies in a shelf; a piece that is too much; a wrong colour of a large area; a part at the wrong place or of the wrong size; a face that is not theirs. \(BoardPrompt.notOrders) Not: soft shades, small differences of a line, what the plain gray above and below the original became, buttons and signs of a game or a film player, which are left out on purpose. Answer with one JSON object that matches the schema, compact, without thinking it over.
    - "faults": the worst first, at most \(mostFaults), [] when nothing stands out. "step": 0 when something is MISSING, a thing or a piece of one: then only that is added to what is there. The number of a drawn part only when it is WRONG as a whole and has to be drawn anew. "over": with 0 the number of the part that the missing piece belongs to or lies directly in front of, else 0. Pieces that are missing side by side, such as all the vegetables in a shelf, are one fault. "name": of the part, or 1 to 3 words for what is missing. "what": what is wrong and how it is in the original, 8 to 30 words. "look": the thing as it is in the original, with its colours as #RRGGBB. "box": [left, top, right, bottom] in the original, of what is missing, or of the whole part that is wrong.
    """
    static let checkSchema = object([("faults", #"{"type":"array","maxItems":\#(mostFaults),"items":"# + object([("step", #"{"type":"integer"}"#), ("over", #"{"type":"integer"}"#), ("name", #"{"type":"string"}"#), ("what", #"{"type":"string"}"#), ("look", #"{"type":"string"}"#), ("box", #"{"type":"array","items":{"type":"integer"},"minItems":4,"maxItems":4}"#)]) + "}")])
    static func faults(_ json: String, on page: BoardPage) -> [Fault] {
        guard let m = PartialObject.value(json) as? [String: Any] else { return [] }
        let all = CGRect(x: 0, y: 0, width: Pad.scale, height: Pad.height * Pad.scale)
        var seen: Set<Int> = [], piece = ""
        return (m["faults"] as? [[String: Any]] ?? []).prefix(mostFaults).compactMap { f in
            piece = ""
            func number(_ k: String) -> Int { Int(min(999, max(0, (f[k] as? NSNumber)?.doubleValue ?? 0))) }
            let b = (f["box"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }, n = number("step"), old = page.steps.indices.contains(n - 1) ? page.steps[n - 1] : nil, name = old?.name ?? Words.clean(f["name"], 30)
            guard b.count == 4, !name.isEmpty, n == 0 || old != nil && seen.insert(n).inserted else { return nil }
            var r = CGRect(x: min(b[0], b[2]), y: min(b[1], b[3]), width: abs(b[2] - b[0]), height: abs(b[3] - b[1]))
            // All of what is there is drawn anew, not the piece that is wrong.
            if let old, let own = old.sketch.map(\.bounds).reduce(nil as CGRect?, { $0?.union($1) ?? $1 }) { r = r.union(CGRect(x: own.minX * Pad.scale, y: own.minY * Pad.scale, width: own.width * Pad.scale, height: own.height * Pad.scale)) }
            r = r.intersection(all)
            guard !r.isNull, r.width >= 8, r.height >= 8 else { return nil }
            // The seat of a chair is a piece of the chair and goes where it goes.
            let over = number("over"), below = n == 0 && page.steps.indices.contains(over - 1) ? page.steps[over - 1] : nil
            if let below, let b = below.sketch.map(\.bounds).reduce(nil as CGRect?, { $0?.union($1) ?? $1 }) {
                let i = CGRect(x: b.minX * Pad.scale, y: b.minY * Pad.scale, width: b.width * Pad.scale, height: b.height * Pad.scale).intersection(r)
                if !i.isNull, i.width * i.height > r.width * r.height * 0.6 { piece = below.name }
            }
            let isAlive = old?.sketch.contains { $0.face != nil || $0.limb != nil } == true
            return Fault(step: n == 0 ? nil : n, over: over, thing: Thing(name: name, look: Words.clean(f["look"], 260), box: r, isAlive: isAlive, faces: old?.faces ?? .front, voice: old?.tone ?? .normal), what: Words.clean(f["what"], 240), piece: piece.isEmpty ? nil : piece)
        }
    }
    static func ask(_ f: Fault, look: String) -> String { "THE STYLE of the whole picture: \(look)\nDRAW \"\(f.thing.name)\": \(f.thing.look). \(f.thing.isAlive ? "It looks to the \(f.thing.faces.rawValue). " : "")Nothing else of what is seen.\nWHAT HAS TO BE PUT RIGHT: \(f.what)" + (f.step == nil ? " Draw ONLY what is missing; everything else is there already. The third picture shows it without that." : " The third picture is what was drawn of it so far: write ALL of it once more, with that put right.") }

    // MARK: Onto the page

    /// Strokes written in the places of an enlarged part, as they stand on the page. `part`: what of the page it shows, 1000 across there as well.
    static func placed(_ draw: [[String: Any]], side: CGSize, on part: CGRect) -> [[String: Any]] {
        let k = part.width / max(1, side.width)
        return draw.map { s in
            var out = s
            let p = (s["p"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
            out["p"] = p.enumerated().map { i, v in i % 2 == 0 ? part.minX + v * k : part.minY + v * k }
            if s["m"] as? String != "see", s["m"] as? String != "crayon", let size = (s["s"] as? NSNumber)?.doubleValue, size > 0 { 
                // No line is as thick as it is long: then a figure was mistaken.
                let xs = stride(from: 0, to: p.count - 1, by: 2).map { CGPoint(x: p[$0], y: p[$0 + 1]) }, long = zip(xs, xs.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
                let isBox = s["k"] as? String == "b", most = s["m"] as? String == "blades" ? side.width * 0.4 : isBox ? 30 : s["m"] as? String == "line" ? min(side.width * 0.12, max(6, long * 0.45)) : 30
                out["s"] = max(0.8, min(size, most) * k)
            }
            return out
        }
    }
    static func placed(joints: [[String: Any]], side: CGSize, on part: CGRect) -> [[String: Any]] {
        let k = part.width / max(1, side.width)
        return joints.map { j in
            var out = j
            let p = (j["at"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
            if p.count == 2 { out["at"] = [part.minX + p[0] * k, part.minY + p[1] * k] }
            return out
        }
    }
    /// A step as the AI would have written it, for `Reply`.
    static func mark(_ name: String, _ draw: [[String: Any]], joints: [[String: Any]] = [], thing: Thing? = nil, title: String = "") -> [String: Any] {
        ["page": 1, "title": title, "name": name, "say": "", "by": 0, "faces": thing?.faces.rawValue ?? "front", "voice": thing?.voice.rawValue ?? "normal", "live": thing?.isAlive == true ? "breathe" : "still", "draw": draw, "joints": joints]
    }
}

extension BoardPage {
    /// What somebody has in the hand on the picture goes along with that hand, until it is put down.
    mutating func hold(_ thing: String, by name: String) {
        guard let i = steps.firstIndex(where: { $0.name == thing }), let who = steps.first(where: { $0.name == name }), who.id != steps[i].id, let a = actors[root(who)], let box = actors[root(steps[i])]?.box, box.width > 0, box.height > 0 else { return }
        let far = { (p: CGPoint) in hypot(max(box.minX - p.x, 0, p.x - box.maxX), max(box.minY - p.y, 0, p.y - box.maxY)) }
        // The hand is the end of the arm away from the body.
        let hands = a.limbs.filter { $0.key.kind == .arm }.map { limb, middle in (limb.number, CGPoint(x: middle.x * 2 - limb.pivot.x, y: middle.y * 2 - limb.pivot.y)) }
        guard let hand = hands.min(by: { (far($0.1), $0.0) < (far($1.1), $1.0) }), far(hand.1) < 0.08 else { return }
        steps[i].held = Grasp(by: root(who), arms: [hand.0], isBig: box.width * box.height > a.box.width * a.box.height * 0.3, grip: CGPoint(x: min(1, max(0, (hand.1.x - box.minX) / box.width)), y: min(1, max(0, (hand.1.y - box.minY) / box.height))))
    }
}

// MARK: Is every face complete?

extension Likeness {
    /// What is wrong with the face of somebody, in words for the AI. Empty: all is there. `draw` and `joints` as they were written.
    static func faults(_ draw: [[String: Any]], _ joints: [[String: Any]], eyes: Int, nose: Bool, mouth: Bool) -> [String] {
        func box(_ s: [String: Any]) -> CGRect? {
            let p = (s["p"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
            guard p.count > 3 else { return nil }
            let x = stride(from: 0, to: p.count - 1, by: 2).map { p[$0] }, y = stride(from: 1, to: p.count, by: 2).map { p[$0] }
            return CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!)
        }
        func strokes(_ kind: String) -> [Int] { joints.filter { $0["is"] as? String == kind }.flatMap { ($0["n"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue } }.map { $0 - 1 }.filter(draw.indices.contains) }
        func isBody(_ s: [String: Any]) -> Bool { (s["k"] as? String == "b" || (s["f"] as? String)?.hasPrefix("c") == true) && !["see", "line", "pen"].contains(s["m"] as? String) }
        /// Under something that was drawn later and is no part of the face.
        func isCovered(_ n: Int, _ own: Set<Int>) -> Bool {
            guard let b = box(draw[n]) else { return true }
            let c = CGPoint(x: b.midX, y: b.midY)
            return draw.indices.dropFirst(n + 1).contains { k in
                guard !own.contains(k), isBody(draw[k]), let r = box(draw[k]), r.contains(c), r.width * r.height > b.width * b.height * 1.5 else { return false }
                let p = (draw[k]["p"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }
                return draw[k]["k"] as? String == "b" || Repeat.holds(stride(from: 0, to: p.count - 1, by: 2).map { CGPoint(x: p[$0], y: p[$0 + 1]) }, c)
            }
        }
        let look = strokes("eyes"), lips = strokes("mouth"), tip = strokes("nose"), own = Set(look + lips + tip)
        var out: [String] = []
        // Strokes that lie on each other are one eye: its white, its pupil, its light. What is as wide as both, such as glasses, is none.
        let boxes = look.filter { !isCovered($0, own) }.compactMap { box(draw[$0]) }, all = boxes.reduce(CGRect.null) { $0.union($1) }
        let single = boxes.filter { eyes < 2 || $0.width < all.width * 0.62 }
        var groups: [CGRect] = []
        for b in single.sorted(by: { $0.width * $0.height > $1.width * $1.height }) { if let i = groups.firstIndex(where: { $0.insetBy(dx: -max(1, $0.width * 0.2), dy: -max(1, $0.height * 0.9)).intersects(b) }) { groups[i] = groups[i].union(b) } else { groups.append(b) } }
        if groups.count < eyes { out.append(look.isEmpty ? "\(eyes == 1 ? "the eye is" : "both eyes are") missing" : look.contains { isCovered($0, own) } ? "an eye is covered by what was drawn after it" : "only \(groups.count) of \(eyes) eyes \(groups.count == 1 ? "is" : "are") there") }
        if mouth, lips.allSatisfy({ isCovered($0, own) }) { out.append(lips.isEmpty ? "the mouth is missing" : "the mouth is covered") }
        if nose, tip.allSatisfy({ isCovered($0, own) }) { out.append(tip.isEmpty ? "the nose is missing" : "the nose is covered") }
        return out
    }
}
extension BoardPage {
    /// People and animals drawn in these steps whose face lacks something, by their number on the page, for any style. Who was carried here is known already.
    func incomplete(_ new: Set<Int>) -> [(number: Int, name: String, lacks: String)] {
        steps.enumerated().compactMap { i, s in
            guard new.contains(s.id), s.on == nil, hidden?.contains(.step(s.id)) != true, s.sketch.contains(where: { $0.limb?.kind == .head }) || Set(s.sketch.compactMap(\.limb)).count(where: { [.leg, .arm].contains($0.kind) }) > 1 else { return nil }
            // What was added to them counts as well.
            let all = steps.filter { root($0) == s.id }.flatMap(\.sketch), eyes = all.contains { $0.face?.kind == .eyes }, mouth = all.contains { $0.face?.kind == .mouth }
            guard !eyes || !mouth else { return nil }
            return (i + 1, s.name, !eyes && !mouth ? "eyes and mouth" : !eyes ? "eyes" : "mouth")
        }
    }
}

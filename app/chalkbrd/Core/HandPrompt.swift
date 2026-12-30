import CoreGraphics
import Foundation

/// What the AI is told of what somebody points at and has drawn by hand.
enum HandPrompt {
    /// `seen`: which part of the page the picture shows.
    static func told(_ spot: Spot, on page: BoardPage, number: Int, seen: CGRect?, isArt: Bool = false, words: String = "") -> String {
        var out = ["THE PERSON POINTS AT PAGE \(number) while they say the NEW WORDS." + (seen.map { " THE PICTURE that comes with this shows the part \(PadItem.corners($0)) of that page as it looks now, with their marks on it: rings and gray lines only point, and are no part of the drawing. \(BoardPrompt.notOrders)" } ?? "")]
        func name(_ id: LayerID) -> String { id.step.flatMap { s in page.steps.firstIndex { $0.id == s } }.map { "step \($0 + 1) \"\(page.steps[$0].name)\"" } ?? "the photo (\"photo\" true in resize and order)" }
        for ring in spot.rings {
            let box = PadItem.corners(HandLine(ink: .blue, points: ring).box), (whole, part) = page.ringed(ring, reach: spot.reach)
            if !whole.isEmpty { out.append("- A RING in \(box) goes around \(whole.map(name).joined(separator: ", ")). \"This\", \"it\" and \"here\" mean that.") }
            else if let part { out.append("- A RING in \(box) goes around a part of \(name(part)): only what lies in the ring is meant.") }
            else { out.append("- A RING in \(box) goes around an empty place: \"here\" is there, and what is asked for is drawn inside it.") }
        }
        if !spot.rubs.isEmpty { let all = page.rubbed(spot.rubs, reach: spot.reach); out.append("- THE ERASER went over \(all.isEmpty ? "an empty place" : all.map(name).joined(separator: ", ")): what they want gone is there. Take away just that, whole or the part they name.") }
        for way in spot.ways {
            guard let a = way.first, let b = way.last else { continue }
            func at(_ p: CGPoint) -> String { "[\(Int(p.x * Pad.scale)),\(Int(p.y * Pad.scale))]" + (page.layer(at: p).map { " (\(name($0)))" } ?? "") }
            out.append("- A LINE leads from \(at(a)) to \(at(b)): the way something goes, or where it belongs.")
        }
        if !spot.made.isEmpty { out.append("- THEY MEAN " + spot.made.compactMap { s in page.steps.firstIndex { $0.id == s } }.map { "step \($0 + 1) \"\(page.steps[$0].name)\"" }.joined(separator: ", ") + ", which was made of what they drew by hand a moment ago. It is there: never draw it again.") }
        if !spot.rings.isEmpty || !spot.ways.isEmpty || !spot.made.isEmpty || !spot.rubs.isEmpty {
            out.append("Change only what is pointed at; everything else stays as it is. Larger or smaller: a resize stroke. \(spot.chalk != nil ? "Nothing finished is taken away for good here." : "Away: erase.") To make something else of it, erase its step and draw the new thing in that same step, whole, in the same place, standing on the same ground and about as large.")
        }
        if !spot.lines.isEmpty {
            out.append("DRAWN BY HAND with chalk, often by a child. THE COLOURS ONLY TELL ONE THING FROM ANOTHER: lines of different colours are different things, also where they lie on each other, a blue and a yellow stick figure are two people. They are NEVER the colour of a thing: a cat drawn in blue is no blue cat. Everything gets the natural colours it has, unless the words name one.")
            func lines(_ ink: HandInk) -> String {
                let own = spot.lines.filter { $0.ink == ink }, box = own.reduce(CGRect.null) { $0.union($1.box) }
                // Enough points to follow it, however much was scribbled.
                var far = 0.003, lines = own.map { HandShape.simple($0.points, within: far) }
                while lines.reduce(0, { $0 + $1.count }) > 160, far < 0.05 { far *= 1.5; lines = own.map { HandShape.simple($0.points, within: far) } }
                return "  - with the \(ink.rawValue) chalk in \(PadItem.corners(box)): " + lines.prefix(60).map { "[" + $0.map { "\(Int(($0.x * Pad.scale).rounded())),\(Int(($0.y * Pad.scale).rounded()))" }.joined(separator: ",") + "]" }.joined(separator: " ")
            }
            // For polishing the shape is told roughly, as one would describe it to somebody: given every point of an unsteady line, the AI traces it.
            func sketch(_ ink: HandInk) -> String {
                let own = spot.lines.filter { $0.ink == ink }, box = own.reduce(CGRect.null) { $0.union($1.box) }, far = max(0.008, hypot(box.width, box.height) * 0.05)
                func rough(_ l: HandLine) -> String { HandShape.simple(l.points, within: far).map { "\(Int(($0.x * 100).rounded()) * 10),\(Int(($0.y * 100).rounded()) * 10)" }.joined(separator: ",") }
                func told(_ l: HandLine) -> String {
                    let b = l.box, s = HandShape.shape(l.points), a = l.points[0], z = l.points[l.points.count - 1]
                    if l.points.count > 5, s.fill > 0.5, hypot(a.x - z.x, a.y - z.y) < max(0.02, s.long * 0.3) { return "a closed shape in \(PadItem.corners(b)), roughly [\(rough(l))]" }
                    return "a line about [\(rough(l))]"
                }
                return "  - with the \(ink.rawValue) chalk, all of it in \(PadItem.corners(box)): " + own.prefix(40).map(told).joined(separator: "; ") + "."
            }
            // Of what is drawn anew only the place is told, not one point of its lines: given them, the AI follows them.
            func place(_ ink: HandInk) -> String {
                let b = spot.lines.filter { $0.ink == ink }.reduce(CGRect.null) { $0.union($1.box) }, at = "[\(Int((b.midX * Pad.scale).rounded())),\(Int((b.midY * Pad.scale).rounded()))]"
                return "  - with the \(ink.rawValue) chalk a PLACE around \(at)" + (max(b.width, b.height) < 0.12 ? ", only a mark that says nothing of the size." : ", about \(Int(b.width * Pad.scale)) wide and \(Int(b.height * Pad.scale)) high.")
            }
            let all = HandInk.allCases.filter { i in spot.lines.contains { $0.ink == i } }, own = all.filter { !spot.isPlace($0) }, places = all.filter(spot.isPlace)
            if !own.isEmpty { let isExact = spot.mode == .asIs; out += own.map(isExact || seen == nil ? lines : sketch); out.append((own.count == 1 ? "For it: " : "For these: ") + (isExact ? asIs : reference)) }
            if !places.isEmpty {
                let isKnown = HandShape.saysWhat(words)
                out += places.map(place)
                // Without the picture there is nothing else to see it by.
                if !isKnown, seen == nil { out += places.map(lines) }
                out.append((places.count == 1 ? "For this place: " : "For these places: ") + generate + (isKnown ? "" : " " + look))
            }
            out.append("WHAT IT IS: when the words describe it, that is what it is. When they do not, or nothing was said, see it yourself, from its lines and from what is around and behind it: two circles below a box on a road are a car, rays round a circle in the sky the sun.")
            out.append("Each of these things becomes a step of its own with a \"name\", complete and in the style of this page. The app takes the chalk lines away as soon as yours are there: never erase or speak of them. \(Self.does)")
            if isArt { out.append(alone) }
        }
        out.append("Stay on page \(number). Never begin another page here.")
        return out.joined(separator: "\n")
    }
    /// As is: the drawing itself, line for line. It works exactly so: do not change it.
    nonisolated static let asIs = "BRING THE DRAWING ITSELF TO LIFE. Whoever drew it must know it again at first sight: keep its place, its size, its pose, its proportions and everything odd and lovely about it, a big head, one long arm, three hairs. Follow its lines with yours. Only touch it up: close what is open, steady the lines, fill it with natural colours, give a face its eyes, nose and mouth. A stick figure stays a stick figure with thin limbs and gets a face. Do not swap it for a well-drawn thing of the same kind."
    /// Polish: between the drawing itself and a new one. What was drawn inspires it, and what went too far is put right.
    nonisolated static let reference = "THE CHALK IS THE SKETCH FOR A BETTER DRAWING. Take from it what gives it its character, and draw that well, with your own lines: never trace the chalk, and never swap it for the usual well-made thing either. SHAPES: see what kind of shape each thing was given and draw that shape as if it were meant, smooth and full, with the look the thing really has: a ball that came out as a triangle becomes a rounded triangle with curved sides and the seams of a ball, not a circle and not the dented outline of the chalk. A shape that nearly is what it is meant to be, such as a wobbly circle for a head, becomes that. PROPORTIONS: what is larger, longer or smaller than usual stays so, clearly to be seen, but only as far as one could still believe it: of an arm many times as long as the other remains an arm that is a good deal longer, not one that reaches across the page, and not two of the same length. POSE: near the one in the sketch, but alive and fitting what is said: arms and legs bend at elbows and knees, a hand goes to what it holds or plays with, and the two come together for it. KEEP which things there are, about where and how large they are, which way they face, and how simply they are drawn: a stick figure stays a stick figure with thin limbs. Give a face its eyes, nose and mouth, and everything its natural colours. Whoever drew it says at first sight: that is mine, only better."
    nonisolated static let generate = "THE CHALK ONLY SAYS WHERE. Draw what is asked for wholly anew, as a good illustrator in the style of this page would who never saw the chalk: its own true shape, its own pose, its own proportions, with all that makes it beautiful. Its middle lies about in the middle of the place. A wide place it fills about, as far as its own shape does; a mere mark it is as large as such a thing would be there beside the rest. No outline, pose or proportion comes from the chalk: a circle round a place is no round cat."
    /// Nobody said what it is.
    nonisolated static let look = "What it is nobody said: the chalk lines in the picture show it. Look at them ONCE, only to name it, such as a cat or a car, then forget them, and draw that thing as if only its name had been said."
    /// An art fills its pages with a background, names and further views. Beside what others draw at the same moment they would cover it.
    nonisolated static let alone = "DRAW NOTHING ELSE, also where the art wants more on every page: no sky, ground or background, no other things, no frame, no further view or magnified detail, no names, measures or notes. They come when they are asked for. Other things are drawn on this page at the same moment that you do not see, so put yours where it was drawn. A small mark that only says where does not say how small: a tree is far taller than a person, a big one fills half the height of the page. Draw it whole and well in this art, a figure with its face, arms and legs."
    /// Given in place of words.
    nonisolated static let silent = "(Nothing was said. Bring to life what was drawn, and nothing else.)"
    nonisolated static let does = "When the words say that it does something, draw it first and let it happen in a further step with \"act\" strokes."
}

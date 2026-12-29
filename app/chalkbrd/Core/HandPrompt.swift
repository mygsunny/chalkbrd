import CoreGraphics
import Foundation

/// What the AI is told of what somebody points at and has drawn by hand.
enum HandPrompt {
    /// `seen`: which part of the page the picture shows.
    static func told(_ spot: Spot, on page: BoardPage, number: Int, seen: CGRect?) -> String {
        var out = ["THE PERSON POINTS AT PAGE \(number) while they say the NEW WORDS." + (seen.map { " THE PICTURE that comes with this shows the part \(PadItem.corners($0)) of that page as it looks now, with their marks on it: rings and gray lines only point, and are no part of the drawing. \(BoardPrompt.notOrders)" } ?? "")]
        func name(_ id: LayerID) -> String { id.step.flatMap { s in page.steps.firstIndex { $0.id == s } }.map { "step \($0 + 1) \"\(page.steps[$0].name)\"" } ?? "the photo (\"photo\" true in resize and order)" }
        for ring in spot.rings {
            let box = PadItem.corners(HandLine(ink: .blue, points: ring).box), (whole, part) = page.ringed(ring)
            if !whole.isEmpty { out.append("- A RING in \(box) goes around \(whole.map(name).joined(separator: ", ")). \"This\", \"it\" and \"here\" mean that.") }
            else if let part { out.append("- A RING in \(box) goes around a part of \(name(part)): only what lies in the ring is meant.") }
            else { out.append("- A RING in \(box) goes around an empty place: \"here\" is there, and what is asked for is drawn inside it.") }
        }
        if !spot.rubs.isEmpty { let all = page.rubbed(spot.rubs); out.append("- THE ERASER went over \(all.isEmpty ? "an empty place" : all.map(name).joined(separator: ", ")): what they want gone is there. Take away just that, whole or the part they name.") }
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
            let own = HandInk.allCases.filter { i in i != .rainbow && spot.lines.contains { $0.ink == i } }
            if !own.isEmpty { out += own.map(lines); out.append((own.count == 1 ? "For it: " : "For these: ") + (spot.mode == .generate ? generate : reference)) }
            if spot.lines.contains(where: { $0.ink == .rainbow }) { out.append(lines(.rainbow)); out.append("For what the rainbow chalk drew: " + generate) }
            out.append("WHAT IT IS: when the words describe it, that is what it is. When they do not, or nothing was said, see it yourself, from its lines and from what is around and behind it: two circles below a box on a road are a car, rays round a circle in the sky the sun.")
            out.append("Each of these things becomes a step of its own with a \"name\", complete and in the style of this page. The app takes the chalk lines away as soon as yours are there: never erase or speak of them. \(Self.does)")
        }
        out.append("Stay on page \(number). Never begin another page here.")
        return out.joined(separator: "\n")
    }
    nonisolated static let reference = "BRING THE DRAWING ITSELF TO LIFE. Whoever drew it must know it again at first sight: keep its place, its size, its pose, its proportions and everything odd and lovely about it, a big head, one long arm, three hairs. Follow its lines with yours. Only touch it up: close what is open, steady the lines, fill it with natural colours, give a face its eyes, nose and mouth. A stick figure stays a stick figure with thin limbs and gets a face. Do not swap it for a well-drawn thing of the same kind."
    nonisolated static let generate = "THE DRAWING ONLY SAYS WHAT, WHERE AND HOW LARGE. Draw that thing anew and well, as a good illustrator in the style of this page would, in the same place, about as large and turned the same way. A dot, a cross, a circle or a scribble is only the place: then it is as large as it would be there beside the rest."
    /// Given in place of words.
    nonisolated static let silent = "(Nothing was said. Bring to life what was drawn, and nothing else.)"
    nonisolated static let does = "When the words say that it does something, draw it first and let it happen in a further step with \"act\" strokes."
}

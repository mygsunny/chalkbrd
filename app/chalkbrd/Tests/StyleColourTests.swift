import AppKit
import SwiftUI
import Testing

/// Every kind of stroke once. Places in page units.
enum StyleSample {
    static func many(_ m: [String: Any]) -> PadItem { PadItem.all(m)[0] }
    static func item(_ shape: PadItem.Shape, _ color: LessonColor? = .blue, text: String = "", quiet: Bool = false, strong: Bool? = nil) -> PadItem { var i = PadItem(shape: shape, text: text, color: color, isQuiet: quiet); i.strong = strong; return i }
    static let r = CGRect(x: 0.3, y: 0.2, width: 0.3, height: 0.2), way = [CGPoint(x: 0.3, y: 0.2), CGPoint(x: 0.6, y: 0.25), CGPoint(x: 0.45, y: 0.45)]
    static func kinds(_ c: LessonColor? = .blue) -> [(name: String, item: PadItem)] {
        let word = c?.rawValue ?? "ink"
        return [("words", item(.text(at: CGPoint(x: 0.4, y: 0.3), centred: true, big: false), nil, text: "Hello")), ("big words", item(.text(at: CGPoint(x: 0.4, y: 0.3), centred: false, big: true), nil, text: "你好 hello")),
                ("quiet words", item(.text(at: CGPoint(x: 0.4, y: 0.3), centred: true, big: false), nil, text: "Hello", quiet: true)),
                ("box", item(.box(r, round: false), c, text: "Box")), ("oval", item(.box(r, round: true), c)), ("strong box", item(.box(r, round: false), c, text: "Box", strong: true)),
                ("line", item(.line(way, tip: false, closed: false, smooth: false), c)), ("curve", item(.line(way, tip: false, closed: false, smooth: true), c)), ("arrow", item(.line(way, tip: true, closed: false, smooth: true), c)), ("quiet line", item(.line(way, tip: false, closed: false, smooth: false), nil, quiet: true)),
                ("shape", item(.line(way, tip: false, closed: true, smooth: false), c)), ("strong shape", item(.line(way, tip: false, closed: true, smooth: true), c, strong: true)),
                ("rows", many(["k": "rows", "f": "box", "p": [300, 200, 600, 400], "n": [5, 4], "c": word])), ("shade", many(["k": "hatch", "f": "shade", "p": [300, 200, 600, 400], "gap": 12, "c": word])),
                ("hatch", many(["k": "hatch", "f": "/", "p": [300, 200, 600, 400], "gap": 20, "c": word])), ("stars", many(["k": "scatter", "f": "star", "p": [300, 200, 600, 400], "n": 12, "size": 20, "c": word]))]
    }
}
extension Shade {
    /// As it is seen on something else, where it is not quite opaque.
    init(_ color: Color, on below: Shade) {
        let c = NSColor(color).usingColorSpace(.sRGB)!, a = Double(c.alphaComponent)
        self = Shade(Double(c.redComponent) * 255, Double(c.greenComponent) * 255, Double(c.blueComponent) * 255).mixed(1 - a, of: below)
    }
}

struct StyleColourTests {
    private let colours: [LessonColor?] = LessonColor.allCases + [nil]
    /// The papers a style is seen on.
    private func papers(_ s: DrawingStyle) -> [PaperTone] { s.paper.map { [$0] } ?? [.light, .night] }

    @Test(arguments: DrawingStyle.allCases) func everythingIsSeenOnItsPaper(style: DrawingStyle) {
        for paper in papers(style) { for c in colours { for (name, item) in StyleSample.kinds(c) {
            let of = "\(name) \(c?.rawValue ?? "ink") on \(paper)"
            if item.isWriting {
                #expect(Shade(item.isQuiet ? paper.quiet : paper.ink, on: paper.shade).contrast(paper.shade) > (item.isQuiet ? 2.5 : 7), "\(of)")
                continue
            }
            let edge = Shade(item.edge(style, on: paper), on: paper.shade)
            #expect(edge.contrast(paper.shade) > 1.4, "the line of \(of): \(edge.contrast(paper.shade))")
            if item.isArea { #expect(Shade(item.fill(style, on: paper), on: paper.shade).distance(paper.shade) > 12, "what fills \(of)") }
        } } }
    }
    @Test(arguments: DrawingStyle.allCases) func coloursAreToldApart(style: DrawingStyle) {
        for paper in papers(style) { for strong in [nil, true] {
            let fills = colours.map { c in Shade(StyleSample.item(.box(StyleSample.r, round: false), c, strong: strong).fill(style, on: paper), on: paper.shade) }
            for i in fills.indices { for j in fills.indices where j > i { #expect(fills[i].distance(fills[j]) > 6, "\(colours[i]?.rawValue ?? "ink") and \(colours[j]?.rawValue ?? "ink") on \(paper), strong \(strong == true)") } }
        } }
    }
    @Test(arguments: DrawingStyle.allCases, [true, false]) func wordsInBoxesAreRead(style: DrawingStyle, strong: Bool) {
        var bad: [String] = []
        for paper in papers(style) { for c in colours {
            let box = StyleSample.item(.box(StyleSample.r, round: false), c, text: "Word", strong: strong ? true : nil), ground = Shade(box.fill(style, on: paper), on: paper.shade)
            let contrast = Shade(box.words(on: paper, style), on: ground).contrast(ground)
            if contrast < 4.5 { bad.append("\(c?.rawValue ?? "ink") on \(paper) \(String(format: "%.1f", contrast))") }
        } }
        #expect(bad.isEmpty, "\(bad.joined(separator: ", "))")
    }
    @Test(arguments: DrawingStyle.allCases.filter { $0.paper == nil }) func facesKeepTheirSkinAtNight(style: DrawingStyle) {
        for c in [LessonColor.orange, .pink, .yellow] {
            var face = StyleSample.item(.box(CGRect(x: 0.4, y: 0.2, width: 0.12, height: 0.14), round: true), c)
            face.solid = true
            // A little dimmer, but the same colour, and no dark tint of the night.
            let day = Shade(face.fill(style, on: .light), on: .cream), night = Shade(face.fill(style, on: .night), on: .night)
            #expect(night.contrast(.night) > 5, "\(c.rawValue)")
            // Red over green over blue stays in its order: skin does not turn blue.
            #expect((day.r > day.b) == (night.r > night.b))
            // Without a body it is a mere tint on the paper; the face is far nearer to its colour by day.
            face.solid = nil
            let tint = Shade(face.fill(style, on: .night), on: .night)
            #expect(tint.contrast(.night) < 4 && day.distance(night) * 2 < day.distance(tint), "\(c.rawValue): \(day) \(night) \(tint)")
        }
        // Eyes and mouth, put on the face, stay dark.
        let body = { var f = StyleSample.item(.box(CGRect(x: 0.3, y: 0.2, width: 0.2, height: 0.2), round: true), .orange); f.solid = true; return f }()
        let mouth = StyleSample.item(.line([CGPoint(x: 0.36, y: 0.33), CGPoint(x: 0.44, y: 0.33)], tip: false, closed: false, smooth: false), nil), star = StyleSample.item(.line([CGPoint(x: 0.8, y: 0.1), CGPoint(x: 0.85, y: 0.1)], tip: false, closed: false, smooth: false), nil)
        let lit = Pad.lit([mouth, star], over: [body]), skin = Shade(body.fill(style, on: .night), on: .night)
        #expect(Shade(lit[0].edge(style, on: .night), on: skin).contrast(skin) > 3)
        #expect(Shade(lit[1].edge(style, on: .night), on: .night).contrast(.night) > 5, "On the bare night it is white")
    }
    @Test func contrastIsThatOfWebPages() {
        let white = Shade(255, 255, 255), black = Shade(0, 0, 0)
        #expect(abs(white.contrast(black) - 21) < 0.01 && white.contrast(white) == 1)
        #expect(abs(Shade(119, 119, 119).contrast(white) - 4.48) < 0.01 && Shade(119, 119, 119).contrast(white) == white.contrast(Shade(119, 119, 119)))
    }
}

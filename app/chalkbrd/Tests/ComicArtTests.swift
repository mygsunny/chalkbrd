import SwiftUI
import Testing

/// The comic: words in bubbles, tails that find them, dots that keep to the page, and how long it takes.
@Suite struct ComicArtTests {
    private func item(_ m: [String: Any]) throws -> PadItem { try #require(PadItem.all(["d": "", "s": 0].merging(m) { $1 }, art: ComicArt().guide).first) }
    private func pixels(_ items: PadItem..., width: CGFloat = 600) throws -> Pixels { try Pixels(BoardPage(steps: [Step(id: 1, name: "it", sketch: items)]), .comic, width: width) }
    private func dark(_ s: Shade) -> Bool { s.light < 0.35 }
    private func picture(_ i: PadItem, _ drawn: Double, scale: CGFloat = 1) throws -> Pixels {
        let r = ImageRenderer(content: ArtCanvas(art: ComicArt(), item: i, frame: Pad.frames([i], width: Pad.wide)[0], k: 1, drawn: drawn).frame(width: 600, height: 375).background(.white))
        r.scale = scale
        return Pixels(try #require(r.cgImage))
    }

    @Test func aLineIsNeverPaintedAsABodyNorWordsWithoutABubble() throws {
        func manner(_ m: [String: Any]) throws -> ComicArt.Manner { let i = try item(m); return ComicArt.manner(ArtStroke(item: i, frame: nil)) }
        #expect(try manner(["k": "l", "p": [100, 200, 500, 300], "f": "o", "c": "red", "m": "ink"]) == .line)
        #expect(try manner(["k": "w", "p": [100, 200, 500, 300], "t": "Hi", "c": "white", "m": "dots"]) == .caption)
        #expect(try manner(["k": "w", "p": [100, 200, 500, 300], "t": "Hi", "c": "white", "m": "shout"]) == .shout)
        #expect(try manner(["k": "b", "p": [100, 200, 500, 300], "f": "rect", "c": "red", "m": "nonsense"]) == .flat)
        // All that is told of is there, and nothing is there that is not told of.
        let g = ComicArt().guide
        #expect(g.manners.allSatisfy { g.craft.contains("\"\($0)\"") } && Set(g.colors.map(\.name)).count == g.colors.count)
    }
    /// Where the tail leaves it there is no line between the two, though the tail was begun beside the edge.
    @Test func aTailOpensItsBubble() throws {
        let bubble = try item(["k": "w", "p": [300, 150, 700, 270], "t": "Good evening, little fox", "c": "white", "m": "bubble"]), tail = try item(["k": "l", "p": [500, 280, 500, 460], "f": "o", "c": "white", "m": "tail", "s": 32])
        let closed = try pixels(bubble), open = try pixels(bubble, tail), column = stride(from: 0.25, to: 0.32, by: 0.001)
        #expect(column.contains { dark(closed.at(0.5, $0)) } && !column.contains { dark(open.at(0.5, $0)) })
        // It points at the mouth and does not lie on it.
        #expect(!dark(open.at(0.5, 0.45)) && open.changed(closed) > 200)
    }
    /// Too many words for their box make it larger; nothing is left out, in no script.
    @Test(arguments: ["I wonder what is for dinner tonight", "你好，小狐狸！今天晚上吃什么呢？"]) func allWordsAreLettered(text: String) throws {
        let few = try pixels(try item(["k": "w", "p": [400, 250, 480, 300], "t": "a", "c": "yellow", "m": "caption"])), many = try pixels(try item(["k": "w", "p": [400, 250, 480, 300], "t": text, "c": "yellow", "m": "caption"]))
        func ink(_ p: Pixels) -> Int { (150..<350).reduce(0) { n, y in n + (150..<400).count { dark(p[$0, y]) } } }
        #expect(ink(many) > ink(few) + 150)
    }
    /// The ink runs first; the colour and its dots follow.
    @Test func inkComesBeforeColour() throws {
        let ball = try item(["k": "b", "p": [300, 150, 700, 550], "f": "oval", "c": "red", "m": "dots"]), early = try picture(ball, 0.25), late = try picture(ball, 1)
        #expect(early.at(0.5, 0.35).light > 0.95 && late.at(0.5, 0.35).r > 200 && late.at(0.5, 0.35).g < 90)
        #expect((0..<early.width * early.height).contains { early.bytes[$0 * 4] < 60 })
        // The light side is flat, the shadow has two colours.
        func tones(_ x: Double, _ y: Double) -> Int { Set((0..<20).flatMap { i in (0..<20).map { Int(late.at(x + Double(i) / 600, y + Double($0) / 600).r / 40) } }).count }
        #expect(tones(0.42, 0.26) == 1 && tones(0.57, 0.44) > 1)
    }
    /// After the first frame a whole page of dots is one picture. Generous, as other tests run at the same time.
    @Test func framesAreFast() throws {
        let sky = try item(["k": "b", "p": [0, 0, 1000, 625], "f": "rect", "c": "navy", "d": "violet", "m": "fade"]), bush = try item(["k": "l", "p": [300, 200, 500, 150, 700, 220, 720, 400, 500, 460, 290, 380], "f": "cs", "c": "green", "m": "leaves"]), rock = try item(["k": "l", "p": [300, 200, 500, 150, 700, 220, 720, 400, 500, 460, 290, 380], "f": "cs", "c": "gray", "m": "ink"])
        for (name, i) in [("sky", sky), ("bush", bush), ("rock", rock)] {
            let clock = ContinuousClock(), art = ComicArt()
            func paint(_ drawn: Double) -> Duration {
                var spent = Duration.zero
                let view = Canvas { c, _ in spent += clock.measure { art.paint(ArtStroke(item: i, frame: Pad.frames([i], width: Pad.wide)[0], drawn: drawn), &c) } }.frame(width: 600, height: 375)
                _ = ImageRenderer(content: view).cgImage
                return spent
            }
            let first = paint(0.5), rest = (1...20).map { paint(Double($0) / 20) }.sorted()
            print("comic \(name): first \(first), then \(rest[10])")
            #expect(rest[10] < .milliseconds(12), "\(name)")
        }
    }
}

import SwiftUI
import Testing

@Suite struct BlueprintArtTests {
    private static let guide = BlueprintArt().guide
    private static func item(_ m: [String: Any]) throws -> PadItem { try #require(PadItem.all(m, in: nil, art: guide).first) }
    private static func page(_ all: [[String: Any]]) throws -> BoardPage { BoardPage(steps: [Step(id: 1, name: "a", sketch: try all.map(item))]) }
    private static func pixels(_ all: [[String: Any]], width: CGFloat = 600) throws -> Pixels { try Pixels(page(all), .blueprint, width: width) }
    private static func line(_ p: [Int], _ f: String, _ m: String, _ c: String = "white") -> [String: Any] { ["k": "l", "p": p, "f": f, "c": c, "m": m] }
    /// How many points in a part of the page are a light line.
    private static func light(_ p: Pixels, _ r: CGRect) -> Int { (Int(r.minY)..<Int(r.maxY)).reduce(0) { n, y in n + (Int(r.minX)..<Int(r.maxX)).count { p[$0, y].light > 0.6 } } }

    @Test func aBodyHidesWhatIsBehindItAndLeavesNoTraceInTheSheet() throws {
        let behind = Self.line([100, 300, 900, 300], "o", "visible"), inside = CGRect(x: 250, y: 170, width: 100, height: 20)
        #expect(Self.light(try Self.pixels([behind]), inside) > 80)
        let body = ["k": "b", "p": [350, 200, 650, 420], "f": "rect", "c": "white", "m": "visible"] as [String: Any], both = try Self.pixels([behind, body]), bare = try Pixels(BoardPage(), .blueprint, width: 600)
        #expect(Self.light(both, inside) == 0)
        // The sheet inside is the very same one as outside.
        #expect((255..<345).allSatisfy { both[$0, 200].distance(bare[$0, 200]) < 6 })
    }
    @Test(arguments: ["hidden", "center", "phantom"]) func aLineThatOnlyTellsHidesNothing(manner: String) throws {
        let both = try Self.pixels([Self.line([100, 300, 900, 300], "o", "visible"), Self.line([350, 200, 650, 200, 650, 420, 350, 420], "c", manner)])
        #expect(Self.light(both, CGRect(x: 250, y: 170, width: 100, height: 20)) > 80)
    }
    @Test func aCutPartIsHatchedOnlyInside() throws {
        let plain = Self.line([200, 200, 500, 200, 500, 450, 200, 450], "c", "visible"), inside = CGRect(x: 140, y: 140, width: 140, height: 110), beside = CGRect(x: 330, y: 140, width: 100, height: 110)
        for manner in ["section", "section2", "stone", "earth", "wood", "liquid"] {
            var cut = plain
            cut["m"] = manner
            let p = try Self.pixels([cut])
            #expect(p.changed(try Self.pixels([plain])) > 150, "\(manner)")
            #expect(Self.light(p, beside) == 0 && Self.light(p, inside) < 140 * 110 / 3, "\(manner) is lines, not an area")
        }
    }
    @Test func aMeasureWritesItsOwnFigure() throws {
        let tall = try Self.item(["k": "w", "p": [100, 150, 144, 500], "t": "approx. 45 cm", "c": "white", "m": "dimension"]), flat = try Self.item(["k": "w", "p": [100, 150, 500, 190], "t": "45 cm", "c": "white", "m": "dimension"]), art = BlueprintArt()
        #expect(art.words(ArtStroke(item: tall, frame: CGRect(x: 60, y: 90, width: 26, height: 210))) == .clear)
        #expect(art.words(ArtStroke(item: flat, frame: CGRect(x: 60, y: 90, width: 240, height: 24))) == .clear)
        // At the very edge of the page it moves up, or the frame would cut it.
        let low = ["k": "w", "p": [300, 590, 600, 624], "t": "45 cm", "c": "white", "m": "dimension"] as [String: Any]
        #expect(Self.light(try Self.pixels([low]), CGRect(x: 240, y: 345, width: 60, height: 14)) > 60)
        // The hand goes from one end to the other.
        let start = try #require(art.hand(ArtStroke(item: tall, frame: CGRect(x: 60, y: 90, width: 26, height: 210), drawn: 0))), end = try #require(art.hand(ArtStroke(item: tall, frame: CGRect(x: 60, y: 90, width: 26, height: 210))))
        #expect(start.y == 300 && end.y == 90 && start.x == end.x)
    }
    @Test func aFrameIsPaintedFast() throws {
        let art = BlueprintArt(), all = [("page", Self.line([0, 80, 1000, 80, 1000, 625, 0, 625], "c", "stone")), ("wide water", Self.line([0, 300, 500, 280, 1000, 300, 1000, 625, 0, 625], "cs", "liquid")), ("body", Self.line([400, 500, 380, 350, 450, 250, 560, 300, 600, 420, 590, 500], "cs", "visible"))]
        for (name, m) in all {
            let item = try Self.item(m)
            func picture(_ drawn: Double) -> CGImage? { let r = ImageRenderer(content: ArtCanvas(art: art, item: item, frame: nil, k: 1.6, drawn: drawn)); r.scale = 2; return r.cgImage }
            _ = picture(1)
            let clock = ContinuousClock(), time = clock.measure { for i in 1...10 { _ = picture(Double(i) / 10) } } / 10
            print("blueprint frame", name, time)
            #expect(time < .milliseconds(120), "\(name) \(time)")
        }
    }
    @Test func aSmallAndAPrintedPageShowTheLines() throws {
        let fine = Self.line([100, 300, 900, 300], "o", "thin"), small = try Self.pixels([fine], width: 146), bare = try Pixels(BoardPage(), .blueprint, width: 146)
        #expect(small.changed(bare) > 60)
    }
}

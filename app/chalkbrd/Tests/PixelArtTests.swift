import SwiftUI
import Testing

struct PixelArtTests {
    private static func item(_ m: [String: Any]) -> PadItem { PadItem.all(m, art: PixelArt().guide)[0] }
    private static func shape(_ manner: String, _ p: [Int] = [100, 150, 400, 120, 700, 160, 760, 400, 420, 500, 90, 420], f: String = "cs", c: String = "leaf", d: String = "", s: Int = 0) -> PadItem {
        item(["k": "l", "p": p, "f": f, "c": c, "d": d, "m": manner, "s": s])
    }
    private static func stroke(_ item: PadItem, _ drawn: Double = 1) -> ArtStroke { ArtStroke(item: item, frame: nil, drawn: drawn) }
    private static let hues = Set(Hues.all.map(\.hex) + [0x1D1B3F, 0x272451, 0x23306B])

    /// Twelve dots of the picture for every cell: each cell is one colour, and each colour is in the palette.
    @Test func everyCellHasOneColourOfThePalette() throws {
        let items = [Self.item(["k": "b", "p": [0, 0, 1000, 625], "f": "rect", "c": "indigo", "d": "gold", "m": "sky", "s": 0]), Self.shape("leaves"), Self.shape("sprite", [203, 207, 611, 333, 402, 588], c: "red"), Self.shape("cloud", [500, 100, 700, 60, 900, 120], c: "white"), Self.shape("sprite", [30, 600, 300, 310, 700, 560], f: "as", c: "gold")]
        let p = try Pixels(onePage(items), .pixel, width: 600)
        for y in stride(from: 0, to: 375, by: 3) { for x in stride(from: 0, to: 600, by: 3) {
            let a = p[x, y]
            #expect(p[x + 2, y + 2].distance(a) < 3 && p[x + 2, y].distance(a) < 3, "\(x) \(y)")
            #expect(Self.hues.contains { Shade(hex: $0).distance(a) < 6 }, "\(a)")
        } }
    }
    /// A layer pulled along by hand goes from cell to cell as a whole: an eye never slips on its face.
    @Test func aMovedFigureStaysTheSame() {
        let head = Self.shape("sprite", [300, 200, 500, 200, 540, 330, 400, 420, 260, 330], f: "c", c: "orange"), eye = Self.item(["k": "b", "p": [340, 270, 360, 300], "f": "oval", "c": "brown", "d": "", "m": "eye", "s": 0])
        func off(_ by: CGFloat) -> [Int] {
            let a = Self.stroke(head.copy(of: 0, by: CGPoint(x: by, y: by / 3))), b = Self.stroke(eye.copy(of: 0, by: CGPoint(x: by, y: by / 3)))
            #expect(PixelSprite.of(a) === PixelSprite.of(Self.stroke(head)))
            return [PixelSprite.home(b).x - PixelSprite.home(a).x, PixelSprite.home(b).y - PixelSprite.home(a).y]
        }
        let first = off(0.0001)
        for i in 1..<30 { #expect(off(CGFloat(i) * 0.00137) == first) }
    }
    /// From one colour to another through the ones between, in small steps.
    @Test func theSkyRunsThroughOtherColours() {
        let way = Hues.way(Hues.index("indigo"), Hues.index("gold")).map { Hues.all[Int($0) - 1].name }
        #expect(way.first == "indigo" && way.last == "gold" && way.count > 3 && Set(way).isDisjoint(with: ["leaf", "lime", "forest", "brown", "bark"]), "\(way)")
        #expect(Hues.near(0x4E9E3E) == Hues.index("leaf") && Hues.step(Hues.index("ink"), -3) == 1 && Hues.step(Hues.index("white"), 5) == Hues.index("white"))
    }
    @Test func theAlphabetIsThere() {
        #expect(PixelFont.name == "Chalkbrd Pixel")
        let font = CTFontCreateWithName(PixelFont.name as CFString, 30, nil)
        for text in ["Aa Zz 09 ?!", "é ü ñ Ç ş", "Привет", "你好火山學", "ひらカナ", "한글", "…→’"] {
            var codes = Array(text.utf16), glyphs = [CGGlyph](repeating: 0, count: codes.count)
            #expect(CTFontGetGlyphsForCharacters(font, &codes, &glyphs, codes.count), "\(text)")
        }
    }
    /// A frame of a line that is being drawn is quick, and even the first of a whole page, in which it is worked out, holds up nothing for long.
    @Test func itIsQuick() throws {
        let clock = ContinuousClock()
        var report = ""
        for manner in PixelSprite.manners {
            let page = Self.shape(manner, [0, 0, 1000, 0, 1000, 625, 500, 600, 0, 625], f: "c", d: "sky"), usual = Self.shape(manner, [203, 211, 401, 205, 420, 390, 215, 400], d: "sky")
            let first = clock.measure { _ = PixelSprite.of(Self.stroke(page)) }, small = clock.measure { _ = PixelSprite.of(Self.stroke(usual)) }
            let frame = clock.measure { for i in 1...10 { _ = PixelSprite.of(Self.stroke(page)).picture(Double(i) / 11) } } / 10
            report += "\(manner): page \(first), usual \(small), frame \(frame)\n"
            #expect(frame < .milliseconds(60), "\(manner) \(frame)")
        }
        try report.write(to: FileManager.default.temporaryDirectory.appending(path: "pixel-times.txt"), atomically: true, encoding: .utf8)
    }
    /// Nothing is there at first, then more and more, and never a cell that is not there in the end.
    @Test(arguments: PixelSprite.manners) func itGrowsCellByCell(manner: String) throws {
        let s = PixelSprite.of(Self.stroke(Self.shape(manner)))
        func count(_ t: Double) -> Int { s.picture(t).map { i in let p = Pixels(i); return (0..<p.width * p.height).count { p.bytes[$0 * 4 + 3] > 0 } } ?? 0 }
        let n = [0, 0.2, 0.5, 0.8, 1].map(count)
        #expect(n[0] == 0 && n[1] > 0 && zip(n, n.dropFirst()).allSatisfy { $0 <= $1 } && n[1] < n[4], "\(manner) \(n)")
    }
}

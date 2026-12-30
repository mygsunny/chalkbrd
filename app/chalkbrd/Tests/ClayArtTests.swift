import AppKit
import SwiftUI
import Testing

/// What is special about clay: it has light and shadow, moves without changing, is laid down bit by bit, and is quick enough for a picture that is drawn live.
@Suite struct ClayArtTests {
    private static let art = ClayArt()
    private static func item(_ p: [Int], _ form: String, _ manner: String, _ color: String = "orange", second: String = "", size: Int = 0) throws -> PadItem {
        try #require(PadItem.all(["k": form == "oval" || form == "rect" ? "b" : "l", "p": p, "f": form, "c": color, "d": second, "m": manner, "s": size], in: nil, art: art.guide).first)
    }
    private static func image(_ all: [(PadItem, Double)], ground: Color = .clear) throws -> NSBitmapImageRep {
        let view = Canvas { c, size in
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
            for (i, d) in all { art.paint(ArtStroke(item: i, frame: nil, drawn: d), &c) }
        }.frame(width: 600, height: 375)
        let r = ImageRenderer(content: view)
        return NSBitmapImageRep(cgImage: try #require(r.cgImage))
    }
    private static func color(_ i: NSBitmapImageRep, _ x: Int, _ y: Int) -> (light: Double, alpha: Double) {
        let c = i.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) ?? .clear
        return (0.3 * c.redComponent + 0.59 * c.greenComponent + 0.11 * c.blueComponent, c.alphaComponent)
    }
    private static let head = [300, 200, 400, 160, 500, 200, 540, 300, 480, 390, 400, 410, 320, 390, 260, 300]

    @Test func aLumpIsLitFromTheUpperLeftAndCastsAShadow() throws {
        let i = try Self.image([(Self.item(Self.head, "cs", "lump"), 1)]), b = 0.6
        let up = Self.color(i, Int(310 * b), Int(225 * b)), low = Self.color(i, Int(497 * b), Int(365 * b)), middle = Self.color(i, Int(400 * b), Int(290 * b))
        #expect(up.light > middle.light && middle.light > low.light + 0.05 && middle.alpha == 1, "\(up) \(middle) \(low)")
        // Below it lies a shadow, above it nothing.
        #expect(Self.color(i, 246, 250).alpha > 0.1 && Self.color(i, 240, 91).alpha < 0.02)
    }
    @Test func aDentIsDarkWhereALumpIsLight() throws {
        let i = try Self.image([(Self.item([300, 200, 500, 400], "oval", "dent", "tan"), 1)])
        #expect(Self.color(i, 192, 145).light < Self.color(i, 275, 212).light - 0.04)
    }
    @Test func theSameLumpElsewhereIsNotMadeAgain() throws {
        Kiln.empty()
        let a = try Self.item(Self.head, "cs", "lump"), before = Kiln.made
        _ = try Self.image([(a, 1)])
        #expect(Kiln.made == before + 1)
        _ = try Self.image([(a, 1), (Self.item(Self.head.enumerated().map { $1 + ($0 % 2 == 0 ? 100 : 40) }, "cs", "lump"), 1)])
        #expect(Kiln.made == before + 1)
    }
    @Test(arguments: ["lump", "smear", "pellets", "strand", "roll", "blades"]) func itIsLaidDownBitByBit(manner: String) throws {
        let one = try manner == "roll" || manner == "blades" ? Self.item([200, 400, 500, 380, 800, 420], "os", manner) : Self.item([200, 200, 800, 200, 800, 500, 200, 500], "c", manner)
        let covered = try [0.2, 0.6, 1].map { d in let i = try Self.image([(one, d)]); return stride(from: 0, to: 600, by: 5).reduce(0) { n, x in n + stride(from: 0, to: 375, by: 5).count { Self.color(i, x, $0).alpha > 0.9 } } }
        #expect(covered[0] > 0 && covered[0] < covered[1] && covered[1] < covered[2], "\(covered)")
    }
    /// Without the optimiser this is several times slower than in the app, so the limits are wide; the figures are printed.
    @Test func itIsQuick() throws {
        let clock = ContinuousClock(), all: [(String, PadItem)] = try [("sky", Self.item([0, 0, 1000, 625], "rect", "smear", "pink", second: "amber")), ("head", Self.item(Self.head, "cs", "lump")), ("crown", Self.item([100, 80, 500, 300], "oval", "pellets", "green", second: "lime")),
                   ("arm", Self.item([300, 300, 350, 400, 420, 420], "os", "roll", size: 40)), ("hair", Self.item([300, 200, 500, 180, 560, 300, 300, 330], "cs", "strand", "brown"))]
        _ = try Self.image([(all[1].1, 1)])
        for (name, one) in all {
            func time(_ d: Double) throws -> Double { var t = Duration.zero; let r = ImageRenderer(content: Canvas { c, _ in t = clock.measure { Self.art.paint(ArtStroke(item: one, frame: nil, drawn: d), &c) } }.frame(width: 600, height: 375)); _ = r.cgImage; return t / .milliseconds(1) }
            Kiln.empty()
            let whole = try time(1), kept = try time(1), steps = try (1...10).map { try time(Double($0) / 11) }
            print("CLAY \(name): whole \(whole) ms, kept \(kept) ms, a step \(steps.reduce(0, +) / 10) ms, at most \(steps.max()!) ms")
            #expect(kept < 12 && whole < 900, "\(name)")
        }
    }
    @Test func aPrintedPageShowsThePicture() throws {
        var board = Board()
        board.style = .clay
        board.pages[0].steps = [Step(id: 1, name: "wall", sketch: [try Self.item([0, 0, 1000, 625], "rect", "smear", "red")])]
        let data = try #require(Export.pdf(board)), file = try #require(CGDataProvider(data: data as CFData))
        let page = try #require(CGPDFDocument(file)?.page(at: 1)), box = page.getBoxRect(.mediaBox)
        let c = try #require(CGContext(data: nil, width: 100, height: 60, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.scaleBy(x: 100 / box.width, y: 60 / box.height)
        c.drawPDFPage(page)
        let i = Pixels(try #require(c.makeImage()))
        for (x, y) in [(30, 20), (50, 30), (90, 50)] { #expect(i[x, y].r > 110 && i[x, y].r > i[x, y].g * 2, "\(i[x, y])") }
    }
    @Test func theLongestStoryStaysInItsRoom() throws {
        Kiln.empty()
        for i in 0..<60 { _ = Kiln.cast(Kiln.Key(points: [i], tint: 0, manner: "t")) { Kiln.Order(edge: [], caps: [Kiln.Cap(a: .zero, b: CGPoint(x: 500, y: 300), from: 9, to: 9)], tint: Shade.ink, second: nil, box: CGRect(x: 0, y: 0, width: 600, height: 375)) } }
        #expect(Kiln.held <= Kiln.most)
    }
}

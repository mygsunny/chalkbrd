import SwiftUI
import Testing
import PDFKit

/// What is special about paper.
@Suite struct CutPaperArtTests {
    private static let art = CutPaperArt()
    private static func item(_ m: [String: Any], in body: PadItem? = nil) -> PadItem { PadItem.all(m, in: body, art: art.guide).first! }
    private static func piece(_ p: [Int], _ manner: String = "plain", form: String = "cs", s: Int = 3) -> PadItem { item(["k": "l", "p": p, "f": form, "c": "#C8553D", "d": "#F2A65A", "m": manner, "s": s]) }
    private static let whole = [0, 200, 200, 170, 420, 230, 650, 180, 1000, 220, 1000, 625, 0, 625], usual = [400, 200, 520, 180, 600, 260, 560, 380, 420, 400, 360, 300]
    /// Really drawn, by the processor alone; the screen has the help of the graphics chip.
    private static func draw(_ i: PadItem, _ drawn: Double) {
        let c = CGContext(data: nil, width: 1200, height: 750, bitsPerComponent: 8, bytesPerRow: 4800, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ImageRenderer(content: ArtCanvas(art: art, item: i, frame: nil, k: 2, drawn: drawn).frame(width: 1200, height: 750)).render { _, draw in draw(c) }
    }
    @Test func aSheetIsLaidDownQuickly() throws {
        print("PAPER GRAIN \(ContinuousClock().measure { _ = PaperTile.grain }) TISSUE \(ContinuousClock().measure { _ = PaperTile.tissue(.cream, .night) }) AGAIN \(ContinuousClock().measure { _ = PaperTile.tissue(.board, .night) })")
        for (name, i, most) in [("page tissue", Self.piece(Self.whole, "tissue"), 60.0), ("page torn", Self.piece(Self.whole, "torn"), 60), ("usual tissue", Self.piece(Self.usual, "tissue"), 30), ("usual fringe", Self.piece(Self.usual, "fringe"), 30),
                                ("leaves", Self.item(["k": "scatter", "p": [100, 100, 900, 400], "n": 60, "size": 40, "f": "dash", "c": "#7A9E7E"]), 60)] as [(String, PadItem, Double)] {
            let clock = ContinuousClock(), first = clock.measure { Self.draw(i, 0.3) }
            let many = clock.measure { for n in 0..<10 { Self.draw(i, 0.35 + Double(n) * 0.06) } } / 10
            print("PAPER TIME \(name): first \(first), then \(many)")
            // Together with the making of the picture, which the screen does without.
            #expect(many < .milliseconds(most * 4), "\(name)")
        }
    }
    /// The time of `paint` alone, without the drawing of what it asks for.
    @Test func paintAsksForLittle() {
        for i in [Self.piece(Self.whole, "torn"), Self.piece(Self.usual, "dots")] {
            let clock = ContinuousClock()
            var time = Duration.zero
            let view = Canvas { c, _ in time = clock.measure { for n in 0..<20 { var d = c; Self.art.paint(ArtStroke(item: i, frame: nil, drawn: 0.3 + Double(n) / 30), &d) } } / 20 }.frame(width: 600, height: 375)
            _ = ImageRenderer(content: view).cgImage
            print("PAPER ASKS \(time)")
            #expect(time > .zero && time < .milliseconds(16))
        }
    }
    @Test func aMovedSheetIsTheSamePiece() {
        let a = Self.piece(Self.usual, "torn"), b = a.copy(of: 1, by: CGPoint(x: 0.0613, y: -0.0371))
        #expect(PaperSheet.of(ArtStroke(item: a, frame: nil)) === PaperSheet.of(ArtStroke(item: b, frame: nil)))
        // Another height is another shadow, and longer.
        let low = PaperSheet.of(ArtStroke(item: Self.piece(Self.usual, s: 1), frame: nil)), high = PaperSheet.of(ArtStroke(item: Self.piece(Self.usual, s: 5), frame: nil))
        #expect((high.shadow?.box.width ?? 0) > (low.shadow?.box.width ?? 0) + 20)
    }
    /// A sheet that ends at the edge of the page shows no cut edge there, and comes in from there.
    @Test func aBackgroundRunsOverTheEdge() {
        let ground = PaperSheet.of(ArtStroke(item: Self.piece(Self.whole), frame: nil)), one = PaperSheet.of(ArtStroke(item: Self.piece(Self.usual), frame: nil))
        #expect(ground.box.minX < -10 && ground.box.width > 620 && (ground.from?.y ?? 0) > 100 && one.from == nil)
    }
    /// No box is seen around strewn snippets: at its corners there is bare ground.
    @Test func snippetsHaveNoBoxAroundThem() throws {
        for f in ["tree", "dash", "dot", "star", "wave"] {
            let i = Self.item(["k": "scatter", "p": [200, 200, 800, 500], "n": 12, "size": 30, "f": f, "c": "#2E5E4E"]), with = try Pixels(onePage([i]), .cutPaper, width: 600), bare = try Pixels(onePage([]), .cutPaper, width: 600), n = with.changed(bare)
            #expect(n > 100 && n < 9_000, "\(f) \(n)")
        }
    }
    @Test func aKiteIsCreasedAlongItsSpine() {
        let kite = PaperSheet.of(ArtStroke(item: Self.piece([500, 100, 600, 200, 500, 400, 400, 200], "fold", form: "c"), frame: nil))
        #expect(abs(abs(kite.turn) - .pi / 2) < 0.01)
    }
    #if DEBUG
    private nonisolated static let look = ProcessInfo.processInfo.environment["CHALK_LOOK"]
    /// With a folder in the environment (TEST_RUNNER_CHALK_LOOK) it leaves pictures to look at: a sheet of all papers, each at moments of its drawing, a small page and a printed one.
    @Test(.enabled(if: look != nil)) func pictures() throws {
        let to = URL(fileURLWithPath: try #require(Self.look))
        var all: [PadItem] = [Self.item(["k": "b", "p": [0, 0, 1000, 625], "f": "rect", "c": "#F6E7C8", "m": "plain", "s": 1])]
        for (n, m) in Self.art.guide.manners.enumerated() {
            let x = 40 + n % 5 * 190, y = 90 + n / 5 * 180
            all.append(Self.item(["k": "l", "p": [x, y + 60, x + 50, y, x + 130, y + 10, x + 160, y + 80, x + 90, y + 140, x + 20, y + 120], "f": "cs", "c": ["#C8553D", "#2E5E4E", "#1F3A5F"][n % 3], "d": ["#F2A65A", "#7A9E7E", "#6C9BC2"][n % 3], "m": m, "s": 1 + n % 5]))
        }
        all.append(Self.item(["k": "l", "p": [60, 480, 200, 440, 330, 520], "f": "os", "c": "#C8553D", "m": "plain", "s": 34])); all.append(Self.item(["k": "l", "p": [380, 500, 560, 450], "f": "a", "c": "#2A2733", "m": "plain", "s": 14]))
        all.append(Self.item(["k": "l", "p": [600, 470, 650, 500, 700, 470], "f": "os", "c": "#2A2733", "m": "plain", "s": 6])); all.append(Self.item(["k": "l", "p": [740, 500, 800, 440, 900, 520], "f": "os", "c": "#2A2733", "m": "stripes", "s": 4]))
        for (n, f) in ["dash", "dot", "star", "wave", "tree"].enumerated() { all.append(Self.item(["k": "scatter", "p": [40 + n * 190, 540, 200 + n * 190, 610], "n": 9, "size": 34, "f": f, "c": "#E4572E"])) }
        func write(_ i: CGImage?, _ name: String) throws { try i.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }?.write(to: to.appending(path: name)) }
        for t in [0.12, 0.3, 0.5, 1] {
            try write(ImageRenderer(content: ZStack { ForEach(all.indices, id: \.self) { n in ArtCanvas(art: Self.art, item: all[n], frame: nil, k: 2.5, drawn: n == 0 ? 1 : t) } }.frame(width: 1500, height: 938)).cgImage, "at\(t).png")
        }
        try write(ImageRenderer(content: StillPage(page: onePage(all, title: "Papers"), style: .cutPaper, width: 146)).cgImage, "small.png")
        var board = Board(); board.style = .cutPaper; board.pages = [onePage(all, title: "Papers")]
        try Export.pdf(board)?.write(to: to.appending(path: "page.pdf"))
    }
    #endif
}

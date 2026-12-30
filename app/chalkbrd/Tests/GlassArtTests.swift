import SwiftUI
import Testing

@Suite struct GlassArtTests {
    private let art = GlassArt()
    private func item(_ p: [Int], _ form: String = "cs", _ manner: String, color: String = "cobalt", other: String = "turquoise", size: Int = 0) throws -> PadItem {
        try #require(PadItem.all(["k": "l", "p": p, "f": form, "c": color, "d": other, "m": manner, "s": size], art: art.guide).first)
    }
    private let sky = [0, 0, 1000, 0, 1000, 625, 0, 625], hill = [100, 300, 400, 200, 800, 260, 900, 500, 300, 560]
    private func seen(_ item: PadItem, _ drawn: Double, scale: CGFloat = 1) throws -> Pixels {
        let page = ZStack { Color.black; ArtCanvas(art: art, item: item, frame: nil, k: 1, drawn: drawn) }.frame(width: 600, height: 375), r = ImageRenderer(content: page)
        r.scale = scale
        return Pixels(try #require(r.cgImage))
    }

    @Test func aLargeAreaIsManyPanesOfManyColors() throws {
        let work = GlassWindow.of(ArtStroke(item: try item(sky, "c", "mosaic", size: 60), frame: nil), scale: 1)
        #expect(work.count > 60 && work.count < 420)
        let p = try seen(try item(sky, "c", "mosaic", size: 60), 1), tones = Set((0..<20).flatMap { x in (0..<12).map { y in let s = p[x * 29 + 20, y * 30 + 20]; return "\(Int(s.r / 24)) \(Int(s.g / 24)) \(Int(s.b / 24))" } })
        #expect(tones.count > 25, "\(tones.count)")
    }
    /// However small the pieces are that were asked for, neither the eye nor the Mac has to deal with thousands.
    @Test(arguments: ["mosaic", "along", "folds", "across", "radial", "scales", "leaves", "leaf", "diamond", "whole"]) func neverTooManyPanes(manner: String) throws {
        for p in [sky, hill, [300, 300, 306, 300, 304, 306], [100, 300, 900, 300, 900, 303, 100, 303]] {
            let n = GlassWindow.of(ArtStroke(item: try item(p, "c", manner, size: 1), frame: nil), scale: 1).count
            #expect(n > 0 && n < 900, "\(manner): \(n)")
        }
    }
    @Test func movedGlassIsTheSameGlass() throws {
        let one = try item(hill, "cs", "along"), two = one.copy(of: 1, by: CGPoint(x: 0.05, y: 0.05))
        #expect(GlassWindow.of(ArtStroke(item: one, frame: nil), scale: 1) === GlassWindow.of(ArtStroke(item: two, frame: nil), scale: 1))
        #expect(GlassWindow.of(ArtStroke(item: one, frame: nil), scale: 1) !== GlassWindow.of(ArtStroke(item: try item(hill, "cs", "along", color: "ruby"), frame: nil), scale: 1))
    }
    @Test func leadComesFirstAndThenPaneAfterPane() throws {
        let it = try item(hill, "cs", "mosaic", color: "gold", other: "ruby"), dark = Pixels(try #require(ImageRenderer(content: Color.black.frame(width: 600, height: 375)).cgImage))
        let steps = try [0.2, 0.5, 0.8, 1].map { try seen(it, $0).changed(dark, by: 90) }
        #expect(steps[0] < 1500 && steps[0] < steps[1] && steps[1] < steps[2] && steps[2] < steps[3], "\(steps)")
    }
    @Test func aStripIsFilledUpToItsLead() throws {
        // A level line has no height of its own: the glass must still be as broad as it was asked to be.
        let p = try seen(try item([100, 300, 900, 300], "o", "across", color: "gold", other: "", size: 40), 1)
        for y in [172, 180, 188] { #expect(p[300, y].light > 0.3 || p[306, y].light > 0.3, "\(y)") }
    }
    /// A usual shape once it is worked out, frame after frame. Tests are not optimised, so there is much room to the 8 ms of the app.
    @Test func framesAreFast() throws {
        let it = try item(hill, "cs", "along"), clock = ContinuousClock()
        _ = try seen(it, 1)
        let time = try clock.measure { for i in 1...10 { _ = try seen(it, Double(i) / 10) } } / 10
        #expect(time < .milliseconds(60), "\(time)")
    }
    /// A gradient that ran out to nothing lay over the printed page as a black sheet.
    @Test func thePrintedPageLetsThePictureBeSeen() throws {
        var board = Board()
        (board.pages, board.style) = ([onePage([try item(sky, "c", "mosaic", color: "gold", other: "")])], .glass)
        let pdf = try #require(Export.pdf(board)), paper = try #require(ExportTests.pictures(pdf, width: 600).first), light = (0..<10).map { paper.at(0.15 + Double($0) * 0.07, 0.35).light }.max() ?? 0
        #expect(light > 0.4, "\(light)")
    }
}

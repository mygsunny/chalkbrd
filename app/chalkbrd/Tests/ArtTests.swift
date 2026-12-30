import PDFKit
import SwiftUI
import Testing

/// What holds for every art. What is special about one is in a test file of its own.
@Suite struct ArtTests {
    private static func item(_ m: [String: Any], _ art: ArtGuide, in body: PadItem? = nil) -> PadItem? { PadItem.all(m, in: body, art: art).first }
    /// Dark gray and never green, with chalk left from many times of wiping, but nowhere so much that chalk could not be read on it.
    @Test func theBlackboardIsWipedSlate() throws {
        let b = Shade.board, d = Slate.dust(800, 500), mean = d.reduce(0, +) / Float(d.count), most = Double(d.max()!)
        #expect(abs(b.r - b.g) < 4 && abs(b.g - b.b) < 4 && b.r < 60 && DrawingStyle.pens[4] == .blackboard)
        #expect(mean > 0.04 && mean < 0.14 && d.min()! < 0.03 && most > 0.18)
        #expect(Shade.chalk.contrast(b.mixed(most, of: Shade(226, 228, 230))) > 4.5)
        // The same one every time.
        #expect(Slate.dust(200, 125) == Slate.dust(200, 125) && Slate.image?.width == 1600)
    }
    /// The dark specks in chalk, half as strong as they were, and adjustable down to none.
    @Test func theSpecksInChalkCanBeAdjusted() throws {
        func dark(_ part: Double) throws -> Int {
            let i = try #require(Grain.image(.chalk, .board, part)); var d = [UInt8](repeating: 0, count: i.width * i.height * 4)
            CGContext(data: &d, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
            return stride(from: 3, to: d.count, by: 4).reduce(0) { $0 + Int(d[$1]) }
        }
        let full = try dark(1), half = try dark(0.5), none = try dark(0)
        #expect(none == 0 && abs(Double(half) / Double(full) - 0.5) < 0.03 && Preferences().chalkSpecks == 0.5)
    }
    /// Half as wobbly as it was, straight when it is set to nothing, and no other pen follows.
    @Test func howMuchItWobblesCanBeAdjusted() {
        #expect(Preferences().wobble == 0.5 && abs(DrawingStyle.wobbly.wobble - 1.3) < 0.001 && DrawingStyle.finePen.wobble == 0 && DrawingStyle.crayon.wobble == 0.7)
        let line = [CGPoint(x: 0, y: 0), CGPoint(x: 300, y: 0)]
        func far(_ w: CGFloat) -> CGFloat { Brush.shaken(line, w).map { abs($0.y) }.max() ?? 0 }
        #expect(far(0) == 0 && far(1.3) > 0 && abs(far(1.3) / far(2.6) - 0.5) < 0.1)
    }
    /// The palette: the pens in one folder at the beginning, the looks for photos among the arts, oil at the end, and in the folder the way back at the end.
    @Test func thePaletteHasItsOrder() {
        let all = StyleTile.all(withLooks: true)
        #expect(all.first == .pens && all.last == .style(.oil) && all.count == 14 && Set(all).count == 14)
        #expect(PaintedLook.allCases.allSatisfy { all.contains(.look($0)) } && !all.contains { if case .style(let s) = $0 { DrawingStyle.pens.contains(s) } else { false } })
        #expect(StyleTile.inFolder == DrawingStyle.pens.map(StyleTile.style) + [.back] && StyleTile.all(withLooks: false).count == 11)
    }
    /// Beside its name wherever it is chosen, and nowhere else: in a sentence it stays "Oil painting".
    @Test func onlyOilWarnsOfHeavyUsage() {
        #expect(DrawingStyle.oil.label == "Oil painting “caution, heavy usage”" && DrawingStyle.oil.title == "Oil painting")
        #expect(DrawingStyle.allCases.filter { $0.caution != nil } == [.oil] && DrawingStyle.crayon.label == "Crayon")
    }
    @Test(arguments: DrawingStyle.arts) func theGuideIsWhole(style: DrawingStyle) throws {
        let g = try #require(style.art).guide
        #expect(!g.role.isEmpty && g.craft.count > 200 && !g.colorRule.isEmpty && g.strokes <= DrawingStyle.mostStrokes && g.points <= DrawingStyle.mostPoints)
        #expect(Set(g.colors.map(\.name)).count == g.colors.count && Set(g.manners).count == g.manners.count)
    }
    @Test(arguments: DrawingStyle.arts) func everyMannerIsSeenAndGrows(style: DrawingStyle) throws {
        let art = try #require(style.art), color = art.guide.colors.dropFirst().first?.name ?? "#C04020"
        for manner in art.guide.manners.isEmpty ? [""] : art.guide.manners { for form in ["cs", "os"] {
            let one = try #require(Self.item(["k": "l", "p": [200, 200, 700, 180, 800, 420, 300, 480], "f": form, "c": color, "d": "", "m": manner, "s": 30], art.guide))
            #expect(one.paint?.manner == (manner.isEmpty ? nil : manner))
            let page = BoardPage(steps: [Step(id: 1, name: "a", sketch: [one])]), empty = try Pixels(BoardPage(), style, width: 300)
            #expect(try Pixels(page, style, width: 300).changed(empty) > 60, "\(style) \(manner) \(form)")
            // Moved by hand it is the same thing at another place.
            var moved = page
            moved.transform(.step(1), by: CGPoint(x: 0.05, y: 0.02))
            #expect(moved.items[0].paint == one.paint)
        } }
    }
    /// Gradients that are partly clear come out solid in a PDF and would cover the page.
    @Test(arguments: DrawingStyle.arts) func thePrintedPageIsTheSamePicture(style: DrawingStyle) throws {
        let art = try #require(style.art), color = art.guide.colors.dropFirst().first?.name ?? "#C04020"
        var board = Board()
        board.style = style
        board.pages[0].title = "A page"
        board.pages[0].steps = [Step(id: 1, name: "a", sketch: [try #require(Self.item(["k": "b", "p": [150, 150, 850, 500], "f": "oval", "c": color, "d": "", "m": art.guide.manners.first ?? "", "s": 30], art.guide))])]
        let pdf = try #require(Export.pdf(board).flatMap { PDFDocument(data: $0) }?.page(at: 0)), printed = pdf.thumbnail(of: CGSize(width: 300, height: 188), for: .mediaBox), seen = try Pixels(board.pages[0], style, width: 300)
        let rep = try #require(printed.cgImage(forProposedRect: nil, context: nil, hints: nil).map { NSBitmapImageRep(cgImage: $0) })
        var off = 0.0, n = 0.0
        for x in stride(from: 0.05, to: 1, by: 0.05) { for y in stride(from: 0.04, to: 0.6, by: 0.05) {
            guard let c = rep.colorAt(x: Int(x * Double(rep.pixelsWide)), y: Int(y / Pad.height * Double(rep.pixelsHigh)))?.usingColorSpace(.sRGB) else { continue }
            off += seen.at(x, y).distance(Shade(c.redComponent * 255, c.greenComponent * 255, c.blueComponent * 255)); n += 1
        } }
        #expect(off / n < 45, "\(style) \(off / n)")
    }
    @Test(arguments: DrawingStyle.arts) func theGreetingIsReadOnEveryGround(style: DrawingStyle) throws {
        let bare = try Pixels(BoardPage(), style, width: 200)
        #expect(bare.at(0.5, 0.3).contrast(style.isDarkGround ? .chalk : .ink) > 4, "\(style)")
    }
    @Test func aBoardStaysInItsArt() async {
        #expect(!DrawingStyle.oil.turns(into: .finePen) && !DrawingStyle.finePen.turns(into: .oil) && !DrawingStyle.oil.turns(into: .pixel) && DrawingStyle.finePen.turns(into: .crayon))
        #expect(DrawingStyle.pens.count == 9 && DrawingStyle.pens.count + DrawingStyle.arts.count + 2 == DrawingStyle.allCases.count)
        let d = Desk3()
        d.center.setStyle(.oil)
        #expect(d.center.board.style == .oil, "nothing is drawn yet")
        d.center.setStyle(.finePen)
        await d.draws("A castle", Desk3.step("castle"))
        d.center.setStyle(.oil)
        #expect(d.center.board.style == .finePen)
        d.center.setStyle(.crayon)
        #expect(d.center.board.style == .crayon)
        d.center.newBoard(.pixel)
        #expect(d.center.board.style == .pixel && d.center.board.isEmpty)
    }
    @Test func aColorIsReadAndKept() throws {
        let g = ArtGuide(role: "a", craft: "", colors: [("sea", 0x204080), ("sand", 0xE0C080)], colorRule: "", manners: ["dab"], hasSecond: true, hasSize: true)
        let a = try #require(Self.item(["k": "b", "p": [1, 1, 300, 200], "f": "rect", "c": "sand", "d": "#FF0000", "m": "dab", "s": 12], g))
        #expect(a.paint == Paint(tint: 0xE0C080, name: "sand", other: 0xFF0000, otherName: "#FF0000", manner: "dab", size: 12) && a.ink.contains("sand"))
        #expect(Self.item(["k": "b", "p": [1, 1, 300, 200], "f": "rect", "c": "nonsense", "m": "other", "s": -4], g)?.paint == Paint(tint: 0x204080, name: "sea"))
        #expect(Paint.hex("#abc", []) == 0xAABBCC && Paint.hex("red", []) == nil)
        #expect(Paint.chalk(0x2050E0) == .blue && Paint.chalk(0x808080) == nil && Paint.chalk(0x30A040) == .green)
        #expect(try JSONDecoder().decode(PadItem.self, from: JSONEncoder().encode(a)) == a)
        // Another colour keeps the way it is painted.
        var board = Board()
        board.style = .oil
        board.pages[0].steps = [Step(id: 1, name: "boat", sketch: [try #require(Self.item(["k": "b", "p": [100, 200, 400, 400], "f": "rect", "c": "#102030"], DrawingStyle.oil.art!.guide))])]
        let out = BoardKit.feed(BoardKit.answer(BoardKit.mark(page: 1, name: "boat", ##"{"k":"recolor","steps":[1],"items":[],"color":"#F03020"}"##)), to: board).board.pages[0]
        #expect(out.items.last?.paint?.tint == 0xF03020)
    }
    /// Taller than what is free above the lower edge of the window, macOS puts the styles at the side of it.
    @Test func theStylesFitAboveTheWindowsEdge() {
        let screen = CGRect(x: 0, y: 80, width: 1512, height: 870)
        for low in [80.0, 200, 420] { #expect(low + StyleAnchor.room(window: CGRect(x: 100, y: low, width: 1000, height: 500), screen: screen) <= screen.maxY - 40) }
        // A window that reaches below the screen, and one on a very large display.
        #expect(StyleAnchor.room(window: CGRect(x: 0, y: -200, width: 1000, height: 700), screen: screen) <= 870 - 40)
        #expect(StyleAnchor.room(window: CGRect(x: 0, y: 0, width: 1000, height: 700), screen: CGRect(x: 0, y: 0, width: 3000, height: 2000)) == 836)
    }
    /// Chalk is the first of the pens and the style of new boards. The detailed sketch is gone: its boards open in the fine pen.
    @Test func chalkIsTheFirstPen() throws {
        #expect(try JSONDecoder().decode([DrawingStyle].self, from: Data(#"["pencil","chalk","detailed"]"#.utf8)) == [.pencil, .chalk, .finePen])
        #expect(Array(DrawingStyle.pens.prefix(2)) == [.chalk, .finePen] && DrawingStyle.pens.count == 9 && Preferences().drawingStyle == .chalk)
        // Who had the fine pen because it was the first gets chalk once; who chooses it from now on keeps it.
        func saved(_ v: [String: Any]) throws -> Preferences { Preferences(saved: try JSONSerialization.data(withJSONObject: v)) }
        #expect(try saved(["drawingStyle": "finePen"]).drawingStyle == .chalk && saved(["drawingStyle": "crayon"]).drawingStyle == .crayon)
        #expect(try saved(["drawingStyle": "finePen", "beginsInChalk": true]).drawingStyle == .finePen)
    }
    /// What looks rough belongs to the strokes: a thing that moves takes its specks along, and bare paper has none.
    @Test func theGrainMovesWithTheThing() throws {
        for style in [DrawingStyle.chalk, .crayon, .pencil, .watercolour, .blackboard] {
            #expect(Grain.specks(style, .light, k: 1) != nil)
            let page = BoardPage(steps: [Step(id: 1, name: "box", sketch: [PadItem(shape: .box(CGRect(x: 0.1, y: 0.1, width: 0.3, height: 0.3), round: false), text: "", color: .blue, isQuiet: false)])])
            let view = { (by: CGFloat) in Pieces(page: page, show: page.pieces, style: style, width: 600).offset(x: by).frame(width: 600, height: 380, alignment: .topLeading) }
            func bytes(_ by: CGFloat, _ cut: CGRect) throws -> Data { let r = ImageRenderer(content: view(by)); r.scale = 1; let i = try #require(r.cgImage?.cropping(to: cut)); let c = try #require(CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)); c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)); return Data(bytes: c.data!, count: i.width * i.height * 4) }
            let there = try bytes(0, CGRect(x: 100, y: 100, width: 90, height: 90)), moved = try bytes(37, CGRect(x: 137, y: 100, width: 90, height: 90))
            #expect(there == moved, "\(style) leaves its grain behind")
            #expect(Set(stride(from: 0, to: there.count, by: 4).map { there[$0] }).count > 4, "\(style) has no grain")
        }
        #expect(Grain.specks(.finePen, .light, k: 1) == nil)
    }
    /// The bar comes up in the lowest 4 % of the window, large or small, and stays while one is at it.
    @Test func theBarComesUpAtTheLowerEdge() {
        for h in [600.0, 900, 1400] { #expect(BoardView.brings(h * 0.97, height: h, isShown: false) && !BoardView.brings(h * 0.95, height: h, isShown: false) && BoardView.brings(h - 140, height: h, isShown: true) && !BoardView.brings(h - 160, height: h, isShown: true)) }
    }
}

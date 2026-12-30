import AppKit
import SwiftUI
import Testing

/// A picture as plain figures.
struct Pixels {
    let width: Int, height: Int, bytes: [UInt8]
    init(_ image: CGImage) {
        (width, height) = (image.width, image.height)
        var all = [UInt8](repeating: 0, count: image.width * image.height * 4)
        all.withUnsafeMutableBytes { b in
            let c = CGContext(data: b.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        bytes = all
    }
    init(_ page: BoardPage, _ style: DrawingStyle, width: CGFloat = 176, scale: CGFloat = 1, photo: @escaping (UUID) -> NSImage? = { _ in nil }) throws {
        self.init(try #require(Export.picture(page, style, width: width, scale: scale, photo: photo)?.cgImage(forProposedRect: nil, context: nil, hints: nil)))
    }
    subscript(x: Int, y: Int) -> Shade { let o = (y * width + x) * 4; return Shade(Double(bytes[o]), Double(bytes[o + 1]), Double(bytes[o + 2])) }
    /// At a place of the page.
    func at(_ x: Double, _ y: Double) -> Shade { self[min(width - 1, Int(x * Double(width))), min(height - 1, Int(y * Double(width)))] }
    /// How many points differ clearly.
    func changed(_ o: Pixels, by far: Double = 18) -> Int { (0..<width * height).count { let i = $0 * 4; return Shade(Double(bytes[i]), Double(bytes[i + 1]), Double(bytes[i + 2])).distance(Shade(Double(o.bytes[i]), Double(o.bytes[i + 1]), Double(o.bytes[i + 2]))) > far } }
    /// Where something dark is, in page units.
    func ink(on paper: Shade = .cream) -> CGRect? {
        var box: CGRect?
        for y in 0..<height { for x in 0..<width where self[x, y].distance(paper) > 110 { let p = CGRect(x: x, y: y, width: 1, height: 1); box = box?.union(p) ?? p } }
        return box.map { CGRect(x: $0.minX / CGFloat(width), y: $0.minY / CGFloat(width), width: $0.width / CGFloat(width), height: $0.height / CGFloat(width)) }
    }
}
func onePage(_ items: [PadItem], title: String = "") -> BoardPage { BoardPage(title: title, steps: [Step(id: 1, name: "it", sketch: items)]) }
func plainPhoto(_ color: NSColor) -> NSImage { NSImage(size: NSSize(width: 40, height: 30), flipped: false) { color.setFill(); $0.fill(); return true } }

struct StylePageTests {
    /// Every kind of stroke, a photo and a storyboard with a scene at night, on one page.
    private var full: (page: BoardPage, photo: UUID) {
        let photo = Photo(box: CGRect(x: 0.72, y: 0.4, width: 0.2, height: 0.15)), kinds = StyleSample.kinds(.red)
        var page = BoardPage(title: "Everything 全部", photos: [photo], tiles: [Tile(id: 1, [1, 1, 2, 1])!, Tile(id: 2, [1, 2, 1, 1])!])
        page.tiles![1].paper = .night
        page.steps = kinds.enumerated().map { i, k in Step(id: i + 1, name: k.name, sketch: [i % 2 == 0 ? k.item : k.item.scaled(0.5, around: CGPoint(x: 0.45, y: 0.3), by: CGPoint(x: -0.27, y: 0.15))], tile: i % 2 + 1) }
        page.steps.append(Step(id: 99, name: "road", sketch: [StyleSample.item(.line([CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.1, y: 0.5)], tip: true, closed: false, smooth: false), nil)], tile: 1))
        return (page, photo.id)
    }

    @Test(arguments: DrawingStyle.allCases) func everyKindOfStrokeIsSeen(style: DrawingStyle) throws {
        let blank = try Pixels(BoardPage(), style)
        #expect(blank.width == 176 && blank.height == 110)
        for (name, item) in StyleSample.kinds() {
            let n = try Pixels(onePage([item]), style).changed(blank)
            #expect(n > 20, "\(name): \(n) points")
        }
    }
    @Test(arguments: DrawingStyle.allCases) func fullPageWithPhotoAndStoryboard(style: DrawingStyle) throws {
        let (page, id) = full, red = plainPhoto(NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)), picture = try Pixels(page, style, width: 352) { $0 == id ? red : nil }
        #expect(picture.changed(try Pixels(BoardPage(), style, width: 352)) > 5_000)
        // Neither wax nor chalk lies over the photo.
        for (x, y) in [(0.75, 0.43), (0.82, 0.47), (0.89, 0.52)] { #expect(picture.at(x, y).distance(Shade(255, 0, 0)) < 40, "\(picture.at(x, y))") }
        // Without its file the page is there all the same.
        #expect(try Pixels(page, style, width: 352).changed(picture) > 500)
    }
    @Test func nightSceneIsDarkOnlyInItsTile() throws {
        var page = BoardPage(steps: [], tiles: [Tile(id: 1, [1, 1, 1, 1])!, Tile(id: 2, [2, 1, 1, 1])!])
        page.tiles![1].paper = .night
        let p = try Pixels(page, .watercolour, width: 352), a = Tile.box(1, 1), b = Tile.box(2, 1)
        #expect(p.at(a.midX, a.midY).distance(.cream) < 12)
        #expect(p.at(b.midX, b.midY).distance(.night) < 12)
        #expect(p.at(b.midX, Tile.box(2, 2).midY).distance(.cream) < 12)
        #expect(p.at(a.minX, a.midY).distance(.cream) > 60, "Its frame")
    }
    @Test func anotherStyleChangesThePictureNotTheBoard() throws {
        var board = Board()
        board.pages = [full.page]
        let before = board.pages, saved = { (b: Board) in let e = JSONEncoder(); e.outputFormatting = .sortedKeys; return try e.encode(b.pages) }, bytes = try saved(board)
        var seen: [(DrawingStyle, Pixels)] = []
        // These are drawn otherwise by the AI, with the same clean shapes as Anime.
        for style in DrawingStyle.allCases where ![.copied, .painted, .chibi].contains(style) {
            board.style = style
            let new = try Pixels(board.pages[0], board.style)
            for (other, old) in seen { #expect(new.changed(old, by: 10) > 100, "\(style) looks like \(other)") }
            seen.append((style, new))
            #expect(Thumbs.key(board.pages[0], style) != Thumbs.key(board.pages[0], style == .finePen ? .chalk : .finePen))
        }
        #expect(board.pages == before)
        #expect(try saved(board) == bytes)
        board.style = .finePen
        #expect(try Pixels(board.pages[0], board.style).bytes == seen[0].1.bytes, "And back again it is what it was")
    }
    @Test func wipedOffIsNotDrawn() throws {
        var wipe = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        wipe.erases = [0]
        let shape = StyleSample.kinds()[4].item
        #expect(try Pixels(onePage([shape, wipe]), .finePen).changed(Pixels(BoardPage(), .finePen)) == 0)
    }

    // MARK: Places

    @Test(arguments: [("Label", false, CGPoint(x: 0.3, y: 0.3)), ("右边的字", true, CGPoint(x: 0.7, y: 0.5)), ("Edge", true, CGPoint(x: 0.99, y: 0.61))]) func labelIsAtTheSamePlaceAtEverySize(text: String, big: Bool, at: CGPoint) throws {
        // Watercolor has bare paper, so that all that is dark is the word.
        let page = onePage([StyleSample.item(.text(at: at, centred: true, big: big), nil, text: text)])
        var board = Board()
        (board.pages, board.style) = ([page], .watercolour)
        let strip = try #require(Pixels(page, .watercolour, width: Thumbs.width, scale: 4).ink()), large = try #require(Pixels(page, .watercolour, width: 1440).ink())
        let pdf = try #require(Export.pdf(board)), paper = try #require(ExportTests.pictures(pdf, width: 1684).first?.ink())
        for (name, other) in [("strip", strip), ("PDF", paper)] {
            #expect(abs(large.midX - other.midX) < 0.006 && abs(large.midY - other.midY) < 0.006, "\(name): \(large) \(other)")
            // macOS sets very small letters a little wider apart, so the ends may differ by up to a hundredth of the page.
            for (a, b) in [(large.minX, other.minX), (large.maxX, other.maxX), (large.minY, other.minY), (large.maxY, other.maxY)] { #expect(abs(a - b) < 0.01, "\(name): \(large) \(other)") }
        }
        if at.x < 0.9 { #expect(abs(large.midX - at.x) < 0.01 && abs(large.midY - at.y) < 0.02, "\(large)") }
        #expect(large.maxX < 1 && large.maxY < Pad.height)
    }
    @Test func titleIsAtTheSamePlaceAtEverySize() throws {
        let page = BoardPage(title: "The water cycle")
        let a = try #require(Pixels(page, .watercolour, width: Thumbs.width, scale: 4).ink()), b = try #require(Pixels(page, .watercolour, width: 1440).ink())
        #expect(abs(a.minX - b.minX) < 0.006 && abs(a.maxX - b.maxX) < 0.008 && abs(a.midY - b.midY) < 0.006)
        #expect(b.maxY < Pad.head + 0.01)
    }
    @Test func textsStayOnThePage() {
        let long = "A very long label that somebody gave to a small thing", w = Pad.wide, page = CGRect(x: 0, y: 0, width: w, height: w * Pad.height)
        for text in ["Hi", long, "一个很长很长的名字写在一个很小的东西旁边真的很长"] { for big in [false, true] { for centred in [false, true] {
            var items = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: Pad.height), CGPoint(x: 1, y: Pad.height), CGPoint(x: 0.5, y: 0.3)].map { StyleSample.item(.text(at: $0, centred: centred, big: big), nil, text: text) }
            items.append(StyleSample.item(.box(CGRect(x: 0.9, y: 0.62, width: 0.1, height: 0.005), round: false), text: text))
            for (i, f) in Pad.frames(items, width: w).enumerated() { #expect(f.map { page.contains($0) } == true, "\(text) at \(i): \(String(describing: f))") }
        } } }
    }
    @Test func labelsMakeWayAndEarlierOnesStay() throws {
        let names = (0..<4).map { StyleSample.item(.text(at: CGPoint(x: 0.5, y: 0.3 + Double($0) * 0.004), centred: true, big: false), nil, text: "Name \("abcd".map(String.init)[$0])", quiet: $0 == 9) }
        // Each a little further than what counts as written again in the same place.
        let spread = names.enumerated().map { i, n in n.mapped(1) { CGPoint(x: $0.x + Double(i) * 0.021, y: $0.y) } }
        let all = Pad.frames(spread, width: Pad.wide).compactMap(\.self)
        try #require(all.count == 4)
        for i in 0..<4 {
            #expect(Pad.frames(Array(spread.prefix(i + 1)), width: Pad.wide)[i] == all[i], "What comes later moves nothing")
            for j in 0..<i { let o = all[i].intersection(all[j]); #expect(o.isNull || o.height < 4 || o.width < 4, "\(i) lies on \(j)") }
        }
    }

    // MARK: Frames of scenes

    private func points(_ path: Path) -> [(CGPoint, Bool)] { var out: [(CGPoint, Bool)] = []; path.forEach { switch $0 { case .move(let p): out.append((p, false)); case .line(let p): out.append((p, true)); default: break } }; return out }
    private func length(_ path: Path) -> Double { let p = points(path); return zip(p, p.dropFirst()).reduce(0) { $1.1.1 ? $0 + hypot($1.1.0.x - $1.0.0.x, $1.1.0.y - $1.0.0.y) : $0 } }

    @Test func frameIsOpenWhereSomethingCrosses() {
        let r = Tile.box(1, 1), gap = CGRect(x: r.maxX - 0.02, y: r.midY - 0.03, width: 0.04, height: 0.06)
        #expect(TileFrames.frame(r, without: []) == Path(r))
        #expect(TileFrames.frame(r, without: [Tile.box(3, 2)]) == Path(r))
        let open = TileFrames.frame(r, without: [gap])
        #expect(!points(open).contains { gap.contains($0.0) })
        #expect(abs(length(open) - (2 * (r.width + r.height) - 0.06)) < 0.008, "Only there")
    }
    private func story(_ items: [PadItem], tile: Int = 1) -> BoardPage { BoardPage(steps: [Step(id: 1, sketch: items, tile: tile)], tiles: [Tile(id: 1, [1, 1, 1, 1])!, Tile(id: 2, [2, 1, 1, 1])!, Tile(id: 3, [1, 2, 1, 1])!]) }
    @Test func crossingsAreWhereALineLeavesItsTile() {
        let a = Tile.box(1, 1), b = Tile.box(2, 1), y = a.midY, from = CGPoint(x: a.midX, y: y)
        func line(_ to: CGPoint, closed: Bool = false, tip: Bool = true) -> PadItem { StyleSample.item(.line(closed ? [from, to, CGPoint(x: from.x, y: from.y + 0.05)] : [from, to], tip: tip, closed: closed, smooth: false)) }
        let across = TileFrames.crossings(story([line(CGPoint(x: b.midX, y: y))]))
        #expect(!across.isEmpty && across.allSatisfy { abs($0.midY - y) < 0.001 && abs($0.midX - a.maxX) < 0.03 })
        // Both frames open there, the third stays whole.
        #expect(length(TileFrames.frame(a, without: across)) < 2 * (a.width + a.height) - 0.01)
        #expect(length(TileFrames.frame(b, without: across)) < 2 * (b.width + b.height) - 0.01)
        #expect(TileFrames.frame(Tile.box(1, 2), without: across) == Path(Tile.box(1, 2)))
        let down = TileFrames.crossings(story([line(CGPoint(x: a.midX, y: Tile.box(1, 2).midY))]))
        #expect(!down.isEmpty && down.allSatisfy { abs($0.midX - a.midX) < 0.001 && abs($0.midY - a.maxY) < 0.03 })
        // Within its tile, only just over the edge, a filled shape, or of no scene: nothing opens.
        #expect(TileFrames.crossings(story([line(CGPoint(x: a.maxX - 0.03, y: y))])).isEmpty)
        #expect(TileFrames.crossings(story([line(CGPoint(x: a.maxX + 0.01, y: y))])).isEmpty)
        #expect(TileFrames.crossings(story([line(CGPoint(x: b.midX, y: y), closed: true)])).isEmpty)
        #expect(TileFrames.crossings(story([line(CGPoint(x: b.midX, y: y))], tile: 9)).isEmpty)
        // Wiped off, it closes again.
        var wipe = line(.zero)
        wipe.erases = [0]
        #expect(TileFrames.crossings(story([line(CGPoint(x: b.midX, y: y)), wipe])).isEmpty)
    }
}

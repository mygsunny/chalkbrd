import SwiftUI
import Testing

private typealias K = BoardKit

/// A full page is there at once and is painted in portions behind its picture.
@Suite(.serialized) struct OpeningTests {
    private func full(_ title: String = "A page", ids: Int = 1) -> BoardPage {
        var p = BoardPage(title: title)
        let sky = K.box(0, 0, 1000, 400, .blue, solid: true), hill = K.box(0, 350, 1000, 625, .green, solid: true)
        var things = [K.text(500, 500, "Hello")]
        for i in 0..<14 { let x = Double(i) * 65 + 20; things.append(K.box(x, 200, x + 50, 420, i % 2 == 0 ? .red : .yellow, solid: true)) }
        p.steps = [K.step(ids, "sky", [sky]), K.step(ids + 1, "hill", [hill]), K.step(ids + 2, "things", things)]
        return p
    }
    private func dots(_ i: CGImage) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: i.width * i.height * 4)
        out.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)) }
        return out
    }

    @Test func portionsAreSmallAndLeaveNothingOut() {
        #expect(Portions.of([]).isEmpty)
        let sky = CGRect(x: 0, y: 0, width: 1, height: 0.5), leaf = CGRect(x: 0.1, y: 0.1, width: 0.01, height: 0.01), boxes = [sky, sky] + Array(repeating: leaf, count: 20) + [sky], all = Portions.of(boxes)
        #expect(all.flatMap(Array.init) == Array(boxes.indices))
        #expect(all[0] == 0..<1 && all[1] == 1..<2, "each sky for itself")
        #expect(all.allSatisfy { $0.count <= Portions.most } && all.count < 8)
    }
    @Test(arguments: DrawingStyle.allCases) func aPageInPortionsIsTheSamePicture(style: DrawingStyle) async throws {
        let page = full(), a = try #require(Export.picture(page, style, width: 300, scale: 1)?.cgImage(forProposedRect: nil, context: nil, hints: nil)), b = try #require(await Portions.picture(page, style, width: 300, scale: 1, photo: { _ in nil }))
        #expect(a.width == b.width && a.height == b.height)
        let off = zip(dots(a), dots(b)).map { abs(Int($0) - Int($1)) }
        #expect(Double(off.reduce(0, +)) / Double(off.count) < 0.6 && off.count { $0 > 24 } < off.count / 200, "\(style)")
    }
    @Test func aPictureWithoutPaperIsClearWhereNothingIsDrawn() async throws {
        var page = BoardPage()
        page.steps = [K.step(1, "box", [K.box(100, 100, 400, 400, .red, solid: true)])]
        for style in [DrawingStyle.marker, .watercolour, .finePen] {
            let image = try #require(await Portions.picture(page, style, width: 300, scale: 1, isBare: true, photo: { _ in nil })), d = dots(image), at = { (x: Int, y: Int) in d[(y * image.width + x) * 4 + 3] }
            #expect(at(75, 75) > 60 && at(250, 150) == 0, "\(style)")
        }
    }
    @Test func whatIsKnownOfAPageIsShownUntilItChanges() async throws {
        let thumbs = Thumbs()
        var page = full()
        #expect(thumbs.cover(page, .crayon, width: 300, scale: 1) == nil && thumbs.fresh(page, .crayon) == nil)
        await thumbs.paint(page, .crayon, width: 300, scale: 1) { _ in nil }
        let first = try #require(thumbs.cover(page, .crayon, width: 300, scale: 1))
        await thumbs.paint(page, .crayon, width: 300, scale: 1) { _ in nil }
        #expect(thumbs.cover(page, .crayon, width: 300, scale: 1) === first, "not painted twice")
        #expect(thumbs.cover(page, .crayon, width: 400, scale: 1) == nil && thumbs.cover(page, .crayon, width: 300, scale: 2) == nil && thumbs.cover(page, .pencil, width: 300, scale: 1) == nil)
        let small = try #require(await thumbs.make(page, .crayon) { _ in nil })
        #expect(thumbs.fresh(page, .crayon) === small && small.size == NSSize(width: 176, height: 110))
        page.steps[1].shade = 0.6
        #expect(thumbs.cover(page, .crayon, width: 300, scale: 1) == nil && thumbs.fresh(page, .crayon) == nil, "it became night")
    }
    @Test func onlyAFewLargePicturesAreKept() async {
        let thumbs = Thumbs(), pages = (0..<Thumbs.mostCovers + 2).map { full("\($0)", ids: $0 * 10) }
        for p in pages.prefix(Thumbs.mostCovers) { await thumbs.paint(p, .finePen, width: 200, scale: 1) { _ in nil } }
        // The first is looked at again, so it is not the oldest.
        #expect(thumbs.cover(pages[0], .finePen, width: 200, scale: 1) != nil)
        for p in pages.suffix(2) { await thumbs.paint(p, .finePen, width: 200, scale: 1) { _ in nil } }
        let kept = pages.map { thumbs.cover($0, .finePen, width: 200, scale: 1) != nil }
        #expect(kept.count { $0 } == Thumbs.mostCovers && kept[0] && !kept[1] && kept.suffix(2).allSatisfy { $0 })
    }
    @Test func whoTurnsAwayDoesNotWait() async {
        let page = full(), task = Task { await Portions.picture(page, .crayon, width: 300, scale: 1, photo: { _ in nil }) }
        try? await Task.sleep(for: .milliseconds(5))
        task.cancel()
        #expect(await task.value == nil)
    }
}

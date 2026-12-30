import SwiftUI

/// Painting a full page takes a tenth of a second and more, and it can only be done on the main thread. So it is done in portions, with time for everything else in between.
enum Portions {
    /// What is painted together, in the order of the page: a sky alone, small things a few at a time.
    static func of(_ boxes: [CGRect]) -> [Range<Int>] {
        var out: [Range<Int>] = [], from = 0, area = 0.0
        for (i, b) in boxes.enumerated() {
            let a = Double(b.width * b.height) / Double(Pad.height)
            if i > from, i - from >= most || area + a > large { out.append(from..<i); (from, area) = (i, 0) }
            area += a
        }
        return from < boxes.count ? out + [from..<boxes.count] : out
    }
    static let most = 6, large = 0.3
    static func boxes(_ page: BoardPage, _ pieces: [BoardPage.Piece], _ items: [PadItem]) -> [CGRect] {
        pieces.map { p in switch p { case .line(let i): items[i].bounds; case .photo(let id): page.photos.first { $0.id == id }?.outer ?? .zero; case .drawn(let id): page.layers.first { $0.id == .step(id) }?.box ?? .zero; case .ink(let id): page.layers.first { $0.id == .ink(id) }?.box ?? .zero } }
    }
    /// Until what has just changed is on its way to the screen.
    static func shown() async {
        try? await Task.sleep(for: .milliseconds(16))
        await withCheckedContinuation { go in CFRunLoopAddObserver(CFRunLoopGetMain(), CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, false, 3_000_000) { _, _ in go.resume() }, .commonModes) }
    }
    /// `ImageRenderer` hands a picture over before the graphics processor is done with it, and who looks at it first waits. That is not the main thread.
    static func ready(_ image: CGImage?) async -> CGImage? {
        guard let image else { return nil }
        return await Task.detached {
            guard let c = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return image }
            c.setBlendMode(.copy)
            c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return c.makeImage() ?? image
        }.value
    }
    /// The same picture as `Export.picture`, or without the paper and the title only what is drawn. Nil when the task was cancelled.
    static func picture(_ page: BoardPage, _ style: DrawingStyle, width: CGFloat, scale: CGFloat, isBare: Bool = false, photo: @escaping (UUID) -> NSImage?) async -> CGImage? {
        let w = Int((width * scale).rounded()), h = Int((width * Pad.height * scale).rounded())
        guard w > 0, h > 0, let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: isBare ? CGColorSpace.displayP3 : CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let pieces = page.pieces, lines = of(boxes(page, pieces, page.items)).map { StillPage.Part.pieces(Array(pieces[$0])) }
        // Straight onto the picture, in the colours of the screen, it is dot for dot what the board shows. The light that glass adds comes out right only in a picture of its own.
        let isStraight = isBare && style != .glass
        for part in isBare ? lines : [.ground] + lines + [.over] {
            let from = ContinuousClock.now, renderer = ImageRenderer(content: StillPage(page: page, style: style, width: width, photo: photo, part: part))
            if isStraight {
                renderer.render { _, draw in
                    c.saveGState()
                    c.scaleBy(x: scale, y: scale)
                    draw(c)
                    c.restoreGState()
                }
            } else {
                renderer.scale = scale
                if let image = await ready(renderer.cgImage) { c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)) }
            }
            // At least as long as it took belongs to others.
            try? await Task.sleep(for: max(.milliseconds(8), ContinuousClock.now - from))
            if Task.isCancelled { return nil }
        }
        return c.makeImage()
    }
}

/// While a page is looked at, those beside it are painted, so that they are there at once when somebody turns to them, and then the small pictures of all others.
struct PaintsAhead: View {
    let studio: Studio, width: CGFloat
    @Environment(\.displayScale) private var scale
    private struct Key: Equatable { var page: UUID, width: CGFloat, isCalm: Bool, count: Int }
    var body: some View {
        let c = studio.center
        Color.clear.allowsHitTesting(false).task(id: Key(page: c.pageID, width: width, isCalm: !c.isBusy && !c.isHandling && !studio.showsLibrary && studio.movie == nil, count: c.board.pages.count)) {
            guard !c.isBusy, !c.isHandling, !studio.showsLibrary, studio.movie == nil, let at = c.board.index(c.pageID) else { return }
            // What moves on this page comes first.
            try? await Task.sleep(for: .seconds(1))
            let style = c.board.style, pages = c.board.pages.map(c.seen)
            for i in [at + 1, at - 1] where pages.indices.contains(i) && pages[i].isSeen && !Task.isCancelled { await studio.thumbs.paint(pages[i], style, width: width, scale: min(2, scale), photo: studio.photo) }
            for i in pages.indices.sorted(by: { abs($0 - at) < abs($1 - at) }) where pages[i].isSeen && !Task.isCancelled { _ = await studio.thumbs.make(pages[i], style, photo: studio.photo) }
        }
    }
}

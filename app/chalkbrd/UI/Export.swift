import AppKit
import PDFKit
import SwiftUI

/// Pages as pictures for the strip and the library, made once and again only when something on them has changed.
@Observable final class Thumbs {
    @ObservationIgnored private var known: [UUID: (key: Int, image: NSImage)] = [:]
    @ObservationIgnored private var photos: [UUID: NSImage] = [:]
    static let width: CGFloat = 176
    func photo(_ id: UUID, _ load: () -> Data?) -> NSImage? {
        if let old = photos[id] { return old }
        guard let data = load(), let image = NSImage(data: data) else { return nil }
        if photos.count > 20 { photos = [:] }
        photos[id] = image
        return image
    }
    /// Turned over, a line may take the very same room.
    private static func pose(_ i: PadItem, _ h: inout Hasher) { h.combine(i.turn); h.combine(i.size); if case .line(let p, _, _, _) = i.shape { h.combine(p.first?.x); h.combine(p.first?.y) } }
    static func key(_ page: BoardPage, _ style: DrawingStyle) -> Int {
        var h = Hasher()
        h.combine(page.title); h.combine(style); h.combine(style.texture == .chalk ? Grain.strength.chalk : 0); h.combine(page.steps.map(\.id)); h.combine(page.steps.reduce(0) { $0 + $1.sketch.count })
        for p in page.photos { h.combine(p.id); h.combine(p.box.minX); h.combine(p.box.minY); h.combine(p.box.width); h.combine(p.turn); h.combine(p.isFlipped) }
        h.combine(page.asDrawn)
        h.combine(page.order); h.combine(page.hidden); h.combine(page.gone); h.combine(page.base)
        for l in page.ink ?? [] { h.combine(l.id); h.combine(l.points.count); h.combine(l.points.first?.x); h.combine(l.points.first?.y); h.combine(l.box.width) }
        // Where everything is: a thing may have been moved.
        for s in page.steps { for i in s.sketch { let b = i.bounds; h.combine(b.minX); h.combine(b.minY); h.combine(b.width); Self.pose(i, &h) } }
        for s in page.steps { h.combine(s.shade) }
        for t in page.tiles ?? [] { h.combine(t.at); h.combine(t.paper) }
        return h.finalize()
    }
    func image(_ page: BoardPage, _ style: DrawingStyle, photo: @escaping (UUID) -> NSImage?) -> NSImage? {
        let key = Self.key(page, style)
        if let old = known[page.id], old.key == key { return old.image }
        guard let new = Export.picture(page, style, width: Self.width, scale: 2, photo: photo) else { return nil }
        known[page.id] = (key, new)
        return new
    }
    /// The same in portions, for when nobody waits for it.
    func make(_ page: BoardPage, _ style: DrawingStyle, photo: @escaping (UUID) -> NSImage?) async -> NSImage? {
        if let old = fresh(page, style) { return old }
        guard let new = await Portions.picture(page, style, width: Self.width, scale: 2, photo: photo) else { return nil }
        keep(NSImage(cgImage: new, size: NSSize(width: Self.width, height: Self.width * Pad.height)), page, style)
        return known[page.id]?.image
    }
    func keep(_ image: NSImage, _ page: BoardPage, _ style: DrawingStyle) { known[page.id] = (Self.key(page, style), image) }
    func fresh(_ page: BoardPage, _ style: DrawingStyle) -> NSImage? { isFresh(page, style) ? old(page.id) : nil }
    /// What is drawn on a page as large as it is on the board, without its paper. The one used last is at the end.
    @ObservationIgnored private var covers: [(id: UUID, key: Int, image: CGImage)] = []
    static let mostCovers = 4, mostBytes = 200_000_000
    private static func coverKey(_ page: BoardPage, _ style: DrawingStyle, _ width: CGFloat, _ scale: CGFloat) -> Int {
        var h = Hasher()
        h.combine(key(page, style)); h.combine(width); h.combine(scale); h.combine(Handwriting.shared.english); h.combine(Handwriting.shared.chinese)
        return h.finalize()
    }
    func cover(_ page: BoardPage, _ style: DrawingStyle, width: CGFloat, scale: CGFloat) -> CGImage? {
        guard let i = covers.firstIndex(where: { $0.id == page.id }), covers[i].key == Self.coverKey(page, style, width, scale) else { return nil }
        covers.append(covers.remove(at: i))
        return covers.last?.image
    }
    func paint(_ page: BoardPage, _ style: DrawingStyle, width: CGFloat, scale: CGFloat, photo: @escaping (UUID) -> NSImage?) async {
        guard cover(page, style, width: width, scale: scale) == nil, let new = await Portions.picture(page, style, width: width, scale: scale, isBare: true, photo: photo) else { return }
        covers.removeAll { $0.id == page.id }
        covers.append((page.id, Self.coverKey(page, style, width, scale), new))
        while covers.count > 1, covers.count > Self.mostCovers || covers.reduce(0, { $0 + $1.image.bytesPerRow * $1.image.height }) > Self.mostBytes { covers.removeFirst() }
    }
    @ObservationIgnored private var things: [LayerID: (key: Int, image: NSImage)] = [:]
    /// One thing on its own, drawn as large as it fits.
    func layer(_ layer: Layer, _ page: BoardPage, _ style: DrawingStyle, photo: @escaping (UUID) -> NSImage?) -> NSImage? {
        var h = Hasher()
        h.combine(style); h.combine(style.texture == .chalk ? Grain.strength.chalk : 0); h.combine(layer.lines.count); h.combine(Int(layer.box.width * 500)); h.combine(Int(layer.box.height * 500)); h.combine(page.paper)
        // Its colours: a tree that turns red is another picture.
        let items = page.items
        // By where its lines begin inside of it, which does not change while it is only moved.
        for i in layer.lines { h.combine(items[i].color); h.combine(items[i].strong); h.combine(items[i].turn); h.combine(items[i].size.map { Int($0 / layer.box.width) }); let b = items[i].bounds; for a in [b.origin] + { if case .line(let p, _, _, _) = items[i].shape { Array(p.prefix(1)) } else if case .many(let r) = items[i].shape { Array(r.area.prefix(1)) } else { [] } }() { h.combine(Int(((a.x - layer.box.minX) * 300).rounded())); h.combine(Int(((a.y - layer.box.minY) * 300).rounded())) } }
        h.combine(layer.isAsDrawn)
        if let p = page.photos.first(where: { $0.id == layer.id.photo }) { h.combine(p.turn); h.combine(p.isFlipped) }
        if let s = layer.id.ink { for l in page.ink ?? [] where l.onSheet == s { h.combine(l.id); h.combine(l.points.count); if let a = l.points.first { h.combine(Int((a.x - layer.box.minX) * 300)); h.combine(Int((a.y - layer.box.minY) * 300)) } } }
        let key = h.finalize()
        if let old = things[layer.id], old.key == key { return old.image }
        var one = page.only(layer.id)
        one.setHidden(layer.id, false)
        let k = min(0.94 / max(0.01, layer.box.width), Pad.height * 0.92 / max(0.01, layer.box.height), 6)
        one.transform(layer.id, by: CGPoint(x: 0.5 - layer.box.midX, y: Pad.height / 2 - layer.box.midY), scale: k)
        guard let new = Export.picture(one, style, width: 156, scale: 1.5, photo: photo) else { return nil }
        if things.count > 200 { things = [:] }
        things[layer.id] = (key, new)
        return new
    }
    /// What there was last, until the new one is made.
    func old(_ id: UUID) -> NSImage? { known[id]?.image }
    func isFresh(_ page: BoardPage, _ style: DrawingStyle) -> Bool { known[page.id]?.key == Self.key(page, style) }
    @ObservationIgnored private var first: (key: Int, data: Data?)?
    func jpeg(_ page: BoardPage, _ board: Board, _ store: BoardStore) -> Data? {
        var h = Hasher()
        h.combine(page.id); h.combine(Self.key(page, board.style))
        let key = h.finalize()
        if let first, first.key == key { return first.data }
        let data = made(page, board, store)
        first = (key, data)
        return data
    }
    private func made(_ page: BoardPage, _ board: Board, _ store: BoardStore) -> Data? {
        Export.picture(page, board.style, width: 320, scale: 2) { [self] id in photo(id) { store.photo(id, of: board.id) } }?.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: 0.8]) }
    }
}

/// Takes pages out of the app.
enum Export {
    /// The width of a page in the PDF, in points: A4 on its side.
    static let paper: CGFloat = 842
    static func picture(_ page: BoardPage, _ style: DrawingStyle, width: CGFloat, scale: CGFloat, photo: @escaping (UUID) -> NSImage? = { _ in nil }) -> NSImage? {
        let renderer = ImageRenderer(content: StillPage(page: page, style: style, width: width, photo: photo))
        renderer.scale = scale
        return renderer.cgImage.map { NSImage(cgImage: $0, size: NSSize(width: CGFloat($0.width) / scale, height: CGFloat($0.height) / scale)) }
    }
    /// A part of the page as somebody sees it, with what they drew and circled on it, for the AI.
    static func marked(_ page: BoardPage, _ style: DrawingStyle, _ spot: Spot, _ part: CGRect, photo: @escaping (UUID) -> NSImage? = { _ in nil }) -> Data? {
        guard !part.isNull, part.width > 0.01, part.height > 0.01 else { return nil }
        // Near enough that a small thing is seen well.
        let width: CGFloat = 1000, scale = min(2.2, max(1.1, 0.9 / max(0.1, part.width)))
        let renderer = ImageRenderer(content: ZStack(alignment: .topLeading) { StillPage(page: page, style: style, width: width, photo: photo); Rings(rings: spot.rings, ways: spot.ways, width: width) })
        renderer.scale = scale
        let k = width * scale
        guard let image = renderer.cgImage?.cropping(to: CGRect(x: part.minX * k, y: part.minY * k, width: part.width * k, height: part.height * k).integral) else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }
    static func png(_ page: BoardPage, _ board: Board, photo: @escaping (UUID) -> NSImage? = { _ in nil }) -> Data? {
        picture(page, board.style, width: 1200, scale: 2, photo: photo)?.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }
    /// One wide page each, as lines and not as pictures, so that they are sharp at any size.
    static func pdf(_ board: Board, photo: @escaping (UUID) -> NSImage? = { _ in nil }) -> Data? {
        let data = NSMutableData(), pages = board.pages.filter(\.isSeen)
        var box = CGRect(x: 0, y: 0, width: paper, height: paper * Pad.height)
        guard !pages.isEmpty, let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle: board.title] as CFDictionary) else { return nil }
        for page in pages {
            ImageRenderer(content: StillPage(page: page, style: board.style, width: paper, photo: photo)).render { _, draw in
                context.beginPage(mediaBox: &box)
                draw(context)
                context.endPage()
            }
        }
        context.closePDF()
        return data as Data
    }
    static func printer(_ pdf: Data) -> NSPrintOperation? {
        let info = NSPrintInfo()
        info.orientation = .landscape
        return PDFDocument(data: pdf)?.printOperation(for: info, scalingMode: .pageScaleToFit, autoRotate: true)
    }
    static func name(_ title: String) -> String {
        let name = title.components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters).union(.newlines)).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let seen = name.drop { $0 == "." || $0 == " " }
        return seen.isEmpty ? "Board" : String(seen.prefix(80))
    }
}

import AppKit
import PDFKit
import Testing

struct ExportTests {
    /// The pages of a PDF as pictures.
    static func pictures(_ pdf: Data, width: Int) -> [Pixels] {
        guard let doc = PDFDocument(data: pdf) else { return [] }
        return (0..<doc.pageCount).compactMap { i in
            guard let page = doc.page(at: i) else { return nil }
            let box = page.bounds(for: .mediaBox), k = CGFloat(width) / box.width, h = Int((box.height * k).rounded())
            guard let c = CGContext(data: nil, width: width, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            c.setFillColor(CGColor(gray: 1, alpha: 1))
            c.fill(CGRect(x: 0, y: 0, width: width, height: h))
            c.scaleBy(x: k, y: k)
            page.draw(with: .mediaBox, to: c)
            return c.makeImage().map(Pixels.init)
        }
    }
    private func shape(_ c: LessonColor) -> PadItem { StyleSample.item(.box(CGRect(x: 0.3, y: 0.2, width: 0.4, height: 0.3), round: false), c, strong: true) }
    private func board(_ pages: [BoardPage], _ style: DrawingStyle = .finePen) -> Board { var b = Board(); (b.title, b.pages, b.style) = ("My board", pages, style); return b }

    @Test func pdfHasOneWidePageForEachThatHoldsSomething() throws {
        let b = board([BoardPage(), onePage([shape(.red)]), BoardPage(title: "Only a title"), BoardPage(photos: [Photo(box: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.3))]), onePage([shape(.blue)], title: "Last"), BoardPage()])
        let pdf = try #require(Export.pdf(b) { _ in plainPhoto(.green) }), doc = try #require(PDFDocument(data: pdf))
        #expect(doc.pageCount == 3)
        for i in 0..<doc.pageCount { let box = try #require(doc.page(at: i)).bounds(for: .mediaBox); #expect(abs(box.width - 842) < 0.01 && abs(box.height - 526.25) < 0.01 && box.origin == .zero) }
        #expect(doc.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "My board")
        // In their order, none of them blank.
        let seen = Self.pictures(pdf, width: 421).map { $0.at(0.5, 0.35) }
        try #require(seen.count == 3)
        #expect(seen[0].r > seen[0].b + 40 && seen[1].g > seen[1].r + 60 && seen[2].b > seen[2].r + 40, "\(seen)")
    }
    @Test func nothingToTakeOut() {
        #expect(Export.pdf(board([BoardPage(), BoardPage(title: "Only a title")])) == nil)
        #expect(Export.pdf(board([])) == nil)
    }
    @Test func pageWithEverythingWipedOffIsNoPage() throws {
        var wipe = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        wipe.erases = [0]
        let pdf = try #require(Export.pdf(board([onePage([shape(.red)]), onePage([shape(.blue), wipe])])))
        #expect(PDFDocument(data: pdf)?.pageCount == 1, "A blank sheet comes out of the printer")
    }
    @Test(arguments: DrawingStyle.allCases) func pdfLooksLikeThePage(style: DrawingStyle) throws {
        let page = onePage([shape(.green), StyleSample.kinds(.red)[8].item]), pdf = try #require(Export.pdf(board([page], style))), paper = try #require(Self.pictures(pdf, width: 421).first), screen = try Pixels(page, style, width: 421)
        // The printed colour of the paper, of a shape and of its other side; not upside down.
        for (x, y) in [(0.05, 0.58), (0.65, 0.25), (0.65, 0.45), (0.9, 0.12)] {
            func mean(_ p: Pixels) -> Shade { var s = Shade(0, 0, 0); for i in -4...4 { for j in -4...4 { let q = p.at(x + Double(i) / 400, y + Double(j) / 400); s = Shade(s.r + q.r / 81, s.g + q.g / 81, s.b + q.b / 81) } }; return s }
            #expect(mean(paper).distance(mean(screen)) < 22, "\(x) \(y): \(mean(paper)) \(mean(screen))")
        }
    }
    @Test func linesAndWordsAreNoPictures() throws {
        let page = onePage([shape(.red), StyleSample.kinds()[0].item, StyleSample.kinds()[8].item], title: "Sharp"), pdf = try #require(Export.pdf(board([page])))
        let doc = try #require(CGDataProvider(data: pdf as CFData).flatMap(CGPDFDocument.init)), dict = try #require(doc.page(at: 1)?.dictionary)
        var images = 0
        func look(_ d: CGPDFDictionaryRef, _ depth: Int) {
            var resources: CGPDFDictionaryRef?, things: CGPDFDictionaryRef?
            guard depth < 5, CGPDFDictionaryGetDictionary(d, "Resources", &resources), let resources, CGPDFDictionaryGetDictionary(resources, "XObject", &things), let things else { return }
            CGPDFDictionaryApplyBlock(things, { _, object, _ in
                var stream: CGPDFStreamRef?, name: UnsafePointer<CChar>?
                guard CGPDFObjectGetValue(object, .stream, &stream), let stream, let own = CGPDFStreamGetDictionary(stream) else { return true }
                if CGPDFDictionaryGetName(own, "Subtype", &name), let name, String(cString: name) == "Image" { images += 1 }
                look(own, depth + 1)
                return true
            }, nil)
        }
        look(dict, 0)
        #expect(images == 0)
    }
    @Test func pictureOfAPage() throws {
        let png = try #require(Export.png(onePage([shape(.red)]), board([], .vibrant))), image = try #require(NSBitmapImageRep(data: png))
        #expect(png.starts(with: [0x89, 0x50, 0x4e, 0x47]))
        #expect(image.pixelsWide == 2400 && image.pixelsHigh == 1500)
        let p = Pixels(try #require(image.cgImage))
        #expect(p.at(0.5, 0.35).r > p.at(0.5, 0.35).b + 80)
    }
    @Test func fileNames() {
        #expect(Export.name("Cats: a story") == "Cats  a story")
        #expect(Export.name("in/out\\side") == "in out side")
        #expect(Export.name(" line\nbreak\u{7} ") == "line break")
        #expect(Export.name("") == "Board" && Export.name(" // ") == "Board")
        #expect(Export.name("水的循环") == "水的循环")
        #expect(Export.name(String(repeating: "猫", count: 300)).utf8.count < 250, "macOS takes 255 bytes")
        for title in ["../../secret", "a/b", "a:b"] { #expect(!Export.name(title).contains { "/:\\".contains($0) }) }
    }
    @Test func fileNameIsNotHidden() { #expect(!Export.name("...and then it rained").hasPrefix("."), "Finder does not show it") }

    @Test func thumbnailsAreMadeAgainOnlyWhenSomethingChanged() throws {
        let thumbs = Thumbs()
        var page = onePage([shape(.red)])
        let first = try #require(thumbs.image(page, .finePen) { _ in nil })
        #expect(first.size == NSSize(width: 176, height: 110))
        #expect(thumbs.isFresh(page, .finePen) && !thumbs.isFresh(page, .chalk))
        #expect(thumbs.image(page, .finePen) { _ in nil } === first)
        let changes: [(String, (inout BoardPage) -> Void)] = [
            ("a stroke more", { $0.steps[0].sketch.append(shape(.blue)) }), ("a step more", { $0.steps.append(Step(id: 2)) }), ("a title", { $0.title = "New" }),
            ("a photo", { $0.photos.append(Photo(box: CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.2))) }), ("a photo moved", { $0.photos[0].box.origin.y = 0.3 }),
            ("a scene", { $0.tiles = [Tile(id: 1, [1, 1, 1, 1])!] }), ("a larger scene", { $0.tiles = [Tile(id: 1, [1, 1, 2, 1])!] }), ("a scene at night", { $0.tiles![0].paper = .night }),
        ]
        for (name, change) in changes {
            let old = page
            change(&page)
            #expect(Thumbs.key(page, .finePen) != Thumbs.key(old, .finePen), "\(name) is not seen in the strip")
        }
    }
}

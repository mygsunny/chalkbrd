import AppKit
import Foundation
import PDFKit
import Testing

/// Night paper and strong colours: data on a page, used only where a picture asks for it.
@MainActor @Suite struct NightPaperTests {
    private func box(_ color: String, _ at: [Int] = [100, 100, 300, 300], _ text: String = "") -> [String: Any] { ["k": "box", "box": at, "shape": "rect", "text": text, "color": color] }
    private let night: [String: Any] = ["k": "paper", "to": "night"]
    private func change(_ k: String, _ more: [String: Any]) -> [String: Any] { ["k": k, "steps": [1], "items": [Int]()].merging(more) { $1 } }
    private func png(_ b: Sketchbook, _ page: Int = 1) throws -> NSBitmapImageRep { NSBitmapImageRep(cgImage: try #require(Export.picture(b.page(page), b.board.style, width: 600, scale: 1)?.cgImage(forProposedRect: nil, context: nil, hints: nil))) }
    /// The colour of a finished page at a place on it: the middle of a few points around it, since some styles are grainy.
    private func color(_ rep: NSBitmapImageRep, _ x: Double, _ y: Double) throws -> Shade {
        let w = Double(rep.pixelsWide)
        var sum = Shade(0, 0, 0)
        for i in -4...4 { for j in -4...4 {
            let c = try #require(rep.colorAt(x: Int(x * w) + i, y: Int(y * w) + j)?.usingColorSpace(.sRGB))
            sum = Shade(sum.r + c.redComponent * 255 / 81, sum.g + c.greenComponent * 255 / 81, sum.b + c.blueComponent * 255 / 81)
        } }
        return sum
    }
    private func far(_ a: Shade, _ b: Shade) -> Double { abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b) }

    @Test func aPageTakesItsLastPaper() {
        var l = Sketchbook()
        l.answer([["title": "House", "name": "x", "say": "a", "draw": [box("gray")]]])
        #expect(l.page().paper == .light && l.told().hasPrefix("PAGE 1 \"House\":"))
        l.answer([["say": "It is night now.", "draw": [night]]])
        // The paper alone is something to be seen: nothing else is drawn for its sentence.
        #expect(l.items().count == 2 && l.page().paper == .night && l.page().steps.last?.say == "It is night now.")
        // It is no line of the page, and the numbers of the others stay.
        #expect(l.told().hasPrefix("PAGE 1 \"House\" on NIGHT paper:") && l.told().contains("#0 rect box") && !l.told().contains("STEP 2"))
        l.answer([["draw": [change("recolor", ["color": "strong yellow"]), ["k": "erase", "steps": [Int](), "items": [1]], box("blue", [500, 100, 600, 200])]]])
        #expect(l.page().paper == .night && l.page().lines.first?.count == 1)
        l.answer([["say": "Day again.", "draw": [["k": "paper", "to": "light"]]]])
        #expect(l.page().paper == .light)
        // Only what the AI may ask for: the blackboard is a style.
        for odd: [String: Any] in [["k": "paper"], ["k": "paper", "to": "black"], ["k": "paper", "to": "board"], ["k": "paper", "to": 3]] { #expect(PadItem(odd) == nil) }
        // Another page keeps its own.
        l.answer([["page": 2, "title": "Day", "draw": [box("gray")]], ["page": 2, "draw": [night]]])
        #expect(l.board.pages.map(\.paper) == [.light, .night])
    }
    @Test func aPictureOfTheNightIsDarkFromItsFirstMoment() {
        var l = Sketchbook()
        l.answer([["name": "moon", "draw": [night, ["k": "b", "p": [600, 100, 700, 200], "f": "oval", "c": "strong yellow"]]]])
        let all = l.items()
        #expect(all.count == 2 && all[0].paper == .night && Pad.paper(all, shown: { _ in false }) == .night)
        // One that comes later waits for its turn, and no time is lost on it.
        let later = [all[1], all[0]]
        #expect(Pad.paper(later, shown: { $0 < 1 }) == .light && Pad.paper(later) == .night && PageView.times(l.page().steps[0])[0] == 0)
    }
    @Test func aStrongFillIsStrong() throws {
        let strong = try #require(PadItem(box("strong orange"))), pale = try #require(PadItem(box("orange")))
        #expect(strong.color == .orange && strong.strong == true && strong.ink == "strong orange" && strong.described!.hasSuffix("strong orange") && pale.strong == nil && pale.ink == "orange")
        // Only what has an inside: a line, a word and a dot keep to their colour.
        for m: [String: Any] in [["k": "line", "path": [[1, 1], [500, 300]], "color": "strong red"], ["k": "text", "at": [500, 300], "text": "a", "color": "strong red"], ["k": "rows", "p": [0, 0, 500, 500], "n": [2, 2], "f": "dot", "c": "strong red"]] {
            let item = try #require(PadItem.all(m).first)
            #expect(item.color == .red && item.strong == nil)
        }
        #expect(PadItem.all(["k": "rows", "p": [0, 0, 500, 500], "n": [2, 2], "f": "box", "c": "strong yellow"]).first?.strong == true && PadItem(box("strong mauve"))?.color == nil)
        for style in DrawingStyle.pens { for paper in PaperTone.asked {
            var l = Sketchbook(style: style)
            l.answer([["draw": (paper == .night ? [night] : []) + [box("strong orange"), box("orange", [500, 100, 700, 300])]]])
            let picture = try png(l), full = l.items()[l.items().count - 2].shade(style.paper ?? paper, style), a = try color(picture, 0.2, 0.2), b = try color(picture, 0.6, 0.2)
            #expect(far(a, full) < 110 && far(b, full) > far(a, full) + 20, "\(style) \(paper): strong \(far(a, full)), pale \(far(b, full))")
        } }
    }
    @Test func aThingIsRecolouredStrongAndPaleAgain() throws {
        var l = Sketchbook()
        l.answer([["title": "Cat", "draw": [box("orange"), ["k": "line", "path": [[1, 1], [500, 300]], "color": "orange"]]]])
        // The same colour, only full: that is a change for the shape and none for the line.
        l.answer([["say": "Now it is orange.", "draw": [change("recolor", ["color": "strong orange"])]]])
        #expect(l.items().last?.strong == true && l.items().last?.replaces == 0 && l.items().count == 4 && l.told().contains("strong orange, orange"))
        l.answer([["draw": [change("recolor", ["color": "orange"])]]])
        #expect(l.items().last?.strong == nil && l.items().last?.color == .orange)
        #expect(try JSONDecoder().decode(PadItem.self, from: JSONEncoder().encode(PadItem(box("strong ink"))!)).strong == true)
    }
    /// "Make the cat black", then "make it night": it is black all the time, also when it is moved; what is drawn on the bare paper of a night is white.
    @Test func whatIsBlackStaysBlackAtNight() throws {
        var l = Sketchbook()
        l.answer([["title": "Cat", "draw": [box("orange")]]])
        l.answer([["draw": [change("recolor", ["color": "strong ink"])]]])
        #expect(try color(png(l), 0.2, 0.2).r < 120)
        l.answer([["draw": [night, box("strong ink", [600, 100, 700, 200])]]])
        #expect(try color(png(l), 0.2, 0.2).r < 90 && color(png(l), 0.65, 0.15).r > 190)
        l.answer([["draw": [change("move", ["by": [0, 250]])]]])
        #expect(try color(png(l), 0.2, 0.45).r < 90)
    }
    /// A black cat before the night sky: its outline is lighter, or nobody would see it.
    @Test func whatIsBlackIsSeenOnNightPaper() throws {
        var l = Sketchbook()
        l.answer([["title": "Cat", "draw": [box("strong ink", [200, 200, 600, 500])]]])
        l.answer([["draw": [night]]])
        let picture = try png(l), row = (105..<136).compactMap { picture.colorAt(x: $0, y: 210)?.usingColorSpace(.sRGB) }.map { Shade($0.redComponent * 255, $0.greenComponent * 255, $0.blueComponent * 255) }
        let best = row.map { $0.contrast(.night) }.max() ?? 0
        #expect(best > 1.8, "the most it stands out is \(best)")
    }
    @Test func whatIsMovedAndMadeBlackAtOnceStaysBlackAtNight() throws {
        var l = Sketchbook()
        l.answer([["title": "Cat", "draw": [box("orange")]]])
        l.answer([["draw": [change("move", ["by": [0, 200]]), change("recolor", ["color": "strong ink"])]]])
        #expect(try color(png(l), 0.2, 0.4).r < 120)
        l.answer([["draw": [night]]])
        let black = try color(png(l), 0.2, 0.4)
        #expect(black.r < 90, "\(black)")
    }
    /// The AI may give the changed page a new title: no empty dark page beside the one that is meant.
    @Test func aChangeUnderAnotherTitleIsMadeToThePageThatIsThere() {
        for draw in [[night], [night, change("recolor", ["color": "strong yellow"]), box("strong ink", [600, 100, 700, 200])]] {
            var l = Sketchbook()
            l.answer([["title": "New York", "draw": [box("gray")]]])
            l.answer([["title": "New York at Night", "say": "Night.", "draw": draw]])
            #expect(l.board.pages.count == 1 && l.page().paper == .night && l.page().title == "New York at Night")
            l.answer([["draw": [box("gray", [100, 500, 300, 600])]]])
            #expect(l.board.pages.count == 1 && l.page().title == "New York at Night")
        }
        // A picture of its own comes with a number of its own.
        var l = Sketchbook()
        l.answer([["title": "New York", "draw": [box("gray")]]])
        l.answer([["page": 2, "title": "The Moon", "draw": [night, box("strong yellow")]]])
        #expect(l.board.pages.map(\.paper) == [.light, .night])
    }
    /// Words need 4.5 to be read, lines and shapes 3 to be seen.
    @Test func everyColourIsReadableOnDarkPaper() throws {
        for paper in [PaperTone.night, .board] {
            for name in LessonColor.allCases.map(\.rawValue) + ["ink", "gray"] {
                let line = try #require(PadItem(["k": "line", "path": [[1, 1], [500, 300]], "color": name])).shade(paper), pale = try #require(PadItem(box(name))).shade(paper), strong = try #require(PadItem(box("strong " + name)))
                #expect(line.contrast(paper.shade) > 4.5, "\(name) \(paper) \(line.contrast(paper.shade))")
                // Its outline on its own dark inside, and white lines and words on that.
                let inside = paper.shade.mixed(paper == .board ? 0.5 : 0.36, of: pale)
                #expect(pale.contrast(inside) > (paper == .board ? 1.8 : 2.5) && strong.shade(paper).contrast(paper.shade) > 4.5, "\(name) \(paper) \(pale.contrast(inside))")
                for on in [PaperTone.light, paper] { #expect(max(strong.shade(on).contrast(.ink), strong.shade(on).contrast(.chalk)) > 3, "\(name) \(on)") }
            }
            // Eight colours that can still be told apart.
            let shades = LessonColor.allCases.map { c in PadItem(shape: .box(.zero, round: false), text: "", color: c, isQuiet: false).shade(paper) }
            for (i, a) in shades.enumerated() { for b in shades[(i + 1)...] { #expect(far(a, b) > 30, "\(paper) \(a) \(b)") } }
        }
        #expect(Shade(160, 168, 186).contrast(.night) > 4.5)
    }
    @Test func storedPicturesStayCreamAndPale() throws {
        for name in ["cat", "floor-plan", "skyline"] {
            let page = BoardPage(steps: try Sketchbook.saved(name))
            #expect(page.items.allSatisfy { $0.strong == nil && $0.paper == nil } && page.paper == .light)
            // Nothing new is written into them either.
            #expect(!String(decoding: try JSONEncoder().encode(page), as: UTF8.self).contains("\"strong\""))
        }
    }
    /// The same picture as on the board, in every style, and one page of the document for each.
    @Test func aNightPageGoesOutAsItIs() throws {
        for style in DrawingStyle.pens {
            var l = Sketchbook(style: style)
            l.answer([["title": "Night", "say": "Night.", "draw": [night, box("strong yellow", [700, 80, 800, 180]), box("gray", [100, 300, 300, 600], "Tower")]], ["page": 2, "title": "Day", "draw": [box("gray")]]])
            // A wash dries unevenly, also on dark paper, and on the board chalk was wiped off.
            let room = style.paper == .board ? 150.0 : style.texture == .wash ? 110 : 60
            let dark = try color(png(l), 0.603, 0.45), light = try color(png(l, 2), 0.603, 0.45), pages: [Shade] = style.paper.map { [$0.shade, $0.shade] } ?? [.night, .cream]
            #expect(far(dark, pages[0]) < room && far(light, pages[1]) < room, "\(style) \(dark) \(light)")
            let pdf = try #require(Export.pdf(l.board).flatMap(PDFDocument.init(data:)))
            #expect(pdf.pageCount == 2)
            for i in 0...1 {
                let page = try #require(pdf.page(at: i)), size = page.bounds(for: .mediaBox).size
                #expect(size.width == Export.paper && abs(size.height - Export.paper * Pad.height) < 1)
                let shot = try #require(page.thumbnail(of: size, for: .mediaBox).tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
                // Of a board that was wiped, against the same place of the page itself.
                #expect(try far(color(shot, 0.603, 0.45), style.paper == .board ? [dark, light][i] : pages[i]) < room, "\(style) page \(i + 1)")
            }
        }
    }
}

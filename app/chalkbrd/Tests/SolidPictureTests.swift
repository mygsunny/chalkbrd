import AppKit
import SwiftUI
import Testing

/// The pictures of the live test of 26 December, as they were stored: names that were cut off, bodies that were see-through, and details drawn before there was a body.
@MainActor @Suite struct SolidPictureTests {
    /// Name, and steps of the first answer.
    private static let pictures = [("window-cat", 7), ("new-york", 7), ("san-francisco", 7), ("two-room-flat", 7), ("central-park", 7)]
    private static func stored(_ name: String, _ most: Int = .max, solid: Bool) throws -> [Step] {
        var steps = try Sketchbook.saved(name, most)
        guard solid else { return steps }
        for i in steps.indices {
            // A copy takes after what it is a copy of.
            let before = steps.prefix(i).flatMap(\.sketch)
            var now = Pad.solid(steps[i].sketch, named: steps[i].name)
            for k in now.indices { if let of = now[k].replaces { now[k].solid = (before + now)[of].solid } }
            steps[i].sketch = now
        }
        return steps
    }
    private func text(_ t: String, _ x: Int, _ y: Int, _ c: String = "ink", left: Bool = true) -> [String: Any] { ["k": "text", "at": [x, y], "align": left ? "left" : "center", "size": "normal", "text": t, "color": c] }
    private let body: [String: Any] = ["k": "l", "p": [300, 300, 700, 300, 700, 600, 300, 600], "f": "c", "c": "orange"], line: [String: Any] = ["k": "line", "path": [[50, 50], [900, 50]], "tip": false, "closed": false, "smooth": false, "color": "gray"]

    // MARK: Names

    /// 2D-54b: "Reservoir" was written into the lake and moved out of it, onto a pond, because of three small waves.
    @Test func aNameStaysInTheLakeItWasWrittenInto() throws {
        let lake: [CGPoint] = [[0.53, 0.3], [0.62, 0.25], [0.71, 0.3], [0.72, 0.4], [0.62, 0.46], [0.53, 0.4]].map { CGPoint(x: $0[0], y: $0[1]) }
        func line(_ p: [CGPoint], closed: Bool) -> PadItem { PadItem(shape: .line(p, tip: false, closed: closed, smooth: true), text: "", color: .blue, isQuiet: false) }
        let starts: [CGPoint] = [CGPoint(x: 0.56, y: 0.33), CGPoint(x: 0.61, y: 0.35), CGPoint(x: 0.65, y: 0.36)]
        let waves = starts.map { s in line([s, CGPoint(x: s.x + 0.03, y: s.y - 0.003), CGPoint(x: s.x + 0.06, y: s.y)], closed: false) }
        let name = PadItem(shape: .text(at: CGPoint(x: 0.615, y: 0.348), centred: true, big: false), text: "Reservoir", color: nil, isQuiet: false)
        let items = [line(lake, closed: true)] + waves + [name], w = Pad.wide
        let f = try #require(Pad.frames(items, width: w).last ?? nil)
        #expect(f.midX / w > 0.6 && f.midX / w < 0.64 && f.minX / w > 0.5 && f.maxX / w < 0.74, "\(f.midX / w)")
        #expect(f.midY / w > 0.27 && f.midY / w < 0.44)
    }

    /// A plan with a row for each task, as the AI really wrote it.
    @Test func thePaintingPlanKeepsAllItsNames() throws {
        var l = Sketchbook()
        l.read(try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/painting-plan.answer.txt"), encoding: .utf8))
        let names = Set(l.board.pages.flatMap(\.items).map(\.text))
        #expect(names.isSuperset(of: ["Task", "6pm", "Cover floors", "Prep walls", "First coat", "Drying", "Second coat", "Cleanup", "4 hours", "6 hours working", "4 hours drying", "Check paint label for recoat time"]), "\(names)")
    }
    @Test func aTableKeepsAllItsRowsAndRemarksGo() {
        var l = Sketchbook()
        // Grey and loose words go first, however early they come; rows stay beyond the number of names.
        let rows = Pad.names - 3
        l.answer([["name": "plan", "draw": [line, text("a remark", 500, 610, "gray")]], ["name": "rows", "draw": (0..<12).map { text("row \($0)", 40, 80 + $0 * 42) }], ["name": "more", "draw": (12..<rows).map { text("row \($0)", 540, 80 + ($0 - 12) * 42) }],
                  ["name": "loose", "draw": [text("one", 210, 333), text("two", 320, 411), text("three", 430, 487)]]])
        #expect(l.items().map(\.text).filter { !$0.isEmpty } == ["a remark"] + (0..<rows).map { "row \($0)" } + ["one", "two"])
        l.answer([["name": "late", "draw": [text("row a", 40, 595), text("row b", 540, 550), text("four", 640, 233)]]])
        #expect(l.page().steps.last?.sketch.map(\.text) == ["row a", "row b"])
    }

    // MARK: What hides and what does not

    @Test func bodiesHideWhatIsBehindAndSheerThingsDoNot() {
        var l = Sketchbook()
        l.answer([["name": "cat", "draw": [body, ["k": "l", "p": [310, 200, 500, 240], "f": "o", "c": "ink"], ["k": "rows", "p": [Int](), "n": [3, 3], "f": "box", "c": "blue"]]], ["name": "Glass of water", "draw": [["k": "b", "p": [100, 100, 200, 300], "f": "rect", "c": "blue"]]]])
        #expect(l.page().steps[0].sketch.map(\.solid) == [true, nil, true] && l.page().steps[1].sketch[0].solid == nil)
        // What is moved later hides too; a zone laid over it does not, nor does a glass that is moved.
        l.answer([["name": "cat", "draw": [["k": "move", "steps": [1, 2], "items": [Int](), "by": [40, 0]]]], ["name": "Cold air", "draw": [["k": "b", "p": [100, 100, 600, 500], "f": "rect", "c": "blue"]]]])
        let moved = l.page().steps[2].sketch.filter { $0.replaces != nil && $0.isArea }
        #expect(moved.map(\.solid) == [true, true, nil] && l.page().steps[3].sketch[0].solid == nil)
    }
    /// A red line behind a pale body: gone with a solid one in every style and on both papers, and the body has the colour it has over bare paper.
    @Test func nothingShinesThroughABody() throws {
        for style in DrawingStyle.allCases { for paper in PaperTone.asked {
            func colour(solid: Bool, behind: Bool) throws -> [Double] {
                var back = PadItem(shape: .box(CGRect(x: 0.2, y: 0.15, width: 0.6, height: 0.4), round: false), text: "", color: .red, isQuiet: false), front = PadItem(shape: .box(CGRect(x: 0.3, y: 0.2, width: 0.4, height: 0.3), round: false), text: "", color: .green, isQuiet: false)
                (back.strong, front.solid) = (true, solid ? true : nil)
                let page = BoardPage(steps: [Step(id: 1, sketch: [PadItem(paper: paper)] + (behind ? [back] : []) + [front])])
                let image = try #require(Export.picture(page, style, width: 300, scale: 1)?.cgImage(forProposedRect: nil, context: nil, hints: nil)), rep = NSBitmapImageRep(cgImage: image)
                // The mean of the middle: squares and grain are in it too.
                var sum = [0.0, 0, 0]
                for x in 0..<34 { for y in 0..<34 { let c = try #require(rep.colorAt(x: 133 + x, y: 90 + y)?.usingColorSpace(.sRGB)); sum[0] += c.redComponent; sum[1] += c.greenComponent; sum[2] += c.blueComponent } }
                return sum.map { $0 / 1156 }
            }
            func far(_ a: [Double], _ b: [Double]) -> Double { zip(a, b).map { abs($0 - $1) }.max()! }
            let bare = try colour(solid: true, behind: false), hides = try colour(solid: true, behind: true)
            #expect(far(bare, hides) < (style.isArt ? 0.025 : 0.012), "\(style) \(paper) \(bare) \(hides)")
            // On cream paper a pale colour alone would let it through.
            if paper == .light, style.paper == nil { #expect(try far(colour(solid: false, behind: false), colour(solid: false, behind: true)) > 0.012, "\(style)") }
        } }
    }

    // MARK: The order in which it is drawn

    /// The hand of the sheet with a clock of its own: when each line begins and ends, with its first step going with the voice.
    private func drawing(_ steps: [Step]) -> [(begin: Double, end: Double)] {
        let lines = PenSchedule.lines(steps), items = lines.map(\.item)
        var hand = FakeHand(), out = items.map { _ in (begin: 0.0, end: 0.0) }
        hand.run(FakeHand.sheet(items, pauses: lines.map(\.pause), marks: lines.map(\.mark), said: [steps[0].id], speaks: true, scale: 1.7)) { $0.isNow = { _ in true } }
        for d in hand.drawn { out[d.line] = (d.begin, d.end) }
        return out
    }
    @Test func theStoredPicturesTakeHardlyLonger() throws {
        for (name, steps) in Self.pictures {
            let before = drawing(try Self.stored(name, steps, solid: false)).map(\.end).max()!, after = drawing(try Self.stored(name, steps, solid: true)).map(\.end).max()!
            #expect(after < before * 1.25, "\(name) \(before) \(after)")
        }
    }
    @Test func noDetailComesBeforeItsBody() throws {
        // Ears, eyes, pupils, nose and whiskers after the head; the head after the body it stands on.
        let cat = drawing(try Self.stored("window-cat", 7, solid: true))
        for (part, of) in [(24, 22), (25, 22), (29, 22), (30, 22), (31, 29), (32, 30), (33, 22), (36, 22), (37, 22), (38, 20), (22, 20)] { #expect(cat[part].begin >= cat[of].end - 1e-6, "cat \(part) \(of)") }
        // Crown on tower, spire on crown, the blue top of the Chrysler Building, the antenna of One Vanderbilt.
        let york = drawing(try Self.stored("new-york", 7, solid: true))
        for (part, of) in [(14, 11), (15, 14), (19, 17), (20, 19), (10, 8), (29, 27)] { #expect(york[part].begin >= york[of].end - 1e-6, "york \(part) \(of)") }
        // Without it they did not wait: that is what was seen.
        let old = drawing(try Self.stored("window-cat", 7, solid: false))
        #expect(old[24].begin < old[22].end)
    }
    @Test func whatABodyCoversIsDrawnBeforeIt() {
        // A blue line behind the body, which the orange stick could be done with first; and a long line that is mostly beside it.
        var l = Sketchbook()
        l.answer([["name": "a", "draw": [["k": "l", "p": [50, 100, 900, 100], "f": "o", "c": "blue"], ["k": "l", "p": [320, 400, 680, 400], "f": "o", "c": "blue"], ["k": "l", "p": [50, 450, 950, 450], "f": "o", "c": "blue"], body, ["k": "l", "p": [500, 300, 500, 200], "f": "o", "c": "ink"]]]])
        let items = l.items()
        #expect(Pad.grounds(items) == [3: [1], 4: [3]])
        // Without bodies that hide nothing waits but repeats.
        #expect(Pad.grounds(items.map { var i = $0; i.solid = nil; return i }).isEmpty)
    }

    @Test func onlyWhatIsSheerItselfIsSeenThrough() {
        for name in ["Glass of water", "Cold air", "Shadow under the cat", "Water surface", "Light and shadow", "Lake water and reeds", "Fish in a jar", "Red zone", "一杯水", "玻璃杯", "猫的影子", "冷空气"] { #expect(Pad.isSheer(name), "\(name)") }
        for name in ["", "Water tower", "Hot air balloon", "Light blue car", "Traffic light", "Lighthouse", "Rain coat", "Boat on the water", "水果", "雨伞", "光头男人", "电影院", "Orange fur"] { #expect(!Pad.isSheer(name), "\(name)") }
    }
    /// Pictures strewn at random, with changes in between and begun anywhere, as when a step is jumped over: every line is drawn, none before what it waits for,
    /// and some stick draws at every moment.
    @Test func theChalkNeverGetsStuck() {
        var random = Lucky(), late = 0
        func strewn(_ r: CGRect, _ i: Int) -> [PadItem] { PadItem.all(["k": "scatter", "p": [r.minX, r.minY, r.maxX, r.maxY].map { Int($0 * Pad.scale) }, "n": 6, "size": 12, "f": "dash", "c": LessonColor.allCases[i % LessonColor.allCases.count].rawValue]) }
        for round in 0..<150 {
            var items: [PadItem] = []
            for i in 0..<Int.random(in: 5...45, using: &random) {
                func n(_ a: Double, _ b: Double) -> Double { .random(in: a...b, using: &random) }
                if i > 3, n(0, 1) < 0.12 {
                    // Taken away, or moved.
                    let of = Int.random(in: 0..<i, using: &random)
                    guard items.count > of, !items[of].isEraser, Pad.replaced(items)[of] == nil else { continue }
                    var wipe = PadItem(paper: .light); (wipe.paper, wipe.erases) = (nil, [of])
                    items.append(wipe)
                    // Often what lies on its new place was written first.
                    if n(0, 1) < 0.6 {
                        let by = CGPoint(x: n(-0.2, 0.2), y: n(-0.1, 0.1)), there = items[of].bounds.offsetBy(dx: by.x, dy: by.y)
                        if items[of].isBody, n(0, 1) < 0.7 { items.insert(contentsOf: strewn(there.insetBy(dx: there.width * 0.2, dy: there.height * 0.2), i), at: items.count - 1) }
                        items.append(items[of].copy(of: of, by: by))
                    }
                    continue
                }
                if n(0, 1) < 0.1 { items += strewn(CGRect(x: n(0, 0.7), y: n(0, 0.5), width: 0.2, height: 0.1), i); continue }
                let r = CGRect(x: n(0, 0.7), y: n(0, 0.5), width: n(0.01, 0.6), height: n(0.01, 0.4)), kind = Int.random(in: 0..<4, using: &random)
                var item = PadItem(shape: kind == 0 ? .line([r.origin, CGPoint(x: r.maxX, y: r.maxY)], tip: false, closed: false, smooth: false) : kind == 1 ? .text(at: r.origin, centred: false, big: false) : .box(r, round: kind == 2), text: kind == 1 ? "n\(i)" : "", color: LessonColor.allCases.randomElement(using: &random), isQuiet: false)
                item.solid = item.isArea && n(0, 1) < 0.8 ? true : nil
                items.append(item)
            }
            late += items.indices.count { i in Pad.body(of: i, in: items).map { $0 > i } == true }
            let grounds = Pad.grounds(items), from = Int.random(in: 0..<items.count, using: &random), sheet = FakeHand.sheet(items, from: from)
            #expect(grounds.allSatisfy { i, on in on.allSatisfy { $0 < i } })
            #expect(sheet.grounds.allSatisfy { grounds[$0.key] == $0.value })
            var hand = FakeHand()
            hand.hand.drawn = from
            // Begun again in the middle, as when a stroke comes in.
            hand.run(sheet, steps: Int.random(in: 0...20, using: &random))
            hand.hand.takes(items.count, passed: 0)
            hand.run(FakeHand.sheet(items, from: hand.hand.drawn))
            #expect(Set(hand.drawn.map(\.line)).union(hand.changed) == Set(from..<items.count) && hand.hand.busy.isEmpty && hand.out.isEmpty, "\(round)")
            let ends = Dictionary(uniqueKeysWithValues: hand.drawn.map { ($0.line, $0.end) })
            for d in hand.drawn { #expect((grounds[d.line] ?? []).allSatisfy { $0 < from || (ends[$0] ?? 0) <= d.begin + 1e-6 }, "\(round) \(d.line)") }
        }
        // Repeats that lie on something that is only moved there later were among them.
        #expect(late > 5, "\(late)")
    }
    /// Always the same row of numbers.
    private struct Lucky: RandomNumberGenerator { var state: UInt64 = 26; mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return (state ^ (state >> 29)) &* 0xBF58476D1CE4E5B9 } }
    @Test func whatEachLineWaitsForIsFoundAtOnce() throws {
        // It is worked out with every step that comes in, while the chalk moves.
        for (name, _) in Self.pictures {
            let items = try Self.stored(name, solid: true).flatMap(\.sketch), time = ContinuousClock().measure { _ = Pad.grounds(items) }
            // Under 20 ms on the Mac it was written on, not optimised.
            #expect(time < .milliseconds(300), "\(name) \(items.count) \(time)")
        }
    }
}

import AppKit
import Foundation
@testable import ProviderKit
import Testing

/// Drawing and pointing by hand.
@Suite struct HandLineTests {
    private func circle(_ x: Double, _ y: Double, _ r: Double) -> [CGPoint] { (0...66).map { let a = Double($0) / 64 * 2 * .pi; return CGPoint(x: x + r * cos(a), y: y + r * sin(a)) } }
    @Test func theEraserLeavesWhatItDidNotTouch() throws {
        let l = HandLine(ink: .red, points: [CGPoint(x: 0.1, y: 0.3), CGPoint(x: 0.9, y: 0.3)]), half = CGSize(width: 0.03, height: 0.012)
        #expect(l.rubbed(from: CGPoint(x: 0.5, y: 0.5), to: CGPoint(x: 0.6, y: 0.5), half: half) == nil)
        let left = try #require(l.rubbed(from: CGPoint(x: 0.5, y: 0.2), to: CGPoint(x: 0.5, y: 0.4), half: half))
        #expect(left.count == 2 && left.allSatisfy { $0.ink == .red })
        #expect(abs(left[0].box.maxX - 0.47) < 0.01 && abs(left[1].box.minX - 0.53) < 0.01)
        #expect(try #require(l.rubbed(from: CGPoint(x: 0.05, y: 0.3), to: CGPoint(x: 0.95, y: 0.3), half: half)).isEmpty)
    }
    @Test func aRingIsFoundInTheWayOfThePointer() throws {
        let way = circle(300, 300, 90)
        var found: [CGPoint]?
        for n in 9...way.count where found == nil { found = HandShape.ring(Array(way.prefix(n))) }
        #expect(HandShape.shape(try #require(found)).long > 150)
        #expect(HandShape.ring((0..<90).map { CGPoint(x: Double($0) * 6, y: 100) }) == nil)
    }
    @Test func onlyWhatLiesInTheRingIsMeant() {
        func thing(_ id: Int, _ name: String, _ r: CGRect) -> Step { Step(id: id, name: name, sketch: [PadItem(shape: .box(r, round: false), text: "", color: .green, isQuiet: false)]) }
        let page = BoardPage(steps: [thing(1, "meadow", CGRect(x: 0, y: 0.3, width: 1, height: 0.32)), thing(2, "cat", CGRect(x: 0.2, y: 0.35, width: 0.1, height: 0.1)), thing(3, "tree", CGRect(x: 0.6, y: 0.2, width: 0.1, height: 0.2))])
        #expect(page.ringed(circle(0.25, 0.4, 0.09)).whole == [.step(2)])
        // An empty place in the meadow: a part of it.
        let empty = page.ringed(circle(0.45, 0.5, 0.05))
        #expect(empty.whole.isEmpty && empty.part == .step(1))
    }
    /// A banana is bent: most of the box around it is empty. A circle that is not exact, or not closed, means all of it.
    @Test func aRoughCircleMeansTheWholeBanana() throws {
        let bow = (0...10).map { let a = Double($0) / 10 * .pi; return CGPoint(x: 0.5 - 0.12 * cos(a), y: 0.3 + 0.12 * sin(a)) }, back = (0...10).reversed().map { let a = Double($0) / 10 * .pi; return CGPoint(x: 0.5 - 0.085 * cos(a), y: 0.3 + 0.075 * sin(a)) }
        func thing(_ id: Int, _ name: String, _ s: PadItem.Shape) -> Step { Step(id: id, name: name, sketch: [PadItem(shape: s, text: "", color: .yellow, isQuiet: false)]) }
        let page = BoardPage(steps: [thing(1, "table", .box(CGRect(x: 0, y: 0.35, width: 1, height: 0.27), round: false)), thing(2, "banana", .line(bow + back, tip: false, closed: true, smooth: true)), thing(3, "cup", .box(CGRect(x: 0.66, y: 0.3, width: 0.08, height: 0.1), round: false))])
        // All of it, a circle that cuts off an end, and one that is too small all round.
        for ring in [circle(0.5, 0.36, 0.15), circle(0.47, 0.37, 0.12), circle(0.5, 0.36, 0.105)] { #expect(page.ringed(ring).whole == [.step(2)]) }
        // Only its end: that is a part of it. The cup beside the ring is never meant.
        #expect(page.ringed(circle(0.4, 0.33, 0.035)).whole.isEmpty)
        // Rubbed close beside it, not on it.
        #expect(page.rubbed([[CGPoint(x: 0.42, y: 0.445), CGPoint(x: 0.58, y: 0.445)]]) == [.step(2)])
    }
    @Test func mostOfTheWayRoundIsARing() throws {
        let all = circle(300, 300, 90), way = [CGPoint(x: 700, y: 80), CGPoint(x: 600, y: 160), CGPoint(x: 480, y: 240)] + all.prefix(all.count * 3 / 4)
        let ring = try #require(HandShape.openRing(HandShape.dense(way, step: 5)))
        #expect(HandShape.holds(ring, CGPoint(x: 300, y: 300)) && HandShape.shape(ring).long < 260)
        for part in [Array(all.prefix(all.count / 2)), (0..<60).map { CGPoint(x: 100 + Double($0) * 5, y: 100) }, (0..<120).map { CGPoint(x: 200 + 60 * sin(Double($0) / 5), y: 100 + Double($0) / 2) }] { #expect(HandShape.openRing(part) == nil) }
        // However one rubs: wide or narrow, fast down or slowly, slanted.
        for wide in [30.0, 60, 120] { for down in [0.3, 0.8, 2, 4] { for slant in [0, 0.5] {
            let rub = (0..<160).map { let k = Double($0), x = wide * sin(k / 6); return CGPoint(x: 300 + x, y: 100 + k * down + x * slant) }
            #expect(HandShape.openRing(rub) == nil, "\(wide) \(down) \(slant)")
        } } }
        // A hand is not even: three quarters of a crooked, flat circle are one.
        for turn in [0.0, 1, 2.5, 4] { #expect(HandShape.openRing((0..<50).map { let a = turn + Double($0) / 50 * 1.5 * .pi, r = 1 + 0.08 * sin(a * 5); return CGPoint(x: 300 + 110 * r * cos(a), y: 300 + 75 * r * sin(a)) }) != nil, "\(turn)") }
    }
    /// Taken away is away: whatever is drawn, written or glued just then, and also when more of it comes.
    @Test func whatIsDeletedStaysDeleted() async {
        let d = Desk3()
        await d.draws("A frog", Desk3.step("frog")); await d.draws("A cup", Desk3.step("cup"))
        func seen() -> [String] { d.center.page.layers.map(\.name).sorted() }
        // While the next answer is being written, in the middle of its step.
        d.center.ask("Add a hat")
        await d.asked(3)
        // Its first stroke is there, the second one still comes.
        let stroke = #"{"k":"b","p":[600,100,700,200],"f":"rect","c":"red"}"#, begun = #"{"page":0,"title":"","name":"hat","say":"","draw":["# + stroke
        d.ai.write(Desk3.head + begun + ",")
        await until3("the hat is begun") { seen().contains("hat") }
        guard let frog = d.center.page.layers.first(where: { $0.name == "frog" }) else { Issue.record("no frog"); return }
        d.center.removeLayer(frog.id)
        #expect(seen() == ["cup", "hat"])
        d.ai.write(stroke.replacingOccurrences(of: "600", with: "620") + "]}" + Desk3.tail)
        d.ai.finish()
        await until3("written") { d.ai.open == 0 && d.center.page.steps.last?.name == "hat" }
        try? await Task.sleep(for: .milliseconds(60))
        let page = d.center.page
        #expect(page.layers.map(\.name).sorted() == ["cup", "hat"] && page.glued().layers.allSatisfy { $0.name != "frog" })
        let own = page.steps.firstIndex { $0.name == "frog" }.map { i in Set(page.steps[..<i].flatMap(\.sketch).count..<page.steps[...i].flatMap(\.sketch).count) } ?? []
        #expect(!own.isEmpty && page.pieces.allSatisfy { if case .line(let n) = $0 { !own.contains(n) } else { true } })
        // More of it, from an answer that knew it still, does not bring it back.
        var more = page
        var ear = page.steps.first { $0.name == "frog" }!; ear.id = 900; ear.on = frog.id.step; more.steps.append(ear)
        #expect(more.layers.allSatisfy { $0.name != "frog" })
        // Saved and opened again, and taken back.
        let read = try! JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page))
        #expect(read == page && read.layers.count == 2)
        d.center.undo()
        #expect(seen().contains("frog"))
    }
    /// Everything inside the border takes hold of a thing, also where one sees through it.
    @Test func aThingIsHeldAnywhereInsideItsBorder() {
        func step(_ id: Int, _ name: String, _ s: PadItem.Shape) -> Step { Step(id: id, name: name, sketch: [PadItem(shape: s, text: "", color: .blue, isQuiet: false)]) }
        // An outline only, open in the middle, with a small ball inside, before a meadow.
        let ring = (0..<24).map { let a = Double($0) / 24 * 2 * .pi; return CGPoint(x: 0.4 + 0.15 * cos(a), y: 0.25 + 0.15 * sin(a)) }
        let page = BoardPage(steps: [step(1, "meadow", .box(CGRect(x: 0, y: 0.2, width: 1, height: 0.4), round: false)), step(2, "ring", .line(ring + [ring[0]], tip: false, closed: false, smooth: false)), step(3, "ball", .box(CGRect(x: 0.42, y: 0.27, width: 0.04, height: 0.04), round: true))])
        let hole = CGPoint(x: 0.36, y: 0.22), corner = CGPoint(x: 0.262, y: 0.112), ball = CGPoint(x: 0.44, y: 0.29), grass = CGPoint(x: 0.8, y: 0.4)
        #expect(page.layer(at: hole) == .step(1) && page.thing(at: hole) == .step(2) && page.thing(at: corner) == .step(2))
        #expect(page.thing(at: ball) == .step(3) && page.thing(at: grass) == .step(1) && page.thing(at: CGPoint(x: 0.7, y: 0.1)) == nil)
        // The border lies a little outside.
        #expect(page.thing(at: CGPoint(x: 0.245, y: 0.15)) == nil && page.thing(at: CGPoint(x: 0.245, y: 0.15), margin: 0.01) == .step(2))
        // What is picked is dragged from anywhere in it, also from under something else; a picked meadow keeps nothing from being taken.
        #expect(page.handle(at: ball, picked: .step(2)) == .step(2) && page.handle(at: ball, picked: nil) == .step(3) && page.handle(at: ball, picked: .step(1)) == .step(3))
        #expect(page.handle(at: grass, picked: .step(2)) == .step(1))
    }
    /// The name grows with its thing, between a least size and the one in the settings, and stays on the page.
    @Test func theNameGrowsWithItsThing() {
        func size(_ w: Double, _ h: Double, _ name: String = "Apple", most: Double = 56) -> Double { ThingName.size(name, on: CGSize(width: w, height: h), from: 25, to: most) }
        #expect(size(60, 50) == 25 && size(1000, 600) == 56 && size(1000, 600, most: 90) == 90 && size(1000, 600, most: 25) == 25)
        #expect(size(250, 250) > 30 && size(250, 250) < size(330, 330))
        #expect(ThingName.size("Apple", on: CGSize(width: 60, height: 50), from: 14, to: 44) == 14)
        // A long name over something narrow does not run far beyond it.
        #expect(size(90, 600, "A very long name") == 25)
        for (top, high) in [(5.0, 640.0), (5, 300), (300, 200), (560, 80)] { for s in [25.0, 56, 120] {
            let y = top + ThingName.place(s, top: top, height: high, room: 650)
            #expect(y > s * 0.5 && y < 650 - s * 0.5, "\(top) \(high) \(s)")
            // No room above: at its bottom, never in its head.
            if top < s { #expect(y > top + high * 0.75 || high < s * 3, "\(top) \(high) \(s)") }
        } }
    }
    @Test func aTreeGrowsUpFromTheGround() throws {
        var page = BoardPage(steps: [Step(id: 1, name: "tree", sketch: [PadItem(shape: .box(CGRect(x: 0.4, y: 0.4, width: 0.05, height: 0.1), round: false), text: "", color: .green, isQuiet: false)])])
        page.grow(.step(1), 3)
        let b = try #require(page.layers.first).box
        #expect(abs(b.width - 0.15) < 0.001 && abs(b.maxY - 0.5) < 0.001 && abs(b.midX - 0.425) < 0.001)
        // No larger than there is room for.
        page.grow(.step(1), 8)
        #expect(try #require(page.layers.first).box.minY >= 0)
    }
    @Test func whatNeedsNoAI() {
        for w in ["remove this", "Please erase it.", "take away that one", "delete these", "把这个擦掉"] { #expect(HandShape.meansAway(w), "\(w)") }
        for w in ["remove this hat from the cat", "make it bigger", "erase the board and draw a cat"] { #expect(!HandShape.meansAway(w), "\(w)") }
    }
    @Test func coloursNeverColourTheThing() {
        let spot = Spot(lines: [HandLine(ink: .blue, points: [CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.2, y: 0.3)]), HandLine(ink: .yellow, points: [CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.2, y: 0.25)]), HandLine(ink: .rainbow, points: [CGPoint(x: 0.7, y: 0.4), CGPoint(x: 0.71, y: 0.4)])])
        let told = HandPrompt.told(spot, on: BoardPage(), number: 1, seen: nil)
        #expect(told.contains("NEVER the colour of a thing") && told.contains("with the blue chalk") && told.contains("with the yellow chalk"))
        // The rainbow is generated also when all else is polished.
        #expect(told.contains(HandPrompt.reference) && told.contains("For this place: " + HandPrompt.generate))
    }
    @Test func oldBoardsOpenAndInkIsKept() throws {
        let old = try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(BoardPage()))
        #expect(old.ink == nil && old.isEmpty)
        var page = BoardPage()
        page.ink = [HandLine(ink: .rainbow, points: [.zero, CGPoint(x: 0.1, y: 0.1)])]
        #expect(!page.isEmpty && page.isSeen)
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page)) == page)
    }
}

@Suite struct TrayTests {
    private let area = NSRect(x: 0, y: 0, width: 1512, height: 920)
    @Test func theTrayStaysOnTheScreenInItsOrder() {
        for place in TrayPlace.allCases { for isUpright in [true, false] { for fan in [0.0, 50, 180] {
            var look = Tray.Look(place: place, isUpright: isUpright, fan: fan)
            look.size = 1.9
            let slots = Tray.slots(look, in: area), told = "\(place) \(isUpright) \(fan)"
            #expect(slots.count == 11 && area.insetBy(dx: -1, dy: -1).contains(Tray.box(slots)), "\(told)")
            // From the top down or from the left to the right; the rainbow lies after the eraser.
            let along = slots.map { isUpright ? -$0.middle.y : $0.middle.x }
            #expect(along == along.sorted(), "\(told)")
            #expect(Array(Tray.tools.suffix(2)) == [.eraser, .chalk(.rainbow)])
            // None lies on another.
            for (a, b) in zip(slots, slots.dropFirst()) { #expect(hypot(a.end.x - b.end.x, a.end.y - b.end.y) > (a.thick + b.thick) / 2 * 0.95, "\(told)") }
        } } }
        let right = Tray.box(Tray.slots(Tray.Look(), in: area))
        #expect(right.maxX > area.maxX - 40 && abs(right.midY - area.midY) < 1)
        // Dragged past the edge, it stays whole.
        #expect(area.contains(Tray.box(Tray.slots(Tray.Look(moved: CGPoint(x: 900, y: -2000)), in: area)).insetBy(dx: 0.5, dy: 0.5)))
    }
    /// In an art only the thing itself is drawn: its backgrounds, names and details would cover what others draw at the same moment.
    @Test func inAnArtOnlyWhatWasDrawnIsMade() {
        let drawn = Spot(lines: [HandLine(ink: .blue, points: [CGPoint(x: 0.2, y: 0.2), CGPoint(x: 0.3, y: 0.4)])])
        #expect(HandPrompt.told(drawn, on: BoardPage(), number: 1, seen: nil, isArt: true).contains(HandPrompt.alone))
        #expect(!HandPrompt.told(drawn, on: BoardPage(), number: 1, seen: nil).contains(HandPrompt.alone))
        #expect(!HandPrompt.told(Spot(rings: [[CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.3, y: 0.1), CGPoint(x: 0.2, y: 0.3)]]), on: BoardPage(), number: 1, seen: nil, isArt: true).contains(HandPrompt.alone))
    }
    /// Every art shows the guide with figures it drew itself, with faces.
    @Test func everyArtHasItsOwnFiguresInTheGuide() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Resources/Guide/guide-arts.json"), all = try JSONDecoder().decode([String: BoardPage].self, from: Data(contentsOf: file))
        for style in DrawingStyle.arts { for name in ["cat", "dog", "kid", "friend"] {
            let page = try #require(all["\(style.rawValue).\(name)"], "\(style) \(name)")
            #expect(page.steps.flatMap(\.sketch).contains { $0.face?.kind == .eyes }, "\(style) \(name)")
        } }
    }
    @Test func paintedLooksAndOilKeepTheChalkAway() {
        #expect(DrawingStyle.allCases.filter { !$0.takesHand } .sorted { $0.rawValue < $1.rawValue } == [.oil, .painted])
    }
    /// From a small old display to a very large one.
    @Test func theTrayFitsEveryScreen() {
        for (w, h) in [(1024.0, 600.0), (1280, 720), (1512, 859), (2560, 1415), (5120, 2800)] { for isUpright in [true, false] { for size in [1.0, 1.875, 3.1] {
            let area = NSRect(x: 0, y: 0, width: w, height: h), look = Tray.fitted(Tray.Look(isUpright: isUpright, size: size, spacing: 26), in: area), slots = Tray.slots(look, in: area)
            #expect(area.insetBy(dx: -1, dy: -1).contains(Tray.box(slots)), "\(w) \(isUpright) \(size)")
        } } }
        // With room enough nothing changes.
        #expect(Tray.fitted(Tray.Look(spacing: 26), in: area) == Tray.Look(spacing: 26))
    }
    /// Where the resting chalk lies by default: tucked into the right edge, a third of each stick to be seen.
    @Test func theRestingChalkLiesAtTheRightEdgeOfEveryDisplay() {
        let size = NSSize(width: 106, height: 392), thick = 18.3, length = 69.0
        let own = Chalk.usual(size, thick: thick, length: length, free: NSRect(x: 0, y: 89, width: 1512, height: 859), whole: NSRect(x: 0, y: 0, width: 1512, height: 982), isOpen: false)
        #expect(abs(own.x - 1470) < 1 && abs(own.y - 364) < 2)
        for whole in [NSRect(x: 0, y: 0, width: 1280, height: 720), NSRect(x: 1512, y: -300, width: 2560, height: 1440)] {
            let free = whole.insetBy(dx: 0, dy: 30), at = Chalk.usual(size, thick: thick, length: length, free: free, whole: whole, isOpen: false)
            #expect(abs(whole.maxX - at.x - 42) < 1 && at.y >= free.minY && at.y + size.height <= free.maxY)
            // Another display goes on at that edge: the sticks do not reach over onto it.
            #expect(Chalk.usual(size, thick: thick, length: length, free: free, whole: whole, isOpen: true).x + size.width <= free.maxX)
        }
        // Dragged to a place of one's own, it keeps its distance from that edge on another display.
        let a = NSRect(x: 0, y: 0, width: 1512, height: 982), b = NSRect(x: 0, y: 0, width: 2560, height: 1440)
        let right = Chalk.carried(NSPoint(x: 1400, y: 295), size: size, from: a, to: b), left = Chalk.carried(NSPoint(x: 20, y: 295), size: size, from: a, to: b)
        #expect(right.x == 2448 && left.x == 20 && abs(right.y + 196 - 720) < 1)
        #expect(Chalk.space(26, thick: thick, count: 9, room: 859) == 26 && Chalk.space(26, thick: thick, count: 9, room: 400) < 26)
    }
    @Test func heldOnceItStaysUntilHeldAgain() {
        var k = TalkKey()
        k.stays = true
        _ = k.update(down: true, else: false, heard: false, at: 0)
        #expect(k.update(down: true, else: false, heard: false, at: 0.2) == .start)
        #expect(k.update(down: false, else: false, heard: true, at: 1.5) == nil && k.isFree)
        #expect(k.update(down: true, else: false, heard: true, at: 9) == nil)
        #expect(k.update(down: true, else: false, heard: true, at: 9.3) == .finish)
        #expect(k.update(down: false, else: false, heard: true, at: 9.8) == nil && !k.isFree)
    }
}

/// Several things at the same time.
@Suite struct HandJobTests {
    private func spot(_ x: Double, _ y: Double = 0.4, _ ink: HandInk = .blue) -> Spot { Spot(lines: [HandLine(ink: ink, points: [CGPoint(x: x, y: y), CGPoint(x: x + 0.05, y: y + 0.05)])]) }
    private func answer(_ d: Desk3, _ n: Int, _ steps: String...) { let c = d.ai.calls[n]; c.out.yield(.delta(Desk3.head + steps.joined(separator: ",") + Desk3.tail)); c.out.yield(.finished(GenerationResult(text: "", threadID: c.request.id.uuidString, model: "first", usage: nil))); c.out.finish() }
    private func pencil(_ d: Desk3, _ s: Spot) { for l in s.lines { d.center.draw(l) } }

    @Test func theyRunBesideEachOtherAndBesideTheStory() async {
        let d = Desk3(), a = spot(0.1), b = spot(0.6)
        pencil(d, a); pencil(d, b)
        d.center.ask("Draw a castle")
        await d.asked(1)
        d.center.point("a man", a); d.center.point("a dog", b)
        await d.asked(3)
        #expect(d.center.jobs.count == 2 && d.ai.open == 3)
        // The last one is there first.
        answer(d, 2, Desk3.step("dog"))
        await until3("the dog") { d.center.jobs.count == 1 }
        #expect(d.names == ["dog"] && d.center.page.ink?.count == 1)
        answer(d, 1, Desk3.step("man")); answer(d, 0, Desk3.step("castle"))
        await until3("all") { d.center.jobs.isEmpty && d.names.count == 3 }
        #expect(Set(d.names) == ["dog", "man", "castle"] && d.center.page.ink == nil)
    }
    @Test func whatTouchesTheSamePlaceWaits() async {
        let d = Desk3(), a = spot(0.1)
        pencil(d, a)
        d.center.point("a man", a)
        d.center.point("make him bigger", Spot(rings: [[CGPoint(x: 0.08, y: 0.38), CGPoint(x: 0.2, y: 0.38), CGPoint(x: 0.2, y: 0.5), CGPoint(x: 0.08, y: 0.5)]]))
        await d.asked(1)
        await settle3()
        #expect(d.ai.calls.count == 1 && d.center.jobs.count == 2)
        answer(d, 0, Desk3.step("man"))
        await d.asked(2)
        #expect(d.ai.inputs[1].contains("\"man\""))
    }
    /// The answer that began first calls its second step number 2; meanwhile another one has put a step there.
    @Test func numbersStayWithTheAnswerThatGaveThem() async {
        let d = Desk3(), a = spot(0.1), b = spot(0.6)
        d.center.animates = { true }
        pencil(d, a); pencil(d, b)
        d.center.point("he kicks the ball", a); d.center.point("a cat", b)
        await d.asked(2)
        let first = d.ai.calls[0]
        first.out.yield(.delta(Desk3.head + Desk3.step("man")))
        await until3("the man") { d.names == ["man"] }
        answer(d, 1, Desk3.step("cat"))
        await until3("the cat") { d.names == ["man", "cat"] }
        first.out.yield(.delta("," + Desk3.step("ball") + #",{"page":1,"title":"","name":"","say":"","draw":[{"k":"act","do":"fly","steps":[2],"to":[800,300],"with":0,"at":0,"for":1}]}"# + Desk3.tail))
        first.out.yield(.finished(GenerationResult(text: "", threadID: "t", model: "first", usage: nil))); first.out.finish()
        await until3("over") { d.center.jobs.isEmpty }
        let page = d.center.page, ball = page.steps.first { $0.name == "ball" }?.id
        #expect(page.film?.acts.map(\.who) == [[ball ?? -1]])
    }
    @Test func undoBringsTheDrawingBack() async {
        let d = Desk3(), a = spot(0.1), b = spot(0.6)
        pencil(d, a); pencil(d, b)
        d.center.point("a man", a); d.center.point("a dog", b)
        await d.asked(2)
        answer(d, 0, Desk3.step("man")); answer(d, 1, Desk3.step("dog"))
        await until3("both") { d.center.jobs.isEmpty }
        d.center.undo()
        #expect(d.names == ["man"] && d.center.page.ink?.map(\.id) == b.lines.map(\.id))
        d.center.undo()
        #expect(d.names.isEmpty && Set((d.center.page.ink ?? []).map(\.id)) == Set((a.lines + b.lines).map(\.id)))
    }
    /// A finished thing goes with the pointer and the eraser. With a chalk in the hand it stays, and is told of.
    @Test func aChalkInTheHandTakesNothingFinishedAway() async {
        let d = Desk3()
        await d.draws("Draw a castle", Desk3.step("castle"))
        let b = d.center.layers[0].box.insetBy(dx: -0.03, dy: -0.03), ring = [CGPoint(x: b.minX, y: b.minY), CGPoint(x: b.maxX, y: b.minY), CGPoint(x: b.maxX, y: b.maxY), CGPoint(x: b.minX, y: b.maxY)]
        d.center.point("remove this", Spot(rings: [ring], chalk: .blue))
        d.center.point("delete this", Spot(lines: [HandLine(ink: .red, points: ring)], chalk: .red))
        d.center.point("delete the castle", Spot(chalk: .red))
        #expect(d.center.layers.count == 1 && d.ai.calls.count == 1 && d.center.notice?.contains("eraser") == true)
        d.center.point("remove this", Spot(rubs: [[CGPoint(x: b.minX, y: b.midY), CGPoint(x: b.maxX, y: b.midY)], [CGPoint(x: b.midX, y: b.minY), CGPoint(x: b.midX, y: b.maxY)]]))
        #expect(d.center.layers.isEmpty && d.ai.calls.count == 1 && d.center.jobs.isEmpty)
        d.center.undo()
        d.center.point("remove this", Spot(rings: [ring]))
        #expect(d.center.layers.isEmpty && d.ai.calls.count == 1)
        d.center.undo()
        #expect(d.center.layers.count == 1)
    }
    /// A mistake with the blue chalk: "delete this", and one starts over. The yellow drawing stays, and what was being made of the blue one stops.
    @Test func aChalkDeletesTheDrawingOfItsColour() async {
        let d = Desk3(), blue = spot(0.1, 0.4, .blue), more = spot(0.3, 0.2, .blue), yellow = spot(0.6, 0.4, .yellow)
        pencil(d, blue); pencil(d, more); pencil(d, yellow)
        d.center.point("a man", blue)
        await d.asked(1)
        d.center.point("delete this", spot(0.32, 0.22, .blue))
        #expect(d.center.page.ink?.map(\.ink) == [.yellow] && d.center.jobs.isEmpty)
        d.center.undo()
        #expect(d.center.page.ink?.count == 3)
        // By its name, whichever chalk is in the hand.
        d.center.point("remove the yellow one", more)
        #expect(Set(d.center.page.ink?.map(\.ink) ?? []) == [.blue])
        d.center.point("start over", more)
        #expect(d.center.page.ink == nil && d.ai.calls.count == 1)
    }
    @Test func whatAsksForSomethingToGo() {
        for w in ["delete this", "Please remove the cat.", "erase that", "start over", "oops, delete it", "take the tree away", "把这个删掉", "重新画"] { #expect(HandShape.asksAway(w), "\(w)") }
        for w in ["make this a dog", "remove the hat and draw a crown", "a clear blue sky", "he jumps", "replace this with a cat", "变成狗"] { #expect(!HandShape.asksAway(w), "\(w)") }
        #expect(HandShape.namedInks("delete the grey and the red ones").inks == [.gray, .red] && HandShape.namedInks("delete everything").all)
    }
    /// Said without pointing at anything: with the pointer it is an ordinary request, with a chalk it is about its drawing.
    /// The blue chalk is in the hand from the start. Whoever only talks asks for anything, also for a tree to go; once something was drawn, it is about the drawing.
    @Test func theBlueChalkComesByItself() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin(); h.pickUp()
        #expect(h.tool == .chalk(.blue))
        #expect(h.take("delete the tree") == nil && h.take("add a sun") == nil)
        h.press(CGPoint(x: 100, y: 200)); h.drag(CGPoint(x: 160, y: 260)); h.drag(CGPoint(x: 220, y: 200)); h.release()
        #expect(h.take("delete this")?.chalk == .blue)
        h.lift(); _ = h.take("")
        h.begin(); h.pickUp(); h.lift()
        #expect(h.take("delete the tree") == nil)
        // Chosen by hand, it counts at once.
        h.begin(); h.pickUp(); h.tray.take(.chalk(.red)); h.lift()
        #expect(h.take("delete the tree")?.chalk == .red)
        // Away for a moment, as behind the library, it comes back as it was.
        h.begin(); h.pickUp(); h.tray.take(.eraser); h.pickUp()
        #expect(h.tool == .eraser)
    }
    /// The chalk used last comes again, also after the app was closed; after the eraser it is the blue one.
    @Test func theLastChalkComesAgain() {
        let d = Desk3(), (h, _) = hand(d)
        var kept = HandInk.blue
        h.lastInk = { kept }; h.keepInk = { kept = $0 }
        for (took, next) in [(Tray.Tool.chalk(.red), HandInk.red), (.chalk(.rainbow), .rainbow), (.eraser, .blue), (.chalk(.green), .green)] {
            h.begin(); h.pickUp(); h.tray.take(took); h.lift()
            h.begin(); h.pickUp()
            #expect(h.tool == .chalk(next))
            h.lift()
            #expect(kept == next)
        }
        #expect(Preferences(saved: try! JSONEncoder().encode({ var p = Preferences(); p.lastInk = .red; return p }())).lastInk == .red)
    }
    /// Drawn anew, a drawing says where and nothing else: none of its points reaches the AI.
    @Test func generatedItIsOnlyAPlace() {
        let snake = HandLine(ink: .red, points: (0..<30).map { CGPoint(x: 0.3 + Double($0) * 0.0111, y: 0.3 + 0.0533 * sin(Double($0) / 3)) })
        func told(_ mode: HandMode, _ words: String) -> String { HandPrompt.told(Spot(lines: [snake], mode: mode), on: BoardPage(), number: 1, seen: CGRect(x: 0, y: 0, width: 1, height: 0.6), words: words) }
        let points = "[300,300", anew = told(.generate, "a cat")
        #expect(told(.reference, "a cat").contains(points) && !anew.contains(points) && anew.contains("a PLACE around [461,") && anew.contains(HandPrompt.generate) && !anew.contains(HandPrompt.look))
        // When nobody says what it is, it is looked at once.
        for words in ["", "make it real", "这个变成真的"] { #expect(told(.generate, words).contains(HandPrompt.look) && !told(.generate, words).contains(points), "\(words)") }
        for words in ["a cat", "this is my dog", "put a banana here", "一只猫"] { #expect(HandShape.saysWhat(words), "\(words)") }
    }
    /// Polished, a drawing is a sketch: the AI hears what is where and how large, and not every dent of a hurried hand.
    @Test func aSketchIsToldRoughly() {
        let ball = HandLine(ink: .blue, points: (0..<40).map { let a = Double($0) / 40 * 2 * .pi, r = 0.08 + 0.02 * sin(a * 3); return CGPoint(x: 0.6 + r * cos(a), y: 0.4 + r * sin(a)) })
        let arm = HandLine(ink: .blue, points: (0..<30).map { CGPoint(x: 0.2 + Double($0) * 0.006, y: 0.3 + 0.003 * sin(Double($0))) })
        let told = HandPrompt.told(Spot(lines: [arm, ball]), on: BoardPage(), number: 1, seen: CGRect(x: 0, y: 0, width: 1, height: 0.6), words: "he plays basketball")
        #expect(told.contains("a closed shape in [") && !told.contains(HandPrompt.asIs) && told.contains("a line about [200,300,") && told.contains(HandPrompt.reference))
        let line = told.split(separator: "\n").first { $0.contains("blue chalk") } ?? ""
        #expect(line.filter { $0 == "," }.count < 30, "\(line)")
        // As is: every bend of it, and the words that were there before.
        let exact = HandPrompt.told(Spot(lines: [arm, ball], mode: .asIs), on: BoardPage(), number: 1, seen: CGRect(x: 0, y: 0, width: 1, height: 0.6), words: "he plays basketball")
        #expect(exact.contains(HandPrompt.asIs) && !exact.contains(HandPrompt.reference) && exact.filter { $0 == "," }.count > told.filter { $0 == "," }.count)
    }
    @Test func withThePointerEverythingIsAnOrdinaryRequest() {
        let d = Desk3(), (h, _) = hand(d)
        h.mode = { .asIs }
        h.begin(); stroke(h, 100); h.lift(); _ = h.take("")
        h.begin(); h.tray.take(nil); h.move(to: CGPoint(x: 150, y: 230)); h.lift()
        for w in ["add a sun", "delete the tree", "make him jump", "it rains"] { #expect(h.take(w) == nil, "\(w)") }
        #expect(h.take("bring my drawing to life")?.lines.count == 1)
    }
    @Test func whatIsInTheHandDecides() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin()
        #expect(h.take("delete the tree") == nil)
        h.tray.take(.chalk(.green))
        #expect(h.take("delete the tree")?.chalk == .green && h.take("a tree, please") == nil)
        h.lift()
        #expect(h.take("delete the tree")?.chalk == .green)
        h.begin(); h.tray.take(.chalk(.green)); h.tray.take(nil); h.lift()
        #expect(h.take("delete the tree") == nil)
    }
    /// The blue ring is the eraser's: neither the pointer nor a chalk makes one by moving about.
    @Test func onlyTheEraserCircles() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin()
        ring(h, 300, 300, with: nil); #expect(h.rings.isEmpty)
        h.press(CGPoint(x: 100, y: 100)); h.drag(CGPoint(x: 400, y: 300)); h.release(); #expect(!h.hasMarks)
        ring(h, 300, 300, with: .chalk(.blue)); #expect(h.rings.isEmpty)
        ring(h, 300, 300); #expect(h.rings.count == 1)
        // For a change as well as to delete.
        #expect(h.take("make it a dog")?.rings.count == 1)
        // Pressed and drawn round it: the same.
        h.press(CGPoint(x: 380, y: 300)); for k in 1...40 { let a = Double(k) / 40 * 2 * .pi; h.drag(CGPoint(x: 300 + 80 * cos(a), y: 300 + 80 * sin(a))) }; h.release()
        #expect(h.rings.count == 1 && h.rubs.isEmpty && h.take("delete this")?.rings.count == 1)
    }
    @Test func theEraserThatOnlyCorrectedSaysNothing() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin(); h.isFree = true
        h.tray.take(.eraser); h.press(CGPoint(x: 100, y: 200)); h.drag(CGPoint(x: 300, y: 200)); h.release()
        #expect(h.rubs.count == 1 && h.take("a bird flies by") == nil && h.rubs.isEmpty)
        h.press(CGPoint(x: 100, y: 200)); h.drag(CGPoint(x: 300, y: 200)); h.release()
        #expect(h.take("delete this")?.rubs.count == 1 && h.rubs.isEmpty)
    }
    @Test func stopEndsThemAndKeepsTheDrawing() async {
        let d = Desk3(), a = spot(0.1)
        pencil(d, a)
        d.center.point("a man", a)
        await d.asked(1)
        d.center.stop()
        #expect(d.center.jobs.isEmpty && d.center.page.ink?.count == 1)
        await until3("ended") { d.ai.open == 0 }
    }
    // MARK: What a review found

    /// The dog is begun first, the man goes on after it: taking back the dog takes all of it.
    @Test func undoTakesAllOfALaterThing() async {
        let d = Desk3(), a = spot(0.1), b = spot(0.6)
        pencil(d, a); pencil(d, b)
        d.center.point("a man", a); d.center.point("a dog", b)
        await d.asked(2)
        let first = d.ai.calls[0]
        first.out.yield(.delta(Desk3.head + Desk3.step("man")))
        await until3("the man") { d.names == ["man"] }
        answer(d, 1, Desk3.step("dog"))
        await until3("the dog") { d.names.count == 2 }
        first.out.yield(.delta("," + Desk3.step("hat") + Desk3.tail)); first.out.yield(.finished(GenerationResult(text: "", threadID: "t", model: "first", usage: nil))); first.out.finish()
        await until3("over") { d.center.jobs.isEmpty }
        d.center.undo()
        #expect(d.names == ["man", "hat"] && d.center.page.ink?.map(\.id) == b.lines.map(\.id))
    }
    @Test func aHalfWrittenStepThatWasStoppedHoldsNobodyUp() async {
        let d = Desk3(), a = spot(0.1)
        d.center.ask("Draw a castle")
        await d.asked(1)
        d.ai.write(Desk3.head + #"{"page":1,"title":"","name":"castle","say":"","draw":[{"k":"l","p":[100,200,180,260],"f":"o","c":"ink"}"#)
        await until3("half a step") { !d.center.page.steps.isEmpty }
        d.center.stop()
        pencil(d, a)
        d.center.point("a man", a)
        await d.asked(2)
        answer(d, 1, Desk3.step("man"))
        await until3("the man") { d.center.jobs.isEmpty }
        #expect(d.names.contains("man"))
    }
    @Test func undoOfALineLeavesTheStoryAlone() async {
        let d = Desk3()
        d.center.ask("Draw a castle")
        await d.asked(1)
        pencil(d, spot(0.6))
        d.center.undo()
        #expect(d.center.page.ink == nil && d.center.work != .idle)
        answer(d, 0, Desk3.step("castle"))
        await d.isIdle()
        #expect(d.names == ["castle"])
    }
    @Test func theDrawingComesBackWhenNothingCameOfIt() async {
        let d = Desk3(), a = spot(0.1)
        d.center.retry = .milliseconds(5)
        pencil(d, a)
        d.center.point("a man", a)
        await d.asked(1)
        let first = d.ai.calls[0]
        first.out.yield(.delta(Desk3.head + Desk3.step("man")))
        await until3("the man") { d.center.page.ink == nil }
        first.out.yield(.textReset)
        await until3("the drawing") { d.center.page.ink?.count == 1 }
        #expect(d.center.page.steps.isEmpty)
        first.out.finish(throwing: ProviderError(.network))
        await d.asked(2)
        answer(d, 1, Desk3.step("man"))
        await until3("once more") { d.center.jobs.isEmpty }
        #expect(d.names == ["man"] && d.center.page.ink == nil)
    }
    @Test func aPieceLeftByTheEraserGoesWithItsLine() async {
        let d = Desk3(), a = Spot(lines: [HandLine(ink: .blue, points: [CGPoint(x: 0.1, y: 0.3), CGPoint(x: 0.5, y: 0.3)])])
        pencil(d, a)
        d.center.point("a snake", a)
        await d.asked(1)
        d.center.beginRubbing(); d.center.rub(from: CGPoint(x: 0.3, y: 0.28), to: CGPoint(x: 0.3, y: 0.32), half: CGSize(width: 0.02, height: 0.02)); d.center.endRubbing()
        #expect(d.center.page.ink?.count == 2)
        answer(d, 0, Desk3.step("snake"))
        await until3("the snake") { d.center.jobs.isEmpty }
        #expect(d.center.page.ink == nil)
    }
    /// "It jumps", said before the first stroke of the cat is there: the cat jumps, and no second one is drawn.
    @Test func whatWasMadeOfTheLinesIsMeantLater() async {
        let d = Desk3(), a = spot(0.1)
        pencil(d, a)
        d.center.point("this is a cat", a); d.center.point("it jumps", a)
        await d.asked(1)
        answer(d, 0, Desk3.step("cat"))
        await d.asked(2)
        #expect(d.ai.inputs[1].contains("THEY MEAN step 1 \"cat\"") && !d.ai.inputs[1].contains("DRAWN BY HAND with chalk"))
    }
    @Test func aStepTakenOutLeavesTheOthersRight() {
        func line(_ y: Double) -> PadItem { PadItem(shape: .line([CGPoint(x: 0.1, y: y), CGPoint(x: 0.2, y: y)], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false) }
        var wipe = line(0); wipe.erases = [2, 3]
        let page = BoardPage(steps: [Step(id: 1, sketch: [line(0.1)]), Step(id: 2, sketch: [line(0.2)]), Step(id: 3, sketch: [line(0.3), line(0.4)]), Step(id: 4, sketch: [wipe])])
        let out = page.without([2])
        #expect(out.steps.map(\.id) == [1, 3, 4] && out.steps[2].sketch[0].erases == [1, 2])
        #expect(out.lines.map(\.count) == [1, 0, 0])
    }

    private func hand(_ d: Desk3) -> (Hand, (Double) -> Void) {
        let hand = Hand(d.center)
        var now = 100.0
        hand.clock = { now }
        hand.frame = CGRect(x: 0, y: 0, width: 1000, height: 1000 * Pad.height)
        return (hand, { now += $0 })
    }
    private func stroke(_ h: Hand, _ x: Double, _ ink: HandInk = .red) { h.tray.take(.chalk(ink)); h.press(CGPoint(x: x, y: 200)); h.drag(CGPoint(x: x + 60, y: 260)); h.drag(CGPoint(x: x + 100, y: 200)); h.release() }
    private func ring(_ h: Hand, _ x: Double, _ y: Double, with tool: Tray.Tool? = .eraser) { h.tray.take(tool); for k in 0...70 { let a = Double(k) / 66 * 2 * .pi; h.move(to: CGPoint(x: x + 80 * cos(a), y: y + 80 * sin(a))) } }

    /// Left as is, what was drawn from one press of the keys to its end is a thing of its own, and so is each colour of it.
    @Test func everyColourOfAPressIsALayerOfItsOwn() {
        let d = Desk3(), (h, _) = hand(d)
        h.mode = { .asIs }
        for _ in 0..<2 { h.begin(); stroke(h, 100, .red); stroke(h, 300, .blue); stroke(h, 500, .red); h.lift(); h.tray.take(nil); #expect(h.take("") == nil) }
        #expect(d.center.page.sheets.map { $0.lines.map(\.ink) } == [[.red, .red], [.blue], [.red, .red], [.blue]])
        #expect(d.center.page.layers.map(\.name) == ["Drawing 1", "Drawing 2", "Drawing 3", "Drawing 4"] && d.center.jobs.isEmpty)
    }
    /// Two lines of one press together, the next press another.
    @Test func everyPressIsALayerOfItsOwn() throws {
        let d = Desk3(), (h, _) = hand(d)
        for x in [100.0, 400, 700] { h.begin(); stroke(h, x); stroke(h, x + 40); h.lift(); h.tray.take(nil); _ = h.take("") }
        let layers = d.center.page.layers
        #expect(layers.map(\.name) == ["Drawing 1", "Drawing 2", "Drawing 3"] && d.center.page.sheets.map(\.lines.count) == [2, 2, 2])
        // Moved, hidden and taken away one by one.
        let (one, two, three) = (layers[0], layers[1], layers[2]), before = d.center.page.sheets
        d.center.moveLayer(two.id, by: CGPoint(x: 0.1, y: 0.05), scale: 2)
        var now = d.center.page.sheets
        #expect(now[0].lines == before[0].lines && now[2].lines == before[2].lines && now[1].lines != before[1].lines)
        #expect(abs(d.center.page.layers[1].box.midX - two.box.midX - 0.1) < 0.002)
        d.center.hideLayer(one.id, true)
        #expect(Set(d.center.page.inkOnTop.map(\.onSheet)) == [try #require(two.id.ink), try #require(three.id.ink)])
        d.center.removeLayer(three.id)
        #expect(d.center.page.layers.map(\.id) == [one.id, two.id])
        d.center.undo()
        now = d.center.page.sheets
        #expect(now.count == 3 && now[2].lines == before[2].lines)
        // It is there again when the board is opened, and what comes next is the fourth.
        let kept = try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(d.center.page))
        #expect(kept == d.center.page)
        h.begin(); stroke(h, 250); h.lift()
        #expect(d.center.page.layers.last?.name == "Drawing 4")
    }
    /// Put behind a thing it is painted there, and no longer on top of everything.
    @Test func aDrawingLiesBehindWhatIsBeforeIt() throws {
        let ink = HandLine(ink: .blue, points: [CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.5, y: 0.3)], sheet: UUID(), number: 1), id = LayerID.ink(ink.onSheet)
        var page = BoardPage(steps: [Step(id: 1, name: "house", sketch: [PadItem(shape: .box(CGRect(x: 0.2, y: 0.1, width: 0.2, height: 0.2), round: false), text: "", color: .red, isQuiet: false)])])
        page.ink = [ink]
        #expect(page.layers.map(\.id) == [.step(1), id] && page.inkOnTop == [ink] && !page.pieces.contains(.ink(ink.onSheet)))
        page.arrange(id, to: 0)
        #expect(page.layers.map(\.id) == [id, .step(1)] && page.inkOnTop.isEmpty && page.inkBelow == [ink] && page.pieces.first == .ink(ink.onSheet))
        page.setHidden(id, true)
        #expect(!page.pieces.contains(.ink(ink.onSheet)) && page.inkOnTop.isEmpty)
        // From before: all of it is one drawing.
        page = BoardPage(); page.ink = [HandLine(ink: .red, points: ink.points), HandLine(ink: .blue, points: ink.points)]
        #expect(page.layers.map(\.name) == ["Drawing"])
    }
    /// Clicked, a drawing is what is spoken of.
    @Test func wordsAreAboutTheDrawingThatIsPicked() {
        let d = Desk3(), (h, _) = hand(d)
        for x in [100.0, 600] { h.begin(); stroke(h, x); h.lift(); h.tray.take(nil); _ = h.take("") }
        let all = d.center.page.layers
        guard all.count == 2 else { Issue.record("\(d.center.page.ink ?? [])"); return }
        d.center.select(all[0].id)
        #expect(d.center.testHanded("delete it"))
        #expect(d.center.page.layers.map(\.id) == [all[1].id])
        d.center.select(all[1].id)
        #expect(d.center.testHanded("this is a cat") && d.center.jobs.first?.spot.lines.first?.onSheet == all[1].id.ink)
    }
    /// A clicked drawing is only meant by words that mean it, and it is treated as it is set.
    @Test func otherWordsLeaveThePickedDrawingAlone() {
        let d = Desk3(), (h, _) = hand(d)
        for (x, ink) in [(100.0, HandInk.red), (600, .blue)] { h.begin(); stroke(h, x, ink); h.lift(); h.tray.take(nil); _ = h.take("") }
        let all = d.center.page.layers
        guard all.count == 2 else { Issue.record("no two drawings"); return }
        d.center.marks = { h.take($0) }
        d.center.select(all[0].id)
        for words in ["remove the tree", "add a sun in the sky", "tell me a story about a dragon and his friend"] { #expect(!d.center.testHanded(words), "\(words)") }
        #expect(d.center.page.layers.map(\.id) == all.map(\.id) && d.center.jobs.isEmpty)
        // The clicked one, and not what was drawn last.
        d.center.handMode = { .asIs }
        #expect(d.center.testHanded("this is my brother") && d.center.jobs.first?.spot.mode == .asIs && d.center.jobs.first?.spot.lines.map(\.ink) == [.red])
        #expect(d.center.testHanded("delete it"))
        #expect(d.center.page.layers.map(\.id) == [all[1].id] && d.center.jobs.isEmpty, "and nothing is made of it any more")
    }
    /// Which drawing lies on which is seen, also between two of them, and a film does not lose one that lies below something.
    @Test func drawingsLieAsTheirLayersDo() throws {
        func line(_ n: Int) -> HandLine { HandLine(ink: .blue, points: [CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.5, y: 0.3)], sheet: UUID(), number: n) }
        let a = line(1), b = line(2)
        var page = BoardPage(steps: [Step(id: 1, name: "house", sketch: [PadItem(shape: .box(CGRect(x: 0.2, y: 0.1, width: 0.2, height: 0.2), round: false), text: "", color: .red, isQuiet: false)])])
        page.ink = [a, b]
        page.arrange(.ink(a.onSheet), to: 2)
        #expect(page.inkOnTop == [b, a])
        page.arrange(.ink(a.onSheet), to: 0)
        #expect(page.inkOnTop == [b] && page.inkBelow == [a])
        page.play([], turns: false, calm: true)
        if let before = page.beforeFilm { #expect(before.inkOnTop.count + before.inkBelow.count == 2) }
    }
    @Test func aRingWaitsForItsWordsWhileTheMicrophoneIsOpen() {
        let d = Desk3(), (h, wait) = hand(d)
        h.begin(); h.isFree = true
        ring(h, 300, 300)
        wait(2)
        #expect(h.rings.count == 1 && h.hasMarks && !h.isSilent)
        #expect(h.take("make it bigger")?.rings.count == 1 && h.rings.isEmpty)
    }
    /// Circled with the eraser it goes, also when nobody says a word: when the keys are let go, or after a while with the microphone open.
    @Test func whatIsCircledInSilenceGoes() {
        func thing(_ id: Int, _ name: String, _ r: CGRect) -> Step { Step(id: id, name: name, sketch: [PadItem(shape: .box(r, round: false), text: "", color: .green, isQuiet: false)]) }
        for isFree in [false, true] {
            let d = Desk3(), (h, wait) = hand(d)
            d.center.change("draw") { $0.pages[0].steps = [thing(1, "meadow", CGRect(x: 0, y: 0.4, width: 1, height: 0.2)), thing(2, "banana", CGRect(x: 0.25, y: 0.26, width: 0.1, height: 0.08)), thing(3, "cat", CGRect(x: 0.7, y: 0.2, width: 0.1, height: 0.1))] }
            h.begin(); h.isFree = isFree
            stroke(h, 600, .blue)
            ring(h, 300, 300)
            if isFree { wait(5); #expect(h.isSilent) } else { h.lift() }
            guard let spot = h.take("") else { Issue.record("nothing is meant"); continue }
            #expect(spot.rings.count == 1 && spot.lines.map(\.ink) == [.blue] && h.rings.isEmpty)
            d.center.point("", spot)
            #expect(d.center.page.layers.map(\.name).sorted() == ["Drawing 1", "cat", "meadow"])
            #expect(d.center.jobs.map(\.spot.rings.count) == [0])
            d.center.stop()
            // Round an empty place nothing goes, not even the meadow.
            ring(h, 300, 480)
            d.center.point("", Spot(rings: [[CGPoint(x: 0.4, y: 0.5), CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.5, y: 0.58), CGPoint(x: 0.4, y: 0.58)]]))
            #expect(d.center.page.layers.count == 3 && d.center.jobs.isEmpty && d.center.notice?.contains("nothing") == true)
            d.center.undo()
        }
    }
    /// Nothing was drawn, or only a dot by chance: what is said is made anew, whichever chalk is in the hand.
    @Test func withoutADrawingEveryChalkGenerates() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin(); h.pickUp()
        #expect(h.take("banana") == nil && h.take("make the banana bigger") == nil)
        h.press(CGPoint(x: 400, y: 300)); h.drag(CGPoint(x: 404, y: 302)); h.release()
        #expect(h.take("banana")?.mode == .generate)
        stroke(h, 300, .green)
        #expect(h.take("a snake")?.mode == .reference)
    }
    /// The circle need not be closed.
    @Test func anOpenCircleCountsWhenTheKeysAreLetGo() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin(); h.tray.take(.eraser)
        for k in 0...48 { let a = Double(k) / 66 * 2 * .pi; h.move(to: CGPoint(x: 300 + 80 * cos(a), y: 300 + 80 * sin(a))) }
        #expect(h.rings.isEmpty)
        h.lift()
        #expect(h.take("")?.rings.count == 1)
    }
    @Test func theHandGoesAlongWhenThePageIsTurned() {
        let d = Desk3(), (h, wait) = hand(d)
        h.begin(); stroke(h, 100)
        let first = d.center.pageID
        d.center.addPage()
        #expect(d.center.pageID != first)
        stroke(h, 500, .blue)
        wait(5)
        // The one before first, on its own page.
        let a = h.take(""), b = h.take("a bird")
        #expect(a?.page == first && a?.lines.map(\.ink) == [.red])
        #expect(b?.page == d.center.pageID && b?.lines.map(\.ink) == [.blue])
    }
    /// The keys are pressed again while the words before are still being written down.
    @Test func theNextDrawingDoesNotMixWithTheWordsBefore() {
        let d = Desk3(), (h, _) = hand(d)
        h.begin(); h.lift()
        h.begin(); ring(h, 300, 300)
        #expect(h.take("draw a castle") == nil && h.rings.count == 1)
        #expect(h.take("make it blue")?.rings.count == 1)
    }
    @Test func aStoryLaterDoesNotMeanTheOldDrawing() {
        let d = Desk3(), (h, wait) = hand(d)
        h.mode = { .asIs }
        h.begin(); stroke(h, 100); h.lift()
        #expect(h.take("") == nil)
        #expect(h.take("make him jump") != nil)
        wait(60)
        #expect(h.take("Once there was a bear and his friend") == nil && h.take("bring my drawing to life") != nil)
    }
    @Test func aClickOnTheNextStickTakesThatOne() {
        let tray = Tray(), area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1512, height: 920)
        guard let screen = NSScreen.main else { return }
        for fan in [0.0, 50] {
            tray.open(Tray.Look(fan: fan), on: screen, from: [:])
            tray.take(.chalk(.blue))
            let slots = Tray.slots(Tray.Look(fan: fan), in: area)
            #expect(tray.tool(at: slots[1].middle) == .chalk(.teal) && tray.tool(at: slots[0].middle) == .chalk(.blue))
            tray.close {}
        }
    }
    @Test func theHandGathersWhatWasDrawnForItsWords() {
        let d = Desk3(), (hand, _) = hand(d)
        hand.begin()
        hand.tray.take(.chalk(.red)); hand.press(CGPoint(x: 100, y: 200)); hand.drag(CGPoint(x: 160, y: 260)); hand.release()
        #expect(d.center.page.ink?.first?.ink == .red)
        hand.lift()
        #expect(!hand.isOn && hand.take("a snake")?.lines.count == 1 && hand.take("a house") == nil)
        // Later, without pointing: it is meant when the words say so.
        #expect(hand.take("make it jump")?.lines.count == 1)
        // Nothing said: polished, unless it is to stay as it is.
        hand.begin(); hand.tray.take(.chalk(.blue)); hand.press(CGPoint(x: 400, y: 200)); hand.drag(CGPoint(x: 460, y: 260)); hand.drag(CGPoint(x: 500, y: 200)); hand.release(); hand.lift()
        #expect(hand.take("")?.lines.map(\.ink) == [.blue])
        hand.mode = { .asIs }
        hand.begin(); hand.tray.take(.chalk(.green)); hand.press(CGPoint(x: 700, y: 200)); hand.drag(CGPoint(x: 760, y: 260)); hand.drag(CGPoint(x: 800, y: 200)); hand.release(); hand.lift()
        #expect(hand.take("") == nil)
        // The rainbow in the hand: where the pointer is, without a mark.
        hand.begin(); hand.tray.take(.chalk(.rainbow)); hand.move(to: CGPoint(x: 500, y: 400)); hand.lift()
        let put = hand.take("put a cat here")
        #expect(put?.lines.first?.ink == .rainbow && abs((put?.box.midX ?? 0) - 0.5) < 0.01)
    }
}

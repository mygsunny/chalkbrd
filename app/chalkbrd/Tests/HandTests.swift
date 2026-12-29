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
        #expect(told.contains(HandPrompt.reference) && told.contains("For what the rainbow chalk drew: " + HandPrompt.generate))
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

    @Test func aRingWaitsForItsWordsWhileTheMicrophoneIsOpen() {
        let d = Desk3(), (h, wait) = hand(d)
        h.begin(); h.isFree = true
        ring(h, 300, 300)
        wait(9)
        #expect(h.rings.count == 1 && h.hasMarks && !h.isSilent && h.take("") == nil && h.rings.count == 1)
        #expect(h.take("make it bigger")?.rings.count == 1 && h.rings.isEmpty)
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

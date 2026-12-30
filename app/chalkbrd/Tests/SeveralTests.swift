import SwiftUI
import Testing
@testable import chalkbrd

@Suite struct SeveralTests {
    private func box(_ r: CGRect) -> PadItem { PadItem(shape: .box(r, round: false), text: "", color: .green, isQuiet: false) }
    /// A meadow over the whole page, two trees, a drawing by hand and a photo.
    private func page() -> BoardPage {
        var p = BoardPage(steps: [Step(id: 1, name: "meadow", sketch: [box(CGRect(x: 0, y: 0.4, width: 1, height: 0.2))]), Step(id: 2, name: "tree", sketch: [box(CGRect(x: 0.2, y: 0.2, width: 0.1, height: 0.2))]), Step(id: 3, name: "bush", sketch: [box(CGRect(x: 0.5, y: 0.3, width: 0.1, height: 0.1))])])
        p.ink = [HandLine(ink: .red, points: [CGPoint(x: 0.35, y: 0.25), CGPoint(x: 0.45, y: 0.3), CGPoint(x: 0.4, y: 0.35)], sheet: UUID(), number: 1)]
        p.photos = [Photo(box: CGRect(x: 0.7, y: 0.1, width: 0.2, height: 0.1))]
        return p
    }
    private func box(_ p: BoardPage, _ id: LayerID) -> CGRect { p.layers.first { $0.id == id }!.box }
    private func near(_ a: CGRect, _ b: CGRect) -> Bool { abs(a.minX - b.minX) < 0.004 && abs(a.minY - b.minY) < 0.004 && abs(a.maxX - b.maxX) < 0.004 && abs(a.maxY - b.maxY) < 0.004 }

    @Test func aRectangleTakesWhatLiesInIt() {
        var p = page()
        let ink = LayerID.ink(p.ink![0].onSheet)
        #expect(Set(p.things(in: CGRect(x: 0.15, y: 0.15, width: 0.5, height: 0.3))) == [.step(2), .step(3), ink])
        #expect(p.things(in: CGRect(x: 0, y: 0, width: 1, height: 0.625)).count == 4 && !p.things(in: CGRect(x: 0, y: 0, width: 1, height: 0.625)).contains(.step(1)))
        // A tenth of the tree is enough, a hair of it is not.
        #expect(p.things(in: CGRect(x: 0.15, y: 0.15, width: 0.065, height: 0.2)) == [.step(2)] && p.things(in: CGRect(x: 0.15, y: 0.15, width: 0.053, height: 0.08)).isEmpty)
        // An arm that is stretched out: beside it, still in its box, there is nobody.
        var arm = PadItem(shape: .line([CGPoint(x: 0.6, y: 0.05), CGPoint(x: 0.9, y: 0.35)], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        arm.solid = true
        let q = BoardPage(steps: [Step(id: 1, name: "arm", sketch: [arm])])
        #expect(q.things(in: CGRect(x: 0.6, y: 0.25, width: 0.1, height: 0.1)).isEmpty && q.things(in: CGRect(x: 0.55, y: 0.02, width: 0.09, height: 0.08)) == [.step(1)])
        p.setHidden(.step(3), true)
        #expect(!p.things(in: CGRect(x: 0.15, y: 0.15, width: 0.5, height: 0.3)).contains(.step(3)))
    }
    /// They keep their places to each other, whatever is done to all of them.
    @Test func theyAreHandledAsOne() {
        let p = page(), all = [LayerID.step(2), .step(3), .ink(p.ink![0].onSheet), .photo(p.photos[0].id)], f = p.frame(all), c = f.middle
        var q = p
        q.transform(all, by: CGPoint(x: -0.05, y: 0.02), scale: 0.5)
        for id in all { let b = box(p, id), m = CGPoint(x: c.x - 0.05 + (b.midX - c.x) * 0.5, y: c.y + 0.02 + (b.midY - c.y) * 0.5); #expect(hypot(box(q, id).midX - m.x, box(q, id).midY - m.y) < 0.004) }
        q = p
        q.flip(all)
        for id in all { let b = box(p, id); #expect(near(box(q, id), CGRect(x: 2 * c.x - b.maxX, y: b.minY, width: b.width, height: b.height))) }
        q.flip(all)
        for id in all { #expect(near(box(q, id), box(p, id))) }
        let two = [LayerID.step(2), .step(3)], m = p.frame(two).middle
        q = p
        q.turn(two, by: .pi / 2)
        for id in two { let b = box(p, id).middle.turned(.pi / 2, about: m); #expect(hypot(box(q, id).midX - b.x, box(q, id).midY - b.y) < 0.001) }
        #expect(box(q, .step(1)) == box(p, .step(1)))
    }
    @Test func orderAmongThemStays() {
        let p = page(), ids = p.layers.map(\.id)
        func names(_ how: (inout BoardPage) -> Void) -> [LayerID] { var q = p; how(&q); return q.layers.map(\.id) }
        let two = [ids[1], ids[3]]
        #expect(names { $0.arrange(two) { _, n in n - 1 } } == [ids[0], ids[2], ids[4], ids[1], ids[3]])
        #expect(names { $0.arrange(two) { _, _ in 0 } } == [ids[1], ids[3], ids[0], ids[2], ids[4]])
        #expect(names { $0.arrange(two) { i, _ in i + 1 } } == [ids[0], ids[2], ids[1], ids[4], ids[3]])
        #expect(names { $0.arrange([ids[3], ids[4]]) { i, _ in i + 1 } } == ids)
        #expect(names { $0.arrange([ids[0], ids[1]]) { i, _ in i - 1 } } == ids)
    }
    @Test func pickedOneByOneAndTakenBackAtOnce() {
        let d = Desk3(), c = d.center
        c.change("draw") { b in let p = page(); (b.pages[0].steps, b.pages[0].ink) = (p.steps, p.ink) }
        let ink = LayerID.ink(c.page.ink![0].onSheet), before = c.page
        c.select(.step(2)); c.toggle(.step(3)); c.toggle(ink)
        #expect(c.isGroup && Set(c.chosen) == [.step(2), .step(3), ink] && c.meant(.step(3)).count == 3 && c.meant(.step(1)) == [.step(1)])
        // The first one goes, and another takes its place.
        c.toggle(.step(2))
        #expect(Set(c.chosen) == [.step(3), ink] && c.selected != nil)
        c.toggle(.step(2))
        c.moveChosen(by: CGPoint(x: 0.1, y: 0))
        #expect(c.page != before)
        c.undo()
        #expect(c.page.items == before.items && c.page.ink == before.ink)
        c.select([.step(2), .step(3)], adding: false); c.select([ink, .step(3)], adding: true)
        #expect(c.chosen.count == 3)
        // Said of all of them.
        #expect(c.testHanded("delete them"))
        #expect(c.page.layers.map(\.id) == [.step(1)] && c.selected == nil && !c.isGroup)
        c.undo()
        #expect(c.page.layers.count == 4)
        c.select([.step(2), .step(3)], adding: false); c.select(.step(3))
        #expect(!c.isGroup && c.chosen == [.step(3)])
        c.toggle(.step(2)); c.select(nil)
        #expect(c.chosen.isEmpty && !c.isGroup)
    }
    @Test func theAIIsToldOfAllOfThem() {
        var b = Board(); b.pages[0].steps = page().steps
        let told = BoardPrompt.input(b, current: b.pages[0].id, words: "make them red", isOpen: false, selected: .step(2), others: [.step(3)])
        #expect(told.contains("HAS PICKED 2 THINGS: step 2 \"tree\", step 3 \"bush\""))
        #expect(BoardPrompt.input(b, current: b.pages[0].id, words: "make it red", isOpen: false, selected: .step(2)).contains("HAS PICKED step 2 \"tree\":"))
    }
    /// At the edge all of them stop, not one after the other.
    @Test func theyStopAtTheEdgeTogether() {
        let p = page(), all = [LayerID.step(2), .photo(p.photos[0].id)]
        for (by, k) in [(CGPoint(x: 3, y: 0), 1.0), (CGPoint(x: -3, y: -3), 1), (CGPoint(x: 0.1, y: 0.4), 1.5), (.zero, 0.01)] {
            var q = p
            q.transform(all, by: by, scale: k)
            let a = box(p, all[0]), b = box(p, all[1]), a2 = box(q, all[0]), b2 = box(q, all[1]), s = a2.width / a.width
            #expect(abs((b2.midX - a2.midX) - (b.midX - a.midX) * s) < 0.001 && abs((b2.midY - a2.midY) - (b.midY - a.midY) * s) < 0.001 && abs(b2.width / b.width - s) < 0.001, "\(by) \(k)")
            for r in [a2, b2] { #expect(r.maxX > 0.029 && r.minX < 0.971 && r.maxY > 0.029 && r.minY < Pad.height - 0.029) }
        }
    }
    /// A train is as wide as a meadow and is no ground.
    @Test func wideThingsAreThings() {
        let p = BoardPage(steps: [Step(id: 1, name: "train", sketch: [box(CGRect(x: 0.04, y: 0.25, width: 0.9, height: 0.12))]), Step(id: 2, name: "meadow", sketch: [box(CGRect(x: 0, y: 0.45, width: 1, height: 0.18))])])
        #expect(!p.isGround(.step(1)) && p.isGround(.step(2)) && p.things(in: CGRect(x: 0, y: 0.2, width: 1, height: 0.42)) == [.step(1)])
    }
    @Test func aStoryIsNoWordAboutThem() {
        let d = Desk3(), c = d.center
        c.change("draw") { b in b.pages[0].steps = page().steps; b.pages[0].ink = [1, 2].map { n in HandLine(ink: .red, points: [CGPoint(x: 0.1 * Double(n), y: 0.1), CGPoint(x: 0.1 * Double(n) + 0.05, y: 0.15)], sheet: UUID(), number: n) } }
        let ink = c.page.sheets.map { LayerID.ink($0.id) }
        c.select(ink, adding: false)
        for words in ["then he goes home with his friend", "they walk to the forest", "delete my circle"] { #expect(!c.testHanded(words), "\(words)") }
        #expect(c.page.sheets.count == 2 && c.jobs.isEmpty)
        #expect(c.testHanded("make these two cats") && c.jobs.first?.spot.lines.count == 2)
        // Together with a tree the chalk is not changed, and one is told so.
        c.select([.step(2), ink[0]], adding: false)
        #expect(!c.testHanded("make them bigger") && c.notice?.contains("chalk") == true)
        // What is hidden is in no frame and is not deleted along.
        c.select([.step(2), .step(3), ink[0]], adding: false); c.hideLayer(.step(3), true)
        #expect(Set(c.chosen) == [.step(2), ink[0]])
    }
    /// A fish that was erased long ago leaves nothing on the page that moves, not even an empty picture for its eye.
    @Test func whatWasWipedHasNoPlaceOnTheStage() async throws {
        func eye(_ x: Double) -> PadItem { var i = box(CGRect(x: x, y: 0.3, width: 0.01, height: 0.01)); i.face = Face(kind: .eyes, pivot: CGPoint(x: x, y: 0.3)); return i }
        var wipe = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        wipe.erases = [0, 1]
        let p = BoardPage(steps: [Step(id: 1, name: "fish", sketch: [box(CGRect(x: 0.6, y: 0.28, width: 0.1, height: 0.05)), eye(0.63)]), Step(id: 2, name: "cat", sketch: [wipe, box(CGRect(x: 0.2, y: 0.28, width: 0.1, height: 0.1)), eye(0.23)])])
        let scene = try #require(await StageScene.make(p, film: nil, isLive: true, style: .chalk, width: 600, scale: 1, photo: { _ in nil }))
        #expect(!scene.owners.contains { $0.who == 1 } && scene.owners.contains { $0.who == 2 })
    }
}

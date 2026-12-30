import SwiftUI
import Testing
@testable import chalkbrd

@Suite struct ClipTests {
    private func box(_ r: CGRect, _ text: String = "") -> PadItem { PadItem(shape: .box(r, round: false), text: text, color: .green, isQuiet: false) }
    /// A shop with a sign and a door from a later step, whose first wall was wiped off; a ball somebody holds; a drawing by hand.
    private func page() -> BoardPage {
        var wipe = PadItem(shape: .line([.zero, .zero], tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false)
        wipe.erases = [0]
        var p = BoardPage(steps: [Step(id: 1, name: "shop", say: "A shop.", sketch: [box(CGRect(x: 0.1, y: 0.1, width: 0.3, height: 0.3)), box(CGRect(x: 0.2, y: 0.2, width: 0.2, height: 0.2)), box(CGRect(x: 0.25, y: 0.22, width: 0.1, height: 0.05), "OPEN")]),
                                  Step(id: 2, name: "door", sketch: [wipe, box(CGRect(x: 0.28, y: 0.3, width: 0.04, height: 0.1))], on: 1), Step(id: 3, name: "ball", sketch: [box(CGRect(x: 0.6, y: 0.3, width: 0.05, height: 0.05))], held: Grasp(by: 1, arms: [1], isBig: false, grip: .zero))])
        p.ink = [HandLine(ink: .red, points: [CGPoint(x: 0.7, y: 0.1), CGPoint(x: 0.8, y: 0.2)], sheet: UUID(), number: 1)]
        return p
    }
    @Test func aCopyIsWholeAndTheFirstStays() throws {
        var p = page(), n = 10
        let ink = LayerID.ink(p.ink![0].onSheet), before = p, c = p.clip([.step(1), .step(3), ink])
        #expect(try JSONDecoder().decode(Clip.self, from: JSONEncoder().encode(c)) == c)
        #expect(c.steps.map(\.sketch.count) == [2, 1, 1] && c.steps.allSatisfy { $0.say.isEmpty }, "what was wiped off is not copied")
        let by = p.aside(c), new = p.paste(c, by: by) { n += 1; return n }
        #expect(by == CGPoint(x: 0.03, y: 0.03) && new.count == 3 && Set(p.layers.map(\.id)).count == 6)
        // Both signs are there, although they lie nearly on each other.
        #expect(Array(p.layers.prefix(3)) == before.layers && p.layers.first { $0.id == new[0] }?.lines.count == 3)
        let a = before.layers[0].box, b = try #require(p.layers.first { $0.id == new[0] }).box
        #expect(abs(b.minX - a.minX - 0.03) < 1e-6 && abs(b.width - a.width) < 1e-6)
        // Who holds what is copied along with who holds it.
        #expect(p.steps.last?.held?.by == new[0].step && p.steps[4].on == new[0].step && p.sheets.count == 2 && p.sheets[1].lines[0].number == 2)
        // Once more, a little further; and on another page in the very same place.
        #expect(abs(p.aside(c).x - 0.06) < 1e-9 && BoardPage().aside(c) == .zero)
        var other = BoardPage()
        _ = other.paste(p.clip([.step(3)]), by: .zero) { 1 }
        let there = before.layers.first { $0.id == .step(3) }!.box, here = other.layers[0].box
        #expect(other.steps[0].held == nil && other.layers.count == 1 && hypot(here.midX - there.midX, here.midY - there.midY) < 1e-9 && abs(here.width - there.width) < 1e-9)
    }
    @Test func aSecondChartIsNoCorrection() throws {
        let chart = PadItem.all(["k": "chart", "kind": "bars", "box": [100, 100, 700, 500], "names": ["a", "b"], "unit": "$", "series": [["name": "", "values": [1, 2], "color": "blue"]]])
        var p = BoardPage(steps: [Step(id: 1, name: "chart", sketch: chart)])
        let all = p.layers[0].lines.count
        _ = p.paste(p.clip([.step(1)]), by: CGPoint(x: 0.03, y: 0.03)) { 2 }
        #expect(all > 3 && p.layers.map(\.lines.count) == [all, all])
    }
    /// The keys of every app, on the board.
    @Test func copiedCutAndTakenBack() {
        let d = Desk3(), c = d.center
        c.change("draw") { b in let p = page(); (b.pages[0].steps, b.pages[0].ink) = (p.steps, p.ink) }
        // The pen has drawn none of it in this test, and what is not seen yet is not picked.
        c.select(c.page.layers.map(\.id), adding: false)
        #expect(c.chosen.count == 3)
        let clip = c.clip(c.chosen), before = c.page
        #expect(c.paste(clip) && c.chosen.count == 3 && c.page.layers.count == 6 && Set(c.chosen).isDisjoint(with: before.layers.map(\.id)))
        // What is pasted is there at once, and no pen draws it.
        #expect(Set(c.chosen).isSubset(of: c.layers.map(\.id)))
        c.undo()
        #expect(c.page.layers == before.layers)
        c.select(c.page.layers.map(\.id), adding: false); c.remove(c.chosen)
        #expect(c.page.layers.isEmpty)
        #expect(c.paste(clip) && c.page.layers.count == 3)
        // An art has a language of its own.
        c.change("style") { $0.style = .comic }
        let n = c.page.layers.count
        #expect(!c.paste(clip) && c.page.layers.count == n && c.notice?.contains("only") == true)
    }
    /// The first of two charts is drawn anew: the copy stays.
    @Test func aCorrectedChartLeavesItsCopy() {
        func chart(_ x: Int) -> [PadItem] { PadItem.all(["k": "chart", "kind": "bars", "box": [x, 100, x + 300, 300], "names": ["a", "b"], "unit": "$", "series": [["name": "", "values": [1, 2], "color": "blue"]]]) }
        var p = BoardPage(steps: [Step(id: 1, name: "chart", sketch: chart(50))])
        _ = p.paste(p.clip([.step(1)]), by: CGPoint(x: 0.5, y: 0)) { 2 }
        p.steps.append(Step(id: 3, name: "chart", sketch: chart(50)))
        #expect(p.layers.map(\.id) == [.step(2), .step(3)])
    }
    @Test func aPastedThingHasASceneOfItsOwn() {
        var p = BoardPage(), n = 5
        p.tiles = []
        let at = Tile.box(2, 1).middle
        let c = BoardPage(steps: [Step(id: 1, name: "tree", sketch: [box(CGRect(x: at.x - 0.03, y: at.y - 0.03, width: 0.06, height: 0.06))])]).clip([.step(1)])
        _ = p.paste(c, by: .zero) { n += 1; return n }
        #expect(p.tiles?.map(\.at) == [[2, 1, 1, 1]] && p.steps[0].tile == p.tiles?.first?.id)
        _ = p.paste(c, by: CGPoint(x: 0.01, y: 0)) { n += 1; return n }
        #expect(p.tiles?.count == 1 && p.steps[1].tile == p.steps[0].tile)
    }
}

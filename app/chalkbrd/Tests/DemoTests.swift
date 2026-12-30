import SwiftUI
import Testing
@testable import chalkbrd

@Suite struct DemoTests {
    private static let page: BoardPage = {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Resources/Guide/demo.json")
        return try! JSONDecoder().decode(BoardPage.self, from: Data(contentsOf: file))
    }()
    private func ball(_ id: Int = 1) -> Step { Step(id: id, name: "ball", sketch: [PadItem(shape: .box(CGRect(x: 0.4, y: 0.3, width: 0.1, height: 0.1), round: true), text: "", color: .red, isQuiet: false)]) }
    private func desk() -> Desk3 { let d = Desk3(); d.center.demo = { Self.page }; d.center.updateDemo(); return d }

    /// All that it is to show is in it: limbs to pose, chalk to bring back, something that moves, and somebody who waves.
    @Test func itShowsWhatTheAppCan() throws {
        let p = Self.page, kid = try #require(p.layers.first { $0.name == "Happy kid" }), dragon = try #require(p.layers.first { $0.name == "Green dragon" })
        #expect(p.isDemo == true && p.isAlive && !p.title.isEmpty && kid.hasDrawing)
        #expect(Set(p.joints(kid.id).map(\.kind)) == [.arm, .leg, .head] && p.joints(dragon.id).contains { $0.kind == .wing } && p.joints(dragon.id).contains { $0.kind == .tail })
        #expect(p.film?.acts.first?.verb == .wave && p.beforeFilm?.layers.count == p.layers.count, "nobody is missing while the kid waves")
        // Nothing lies beside the page, and the tips cover nobody.
        for l in p.layers where l.name == "Tip" { #expect(l.box.minX > 0 && l.box.maxX < 1.04 && l.box.minY > 0); 
            // By what is drawn: beside a wing that is spread there is room for words.
            let words = l.lines.map { p.items[$0] }.filter { !$0.text.isEmpty }.map { BoardPage.room($0).insetBy(dx: 0.02, dy: 0.004) }
            for o in p.layers where !["Tip", "Meadow"].contains(o.name) { for i in o.lines { let there = BoardPage.seen(p.items[i], step: 0.01); #expect(!there.contains { q in words.contains { $0.contains(q) } }, "\(o.name)") } }
        }
    }
    @Test func itComesAfterTheInstructionsAndGoesWithTheFirstDrawing() {
        let d = desk(), c = d.center
        #expect(c.board.pages.map { $0.isDemo == true } == [false, true] && c.board.isEmpty && c.pageID == c.board.pages[0].id)
        c.change("draw") { $0.pages[0].steps = [ball()] }
        #expect(c.board.pages.count == 1 && !c.board.isEmpty)
        // Taken back, the board is a new one again.
        c.undo()
        #expect(c.board.pages.count == 2 && c.board.isEmpty)
        // An art is not drawn with these pens.
        c.setStyle(.comic)
        #expect(c.board.pages.count == 1)
        c.setStyle(.crayon)
        #expect(c.board.pages.count == 2)
        c.newBoard(.finePen)
        #expect(c.board.pages.contains { $0.isDemo == true })
    }
    /// The keys are held while the demo is open: a blank page, and the demo is there again when nothing was said.
    @Test func speakingBeginsOnABlankPage() {
        let d = desk(), c = d.center
        c.turn(to: c.board.pages[1].id)
        #expect(c.page.isDemo == true)
        c.listen(.held)
        #expect(c.page.isEmpty && c.board.pages.count == 1 && c.hearing == .held)
        c.stopListening("")
        #expect(c.page.isEmpty && c.board.pages.count == 2)
        c.turn(to: c.board.pages[1].id)
        c.ask("a red ball")
        #expect(c.page.isEmpty && !c.board.pages.contains { $0.isDemo == true })
        #expect(!BoardPrompt.input(c.board, current: c.pageID, words: "a red ball", isOpen: false).contains("dragon"), "the AI is told nothing of it")
    }
    /// One can play with it, and nothing of that is left behind.
    @Test func whatIsTriedOutIsForgotten() throws {
        let d = desk(), c = d.center
        c.turn(to: c.board.pages[1].id)
        let cat = try #require(c.page.layers.first { $0.name == "Brown dog" }), before = c.page
        c.select(cat.id); c.moveChosen(by: CGPoint(x: 0.1, y: 0))
        #expect(c.page.isDemo == true && c.page != before && c.canUndo && c.board.isEmpty)
        c.undo()
        #expect(c.page.items == before.items)
        c.moveChosen(by: CGPoint(x: 0.1, y: 0))
        c.listen(.held)
        #expect(!c.canUndo && c.board.pages.count == 1)
        let free = c.board.highest + 1
        c.change("draw") { $0.pages[0].steps = [ball(free)] }
        c.stopListening("")
        #expect(c.board.pages.count == 1)
        // Kept on purpose it is a page like any other.
        let e2 = desk(), e = e2.center
        e.duplicatePage(e.board.pages[1].id)
        #expect(e.board.pages.count == 2 && e.board.pages.allSatisfy { $0.isDemo != true } && !e.board.isEmpty)
        // Taken away it stays away, on this board.
        let f2 = desk(), f = f2.center
        f.deletePage(f.board.pages[1].id); f.updateDemo()
        #expect(f.board.pages.count == 1)
    }
    /// Undone on a new board and asked for again: the drawing comes back, with the demo in between.
    @Test func undoAndRedoGoPastIt() {
        let d = desk(), c = d.center
        c.change("draw") { $0.pages[0].steps = [ball()] }
        c.undo()
        #expect(c.board.pages.count == 2 && c.canRedo)
        c.listen(.held); c.stopListening("")
        #expect(c.canRedo)
        c.redo()
        #expect(c.board.pages.count == 1 && c.page.layers.map(\.name) == ["ball"])
        // Three tries on the demo, then one photo's worth of work: one step to take back.
        let e2 = desk(), e = e2.center
        e.turn(to: e.board.pages[1].id); e.select(e.page.layers.first { $0.name == "Brown dog" }?.id)
        for _ in 0..<3 { e.moveChosen(by: CGPoint(x: 0.01, y: 0)) }
        e.turn(to: e.board.pages[0].id)
        let id = e.pageID, free = e.board.highest + 1
        e.change("draw") { $0[id]?.steps = [ball(free)] }
        e.undo()
        #expect(e.board.isEmpty && !e.canUndo)
    }
    /// A new board is asked for while the demo is open and changed: a blank page, and the demo as it was.
    @Test func aNewBoardIsFresh() throws {
        let d = desk(), c = d.center
        c.turn(to: c.board.pages[1].id); c.filmEnds()
        let dog = try #require(c.page.layers.first { $0.name == "Brown dog" })
        c.select(dog.id); c.moveChosen(by: CGPoint(x: 0.2, y: 0))
        c.newBoard()
        #expect(c.page.isEmpty && c.board.pages.count == 2 && c.board.pages[1].layers.first { $0.id == dog.id } == dog)
        c.turn(to: c.board.pages[1].id); c.filmEnds()
        c.beginPainted(.soft)
        #expect(c.board.pages.count == 1 && c.page.isEmpty && c.board.style == .painted)
    }
    /// Asked for, taken back while the AI still thinks, and asked for once more: one demo at most, and nothing left to take back.
    @Test func thereIsNeverASecondOne() async {
        let d = desk(), c = d.center
        c.ask("a red ball")
        await d.asked(1)
        #expect(c.board.pages.count == 1)
        c.undo()
        #expect(c.board.pages.filter { $0.isDemo == true }.count == 1)
        c.redo()
        #expect(c.board.pages.filter { $0.isDemo == true }.count <= 1 && c.board.pages.count <= 2)
        let e2 = desk(), e = e2.center
        e.ask("a red ball")
        await e2.asked(1)
        e.stop()
        #expect(e.board.pages.count == 2 && !e.canUndo)
    }
}

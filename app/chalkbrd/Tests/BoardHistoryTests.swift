import CoreGraphics
import Foundation
import Testing

struct BoardHistoryTests {
    typealias K = BoardKit
    /// Draws one box more on a page.
    private func add(_ id: Int, _ b: inout Board, page: Int = 0, _ sketch: [PadItem]? = nil) { b.pages[page].steps.append(K.step(id, "s\(id)", sketch ?? [K.box(Double(id * 50), 100, Double(id * 50 + 40), 200)])) }

    @Test func undoAndRedoGoBackAndForth() {
        var b = Board(), h = History(), states = [b]
        for n in 1...3 { h.note(b, group: n, name: "n\(n)"); b.said.append(.init(text: "say \(n)")); add(n, &b); states.append(b) }
        for n in [2, 1, 0] { b = h.undo(b)!; #expect(b.pages == states[n].pages) }
        #expect(!h.canUndo && h.undo(b) == nil)
        #expect(b.said.count == 3 && b.said.allSatisfy(\.isBack))
        for n in 1...3 { b = h.redo(b, group: 10 + n)!; #expect(b.pages == states[n].pages); #expect(b.said.map(\.isBack) == [false, n < 2, n < 3]) }
        #expect(!h.canRedo && h.redo(b, group: 20) == nil)
        b = h.undo(b)!
        #expect(b.pages == states[2].pages)
    }
    @Test func oneGroupIsOneUndo() {
        var b = Board(), h = History()
        let empty = b.pages
        for n in 1...4 { h.note(b, group: 7, clears: false); add(n, &b) }
        #expect(h.past.count == 1)
        #expect(h.undo(b)?.pages == empty)
    }
    @Test func onlyWhatThePersonDoesClearsRedo() {
        var b = Board(), h = History()
        h.note(b, group: 1); add(1, &b)
        b = h.undo(b)!
        h.note(b, group: 2, clears: false)
        #expect(h.canRedo)
        h.note(b, group: 3)
        #expect(!h.canRedo)
    }
    @Test func whatCameToNothingIsForgotten() {
        var b = Board(), h = History()
        h.note(b, group: 1)
        h.forget(2, ifSame: b)
        #expect(h.canUndo)
        h.forget(1, ifSame: b)
        #expect(!h.canUndo)
        h.note(b, group: 3); add(1, &b)
        h.forget(3, ifSame: b)
        #expect(h.canUndo)
    }
    @Test func onlySoMuchIsKept() {
        var b = Board(), h = History()
        for n in 1...60 { h.note(b, group: n); add(n, &b) }
        #expect(h.past.count == History.most && h.past.last?.group == 60)
        #expect(h.short(5).past.map(\.group) == Array(56...60))
    }
    @Test func theTitleOfTheBoardOutlivesAnUndo() {
        var b = Board(), h = History()
        h.note(b, group: 1); add(1, &b); (b.title, b.topic) = ("The dragon", "Fairy tales")
        #expect(h.undo(b)?.title == "The dragon")
    }

    // MARK: Redo after something else was drawn

    /// Step 1 is there. Step 2, which moves it, is undone; step 3 is drawn meanwhile.
    @Test func redoBringsAStepBackBehindWhatCameSince() {
        var b = Board(), h = History()
        add(1, &b)
        h.note(b, group: 1)
        add(2, &b, [K.box(500, 300, 600, 400)] + b.pages[0].changed(K.stroke(#"{"k":"move","steps":[1],"items":[],"by":[0,100]}"#), known: 1))
        b = h.undo(b)!
        h.note(b, group: 2, clears: false)
        add(3, &b, [K.box(700, 300, 800, 400), K.box(820, 300, 900, 400)])
        b = h.redo(b, group: 3)!
        #expect(b.pages[0].steps.map(\.id) == [1, 3, 2])
        // Step 1 is moved, and nothing that came since is wiped off.
        #expect(b.pages[0].lines == [[5], [1, 2], [3]])
        b = h.undo(b)!
        #expect(b.pages[0].steps.map(\.id) == [1, 3])
    }
    @Test func numbersInsideAStepThatComesBackGoAlong() {
        var b = Board(), h = History()
        h.note(b, group: 1)
        add(1, &b)
        add(2, &b, b.pages[0].changed(K.stroke(#"{"k":"recolor","steps":[1],"items":[],"color":"red"}"#), known: 1))
        b = h.undo(b)!
        h.note(b, group: 2, clears: false)
        add(3, &b)
        b = h.redo(b, group: 3)!
        #expect(b.pages[0].lines == [[0], [3], []])
        #expect(b.pages[0].items[3].color == .red)
    }
    @Test func twoRedosInARowBringBothBack() {
        var b = Board(), h = History()
        for n in 1...2 { h.note(b, group: n); add(n, &b) }
        b = h.undo(b)!; b = h.undo(b)!
        h.note(b, group: 5, clears: false); add(5, &b)
        b = h.redo(b, group: 6)!; b = h.redo(b, group: 7)!
        #expect(b.pages[0].steps.map(\.id) == [5, 1, 2])
    }
    @Test func pagesAndPhotosComeBackButNotWhatWasThrownAwaySince() {
        var b = Board(), h = History()
        h.note(b, group: 1)
        let photo = Photo(box: CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.2))
        b.pages[0].photos = [photo]
        b.pages.append(BoardPage(title: "Two", steps: [K.step(1, "x", [K.box(1, 100, 50, 200)])]))
        let two = b.pages[1].id
        b = h.undo(b)!
        h.note(b, group: 2, clears: false); add(3, &b)
        let back = h.redo(b, group: 3)!
        #expect(back.pages.map(\.id) == [b.pages[0].id, two] && back.pages[0].photos == [photo] && back.pages[0].steps.map(\.id) == [3])

        // A page that was there before and is gone now stays gone.
        var gone = back
        gone.pages.removeLast()
        var after = back
        after.pages[1].steps.append(K.step(9, "y", [K.box(1, 300, 50, 400)]))
        #expect(gone.adding(after, notIn: back).pages.count == 1)
    }
    @Test func aSceneThatComesBackHasItsTile() {
        var b = Board(), h = History()
        b.pages[0].tiles = [K.tile(1, [1, 1, 1, 1])]
        b.pages[0].steps = [K.step(1, "a", [K.box(50, 100, 100, 200)], tile: 1)]
        h.note(b, group: 1)
        b.pages[0].tiles!.append(K.tile(2, [2, 1, 1, 1]))
        b.pages[0].steps.append(K.step(2, "b", [K.box(400, 100, 450, 200)], tile: 2))
        b = h.undo(b)!
        h.note(b, group: 2, clears: false)
        b.pages[0].steps.append(K.step(3, "c", [K.box(120, 100, 150, 200)], tile: 1))
        b = h.redo(b, group: 3)!
        #expect(b.pages[0].steps.map(\.id) == [1, 3, 2])
        #expect(b.pages[0].tiles?.map(\.id) == [1, 2])
    }
    @Test func theTitleOfAPageComesBackWithItsSteps() {
        var b = Board(), h = History()
        b.pages.append(BoardPage())
        h.note(b, group: 1)
        add(1, &b); b.pages[0].title = "The castle"
        b = h.undo(b)!
        h.note(b, group: 2, clears: false); add(2, &b, page: 1)
        #expect(h.redo(b, group: 3)?.pages[0].title == "The castle")
    }
    @Test func aStyleComesBackAlsoWhenSomethingWasDrawnSince() {
        var b = Board(), h = History()
        h.note(b, group: 1); b.style = .crayon
        b = h.undo(b)!
        #expect(b.style == .finePen)
        h.note(b, group: 2, clears: false); add(1, &b)
        #expect(h.redo(b, group: 3)?.style == .crayon)
    }
    @Test func aBoardIsTheSameAfterSaving() throws {
        var b = Board(), h = History()
        h.note(b, group: 1); add(1, &b)
        b.pages[0].steps.append(K.step(2, "", b.pages[0].changed(K.stroke(#"{"k":"move","steps":[1],"items":[],"by":[50,0]}"#), known: 1)))
        b.pages[0].tiles = [K.tile(1, [1, 1, 2, 1])]
        #expect(try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(b)) == b)
        #expect(try JSONDecoder().decode(History.self, from: JSONEncoder().encode(h)) == h)
    }
}

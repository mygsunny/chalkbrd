import CoreGraphics
import Foundation
import Testing

/// The storyboard: scenes in tiles.
struct BoardStoryTests {
    typealias K = BoardKit
    private func story(_ tiles: [[Int]] = []) -> Board {
        var p = BoardPage()
        p.tiles = tiles.enumerated().map { K.tile($0.offset + 1, $0.element) }
        p.steps = p.tiles!.map { t in K.step(t.id, "s\(t.id)", [PadItem(shape: .box(t.box.insetBy(dx: 0.05, dy: 0.05), round: false), text: "", color: .blue, isQuiet: false)], tile: t.id) }
        return K.board(p)
    }
    private let six = [[1, 1, 1, 1], [2, 1, 1, 1], [3, 1, 1, 1], [1, 2, 1, 1], [2, 2, 1, 1], [3, 2, 1, 1]]

    @Test func eachSceneTakesItsTiles() {
        let page = K.feed(K.answer(
            K.mark(page: 1, tile: 1, at: [1, 1, 2, 1], name: "a", K.b(50, 100, 600, 300)),
            K.mark(page: 1, tile: 1, name: "b", K.b(100, 120, 200, 200)),
            K.mark(page: 1, tile: 2, at: [2, 1, 1, 1], name: "c", K.b(700, 100, 900, 300))), to: story(), chunk: 5).board.pages[0]
        #expect(page.steps.map(\.tile) == [1, 1, 2])
        #expect(page.tiles?.count == 2 && page.tiles?[0].at == [1, 1, 2, 1])
        // Its wish was taken, so it lies elsewhere.
        #expect(page.tiles.map { $0[0].cells.isDisjoint(with: $0[1].cells) } == true)
    }
    @Test func aSceneGrowsWithAllThatIsOnIt() throws {
        let board = story([[1, 1, 1, 1], [3, 1, 1, 1]])
        let page = K.feed(K.answer(K.mark(page: 1, tile: 1, at: [1, 1, 2, 2])), to: board).board.pages[0]
        #expect(page.tiles?[0].at == [1, 1, 2, 2] && page.tiles?[1].at == [3, 1, 1, 1])
        let n = try #require(page.lines[0].first), old = board.pages[0].items[0].bounds
        #expect(page.lines[0].count == 1 && page.items[n].bounds.width > old.width * 1.5)
        #expect(Tile.box(1, 1, 2, 2).contains(page.items[n].bounds))
        #expect(page.items[page.lines[1][0]] == board.pages[0].items[1])
    }
    @Test func aSceneInTheWayMovesToAFreeTile() {
        let board = story([[1, 1, 1, 1], [2, 1, 1, 1]])
        let page = K.feed(K.answer(K.mark(page: 1, tile: 1, at: [1, 1, 2, 1], name: "x", K.b(60, 100, 90, 130))), to: board).board.pages[0]
        #expect(page.tiles?.map(\.at) == [[1, 1, 2, 1], [3, 1, 1, 1]])
        #expect(page.steps.count == 3 && page.lines.allSatisfy { !$0.isEmpty })
    }
    /// The scene takes more room and something new is drawn on it at once: what is new is meant for where it is written.
    @Test func whatIsNewInAGrowingSceneIsDrawnOnceAndWhereItIsWritten() {
        let json = K.answer(K.mark(page: 1, tile: 1, at: [1, 1, 2, 2], name: "tree", K.b(400, 300, 450, 400, "green"), K.b(500, 300, 550, 400, "green")))
        let board = story([[1, 1, 1, 1]]), whole = K.feed(json, to: board).board, slow = K.feed(json, to: board, chunk: 1).board
        #expect(K.seen(whole.pages[0]).filter { $0.color == .green }.map { Int(($0.bounds.minX * 1000).rounded()) } == [400, 500])
        #expect(K.seen(slow.pages[0]).filter { $0.color == .green }.map { Int(($0.bounds.minX * 1000).rounded()) } == [400, 500])
        #expect(K.plain(slow) == K.plain(whole))
    }
    @Test func changesInAGrowingSceneMeanItsNewPlace() throws {
        let page = K.feed(K.answer(K.mark(page: 1, tile: 1, at: [1, 1, 2, 2], #"{"k":"recolor","steps":[1],"items":[],"color":"red"}"#)), to: story([[1, 1, 1, 1]])).board.pages[0]
        #expect(page.lines[0].count == 1)
        let it = page.items[try #require(page.lines[0].first)]
        #expect(it.color == .red && it.bounds.width > 0.3)
    }
    @Test func roomCanBeMadeAndTakenInOneAnswer() {
        let page = K.feed(K.answer(
            K.mark(page: 1, tile: 1, at: [1, 1, 1, 1]),
            K.mark(page: 1, tile: 2, at: [2, 1, 2, 2], name: "dragon", K.b(400, 100, 900, 500, "green"))), to: story([[1, 1, 3, 2]]), chunk: 8).board.pages[0]
        #expect(page.tiles?.map(\.at) == [[1, 1, 1, 1], [2, 1, 2, 2]])
        #expect(Tile.box(1, 1).insetBy(dx: -0.001, dy: -0.001).contains(page.items[page.lines[0][0]].bounds))
    }

    // MARK: A full page

    @Test func aFullPageGoesOnToTheNextOne() {
        let out = K.feed(K.answer(K.mark(page: 1, tile: 7, at: [1, 1, 1, 1], name: "new", K.b(60, 100, 200, 200))), to: story(six))
        #expect(out.board.pages.count == 2 && out.board.pages[0] == story(six).pages[0].with(out.board.pages[0].id))
        #expect(out.board.pages[1].tiles?.map(\.id) == [7] && out.board.pages[1].steps.map(\.tile) == [7])
    }
    @Test func aFullPageGoesOnToOneNextPageWhileItIsWritten() {
        let json = K.answer(K.mark(page: 1, tile: 7, at: [1, 1, 1, 1], name: "new", K.b(60, 100, 200, 200), K.b(70, 110, 90, 130), K.b(100, 110, 120, 130)))
        let pages = K.feed(json, to: story(six), chunk: 1).board.pages
        #expect(pages.count == 2)
        #expect(pages.last?.steps.first?.sketch.count == 3)
    }
    @Test func theScenesAfterAFullPageShareTheNextOne() {
        let pages = K.feed(K.answer(
            K.mark(page: 1, tile: 7, at: [1, 1, 1, 1], name: "a", K.b(60, 100, 200, 200)),
            K.mark(page: 1, tile: 7, name: "b", K.b(60, 220, 200, 250)),
            K.mark(page: 1, tile: 8, at: [2, 1, 1, 1], name: "c", K.b(400, 100, 500, 200))), to: story(six)).board.pages
        #expect(pages.count == 2)
        #expect(pages[1].tiles?.map(\.id) == [7, 8] && pages[1].steps.map(\.name) == ["a", "b", "c"])
    }
    @Test func aNewPageOfAStoryboardIsOneToo() {
        let page = K.feed(K.answer(K.mark(page: 2, tile: 7, at: [2, 2, 2, 1], title: "Chapter 2", K.b(400, 400, 700, 500))), to: story(six), chunk: 3).board.pages[1]
        #expect(page.tiles?.map(\.at) == [[2, 2, 2, 1]] && page.title == "Chapter 2")
        #expect(K.feed(K.answer(K.mark(page: 2, tile: 1, at: [1, 1, 1, 1], K.b(400, 400, 700, 500))), to: Board()).board.pages.allSatisfy { !$0.isStoryboard && $0.steps.allSatisfy { $0.tile == nil } })
    }
    /// Counted from nothing, or beside the grid: the scene still needs a tile, or the next one is drawn over it.
    @Test(arguments: [[0, 0, 1, 1], [4, 1, 1, 1], [1, 1, 0, 0], [2, 1]]) func aSceneWithAPlaceThatIsNoneStillGetsATile(_ at: [Int]) {
        let page = K.feed(K.answer(K.mark(page: 1, tile: 2, at: at, K.b(400, 100, 500, 200))), to: story([[1, 1, 1, 1]])).board.pages[0]
        #expect(page.steps.last?.tile == 2)
        #expect(page.tiles?.map(\.id) == [1, 2])
        #expect(page.tiles.map { $0.count == 2 && $0[0].cells.isDisjoint(with: $0[1].cells) } == true)
    }

    // MARK: Night

    @Test func nightStaysInItsTile() {
        let night = K.feed(K.answer(
            K.mark(page: 1, tile: 2, at: [2, 1, 1, 1], name: "moon", #"{"k":"paper","to":"night"}"#, K.b(400, 100, 450, 150, "strong yellow"), K.b(500, 100, 550, 150, "strong ink"))), to: story([[1, 1, 1, 1]]), chunk: 2).board
        let page = night.pages[0]
        #expect(page.tiles?.map(\.paper) == [nil, .night] && page.paper == .light)
        #expect(!page.items.contains { $0.paper != nil })
        #expect(page.papers(.finePen) == [page.steps[1].id: .night])
        #expect(page.steps[1].sketch.last?.inkedOn == .night)
        // It takes the night along when it grows, and "light" makes it day again.
        let grown = K.feed(K.answer(K.mark(page: 1, tile: 2, at: [2, 1, 2, 2])), to: night).board
        #expect(grown.pages[0].tiles?[1].paper == .night)
        #expect(K.feed(K.answer(K.mark(page: 1, tile: 2, #"{"k":"paper","to":"light"}"#)), to: grown).board.pages[0].tiles?[1].paper == nil)
    }
    @Test func onAWholePageNightIsThePaper() {
        let page = K.feed(K.answer(K.mark(page: 1, #"{"k":"paper","to":"night"}"#, K.b(400, 100, 450, 150, "strong ink"))), to: Board()).board.pages[0]
        #expect(page.paper == .night && page.items.last?.inkedOn == .night)
    }
}

private extension BoardPage {
    func with(_ id: UUID) -> BoardPage { var out = self; out.id = id; return out }
}

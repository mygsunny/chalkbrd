import CoreGraphics
import Foundation
import Testing

struct BoardReplyTests {
    typealias K = BoardKit
    private let castle = BoardPage(title: "The castle", steps: [
        BoardKit.step(1, "castle", [BoardKit.box(100, 200, 400, 500, .blue, solid: true), BoardKit.line([150, 250, 200, 250])]),
        BoardKit.step(2, "sun", [BoardKit.box(800, 80, 900, 180, .yellow, solid: true)]),
    ])

    // MARK: Stroke by stroke

    @Test func theSameBoardComesOutHoweverTheAnswerIsCut() {
        let json = K.answer(
            K.mark(page: 1, name: "boat", say: "A boat comes.", K.l(500, 500, 600, 560, 700, 500, f: "cs", c: "red"), K.l(600, 500, 600, 400), K.b(560, 420, 600, 480, "strong orange")),
            K.mark(page: 1, name: "sun", #"{"k":"erase","steps":[2],"items":[]}"#, K.b(700, 80, 800, 180, "yellow")),
            K.mark(page: 2, title: "The sea", name: "sea", K.b(0, 300, 1000, 625, "blue"), #"{"k":"hatch","p":[],"gap":20,"f":"-","c":"blue"}"#),
            K.mark(page: 2, name: "boat", #"{"k":"carry","page":1,"steps":[3],"by":[-100,0],"size":80}"#))
        let board = K.board(castle), whole = K.feed(json, to: board)
        #expect(whole.board.pages.count == 2 && whole.board.pages[0].steps.count == 4 && whole.board.pages[1].steps.count == 2)
        for chunk in [1, 2, 3, 7, 16, 50, 200] { #expect(K.plain(K.feed(json, to: board, chunk: chunk).board) == K.plain(whole.board), "\(chunk) letters at a time") }
    }
    @Test func whatIsDrawnOfAStepStaysAsItIs() {
        let json = K.answer(K.mark(name: "house", say: "Here it is.", K.b(100, 200, 400, 500, "blue"), K.b(200, 300, 250, 360), K.l(100, 200, 250, 100, 400, 200, f: "c", c: "red"), K.l(120, 520, 380, 520)))
        let board = Board()
        var reader = PartialObject(), reply = Reply(board, current: board.pages[0].id), b = board, last: [PadItem] = [], id = 0, news: [Bool] = [], sizes: [Int] = []
        for c in json {
            var events: [Reply.Event] = []
            for p in reader.push(String(c)) { events += reply.take(p, &b, next: { id += 1; return id }) }
            if let p = reader.unfinished() { events += reply.take(unfinished: p, &b, next: { id += 1; return id }) }
            for case .drawn(_, let step, let isNew) in events { #expect(step == 1); news.append(isNew) }
            let now = b.pages[0].items
            #expect(Array(now.prefix(last.count)) == last)
            if now.count != last.count { sizes.append(now.count) }
            last = now
        }
        #expect(sizes == [1, 2, 3, 4])
        #expect(news.first == true && !news.dropFirst().contains(true))
        #expect(b.pages[0].steps.count == 1 && b.pages[0].steps[0].say == "Here it is." && reply.steps == 1)
    }
    /// Shading for the shape of the step before: it must not vanish when the next stroke comes.
    @Test func shadingOfTheShapeBeforeStaysWhileItsStepIsWritten() {
        let json = K.answer(K.mark(name: "shade", #"{"k":"hatch","p":[],"gap":12,"f":"shade","c":"gray"}"#, K.l(820, 200, 880, 200)))
        let board = K.board(castle), whole = K.feed(json, to: board)
        #expect(whole.board.pages[0].steps.last?.sketch.count == 2)
        #expect(K.plain(K.feed(json, to: board, chunk: 1).board) == K.plain(whole.board))
    }
    @Test func aStepThatWipesOffWaitsUntilItIsWhole() {
        let json = K.answer(K.mark(page: 1, name: "sun", #"{"k":"erase","steps":[2],"items":[]}"#, K.b(600, 80, 700, 180, "yellow")))
        let cut = String(json.prefix(json.count - 40))
        #expect(K.feed(cut, to: K.board(castle), chunk: 1).board.pages[0] == castle)
    }

    // MARK: An answer that breaks off

    private func broken(_ json: String, _ board: Board) -> (board: Board, reply: Reply) {
        var out = K.feed(json, to: board, chunk: 1)
        out.reply.dropOpen(&out.board)
        return (out.board, out.reply)
    }
    private func half(_ whole: String, before: String) -> String { String(whole[..<whole.range(of: before)!.lowerBound]) }
    @Test func halfAStepGoesAndWholeOnesStay() {
        let json = half(K.answer(K.mark(name: "a", K.b(500, 300, 600, 400)), K.mark(name: "b", K.b(600, 300, 700, 400), K.b(1, 300, 7, 400))), before: K.b(1, 300, 7, 400))
        #expect(K.feed(json, to: K.board(castle), chunk: 1).board.pages[0].steps.map(\.name) == ["castle", "sun", "a", "b"])
        #expect(broken(json, K.board(castle)).board.pages[0].steps.map(\.name) == ["castle", "sun", "a"])
    }
    /// The app asks once more when nothing came of an answer, and goes by this number.
    @Test func aStepThatWasDroppedIsNotCounted() {
        let json = half(K.answer(K.mark(name: "b", K.b(600, 300, 700, 400), K.b(1, 300, 7, 400))), before: K.b(1, 300, 7, 400))
        let out = broken(json, K.board(castle))
        #expect(out.board.pages[0] == castle)
        #expect(out.reply.steps == 0)
    }
    @Test func aSceneThatWasDroppedLeavesItsTileFree() {
        var page = BoardPage()
        page.tiles = []
        let json = half(K.answer(K.mark(page: 1, tile: 1, at: [1, 1, 1, 1], name: "b", K.b(60, 100, 200, 200), K.b(1, 300, 7, 400))), before: K.b(1, 300, 7, 400))
        #expect(broken(json, K.board(page)).board.pages[0].tiles == [])
    }
    @Test func aPageThatWasBegunForADroppedStepGoesToo() {
        let json = half(K.answer(K.mark(page: 2, title: "New", name: "b", K.b(60, 100, 200, 200), K.b(1, 300, 7, 400))), before: K.b(1, 300, 7, 400))
        #expect(broken(json, K.board(castle)).board.pages.count == 1)
    }

    // MARK: Pages

    @Test func anEmptyPageIsUsedFirst() {
        let out = K.feed(K.answer(K.mark(page: 1, title: "Sea", K.b(1, 300, 900, 400)), K.mark(page: 0, title: "", K.b(1, 100, 50, 200))), to: Board())
        #expect(out.board.pages.count == 1 && out.board.pages[0].title == "Sea" && out.board.pages[0].steps.count == 2)
        #expect(!out.events.contains { if case .made = $0 { true } else { false } })
    }
    @Test func aNumberPastTheEndIsTheNextPage() {
        let out = K.feed(K.answer(K.mark(page: 9, title: "Sea", K.b(1, 300, 900, 400)), K.mark(page: 9, K.b(1, 100, 50, 200)), K.mark(page: 10, title: "Hill", K.b(1, 100, 50, 200)), K.mark(page: 1, K.b(500, 300, 600, 400))), to: K.board(castle, BoardPage(title: "Two")), chunk: 5)
        #expect(out.board.pages.map(\.title) == ["The castle", "Two", "Sea", "Hill"])
        #expect(out.board.pages.map(\.steps.count) == [3, 0, 2, 1])
        #expect(out.events.count { if case .made = $0 { true } else { false } } == 2)
    }
    @Test func aPageKeepsItsTitleUntilAWholeStepChangesIt() {
        #expect(K.feed(K.answer(K.mark(page: 1, title: "", K.b(500, 300, 600, 400))), to: K.board(castle)).board.pages[0].title == "The castle")
        #expect(K.feed(K.answer(K.mark(page: 1, title: "The ruin", K.b(500, 300, 600, 400))), to: K.board(castle)).board.pages[0].title == "The ruin")
    }
    @Test func aPageThrownAwayMeanwhileDoesNotComeBack() {
        let board = K.board(castle, BoardPage())
        var reply = Reply(board, current: board.pages[1].id), b = board
        b.pages.remove(at: 0)
        let piece = PartialObject.Piece(key: "marks", json: K.mark(page: 1, K.b(500, 300, 600, 400)), index: 0)
        #expect(reply.take(piece, &b, next: { 9 }).isEmpty)
        #expect(b.pages.count == 1 && b.pages[0].isEmpty)
        // Its numbers are those of the time of asking.
        #expect(!reply.take(.init(key: "marks", json: K.mark(page: 2, K.b(500, 300, 600, 400)), index: 1), &b, next: { 9 }).isEmpty)
        #expect(b.pages[0].steps.count == 1)
    }
    @Test func aPageIsOnlyBegunWhenThereIsSomethingToDraw() {
        #expect(K.feed(K.answer(K.mark(page: 2, title: "Empty")), to: K.board(castle)).board.pages.count == 1)
        #expect(K.feed(K.answer(K.mark(page: 2, title: "Empty", #"{"k":"l","p":[1],"f":"o","c":"ink"}"#)), to: K.board(castle)).board.pages.count == 1)
        // There is nothing yet that could be wiped off.
        #expect(K.feed(K.answer(K.mark(page: 2, title: "", #"{"k":"erase","steps":[1],"items":[]}"#)), to: K.board(castle)).board.pages.count == 1)
    }

    // MARK: Carry and change

    @Test func carriesFromAnOldPageAndFromOneOfTheSameAnswer() {
        let out = K.feed(K.answer(
            K.mark(page: 2, title: "Sea", name: "castle", #"{"k":"carry","page":1,"steps":[1],"by":[100,0],"size":100}"#),
            K.mark(page: 2, name: "fish", K.b(600, 300, 700, 350, "orange")),
            K.mark(page: 3, title: "Deep", name: "fish", #"{"k":"carry","page":2,"steps":[2],"by":[-300,50],"size":200}"#)), to: K.board(castle), chunk: 4).board
        #expect(out.pages.count == 3 && out.pages[0] == castle)
        #expect(out.pages[1].steps[0].sketch.count == 2)
        #expect(K.near(out.pages[1].items[0].bounds, CGRect(x: 0.2, y: 0.2, width: 0.3, height: 0.3)))
        #expect(out.pages[2].items.count == 1 && out.pages[2].items[0].color == .orange)
        #expect(K.near(out.pages[2].items[0].bounds, CGRect(x: 0.25, y: 0.325, width: 0.2, height: 0.1)))
    }
    @Test func changesGoByTheNumbersOfTheTimeOfAsking() {
        let out = K.feed(K.answer(
            K.mark(page: 1, name: "tree", K.b(500, 300, 600, 400, "green"), K.b(620, 300, 680, 400, "green")),
            K.mark(page: 1, #"{"k":"erase","steps":[2],"items":[]}"#),
            K.mark(page: 1, #"{"k":"recolor","steps":[],"items":[0],"color":"red"}"#),
            K.mark(page: 1, #"{"k":"move","steps":[1],"items":[],"by":[0,50]}"#)), to: K.board(castle), chunk: 9).board.pages[0]
        #expect(out.lines[1].isEmpty)
        #expect(out.lines[2].count == 2 && out.lines[2].allSatisfy { out.items[$0].color == .green })
        let body = out.items[out.lines[0][0]]
        #expect(out.lines[0].count == 2 && body.color == .red && K.near(body.bounds, CGRect(x: 0.1, y: 0.25, width: 0.3, height: 0.3)))
    }
    @Test func aFullPageCanStillBeChanged() {
        var page = castle
        page.steps.append(K.step(3, "lots", (0..<257).map { K.line([Double($0 * 3), 520, Double($0 * 3 + 2), 600]) }))
        #expect(page.items.count == Reply.most)
        let out = K.feed(K.answer(K.mark(page: 1, #"{"k":"erase","steps":[2],"items":[]}"#)), to: K.board(page)).board.pages[0]
        #expect(out.lines[1].isEmpty)
    }

    // MARK: Commands

    @Test(arguments: [("undo", Words.Command.undo), ("redo", .redo), ("next", .next), ("previous", .previous), ("board", .newBoard), ("stop", .stop)]) func anActIsACommandAndDrawsNothing(_ act: String, _ command: Words.Command) {
        let out = K.feed(#"{"act":"\#(act)","to":0,"marks":[\#(K.mark(K.b(1, 100, 90, 200)))],"title":"","topic":""}"#, to: K.board(castle), chunk: 6)
        #expect(out.events == [.command(command)] && out.board.pages == [castle])
    }
    @Test func turnsToThePageThatWasNamed() {
        #expect(K.feed(#"{"act":"page","to":3,"marks":[]}"#, to: Board()).events == [.command(.page(3))])
        #expect(K.feed(#"{"act":"page","to":0,"marks":[]}"#, to: Board()).events.isEmpty)
        #expect(K.feed(#"{"act":"draw","to":3,"marks":[]}"#, to: Board()).events.isEmpty)
        let none = K.feed(#"{"act":"nothing","to":0,"marks":[]}"#, to: Board())
        #expect(none.events == [.nothing] && none.reply.act == .nothing)
    }
    @Test func theBoardKeepsItsFirstTitle() {
        let first = K.feed(#"{"act":"draw","marks":[],"title":"The dragon","topic":"Tales"}"#, to: Board()).board
        let second = K.feed(#"{"act":"draw","marks":[],"title":"Another","topic":"Cars"}"#, to: first).board
        #expect(second.title == "The dragon" && second.topic == "Tales")
    }

    // MARK: Garbage

    @Test func garbageDrawsNothingAndNeverFails() {
        let draws = [#""x""#, "null", "[1,2]", "{}", #"{"k":7}"#, #"{"k":"zebra","p":[1,2,3,4]}"#, #"{"k":"b","p":["a","b","c","d"],"f":"rect"}"#, #"{"k":"b","p":[1,2,3]}"#, #"{"k":"l","p":[5,5,5,5],"f":"o"}"#, #"{"k":"l","p":{},"f":3}"#, #"{"k":"rows","p":[],"n":[],"f":"dash"}"#, #"{"k":"hatch","p":[1,2],"gap":-4,"f":"x"}"#, #"{"k":"scatter","p":[0,100,500,500],"n":1e30,"size":"big","f":"star"}"#, #"{"k":"chart","kind":"bars","box":[],"names":[],"series":[]}"#, #"{"k":"carry","page":77,"steps":[1],"by":[0,0],"size":100}"#, #"{"k":"carry","page":1,"steps":[-5,1e300,99],"by":[1],"size":-1}"#, #"{"k":"move","steps":[1],"items":[],"by":[]}"#, #"{"k":"recolor","steps":[1],"items":[],"color":"plaid"}"#, #"{"k":"erase","steps":[99,-3,1e18],"items":[4000]}"#, #"{"k":"paper","to":"board"}"#]
        for d in draws { #expect(K.feed(K.answer(K.mark(page: 1, name: "x", d)), to: K.board(castle), chunk: 3).board.pages == [castle], "\(d)") }
        for json in [#"{"act":5,"to":"x","marks":[1,"two",null,[3]],"title":7,"topic":[]}"#, #"{"act":"draw","marks":{"page":1}}"#, #"{"marks":[{"page":"one","draw":"no"}]}"#, "I am sorry, but", "{\"act\":\"draw\",\"marks\":[{\"page\":1,\"draw\":[{\"k\":\"b\""] {
            #expect(K.feed(json, to: K.board(castle), chunk: 3).board.pages == [castle], "\(json)")
        }
    }
    @Test func wildPlacesAreKeptOnThePage() {
        let page = K.feed(K.answer(K.mark(page: 1, K.b(-5000, -5000, 99999, 99999), #"{"k":"l","p":[1e30,-1e30,100,100,50],"f":"o","c":"ink"}"#)), to: Board()).board.pages[0]
        #expect(page.items.count == 2)
        for i in page.items { #expect(CGRect(x: 0, y: 0, width: 1, height: Pad.height).insetBy(dx: -0.001, dy: -0.001).contains(i.bounds)) }
    }
    @Test func aVeryLongAnswerStopsAtAFullPage() {
        let marks = (0..<60).map { n in K.mark(page: 1, name: "n\(n)", K.b(n * 10, 100, n * 10 + 9, 200), K.b(n * 10, 210, n * 10 + 9, 300), K.b(n * 10, 310, n * 10 + 9, 400), K.b(n * 10, 410, n * 10 + 9, 500), K.b(n * 10, 510, n * 10 + 9, 600), K.l(1, n + 100, 900, n + 100)) }
        let json = "{\"act\":\"draw\",\"marks\":[\(marks.joined(separator: ",")),\(K.mark(page: 2, title: "Next", K.b(1, 100, 90, 200)))]}"
        let out = K.feed(json, to: Board(), chunk: 40)
        #expect(out.reply.isFull)
        #expect(out.board.pages[0].items.count <= Reply.most && out.board.pages[0].items.count > 200)
        // What was seen of the last one stays.
        #expect(out.board.pages[0].steps.dropLast().allSatisfy { $0.sketch.count == 6 })
        #expect(out.board.pages.count == 2 && out.board.pages[1].steps.count == 1)
    }
    @Test func longWordsAreCut() {
        let s = K.feed(K.answer(K.mark(page: 1, title: String(repeating: "t", count: 300), name: String(repeating: "n", count: 300), say: String(repeating: "s", count: 900), K.b(1, 100, 90, 200))), to: Board()).board.pages[0]
        #expect(s.title.count == 40 && s.steps[0].name.count == 30 && s.steps[0].say.count == 220)
    }
}

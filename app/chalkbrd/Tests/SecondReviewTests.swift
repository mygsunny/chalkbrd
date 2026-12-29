import Foundation
import Testing

private typealias K = BoardKit

/// What the second review found, and what was built because of it.
@Suite struct SecondReviewTests {
    @Test func aPhotoCanBeShownAgainOnALaterPage() {
        var first = BoardPage()
        first.photos = [Photo(box: CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.4), words: "secret")]
        let out = K.feed(K.answer(K.mark(page: 2, title: "Step 1", name: "outlet", #"{"k":"photo","page":1,"box":[100,100,400,500]}"#, K.l(100, 100, 300, 300, f: "a"))), to: K.board(first), chunk: 7).board
        let copy = out.pages[1].photos.first
        #expect(copy?.file == first.photos[0].id && copy?.id != first.photos[0].id)
        let box = copy?.box ?? .zero
        #expect(abs(box.height - box.width * 2) < 0.001 && box.width > 0.05)
        // What is read on it goes along with its own page only, and only when photos may be sent.
        #expect(BoardPrompt.input(out, current: first.id, words: "x", isOpen: false).contains("secret"))
        #expect(!BoardPrompt.input(out, current: out.pages[1].id, words: "x", isOpen: false).contains("secret"))
        #expect(!BoardPrompt.input(out, current: first.id, words: "x", isOpen: false, photoWords: false).contains("secret"))
    }

    // MARK: Commands in a story

    @Test func aCommandInAStoryIsAskedOnItsOwn() {
        #expect(LiveFeed.upToCommand("Then the dragon flew away. Undo. And a boat came.") == "Then the dragon flew away.")
        #expect(LiveFeed.upToCommand("Undo. And a boat came.") == "Undo.")
        #expect(LiveFeed.upToCommand("He said go back. And then he went back home.") == "He said go back. And then he went back home.")
        #expect(LiveFeed.upToCommand("A boat came. New board") == "A boat came.")
        #expect(LiveFeed.upToCommand("恐龙飞走了。撤销。") == "恐龙飞走了。")
        var feed = LiveFeed(.normal, at: 0), out: [String] = []
        feed.hear(settled: "A dragon sat on a hill. New page. A boat came.", tail: "", at: 0)
        for t in [0.1, 0.2, 0.3, 2.0] { if let w = feed.next(at: t, sound: t < 1 ? t : 0.3) { out.append(w) } }
        #expect(out == ["A dragon sat on a hill.", "New page.", "A boat came."])
    }
    @Test func stopDoesNotWaitForTheAnswer() async {
        let d = Desk3()
        d.center.listen(.open)
        d.sound = d.now
        d.center.hear(settled: "A dragon sits on a high hill.", tail: "")
        await d.asked(1)
        d.now += 1
        d.sound = d.now
        d.center.hear(settled: "A dragon sits on a high hill. Stop.", tail: "")
        #expect(d.center.work != .idle)
        d.now += 0.8
        d.center.hear(settled: "A dragon sits on a high hill. Stop.", tail: "")
        #expect(d.center.work == .idle && d.center.pending.isEmpty)
        d.center.stopListening("", isDropped: true)
        #expect(d.ai.calls.count == 1)
    }
    @Test func whatIsSaidAfterNewBoardIsDrawnOnIt() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("could you start with an empty board")
        await d.asked(2)
        d.center.ask("A boat on the sea")
        d.ai.write(Desk3.act("board")); d.ai.finish()
        await d.asked(3)
        #expect(d.center.board.pages.count == 1 && d.names.isEmpty)
        #expect(d.ai.inputs[2].contains("NEW WORDS: A boat on the sea") && !d.ai.inputs[2].contains("castle"))
        d.center.stop()
    }
    @Test func theCheckAtTheEndKnowsOnlyTheNewBoard() {
        var feed = LiveFeed(.normal, at: 0)
        feed.hear(settled: "A dragon sat on a hill.", tail: "", at: 0)
        _ = feed.next(at: 0.1, sound: 0.1)
        feed.beginAnew()
        feed.hear(settled: "A dragon sat on a hill. A boat sails far over the sea.", tail: "", at: 1)
        #expect(feed.next(at: 1.1, sound: 1.1) == "A boat sails far over the sea.")
        let end = feed.end("A dragon sat on a hill. A goat sails far over the tea.")
        #expect(end.differs && end.whole == "A goat sails far over the tea." && end.rest.isEmpty)
    }

    // MARK: Changes by hand while an answer comes in

    @Test func aPageThatIsStillWrittenCanBeDeleted() async {
        let d = Desk3()
        d.center.ask("Two pages")
        await d.asked(1)
        d.ai.write(Desk3.head + Desk3.step("one", page: 1) + "," + Desk3.step("two", page: 2) + ",")
        await until3("page 2") { d.center.board.pages.count == 2 }
        d.begins("one")
        d.center.deletePage(d.center.board.pages[1].id)
        #expect(d.center.board.pages.count == 1 && d.names == ["one"])
    }
    @Test func undoingAStyleDoesNotBringBackWhatWasGivenUp() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("Add a dragon and a tree")
        await d.asked(2)
        d.ai.write(Desk3.head + Desk3.step("dragon") + "," + Desk3.step("tree").dropLast(3))
        await until3("the dragon") { d.names.contains("dragon") }
        d.center.setStyle(.crayon)
        d.center.stop()
        #expect(d.names == ["castle"])
        d.center.undo()
        #expect(d.names == ["castle"] && d.center.board.style == .finePen)
    }
    @Test func lookingAtABoardDoesNotMakeItNew() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let d = Desk3(store: BoardStore(folder))
        await d.book("castle")
        d.center.save()
        await d.center.store?.finishWriting()
        let id = d.center.board.id, before = d.center.store?.card(id)?.modified
        d.center.newBoard()
        d.center.open(id)
        d.center.save()
        #expect(d.center.store?.card(id)?.modified == before && before != nil)
    }
}

@Suite struct EndlessAnswerTests {
    @Test func anAnswerOfBlanksEndsAndKeepsWhatIsDrawn() async {
        let d = Desk3()
        d.center.ask("Draw a castle and more")
        await d.asked(1)
        d.ai.write(Desk3.head + Desk3.step("castle") + ",")
        for _ in 0..<30 { d.ai.write("\n          ") }
        await d.isIdle()
        #expect(d.names == ["castle"] && d.center.problem == nil)
        d.center.ask("Add a tree")
        await d.asked(2)
        await d.answer(Desk3.step("tree"))
        #expect(d.names == ["castle", "tree"])
    }
}

import Foundation
import ProviderKit
import Testing

/// One request after the other, and which page is seen while the pen is behind.
@Suite struct TurnTests3 {
    @Test func oneIsWrittenAtATime() async {
        let d = Desk3()
        d.center.ask("Draw a castle"); d.center.ask("Add a dragon"); d.center.ask("Add a sun")
        await d.asked(1)
        await settle3()
        #expect(d.ai.calls.count == 1)
        #expect(d.center.pending.map(\.words) == ["Add a dragon", "Add a sun"])
        await d.answer(Desk3.step("castle"))
        await d.asked(2)
        await settle3()
        #expect(d.ai.calls.count == 2)
        #expect(d.ai.open == 1)
        // The second one knows what the first one drew, though the pen has not begun.
        #expect(d.ai.inputs[1].contains("NEW WORDS: Add a dragon"))
        #expect(d.ai.inputs[1].contains("\"castle\""))
        #expect(d.ai.inputs[1].contains("SAID SO FAR, and drawn: Draw a castle\n"))
        await d.answer(Desk3.step("dragon"))
        await d.asked(3)
        await d.answer(Desk3.step("sun"))
        await d.isIdle()
        #expect(d.names == ["castle", "dragon", "sun"])
        #expect(d.center.pending.isEmpty)
    }
    @Test func aStepIsThereBeforeTheAnswerIsOver() async {
        let d = Desk3()
        d.center.ask("Draw a castle")
        await d.asked(1)
        #expect(d.center.work == .thinking)
        d.ai.write(Desk3.head + Desk3.step("castle") + ",")
        await until3("the first step") { d.isSeen("castle") }
        #expect(d.center.work == .writing)
        #expect(d.center.isStreaming)
        d.ai.write(Desk3.step("tree") + Desk3.tail); d.ai.finish()
        await d.isIdle()
        #expect(d.names == ["castle", "tree"])
    }
    @Test func anotherPageWaitsForThePen() async {
        let d = Desk3()
        d.center.ask("A king leaves his castle and comes to a sea")
        await d.asked(1)
        d.ai.write(Desk3.head + Desk3.step("castle", page: 1))
        await until3("the first step") { d.isSeen("castle") }
        let first = d.center.pageID
        d.begins("castle")
        d.ai.write("," + Desk3.step("sea", page: 2) + Desk3.tail); d.ai.finish()
        await d.isIdle()
        #expect(d.center.board.pages.count == 2)
        try? await Task.sleep(for: .milliseconds(200))
        #expect(d.center.pageID == first)
        #expect(!d.isSeen("sea"))
        d.rests()
        #expect(d.center.pageID == d.center.board.pages[1].id)
        // It is drawn when the page has turned, not on the way.
        #expect(!d.isSeen("sea"))
        await until3("the sea") { d.isSeen("sea") }
        #expect(!d.center.instant.contains(d.id("sea")))
        #expect(!d.center.turnsBack)
    }
    /// The AI writes ahead: when the pen has done the first page, the second one is drawn too before the third.
    @Test func noPageIsSkippedWhenTheAIIsFarAhead() async {
        let d = Desk3()
        d.center.ask("A king goes from his castle over the sea to an island")
        await d.asked(1)
        d.ai.write(Desk3.head + Desk3.step("castle", page: 1))
        await until3("the first step") { d.isSeen("castle") }
        d.begins("castle")
        d.ai.write("," + Desk3.step("sea", page: 2) + "," + Desk3.step("island", page: 3) + Desk3.tail); d.ai.finish()
        await d.isIdle()
        d.rests()
        await until3("the sea") { d.isSeen("sea") }
        await settle3()
        #expect(d.center.pageID == d.center.board.pages[1].id, "left before the pen could begin")
        #expect(!d.center.instant.contains(d.id("sea")), "there at once instead of drawn")
        #expect(!d.isSeen("island"))
    }
    @Test func aPageThatSomebodyTurnedToIsNotLeft() async {
        let d = Desk3()
        await d.book("castle", "boat")
        let pages = d.center.board.pages.map(\.id)
        #expect(d.center.pageID == pages[1])
        d.center.ask("Add a sail and then an island")
        await d.asked(3)
        d.ai.write(Desk3.head + Desk3.step("sail", page: 2))
        await until3("the sail") { d.isSeen("sail") }
        d.begins("sail")
        // An island waits for the pen already, and then somebody turns back.
        d.ai.write("," + Desk3.step("island", page: 3))
        await until3("the island") { d.names.contains("island") }
        d.center.turn(to: pages[0])
        #expect(!d.center.follows)
        d.ai.write("," + Desk3.step("palm", page: 3) + Desk3.tail); d.ai.finish()
        await d.isIdle()
        await settle3()
        #expect(d.center.pageID == pages[0])
        let island = d.center.board.pages[2].id
        #expect(d.center.unseen == [island])
        // It was finished there quietly, and the dot goes when it is looked at.
        d.center.turn(to: island)
        #expect(d.center.unseen.isEmpty)
        #expect(d.center.instant.isSuperset(of: [d.id("island"), d.id("palm")]))
    }
    /// The same with nothing waiting at that moment, which is so most of the time.
    @Test func norWhenThePenHadCaughtUp() async {
        let d = Desk3()
        await d.book("castle", "boat")
        let pages = d.center.board.pages.map(\.id)
        d.center.ask("Add a sail and a flag")
        await d.asked(3)
        d.ai.write(Desk3.head + Desk3.step("sail", page: 2) + ",")
        await until3("the sail") { d.isSeen("sail") }
        d.begins("sail"); d.rests()
        d.center.turn(to: pages[0])
        d.ai.write(Desk3.step("flag", page: 2) + Desk3.tail); d.ai.finish()
        await d.isIdle()
        await settle3()
        #expect(d.center.pageID == pages[0])
        #expect(d.center.unseen == [pages[1]])
    }
    @Test func aNewRequestGoesOnWhereSomebodyLooks() async {
        let d = Desk3()
        await d.book("castle", "boat")
        d.center.turn(by: -1)
        d.center.ask("Add a flag")
        await d.asked(3)
        #expect(d.ai.inputs[2].contains("THE PAGE THAT IS OPEN. PAGE 1 "))
        await d.answer(Desk3.step("flag"))
        #expect(d.center.board.pages[0].steps.map(\.name) == ["castle", "flag"])
        #expect(d.center.unseen.isEmpty)
    }
    @Test func tenThingsTenPagesOneBoard() async {
        let d = Desk3(), id = d.center.board.id, all = ["lion", "rocket", "teapot", "bicycle", "volcano", "violin", "igloo", "robot", "cactus", "whale"]
        for (i, n) in all.enumerated() {
            d.center.ask("Draw a \(n)")
            await d.asked(i + 1)
            // An empty first page is used; a number far too high is the next page.
            #expect(d.ai.inputs[i].contains("A new page would be \(max(2, i + 1))."))
            await d.answer(Desk3.step(n, page: i == 4 ? 99 : i + 1))
            await d.penAll()
        }
        #expect(d.center.board.id == id)
        #expect(d.center.board.pages.map { $0.steps.map(\.name) } == all.map { [$0] })
        #expect(d.center.number == 10)
        #expect(Set(d.center.board.pages.flatMap(\.steps).map(\.id)).count == 10)
    }
    @Test func writtenAgainFromTheStart() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("Add a dragon")
        await d.asked(2)
        d.ai.write(Desk3.head + Desk3.step("dragon") + "," + Desk3.step("moon", page: 2))
        await until3("both") { d.names.contains("moon") }
        d.ai.reset()
        await until3("they are gone") { d.names == ["castle"] }
        #expect(d.center.board.pages.count == 1)
        #expect(d.center.arrivals.isEmpty)
        await d.answer(Desk3.step("knight"))
        #expect(d.names == ["castle", "knight"])
        await until3("the knight is seen") { d.isSeen("knight") }
        #expect(d.center.board.said.map(\.text) == ["Draw a castle", "Add a dragon"])
        d.center.undo()
        #expect(d.names == ["castle"])
    }
    /// What somebody did meanwhile is not part of the answer.
    @Test func writtenAgainKeepsWhatWasDoneByHand() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("Add a dragon")
        await d.asked(2)
        d.ai.write(Desk3.head + Desk3.step("dragon"))
        await until3("the dragon") { d.names.contains("dragon") }
        d.center.addPage()
        d.ai.reset()
        await until3("the dragon is gone") { !d.names.contains("dragon") }
        #expect(d.center.board.pages.count == 2)
        await d.answer(Desk3.step("knight"))
    }
}

@Suite struct TakenBackTests3 {
    @Test func undoWhileItIsWritten() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("Add a purple dragon")
        await d.asked(2)
        d.ai.write(Desk3.head + Desk3.step("dragon") + ",")
        await until3("the dragon") { d.isSeen("dragon") }
        d.begins("dragon")
        d.center.undo()
        #expect(d.names == ["castle"])
        #expect(d.center.work == .idle)
        #expect(d.center.drawing == nil || d.center.arrivals.isEmpty)
        await until3("the request is ended") { d.ai.open == 0 }
        // What it still writes goes nowhere.
        d.ai.write(Desk3.step("tail") + Desk3.tail); d.ai.finish()
        await settle3()
        #expect(d.names == ["castle"])

        d.center.ask("Add a tree")
        await d.asked(3)
        let lines = d.ai.inputs[2].components(separatedBy: "\n")
        #expect(lines.filter { $0.contains("purple") } == ["TAKEN BACK, so do not draw it: Add a purple dragon"])
        #expect(lines.contains("SAID SO FAR, and drawn: Draw a castle"))
        await d.answer(Desk3.step("tree"))
    }
    /// What was asked after it still has its turn.
    @Test func undoDoesNotLeaveTheNextOneHanging() async {
        let d = Desk3()
        d.center.ask("Draw a castle"); d.center.ask("Draw a boat")
        await d.asked(1)
        d.center.undo()
        await settle3()
        #expect(d.center.pending.isEmpty, "waits, and nothing is being written")
        if d.ai.calls.count == 2 { await d.answer(Desk3.step("boat")) }
    }
    @Test func redoBringsBackPictureAndWords() async {
        let d = Desk3()
        await d.book("castle", "boat")
        d.center.undo()
        #expect(d.names == ["castle"])
        #expect(d.center.number == 1)
        d.center.redo()
        #expect(d.names == ["castle", "boat"])
        #expect(d.center.number == 2)
        #expect(d.isSeen("boat"))
        #expect(d.center.board.said.allSatisfy { !$0.isBack })
        // Asked for something else, there is nothing to bring back.
        d.center.undo()
        d.center.ask("Draw a tree")
        #expect(!d.center.canRedo)
        await d.asked(3)
        await d.answer(Desk3.step("tree"))
    }
    @Test func whatIsDrawnByItselfLeavesRedoBe() async {
        let d = Desk3()
        await d.book("castle")
        d.center.undo()
        d.center.listen(.open)
        d.hears("The boat sails away.", after: 1)
        await d.asked(2)
        await d.answer(Desk3.step("boat"))
        #expect(d.center.canRedo)
        d.center.redo()
        #expect(Set(d.names) == ["castle", "boat"])
        d.center.stopListening("The boat sails away.")
    }
    @Test func oneUndoTakesAllSinceTheLastPause() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("The castle is tall.", after: 1)
        await d.asked(1)
        await d.answer(Desk3.step("castle"))
        d.quiet(2)
        d.hears("The castle is tall. A dragon comes along with great big green wings and very long and sharp teeth", "and a hat", after: 1)
        await d.asked(2)
        await d.answer(Desk3.step("dragon"))
        // The end of the same sentence, sent by the pause after it.
        d.quiet(2)
        await d.asked(3)
        #expect(d.ai.inputs[2].contains("NEW WORDS: and a hat"))
        await d.answer(Desk3.step("hat"))
        #expect(d.names == ["castle", "dragon", "hat"])
        d.center.undo()
        #expect(d.names == ["castle"])
        d.center.stopListening("", isDropped: true)
    }
    @Test func whatFollowsAPauseIsUndoneAlone() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("A red castle", after: 1)
        d.quiet(2)
        await d.asked(1)
        await d.answer(Desk3.step("castle"))
        d.hears("A red castle and then a big green dragon comes flying in over the hills and the sea", after: 1)
        await d.asked(2)
        await d.answer(Desk3.step("dragon"))
        d.center.undo()
        #expect(d.names == ["castle"])
        d.center.stopListening("", isDropped: true)
    }
    @Test func whatIsTypedDuringAStoryIsUndoneAlone() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("a castle", after: 1)
        d.quiet(2)
        await d.asked(1)
        await d.answer(Desk3.step("castle"))
        d.center.ask("Add a sun")
        await d.asked(2)
        await d.answer(Desk3.step("sun"))
        d.hears("a castle and a boat", after: 1)
        d.quiet(2)
        await d.asked(3)
        await d.answer(Desk3.step("boat"))
        d.center.undo()
        #expect(d.names == ["castle", "sun"])
        d.center.stopListening("", isDropped: true)
    }
    @Test func undoneWordsOfAStoryAreNotSentAgain() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("A purple dragon sleeps.", after: 1)
        await d.asked(1)
        d.center.undo()
        d.hears("A purple dragon sleeps. Now a small red boat sails over the sea", after: 1)
        d.quiet(2)
        await d.asked(2)
        #expect(d.ai.inputs[1].contains("NEW WORDS: Now a small red boat sails over the sea"))
        #expect(d.ai.inputs[1].contains("TAKEN BACK, so do not draw it: A purple dragon sleeps."))
        #expect(!d.ai.inputs[1].contains("SAID SO FAR"))
        d.center.stopListening("", isDropped: true)
        await d.answer(Desk3.step("boat"))
    }
    @Test func stopKeepsWhatThePenIsAt() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("A dragon, and then the sea"); d.center.ask("Add a sun")
        await d.asked(2)
        d.ai.write(Desk3.head + Desk3.step("dragon", page: 1))
        await until3("the dragon") { d.isSeen("dragon") }
        d.begins("dragon")
        d.ai.write("," + Desk3.step("sea", page: 2) + ",")
        await until3("the sea") { d.names.contains("sea") }
        d.center.stop()
        #expect(d.names == ["castle", "dragon"])
        #expect(d.center.board.pages.count == 1)
        #expect(!d.center.isBusy)
        #expect(d.center.pending.isEmpty)
        await until3("the request is ended") { d.ai.open == 0 }
        await settle3()
        #expect(d.ai.calls.count == 2)
        d.center.undo()
        #expect(d.names == ["castle"])
    }
    @Test func stopBeforeTheFirstLineLeavesNothingToUndo() async {
        let d = Desk3()
        d.center.ask("Draw a castle")
        await d.asked(1)
        d.center.ask("stop")
        #expect(d.center.work == .idle)
        #expect(!d.center.canUndo)
        #expect(d.center.board.isEmpty)
    }
    @Test func stopDoesNotTakeAPageMadeByHand() async {
        let d = Desk3()
        await d.book("castle")
        d.center.addPage()
        d.center.stop()
        #expect(d.center.board.pages.count == 2)
        #expect(d.center.number == 2)
    }
}

@Suite struct TroubleTests3 {
    @Test(arguments: [ProviderError.Kind.network, .busy, .connectionLost, .timedOut, .interrupted]) func aBlinkOfTheNetworkLosesNoWords(_ kind: ProviderError.Kind) async {
        let d = Desk3()
        d.center.ask("Draw a castle")
        await d.asked(1)
        d.center.ask("Add a dragon")
        d.ai.fail(kind)
        await until3("it failed") { d.center.work == .idle || d.ai.calls.count == 2 }
        #expect(d.center.isLost)
        #expect(d.center.problem == nil)
        // Not to wait for the second it takes by itself.
        d.center.tryAgain()
        await d.asked(2)
        #expect(d.ai.inputs[1] == d.ai.inputs[0])
        await d.answer(Desk3.step("castle"))
        await d.asked(3)
        #expect(!d.center.isLost)
        await d.answer(Desk3.step("dragon"))
        #expect(d.center.board.said.map(\.text) == ["Draw a castle", "Add a dragon"])
    }
    /// Asked again at once, all three times would be over before the network is back.
    @Test func itWaitsAMomentBeforeItAsksAgain() async {
        let d = Desk3()
        d.center.ask("Draw a castle")
        await d.asked(1)
        d.center.ask("Add a dragon")
        d.ai.fail(.network)
        await until3("it failed") { d.center.isLost }
        await settle3()
        #expect(d.ai.calls.count == 1)
        #expect(d.center.pending.map(\.words) == ["Draw a castle", "Add a dragon"])
        d.center.stop()
    }
    @Test func afterThreeTimesSomebodyIsAsked() async {
        let d = Desk3()
        var told: [ProviderError.Kind] = []
        d.center.onProblem = { told.append($0.kind) }
        d.center.ask("Draw a castle")
        for n in 1...3 {
            await d.asked(n)
            #expect(!d.center.canTryAgain)
            d.ai.fail(.network)
            await until3("it failed") { d.center.work == .idle || d.ai.calls.count > n }
            if n < 3 { d.center.tryAgain() }
        }
        #expect(d.center.problem != nil)
        #expect(d.center.canTryAgain)
        #expect(told == [.network])
        #expect(!d.center.canUndo)
        d.center.tryAgain()
        await d.asked(4)
        #expect(d.ai.inputs[3] == d.ai.inputs[0])
        await d.answer(Desk3.step("castle"))
        #expect(d.names == ["castle"])
        #expect(!d.center.canTryAgain)
    }
    @Test func anAnswerThatStandsStillIsAskedAgain() async {
        let d = Desk3()
        d.center.standstill = (.milliseconds(60), .milliseconds(60))
        d.center.ask("Draw a castle")
        await d.asked(1)
        // For the next one.
        d.center.standstill = (.seconds(60), .seconds(60))
        await until3("it is given up") { d.center.isLost }
        d.center.tryAgain()
        await d.asked(2)
        await d.answer(Desk3.step("castle"))
        #expect(d.names == ["castle"])
    }
    @Test func atTheLimitTheWordsAreKept() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("The castle is tall.", after: 1)
        await d.asked(1)
        d.ai.fail(.usageLimit)
        await until3("the limit") { d.center.isLimited }
        #expect(d.center.canTryAgain)
        #expect(d.center.problem != nil)
        d.hears("The castle is tall. A dragon sleeps on it.", after: 1)
        d.quiet(3)
        d.center.ask("Add a sun")
        await settle3()
        #expect(d.ai.calls.count == 1)
        d.center.stopListening("The castle is tall. A dragon sleeps on it. And it snores")
        await settle3()
        #expect(d.ai.calls.count == 1)

        d.center.tryAgain()
        #expect(!d.center.isLimited)
        // All of it is drawn in the end, each word once.
        var words = ""
        for n in 2...6 {
            await until3("the next one") { d.ai.calls.count >= n || d.center.work == .idle && d.center.pending.isEmpty }
            guard d.ai.calls.count >= n else { break }
            words += " " + (d.ai.inputs[n - 1].components(separatedBy: "NEW WORDS: ").last ?? "")
            await d.answer(Desk3.step("thing\(n)"))
        }
        for w in ["castle is tall", "dragon sleeps on it", "it snores", "Add a sun"] { #expect(words.components(separatedBy: w).count == 2, "\(w) in \(words)") }
    }
    @Test func otherErrorsAreShown() async {
        let d = Desk3()
        await d.book("castle")
        d.center.ask("Add a dragon")
        await d.asked(2)
        d.ai.fail(.declined)
        await until3("it is told") { d.center.problem != nil }
        #expect(d.center.canTryAgain)
        #expect(d.center.board.said.map(\.text) == ["Draw a castle"])
        d.center.tryAgain()
        await d.asked(3)
        #expect(d.center.problem == nil)
        #expect(d.ai.inputs[2].contains("NEW WORDS: Add a dragon"))
        await d.answer(Desk3.step("dragon"))
        #expect(d.names == ["castle", "dragon"])
    }
    @Test func halfAPictureStays() async {
        let d = Desk3()
        d.center.ask("Draw a castle and a tree")
        await d.asked(1)
        let tree = Desk3.step("tree")
        d.ai.write(Desk3.head + Desk3.step("castle") + "," + tree.dropLast(3))
        await until3("the castle") { d.isSeen("castle") }
        d.ai.fail(.network)
        await until3("it is told") { d.center.problem != nil }
        #expect(d.names == ["castle"])
        #expect(!d.center.canTryAgain)
        await settle3()
        #expect(d.ai.calls.count == 1)
        d.center.undo()
        #expect(d.center.board.isEmpty)
    }
    @Test func aModelThatIsGoneIsReplaced() async {
        let d = Desk3()
        d.center.ask("Draw a castle")
        await d.asked(1)
        #expect(d.ai.calls[0].request.model == "first")
        d.ai.fail(.modelUnavailable)
        await d.asked(2)
        #expect(d.ai.calls[1].request.model == "second")
        await d.answer(Desk3.step("castle"))
        #expect(d.center.problem == nil)
        #expect(d.names == ["castle"])
    }
}

@Suite struct OrderTests3 {
    /// The AI found that what was said is an order.
    private func order(_ d: Desk3, _ words: String, _ act: String, to: Int = 0) async {
        let n = d.ai.calls.count
        d.center.ask(words)
        await d.asked(n + 1)
        await d.answer(act: act, to: to)
    }
    @Test func undoAndRedo() async {
        let d = Desk3()
        await d.book("castle", "boat")
        await order(d, "I do not like that one, take it off", "undo")
        #expect(d.names == ["castle"])
        #expect(d.center.canRedo)
        // The order itself is nothing that was told.
        d.center.ask("Add a tree")
        await d.asked(4)
        #expect(d.ai.inputs[3].contains("SAID SO FAR, and drawn: Draw a castle\n"))
        await d.answer(Desk3.step("tree"))
    }
    @Test func pages() async {
        let d = Desk3()
        await d.book("castle", "boat", "tree")
        await order(d, "show me the one with the castle", "page", to: 1)
        #expect(d.center.number == 1)
        await order(d, "and what comes then", "next")
        #expect(d.center.number == 2)
        await order(d, "the one before that", "previous")
        #expect(d.center.number == 1)
        await order(d, "the ninth one", "page", to: 9)
        #expect(d.center.number == 1)
        #expect(d.center.notice?.contains("9") == true)
        // Looking at pages is nothing to undo.
        d.center.undo()
        #expect(d.names == ["castle", "boat"])
    }
    @Test func aNewBoard() async {
        let d = Desk3(), old = d.center.board.id
        var opened: [UUID] = []
        d.center.onOpened = { opened.append($0) }
        await d.book("castle")
        await order(d, "let us begin something else entirely", "board")
        #expect(d.center.board.id != old)
        #expect(opened == [d.center.board.id])
        #expect(d.center.board.isEmpty)
        #expect(!d.center.canUndo)
        #expect(!d.center.isBusy)
        d.center.ask("Draw a boat")
        await d.asked(3)
        #expect(!d.ai.inputs[2].contains("castle"))
        await d.answer(Desk3.step("boat"))
        await until3("the boat") { d.isSeen("boat") }
    }
    @Test func plainOnesNeedNoAI() async {
        let d = Desk3()
        await d.book("castle", "boat")
        d.center.ask("go back")
        #expect(d.center.number == 1)
        d.center.ask("next page")
        #expect(d.center.number == 2)
        d.center.ask("Undo that, please")
        #expect(d.names == ["castle"])
        d.center.ask("撤销")
        d.center.ask("undo")
        #expect(d.center.notice == "There is nothing to undo.")
        await settle3()
        #expect(d.ai.calls.count == 2)
    }
    @Test func nothingToDraw() async {
        let d = Desk3()
        await order(d, "Hm, let me think", "nothing")
        #expect(d.center.notice != nil)
        #expect(!d.center.canUndo)
        #expect(d.center.board.isEmpty)
    }
}

@Suite struct ListeningTests3 {
    @Test func wordsWaitWhileSomethingIsWritten() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("The castle is tall.", after: 1)
        await d.asked(1)
        #expect(d.ai.inputs[0].contains("THE PERSON IS STILL TALKING"))
        d.hears("The castle is tall. A dragon comes.", after: 1)
        d.hears("The castle is tall. A dragon comes. He is green.", after: 1)
        d.quiet(2)
        await settle3()
        #expect(d.ai.calls.count == 1)
        // Together, as soon as there is room.
        await d.answer(Desk3.step("castle"))
        await d.asked(2)
        #expect(d.ai.inputs[1].contains("NEW WORDS: A dragon comes. He is green"))
        d.center.stopListening("", isDropped: true)
        await d.answer(Desk3.step("dragon"))
    }
    @Test func theEndSendsTheRest() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("The castle is tall.", "a dra", after: 1)
        await d.asked(1)
        d.center.stopListening("The castle is tall. A dragon sleeps")
        #expect(d.center.hearing == .none)
        #expect(d.center.heard == "")
        await d.answer(Desk3.step("castle"))
        await d.asked(2)
        #expect(d.ai.inputs[1].contains("NEW WORDS: A dragon sleeps"))
        #expect(!d.ai.inputs[1].contains("STILL TALKING"))
        await d.answer(Desk3.step("dragon"))
        await settle3()
        // All was heard right, so there is nothing to correct.
        #expect(d.ai.calls.count == 2)
    }
    @Test func theEndCorrectsWhatWasHeardOtherwise() async {
        let d = Desk3()
        d.center.listen(.open)
        d.hears("The night bought a flour.", after: 1)
        await d.asked(1)
        await d.answer(Desk3.step("flour"))
        let whole = "The knight brought a flower. She smiled"
        d.center.stopListening(whole)
        await d.asked(2)
        #expect(d.ai.inputs[1].contains("NEW WORDS: She smiled"))
        await d.answer(Desk3.step("smile"))
        await d.asked(3)
        #expect(d.ai.inputs[2].contains("ALL THAT WAS SAID IS HEARD NOW"))
        #expect(d.ai.inputs[2].contains("NEW WORDS: \(whole)"))
        await d.answer(act: "nothing")
        #expect(d.names == ["flour", "smile"])
        #expect(d.center.board.said.map(\.text) == ["The night bought a flour.", "She smiled"])
        #expect(d.center.notice == nil)
    }
    /// A held request is taken back; what was told into the open microphone is drawn, whatever closed it.
    @Test func onlyAHeldRequestIsDropped() async {
        let d = Desk3()
        d.center.listen(.held)
        d.hears("Draw a castle")
        #expect(d.center.heard == "Draw a castle")
        d.center.stopListening("Draw a castle", isDropped: true)
        d.center.listen(.open)
        d.hears("Draw", "a boat", after: 1)
        #expect(d.ai.calls.isEmpty)
        d.center.stopListening("", isDropped: true)
        await d.asked(1)
        #expect(d.ai.inputs[0].contains("NEW WORDS: Draw a boat"))
        d.center.stop()
    }
    @Test func heldWordsGoWhenTheKeysAreLetGo() async {
        let d = Desk3()
        d.center.listen(.held)
        d.hears("Draw a tall castle. And a dragon beside it.")
        d.quiet(5)
        await settle3()
        #expect(d.ai.calls.isEmpty)
        d.center.stopListening("Draw a tall castle. And a dragon beside it.")
        await d.asked(1)
        #expect(d.ai.inputs[0].contains("NEW WORDS: Draw a tall castle. And a dragon beside it."))
        await d.answer(Desk3.step("castle"))
        d.center.listen(.held)
        d.center.stopListening("Undo.")
        #expect(d.names.isEmpty)
    }
}

@Suite struct SpeechTests3 {
    /// A story in which a castle was drawn, with its sentence still to be said.
    private func story() async -> Desk3 {
        let d = Desk3()
        d.center.listen(.open)
        d.sound = d.now
        d.hears("The castle is tall.", after: 0.1)
        await d.asked(1)
        await d.answer(Desk3.step("castle", say: "Here is a castle."))
        await until3("the castle") { d.isSeen("castle") }
        d.begins("castle"); d.rests()
        return d
    }
    @Test func eachSentenceWithItsStep() async {
        let d = Desk3()
        d.center.ask("Draw a castle and a tree")
        await d.asked(1)
        await d.answer(Desk3.step("castle", say: "Here is a castle."), Desk3.step("tree", say: "A tree grows."))
        #expect(d.voice.said.isEmpty)
        d.begins("castle")
        #expect(d.voice.said == ["Here is a castle."])
        #expect(d.center.caption == "Here is a castle.")
        // The pen waits with the tree until the castle was talked about.
        #expect(!d.center.mayDraw(d.id("tree")))
        #expect(d.center.voiceLeft(d.id("castle")) != nil)
        d.voice.onEnd()
        #expect(d.center.mayDraw(d.id("tree")))
        d.begins("tree"); d.begins("tree")
        #expect(d.voice.said == ["Here is a castle.", "A tree grows."])
    }
    @Test func quietWhileSomebodyTalks() async {
        let d = await story()
        #expect(d.voice.said.isEmpty)
        #expect(d.center.caption == "Here is a castle.")
        // Somebody goes on talking, so there is no pause.
        d.sound = d.now + 1.5
        d.quiet(3)
        #expect(d.voice.said.isEmpty)
        #expect(d.deaf.isEmpty)
        d.center.stopListening("", isDropped: true)
    }
    @Test func aPauseOfTwoSeconds() async {
        let d = await story()
        d.quiet(1.7)
        #expect(d.voice.said.isEmpty)
        d.quiet(0.4)
        #expect(d.voice.said == ["Here is a castle."])
        // The microphone does not hear the app itself.
        #expect(d.deaf == [true])
        d.quiet(1)
        #expect(d.voice.said.count == 1)
        d.voice.onEnd()
        await until3("it listens again") { d.deaf == [true, false] }
        d.quiet(5)
        #expect(d.voice.said.count == 1)
        d.center.stopListening("", isDropped: true)
    }
    @Test func anOldSentenceIsLeftOut() async {
        let d = await story()
        d.sound = d.now + 12
        d.quiet(12.5)
        d.quiet(3)
        #expect(d.voice.said.isEmpty)
        #expect(d.deaf.isEmpty)
        d.center.stopListening("", isDropped: true)
        #expect(d.voice.said.isEmpty)
    }
    @Test func noSpeechInPausesWhenItIsOff() async {
        let d = await story()
        d.center.speaksInPauses = { false }
        d.quiet(4)
        #expect(d.voice.said.isEmpty)
        // It is told when the story is over.
        d.center.stopListening("The castle is tall.")
        #expect(d.voice.said == ["Here is a castle."])
    }
    /// The voice is cut off by an undo or a stop, and then nothing tells that it is done.
    @Test(arguments: [Words.Command.undo, .stop, .newBoard]) func theMicrophoneHearsAgainAfterACut(_ how: Words.Command) async {
        let d = await story()
        d.quiet(2.2)
        #expect(d.deaf == [true])
        d.center.perform(how)
        #expect(d.voice.stops > 0)
        try? await Task.sleep(for: .milliseconds(450))
        #expect(d.deaf.last == false, "deaf until the microphone is closed")
        d.center.stopListening("", isDropped: true)
    }
    @Test func listeningSilencesAndTellsAfterwards() async {
        let d = Desk3()
        d.center.ask("Draw a castle and a tree")
        await d.asked(1)
        await d.answer(Desk3.step("castle", say: "Here is a castle."), Desk3.step("tree", say: "A tree grows."))
        d.begins("castle"); d.begins("tree")
        #expect(d.voice.said == ["Here is a castle."])
        d.center.listen(.held)
        #expect(!d.narrator.isSpeaking)
        #expect(d.voice.stops == 1)
        #expect(d.center.mayDraw(d.id("tree")))
        d.now += 3
        d.center.stopListening("", isDropped: true)
        #expect(d.voice.said == ["Here is a castle.", "A tree grows."])
    }
    @Test func readingTurnsThePages() async {
        let d = Desk3()
        await d.draws("Draw a castle", Desk3.step("castle", page: 1, say: "Here is a castle."))
        d.voice.onEnd()
        await d.draws("Draw a stone", Desk3.step("stone", page: 1))
        await d.draws("Draw a boat", Desk3.step("boat", page: 2, say: "A boat sails."))
        d.voice.onEnd()
        d.center.turn(by: -1)
        let before = d.voice.said.count
        func read() -> [String] { Array(d.voice.said.dropFirst(before)) }
        d.center.readAloud()
        await until3("the first page") { read() == ["Here is a castle."] }
        #expect(d.center.isReading)
        #expect(d.center.number == 1)
        d.voice.onEnd()
        await until3("the second page") { read() == ["Here is a castle.", "A boat sails."] }
        #expect(d.center.number == 2)
        #expect(d.center.caption == "A boat sails.")
        d.voice.onEnd()
        await until3("the end") { !d.center.isReading }
        #expect(d.ai.calls.count == 3)
    }
    @Test func turningAPageEndsTheReading() async {
        let d = Desk3()
        await d.draws("Draw a castle", Desk3.step("castle", page: 1, say: "Here is a castle."))
        d.voice.onEnd()
        await d.draws("Draw a boat", Desk3.step("boat", page: 2, say: "A boat sails."))
        d.voice.onEnd()
        d.center.turn(by: -1)
        d.center.readAloud()
        await until3("it reads") { d.narrator.isSpeaking }
        d.center.turn(by: 1)
        #expect(!d.center.isReading)
        #expect(!d.narrator.isSpeaking)
    }
}

@Suite struct KeepingTests3 {
    private func shelf() -> URL { FileManager.default.temporaryDirectory.appending(path: "chalkbrd-3-\(UUID().uuidString)", directoryHint: .isDirectory) }

    @Test func aBoardComesBackAsItWas() async throws {
        let folder = shelf(), d = Desk3(store: BoardStore(folder))
        defer { try? FileManager.default.removeItem(at: folder) }
        await d.book("castle", "boat")
        await d.draws("Add a sail", Desk3.step("sail", page: 2))
        d.center.undo()
        let old = d.center.board
        d.center.newBoard()
        #expect(d.center.board.id != old.id)
        await d.draws("Draw a tree", Desk3.step("tree", page: 1))
        let other = d.center.board
        d.center.shutDown()
        await d.center.store?.finishWriting()

        // As after a new start of the app.
        let store = BoardStore(folder), e = Desk3(store: store)
        store.load()
        #expect(Set(store.cards.map(\.id)) == [old.id, other.id])
        e.center.open(old.id)
        #expect(e.center.problem == nil)
        #expect(e.center.board == old)
        #expect(e.center.number == 1)
        // All is there, and nothing is drawn again or talked about.
        let all = Set(old.pages.flatMap(\.steps).map(\.id))
        #expect(e.center.released == all && e.center.instant == all)
        #expect(e.voice.said.isEmpty)
        #expect(!e.center.isBusy)

        e.center.redo()
        #expect(e.names == ["castle", "boat", "sail"])
        await e.draws("Add a flag", Desk3.step("flag", page: 2))
        #expect(Set(e.center.board.pages.flatMap(\.steps).map(\.id)).count == 4)
        e.center.undo()
        #expect(e.names == ["castle", "boat", "sail"])
        e.center.undo(); e.center.undo()
        #expect(e.names == ["castle"])

        // From one board to another: what was changed is kept.
        e.center.open(other.id)
        #expect(e.names == ["tree"])
        await store.finishWriting()
        #expect(try store.load(old.id).0.pages.flatMap(\.steps).map(\.name) == ["castle"])
        e.center.shutDown()
        await store.finishWriting()
    }
    @Test func aNewBoardEndsTheOldRequest() async {
        let folder = shelf(), store = BoardStore(folder), d = Desk3(store: store)
        defer { try? FileManager.default.removeItem(at: folder) }
        let old = d.center.board.id
        d.center.ask("Draw a castle"); d.center.ask("Add a dragon")
        await d.asked(1)
        d.ai.write(Desk3.head + Desk3.step("castle") + ",")
        await until3("the castle") { d.isSeen("castle") }
        d.center.newBoard()
        d.ai.write(Desk3.step("tree") + Desk3.tail); d.ai.finish()
        await settle3()
        #expect(d.center.board.isEmpty)
        #expect(d.center.work == .idle)
        #expect(d.center.pending.isEmpty)
        #expect(d.ai.calls.count == 1)
        await store.finishWriting()
        #expect((try? store.load(old).0.pages.flatMap(\.steps).map(\.name)) == ["castle"])
        // An empty one is not worth another.
        let id = d.center.board.id
        d.center.newBoard()
        #expect(d.center.board.id == id)
        d.center.shutDown()
        await store.finishWriting()
        #expect(!store.has(id))
    }
    @Test func aBoardThatIsNotThereChangesNothing() async {
        let folder = shelf(), d = Desk3(store: BoardStore(folder))
        defer { try? FileManager.default.removeItem(at: folder) }
        await d.book("castle")
        let id = d.center.board.id
        d.center.open(UUID())
        #expect(d.center.problem != nil)
        #expect(d.center.board.id == id)
        #expect(d.names == ["castle"])
        d.center.shutDown()
        await d.center.store?.finishWriting()
    }
}

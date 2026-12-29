import Foundation
import Testing

/// A feed that can be asked inside of an expectation.
private final class Feed3 {
    private var feed: LiveFeed
    init(_ how: LiveFeed.Eagerness, at now: Double = 0) { feed = LiveFeed(how, at: now) }
    var group: Int { feed.group }
    var text: String { feed.text }
    func hear(settled: String, tail: String, at now: Double) { feed.hear(settled: settled, tail: tail, at: now) }
    func next(at now: Double, sound: Double?) -> String? { feed.next(at: now, sound: sound) }
    func end(_ whole: String) -> (rest: String, differs: Bool, whole: String) { feed.end(whole) }
}

@Suite struct LiveFeedTests3 {
    /// Says the text word for word, three a second, each settled one word later. Gives what was sent and after how many words.
    private func tell(_ text: String, _ feed: Feed3, from start: Double = 0) -> [(words: Int, sent: String)] {
        let all = text.split(separator: " ").map(String.init)
        var out: [(Int, String)] = [], now = start
        for i in all.indices {
            now += 0.33
            feed.hear(settled: all[..<i].joined(separator: " "), tail: all[i], at: now)
            if let s = feed.next(at: now, sound: now) { out.append((i, s)) }
        }
        return out
    }
    private let story = "once there was a little king who lived all alone in a very tall castle on a hill above the green and quiet sea"

    @Test func eagerSendsSoonAndNormalLater() {
        let eager = Feed3(.eager), normal = Feed3(.normal)
        let a = tell(story, eager), b = tell(story, normal)
        #expect(a.map(\.words) == [4, 12, 20])
        #expect(b.map(\.words) == [7, 21])
        #expect(a.first?.sent == "once there was a")
        // Nothing twice and nothing left out.
        #expect(a.map(\.sent).joined(separator: " ") == story.split(separator: " ").prefix(20).joined(separator: " "))
    }
    @Test func calmSendsOnlyInAPause() {
        let feed = Feed3(.calm)
        #expect(tell("The king is here. " + story, feed).isEmpty)
        let end = 0.33 * Double(LiveFeed.words("The king is here. " + story).count)
        #expect(feed.next(at: end + 1.5, sound: end) == nil)
        #expect(feed.next(at: end + 1.7, sound: end) == "The king is here. " + story)
    }
    @Test(arguments: LiveFeed.Eagerness.allCases) func aPauseSendsWhatIsNotSettledYet(_ how: LiveFeed.Eagerness) {
        let feed = Feed3(how)
        feed.hear(settled: "a", tail: "red boat", at: 10)
        #expect(feed.next(at: 10 + how.pause - 0.05, sound: nil) == nil)
        #expect(feed.next(at: 10 + how.pause + 0.05, sound: nil) == "a red boat")
        #expect(feed.next(at: 20, sound: nil) == nil)
        // Settled afterwards, it is not sent again.
        feed.hear(settled: "a red boat", tail: "", at: 21)
        #expect(feed.next(at: 30, sound: nil) == nil)
    }
    @Test func aVoiceThatIsHeardIsNoPause() {
        let feed = Feed3(.normal)
        feed.hear(settled: "a red", tail: "boat", at: 0)
        #expect(feed.next(at: 5, sound: 4.5) == nil)
        #expect(feed.next(at: 5.8, sound: 4.5) == "a red boat")
    }
    @Test func aShortSentenceGoesAtOnce() {
        let feed = Feed3(.normal)
        feed.hear(settled: "The king sleeps.", tail: "", at: 1)
        #expect(feed.next(at: 1.1, sound: 1.1) == "The king sleeps.")
        // Two words are no sentence yet.
        let other = Feed3(.normal)
        other.hear(settled: "Oh no.", tail: "", at: 1)
        #expect(other.next(at: 1.1, sound: 1.1) == nil)
    }
    @Test func laterSentencesGoAtOnceToo() {
        let feed = Feed3(.normal)
        feed.hear(settled: "The king sleeps.", tail: "", at: 1)
        _ = feed.next(at: 1.1, sound: 1.1)
        feed.hear(settled: "The king sleeps. A dragon comes along.", tail: "", at: 3)
        #expect(feed.next(at: 3.1, sound: 3.1)?.hasPrefix("A dragon comes along") == true)
    }
    @Test func aCommaPutInLaterIsNeitherAWordNorASign() {
        let feed = Feed3(.normal)
        feed.hear(settled: "once there was a king who lived", tail: "", at: 1)
        #expect(feed.next(at: 1.1, sound: 1) == "once there was a king who lived")
        feed.hear(settled: "Once, there was a king, who lived,", tail: "in a castle", at: 2)
        feed.hear(settled: "Once, there was a king, who lived, in a castle", tail: "", at: 3)
        // The words were there at 2; what came at 3 was only a comma.
        #expect(feed.next(at: 3.25, sound: 2) == "in a castle")
    }
    @Test func chineseCountsCharacters() {
        #expect(LiveFeed.words("从前有一个国王。").count == 7)
        #expect(LiveFeed.words("小猫 Tom 来了").count == 5)
        let feed = Feed3(.normal)
        feed.hear(settled: "从前有一个", tail: "国王", at: 1)
        #expect(feed.next(at: 1.1, sound: 1.1) == nil)
        feed.hear(settled: "从前有一个国王", tail: "住在", at: 1.5)
        #expect(feed.next(at: 1.6, sound: 1.6) == "从前有一个国王")
        // Joined without a space.
        #expect(feed.text == "从前有一个国王住在")
        #expect(feed.next(at: 4, sound: nil) == "住在")
        feed.hear(settled: "从前有一个国王，住在城堡里。", tail: "", at: 5)
        #expect(feed.next(at: 7, sound: nil)?.hasPrefix("城堡里") == true)
    }
    @Test func eachPauseBeginsANewGroupOnce() {
        let feed = Feed3(.normal, at: 0)
        // Silence before the first word is no pause.
        #expect(feed.next(at: 9, sound: nil) == nil)
        #expect(feed.group == 0)
        feed.hear(settled: "The king sleeps.", tail: "", at: 10)
        #expect(feed.next(at: 10.1, sound: 10) != nil)
        #expect(feed.group == 0)
        // All was sent already, and yet the pause ends what belongs together.
        for t in [12.0, 13, 14] { #expect(feed.next(at: t, sound: nil) == nil) }
        #expect(feed.group == 1)
        feed.hear(settled: "The king sleeps.", tail: "a cat", at: 15)
        _ = feed.next(at: 17, sound: nil)
        _ = feed.next(at: 18, sound: nil)
        #expect(feed.group == 2)
    }
    @Test func theEndGivesWhatIsLeft() {
        let feed = Feed3(.normal)
        feed.hear(settled: "The king sleeps.", tail: "", at: 1)
        _ = feed.next(at: 1.1, sound: 1.1)
        let end = feed.end("The king sleeps. A cat comes")
        #expect(end.rest == "A cat comes")
        #expect(!end.differs)
    }
    @Test func onlyWhatWasHeardOtherwiseIsLookedAtAgain() {
        func end(_ whole: String) -> (rest: String, differs: Bool, whole: String) {
            let feed = Feed3(.normal)
            feed.hear(settled: "the night fought a dragon.", tail: "", at: 1)
            _ = feed.next(at: 1.1, sound: 1.1)
            return feed.end(whole)
        }
        #expect(!end("The knight fought a dragon.").differs)
        #expect(!end("The, night! fought a DRAGON").differs)
        #expect(end("The knight bought a dragon.").differs)
        // Words that were never said after all.
        #expect(end("The night fought").differs)
        #expect(end("The night fought").rest == "")
        // Nothing was drawn, so nothing can be wrong.
        let none = Feed3(.calm)
        none.hear(settled: "a", tail: "cat", at: 1)
        let e = none.end("A dog and a bird")
        #expect(e.rest == "A dog and a bird")
        #expect(!e.differs)
    }
}

@Suite struct WordsTests3 {
    @Test(arguments: [("Undo.", Words.Command.undo), ("please undo that", .undo), ("Okay, take that back!", .undo), ("撤销", .undo), ("请撤回一下。", .undo), ("Redo", .redo), ("bring it back please", .redo), ("重做", .redo),
                      ("Stop!", .stop), ("stop drawing now", .stop), ("别画了", .stop), ("Next page, please.", .next), ("下一页", .next), ("go back", .previous), ("上一页吧", .previous),
                      ("page 3", .page(3)), ("Go to page two.", .page(2)), ("go back to page one", .page(1)), ("show me page 12", .page(12)), ("回到第三页", .page(3)), ("请翻到第12页", .page(12)),
                      ("new page", .newPage), ("新的一页", .newPage), ("Start a new board", .newBoard), ("新画板", .newBoard), ("Read it to me", .readAloud), ("读给我听", .readAloud)])
    func plainOnesAreDone(_ text: String, _ command: Words.Command) { #expect(Words.command(text) == command) }

    @Test(arguments: ["and then he went back", "The bus stop is empty", "Draw a stop sign", "Next to the house is a tree", "the next day it rained", "He turned to page 3 of the book", "She got a new board for surfing", "Stop the thief, cried the king",
                      "undo the knot in the rope", "Write page 3 at the top", "Take that back to the shop", "read it to me, said the child", "他停下来看花", "国王回到第三页的故事", "下一页写着一个秘密", "", "...", "第零页"])
    func aStoryIsNot(_ text: String) { #expect(Words.command(text) == nil) }
}

import Foundation
import Testing

private typealias K = BoardKit

@Suite struct PaperTests {
    @Test func aDarkBoardStaysDarkFromPageToPage() {
        var first = BoardPage(steps: [K.step(1, "hill", [K.box(100, 100, 300, 300, .green, solid: true)])])
        first.base = .night
        let out = K.feed(K.answer(K.mark(page: 2, title: "Next", name: "star", K.b(100, 100, 200, 200, "strong ink"))), to: K.board(first), chunk: 9).board
        #expect(first.paper == .night && out.pages[1].paper == .night)
        #expect(out.pages[1].told(2).contains("NIGHT"))
        // Black on dark paper is white, and it is remembered so.
        #expect(out.pages[1].items[0].inkedOn == .night)
        let day = K.feed(K.answer(K.mark(page: 2, title: "Day", name: "sun", #"{"k":"paper","to":"light"}"#, K.b(100, 100, 200, 200, "yellow"))), to: K.board(first)).board
        #expect(day.pages[1].paper == .light)
    }
    @Test func olderBoardsHaveCreamPaper() throws {
        let old = try JSONDecoder().decode(BoardPage.self, from: Data(#"{"id":"\(UUID().uuidString)","title":"","steps":[],"photos":[]}"#.replacing("\\(UUID().uuidString)", with: UUID().uuidString).utf8))
        #expect(old.paper == .light)
    }
    @Test func theSettingsAreFound() {
        #expect(SettingsPage.found("headphones").map(\.page) == [.voice])
        #expect(Set(SettingsPage.found("speed").map(\.page)) == [.account, .voice, .chalk])
        #expect(SettingsPage.found("microphone silence").count == 1 && SettingsPage.found("zebra").isEmpty && SettingsPage.found(" ").isEmpty)
        #expect(SettingsPage.allCases.allSatisfy { !$0.words.isEmpty })
    }
}

import Foundation
import Testing

struct StoreShelfTests {
    private func day(_ text: String) -> Date { try! Date(text + ":00Z", strategy: .iso8601) }
    private func card(_ title: String, topic: String = "", _ modified: String = "2026-12-01T10:00", folder: String? = nil, place: Double? = nil, words: String = "") -> BoardCard {
        var c = BoardCard(id: UUID(), title: title, topic: topic, modified: day(modified), words: words)
        (c.folder, c.place) = (folder, place)
        return c
    }
    private func shape(_ groups: [Shelf.Group]) -> [String] { groups.map { "\($0.name): \($0.cards.map(\.name).joined(separator: " "))" } }
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); (c.timeZone, c.firstWeekday, c.minimumDaysInFirstWeek) = (.gmt, 2, 4); return c }

    @Test func theLibraryBeginsWithTheNewest() {
        #expect(Shelf.usual == .date)
    }
    @Test func byTopic() {
        let cards = [card("a", topic: "space", "2026-12-03T10:00"), card("b", topic: "Animals"), card("c"), card("d", topic: "Space", "2026-12-02T10:00"), card("e", topic: "Zoo")]
        #expect(shape(Shelf.groups(cards, by: .topic)) == ["Animals: b", "space: a d", "Zoo: e", "Other: c"])
    }
    @Test func ownTopicCounts() {
        var c = card("a", topic: "Animals")
        c.ownTopic = "Pets"
        #expect(shape(Shelf.groups([c, card("b", topic: "Animals")], by: .topic)) == ["Animals: b", "Pets: a"])
    }
    @Test func byDate() {
        // A Wednesday.
        let now = day("2026-12-16T12:00")
        let cards = [card("early", "2026-12-01T00:00"), card("monday", "2026-12-14T00:00"), card("sunday", "2026-12-13T23:59"), card("morning", "2026-12-16T00:00"), card("noon", "2026-12-16T11:59"), card("november", "2026-11-30T23:59"), card("lastYear", "2025-12-16T12:00")]
        #expect(shape(Shelf.groups(cards, by: .date, now: now, calendar: calendar)) == ["Today: noon morning", "This week: monday", "This month: sunday early", "Earlier: november lastYear"])
        // The week goes on over New Year.
        #expect(shape(Shelf.groups([card("a", "2026-12-30T10:00"), card("b", "2026-12-26T10:00")], by: .date, now: day("2027-01-01T09:00"), calendar: calendar)) == ["This week: a", "Earlier: b"])
        // The day is the one of where somebody is.
        var china = calendar
        china.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        #expect(shape(Shelf.groups([card("late", "2026-12-15T17:00")], by: .date, now: now, calendar: china)) == ["Today: late"])
    }
    @Test func dateIgnoresTheOrderByHand() {
        let cards = [card("old", "2026-12-16T08:00", place: 0), card("new", "2026-12-16T09:00", place: 1)]
        #expect(shape(Shelf.groups(cards, by: .date, now: day("2026-12-16T12:00"), calendar: calendar)) == ["Today: new old"])
    }
    @Test func byFolder() {
        let cards = [card("a", folder: "Trips"), card("b"), card("c", folder: "Forgotten"), card("d", folder: "Trips", place: 0)]
        // Folders in their own order, also empty ones; one that is only named by a board is not lost.
        #expect(Shelf.groups(cards, by: .folder, folders: ["Trips", "Empty"]).map(\.name) == ["Trips", "Empty", "Forgotten", Shelf.loose])
        #expect(shape(Shelf.groups(cards, by: .folder, search: "b", folders: ["Trips", "Empty"])) == ["\(Shelf.loose): b"])
        #expect(Shelf.groups([], by: .folder, folders: ["Empty"]).map(\.name) == ["Empty"])
    }
    @Test func byHand() {
        let cards = [card("third", "2026-12-09T10:00", place: 2), card("first", "2026-12-01T10:00", place: 0), card("second", "2026-12-05T10:00", place: 1)]
        #expect(shape(Shelf.groups(cards, by: .topic)) == ["Other: first second third"])
        // Among those nobody has placed the date counts, and they do not mix with the others.
        let names = Shelf.groups(cards + [card("x", "2026-12-02T10:00"), card("y", "2026-12-08T10:00")], by: .topic)[0].cards.map(\.name)
        #expect(names == ["y", "x", "first", "second", "third"] || names == ["first", "second", "third", "y", "x"])
    }
    @Test func droppedBeforeAnother() {
        var cards = ["a", "b", "c", "d"].map { card($0) }
        func drop(_ moving: Int, before target: Int?) -> String {
            let places = Dictionary(uniqueKeysWithValues: Shelf.place(before: target.map { cards[$0].id }, in: cards, moving: cards[moving].id))
            #expect(places.count == cards.count)
            for i in cards.indices { cards[i].place = places[cards[i].id] }
            cards = Shelf.groups(cards, by: .topic)[0].cards
            return cards.map(\.name).joined()
        }
        #expect(drop(3, before: 0) == "dabc")
        #expect(drop(0, before: 2) == "adbc")
        #expect(drop(0, before: nil) == "dbca")
        #expect(drop(2, before: 1) == "dcba")
        // From another group.
        let new = card("new")
        #expect(Shelf.place(before: cards[1].id, in: cards, moving: new.id).map(\.0) == [cards[0].id, new.id, cards[1].id, cards[2].id, cards[3].id])
        #expect(Shelf.place(before: nil, in: [], moving: new.id).map(\.0) == [new.id])
    }
    @Test func orderByHandIsKeptOverARestart() async {
        let folder = StoreFolder(), store = BoardStore(folder.url), boards = ["a", "b", "c"].map { storeBoard($0) }
        for b in boards { store.save(b, history: History(), firstPage: b.pages[0]) }
        for (id, place) in Shelf.place(before: boards[0].id, in: Shelf.groups(store.cards, by: .topic)[0].cards, moving: boards[1].id) { store.arrange(id) { $0.place = place } }
        let names = Shelf.groups(store.cards, by: .topic)[0].cards.map(\.name)
        await store.finishWriting()
        #expect(names.firstIndex(of: "b")! + 1 == names.firstIndex(of: "a")!)
        #expect(Shelf.groups(folder.again().cards, by: .topic)[0].cards.map(\.name) == names)
    }
    @Test func search() async {
        let folder = StoreFolder(), store = BoardStore(folder.url)
        var board = storeBoard("Café", topic: "Animals", said: "The tiger sleeps under a palm.")
        board.pages[0].photos = [Photo(box: .init(x: 0, y: 0, width: 0.2, height: 0.2), words: "ZOO ENTRANCE")]
        board.said = [Board.Said(text: "画一只老虎")]
        store.save(board, history: History(), firstPage: board.pages[0])
        await store.finishWriting()
        let card = folder.again().cards[0]
        for word in ["cafe", "TIGER", "animals", "whiskers", "entrance", "老虎", "palm tiger", " sleeps  cafe ", "The cat"] { #expect(card.matches(word), "\(word)") }
        #expect(!card.matches("tiger lion"))
        #expect(Shelf.groups([card], by: .topic, search: "lion").isEmpty)
        var other = card
        (other.id, other.trashed) = (UUID(), .now)
        #expect(Shelf.groups([card, other], by: .date, search: "tiger").flatMap(\.cards).map(\.id) == [card.id], "The trash is not searched with the library")
    }
}

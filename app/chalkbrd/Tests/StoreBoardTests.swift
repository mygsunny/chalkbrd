import Foundation
import Testing

/// A folder of its own for each test, gone afterwards.
final class StoreFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "chalkbrd-test-\(UUID().uuidString)", directoryHint: .isDirectory)
    init() { try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: url) }
    var boards: URL { url.appending(path: "Boards", directoryHint: .isDirectory) }
    func file(_ id: UUID, _ name: String) -> URL { boards.appending(path: id.uuidString).appending(path: name) }
    /// The library as the next launch finds it.
    func again() -> BoardStore { let s = BoardStore(url); s.load(); return s }
    /// A board whose files are written by hand, not by the app.
    func write(card: [String: Any], pages: Data? = nil) throws {
        let id = UUID(uuidString: card["id"] as! String)!
        try FileManager.default.createDirectory(at: boards.appending(path: id.uuidString), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: card).write(to: file(id, "card.json"))
        try pages?.write(to: file(id, "pages.json"))
    }
}
func storeBoard(_ title: String, topic: String = "", said: String = "A cat sits on a wall.") -> Board {
    var board = Board()
    (board.title, board.topic) = (title, topic)
    board.pages = [BoardPage(title: "The cat", steps: [Step(id: 1, name: "cat", say: said, sketch: [
        PadItem(shape: .box(CGRect(x: 0.2, y: 0.2, width: 0.2, height: 0.1), round: true), text: "Whiskers", color: .orange, isQuiet: false),
        PadItem(shape: .line([CGPoint(x: 0.1, y: 0.4), CGPoint(x: 0.9, y: 0.4)], tip: true, closed: false, smooth: false), text: "", color: nil, isQuiet: true),
    ])])]
    return board
}
private func json(_ card: BoardCard) throws -> [String: Any] { try JSONSerialization.jsonObject(with: JSONEncoder().encode(card)) as! [String: Any] }

struct StoreBoardTests {
    let folder = StoreFolder()

    @Test func boardComesBackWithPhotosAndUndo() async throws {
        let store = BoardStore(folder.url), photo = UUID(), jpeg = Data([0xff, 0xd8, 1, 2, 3])
        let first = storeBoard("Cats", topic: "Animals")
        var board = first, history = History()
        history.note(first, group: 1, name: "Draw a dog")
        board.pages[0].photos = [Photo(id: photo, box: CGRect(x: 0.5, y: 0.1, width: 0.3, height: 0.2), words: "BEWARE")]
        board.pages.append(BoardPage(title: "Night", steps: [Step(id: 2, name: "moon", sketch: [PadItem(paper: .night)], tile: 1)], tiles: [Tile(id: 1, [2, 1, 2, 2])!]))
        board.style = .crayon
        try store.keep(photo: photo, jpeg, of: board.id)
        store.picture = { _ in Data([9, 9]) }
        store.save(board, history: history, firstPage: board.pages[0])
        await store.finishWriting()
        #expect(store.problem == nil)

        let later = folder.again()
        let card = try #require(later.card(board.id))
        #expect(card.name == "Cats" && card.subject == "Animals" && card.pages == 2)
        let (read, saved) = try later.load(board.id)
        var back = saved
        #expect(read == board)
        #expect(later.photo(photo, of: board.id) == jpeg)
        #expect(try Data(contentsOf: later.pictureFile(board.id)) == Data([9, 9]))
        #expect(back.past.last?.name == "Draw a dog")
        let undone = back.undo(read)
        #expect(undone?.pages == first.pages, "Undo goes on after the app was quit")
        let redone = back.redo(try #require(undone), group: 9)
        #expect(redone?.pages == board.pages)
    }

    @Test func voiceComesBack() async throws {
        let store = BoardStore(folder.url), board = storeBoard("Cats"), n = 9_600
        let low = (0..<n).map { Float(sin(Double($0) * 2 * .pi * 220 / 24_000)) * 0.5 }, high = (0..<n * 2).map { Float(sin(Double($0) * 2 * .pi * 880 / 24_000)) * 0.5 }
        store.saveVoice(board.id, [("Nobody knows this board.", low)])
        await store.finishWriting()
        #expect(!FileManager.default.fileExists(atPath: folder.boards.path), "No voice without its board")
        store.save(board, history: History(), firstPage: board.pages[0])
        store.saveVoice(board.id, [("One.", low), ("Two.", high)])
        await store.finishWriting()
        let heard = await folder.again().voice(board.id)
        #expect(heard.map(\.text) == ["One.", "Two."])
        #expect(heard.map(\.samples.count) == [n, n * 2])
        // The right sound with each sentence: how often it crosses zero tells how high it is.
        func crossings(_ s: [Float]) -> Double { Double(zip(s, s.dropFirst()).count { ($0 < 0) != ($1 < 0) }) / Double(s.count) * 24_000 / 2 }
        try #require(heard.count == 2)
        #expect(abs(crossings(heard[0].samples) - 220) < 30)
        #expect(abs(crossings(heard[1].samples) - 880) < 60)
    }

    @Test func lastSaveWins() async throws {
        let store = BoardStore(folder.url)
        var board = storeBoard("0")
        for i in 1...12 { board.title = "\(i)"; store.save(board, history: History(), firstPage: board.pages[0]) }
        await store.finishWriting()
        #expect(store.cards.count == 1)
        let later = folder.again()
        #expect(later.card(board.id)?.title == "12")
        #expect(try later.load(board.id).0.title == "12")
    }

    @Test func boardWithoutUndoFileStillOpens() async throws {
        let store = BoardStore(folder.url), board = storeBoard("Cats")
        store.save(board, history: History(), firstPage: board.pages[0])
        await store.finishWriting()
        try Data("nonsense".utf8).write(to: folder.file(board.id, "undo.json"))
        let (read, history) = try folder.again().load(board.id)
        #expect(read == board && !history.canUndo)
    }

    @Test func newerBoardIsShownNotOpened() async throws {
        var card = BoardCard(id: UUID(), title: "From the future")
        card.format = Board.format + 1
        var all = try json(card)
        all["hologram"] = ["depth": 3]
        try folder.write(card: all, pages: JSONEncoder().encode(storeBoard("From the future")))
        let before = try Data(contentsOf: folder.file(card.id, "card.json"))
        let store = folder.again()
        #expect(store.card(card.id)?.isNewer == true)
        #expect(Shelf.groups(store.cards, by: .topic).flatMap(\.cards).map(\.name) == ["From the future"])
        #expect(throws: BoardStore.TooNew.self) { try store.load(card.id) }
        // Nothing is written into what this app does not fully know.
        store.arrange(card.id) { $0.favourite = true }
        await store.finishWriting()
        #expect(try Data(contentsOf: folder.file(card.id, "card.json")) == before)
    }

    @Test func newerPagesUnderAnOldCardAreNotOpened() throws {
        let id = UUID()
        // Not even readable as a board of today.
        try folder.write(card: json(BoardCard(id: id)), pages: Data(#"{"format": 7, "pages": "elsewhere"}"#.utf8))
        #expect(throws: BoardStore.TooNew.self) { try folder.again().load(id) }
    }

    @Test func brokenFilesAreIgnored() async throws {
        let store = BoardStore(folder.url), good = storeBoard("Good")
        store.save(good, history: History(), firstPage: good.pages[0])
        await store.finishWriting()
        for (name, text) in [("broken", "{\"id\": "), ("empty", ""), ("other", "[1, 2]")] {
            let to = folder.boards.appending(path: name)
            try FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: to.appending(path: "card.json"))
        }
        try FileManager.default.createDirectory(at: folder.boards.appending(path: "nothing"), withIntermediateDirectories: true)
        try Data().write(to: folder.boards.appending(path: ".DS_Store"))
        #expect(folder.again().cards.map(\.name) == ["Good"])
        // A card is there, its pages are not: an error, no crash and no empty board in its place.
        try Data("{}".utf8).write(to: folder.file(good.id, "pages.json"))
        #expect(throws: (any Error).self) { try folder.again().load(good.id) }
    }

    @Test func failedSaveIsTold() async throws {
        // A file lies where the folder should be.
        try Data().write(to: folder.boards)
        let store = BoardStore(folder.url), board = storeBoard("Cats")
        store.save(board, history: History(), firstPage: board.pages[0])
        await store.finishWriting()
        #expect(store.problem != nil)
        try FileManager.default.removeItem(at: folder.boards)
        store.save(board, history: History(), firstPage: board.pages[0])
        await store.finishWriting()
        #expect(store.problem == nil)
    }

    @Test func trashRestoreDelete() async throws {
        let store = BoardStore(folder.url), a = storeBoard("A"), b = storeBoard("B")
        for x in [a, b] { store.save(x, history: History(), firstPage: x.pages[0]) }
        store.delete([a.id])
        #expect(store.has(a.id), "Only what is in the trash can be deleted")
        store.trash(a.id)
        await store.finishWriting()
        var later = folder.again()
        #expect(later.card(a.id)?.trashed != nil)
        #expect(Shelf.groups(later.cards, by: .topic).flatMap(\.cards).map(\.name) == ["B"])
        later.restore(a.id)
        await later.finishWriting()
        later = folder.again()
        #expect(later.card(a.id)?.trashed == nil)
        #expect(try later.load(a.id).0 == a)
        later.trash(a.id)
        await later.finishWriting()
        later.delete([a.id, b.id])
        await later.finishWriting()
        #expect(later.cards.map(\.name) == ["B"])
        #expect(folder.again().cards.map(\.name) == ["B"])
        #expect(!FileManager.default.fileExists(atPath: folder.boards.appending(path: a.id.uuidString).path))
    }

    @Test func deletedBoardDoesNotComeBackFromAnUnfinishedSave() async throws {
        let store = BoardStore(folder.url)
        var board = storeBoard("Gone")
        store.save(board, history: History(), firstPage: board.pages[0])
        await store.finishWriting()
        // Long enough to write that the deletion comes in between.
        board.pages = (0..<400).map { i in var p = board.pages[0].copy; p.steps[0].id = i; p.steps[0].sketch = Array(repeating: p.steps[0].sketch[0], count: 40); return p }
        store.save(board, history: History(), firstPage: board.pages[0])
        store.trash(board.id)
        store.delete([board.id])
        await store.finishWriting()
        // Depending on who is faster it comes back, or the save fails and says so.
        #expect(!store.has(board.id) && folder.again().cards.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: folder.boards.appending(path: board.id.uuidString).path))
        #expect(store.problem == nil)
    }

    @Test func movingTheLibraryTakesEverythingAlong() async throws {
        let store = BoardStore(folder.url), board = storeBoard("Cats"), photo = UUID(), other = StoreFolder()
        store.save(board, history: History(), firstPage: board.pages[0])
        try store.keep(photo: photo, Data([1, 2, 3]), of: board.id)
        store.saveVoice(board.id, [("One.", [Float](repeating: 0.1, count: 9_600))])
        store.arrange(board.id) { ($0.folder, $0.place) = ("Mine", 3) }
        await store.finishWriting()
        // One that is there already stays as it is.
        let there = BoardStore(other.url), old = storeBoard("Already here")
        there.save(old, history: History(), firstPage: old.pages[0])
        await there.finishWriting()

        try await store.move(to: other.url)
        #expect(Set(store.cards.map(\.name)) == ["Cats", "Already here"])
        #expect(folder.again().cards.isEmpty)
        let later = other.again()
        #expect(try later.load(board.id).0 == board)
        #expect(later.photo(photo, of: board.id) == Data([1, 2, 3]))
        #expect(await later.voice(board.id).map(\.text) == ["One."])
        #expect(later.card(board.id)?.folder == "Mine" && later.card(board.id)?.place == 3)
        // What is saved from now on goes to the new place.
        var changed = board
        changed.title = "More cats"
        store.save(changed, history: History(), firstPage: changed.pages[0])
        await store.finishWriting()
        #expect(other.again().card(board.id)?.name == "More cats")
        #expect(folder.again().cards.isEmpty)
        try await store.move(to: other.url)
        #expect(store.cards.count == 2, "To where it is already: nothing happens")
    }

    @Test func savingKeepsWhatWasArrangedByHand() async throws {
        let store = BoardStore(folder.url)
        var board = storeBoard("Told by the AI", topic: "Animals")
        store.save(board, history: History(), firstPage: board.pages[0])
        let created = try #require(store.card(board.id)?.created), modified = try #require(store.card(board.id)?.modified)
        store.arrange(board.id) { ($0.folder, $0.place, $0.ownTopic, $0.ownTitle, $0.favourite) = ("Mine", 2, "Pets", "My cat", true) }
        #expect(store.card(board.id)?.modified == modified, "Putting in order is no change of the board")
        (board.title, board.topic) = ("Another title", "Another topic")
        board.pages.append(BoardPage())
        store.save(board, history: History(), firstPage: board.pages[0])
        await store.finishWriting()
        let card = try #require(folder.again().card(board.id))
        #expect(card.name == "My cat" && card.subject == "Pets" && card.folder == "Mine" && card.place == 2 && card.favourite && card.pages == 2)
        #expect(card.title == "Another title" && abs(card.created.timeIntervalSince(created)) < 0.001)
        // Without its own name again, the AI's comes back.
        store.arrange(board.id) { ($0.ownTitle, $0.ownTopic) = (nil, nil) }
        #expect(store.card(board.id)?.name == "Another title" && store.card(board.id)?.subject == "Another topic")
    }

    @Test func newestFirst() async throws {
        let store = BoardStore(folder.url), a = storeBoard("A"), b = storeBoard("B")
        for x in [a, b, a] { store.save(x, history: History(), firstPage: x.pages[0]); try await Task.sleep(for: .milliseconds(5)) }
        #expect(store.cards.map(\.name) == ["A", "B"])
        await store.finishWriting()
        #expect(folder.again().cards.map(\.name) == ["A", "B"])
    }

    @Test func startsQuicklyWithManyBoards() throws {
        var board = storeBoard("Many")
        let step = board.pages[0].steps[0]
        board.pages = (0..<20).map { p in BoardPage(title: "Page \(p)", steps: (0..<6).map { var s = step; s.id = p * 6 + $0; s.sketch = Array(repeating: step.sketch, count: 7).flatMap(\.self); return s }) }
        let pages = try JSONEncoder().encode(board), words = String(board.words.prefix(20_000))
        for i in 0..<200 { try folder.write(card: json(BoardCard(id: UUID(), title: "Board \(i)", topic: "Topic \(i % 9)", pages: 20, words: words)), pages: pages) }
        let store = BoardStore(folder.url), clock = ContinuousClock()
        var groups: [Shelf.Group] = []
        let time = try clock.measure {
            store.load()
            groups = Shelf.groups(store.cards, by: .topic)
            _ = try store.load(store.cards[0].id)
        }
        #expect(store.cards.count == 200 && groups.count == 9)
        #expect(time < .seconds(2), "\(time)")
    }
}

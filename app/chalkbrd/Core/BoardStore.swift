import CoreGraphics
import Foundation
import Observation

/// What the library knows of a board without opening it.
nonisolated struct BoardCard: Codable, Equatable, Identifiable {
    var format = Board.format
    var id: UUID
    var title = "", topic = ""
    var created = Date.now, modified = Date.now
    var pages = 1
    /// Put there by hand: a folder, a place among the others, a topic of one's own.
    var folder: String?, place: Double?, ownTopic: String?, ownTitle: String?
    var favourite = false
    var trashed: Date?
    /// All words on it, to look for.
    var words = ""
    var name: String { ownTitle ?? (title.isEmpty ? "Untitled" : title) }
    var subject: String { let t = ownTopic ?? topic; return t.isEmpty ? "Other" : t }
    var isNewer: Bool { format > Board.format }
    func matches(_ search: String) -> Bool { let all = [name, subject, folder ?? "", words].joined(separator: " "); return search.split(separator: " ").allSatisfy { all.localizedStandardContains($0) } }
}

/// One folder for each board: `card.json` is read at the start, `pages.json` and `undo.json` only when it is opened, the photos when they are seen.
@Observable final class BoardStore {
    private(set) var cards: [BoardCard] = []
    private(set) var problem: String?
    @ObservationIgnored private(set) var folder: URL
    /// The first page as a picture. Set by the app; tests go without.
    @ObservationIgnored var picture: (Board) -> Data? = { _ in nil }
    @ObservationIgnored private var writing: Task<Void, Never>?

    init(_ library: URL) { folder = library.appending(path: "Boards", directoryHint: .isDirectory) }
    /// A version to try beside the usual one keeps boards of its own: the older one could not read all of them.
    static let isBeta = Bundle.main.bundleIdentifier == "com.chalkbrd.beta"
    static var standard: URL { URL.applicationSupportDirectory.appending(path: isBeta ? "chalkbrd Beta" : "chalkbrd", directoryHint: .isDirectory) }

    private func url(_ id: UUID) -> URL { folder.appending(path: id.uuidString, directoryHint: .isDirectory) }
    private func file(_ id: UUID, _ name: String) -> URL { url(id).appending(path: name) }
    func pictureFile(_ id: UUID) -> URL { file(id, "first.jpg") }
    func has(_ id: UUID) -> Bool { cards.contains { $0.id == id } }
    func card(_ id: UUID) -> BoardCard? { cards.first { $0.id == id } }

    func load() {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        cards = all.compactMap { (try? Data(contentsOf: $0.appending(path: "card.json"))).flatMap { try? JSONDecoder().decode(BoardCard.self, from: $0) } }.sorted { $0.modified > $1.modified }
    }
    /// The whole library goes to another folder, photos and voice with it: first all of it is copied, then the new place counts, then the old one is cleared.
    func move(to library: URL) async throws {
        let new = library.appending(path: "Boards", directoryHint: .isDirectory), old = folder
        guard new.standardizedFileURL != old.standardizedFileURL else { return }
        await finishWriting()
        let copied = try await Task.detached { () throws -> [URL] in
            let files = FileManager.default
            try files.createDirectory(at: new, withIntermediateDirectories: true)
            var made: [URL] = [], from: [URL] = []
            do {
                for one in (try? files.contentsOfDirectory(at: old, includingPropertiesForKeys: nil)) ?? [] {
                    let to = new.appending(path: one.lastPathComponent)
                    // One that is there already is another copy of the same board: neither is touched.
                    guard !files.fileExists(atPath: to.path) else { continue }
                    try files.copyItem(at: one, to: to)
                    made.append(to)
                    from.append(one)
                }
            } catch { for one in made { try? files.removeItem(at: one) }; throw error }
            return from
        }.value
        folder = new
        load()
        await Task.detached { for one in copied { try? FileManager.default.removeItem(at: one) } }.value
    }

    struct TooNew: LocalizedError { var errorDescription: String? { "This board needs a newer chalkbrd." } }
    func load(_ id: UUID) throws -> (Board, History) {
        if card(id)?.isNewer == true { throw TooNew() }
        // Its last state may still be on the way to the disk.
        if let new = unsaved[id] { return (new.board, new.history) }
        let data = try Data(contentsOf: file(id, "pages.json"))
        struct Head: Codable { var format: Int }
        if let head = try? JSONDecoder().decode(Head.self, from: data), head.format > Board.format { throw TooNew() }
        let board = try JSONDecoder().decode(Board.self, from: data)
        return (board, (try? Data(contentsOf: file(id, "undo.json"))).flatMap { try? JSONDecoder().decode(History.self, from: $0) } ?? History())
    }
    @ObservationIgnored private var unsaved: [UUID: (board: Board, history: History, count: Int)] = [:]
    @ObservationIgnored private var count = 0
    /// Goes up when the picture of a board was written anew.
    private(set) var drawn: [UUID: Int] = [:]
    /// Written away from the main thread, one after the other.
    func save(_ board: Board, history: History, firstPage: BoardPage) {
        var card = card(board.id) ?? BoardCard(id: board.id)
        (card.title, card.topic, card.modified, card.pages, card.words) = (board.title, board.topic, .now, board.pages.count, String(board.words.prefix(20_000)))
        // What is drawn on is no trash.
        if !board.isEmpty { card.trashed = nil }
        put(card)
        count += 1
        let mine = count
        unsaved[board.id] = (board, history, mine)
        let folder = url(board.id), picture = picture(board), before = writing
        writing = Task.detached(priority: .utility) { [weak self] in
            await before?.value
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try JSONEncoder().encode(board).write(to: folder.appending(path: "pages.json"), options: .atomic)
                try JSONEncoder().encode(history).write(to: folder.appending(path: "undo.json"), options: .atomic)
                if let picture { try picture.write(to: folder.appending(path: "first.jpg"), options: .atomic) }
                try JSONEncoder().encode(card).write(to: folder.appending(path: "card.json"), options: .atomic)
                await MainActor.run { self?.problem = nil; self?.drawn[board.id, default: 0] += 1; if self?.unsaved[board.id]?.count == mine { self?.unsaved[board.id] = nil } }
            } catch { let text = "The board could not be saved. \(error.localizedDescription)"; await MainActor.run { self?.problem = text } }
        }
    }
    func finishWriting() async { await writing?.value }
    private func put(_ card: BoardCard) {
        if let i = cards.firstIndex(where: { $0.id == card.id }) { cards[i] = card } else { cards.append(card) }
        cards.sort { $0.modified > $1.modified }
    }
    /// What is put in order by hand. It does not count as a change of the board.
    func arrange(_ id: UUID, _ how: (inout BoardCard) -> Void) {
        guard let i = cards.firstIndex(where: { $0.id == id }), !cards[i].isNewer else { return }
        how(&cards[i])
        let card = cards[i], to = file(id, "card.json"), before = writing
        writing = Task.detached { await before?.value; try? JSONEncoder().encode(card).write(to: to, options: .atomic) }
    }
    func trash(_ id: UUID) { arrange(id) { $0.trashed = .now } }
    func restore(_ id: UUID) { arrange(id) { $0.trashed = nil } }
    /// For good.
    func delete(_ ids: [UUID]) {
        for id in ids where card(id)?.trashed != nil {
            guard let card = card(id) else { continue }
            cards.removeAll { $0.id == id }
            unsaved[id] = nil
            let folder = url(id), before = writing
            // After all that is still being written, or that would bring it back.
            writing = Task.detached { [weak self] in
                await before?.value
                do { try FileManager.default.removeItem(at: folder) } catch CocoaError.fileNoSuchFile {} catch { let text = error.localizedDescription; await MainActor.run { self?.problem = text; self?.put(card) } }
            }
        }
    }

    // MARK: Photos

    @ObservationIgnored private var photos: [UUID: Data] = [:]
    func keep(photo: UUID, _ jpeg: Data, of board: UUID) throws {
        let to = url(board).appending(path: "photos", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
        try jpeg.write(to: to.appending(path: "\(photo.uuidString).jpg"), options: .atomic)
        photos[photo] = jpeg
    }
    /// Its file lies beside this board, and is not only remembered from another one.
    func keeps(photo: UUID, of board: UUID) -> Bool { FileManager.default.fileExists(atPath: url(board).appending(path: "photos/\(photo.uuidString).jpg").path) }
    func photo(_ id: UUID, of board: UUID) -> Data? {
        if let known = photos[id] { return known }
        let found = try? Data(contentsOf: url(board).appending(path: "photos/\(id.uuidString).jpg"))
        if photos.count > 12 { photos = [:] }
        photos[id] = found
        return found
    }

    // MARK: The voice

    @ObservationIgnored private var voiced: [UUID: Set<String>] = [:]
    /// The sentences as they were heard, so that a board is read again in the same voice, at once and without a network.
    func saveVoice(_ id: UUID, _ sentences: [(text: String, samples: [Float])]) {
        guard has(id), !sentences.isEmpty, !Set(sentences.map(\.text)).isSubset(of: voiced[id] ?? []) else { return }
        voiced[id] = Set(sentences.map(\.text))
        let sound = file(id, "voice.m4a"), index = file(id, "voice.json"), before = writing
        writing = Task.detached(priority: .utility) { await before?.value; try? SoundMemory.write(sentences, to: sound, index: index) }
    }
    func lacksVoice(_ id: UUID, _ texts: [String]) -> Bool { !texts.isEmpty && has(id) && !Set(texts).isSubset(of: voiced[id] ?? []) }
    func voice(_ id: UUID) async -> [(text: String, samples: [Float])] {
        let sound = file(id, "voice.m4a"), index = file(id, "voice.json")
        let found = await Task.detached { SoundMemory.read(sound, index: index) }.value
        voiced[id] = Set(found.map(\.text))
        return found
    }
}

/// The library as it is laid out.
enum Shelf {
    /// How the library is arranged until somebody chooses another way: the newest boards first.
    static let usual = Order.date
    enum Order: String, Codable, CaseIterable { case topic, date, folder; var title: String { switch self { case .topic: "Topic"; case .date: "Date"; case .folder: "My folders" } } }
    struct Group: Equatable, Identifiable { var id: String { name }; var name: String, cards: [BoardCard] }
    static let loose = "Not in a folder"
    static func groups(_ cards: [BoardCard], by order: Order, search: String = "", folders: [String] = [], now: Date = .now, calendar: Calendar = .current) -> [Group] {
        let there = cards.filter { $0.trashed == nil && (search.isEmpty || $0.matches(search)) }
        // New boards in front, then those that somebody has put in an order.
        func sorted(_ all: [BoardCard]) -> [BoardCard] { all.sorted { a, b in switch (a.place, b.place) { case (let x?, let y?): x < y; case (_?, nil): false; case (nil, _?): true; case (nil, nil): a.modified > b.modified } } }
        switch order {
        case .date:
            func name(_ d: Date) -> String {
                if calendar.isDate(d, inSameDayAs: now) { return "Today" }
                if calendar.isDate(d, equalTo: now, toGranularity: .weekOfYear) { return "This week" }
                return calendar.isDate(d, equalTo: now, toGranularity: .month) ? "This month" : "Earlier"
            }
            let all = Dictionary(grouping: there) { name($0.modified) }
            return ["Today", "This week", "This month", "Earlier"].compactMap { n in all[n].map { Group(name: n, cards: $0.sorted { $0.modified > $1.modified }) } }
        case .topic:
            let all = Dictionary(grouping: there) { $0.subject.lowercased() }
            return all.values.map { Group(name: $0[0].subject, cards: sorted($0)) }.sorted { ($0.name == "Other" ? 1 : 0, $0.name.lowercased()) < ($1.name == "Other" ? 1 : 0, $1.name.lowercased()) }
        case .folder:
            let all = Dictionary(grouping: there) { $0.folder ?? loose }, folders = folders.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }, names = (folders + all.keys.filter { $0 != loose && !folders.contains($0) }.sorted())
            return (names.map { Group(name: $0, cards: sorted(all[$0] ?? [])) } + (all[loose].map { [Group(name: loose, cards: sorted($0))] } ?? [])).filter { search.isEmpty || !$0.cards.isEmpty }
        }
    }
    /// The place of a card that is dropped before another one, or at the end.
    static func place(before target: UUID?, in cards: [BoardCard], moving id: UUID) -> [(UUID, Double)] {
        var order = cards.map(\.id).filter { $0 != id }
        let at = target.flatMap { order.firstIndex(of: $0) } ?? order.count
        order.insert(id, at: at)
        return order.enumerated().map { ($0.element, Double($0.offset)) }
    }
}

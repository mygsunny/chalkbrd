import Foundation

/// Decides which words go to the AI while somebody talks: only what the recogniser has settled, a thought at a time, or what is there when they pause.
/// Words are counted, not letters, as the recogniser may still change how it writes them.
nonisolated struct LiveFeed {
    /// How soon it begins to draw.
    enum Eagerness: String, Codable, CaseIterable {
        case eager, normal, calm
        var title: String { switch self { case .eager: "Right away"; case .normal: "After a sentence"; case .calm: "When I pause" } }
        /// The fewest words that go without a pause: the first time, and later ones.
        var first: Int { switch self { case .eager: 4; case .normal: 7; case .calm: .max } }
        var later: Int { switch self { case .eager: 8; case .normal: 14; case .calm: .max } }
        /// A pause this long sends what is there, settled or not.
        var pause: Double { switch self { case .eager: 0.9; case .normal: 1.2; case .calm: 1.6 } }
    }
    var eagerness = Eagerness.normal
    private(set) var settled = "", tail = "", sent = 0, chunks: [String] = []
    private var changed = 0.0, sentences = 0
    /// Goes up with every pause: what was drawn between two of them is undone at one go.
    private(set) var group = 0
    private var isPaused = false
    /// Words that belong to the board before, when a new one was begun in the middle of a story.
    private var skipped = 0
    mutating func beginAnew() { (skipped, chunks) = (sent, []); group += 1 }

    init(_ eagerness: Eagerness = .normal, at now: Double = 0) { (self.eagerness, changed) = (eagerness, now) }
    var text: String { Self.join(settled, tail) }
    static func join(_ a: String, _ b: String) -> String { a.isEmpty || b.isEmpty ? a + b : a + (Phrase.isChinese(a) && Phrase.isChinese(b) ? "" : " ") + b }

    /// Where each word ends. A Chinese character counts as one.
    static func words(_ text: String) -> [String.Index] {
        var out: [String.Index] = [], isIn = false, i = text.startIndex
        while i < text.endIndex {
            let c = text[i], next = text.index(after: i)
            if c.unicodeScalars.allSatisfy({ (0x3400...0x9fff).contains($0.value) }) { if isIn { out.append(i); isIn = false }; out.append(next) }
            else if c.isLetter || c.isNumber || isIn && (c == "'" || c == "’" || c == "-") { isIn = true } else if isIn { out.append(i); isIn = false }
            i = next
        }
        if isIn { out.append(text.endIndex) }
        return out
    }
    static func rest(_ text: String, after count: Int) -> String {
        let ends = words(text)
        guard count > 0 else { return text.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard ends.count > count else { return "" }
        return String(text[ends[count - 1]...].drop { $0.isWhitespace || ".,!?;:。，！？；：、".contains($0) }).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    mutating func hear(settled: String, tail: String, at now: Double) {
        guard settled != self.settled || tail != self.tail else { return }
        let before = Self.words(text).count
        (self.settled, self.tail) = (settled, tail)
        // A comma that is put in later is no sign that somebody talks.
        if Self.words(text).count != before { changed = now; isPaused = false }
    }
    /// What is to be drawn now, or nil. `sound`: when a voice was heard last. Asked again and again; not while a request is being written.
    mutating func next(at now: Double, sound: Double?) -> String? {
        let still = now - max(changed, sound ?? 0), pauses = still >= eagerness.pause
        let rest = Self.rest(settled, after: sent), count = Self.words(rest).count
        if pauses {
            // All that is there, also words that are not settled yet: nobody adds to them now.
            let all = Self.upToCommand(Self.rest(text, after: sent))
            let out = Self.words(all).isEmpty ? nil : all
            if let out { take(out) }
            // The pause ends what belongs together, once, also when all of it went before.
            if !isPaused, Self.rest(text, after: sent).isEmpty { isPaused = true; if !chunks.isEmpty { group += 1 } }
            return out
        }
        guard count > 0 else { return nil }
        // A command said on its own is asked on its own, and what came before it first.
        let part = Self.upToCommand(rest)
        if part != rest { take(part); return part }
        let least = chunks.isEmpty ? eagerness.first : eagerness.later
        let isSentence = rest.last.map { ".!?。！？".contains($0) } == true && count >= 3 && eagerness != .calm
        guard isSentence || count >= least else { return nil }
        take(rest)
        return rest
    }
    /// The sentences up to one that is nothing but a command, such as "Undo."; or that one alone when it comes first. Whether it is meant so is for the AI to say.
    static func upToCommand(_ text: String) -> String {
        var from = text.startIndex
        while let end = text[from...].firstIndex(where: { ".!?。！？".contains($0) }) {
            let next = text.index(after: end), sentence = String(text[from..<next])
            if Words.command(sentence) != nil {
                let first = text[..<from].trimmingCharacters(in: .whitespaces)
                return first.isEmpty ? sentence.trimmingCharacters(in: .whitespaces) : first
            }
            from = next
        }
        // The last one may have no full stop yet.
        let last = text[from...].trimmingCharacters(in: .whitespaces)
        return from > text.startIndex && Words.command(last) != nil ? text[..<from].trimmingCharacters(in: .whitespaces) : text
    }
    /// "Stop" said on its own cannot wait until what is to be stopped is written.
    mutating func stops(at now: Double, sound: Double?) -> Bool {
        let rest = Self.rest(text, after: sent)
        guard Words.command(rest) == .stop, now - max(changed, sound ?? 0) >= 0.5 else { return false }
        sent += Self.words(rest).count
        return true
    }
    /// Somebody points at something now: what was said a while before that belongs to something else, and goes on its own.
    mutating func before(at now: Double, sound: Double?) -> String? {
        let all = Self.upToCommand(Self.rest(text, after: sent))
        guard now - max(changed, sound ?? 0) > 1, !Self.words(all).isEmpty else { return nil }
        take(all)
        return all
    }
    private mutating func take(_ text: String) { sent += Self.words(text).count; chunks.append(text) }
    /// The microphone is closed and `whole` is all that was said. What is left to draw, and whether what was drawn from has to be looked at once more.
    /// `whole` in the answer: without what belongs to the board before.
    mutating func end(_ whole: String) -> (rest: String, differs: Bool, whole: String) {
        let whole = Self.rest(whole, after: skipped), a = chunks.flatMap(Self.keys), b = Self.keys(whole), head = Array(b.prefix(a.count))
        let rest = b.count > a.count ? Self.rest(whole, after: a.count) : ""
        // One word heard otherwise changes nothing that is drawn, mostly; two may.
        let wrong = zip(a, head).count { $0 != $1 } + max(0, a.count - b.count)
        return (rest, !chunks.isEmpty && wrong >= 2, whole)
    }
    static func keys(_ text: String) -> [String] {
        var from = text.startIndex
        return words(text).map { end in defer { from = end }; return text[from..<end].lowercased().filter { $0.isLetter || $0.isNumber } }
    }
}

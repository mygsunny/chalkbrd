import Foundation

/// Compares what a voice is heard saying with the line it was given. It only ever sees text; when the sound itself is over is for others to say.
struct Follower {
    enum News: Equatable {
        case began
        /// All of it was heard. `rest` came after it and belongs to the next line.
        case finished(rest: String)
        /// It talks about something else.
        case offScript
    }

    private(set) var hasBegun = false
    private(set) var isFinished = false
    var isEmpty: Bool { expected.isEmpty }
    /// Something else was said before the line.
    private(set) var hadChatter = false
    private var isLost = false
    private let expected: [Character], words: Set<Int>, isChinese: Bool, tolerance: Int
    /// How many letters have to fit exactly at the end.
    private let ending: Int
    private var heard = "", letters: [Character] = []
    /// For each count of expected letters, how many mistakes there are if just those were said up to now. What came before them counts for nothing.
    private var mistakes: [Int]
    private var at = 0

    init(_ text: String) {
        isChinese = text.contains(where: Self.isHan)
        (expected, words) = Self.letters(text, chinese: isChinese)
        ending = min(expected.count, isChinese ? 2 : 4)
        // Numbers and signs can be written down in several ways.
        tolerance = (expected.count > 3 ? max(1, expected.count / 4) : 0) + 4 * text.count { $0.isNumber || "%°$€£¥+=×÷/&→<>^".contains($0) }
        mistakes = Array(0...expected.count)
    }

    /// The share of the letters that were heard.
    var progress: Double { isFinished || expected.isEmpty ? 1 : Double(at) / Double(expected.count) }
    /// About how long the rest takes to say.
    var secondsLeft: Double { isFinished ? 0 : expected[at...].reduce(0) { $0 + (Self.isHan($1) ? 0.23 : 0.075) } }

    mutating func hear(_ text: String) -> [News] {
        guard !isFinished, !isLost else { return [] }
        // Nothing to follow: it is over at once.
        if expected.isEmpty { isFinished = true; return [.finished(rest: text)] }
        heard += text
        // "199" can still turn into "1990", which are other words.
        let all = Self.letters(heard.replacing(/\d[\d.,]*\d$|\d$/, with: ""), chinese: isChinese).0
        if !all.starts(with: letters) { (letters, mistakes) = ([], Array(0...expected.count)) }
        var news: [News] = []
        for (i, letter) in all.enumerated().dropFirst(letters.count) {
            letters.append(letter)
            add(letter)
            if !hasBegun, begins() {
                hasBegun = true
                news.append(.began)
            }
            if hasBegun, letters.suffix(ending).elementsEqual(expected.suffix(ending)), mistakes[expected.count] <= tolerance, mistakes[expected.count] <= mistakes[expected.count - 1] {
                isFinished = true
                return news + [.finished(rest: String(all[(i + 1)...]))]
            }
        }
        if hasBegun ? mistakes[at] > max(12, at / 3) + tolerance : letters.count > (isChinese ? 12 : 30) {
            isLost = true
            news.append(.offScript)
        }
        return news
    }

    private mutating func add(_ letter: Character) {
        var before = mistakes[0], best = (score: hasBegun ? Int.min : 0, at: 0)
        mistakes[0] = hasBegun ? mistakes[0] + 1 : 0
        for i in 1...max(1, expected.count) where i <= expected.count {
            let old = mistakes[i]
            mistakes[i] = min(before + (expected[i - 1] == letter ? 0 : 1), old + 1, mistakes[i - 1] + 1)
            before = old
            let score = i - 3 * mistakes[i]
            if score > best.score { best = (score, i) }
        }
        // A word said differently does not turn the count back.
        if best.at > at || !hasBegun { at = best.at }
    }
    private mutating func begins() -> Bool {
        // One letter can be left over from a last word that was heard a little differently.
        for extra in 0...(isChinese ? 0 : 1) where expected.starts(with: letters.dropFirst(extra)) {
            let count = letters.count - extra
            if count >= (isChinese ? 1 : 3) || words.contains(count) { return true }
            if count > 0 { return false }
        }
        // Otherwise something came first, and one letter that fits can be chance.
        hadChatter = true
        return at - 3 * mistakes[at] >= (isChinese ? 2 : 5)
    }

    // MARK: Letters

    private static func isHan(_ c: Character) -> Bool { c.unicodeScalars.first.map { (0x3400...0x9fff).contains($0.value) } ?? false }

    /// Only letters in one case, with numbers as words, and where each word ends.
    static func letters(_ text: String, chinese: Bool) -> ([Character], Set<Int>) {
        var plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en"))
        if chinese { plain = (plain.applyingTransform(StringTransform("Hant-Hans"), reverse: false) ?? plain).replacing("两", with: "二") }
        plain = plain.replacing(/(\d),(?=\d{3})/) { String($0.1) }
        plain = plain.replacing(/\d+(\.\d+)?/) { match in
            Double(match.0).flatMap { (chinese ? Self.han : english).string(from: $0 as NSNumber) }.map { " \($0) " } ?? String(match.0)
        }
        var out: [Character] = [], ends: Set<Int> = []
        for c in plain {
            if c.isLetter { out.append(c) } else if c != "'", c != "’", !out.isEmpty { ends.insert(out.count) }
        }
        ends.insert(out.count)
        return (out, ends)
    }
    private static let english = spelled("en"), han = spelled("zh_CN")
    private static func spelled(_ language: String) -> NumberFormatter {
        let f = NumberFormatter()
        (f.locale, f.numberStyle) = (Locale(identifier: language), .spellOut)
        return f
    }
}

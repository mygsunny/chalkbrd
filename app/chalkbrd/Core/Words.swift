import Foundation

nonisolated enum LessonColor: String, Codable, CaseIterable { case yellow, green, blue, orange, red, purple, teal, pink, brown }

/// Something that went wrong, in words that can be shown.
struct Problem: LocalizedError { var message: String; init(_ message: String) { self.message = message }; var errorDescription: String? { message } }

/// What is said or typed, as text.
nonisolated enum Words {
    static func clean(_ v: Any?, _ most: Int) -> String {
        let plain = (v as? String ?? "").replacing(/[\p{Cc}\p{Cf}]+/, with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.count > most ? plain.prefix(most - 1) + "…" : plain
    }
    /// About how long a sentence takes to say.
    static func seconds(_ text: String) -> Double { Phrase.make("", text).reduce(0) { $0 + Double($1.text.count) / ($1.isChinese ? 4.5 : 15) } }

    /// What is done at once, without the AI: only when it is all that was asked, with the keys held or typed. With the microphone open the AI judges.
    enum Command: Equatable { case undo, redo, stop, next, previous, page(Int), newPage, newBoard, readAloud }
    static func command(_ text: String) -> Command? {
        var t = text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .,!?。，！？\n"))
        t = t.replacing(/^(?:ok(?:ay)?|please|now|can you|could you|请|好的?)[ ,，]*/, with: "").replacing(/[ ,，]*(?:please|now|again|吧|一下)$/, with: "").trimmingCharacters(in: .whitespaces)
        let all: [(Command, [String])] = [
            (.undo, ["undo", "undo that", "undo it", "undo this", "take that back", "take it back", "撤销", "撤回", "取消上一步"]),
            (.redo, ["redo", "redo that", "redo it", "bring it back", "bring that back", "恢复", "重做"]),
            (.stop, ["stop", "stop it", "stop drawing", "stop that", "停", "停下", "停止", "别画了"]),
            (.next, ["next", "next page", "go to the next page", "下一页"]),
            (.previous, ["previous page", "last page back", "go back", "go back a page", "page before", "go to the previous page", "上一页"]),
            (.newPage, ["new page", "add a page", "a new page", "新的一页", "新页", "加一页", "新建一页"]),
            (.newBoard, ["new board", "a new board", "start a new board", "新画板", "新建画板"]),
            (.readAloud, ["read it to me", "read it aloud", "read this to me", "read the story", "读给我听", "念给我听"]),
        ]
        if let found = all.first(where: { $0.1.contains(t) }) { return found.0 }
        if let m = t.wholeMatch(of: /(?:go (?:back )?to |show (?:me )?|open )?page (\d{1,3}|one|two|three|four|five|six|seven|eight|nine|ten)/) { return number(String(m.1)).map { .page($0) } }
        if let m = t.wholeMatch(of: /(?:去|到|回到|打开|翻到)?第(\d{1,3}|[一二三四五六七八九十])页/) { return number(String(m.1)).map { .page($0) } }
        return nil
    }
    /// How a picture is to be drawn, when that is said: painted as anime, in its own style (the inner nil), or nothing.
    static func look(_ text: String) -> PaintedLook?? {
        let t = text.lowercased()
        if t.contains("anime") || t.contains("动漫") || t.contains("动画风") { return .some(["classic", "tv", "series", "retro", "bold"].contains { t.contains($0) } ? .series : ["bright", "crisp", "明亮"].contains { t.contains($0) } ? .film : .soft) }
        if t.contains(/\b(?:same|its own|this|copy the) (?:art ?)?style\b/) || t.contains(/同样的?风格|这种风格/) { return .some(nil) }
        return nil
    }
    /// Said of a photo on the page: its characters are to move, or to be drawn on in its style.
    static func wantsLife(_ text: String) -> Bool {
        text.contains(/\b(?:animate|to life|come alive|art ?style|(?:same|this|its|the) style|new scenes?|make (?:them|it|everyone|everybody|all of them)(?: all)? (?:move|walk|talk|dance|sit|eat|play))\b/.ignoresCase()) || text.contains(/动起来|活起来|动画|同样的?风格|这种风格|新的?场景/)
    }
    private static func number(_ t: String) -> Int? {
        Int(t) ?? ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"].firstIndex(of: t).map { $0 + 1 } ?? Array("一二三四五六七八九十").firstIndex(of: Character(t)).map { $0 + 1 }
    }
}

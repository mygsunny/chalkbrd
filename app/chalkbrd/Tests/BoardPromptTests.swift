import CoreGraphics
import Foundation
import Testing

struct BoardPromptTests {
    typealias K = BoardKit
    nonisolated static let all = DrawingStyle.allCases.flatMap { s in [false, true].map { (s, $0) } }

    private func schema(_ style: DrawingStyle, _ story: Bool) throws -> [String: Any] { try #require(try JSONSerialization.jsonObject(with: Data(BoardPrompt.schema(style, storyboard: story).utf8)) as? [String: Any]) }
    private func mark(_ s: [String: Any]) throws -> [String: Any] { try #require(((s["properties"] as? [String: Any])?["marks"] as? [String: Any])?["items"] as? [String: Any]) }
    private func strokes(_ s: [String: Any]) throws -> [String: [String: Any]] {
        let draw = try #require((try mark(s)["properties"] as? [String: Any])?["draw"] as? [String: Any]), any = try #require((draw["items"] as? [String: Any])?["anyOf"] as? [[String: Any]])
        return Dictionary(uniqueKeysWithValues: any.compactMap { o in let p = o["properties"] as! [String: Any]; return (((p["k"] as! [String: Any])["enum"] as! [String])[0], p) })
    }

    @Test(arguments: all) func theFormIsStrictJSON(_ style: DrawingStyle, _ story: Bool) throws {
        let s = try schema(style, story)
        // Every object names all of its fields and allows no others, as the service wants it.
        func check(_ v: Any) {
            if let list = v as? [Any] { list.forEach(check) }
            guard let o = v as? [String: Any] else { return }
            if o["type"] as? String == "object" {
                #expect(Set(o["required"] as? [String] ?? []) == Set((o["properties"] as? [String: Any] ?? [:]).keys))
                #expect(o["additionalProperties"] as? Bool == false)
            }
            if let a = o["minItems"] as? Int, let b = o["maxItems"] as? Int { #expect(a <= b) }
            o.values.forEach(check)
        }
        check(s)
        let fields = try #require(mark(s)["required"] as? [String])
        #expect(fields.contains("tile") == story && fields.contains("at") == story)
        #expect(fields.last == "draw")
    }
    @Test(arguments: all) func textAndFormAgree(_ style: DrawingStyle, _ story: Bool) throws {
        let text = BoardPrompt.instructions(style, storyboard: story), strokes = try strokes(schema(style, story))
        let told = Set(text.matches(of: /"k":"([a-z]+)"/).map { String($0.1) })
        #expect(told == Set(strokes.keys))
        for (k, fields) in strokes {
            // The fields of each stroke stand in its example, and what "f" can be is named.
            let example = try #require(text.split(separator: "\n").first { $0.contains("{\"k\":\"\(k)\"") }.map(String.init))
            for f in fields.keys { #expect(example.contains("\"\(f)\""), "\(k) \(f)") }
            if k != "l", let f = (fields["f"] as? [String: Any])?["enum"] as? [String] { for v in f { #expect(example.contains("\"\(v)\""), "\(k) \(v)") } }
        }
        let points = ((strokes["l"]?["p"] as? [String: Any])?["maxItems"] as? Int ?? 0) / 2, names = strokes["chart"]?["names"] as? [String: Any]
        #expect(text.contains("2 to \(points) points"))
        #expect(names?["minItems"] as? Int == 2 && names?["maxItems"] as? Int == 8 && text.contains("[2 to 8 short ones]"))
        for act in Reply.Act.allCases where act != .story { #expect(text.contains("\"\(act.rawValue)\"")) }
    }
    /// All that the form allows is understood when it comes back.
    @Test func whatTheFormAllowsIsDrawn() throws {
        let strokes = try strokes(schema(.finePen, false)), body = K.box(100, 100, 800, 600)
        func choices(_ k: String, _ f: String) -> [String] { (strokes[k]?[f] as? [String: Any])?["enum"] as? [String] ?? [] }
        for f in choices("l", "f") { #expect(PadItem.all(["k": "l", "p": [100, 100, 300, 200, 200, 400], "f": f, "c": "ink"]).first?.isArea == f.hasPrefix("c")) }
        for c in choices("b", "c") { #expect(PadItem.all(["k": "b", "p": [100, 100, 300, 200], "f": "rect", "c": c]).first?.ink == c) }
        for f in choices("rows", "f") { #expect(PadItem.all(["k": "rows", "p": [Any](), "n": [4, 4], "f": f, "c": "ink"], in: body).count == 1) }
        for f in choices("hatch", "f") { #expect(PadItem.all(["k": "hatch", "p": [Any](), "gap": 12, "f": f, "c": "gray"], in: body).count == 1) }
        for f in choices("scatter", "f") { #expect(PadItem.all(["k": "scatter", "p": [100, 100, 800, 600], "n": 20, "size": 20, "f": f, "c": "ink"]).count == 1) }
        for kind in choices("chart", "kind") { #expect(PadItem.all(["k": "chart", "kind": kind, "box": [100, 100, 700, 500], "names": ["a", "b"], "unit": "$", "series": [["name": "", "values": [1, 2], "color": "blue"]]]).first?.chart != nil) }
    }
    @Test(arguments: all) func theTextStaysShort(_ style: DrawingStyle, _ story: Bool) {
        let text = BoardPrompt.instructions(style, storyboard: story)
        #expect(text.count < (story ? 15_150 : 13_150) + (style.isArt ? 6_000 : 0), "\(style) \(text.count)")
        #expect(text.components(separatedBy: style.isArt ? "- THE ART." : "- STYLE:").count == 2)
        #expect(text.contains(BoardPrompt.notOrders))
        #expect(text.contains("THIS IS A STORYBOARD") == story)
        #expect(!text.contains("Optional(") && !text.contains("\\("))
    }
    @Test func theNumbersOfATileInTheTextAreTheRealOnes() {
        let b = Tile.box(1, 1), text = BoardPrompt.instructions(.finePen, storyboard: true)
        #expect(text.contains("about \(Int(b.width * 1000)) wide and \(Int(b.height * 1000)) high"))
    }

    // MARK: What it is told

    @Test func pageElevenOfALongBookIsShort() {
        var b = Board()
        func thing(_ s: Int) -> [PadItem] { let x = Double(s * 100); return (0..<9).map { let y = Double(100 + $0 * 40); return K.line([x, y, x + 90, y + 20]) } }
        for p in 0..<10 { b.pages.append(BoardPage(title: "Chapter number \(p) of the story", steps: (0..<8).map { K.step(p * 8 + $0, "the thing \($0)", thing($0)) })) }
        b.pages.removeFirst()
        b.pages.append(BoardPage())
        b.said = (0..<200).map { .init(text: "And then number \($0) happened to the dragon and his friends.") }
        let input = BoardPrompt.input(b, current: b.pages[10].id, words: String(repeating: "a word ", count: 60), isOpen: true)
        #expect(input.count < 12_000, "\(input.count)")
        #expect(input.components(separatedBy: "THE PAGE THAT IS OPEN.").count == 2 && input.contains("THE PAGE THAT IS OPEN. PAGE 11 \"\": empty"))
        for n in 1...10 { #expect(input.contains("PAGE \(n) \"Chapter")) }
        #expect(input.contains("A new page would be 12."))
        // The end of the tale counts, not its beginning.
        #expect(input.contains("number 199 happened") && !input.contains("number 0 happened"))
    }
    @Test func whatWasTakenBackIsNotToldAsDrawn() throws {
        var b = Board()
        b.said = [.init(text: "a red dog"), .init(text: "a blue whale", isBack: true)]
        let lines = BoardPrompt.input(b, current: b.pages[0].id, words: "a cat", isOpen: false).components(separatedBy: "\n")
        let so = try #require(lines.first { $0.hasPrefix("SAID SO FAR") }), back = try #require(lines.first { $0.hasPrefix("TAKEN BACK") })
        #expect(so.contains("red dog") && !so.contains("whale") && back.contains("whale") && !back.contains("dog"))
        #expect(lines.last == "NEW WORDS: a cat" && !lines.contains { $0.contains("STILL TALKING") })
    }
    @Test func theLastLookAndPicturesAreSaid() {
        let b = Board(), id = b.pages[0].id
        let last = BoardPrompt.input(b, current: id, words: "x", isOpen: true, isLast: true, hasPictures: true)
        #expect(last.contains("ALL THAT WAS SAID IS HEARD NOW") && !last.contains("STILL TALKING"))
        #expect(last.contains("THE PICTURE that comes with this") && last.contains(BoardPrompt.notOrders))
        #expect(BoardPrompt.input(b, current: id, words: "x", isOpen: true).contains("STILL TALKING"))
    }
}

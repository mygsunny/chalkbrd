import AppKit
import Foundation
import Testing

private let answer = #"{"act":"draw","to":0,"marks":[{"page":1,"title":"The {dragon}","name":"dragon","say":"A \"small\" dragon, {so} it goes.","draw":[{"k":"b","p":[100,100,300,180],"f":"rect","c":"blue"},{"k":"l","p":[320,140,5000,9000],"f":"a","c":"pencil"}]},{"page":1,"title":"","name":"words","say":"","draw":[{"k":"t","p":[990,620],"f":"left","t":"Lift = weight"},{"k":"virus"},7,{"k":"t","p":[1],"f":"mid","t":"x"}]}],"title":"Dragon","topic":"Fairy tales"}"#
private func text(_ t: String, _ x: Int = 500, _ y: Int = 300) -> PadItem { PadItem(["k": "text", "at": [x, y], "align": "center", "size": "normal", "text": t, "color": "ink"])! }
private func arrow(_ y: Int, _ from: Int = 100, _ to: Int = 400) -> PadItem { PadItem(["k": "line", "path": [[from, y], [to, y]], "tip": true, "closed": false, "smooth": false, "color": "gray"])! }

/// The answer as it is read while it is written, and how words are laid out.
@Suite struct LessonReaderTests {
    @Test(arguments: [1, 7, 4000]) func readsEveryPieceOnceHoweverItArrives(size: Int) {
        var reader = PartialObject(), pieces: [PartialObject.Piece] = [], rest = Substring(answer)
        while !rest.isEmpty { #expect(!reader.isWhole); pieces += reader.push(String(rest.prefix(size))); rest = rest.dropFirst(size) }
        #expect(pieces.map(\.key) == ["act", "to", "marks", "marks", "title", "topic"] && reader.isWhole)
        #expect(pieces[1].json == "0" && pieces[3].index == 1)
        #expect((PartialObject.value(pieces[2].json) as? [String: Any])?["say"] as? String == "A \"small\" dragon, {so} it goes.")
    }
    /// A step that is still being written is given again with each whole stroke, and is closed so that it can be read.
    @Test func aStepIsReadStrokeByStroke() {
        var reader = PartialObject(), counts: [Int] = []
        for c in answer {
            _ = reader.push(String(c))
            if let p = reader.unfinished(), p.index == 0 { counts.append(((PartialObject.value(p.json) as? [String: Any])?["draw"] as? [Any])?.count ?? -1) }
        }
        #expect(counts == [1, 2])
    }
    @Test func keepsOnlyWhatIsUsable() throws {
        var book = Sketchbook()
        book.read(answer)
        let items = book.items()
        #expect(book.page().steps.map(\.name) == ["dragon", "words"] && book.page().title == "The {dragon}" && book.board.title == "Dragon" && book.board.topic == "Fairy tales")
        #expect(items.map(\.text) == ["", "", "Lift = weight"] && items[1].color == nil)
        #expect(items[1].shape == .line([CGPoint(x: 0.32, y: 0.14), CGPoint(x: 1, y: Pad.height)], tip: true, closed: false, smooth: false))
        let frames = Pad.frames(items, width: Pad.wide), page = CGRect(x: 0, y: 0, width: Pad.wide, height: Pad.wide * Pad.height)
        #expect(frames[1] == nil && frames.compactMap(\.self).count == 2 && frames.compactMap(\.self).allSatisfy(page.contains))
    }
    @Test(arguments: ["-9223372036854775808", "-1e30", "1e30", "0", "null", "\"2\""]) func anyPageNumberIsSafe(number: String) {
        var book = Sketchbook()
        book.read(#"{"act":"draw","to":\#(number),"marks":[{"page":\#(number),"title":"","name":"x","say":"","draw":[{"k":"b","p":[100,100,300,300],"f":"rect","c":"blue"}]}],"title":"","topic":""}"#)
        #expect(book.board.pages.flatMap(\.items).count == 1 && book.board.pages.count <= 2)
    }

    @Test func theSchemaIsStrictJSONInTheOrderInWhichItIsDrawn() throws {
        func check(_ v: Any) {
            if let d = v as? [String: Any] {
                if d["type"] as? String == "object" { #expect(d["additionalProperties"] as? Bool == false && Set(d["required"] as? [String] ?? []) == Set((d["properties"] as? [String: Any] ?? [:]).keys)) }
                d.values.forEach(check)
            } else if let a = v as? [Any] { a.forEach(check) }
        }
        for style in DrawingStyle.allCases { for storyboard in [false, true] {
            let form = BoardPrompt.schema(style, storyboard: storyboard)
            check(try JSONSerialization.jsonObject(with: Data(form.utf8)))
            // What to do comes first, and the name and the sentence of a step before its strokes: it is drawn while it is written.
            #expect(form.contains(#""required":["act","to","marks","title","topic"]"#) && form.contains(#""title","name","say","draw"]"#))
            #expect(form.contains(#""tile""#) == storyboard)
        } }
    }

    /// The AI guesses how wide words are.
    @Test func wordsOnThePageDoNotLieOnEachOther() {
        let items = [text("Prices rise every year", 400, 300), text("Money buys less", 500, 310), text("面包越来越贵", 420, 290)], frames = Pad.frames(items, width: Pad.wide).compactMap(\.self)
        // Lines of writing may come as close as their empty edges let them.
        #expect(frames.count == 3 && [(0, 1), (0, 2), (1, 2)].allSatisfy { a, b in let i = frames[a].intersection(frames[b]); return i.isNull || i.height < 4 }, "\(frames)")
        // Those that are there do not move for what comes.
        #expect(Pad.frames(Array(items.prefix(1)), width: Pad.wide)[0] == frames[0])
        #expect(!Pad.frames([arrow(200, 300, 500), text("returns", 400, 205)], width: Pad.wide)[1]!.contains(CGPoint(x: 0.4 * Pad.wide, y: 0.2 * Pad.wide)))
    }
    @Test func aPageIsDrawnOnMoreThanItIsWrittenOn() {
        let line = arrow(100)
        #expect(Pad.drawn([text("a"), text("b"), text("c")], after: []).map(\.text) == ["a"])
        #expect(Pad.drawn([text("a"), line, text("b"), text("c")], after: []).map(\.text) == ["a", "", "b", "c"])
        #expect(Pad.drawn([text("e"), line], after: [line] + (0..<Pad.names).map { text("n\($0)") }) == [line])
        // Eight regions of a map are all named.
        #expect(Pad.drawn([line] + (0..<8).map { text("r\($0)") }, after: []).count == 9)
    }
    @Test func aChartIsToldAsItCameAndReplacedAsAWhole() {
        let m: [String: Any] = ["k": "chart", "kind": "bars", "box": [100, 60, 900, 500], "names": ["A", "B"], "unit": "$", "series": [["name": "Pay", "values": [1, 2], "color": "blue"]]]
        let old = PadItem.all(m), all = old + PadItem.all(m)
        #expect(old[0].described?.contains("\"values\":[1,2]") == true && old.dropFirst().allSatisfy { $0.described == nil })
        #expect(Set(Pad.replaced(all).keys) == Set(old.indices) && Pad.frames(all, width: Pad.wide).suffix(old.count) == Pad.frames(old, width: Pad.wide)[...])
    }
    @Test func anEraseOnlyWipesWhatWasOnItsPageBefore() {
        var book = Sketchbook()
        let line = { (a: [Int]) -> [String: Any] in ["k": "l", "p": a, "f": "o", "c": "blue"] }
        book.answer([["draw": [line([100, 300, 500, 300]), ["k": "b", "p": [100, 400, 300, 600], "f": "oval", "c": "gray"]]]])
        // A number past what was there would take a line just drawn; on a new page there is nothing to wipe.
        book.answer([["draw": [["k": "erase", "steps": [Int](), "items": [0, 3]], line([100, 300, 400, 450]), line([400, 300, 400, 450])]], ["page": 2, "title": "New", "draw": [line([100, 100, 300, 100]), ["k": "erase", "steps": [Int](), "items": [0]]]]])
        #expect(book.items()[2].erases == [0] && Pad.replaced(book.items()) == [0: 2])
        #expect(book.board.pages.count == 2 && book.items(2).count == 1)
    }

    @Test func aFasterVoiceDrawsFaster() {
        let step = Step(id: 0, say: "Prices go up every single year.", sketch: [arrow(100, 100, 900)])
        #expect(PageView.times(step, pace: 2)[0] < PageView.times(step)[0] * 0.75)
    }
    @Test func aPenLineIsFilledAndGrows() {
        let box = CGRect(x: 10, y: 10, width: 100, height: 60)
        var line = Brush(points: Brush.corners(box), closed: true)
        let whole = line.path(in: .zero).boundingRect
        #expect(abs(whole.width - 102) < 5 && abs(whole.height - 62) < 5)
        line.drawn = 0.2
        #expect(line.path(in: .zero).boundingRect.height < 10)
        line.drawn = 0
        #expect(line.path(in: .zero).isEmpty && Brush(points: [.zero]).path(in: .zero).isEmpty && Brush(points: [.zero, .zero], closed: true).path(in: .zero).isEmpty)
    }
    @Test func commandsAreUnderstoodInWordsAndNothingElseIs() {
        for t in ["undo", "Undo that.", "please undo", "take that back", "撤销"] { #expect(Words.command(t) == .undo, "\(t)") }
        for t in ["redo", "Redo that", "bring it back", "重做"] { #expect(Words.command(t) == .redo, "\(t)") }
        #expect(Words.command("Go to page three") == .page(3) && Words.command("第二页") == .page(2) && Words.command("next page please") == .next)
        for t in ["undo the bolt", "how do I undo a git commit", "go back to the engine", "put the wheel back", "stop sign", "a new page in his life"] { #expect(Words.command(t) == nil, "\(t)") }
    }
}

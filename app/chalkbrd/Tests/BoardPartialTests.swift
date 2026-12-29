import Foundation
import Testing

struct BoardPartialTests {
    private let answer = #"{"act":"draw", "to" : 12,"marks":[{"page":1,"name":"a \"b\" } ] é 狗 \u00e9","draw":[{"k":"l","p":[1,2],"c":"ink"},{"k":"chart","series":[{"name":"x","values":[1]}]}]},{"page":2,"draw":[]}],"none":null,"title":"A {title}, [here]","empty":[],"topic":"Animals"}"#

    @Test func everyFieldComesOnceWhereverTheTextIsCut() {
        var whole = PartialObject()
        let expected = whole.push(answer)
        #expect(expected.map(\.key) == ["act", "to", "marks", "marks", "none", "title", "topic"])
        #expect(expected.map(\.index) == [nil, nil, 0, 1, nil, nil, nil])
        #expect(PartialObject.string(expected[5].json) == "A {title}, [here]")
        #expect((PartialObject.value(expected[1].json) as? NSNumber)?.intValue == 12)
        let all = Array(answer.unicodeScalars)
        func text(_ s: ArraySlice<Unicode.Scalar>) -> String { var out = String.UnicodeScalarView(); out.append(contentsOf: s); return String(out) }
        for cut in 0...all.count {
            var r = PartialObject()
            #expect(r.push(text(all[..<cut])) + r.push(text(all[cut...])) == expected, "cut at \(cut)")
            #expect(r.isWhole)
        }
        var slow = PartialObject(), got: [PartialObject.Piece] = []
        for c in all { got += slow.push(String(c)) }
        #expect(got == expected)
    }
    @Test func aStepIsGivenStrokeByStrokeAndAlwaysReadable() {
        var r = PartialObject(), counts: [Int] = []
        for c in answer {
            _ = r.push(String(c))
            guard let piece = r.unfinished() else { continue }
            let draw = (PartialObject.value(piece.json) as? [String: Any])?["draw"] as? [Any]
            #expect(piece.key == "marks" && piece.index == 0 && draw != nil)
            counts.append(draw?.count ?? -1)
            #expect(r.unfinished() == nil)
        }
        #expect(counts == [1, 2])
    }
    @Test func brokenTextGivesWhatWasWholeAndNeverFails() {
        var r = PartialObject()
        #expect(r.push(#"{"act":"draw","marks":[{"page":1,"dr"#).map(\.key) == ["act"])
        #expect(!r.isWhole)
        for bad in ["", "}}}]]]", "[[[{{{", "\"", "{\"a\"", "no JSON at all", "{\"a\":}", "{,,,:}", "[1,2,3]", "{\"a\":[1,\"x\",[2],{\"b\":3}]}", "\\\\\\\"", "{\"a\":\"\\"] {
            var r = PartialObject()
            for c in bad { _ = r.push(String(c)); _ = r.unfinished() }
        }
    }
    @Test func anEndlessAnswerIsLeftOff() {
        var r = PartialObject(), n = 0
        _ = r.push("{\"marks\":[")
        for _ in 0..<40 { n += r.push(String(repeating: "{\"say\":\"" + String(repeating: "x", count: 990) + "\"},", count: 50)).count }
        #expect(n >= 550 && n < 700)
    }
}

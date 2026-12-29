import AppKit
import Foundation
import Testing

@MainActor struct ChartTests {
    private func chart(_ kind: String, _ names: [String], _ rows: [[Double]], unit: String = "$", box: [Double] = [60, 60, 900, 560]) -> [String: Any] {
        ["k": "chart", "kind": kind, "box": box, "names": names, "unit": unit, "series": rows.enumerated().map { ["name": "Row \($0.offset)", "values": $0.element, "color": $0.offset == 0 ? "red" : "blue"] }]
    }
    private func bars(_ items: [PadItem]) -> [CGRect] { items.compactMap { if case .box(let r, _) = $0.shape { r } else { nil } } }

    @Test func barsAreAsLongAsTheirFigures() throws {
        let b = bars(PadItem.all(chart("bars", ["A", "B", "C"], [[10, 20, 40]])))
        try #require(b.count == 3)
        #expect(abs(b[1].height / b[0].height - 2) < 0.01 && abs(b[2].height / b[0].height - 4) < 0.01)
        #expect(Set(b.map { ($0.maxY * 1000).rounded() }).count == 1)
    }
    @Test func barsBelowZeroHangDown() throws {
        let b = bars(PadItem.all(chart("bars", ["A", "B"], [[10, -5]])))
        try #require(b.count == 2)
        #expect(abs(b[0].maxY - b[1].minY) < 0.001)
    }
    @Test func figuresThatDoNotFitTheNamesDrawNothing() {
        #expect(PadItem.all(chart("bars", ["A", "B", "C"], [[1, 2]])).isEmpty)
        #expect(PadItem.all(chart("line", ["A"], [[1]])).isEmpty)
        #expect(PadItem.all(chart("bars", ["A", "B"], [[0, 0]])).isEmpty)
    }
    @Test func everythingStaysOnTheSheetBelowItsTitle() {
        for kind in ["bars", "line"] { for rows in [[[100, 105, 110, 116]], [[100, 110, 122, 135], [100, 102, 104, 106]], [[-3, 4, -8, 2]], [[5, 5, 5, 5]]] as [[[Double]]] { for box in [[60, 60, 900, 560], [900, 600, 1000, 700], [0, 0, 10, 10]] as [[Double]] {
            let items = PadItem.all(chart(kind, ["2021", "2022", "2023", "2024"], rows, box: box)), page = CGRect(x: -0.001, y: Pad.head - 0.001, width: 1.002, height: Pad.height - Pad.head + 0.002)
            #expect(!items.isEmpty)
            for item in items { switch item.shape {
            case .box(let r, _): #expect(page.contains(r), "\(kind) \(rows) \(r)")
            case .line(let p, _, _, _): #expect(p.allSatisfy(page.contains), "\(kind) \(rows)")
            case .text(let at, _, _): #expect(page.contains(at), "\(kind) \(rows) \(item.text)")
            case .many: Issue.record("a chart has no repeats")
            } }
        } } }
    }
    /// What is written lies beside the rest of it, and none of it is cut off.
    @Test func wordsOnAChartDoNotLieOnEachOther() {
        let rows: [[[Double]]] = [[[100, 50, 0], [100, 70, 0]], [[1, 10, 100], [2, 20, 60]], [[1000, 1100, 1200], [1000, 1050, 1200]], [[100, 110, 122], [100, 102, 104]], [[5, 5, 5], [5, 5, 5]], [[100, 90, 80], [60, 70, 79]], [[1200, 1350, 1400]], [[0.02, 0.03, 0.1]], [[5.7e12, 13.6e12, 27.7e12]]]
        func check(_ kind: String, _ names: [String], _ row: [[Double]]) {
            let items = PadItem.all(chart(kind, names, row)), frames = Pad.frames(items, width: Pad.wide)
            let words = zip(items, frames).filter { $0.0.text != "" }.map { ($0.0.text, $0.1!.insetBy(dx: 1, dy: 3.5)) }
            #expect(!words.isEmpty, "\(kind) \(row)")
            for (i, a) in words.enumerated() {
                #expect(a.1.width + 2 >= Pad.width(a.0, Pad.font(false)) * 0.5, "\(kind) \(row): \(a.0) is cut off")
                for b in words.dropFirst(i + 1) { #expect(!a.1.intersects(b.1), "\(kind) \(row): \(a.0) on \(b.0)") }
            }
        }
        for row in rows { for kind in ["bars", "line"] { check(kind, ["2020", "2025", "2030"], row) } }
        check("bars", ["A", "B", "C", "D", "E", "F"], [[100, 105, 110, 116, 122, 128], [1200, 1300, 1400, 1500, 1600, 1700]])
    }
    @Test func amountsReadAsPeopleWriteThem() throws {
        func written(_ v: Double, _ unit: String) throws -> String { try #require(Chart(chart("bars", ["A", "B"], [[1, 2]], unit: unit))).label(v) }
        for (v, unit, text) in [(15e6, "K", "15M K"), (5800, "K", "5,800 K"), (0.02, "$", "$0.02"), (5.25, "%", "5.25%"), (27.7e12, "$", "$27.7T"), (2.5, "billion", "2.5B"), (3, "$ billion", "$3B"), (4, "percent", "4%"), (7, "cars", "7 cars"), (-0.04, "", "-0.04"), (0, "$", "$0")] { #expect(try written(v, unit) == text) }
        let c = try #require(Chart(chart("bars", ["A", "B"], [[1, 2]]))), p = try #require(Chart(chart("bars", ["A", "B"], [[1, 2]], unit: "%")))
        #expect(c.label(1200) == "$1,200" && c.label(-3.5) == "-$3.5" && p.label(2.5) == "2.5%")
    }
    /// Names on a chart do not use up the few words a sheet may have, and it comes as it was given.
    @Test func chartsKeepTheirWords() throws {
        var book = Sketchbook()
        book.answer([["title": "Prices", "say": "Prices climb.", "draw": [chart("line", ["2021", "2022", "2023"], [[100, 108, 112]])]]])
        let items = book.items()
        #expect(items == PadItem.all(chart("line", ["2021", "2022", "2023"], [[100, 108, 112]])))
        #expect(["2021", "2023", "$100", "$112"].allSatisfy { t in items.contains { $0.text == t } })
    }
}

@Suite struct HandwritingTests {
    @Test func chineseAndTheRestGetTheirOwnFont() {
        let runs = Handwriting.runs("GDP 增长 5%，快")
        #expect(runs.map(\.text) == ["GDP ", "增长 ", "5%", "，快"] && runs.map(\.han) == [false, true, false, true])
    }
    @Test func aMissingFontIsReplacedAndTheChoicesCanWriteWhatTheyAreFor() {
        let hand = Handwriting()
        hand.use(english: "No Such Font", chinese: "No Such Font Either")
        #expect(hand.font(20, han: false).familyName == "Noteworthy")
        #expect(hand.font(20, han: true).coveredCharacterSet.contains("涨"))
        #expect(Handwriting.choices(han: false).contains { $0.id == "Noteworthy" } && !Handwriting.choices(han: true).contains { $0.id == "Noteworthy" })
    }
    @Test func theTwoSizesAreIndependentAndNormalEnglishIsAsItAlwaysWas() {
        let hand = Handwriting(), other = Handwriting()
        hand.use(english: Handwriting.english, chinese: "HanziPen SC")
        other.use(english: Handwriting.english, chinese: "HanziPen SC", chineseSize: 1.5)
        #expect(hand.font(15, han: false) == NSFont(name: "Noteworthy-Bold", size: 15) && hand.wide.latin == 1 && !hand.standsOut("Prices"))
        #expect(other.font(15, han: false) == hand.font(15, han: false) && other.wide.latin == 1)
        #expect(abs(other.font(15, han: true).pointSize / hand.font(15, han: true).pointSize - 1.5) < 0.01)
        other.use(english: Handwriting.english, chinese: "HanziPen SC", englishSize: 9)
        #expect(other.englishSize == 1.6 && other.chineseSize == 1 && other.tall("Prices") == 1.6)
    }
    /// The page that draws the labels gets a font as a file of its own, also one out of a collection.
    @Test func aFontBecomesAFileThatCanBeReadAgain() throws {
        let font = try #require(NSFont(name: "Noteworthy-Bold", size: 20))
        let data = try #require(Handwriting.file(font)), provider = try #require(CGDataProvider(data: data as CFData)), copy = try #require(CGFont(provider))
        #expect(copy.postScriptName as String? == "Noteworthy-Bold" && copy.numberOfGlyphs == CTFontGetGlyphCount(font))
        #expect(Handwriting.isReadableByAll(font))
        let hand = Handwriting()
        hand.use(english: Handwriting.english, chinese: Handwriting.chinese)
        #expect(hand.face(han: false).tall == 1 && hand.face(han: true).tall == 1)
        hand.use(english: "Zapfino", chinese: Handwriting.chinese)
        #expect(hand.face(han: false).tall > 1.4)
    }
    @Test func theChoiceIsKept() throws {
        var p = Preferences()
        p.chineseFont = "Kaiti SC"
        #expect(Preferences(saved: try JSONEncoder().encode(p)).chineseFont == "Kaiti SC" && Preferences(saved: nil).chineseFont == Handwriting.chinese)
    }
}

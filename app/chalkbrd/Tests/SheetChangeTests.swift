import AppKit
import Foundation
import Testing

/// Pictures of real answers with their follow-ups, stored as steps: a cat, a floor plan and a skyline, as they were after their first steps.
private func asked(_ name: String, _ steps: Int = .max, names: [Int: String] = [:]) throws -> Sketchbook {
    var all = try Sketchbook.saved(name, steps)
    for (i, n) in names { all[i].name = n }
    return Sketchbook(all)
}
private func take(_ l: inout Sketchbook, _ steps: [[String: Any]]) { l.answer(steps) }
private func line(_ path: [[Int]], closed: Bool = false, _ color: String = "ink") -> [String: Any] { ["k": "line", "path": path, "tip": false, "closed": closed, "smooth": false, "color": color] }
private func items(_ l: Sketchbook, _ page: Int = 1) -> [PadItem] { l.items(page) }
private func seen(_ all: [PadItem]) -> [PadItem] { let gone = Pad.replaced(all); return Pad.order(all).filter { gone[$0] == nil && !all[$0].isEraser }.map { all[$0] } }
private func near(_ a: CGRect, _ b: CGRect) -> Bool { abs(a.minX - b.minX) < 1e-6 && abs(a.minY - b.minY) < 1e-6 && abs(a.width - b.width) < 1e-6 && abs(a.height - b.height) < 1e-6 }

@Suite struct SheetChangeTests {
    @Test func theCatSheetListsItsSunAndBody() throws {
        let table = try asked("cat", 10, names: [1: "sun"]).told()
        #expect(table.contains("STEP 2 \"sun\" #4-#11 in [") && table.contains("\n#4 ") && (46...48).allSatisfy { table.contains("\n#\($0) ") })
        #expect(table.split(separator: "\n").count { $0.hasPrefix("STEP ") } == 10 && table.split(separator: "\n").count { $0.hasPrefix("#") } == 108)
    }
    @Test func aFullSheetIsListedWholeByStepAndAVeryFullOneKeepsEveryStep() throws {
        let flat = try asked("floor-plan", 9), listed = flat.told().split(separator: "\n").count { $0.hasPrefix("#") }
        #expect(listed == flat.items().count, "\(listed) of \(flat.items().count), \(flat.told().count) letters")
        let city = try asked("skyline", 14).told()
        #expect(city.count <= BoardPage.longest && city.split(separator: "\n").count { $0.hasPrefix("STEP ") } == 14, "\(city.count)")
        // Far more than an answer may draw on one page: it is told with fewer plain lines, and never without a step.
        let steps = (0..<20).map { i in
            Step(id: i + 1, name: "thing \(i)", sketch: [PadItem(["k": "box", "box": [10, 10, 200, 200], "text": "", "color": "blue"])!] + (0..<39).map { PadItem(line([[$0 * 20, i * 30], [$0 * 20 + 90, i * 30 + 15]]))! })
        }
        let table = Sketchbook(steps).told()
        #expect(table.count <= BoardPage.longest, "\(table.count)")
        #expect((0..<20).allSatisfy { table.contains("\"thing \($0)\"") } && table.contains("more lines") && table.split(separator: "\n").count { $0.contains("rect box") } == 20)
    }

    @Test func aWholeStepIsWipedAndNothingIsPutBack() throws {
        var l = try asked("floor-plan", 9)
        take(&l, [["draw": [["k": "erase", "steps": [6], "items": [Int]()], line([[100, 100], [300, 100], [300, 300]])]]])
        let all = items(l), gone = Pad.replaced(all)
        #expect(Set(gone.keys) == Set(57...72) && all.count == 105 + 2)
        // The same named line by line; with one line fewer the rest of a long line may stay.
        var other = try asked("floor-plan", 9)
        take(&other, [["draw": [["k": "erase", "steps": [Int](), "items": Array(57...72)], line([[100, 100], [300, 100], [300, 300]])]]])
        #expect(items(other) == all)
    }
    @Test func anEraseTakesManyNumbersAndOnlyRealOnes() throws {
        var l = try asked("skyline", 14)
        take(&l, [["draw": [["k": "erase", "steps": [99, 0], "items": Array(0..<120) + [5000]]]]])
        #expect(Pad.replaced(items(l)).count == 120)
        take(&l, [["draw": [["k": "erase", "steps": [99], "items": [5000]]]]])
        #expect(items(l).count == 215 && l.page().steps.count == 15)
    }
    @Test func thePieceNothingIsDrawnOverStaysInItsStep() {
        var l = Sketchbook()
        take(&l, [["title": "Bike", "name": "frame", "draw": [line([[225, 465], [315, 200], [600, 200], [775, 465], [495, 470], [315, 200]])]]])
        take(&l, [["name": "fork", "draw": [["k": "erase", "steps": [Int](), "items": [0]], line([[225, 465], [274, 321], [315, 200]], "blue")]]])
        #expect(items(l).count == 4 && items(l)[2].replaces == 0 && items(l)[2].moved == nil)
        #expect(l.page().lines == [[2], [3]])
    }

    @Test func movingAStepShiftsItsLinesAndWipesTheOld() throws {
        var l = try asked("floor-plan", 9)
        let before = items(l)
        take(&l, [["draw": [["k": "move", "steps": [6], "items": [Int](), "by": [-50, 0]]], "say": "It's further left now."]])
        let all = items(l), gone = Pad.replaced(all)
        #expect(all.count == before.count + 17 && Set(gone.keys) == Set(57...72))
        for i in 0..<16 {
            let old = before[57 + i], new = all[before.count + 1 + i]
            #expect(new.replaces == 57 + i && near(new.bounds, old.bounds.offsetBy(dx: -0.05, dy: 0)) && new.color == old.color && new.text == old.text)
        }
        // It takes no time of the pen, and is told under the step that drew it, so that it can be moved back.
        #expect(PageView.times(l.page().steps.last!).dropFirst().allSatisfy { $0 == 0 })
        var next = l
        #expect(next.told().contains("STEP 6 \"\" #106-#121 in [") && !next.told().contains("STEP 10") && !next.told().contains("\n#57 "))
        take(&next, [["draw": [["k": "move", "steps": [6], "items": [Int](), "by": [50, 0]]]]])
        #expect(zip(seen(items(next)), seen(before)).allSatisfy { near($0.bounds, $1.bounds) && $0.text == $1.text } && seen(items(next)).count == seen(before).count)
        // Kept and opened again it is the same.
        #expect(try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(next.board)) == next.board)
    }
    @Test func aMoveNeverLeavesTheSheetAndStaysTogether() throws {
        var l = Sketchbook()
        take(&l, [["title": "T", "draw": [line([[100, 100], [300, 100]]), line([[200, 520], [250, 600]])]]])
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [-900, 400]]]]])
        let now = seen(items(l))
        #expect(near(now[0].bounds, CGRect(x: 0, y: 0.125, width: 0.2, height: 0)) && near(now[1].bounds, CGRect(x: 0.1, y: 0.545, width: 0.05, height: 0.08)))
        // Nowhere to go, or no such step: nothing happens.
        let count = items(l).count
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [-100, 0]]]], ["draw": [["k": "move", "steps": [7], "items": [70], "by": [100, 0]]]]])
        #expect(items(l).count == count)
    }
    @Test func aChartIsNotMovedNorRecoloured() {
        var l = Sketchbook()
        take(&l, [["title": "Pay", "draw": [["k": "chart", "kind": "bars", "box": [50, 50, 700, 450], "names": ["A", "B"], "unit": "", "series": [["name": "x", "values": [1, 2], "color": "blue"]]]]]])
        let count = items(l).count
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [50, 0]], ["k": "recolor", "steps": [1], "items": [Int](), "color": "red"]]]])
        #expect(count > 4 && items(l).count == count)
        take(&l, [["draw": [["k": "erase", "steps": [1], "items": [Int]()]]]])
        #expect(seen(items(l)).isEmpty)
    }

    @Test func recolouringKeepsShapesWordsAndLayers() throws {
        var l = try asked("cat", 10)
        let before = items(l)
        take(&l, [["draw": [["k": "recolor", "steps": [Int](), "items": [46, 47, 48], "color": "blue"]], "say": "Now it's blue."]])
        let all = items(l), now = seen(all)
        #expect(Set(Pad.replaced(all).keys) == [46, 47, 48] && now.count == before.count)
        // The same shapes in the same order: what lay on top of it still does.
        #expect(zip(now, before).enumerated().allSatisfy { i, p in p.0.shape == p.1.shape && p.0.color == ((46...48).contains(i) ? .blue : p.1.color) })
        // Words are always written in ink, and what has the colour already stays.
        var plan = try asked("floor-plan", 9)
        let words = items(plan).count, names = seen(items(plan)).filter { !$0.text.isEmpty }
        take(&plan, [["draw": [["k": "recolor", "steps": [9], "items": [Int](), "color": "red"]]]])
        #expect(seen(items(plan)).filter { !$0.text.isEmpty } == names && items(plan).count >= words)
    }
    @Test func namesLieOnTopAndNotOnEachOther() {
        let name = PadItem(["k": "text", "at": [200, 100], "align": "center", "text": "One World"])!, more = PadItem(["k": "text", "at": [200, 150], "align": "center", "text": "Trade Center"])!, wall = PadItem(["k": "box", "box": [100, 50, 400, 300], "text": ""])!
        #expect(Pad.order([name, wall]) == [1, 0] && Pad.order([wall, wall]) == [0, 1])
        // A cloud of many short pieces under the second line of a name does not push it onto the first.
        let cloud = PadItem(["k": "line", "path": (0..<40).map { [100 + $0 * 5, 175 + $0 % 3] }])!
        let frames = Pad.frames([cloud, name, more], width: Pad.wide).compactMap(\.self), over = frames[0].intersection(frames[1])
        #expect(over.isNull || over.height < 4)
    }
    @Test func movedAndRecolouredInOneAnswer() {
        for together in [true, false] {
            var l = Sketchbook()
            take(&l, [["title": "T", "name": "ball", "draw": [["k": "box", "box": [100, 100, 200, 200], "shape": "oval", "text": "", "color": "blue"] as [String: Any]]], ["name": "wall", "draw": [line([[10, 10], [500, 10]])]]])
            let move: [String: Any] = ["k": "move", "steps": [1], "items": [Int](), "by": [100, 0]], red: [String: Any] = ["k": "recolor", "steps": [1], "items": [Int](), "color": "red"]
            take(&l, together ? [["draw": [move, red]]] : [["draw": [move]], ["draw": [red]]])
            let now = seen(items(l))
            #expect(now.count == 2 && now[0].color == .red && near(now[0].bounds, CGRect(x: 0.2, y: 0.1, width: 0.1, height: 0.1)))
            #expect(l.page().lines[0].count == 1)
            // One change to the eye: from where it was, already in its new colour.
            if together { #expect(items(l).count == 4 && now[0].moved == CGPoint(x: 0.1, y: 0) && now[0].replaces == 0) }
            // Taken away after that, it is gone.
            take(&l, [["draw": [["k": "erase", "steps": [1], "items": [Int]()]]]])
            #expect(seen(items(l)).count == 1)
        }
    }
    @Test func whatIsNotWellFormedIsNoChange() {
        #expect(PadItem(["k": "move", "steps": [1], "items": [Int](), "by": [0, 0]]) == nil && PadItem(["k": "move", "steps": [1], "by": [5]]) == nil && PadItem(["k": "move", "by": [50, 0]]) == nil)
        #expect(PadItem(["k": "recolor", "steps": [1], "color": "mauve"]) == nil && PadItem(["k": "recolor", "steps": [1], "color": "gray"])?.change?.isQuiet == true)
        // In a first answer there is nothing to change.
        var l = Sketchbook()
        take(&l, [["title": "T", "draw": [["k": "move", "steps": [1], "items": [0], "by": [50, 0]], line([[10, 10], [200, 10]])]]])
        #expect(items(l).count == 1 && items(l)[0].change == nil)
    }
    private static func named(_ text: String, _ box: [Int]) -> [String: Any] { ["k": "box", "box": box, "shape": "rect", "text": text, "color": "blue"] }
    @Test func twoThingsWithWordsChangePlaces() {
        var l = Sketchbook()
        take(&l, [["title": "Swap", "name": "a", "draw": [Self.named("A", [100, 100, 300, 200])]], ["name": "b", "draw": [Self.named("B", [500, 100, 700, 200])]]])
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [400, 0]], ["k": "move", "steps": [2], "items": [Int](), "by": [-400, 0]]], "say": "They changed places."]])
        let now = seen(items(l))
        #expect(now.map(\.text) == ["A", "B"])
        #expect(now.count == 2 && near(now[0].bounds, CGRect(x: 0.5, y: 0.1, width: 0.2, height: 0.1)) && near(now[1].bounds, CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.1)))
        // Drawn by the pen on the same box it still takes the place of what is there.
        take(&l, [["draw": [Self.named("C", [500, 100, 700, 200])]]])
        #expect(seen(items(l)).map(\.text) == ["B", "C"])
    }
    @Test func whatIsMovedAwayGoesAtOnceAlsoWhenSomethingIsWrittenInItsPlace() {
        var l = Sketchbook()
        take(&l, [["title": "T", "draw": [Self.named("Table", [100, 100, 300, 200])]]])
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [400, 0]], Self.named("Desk", [100, 100, 300, 200])]]])
        // 0 table, 1 wiped off, 2 table further on, 3 desk.
        #expect(Pad.replaced(items(l)) == [0: 1] && seen(items(l)).map(\.text) == ["Table", "Desk"])
    }
    @Test func movedNamesDoNotUseUpTheNamesOfAnAnswer() {
        var l = Sketchbook()
        let name = { (i: Int, y: Int) -> [String: Any] in ["k": "text", "at": [80 + i * 100, y], "align": "center", "size": "normal", "text": "n\(i)", "color": "ink"] }
        take(&l, [["title": "T", "draw": [line([[10, 10], [500, 10]])] + (0..<9).map { name($0, 100) }]])
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [0, 100]]]], ["draw": (0..<9).map { name($0, 500) }]])
        #expect(seen(items(l)).count { $0.isWriting } == 18)
    }
    @Test func aNameSlidesFromWhereItStood() throws {
        // The first of them stands beside the line it was put on, the moved one right where it was sent.
        let wall = PadItem(["k": "line", "path": [[100, 100], [500, 100]], "tip": true])!, name = PadItem(["k": "text", "at": [300, 100], "align": "center", "text": "Kitchen"])!
        var wipe = PadItem(["k": "erase", "items": [1]])!; wipe.change = nil
        let all = [wall, name, wipe, name.copy(of: 1, by: CGPoint(x: 0, y: 0.3))], frames = Pad.frames(all, width: Pad.wide)
        let from = try #require(PageView.slides(all[3], frames[3], frames)), a = try #require(frames[1]), b = try #require(frames[3])
        #expect(abs(b.midY - a.midY + from.height) < 0.01 && abs(from.height + 0.3 * Pad.wide) > 5)
        #expect(PageView.slides(wall.copy(of: 0, by: CGPoint(x: 0.1, y: 0)), nil, frames) == CGSize(width: -0.1 * Pad.wide, height: 0) && PageView.slides(name, frames[1], frames) == nil)
    }
    @Test func aChineseSheetIsToldAndChanged() throws {
        var l = Sketchbook()
        let say = String(repeating: "这是一间明亮的厨房和客厅", count: 12)
        take(&l, [["title": "小公寓", "name": "厨房", "draw": [Self.named("厨房", [100, 100, 300, 200])], "say": say]])
        #expect(l.told().contains("STEP 1 \"厨房\" #0"))
        take(&l, [["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [300, 0]], ["k": "recolor", "steps": [1], "items": [Int](), "color": "red"]], "say": "厨房移到了右边。"]])
        #expect(seen(items(l)).map(\.text) == ["厨房"] && seen(items(l))[0].color == .red)
        #expect(Export.picture(l.page(), .finePen, width: 300, scale: 1) != nil && Export.pdf(l.board) != nil)
    }
    /// Many changes in a row with anything for numbers: nothing is lost, doubled or left from another step, and it opens again as it was.
    @Test func manyOddChangesInARow() throws {
        // The same numbers every time, or a failure could not be found again.
        struct Dice: RandomNumberGenerator { var state: UInt64 = 7; mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state ^ (state >> 29) } }
        var random = Dice()
        for name in ["cat", "floor-plan", "skyline"] {
            // Worked out on the page itself: an answer stops at so many lines.
            var page = BoardPage(steps: try Sketchbook.saved(name, 9))
            for round in 0..<12 {
                let before = seen(page.items).count, known = page.steps.count, numbers = { (n: Int) in (0..<n).map { _ in Int.random(in: -3...260, using: &random) } }
                let k = ["move", "recolor"].randomElement(using: &random)!, stroke: [String: Any] = ["k": k, "steps": numbers(2).map { $0 % 14 }, "items": numbers(6), "by": [Int.random(in: -2000...2000, using: &random), Int.random(in: -300...300, using: &random)], "color": "teal"]
                for draw in [[stroke, stroke], [["k": "recolor", "steps": [2, 2], "items": numbers(3), "color": "red"], ["k": "move", "steps": [2], "items": [Int](), "by": [5, 5]]]] as [[[String: Any]]] {
                    page.steps.append(Step(id: page.steps.count + 1, sketch: page.changed(draw.compactMap { PadItem($0) }, known: known)))
                }
                let all = page.items, owned = page.lines.joined()
                #expect(seen(all).count == before && Set(owned).count == owned.count && owned.count == before, "\(name) \(round)")
                #expect(all.allSatisfy { $0.change == nil && $0.bounds.minX > -1e-9 && $0.bounds.maxX < 1 + 1e-9 && $0.bounds.minY > -1e-9 && $0.bounds.maxY < Pad.height + 1e-9 }, "\(name) \(round)")
                #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page)) == page)
            }
        }
    }
    /// A page on which much was moved holds many lines that nobody sees any more. It can still be changed.
    @Test func aPageOnWhichMuchWasMovedCanStillBeChanged() {
        var l = Sketchbook()
        take(&l, (0..<5).map { i in ["name": "thing \(i)", "draw": (0..<14).map { line([[100 + $0 * 40, 100 + i * 80], [130 + $0 * 40, 120 + i * 80]]) }] })
        // All 70 lines to and fro, a few times.
        for i in 0..<4 { take(&l, [["draw": [["k": "move", "steps": [1, 2, 3, 4, 5], "items": [Int](), "by": [i % 2 == 0 ? 50 : -50, 0]]]]]) }
        #expect(seen(items(l)).count == 70)
        take(&l, [["draw": [["k": "erase", "steps": [1], "items": [Int]()]]]])
        #expect(seen(items(l)).count == 56, "of \(items(l).count) lines \(seen(items(l)).count) are seen")
    }
}

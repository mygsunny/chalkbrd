import Foundation
import SwiftUI
import Testing

/// Pictures that are asked for: the short form they are written in, the repeats drawn on the Mac, and the most lines they take.
private func item(_ m: [String: Any], in body: PadItem? = nil) -> PadItem? { PadItem.all(m, in: body).first }
private func many(_ m: [String: Any], in body: PadItem? = nil) -> Repeat? { if case .many(let r) = item(m, in: body)?.shape { r } else { nil } }
private func answer(_ steps: [[String: Any]]) -> Sketchbook { var b = Sketchbook(); b.answer(steps); return b }
private let tower: [String: Any] = ["k": "l", "p": [100, 600, 100, 200, 150, 100, 200, 200, 200, 600], "f": "c", "c": "gray"]
private let windows: [String: Any] = ["k": "rows", "p": [Int](), "n": [6, 12], "f": "box", "c": "blue"]
private func holds(_ o: [CGPoint], _ p: CGPoint) -> Bool { Path { $0.addLines(o); $0.closeSubpath() }.contains(p) }

@Suite struct RepeatTests {
    @Test func oldAndCompactFormsGiveTheSameStrokes() throws {
        for (n, f) in ["o", "os", "c", "cs", "a", "as"].enumerated() {
            for c in ["ink", "gray", "orange"] {
                let old: [String: Any] = ["k": "line", "path": [[10, 20], [300, 40], [200, 600]], "closed": f.hasPrefix("c"), "tip": f.hasPrefix("a"), "smooth": f.hasSuffix("s"), "color": c]
                let places: [Int] = [10, 20, 300, 40, 200, 600] + (n % 2 == 1 ? [7] : [])
                let new = item(["k": "l", "p": places, "f": f, "c": c])
                #expect(new == item(old) && new != nil, "\(f) \(String(describing: new)) \(String(describing: item(old)))")
            }
        }
        for f in ["rect", "oval"] { #expect(item(["k": "b", "p": [10, 20, 300, 400], "f": f, "c": "blue"]) == item(["k": "box", "box": [10, 20, 300, 400], "shape": f, "text": "", "color": "blue"])) }
        for (f, align, size) in [("left", "left", "normal"), ("mid", "center", "normal"), ("big", "center", "big")] {
            let words = item(["k": "t", "p": [100, 200], "f": f, "t": "Bath"])
            #expect(words == item(["k": "text", "at": [100, 200], "align": align, "size": size, "text": "Bath", "color": "ink"]) && words != nil)
        }
    }
    @Test func aBrokenCompactLineIsDropped() {
        let broken: [[String: Any]] = [["k": "l", "p": [5, 5], "f": "c", "c": "ink"], ["k": "l", "f": "o"], ["k": "b", "p": [1, 2, 3], "f": "rect", "c": "ink"], ["k": "t", "p": [5, 5], "f": "mid", "t": ""], ["k": "l", "p": ["a", "b", "c", "d"], "f": "o", "c": "ink"],
            ["k": "rows", "p": [0, 0, 500, 500], "n": [3], "f": "box", "c": "ink"], ["k": "rows", "p": [0, 0, 500, 500], "n": [3, 3], "f": "tree", "c": "ink"], ["k": "rows", "p": [Int](), "n": [3, 3], "f": "box", "c": "ink"],
            ["k": "hatch", "p": [0, 0, 500, 500], "f": "/", "c": "ink"], ["k": "scatter", "p": [10, 10], "n": 5, "size": 20, "f": "dot", "c": "ink"], ["k": "hatch", "p": [100, 100, 100, 100], "gap": 10, "f": "-", "c": "ink"]]
        for m in broken { #expect(PadItem.all(m).isEmpty, "\(m)") }
        // Numbers that make no sense are brought into reach.
        #expect(many(["k": "scatter", "p": [-900, 0, 5000, 9000], "n": 1_000_000_000, "size": -5, "f": "star", "c": "ink"]).map { Sweep.of($0).count } == Repeat.most)
        // What fills a shape that came to nothing does not fill the one before it.
        let l = answer([["name": "a", "draw": [tower, ["k": "l", "p": [5, 5, 5, 5], "f": "c", "c": "ink"], windows]]])
        #expect(l.items().count == 1)
    }
    @Test func theRepeatFillsTheShapeOfTheStepBefore() throws {
        let l = answer([["name": "tower", "draw": [tower, ["k": "l", "p": [0, 600, 1000, 600], "f": "o", "c": "ink"]]], ["name": "windows", "draw": [windows]]])
        #expect(l.page().steps.count == 2 && l.page().steps[1].sketch[0].bounds == l.page().steps[0].sketch[0].bounds)
    }

    @Test func rowsFillTheirBox() throws {
        let r = try #require(many(["k": "rows", "p": [100, 80, 400, 620], "n": [6, 12], "f": "box", "c": "ink"])), box = CGRect(x: 0.1, y: 0.08, width: 0.3, height: 0.54)
        #expect(r.pieces.count == 72 && r.pieces.joined().allSatisfy { $0.closed && $0.points.allSatisfy(box.contains) })
        // They reach to all of its sides.
        let all = r.pieces.joined().flatMap(\.points)
        #expect(all.map(\.x).min()! < 0.12 && all.map(\.x).max()! > 0.38 && all.map(\.y).min()! < 0.1 && all.map(\.y).max()! > 0.6)
        // A wall that leans: they lean with it.
        let wall = try #require(many(["k": "rows", "p": [100, 100, 300, 200, 300, 400, 100, 500], "n": [2, 1], "f": "post", "c": "ink"])).pieces.map { $0[0].points }
        #expect(abs(wall[0][0].x - wall[0][1].x) < 0.01 && hypot(wall[0][0].x - wall[0][1].x, wall[0][0].y - wall[0][1].y) > hypot(wall[1][0].x - wall[1][1].x, wall[1][0].y - wall[1][1].y) + 0.03)
    }
    @Test func aRepeatStaysInsideTheShapeBeforeIt() throws {
        let body = try #require(item(tower)), oval = try #require(item(["k": "b", "p": [300, 100, 700, 500], "f": "oval", "c": "orange"]))
        for m: [String: Any] in [windows, ["k": "hatch", "p": [Int](), "gap": 12, "f": "/", "c": "ink"], ["k": "scatter", "p": [Int](), "n": 60, "size": 20, "f": "dash", "c": "ink"]] {
            for b in [body, oval] {
                let r = try #require(many(m, in: b)), edge = r.smooth ? Brush.curve(r.area, closed: true) : r.area
                let middle = CGPoint(x: b.bounds.midX, y: b.bounds.midY)
                #expect(r.pieces.count > 9 && r.pieces.joined().flatMap(\.points).allSatisfy { holds(edge, CGPoint(x: $0.x + (middle.x - $0.x) * 0.01, y: $0.y + (middle.y - $0.y) * 0.01)) }, "\(m["k"]!)")
            }
        }
        // No windows in the air beside the pointed top.
        #expect(try #require(many(windows, in: body)).pieces.count < 72)
    }
    /// Dark patches of a soccer ball were covered with crossing lines: shading is one tone, and only boards and water have lines.
    @Test func shadingIsATone() throws {
        func hatch(_ f: String, _ gap: Int) throws -> Repeat { try #require(many(["k": "hatch", "p": [100, 100, 300, 300], "gap": gap, "f": f, "c": "ink"])) }
        for f in ["shade", "/", "\\"] { #expect(try hatch(f, 20).isShade(quiet: false, colour: false) && hatch(f, 20).isShade(quiet: false, colour: true)) }
        #expect(try hatch("-", 9).isShade(quiet: true, colour: false))
        #expect(try !hatch("-", 9).isShade(quiet: false, colour: true) && !hatch("|", 20).isShade(quiet: true, colour: false))
        #expect(try hatch("shade", 8).tone > hatch("shade", 16).tone && hatch("shade", 16).tone > hatch("shade", 30).tone)
        #expect(try #require(many(["k": "rows", "p": [100, 100, 300, 300], "n": [3, 3], "f": "box", "c": "ink"])).isShade(quiet: true, colour: false) == false)
        // Leaning lines are dark on the page as well, also between them.
        let l = answer([["name": "patch", "draw": [["k": "hatch", "p": [200, 200, 800, 500], "gap": 30, "f": "/", "c": "ink"]]]])
        let image = try #require(Export.picture(l.page(), .detailed, width: 600, scale: 1)?.cgImage(forProposedRect: nil, context: nil, hints: nil)), rep = NSBitmapImageRep(cgImage: image)
        let row = (0..<40).compactMap { rep.colorAt(x: image.width * 45 / 100 + $0, y: image.height / 2)?.usingColorSpace(.sRGB)?.brightnessComponent }
        #expect(row.count == 40 && row.max()! - row.min()! < 0.06 && row.max()! < 0.9)
    }
    @Test func hatchStaysInsideItsOutline() throws {
        for f in ["-", "|", "/", "\\"] {
            // An L: a line across its notch is cut in two or ends there.
            let r = try #require(many(["k": "hatch", "p": [100, 100, 300, 100, 300, 300, 600, 300, 600, 600, 100, 600], "gap": 20, "f": f, "c": "gray"]))
            #expect(r.pieces.count > 15 && r.pieces.joined().allSatisfy { l in (1..<10).allSatisfy { let t = Double($0) / 10; return holds(r.area, CGPoint(x: l.points[0].x + (l.points[1].x - l.points[0].x) * t, y: l.points[0].y + (l.points[1].y - l.points[0].y) * t)) } }, "\(f)")
        }
    }
    @Test func scatterIsTheSameEveryTime() throws {
        for f in ["dot", "star", "dash", "tree", "wave"] {
            let m: [String: Any] = ["k": "scatter", "p": [100, 100, 900, 400], "n": 50, "size": 24, "f": f, "c": "green"]
            let a = try #require(many(m)).pieces, b = try #require(many(m)).pieces
            #expect(a.count == 50 && a.map { $0.map(\.points) } == b.map { $0.map(\.points) })
            #expect(Set(a.map { "\($0[0].points[0])" }).count == 50)
        }
    }
    @Test func aRepeatOverTheLimitIsCut() throws {
        let r = try #require(many(["k": "rows", "p": [0, 0, 1000, 700], "n": [100, 90], "f": "dash", "c": "ink"]))
        #expect(r.across * r.down <= Repeat.most && r.pieces.count <= Repeat.most && r.across > 5 && r.down > 5)
        #expect(try #require(many(["k": "hatch", "p": [0, 0, 1000, 700], "gap": 4, "f": "|", "c": "ink"])).pieces.count <= 80)
    }
    /// The railing of Bow Bridge in the trial: three corners along the top and one below made one black patch.
    @Test func wrongCornersMakeNoBlackPatch() throws {
        for m: [String: Any] in [["k": "rows", "p": [380, 315, 530, 303, 680, 315, 680, 340], "n": [16, 1], "f": "post", "c": "ink"], ["k": "rows", "p": [380, 315, 420, 340], "n": [16, 4], "f": "post", "c": "ink"]] {
            guard let r = many(m) else { continue }
            let middles = r.pieces.map { CGPoint(x: ($0[0].points[0].x + $0[0].points[1].x) / 2, y: ($0[0].points[0].y + $0[0].points[1].y) / 2) }
            #expect(r.pieces.allSatisfy { abs($0[0].points[0].x - $0[0].points[1].x) < 0.01 })
            #expect(middles.indices.allSatisfy { i in middles.indices.allSatisfy { i == $0 || hypot(middles[i].x - middles[$0].x, middles[i].y - middles[$0].y) > 0.004 } })
        }
    }

    @Test func aRepeatIsToldAndWipedAsOne() {
        var l = answer([["name": "tower", "draw": [tower, windows]], ["name": "sea", "draw": [["k": "scatter", "p": [0, 540, 1000, 620], "n": 40, "size": 20, "f": "wave", "c": "teal"]]]])
        let told = l.told()
        #expect(told.contains("STEP 1 \"tower\" #0-#1 in [100,100,200,600] gray, blue:") && told.contains("\n#1 rows 6x12 box in [100,100,200,600] blue") && told.contains("\n#2 scatter 40 wave in [0,540,1000,620] teal"), "\(told)")
        l.answer([["draw": [["k": "erase", "steps": [Int](), "items": [1]]], "say": "Gone."]])
        #expect(Set(Pad.replaced(l.items()).keys) == [1])
    }
    @Test func aRepeatMovesAndIsRecolouredAsOne() throws {
        var l = answer([["name": "tower", "draw": [tower, windows]]])
        let before = try #require(many(windows, in: item(tower))).pieces
        l.answer([["draw": [["k": "move", "steps": [1], "items": [Int](), "by": [300, 0]], ["k": "recolor", "steps": [Int](), "items": [1], "color": "yellow"]], "say": "There."]])
        let all = l.items(), gone = Pad.replaced(all), seen = all.indices.filter { gone[$0] == nil && !all[$0].isEraser }.map { all[$0] }
        #expect(seen.count == 2 && seen[1].color == .yellow)
        guard case .many(let r) = seen[1].shape else { Issue.record("no repeat"); return }
        // The same windows, each as far to the right.
        #expect(r.pieces.count == before.count && zip(r.pieces, before).allSatisfy { abs($0[0].points[0].x - $1[0].points[0].x - 0.3) < 1e-6 && abs($0[0].points[0].y - $1[0].points[0].y) < 1e-6 })
    }
    /// Only the number of the tower is given: its windows go along, and are not moved twice when they are given as well. Several answers in a row.
    @Test func whatFillsAShapeGoesWithIt() throws {
        for given in [[0], [0, 1], [1, 0]] {
            var l = answer([["name": "tower", "draw": [tower, windows, ["k": "scatter", "p": [0, 540, 1000, 620], "n": 9, "size": 20, "f": "wave", "c": "teal"]]]])
            for n in 1...3 {
                let all = l.items(), gone = Pad.replaced(all), now = given.map { g in all.indices.last { i in var at = i; while let of = all[at].replaces { at = of }; return at == g && gone[i] == nil }! }
                l.answer([["draw": [["k": "move", "steps": [Int](), "items": now, "by": [100, 0]]], "say": "There."]])
                let new = l.items(), left = Pad.replaced(new), seen = new.indices.filter { left[$0] == nil && !new[$0].isEraser }.map { new[$0] }
                #expect(seen.count == 3 && seen.filter { abs($0.bounds.minX - 0.1 - 0.1 * Double(n)) < 1e-6 }.count == 2, "\(given) \(n)")
            }
        }
        func after(_ draw: [[String: Any]]) -> Int {
            var l = answer([["name": "tower", "draw": [tower, windows]]])
            l.answer([["draw": draw, "say": "Gone."]])
            let all = l.items(), gone = Pad.replaced(all)
            return all.indices.count { gone[$0] == nil && !all[$0].isEraser }
        }
        let wipe: [String: Any] = ["k": "erase", "steps": [Int](), "items": [0]]
        #expect(after([wipe]) == 0)
        // Drawn anew: the windows stay on it.
        #expect(after([wipe, ["k": "box", "box": [100, 100, 200, 600], "shape": "rect", "text": "", "color": "blue"]]) == 2)
    }
    @Test func windowsWaitForTheirTower() throws {
        let l = answer([["name": "a", "draw": [tower, ["k": "b", "p": [300, 100, 500, 600], "f": "rect", "c": "gray"], windows, ["k": "hatch", "p": [110, 210, 150, 590], "gap": 12, "f": "/", "c": "ink"], ["k": "scatter", "p": [600, 100, 900, 200], "n": 9, "size": 20, "f": "star", "c": "yellow"]]]])
        let items = l.items()
        #expect(items.indices.map { Pad.body(of: $0, in: items) } == [nil, nil, 1, 0, nil])
        #expect(!PageView.hasGround([1], drawn: 1, ahead: [], busy: [0]) && !PageView.hasGround([1], drawn: 2, ahead: [], busy: [1]) && PageView.hasGround([1], drawn: 2, ahead: [], busy: []) && PageView.hasGround([1], drawn: 0, ahead: [1], busy: [0]) && PageView.hasGround(nil, drawn: 0, ahead: [], busy: []))
    }
    @Test func rowsRunAcrossWhicheverWayTheCornersAreGiven() throws {
        let a = try #require(many(["k": "rows", "p": [100, 100, 300, 120, 300, 600, 100, 600], "n": [3, 9], "f": "post", "c": "ink"])), b = try #require(many(["k": "rows", "p": [100, 100, 100, 600, 300, 600, 300, 120], "n": [3, 9], "f": "post", "c": "ink"]))
        #expect(a.pieces.map { $0.map(\.points) } == b.pieces.map { $0.map(\.points) })
    }
    /// Anything for figures: nothing beside the limits, nothing endless, and a picture and a document come of it. Moved, it has the same pieces.
    @Test func oddFiguresDoNoHarm() throws {
        struct Dice: RandomNumberGenerator { var state: UInt64 = 11; mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state ^ (state >> 29) } }
        var random = Dice(), draw: [[String: Any]] = [], made = 0
        for _ in 0..<400 {
            let k = ["rows", "hatch", "scatter"].randomElement(using: &random)!, f = ["dash", "post", "box", "dot", "star", "tree", "wave", "-", "|", "/", "\\"].randomElement(using: &random)!
            let p = (0..<[0, 1, 4, 5, 6, 8, 11].randomElement(using: &random)!).map { _ in Int.random(in: -200...1300, using: &random) }
            let m: [String: Any] = ["k": k, "p": p, "f": f, "c": "ink", "n": k == "rows" ? [Int.random(in: -2...300, using: &random), Int.random(in: 0...300, using: &random)] as Any : Int.random(in: -5...900, using: &random), "size": Int.random(in: -5...900, using: &random), "gap": Int.random(in: -5...900, using: &random)]
            guard let r = many(m, in: item(tower)) else { continue }
            made += 1
            #expect((1...Repeat.most).contains(r.pieces.count) && r.moved(CGPoint(x: 0.137, y: 0.051)).pieces.count == r.pieces.count, "\(m)")
            #expect(PageView.sweeping(r) >= 0.5 && PageView.sweeping(r) <= 2 && Sweep.of(r).tip(0.5) != nil)
            if draw.count < 30 { draw.append(m) }
        }
        #expect(made > 100)
        let l = answer([["name": "塔", "draw": [tower, ["k": "t", "p": [500, 300], "f": "big", "t": "东方明珠"]]]] + stride(from: 0, to: 30, by: 10).map { ["name": "x", "draw": Array(draw[$0..<$0 + 10])] })
        for style in DrawingStyle.allCases {
            var one = l.board; one.style = style
            #expect(Export.picture(l.page(), style, width: 300, scale: 1) != nil && (Export.pdf(one) ?? Data()).count > 5000, "\(style)")
        }
    }
    @Test func aSavedPageWithRepeatsOpensTheSame() throws {
        let page = answer([["name": "tower", "draw": [tower, windows, ["k": "hatch", "p": [Int](), "gap": 12, "f": "\\", "c": "ink"]]]]).page(), data = try JSONEncoder().encode(page), back = try JSONDecoder().decode(BoardPage.self, from: data)
        #expect(back == page && back.items.count == 3)
        // The figures are kept, not the pieces.
        #expect(data.count < 4000)
    }

    @Test func twoHundredPiecesAreDrawnInUnderThreeSeconds() throws {
        let wall: [String: Any] = ["k": "rows", "p": [100, 100, 900, 600], "n": [10, 10], "f": "box", "c": "ink"]
        let l = answer([["name": "a", "draw": [tower]], ["name": "walls", "draw": [wall, wall]], ["name": "one", "draw": [["k": "rows", "p": [100, 100, 200, 200], "n": [2, 1], "f": "dot", "c": "ink"]]]])
        let times = PageView.times(l.page().steps[1])
        #expect(times.reduce(0, +) < 3 && times.allSatisfy { $0 >= 0.5 } && PageView.times(l.page().steps[2])[0] >= 0.5)
        #expect(PageView.seen(l.page().steps[1].sketch[0]) == 0.4 && PageView.seen(l.page().steps[0].sketch[0]) == 0)
    }
    @Test func theChalkStaysOnThePieceItDraws() throws {
        for m: [String: Any] in [windows, ["k": "hatch", "p": [Int](), "gap": 30, "f": "/", "c": "ink"], ["k": "scatter", "p": [Int](), "n": 12, "size": 20, "f": "tree", "c": "green"]] {
            let r = try #require(many(m, in: item(tower))), sweep = Sweep.of(r), whole = sweep.path(1, width: 1000)
            var lengths: [CGFloat] = []
            for i in 0...20 {
                let drawn = Double(i) / 20, tip = try #require(sweep.tip(drawn)), so = sweep.path(drawn, width: 1000)
                #expect(whole.strokedPath(StrokeStyle(lineWidth: 2, lineCap: .round)).contains(CGPoint(x: tip.x * 1000, y: tip.y * 1000)), "\(m["k"]!) \(i)")
                if i > 0 { #expect(so.strokedPath(StrokeStyle(lineWidth: 2, lineCap: .round)).contains(CGPoint(x: tip.x * 1000, y: tip.y * 1000)) || drawn == 0) }
                var n: CGFloat = 0; so.forEach { _ in n += 1 }; lengths.append(n)
            }
            #expect(lengths == lengths.sorted() && lengths[0] == 0 && lengths[20] > lengths[10])
        }
    }

}

import CoreGraphics
import Foundation
import Testing

struct BoardPageTests {
    typealias K = BoardKit
    private var castle: BoardPage {
        BoardPage(title: "The castle", steps: [
            K.step(1, "castle", [K.box(100, 200, 400, 500, .blue, solid: true), K.line([150, 250, 200, 250])]),
            K.step(2, "sun", [K.box(800, 80, 900, 180, .yellow, solid: true)]),
        ])
    }

    // MARK: Told

    @Test func tellsEveryStepWithItsNumberPlaceAndLines() {
        let told = castle.told(3)
        #expect(told.hasPrefix("PAGE 3 \"The castle\":"))
        #expect(told.contains("STEP 1 \"castle\" #0-#1 in [100,200,400,500] blue, ink:"))
        #expect(told.contains("#1 line [150,250] to [200,250] ink"))
        #expect(told.contains("STEP 2 \"sun\" #2 in [800,80,900,180] yellow:"))
        #expect(BoardPage().told(1).hasSuffix("empty"))
    }
    @Test func whatIsWipedOffIsNotToldAndTheOthersKeepTheirNumbers() {
        var page = castle
        page.steps.append(K.step(3, "", page.changed(K.stroke(#"{"k":"erase","steps":[1],"items":[]}"#), known: 2)))
        #expect(page.lines == [[], [2], []])
        let told = page.told(1)
        #expect(!told.contains("castle\" #"))
        #expect(told.contains("STEP 2 \"sun\" #2 "))
        #expect(page.short(1) == "PAGE 1 \"The castle\": steps 2 \"sun\" [800,80,900,180]")
    }
    @Test func aVeryFullPageIsToldShorterButWithEveryStep() {
        func bent(_ x: Double, _ y: Double) -> PadItem { K.line([x, y, x + 90, y + 10, x + 50, 500]) }
        let steps = (0..<25).map { n in K.step(n, "thing \(n)", (0..<10).map { bent(Double(n * 30), Double(100 + $0 * 40)) }) }
        let told = BoardPage(steps: steps).told(1)
        #expect(told.count <= BoardPage.longest)
        for n in 1...25 { #expect(told.contains("STEP \(n) \"thing \(n - 1)\"")) }
        #expect(told.contains("more lines"))
    }
    @Test func tellsNightPhotosAndTheTilesThatAreFree() {
        var night = BoardPage(steps: [K.step(1, "", [PadItem(paper: .night)])])
        #expect(night.told(1).contains("on NIGHT paper"))
        night.photos = [Photo(box: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.2), words: String(repeating: "w", count: 900))]
        #expect(night.short(2).contains("REFERENCE PHOTO in [100,200,400,400]"))
        #expect(night.short(2).count < 500)
        var story = BoardPage()
        story.tiles = [K.tile(1, [1, 1, 2, 1]), K.tile(2, [1, 2, 1, 1])]
        story.tiles![1].paper = .night
        let told = story.told(1)
        #expect(told.contains("TILE 1 takes [1, 1, 2, 1]"))
        #expect(told.contains("TILE 2 (NIGHT) takes"))
        let free = told.components(separatedBy: " FREE: ")[1]
        #expect(["[3,1]", "[2,2]", "[3,2]"].allSatisfy(free.contains) && !free.contains("[1,1]") && !free.contains("[1,2]"))
        story.tiles = [K.tile(1, [1, 1, 3, 2])]
        #expect(story.told(1).contains("FREE: none"))
    }
    @Test func runsOfNumbersAreWrittenShort() { #expect(BoardPage.ranges([20, 4, 5, 6, 9, 10]) == "#4-#6, #9-#10, #20") }

    // MARK: Changes

    @Test func aMovedLineStaysWithItsStepAndInItsLayer() {
        var page = castle
        let new = page.changed(K.stroke(#"{"k":"move","steps":[1],"items":[],"by":[100,50]}"#), known: 2)
        #expect(new.first?.erases == [0, 1])
        #expect(new.dropFirst().map(\.replaces) == [0, 1])
        page.steps.append(K.step(3, "", new))
        #expect(page.lines == [[4, 5], [2], []])
        #expect(K.near(page.items[4].bounds, CGRect(x: 0.2, y: 0.25, width: 0.3, height: 0.3)))
        #expect(Pad.layers(page.items)[4] == 0)
        // Moved again by the number of the step, it goes on from where it is now.
        page.steps.append(K.step(4, "", page.changed(K.stroke(#"{"k":"move","steps":[1],"items":[],"by":[100,0]}"#), known: 3)))
        #expect(page.lines[0].count == 2)
        #expect(K.near(page.items[page.lines[0][0]].bounds, CGRect(x: 0.3, y: 0.25, width: 0.3, height: 0.3)))
    }
    @Test func whatIsMovedStaysOnThePageAsAWhole() {
        let new = castle.changed(K.stroke(#"{"k":"move","steps":[1],"items":[],"by":[900,900]}"#), known: 2).filter { !$0.isEraser }
        #expect(new.count == 2)
        #expect(abs(new[0].bounds.maxX - 1) < 0.0001 && abs(new[0].bounds.maxY - Pad.height) < 0.0001)
        #expect(abs(new[1].bounds.minX - new[0].bounds.minX - 0.05) < 0.0001)
    }
    @Test func recolouringTakesOnlyWhatChangesAndSparesWords() {
        var page = castle
        page.steps.append(K.step(3, "name", [K.text(500, 300, "Home")]))
        let new = page.changed(K.stroke(#"{"k":"recolor","steps":[1,3],"items":[],"color":"strong red"}"#), known: 3)
        // The body of the castle; what has another colour on it stays, unless it is named itself.
        #expect(new.first?.erases == [0] && new.dropFirst().map(\.color) == [.red] && new.last?.strong == true)
        let all = page.changed(K.stroke(#"{"k":"recolor","steps":[1],"items":[1],"color":"strong red"}"#), known: 3)
        #expect(all.dropFirst().map(\.color) == [.red, .red] && all.last?.strong == nil)
        #expect(page.changed(K.stroke(#"{"k":"recolor","steps":[2],"items":[],"color":"yellow"}"#), known: 3).isEmpty)
    }
    @Test func numbersOfTheTimeOfAskingDoNotTouchWhatCameSince() {
        var page = castle
        page.steps.append(K.step(3, "new", [K.box(500, 300, 600, 400)]))
        // Only two steps were there when it was asked: number 3 and line 3 are nothing yet.
        #expect(page.changed(K.stroke(#"{"k":"erase","steps":[3],"items":[3]}"#), known: 2).isEmpty)
        #expect(page.changed(K.stroke(#"{"k":"erase","steps":[3],"items":[]}"#), known: 3).first?.erases == [3])
    }
    @Test func whatFillsAShapeGoesWithIt() {
        let wall = K.box(100, 200, 400, 500, .blue, solid: true)
        let windows = PadItem.all(["k": "rows", "p": [Any](), "n": [3, 3], "f": "box", "c": "ink"], in: wall)
        #expect(windows.count == 1)
        let page = BoardPage(steps: [K.step(1, "house", [wall] + windows)])
        #expect(page.changed(K.stroke(#"{"k":"move","steps":[],"items":[0],"by":[50,0]}"#), known: 1).first?.erases == [0, 1])
    }

    // MARK: Carried and laid

    @Test func whatIsCarriedStaysOnThePageAndForgetsItsOldPlace() {
        var page = castle
        page.steps.append(K.step(3, "", page.changed(K.stroke(#"{"k":"move","steps":[1],"items":[],"by":[100,0]}"#), known: 2)))
        let same = page.carried([1], by: CGPoint(x: -0.1, y: 0), scale: 1)
        #expect(K.near(same[0].bounds, CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.3)))
        #expect(same.allSatisfy { $0.replaces == nil && $0.moved == nil && $0.erases == nil })
        let half = page.carried([1], by: .zero, scale: 0.5)
        #expect(abs(half[0].bounds.width - 0.15) < 0.0001 && abs(half[0].bounds.midX - 0.35) < 0.0001)
        for (by, k) in [(CGPoint(x: 5, y: 5), 1.0), (CGPoint(x: -5, y: -5), 4.0), (.zero, 100), (.zero, -3)] {
            for item in page.carried([1, 2], by: by, scale: k) { #expect(CGRect(x: 0, y: 0, width: 1, height: Pad.height).insetBy(dx: -0.0001, dy: -0.0001).contains(item.bounds)) }
        }
        #expect(page.carried([0, 9, -1], by: .zero, scale: 1).isEmpty)
    }
    @Test func aSceneGrowsWithItsTileAndReachesItsEdges() {
        let old = Tile.box(1, 1), sky = PadItem(shape: .box(old, round: false), text: "", color: .blue, isQuiet: false), boy = K.box(150, 200, 200, 250)
        var page = BoardPage(steps: [K.step(1, "sky", [sky], tile: 1), K.step(2, "boy", [boy], tile: 1), K.step(3, "other", [K.box(700, 200, 750, 250)], tile: 2)])
        page.tiles = [K.tile(1, [1, 1, 2, 2]), K.tile(2, [3, 1, 1, 1])]
        let new = page.laid(page.tiles![0], from: old)
        #expect(new.first?.erases == [0, 1])
        #expect(K.near(new[1].bounds, Tile.box(1, 1, 2, 2)))
        let k = min(Tile.box(1, 1, 2, 2).width / old.width, Tile.box(1, 1, 2, 2).height / old.height)
        #expect(abs(new[2].bounds.width - 0.05 * k) < 0.0001 && abs(new[2].bounds.height - 0.05 * k) < 0.0001)
        #expect(new[2].grown == k && new[2].replaces == 1)
        #expect(page.laid(K.tile(5, [1, 1, 1, 1]), from: old).isEmpty)
    }
    /// A thing recoloured by a step of another scene still belongs to the scene that drew it.
    @Test func whatAnotherSceneRecolouredStillGoesWithItsOwn() {
        var page = BoardPage(steps: [K.step(1, "boy", [K.box(400, 200, 450, 250)], tile: 2), K.step(2, "dog", [K.box(100, 200, 150, 250)], tile: 1)])
        page.tiles = [K.tile(1, [1, 1, 1, 1]), K.tile(2, [2, 1, 1, 1])]
        page.steps.append(K.step(3, "", page.changed(K.stroke(#"{"k":"recolor","steps":[1,2],"items":[],"color":"red"}"#), known: 2), tile: 1))
        let boy = page.lines[0]
        #expect(page.laid(K.tile(2, [2, 1, 2, 2]), from: Tile.box(2, 1)).first?.erases == boy)
    }

    // MARK: Paper of a scene

    @Test func nightHoldsOnlyInItsTile() {
        var page = BoardPage(steps: [K.step(7, "a", [K.box(50, 100, 90, 140)], tile: 1), K.step(8, "b", [K.box(400, 100, 450, 140)], tile: 2), K.step(9, "c", [K.box(700, 100, 750, 140)])])
        page.tiles = [K.tile(1, [1, 1, 1, 1]), K.tile(2, [2, 1, 1, 1])]
        page.tiles![1].paper = .night
        #expect(page.papers(.finePen) == [8: .night])
        #expect(page.papers(.blackboard).isEmpty)
        #expect(page.paper == .light)
    }
    @Test func onlyWhatRunsALittleOverTheEdgeIsCut() {
        var page = BoardPage()
        page.tiles = [K.tile(1, [2, 1, 1, 1])]
        let b = page.tiles![0].box
        func item(_ over: Double) -> PadItem { PadItem(shape: .box(b.insetBy(dx: -over, dy: -over), round: false), text: "", color: .blue, isQuiet: false) }
        #expect(page.cut(item(0.02), tile: 1) == b)
        #expect(page.cut(item(0.1), tile: 1) == nil)
        #expect(page.cut(item(-0.05), tile: 1) == nil)
        #expect(page.cut(item(0.02), tile: 2) == nil && page.cut(item(0.02), tile: nil) == nil)
        #expect(page.cut(K.line([350, 100, 700, 120]), tile: 1) == nil)
    }
}

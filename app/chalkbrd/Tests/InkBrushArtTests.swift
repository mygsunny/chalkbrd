import SwiftUI
import Testing

/// What is special about ink and brush: most of the page stays empty, a stroke swells and ends dry, bodies hide what is behind them, thin ink does not.
@Suite struct InkBrushArtTests {
    private let art = InkBrushArt()
    private func page(_ all: [[String: Any]]) -> BoardPage { BoardPage(steps: [Step(id: 1, name: "a", sketch: all.flatMap { PadItem.all($0, art: art.guide) })]) }
    private func line(_ p: [Int], _ c: String, _ m: String, _ s: Int, _ f: String = "os") -> [String: Any] { ["k": "l", "p": p, "f": f, "c": c, "m": m, "s": s] }
    private func stroke(_ m: [String: Any], _ drawn: Double = 1) throws -> ArtStroke { ArtStroke(item: try #require(PadItem.all(m, art: art.guide).first), frame: nil, drawn: drawn) }

    @Test func everyColourAndMannerInTheGuideIsKnown() {
        let g = art.guide, words = g.craft + g.colorRule
        for name in g.colors.map(\.name) where name != "green" && name != "ochre" { #expect(words.contains(name.replacingOccurrences(of: " ink", with: "")), "\(name) is never told of") }
        for m in g.manners { #expect(g.craft.contains("\"\(m)\""), "\(m) is never told of") }
        #expect(!g.isFull && g.without.count == 3)
    }
    @Test func theBrushIsPressedAndLifted() throws {
        let leaf = try #require(InkBrush.touches(stroke(line([100, 300, 400, 280, 700, 300], "burnt ink", "leaf", 40))).first)
        let most = try #require(leaf.half.max())
        let end = try #require(leaf.half.last)
        #expect(leaf.half[0] < most * 0.4 && end < most * 0.2 && leaf.half[leaf.half.count * 4 / 10] > most * 0.8)
        #expect(InkBrush.touches(try stroke(line([100, 300, 200, 280, 300, 300, 400, 250], "burnt ink", "dot", 20))).count == 4, "each point is a touch")
    }
    @Test func thinInkLetsThroughAndABodyDoesNot() throws {
        let black = line([200, 300, 500, 300, 800, 300], "burnt ink", "wet", 100), over = [300, 180, 700, 180, 700, 420, 300, 420]
        let bare = try Pixels(page([black]), .inkBrush, width: 600).at(0.5, 0.3).light
        #expect(try Pixels(page([black, line(over, "light ink", "wash", 0, "cs")]), .inkBrush, width: 600).at(0.5, 0.3).light < bare + 0.12)
        #expect(try Pixels(page([black, line(over, "ochre", "fur", 0, "cs")]), .inkBrush, width: 600).at(0.5, 0.3).light > bare + 0.3)
    }
    @Test func aLegDoesNotShowThroughTheHem() throws {
        let hem = line([200, 250, 800, 250, 800, 400, 200, 400], "light ink", "wet", 0, "c"), leg = line([500, 200, 500, 550], "burnt ink", "wet", 60, "o"), coat = line([200, 320, 500, 320, 800, 320], "light ink", "wet", 150)
        let bare = try Pixels(page([hem]), .inkBrush, width: 600).at(0.5, 0.33).light, stroke = try Pixels(page([coat]), .inkBrush, width: 600).at(0.5, 0.32).light
        #expect(abs(try Pixels(page([leg, hem]), .inkBrush, width: 600).at(0.5, 0.33).light - bare) < 0.12)
        #expect(abs(try Pixels(page([leg, coat]), .inkBrush, width: 600).at(0.5, 0.32).light - stroke) < 0.15)
    }
    /// A face is one even tone, paler than the colour in the box; a robe may have clouds in it.
    @Test func skinHasNoBlotches() throws {
        func spread(_ c: String) throws -> (Double, Double) {
            let p = try Pixels(page([["k": "b", "p": [300, 200, 460, 380], "f": "oval", "c": c, "m": "wet", "s": 0]]), .inkBrush, width: 1000), all = (0..<900).map { p.at(0.345 + Double($0 % 30) * 0.0023, 0.255 + Double($0 / 30) * 0.0023).light }
            return (all.reduce(0, +) / 900, all.max()! - all.min()!)
        }
        let skin = try spread("peach"), robe = try spread("rust")
        #expect(skin.0 > 0.76 && skin.1 < 0.12 && skin.1 < robe.1, "\(skin) \(robe)")
    }
    @Test func aHandIsRoundWhereALeafIsPointed() throws {
        let p = [300, 300, 320, 304, 332, 310], hand = try #require(InkBrush.touches(stroke(line(p, "peach", "leaf", 18))).first), leaf = try #require(InkBrush.touches(stroke(line(p, "burnt ink", "leaf", 18))).first)
        #expect(hand.half[0] > leaf.half[0] * 2 && hand.half[hand.half.count * 9 / 10] > leaf.half[leaf.half.count * 9 / 10] * 1.5)
    }
    /// The shapes with numbers in the guide fit into the form, or the AI would have to leave a point out.
    @Test func examplesFitTheForm() {
        for m in art.guide.craft.matches(of: /\[([0-9,]+)\]/) { let n = m.1.split(separator: ",").count; #expect(n % 2 == 0 && n <= art.guide.points * 2, "\(m.0)") }
    }
    @Test func aStrokeRunsFromItsBeginning() throws {
        let m = line([100, 300, 500, 300, 900, 300], "burnt ink", "dry", 60), half = try stroke(m, 0.5)
        let wet = InkBrush.wet(half, InkBrush.touches(half), half.bounds.insetBy(dx: -30, dy: -30)).boundingRect
        #expect(wet.maxX > 280 && wet.maxX < 350)
        let hand = try #require(art.hand(half))
        #expect(abs(hand.x - 300) < 12 && abs(hand.y - 180) < 3)
        // Where the brush is dry the paper shines through.
        let p = try Pixels(page([m]), .inkBrush, width: 1000), dark = { (from: Double) in (0..<900).count { p.at(from + Double($0 % 60) / 1000, 0.285 + Double($0 / 60) * 0.002).light < 0.45 } }
        #expect(dark(0.13) > dark(0.8) * 2)
    }
    @Test func theSameStrokeElsewhereIsTheSamePicture() throws {
        let a = try stroke(line([100, 200, 300, 150, 400, 240], "rust", "fur", 60)), b = try stroke(line([500, 300, 700, 250, 800, 340], "rust", "fur", 60)), m = art.margin(a)
        let one = InkBrush.picture(a, InkBrush.touches(a), a.bounds.insetBy(dx: -m, dy: -m)), two = InkBrush.picture(b, InkBrush.touches(b), b.bounds.insetBy(dx: -m, dy: -m))
        #expect(one != nil && one === two, "it is kept, and moving a thing costs nothing")
    }
}

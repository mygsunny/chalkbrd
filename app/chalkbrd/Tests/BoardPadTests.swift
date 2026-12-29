import CoreGraphics
import Foundation
import Testing

/// What lies on what, on a page of the size of the board.
struct BoardPadTests {
    typealias K = BoardKit

    @Test func whatIsDrawnOnABodyKeepsItsDarkLines() {
        let face = K.box(300, 450, 500, 610, .orange, solid: true), eye = K.box(350, 480, 370, 500), beside = K.line([700, 580, 800, 600])
        let new = Pad.lit([eye, beside], over: [face])
        #expect(new.map(\.inkedOn) == [.light, nil])
        // Also when both come in one step, but not when the eye comes first.
        #expect(Pad.lit([face, eye], over: []).map(\.inkedOn) == [nil, .light])
        #expect(Pad.lit([eye, face], over: [])[0].inkedOn == nil)
        // A line that only begins on it runs over the bare paper.
        #expect(Pad.lit([K.line([480, 500, 900, 500])], over: [face])[0].inkedOn == nil)
    }
    @Test func aBodyThatIsGoneLightsNothing() {
        let face = K.box(300, 450, 500, 610, .orange, solid: true), eye = K.box(350, 480, 370, 500)
        var wipe = K.line([0, 0, 0, 0])
        wipe.erases = [0]
        #expect(Pad.lit([eye], over: [face, wipe])[0].inkedOn == nil)
        #expect(Pad.lit([eye], over: [K.box(300, 450, 500, 610, .orange)])[0].inkedOn == nil)
        var kept = eye
        kept.inkedOn = .night
        #expect(Pad.lit([kept], over: [face])[0].inkedOn == .night)
    }
    @Test func bodiesHideWhatIsBehindAndGlassDoesNot() {
        let body = K.box(100, 100, 300, 600, .blue), line = K.line([1, 100, 900, 600]), words = K.text(500, 610, "Sea")
        #expect(Pad.solid([body, line, words], named: "house").map(\.solid) == [true, nil, nil])
        #expect(Pad.solid([body], named: "glass of water")[0].solid == nil)
        #expect(Pad.solid([body], named: "water tower")[0].solid == true)
        #expect(Pad.solid([body.copy(of: 0, by: CGPoint(x: 0.1, y: 0))], named: "house")[0].solid == nil)
        var strong = body
        strong.strong = true
        #expect(Pad.solid([strong], named: "water")[0].solid == true)
    }
    @Test func namesLieOnTopAndWhatWasMovedStaysInItsLayer() {
        let sky = K.box(0, 70, 1000, 625, .blue), name = K.text(500, 300, "Sky"), tower = K.box(400, 300, 500, 620)
        var wipe = K.line([0, 0, 0, 0])
        wipe.erases = [0]
        let items = [sky, name, tower, wipe, sky.copy(of: 0, by: nil)]
        let order = Pad.order(items)
        #expect(order.last == 1)
        #expect(order.firstIndex(of: 4)! < order.firstIndex(of: 2)!)
        #expect(order.sorted() == Array(items.indices))
    }
    @Test func aStrokeAtTheFootOfThePageIsNotLost() {
        let low = PadItem.all(["k": "b", "p": [0, 560, 1000, 625], "f": "rect", "c": "green"])[0]
        #expect(abs(low.bounds.maxY - Pad.height) < 0.0001 && abs(low.bounds.height - 0.065) < 0.0001)
        #expect(abs(PadItem.all(["k": "l", "p": [10, 600, 900, 900], "f": "o", "c": "ink"])[0].bounds.maxY - Pad.height) < 0.0001)
    }
    @Test func namesStayOnThePageAndOffEachOther() {
        let items = (0..<5).map { K.text(985 - Double($0) * 30, 620, "Lighthouse \($0)") }
        let frames = Pad.frames(items, width: Pad.wide).compactMap { $0 }
        #expect(frames.count == 5)
        for f in frames { #expect(f.minX >= 0 && f.maxX <= Pad.wide && f.minY >= 0 && f.maxY <= Pad.wide * Pad.height) }
        #expect(frames[0].intersection(frames[1]).height < 4)
    }
}

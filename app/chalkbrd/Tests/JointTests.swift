import SwiftUI
import Testing
@testable import chalkbrd

@Suite struct JointTests {
    private func line(_ p: [CGPoint], _ limb: Limb?) -> PadItem { var i = PadItem(shape: .line(p, tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false); i.limb = limb; return i }
    private func oval(_ r: CGRect, _ limb: Limb?) -> PadItem { var i = PadItem(shape: .box(r, round: true), text: "", color: .orange, isQuiet: false); i.limb = limb; return i }
    /// A kid with a head, two arms and two legs, a shoe and hair from a later step, and a ball in the right hand.
    private func kid() -> BoardPage {
        let neck = CGPoint(x: 0.4, y: 0.2), left = Limb(kind: .arm, number: 1, pivot: CGPoint(x: 0.39, y: 0.24)), right = Limb(kind: .arm, number: 2, pivot: CGPoint(x: 0.41, y: 0.24)), head = Limb(kind: .head, number: 1, pivot: neck)
        let a = Limb(kind: .leg, number: 1, pivot: CGPoint(x: 0.4, y: 0.38)), b = Limb(kind: .leg, number: 2, pivot: CGPoint(x: 0.4, y: 0.38))
        var p = BoardPage(steps: [
            Step(id: 1, name: "kid", sketch: [line([neck, CGPoint(x: 0.4, y: 0.38)], nil), oval(CGRect(x: 0.35, y: 0.1, width: 0.1, height: 0.1), head), line([left.pivot, CGPoint(x: 0.28, y: 0.24)], left), line([right.pivot, CGPoint(x: 0.52, y: 0.24)], right),
                                              line([a.pivot, CGPoint(x: 0.35, y: 0.5)], a), line([b.pivot, CGPoint(x: 0.45, y: 0.5)], b)]),
            Step(id: 2, name: "hair", sketch: [oval(CGRect(x: 0.35, y: 0.08, width: 0.1, height: 0.04), Limb(kind: .hair, number: 1, pivot: neck)), oval(CGRect(x: 0.44, y: 0.495, width: 0.04, height: 0.02), Limb(kind: .leg, number: 1, pivot: CGPoint(x: 0.45, y: 0.5)))], on: 1),
            Step(id: 3, name: "ball", sketch: [oval(CGRect(x: 0.5, y: 0.22, width: 0.05, height: 0.05), nil)], held: Grasp(by: 1, arms: [2], isBig: false, grip: CGPoint(x: 0.5, y: 0.5)))])
        p.steps[0].drawn = Original(lines: [HandLine(ink: .blue, points: [CGPoint(x: 0.3, y: 0.1), CGPoint(x: 0.4, y: 0.5)])], box: p.room(of: 0), faces: nil)
        return p
    }
    @Test func everyLimbHasItsEnd() throws {
        let p = kid(), all = p.joints(.step(1))
        #expect(all.map(\.id).sorted() == ["arm 1", "arm 2", "head 1", "leg 1", "leg 2"])
        let hand = try #require(all.first { $0.id == "arm 2" }), head = try #require(all.first { $0.id == "head 1" }), foot = try #require(all.first { $0.id == "leg 2" })
        #expect(hypot(hand.tip.x - 0.52, hand.tip.y - 0.24) < 0.001 && hypot(head.tip.x - 0.4, head.tip.y - 0.1) < 0.004)
        // The hair goes with the head, and the shoe with the leg it is on, not with the one that has its number.
        #expect(head.lines == [1, 6] && foot.lines == [5, 7] && all.first { $0.id == "leg 1" }?.lines == [4])
        #expect(p.joints(.step(3)).isEmpty && p.lines(of: hand, .step(1)) == [3, 8])
        var shown = p
        shown.showDrawing(.step(1), true)
        #expect(shown.joints(.step(1)).isEmpty)
    }
    /// The hand goes round its shoulder with what it holds, and everything else stays.
    @Test func anArmIsRaised() throws {
        var p = kid()
        let before = p, hand = try #require(p.joints(.step(1)).first { $0.id == "arm 2" }), chalk = p.original(1)
        p.bend(.step(1), hand, by: -.pi / 2)
        let now = try #require(p.joints(.step(1)).first { $0.id == "arm 2" })
        #expect(hypot(now.tip.x - 0.41, now.tip.y - 0.13) < 0.001 && now.pivot == hand.pivot)
        for i in p.items.indices where ![3, 8].contains(i) { #expect(p.items[i] == before.items[i]) }
        let ball = p.items[8].bounds.middle
        #expect(hypot(ball.x - 0.415, ball.y - 0.125) < 0.02)
        #expect(zip(p.original(1)!, chalk!).allSatisfy { a, b in zip(a.points, b.points).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 1e-9 } }, "the drawing stays as it was drawn")
        p.bend(.step(1), now, by: .pi / 2)
        #expect(zip(p.items, before.items).allSatisfy { a, b in abs(a.bounds.midX - b.bounds.midX) < 0.001 && abs(a.bounds.midY - b.bounds.midY) < 0.001 })
    }
    @Test func aPoseIsTakenBack() throws {
        let d = Desk3()
        d.center.change("draw") { $0.pages[0].steps = kid().steps }
        let before = d.center.page, j = try #require(before.joints(.step(1)).first { $0.kind == .head })
        d.center.bendLayer(Bent(id: .step(1), joint: j, by: 0.4, lines: j.lines))
        #expect(d.center.page != before)
        d.center.undo()
        #expect(d.center.page.items == before.items)
    }
    /// Somebody else is picked or the page is turned in the middle of it: nothing stays in the hand.
    @Test func whatIsLetGoIsForgotten() throws {
        let d = Desk3()
        d.center.change("draw") { $0.pages[0].steps = kid().steps }
        let j = try #require(d.center.page.joints(.step(1)).first)
        for leave in [{ d.center.select(.step(3)) }, { d.center.select(nil) }, { d.center.addPage() }] {
            d.center.turn(to: d.center.board.pages[0].id); d.center.select(.step(1))
            d.center.bent = Bent(id: .step(1), joint: j, by: 0.3, lines: j.lines)
            #expect(d.center.isHandling)
            leave()
            #expect(d.center.bent == nil && !d.center.isHandling)
        }
    }
    /// A second tail has its own dot, and dots on a leg go with it.
    @Test func moreLimbsAndSpots() throws {
        var p = kid()
        p.steps.append(Step(id: 4, name: "more", sketch: [line([CGPoint(x: 0.41, y: 0.25), CGPoint(x: 0.5, y: 0.34)], Limb(kind: .arm, number: 1, pivot: CGPoint(x: 0.41, y: 0.25)))], on: 1))
        #expect(p.joints(.step(1)).filter { $0.kind == .arm }.map(\.lines.count) == [1, 1, 1])
        // Eyes drawn after the head, with a joint of their own, are no second head.
        p.steps.append(Step(id: 5, name: "face", sketch: [oval(CGRect(x: 0.42, y: 0.14, width: 0.01, height: 0.01), Limb(kind: .head, number: 1, pivot: CGPoint(x: 0.39, y: 0.19)))], on: 1))
        #expect(p.joints(.step(1)).filter { $0.kind == .head }.map(\.lines) == [[1, 6, 10]])
        // A sleeve lies along its arm.
        p.steps[3].sketch = [line([CGPoint(x: 0.41, y: 0.245), CGPoint(x: 0.48, y: 0.245)], Limb(kind: .arm, number: 1, pivot: CGPoint(x: 0.41, y: 0.245)))]
        #expect(p.joints(.step(1)).filter { $0.kind == .arm }.map(\.lines.count).sorted() == [1, 2])
    }
    /// However the AI drew it: in one step or two, with a joint of its own or none, small in the middle of a large head.
    @Test func headAndFaceNeverPart() throws {
        let neck = CGPoint(x: 0.5, y: 0.42), head = Limb(kind: .head, number: 1, pivot: neck), other = Limb(kind: .head, number: 2, pivot: CGPoint(x: 0.5, y: 0.3))
        for (limb, on) in [(head, true), (other, true), (other, false), (nil, true), (nil, false)] as [(Limb?, Bool)] {
            var eye = oval(CGRect(x: 0.47, y: 0.25, width: 0.02, height: 0.02), limb), mouth = line([CGPoint(x: 0.48, y: 0.32), CGPoint(x: 0.52, y: 0.32)], limb)
            eye.face = Face(kind: .eyes, pivot: CGPoint(x: 0.48, y: 0.26)); mouth.face = Face(kind: .mouth, pivot: CGPoint(x: 0.5, y: 0.32))
            let body = [line([neck, CGPoint(x: 0.5, y: 0.55)], nil), oval(CGRect(x: 0.35, y: 0.14, width: 0.3, height: 0.28), head)]
            let p = BoardPage(steps: on ? [Step(id: 1, name: "cat", sketch: body), Step(id: 2, sketch: [eye, mouth], on: 1)] : [Step(id: 1, name: "cat", sketch: body + [eye, mouth])])
            #expect(p.joints(.step(1)).map(\.lines) == [[1, 2, 3]], "\(String(describing: limb)) \(on)")
        }
    }
    /// Seated, the raised arm is the one the next film begins with.
    @Test func whoSitsKeepsThePose() throws {
        var p = kid()
        let o = CGPoint(x: 0.4, y: 0.4)
        var rest = Rest(); rest.by = CGPoint(x: 0.05, y: 0.02)
        p.steps[0].sketch = p.steps[0].sketch.map { $0.seated(rest, $0.limb?.kind == .arm ? Bend(turn: 0.3) : nil, about: o, turns: true) }
        let hand = try #require(p.joints(.step(1)).first { $0.kind == .arm && $0.lines == [3] })
        p.bend(.step(1), hand, by: -1)
        let now = p.items[3], s = try #require(now.seated)
        #expect(abs((s.bend?.turn ?? 0) + 0.7) < 1e-9)
        // Sat down once more from the standing drawing, it is what is seen.
        let again = now.upright.seated(s.rest, s.bend, about: s.about, turns: true)
        guard case .line(let a, _, _, _) = again.shape, case .line(let b, _, _, _) = now.shape else { Issue.record("no lines"); return }
        #expect(zip(a, b).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 1e-9 })
        #expect(p.items[2].seated?.bend?.turn == 0.3)
    }
}

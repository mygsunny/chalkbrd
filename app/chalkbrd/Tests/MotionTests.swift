import Foundation
import SpriteKit
import Testing

private typealias K = BoardKit

@Suite struct MotionTests {
    private let arm = Limb(kind: .arm, number: 1, pivot: CGPoint(x: 0.22, y: 0.4)), leg = Limb(kind: .leg, number: 1, pivot: CGPoint(x: 0.2, y: 0.5)), other = Limb(kind: .leg, number: 2, pivot: CGPoint(x: 0.24, y: 0.5))
    private var fox: Choreography.Actor { .init(box: CGRect(x: 0.1, y: 0.3, width: 0.2, height: 0.25), faces: .right, limbs: [arm: CGPoint(x: 0.24, y: 0.46), leg: CGPoint(x: 0.2, y: 0.54), other: CGPoint(x: 0.24, y: 0.54)]) }
    private var bear: Choreography.Actor { .init(box: CGRect(x: 0.6, y: 0.2, width: 0.3, height: 0.35), faces: .left) }
    private func play(_ acts: [Deed]) -> Choreography { Choreography(actors: [1: fox, 2: bear], acts: acts, calm: false) }

    @Test func theFoxWalksToTheBear() {
        let c = play([Deed(verb: .walk, who: [1], at: 1, lasts: 3, with: 2)])
        #expect(c.poses(at: 0.5)[1] == Pose())
        let half = c.poses(at: 2.4)[1]!, end = c.poses(at: 9)[1]!
        #expect(half.by.x > 0.05 && half.by.x < end.by.x && !half.isFlipped)
        #expect(half.limbs[leg]! * half.limbs[other]! < 0, "one leg before, one behind")
        // It stands beside the bear, not in it, on the same ground, and still.
        #expect(abs(fox.box.maxX + end.by.x - bear.box.minX) < 0.04 && end.limbs.isEmpty && end.turn == 0)
        #expect(c.poses(at: 9)[2] == Pose())
    }
    @Test func whoGoesBackTurnsRound() {
        let c = play([Deed(verb: .walk, who: [2], at: 0, lasts: 2, to: CGPoint(x: 0.95, y: 0.55)), Deed(verb: .walk, who: [2], at: 2, lasts: 2, to: CGPoint(x: 0.4, y: 0.55))])
        #expect(c.poses(at: 1)[2]!.isFlipped)
        #expect(!c.poses(at: 3)[2]!.isFlipped && abs(c.poses(at: 5)[2]!.by.x + 0.35) < 0.001)
    }
    @Test func aHugTakesTwo() {
        let c = play([Deed(verb: .walk, who: [1], at: 0, lasts: 2, with: 2), Deed(verb: .hug, who: [1], at: 2, lasts: 3, with: 2)])
        let p = c.poses(at: 3.6), end = c.poses(at: 6)
        #expect(p[1]!.turn > 0.03 && p[2]!.turn < -0.03, "both lean in")
        #expect(abs(p[1]!.limbs[arm]!) > 0.5, "the arm goes round")
        #expect(fox.box.maxX + end[1]!.by.x > bear.box.minX && end[1]!.limbs.isEmpty && end[2]!.turn == 0)
    }
    @Test func theSunGoesAndTheMoonComes() {
        let c = play([Deed(verb: .set, who: [1], at: 0, lasts: 4), Deed(verb: .darken, who: [2], at: 0, lasts: 4), Deed(verb: .rise, who: [2], at: 5, lasts: 2)])
        #expect(c.poses(at: 2)[1]!.by.y > 0.1 && c.poses(at: 2)[1]!.alpha == 1 && c.poses(at: 4)[1]!.alpha == 0)
        #expect(c.poses(at: 4.5)[2]!.dark > 0.5)
        let moon = Choreography(actors: [2: bear], acts: [Deed(verb: .rise, who: [2], at: 1, lasts: 2)])
        #expect(moon.poses(at: 0.5)[2]!.alpha == 0 && moon.poses(at: 1.2)[2]!.by.y > 0.2 && moon.poses(at: 3)[2] == Pose())
    }
    @Test(arguments: Deed.Verb.allCases) func nothingLeapsAtItsEnds(verb: Deed.Verb) {
        // From one moment to the next nobody is suddenly somewhere else.
        let c = play([Deed(verb: verb, who: [1], at: 0.5, lasts: 2, with: 2)])
        var last = c.poses(at: 0.6)[1]!
        for i in 0...180 {
            let p = c.poses(at: 0.6 + Double(i) / 60)[1]!
            #expect(hypot(p.by.x - last.by.x, p.by.y - last.by.y) < 0.045 || p.alpha == 0, "\(verb) \(i)")
            #expect(p.by.x.isFinite && p.turn.isFinite && p.wide > 0 && p.high > 0)
            last = p
        }
    }

    @Test func aBoyAndHisCapeAreOneBody() {
        let cape = Choreography.Actor(box: CGRect(x: 0.02, y: 0.32, width: 0.12, height: 0.12), faces: .left)
        let c = Choreography(actors: [1: fox, 2: bear, 3: cape], acts: [Deed(verb: .run, who: [1, 3], at: 0, lasts: 2, with: 2), Deed(verb: .jump, who: [3, 1], at: 2, lasts: 1)])
        #expect(Choreography.bodies([1, 3, 2], c.actors).map(\.count).sorted() == [1, 2])
        for t in [0.7, 1.4, 2.5, 4] {
            let p = c.poses(at: t), shoulder = CGPoint(x: 0.12, y: 0.35), a = p[1]!.place(shoulder, feet: fox.feet), b = p[3]!.place(shoulder, feet: cape.feet)
            #expect(hypot(a.x - b.x, a.y - b.y) < 0.0001, "the same shoulder at \(t)")
        }
    }

    // MARK: From the answer to the page
    private var scene: Board {
        var p = BoardPage(title: "Meadow")
        p.steps = [K.step(1, "sky", [K.box(0, 0, 1000, 400, .blue)]), K.step(2, "fox", [K.box(100, 300, 300, 550, .orange)]), K.step(3, "bear", [K.box(600, 200, 900, 550, .brown)])]
        p.steps[1].faces = .right
        return K.board(p)
    }
    private func act(_ v: String, _ steps: String, with: Int = 0, at: Double = 0, _ to: String = "") -> String { #"{"k":"act","do":"\#(v)","steps":[\#(steps)],"to":[\#(to)],"with":\#(with),"at":\#(at),"for":2}"# }
    @Test func anActDrawsNothingAndIsKept() throws {
        let fed = K.feed(K.answer(K.mark(page: 1, say: "There it goes", act("walk", "2", with: 3), act("hug", "2", with: 3, at: 2))), to: scene, chunk: 7)
        let id = scene.pages[0].id, acts = try #require(fed.reply.acts.values.first)
        _ = id
        #expect(acts.count == 2 && acts[0].who == [2] && acts[0].with == 3 && acts[1].at == 2)
        var page = fed.board.pages[0]
        let before = page
        page.play(acts)
        #expect(page.items.count == before.items.count && page.items[1].bounds.minX > before.items[1].bounds.minX + 0.2)
        #expect(page.beforeFilm?.items == before.items && page.film?.lasts == 4)
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page)) == page)
    }
    @Test func theSunComesBackInTheMorning() {
        var page = scene.pages[0]
        page.play([Deed(verb: .set, who: [2], at: 0, lasts: 3), Deed(verb: .darken, who: [1, 3], at: 0, lasts: 3)])
        #expect(page.layers[1].isHidden && page.steps[2].shade != nil)
        let place = page.steps[1].sketch[0].bounds
        page.play([Deed(verb: .brighten, who: [1, 2, 3], at: 0, lasts: 5), Deed(verb: .rise, who: [2], at: 2, lasts: 3)])
        let film = Choreography(actors: page.beforeFilm!.actors, acts: page.film!.acts)
        #expect(film.poses(at: 1)[2]!.alpha == 0 && film.poses(at: 2.2)[2]!.alpha == 1, "not before its time")
        #expect(!page.layers[1].isHidden && page.steps[2].shade == nil && abs(page.steps[1].sketch[0].bounds.minY - place.minY) < 0.3)
    }
    @Test func whoGoesOverTheEdgeIsGoneWithEverything() {
        var page = scene.pages[0]
        page.steps[1].sketch.append(K.box(180, 340, 195, 360, .red))
        page.play([Deed(verb: .hop, who: [2], at: 0, lasts: 2, to: CGPoint(x: 1.12, y: 0.55))])
        #expect(page.layers.first { $0.name == "fox" }?.isHidden == true)
        // Also an eye is where the head is, and not left behind at the edge.
        #expect(Pad.frames(page.items, width: 600)[2]!.minX > 600)
    }
    @Test func theNightComesBehindEverything() throws {
        let fed = K.feed(K.answer(K.mark(page: 1, name: "night sky", act("appear", "0", at: 2), K.b(0, 0, 1000, 625, "strong blue"))), to: scene)
        #expect(fed.board.pages[0].layers.map(\.name) == ["sky", "night sky", "fox", "bear"])
        // Also when its place was said in a way that leads nowhere, and the moon goes between the sky and the hills.
        for order in [#"{"k":"order","steps":[0],"photo":false,"to":"front","of":0}"#, #"{"k":"order","steps":[77],"photo":false,"to":"back","of":0}"#] {
            let page = K.feed(K.answer(K.mark(page: 1, name: "night sky", act("appear", "0", at: 2), order, K.b(0, 0, 1000, 625, "strong blue")), K.mark(page: 1, name: "moon", act("rise", "0", at: 3), K.b(700, 80, 800, 180, "yellow"))), to: scene).board.pages[0]
            #expect(page.layers.map(\.name) == ["sky", "night sky", "moon", "fox", "bear"])
        }
        #expect(!Reply.isMoon("Moonlight") && Reply.isMoon("The moon") && !Reply.isMoon("sunflower"))
        #expect(fed.reply.staged.count == 1 && fed.reply.acts.values.first?.first?.verb == .appear)
    }
    @Test func jointsGoWithTheirStrokes() throws {
        let mark = K.mark(page: 1, name: "girl", K.b(400, 200, 500, 400, "pink"), K.b(380, 240, 410, 340, "orange"), K.b(490, 240, 520, 340, "orange")), json = String(mark.dropLast()) + #","live":"bounce","faces":"front","joints":[{"is":"arm","n":[2],"at":[405,250]},{"is":"arm","n":[3],"at":[495,250]}]}"#
        let out = K.feed(K.answer(json), to: scene, chunk: 9).board.pages[0], girl = try #require(out.steps.last)
        #expect(girl.alive == .bounce && girl.sketch[0].limb == nil && girl.sketch[1].limb?.number == 1 && girl.sketch[2].limb?.number == 2)
        var moved = out
        moved.transform(.step(girl.id), by: CGPoint(x: 0.1, y: 0))
        #expect(abs(moved.steps.last!.sketch[1].limb!.pivot.x - 0.505) < 0.0001)
        #expect(abs(girl.sketch[1].mirrored(at: 0.45).limb!.pivot.x - 0.495) < 0.0001)
    }
    @Test func theAIIsToldOnlyWhatIsSwitchedOn() {
        let plain = BoardPrompt.instructions(.finePen), moves = BoardPrompt.instructions(.finePen, moves: true), lives = BoardPrompt.instructions(.finePen, lives: true)
        #expect(!plain.contains("\"k\":\"act\"") && !plain.contains("JOINTS") && moves.contains("\"k\":\"act\"") && !moves.contains("\"k\":\"live\"") && lives.contains("\"k\":\"live\"") && !lives.contains("\"k\":\"act\""))
        for v in Deed.Verb.allCases { #expect(moves.contains(v.rawValue)) }
        for v in Alive.allCases { #expect(lives.contains("\"\(v.rawValue)\"")) }
        for s in [BoardPrompt.schema(.finePen, moves: true, lives: true), BoardPrompt.schema(.oil, storyboard: true, moves: true)] { #expect((try? JSONSerialization.jsonObject(with: Data(s.utf8))) != nil) }
        #expect(!BoardPrompt.schema(.finePen).contains("joints"))
    }
    @Test func aStageIsBuiltOnlyWhenSomethingMoves() async throws {
        var page = scene.pages[0]
        #expect(await StageScene.make(page, film: nil, isLive: true, style: .finePen, width: 300, scale: 1) { _ in nil } == nil)
        page.steps[1].alive = .bounce
        let stage = try #require(await StageScene.make(page, film: nil, isLive: true, style: .finePen, width: 300, scale: 1) { _ in nil })
        #expect(stage.children.count == 3)
        stage.still(at: 0); let low = stage.children[1].position.y
        #expect((0..<30).contains { stage.still(at: 1 + Double($0) / 20); return stage.children[1].position.y > low + 4 })
        // On the grid of small squares nothing is ever between two of them.
        let small = try #require(await StageScene.make(page, film: nil, isLive: true, style: .pixel, width: 600, scale: 1) { _ in nil })
        let home = { small.still(at: 0); return small.children[1].position.y }()
        for i in 0..<40 { small.still(at: Double(i) / 10); let d = (small.children[1].position.y - home) / 3; #expect(abs(d - d.rounded()) < 0.001) }
    }
}

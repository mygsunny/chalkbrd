import Foundation
import SpriteKit
import Testing

private typealias K = BoardKit

@Suite struct TalkingTests {
    /// A bear with two eyes and a mouth, who says something; the answer as the AI writes it.
    private var answer: String {
        let draw = [K.b(300, 200, 600, 560, "brown"), K.b(380, 280, 420, 320, "ink"), K.b(480, 280, 520, 320, "ink"), K.b(420, 380, 480, 400, "red")]
        let joints = #","live":"still","faces":"front","voice":"deep","by":1,"joints":[{"is":"head","n":[2,3,4],"at":[450,420]},{"is":"eyes","n":[2,3],"at":[450,300]},{"is":"mouth","n":[4],"at":[450,390]}]}"#
        return String(K.mark(page: 1, name: "bear", say: "I am hungry.", draw[0], draw[1], draw[2], draw[3]).dropLast()) + joints
    }
    private var page: BoardPage { K.feed(K.answer(answer), to: K.board(BoardPage(title: "Den")), chunk: 11).board.pages[0] }

    @Test func aFaceIsPartOfTheHeadAndOfItself() throws {
        let page = page, bear = try #require(page.steps.first)
        #expect(bear.sketch[0].face == nil && bear.sketch[1].face?.kind == .eyes && bear.sketch[3].face?.kind == .mouth && bear.sketch[3].limb?.kind == .head)
        #expect(bear.tone == .deep && bear.by == bear.id && page.isAlive && page.cents(bear) == Timbre.deep.cents)
        var moved = page
        moved.transform(.step(bear.id), by: CGPoint(x: 0.1, y: 0))
        #expect(abs(moved.steps[0].sketch[1].face!.pivot.x - 0.55) < 0.001)
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page)) == page)
        // The one who tells the story is nobody on the page.
        var told = page
        told.steps[0].by = nil
        #expect(told.cents(told.steps[0]) == 0)
    }
    @Test func eyesCloseForAMomentAndNotAllAtOnce() {
        for seed in [0.0, 0.3, 0.7] {
            let open = (0..<1500).map { Alive.open(Double($0) / 60, seed: seed) }, shut = open.count { $0 < 0.3 }
            #expect(open.allSatisfy { (0...1).contains($0) } && shut > 20 && shut < 160, "\(seed) \(shut)")
            #expect(abs(Alive.open(3.3, seed: seed) - Alive.open(3.3 + Alive.round, seed: seed)) < 1e-6)
        }
        #expect((0..<600).contains { Alive.open(Double($0) / 60, seed: 0.1) < 0.3 && Alive.open(Double($0) / 60, seed: 0.5) > 0.9 })
    }
    @Test func theMouthOpensForTheOneWhoSpeaks() async throws {
        let page = page, id = page.steps[0].id
        for style in [DrawingStyle.finePen, .pixel] {
            let stage = try #require(await StageScene.make(page, film: nil, isLive: true, style: style, width: 600, scale: 1) { _ in nil })
            // The last two are the line and the opening that takes its place.
            let n = stage.pieces.count, line = n - 2, hole = n - 1
            func seen(_ who: Int?, _ level: Double) -> (line: [Double], hole: [Double]) { stage.speaking = { _ in who.map { ($0, level) } }; let all = stage.places(at: 1); return (all[line], all[hole]) }
            let silent = seen(nil, 1), other = seen(id + 5, 1), loud = seen(id, 1), soft = seen(id, 0.5)
            #expect(silent.line[6] == 1 && silent.hole[6] == 0 && other.line[6] == 1 && loud.line[6] == 0 && loud.hole[6] == 1, "\(style)")
            #expect(loud.hole[3] > soft.hole[3] + 0.2 && loud.hole[8] > loud.line[8])
            // It opens where the mouth is, and is smaller than it.
            let p = stage.pieces[hole], middle = loud.hole[5] + loud.hole[3] * Double(p.room.height) / 2
            #expect(abs(middle - Double(stage.pieces[line].box.midY)) < 3 && p.box.width < stage.pieces[line].box.width)
        }
    }
    @Test func loudAndSilentAndOtherVoices() {
        let tone = (0..<24_000).map { Float(sin(Double($0) / 24_000 * 220 * 2 * .pi)) * 0.3 }, sound = tone + [Float](repeating: 0, count: 24_000)
        #expect(Loudness.level(sound, at: 0.5) > 0.8 && Loudness.level(sound, at: 1.5) == 0 && Loudness.level([], at: 0) == 0)
        func waves(_ s: [Float]) -> Int { let m = Array(s[6_000..<18_000]); return zip(m, m.dropFirst()).count { $0 < 0 && $1 >= 0 } }
        let deep = Loudness.pitched(tone, -520), high = Loudness.pitched(tone, 680)
        // As long as before, with fewer and with more waves in it.
        #expect(abs(deep.count - tone.count) < 2_400 && abs(high.count - tone.count) < 2_400)
        #expect(Double(waves(deep)) / Double(waves(tone)) < 0.8 && Double(waves(high)) / Double(waves(tone)) > 1.35, "\(waves(tone)) \(waves(deep)) \(waves(high))")
        #expect(Loudness.pitched(tone, 0) == tone)
    }

    // MARK: Whole stories
    @Test func aStoryIsDrawnPageByPage() async {
        let d = Desk3()
        let plan = #"{"act":"story","to":0,"plan":["New page: a fox on a beach.","New page: a whale in the sea."],"marks":[],"title":"","topic":""}"#
        d.center.ask("Tell me a story")
        await d.asked(1)
        d.ai.write(plan); d.ai.finish()
        await d.asked(2)
        #expect(d.center.tale?.page == 1 && d.center.tale?.of == 2 && d.center.pending.count == 1)
        d.center.stop()
        #expect(d.center.tale == nil && d.center.pending.isEmpty)
        let text = BoardPrompt.input(Board(), current: UUID(), words: "New page: a whale in the sea.", isOpen: false, plan: ["New page: a fox on a beach.", "New page: a whale in the sea."], page: 2)
        #expect(text.contains("PAGE 2 OF 2") && text.contains("fox on a beach"))
        #expect(BoardPrompt.instructions(.clay, plans: true).contains("\"story\"") && !BoardPrompt.instructions(.clay).contains("\"story\""))
        #expect(BoardPrompt.schema(.clay, plans: true).contains("\"plan\"") && !BoardPrompt.schema(.clay).contains("\"plan\""))
    }

    // MARK: Storyboards
    @Test func scenesPlayOneAfterTheOtherInTheirTiles() async throws {
        var p = BoardPage(steps: [], tiles: [Tile(id: 1, [1, 1, 1, 1])!, Tile(id: 2, [2, 1, 1, 1])!])
        let one = Tile.box(1, 1), two = Tile.box(2, 1)
        func fox(_ id: Int, _ r: CGRect) -> Step { var s = K.step(id, "fox", [K.box(r.minX * 1000 + 20, r.minY * 1000 + 100, r.minX * 1000 + 90, r.minY * 1000 + 200, .orange)]); s.tile = id; return s }
        p.steps = [fox(1, one), fox(2, two)]
        p.play([Deed(verb: .leave, who: [1], at: 0, lasts: 2, to: CGPoint(x: 0.9, y: 0.3), tile: 1), Deed(verb: .jump, who: [2], at: 7, lasts: 1, tile: 2)])
        let film = try #require(p.film)
        #expect(film.acts[1].at > 2 && film.acts[1].at < 3 && film.acts[0].at == 0, "\(film.acts)")
        // It leaves its tile, not the page: hidden, though the page goes on.
        #expect(p.layers[0].isHidden)
        let c = Choreography(actors: p.beforeFilm!.actors, acts: film.acts), late = c.poses(at: 1.95)[1]!
        #expect(one.midX + late.by.x < two.maxX, "just outside of its own tile")
        let stage = try #require(await StageScene.make(p, film: film, isLive: true, style: .finePen, width: 600, scale: 1) { _ in nil })
        // Each part in front of the background that was painted before it.
        #expect(stage.children.compactMap { ($0 as? SKCropNode)?.zPosition } == [0, 1] && stage.pieces.allSatisfy { $0.frame != nil })
        // Another scene later: what was seen before is not lost, and it goes on from there.
        var three = fox(3, Tile.box(3, 1))
        three.tile = 3
        p.tiles!.append(Tile(id: 3, [3, 1, 1, 1])!)
        p.steps.append(three)
        p.play([Deed(verb: .jump, who: [3], at: 0, lasts: 1, tile: 3)])
        #expect(p.film!.acts.count == 3 && p.film!.fresh! > film.lasts && p.film!.start.count == 3 && p.film!.start[0].sketch == film.start[0].sketch)
    }
    /// A child in front of its mother does not come in again with her, as her scarf does.
    @Test func aChildIsNoScarf() {
        func box(_ r: CGRect, _ face: Bool = false) -> PadItem { var i = PadItem(shape: .box(r, round: true), text: "", color: nil, isQuiet: false); if face { i.face = Face(kind: .eyes, pivot: CGPoint(x: r.midX, y: r.midY)) }; return i }
        let page = BoardPage(steps: [Step(id: 1, name: "child", sketch: [box(CGRect(x: 0.42, y: 0.4, width: 0.06, height: 0.1), true)]), Step(id: 2, name: "mother", sketch: [box(CGRect(x: 0.4, y: 0.2, width: 0.2, height: 0.3), true)]), Step(id: 3, name: "scarf", sketch: [box(CGRect(x: 0.45, y: 0.3, width: 0.08, height: 0.03))])])
        #expect(page.act(["do": "enter", "steps": [2], "to": [], "with": 0, "at": 0, "for": 1], own: nil)?.who.sorted() == [2, 3])
    }
}

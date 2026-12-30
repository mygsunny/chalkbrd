import Foundation
import SpriteKit
import Testing

private typealias K = BoardKit

/// The calm way: nothing is ever out of place, whatever is asked for and whoever does it.
@Suite struct CalmTests {
    private static func part(_ i: PadItem, _ kind: Limb.Kind, _ n: Int, _ x: Double, _ y: Double) -> PadItem { var i = i; i.limb = Limb(kind: kind, number: n, pivot: CGPoint(x: x / 1000, y: y / 1000)); return i }
    enum Build: String, CaseIterable { case thin, front, dog, plain, tall, pixel, loose }
    /// 1 who does it, 2 chair, 3 table, 4 soup, 5 spoon, 6 scarf, 7 friend, 8 sofa, 9 cup.
    static func room(_ b: Build) -> BoardPage {
        var p = DoingTests.room(b == .front ? .front : .right, legs: b == .tall ? 150 : 60)
        p.steps.removeAll { [7, 8].contains($0.id) }
        if b == .dog { p.steps[0].sketch = DoingTests.dog(200); p.steps[5].sketch = [K.box(180, 445, 220, 460, .red)] }
        // Everything is one drawing: no part of it is known.
        if b == .plain { for i in p.steps[0].sketch.indices { p.steps[0].sketch[i].limb = nil } }
        // Its joints were given wrongly, far away from where the parts are.
        if b == .loose { for i in p.steps[0].sketch.indices { p.steps[0].sketch[i].limb?.pivot.y -= 0.3 } }
        var friend = K.step(7, "friend", DoingTests.man(840)); friend.faces = .left
        var sofa = K.step(8, "sofa", [K.box(40, 400, 300, 480), K.box(30, 470, 310, 550)]); sofa.faces = .front
        p.steps.insert(sofa, at: 0); p.steps.append(friend)
        return p
    }
    private static func d(_ v: Deed.Verb, _ at: Double, _ lasts: Double, who: [Int] = [1, 6], to: CGPoint? = nil, with: Int? = nil) -> Deed { Deed(verb: v, who: who, at: at, lasts: lasts, to: to, with: with) }
    private func d(_ v: Deed.Verb, _ at: Double, _ lasts: Double, who: [Int] = [1, 6], to: CGPoint? = nil, with: Int? = nil) -> Deed { Self.d(v, at, lasts, who: who, to: to, with: with) }
    private func film(_ p: BoardPage, _ acts: [Deed], turns: Bool = true) -> Choreography { Choreography(actors: p.cast(acts).people, acts: acts, turns: turns) }
    /// All verbs, one after the other, in three films.
    static let films: [[Deed]] = [
        [d(.enter, 0, 3), d(.take, 3, 2, with: 2), d(.walk, 5, 3, to: CGPoint(x: 0.4, y: 0.55)), d(.put, 8, 1.5, to: CGPoint(x: 0.5, y: 0.55), with: 2), d(.sit, 9.5, 1.5, with: 2), d(.take, 11, 1.5, with: 5), d(.eat, 12.5, 4.8, with: 4), d(.put, 17.3, 1.5, with: 5), d(.eat, 18.8, 3.2, with: 9), d(.look, 22, 1, to: CGPoint(x: 0.9, y: 0.05)), d(.reach, 23, 1.5, with: 9), d(.nod, 24.5, 1.5), d(.stand, 26, 1.5), d(.walk, 27.5, 3, with: 7), d(.hug, 30.5, 3, with: 7), d(.leave, 34, 4)],
        [d(.jump, 0, 2.5, with: 3), d(.wave, 2.5, 2), d(.dance, 4.5, 2), d(.jump, 6.5, 2.5, to: CGPoint(x: 0.4, y: 0.56)), d(.jump, 9, 1.4), d(.run, 10.4, 2, to: CGPoint(x: 0.2, y: 0.55)), d(.sit, 12.4, 2, with: 8), d(.shake, 14.4, 1), d(.hop, 15.4, 3, to: CGPoint(x: 0.5, y: 0.55)), d(.turn, 18.4, 1), d(.spin, 19.4, 2), d(.kiss, 21.4, 2, with: 7), d(.sit, 23.4, 1.5), d(.look, 25, 1, with: 8), d(.stand, 26.5, 1)],
        [d(.appear, 0, 1), d(.fly, 1, 3, to: CGPoint(x: 0.6, y: 0.4)), d(.swim, 4, 3, to: CGPoint(x: 0.3, y: 0.55)), d(.slide, 7, 3, to: CGPoint(x: 0.5, y: 0.55)), d(.fall, 10, 2, to: CGPoint(x: 0.5, y: 0.6)), d(.grow, 12, 1), d(.shrink, 13, 1), d(.darken, 14, 1), d(.brighten, 15, 1), d(.set, 16, 3), d(.rise, 20, 3), d(.vanish, 23, 1)],
    ]
    @Test func everyVerbIsTried() { #expect(Set(Self.films.flatMap { $0.map(\.verb) }) == Set(Deed.Verb.allCases)) }

    /// Thirty times a second: nothing is stretched, nothing turns more than it may, nothing leaves its place, and nobody leaps.
    @Test(arguments: Build.allCases, [0, 1, 2]) func nothingIsEverOutOfPlace(build: Build, n: Int) {
        let page = Self.room(build), acts = Self.films[n], c = film(page, acts, turns: build != .pixel), ends = Int((acts.map(\.ends).max()! + 0.5) * 30)
        var last: [Int: Pose] = [:], worst = 0.0, faults: [String] = []
        for i in 0...ends {
            let t = Double(i) / 30, all = c.poses(at: t)
            for id in [1, 7] { let a = c.actors[id]!, p = all[id]!
                if !(p.by.x.isFinite && p.by.y.isFinite && p.wide > 0.5 && p.wide == p.high) { faults.append("\(id) is squeezed at \(t)") }
                if p.rest.high != 1 || p.rest.turn != 0 { faults.append("\(id) is bent at \(t)") }
                if abs(p.tilt) > 0.09 { faults.append("\(id) leans \(p.tilt) at \(t)") }
                for l in a.limbs.keys {
                    let b = p.bend(l), pivot = b.on(l.pivot, l.pivot)
                    if b.wide != 1 || b.high != 1 { faults.append("\(l.kind) is stretched at \(t)") }
                    if abs(b.turn) > Calm.most(l.kind) + 1e-9 { faults.append("\(l.kind) turns \(b.turn) at \(t)") }
                    if b.turn != 0, !a.sound.contains(l) || build == .pixel { faults.append("\(l.kind) turns and is not fixed, at \(t)") }
                    // Only up behind the body, and still on it.
                    if b.by != .zero, l.kind != .leg || pivot.x != l.pivot.x || pivot.y < a.middle.minY || pivot.y > l.pivot.y { faults.append("\(l.kind) is off the body at \(t)") }
                }
                if let q = last[id], q.isFlipped == p.isFlipped, p.alpha > 0, q.alpha > 0 { for k in [CGPoint(x: a.box.midX, y: a.box.minY), a.feet] { let x = p.place(k, feet: a.feet), y = q.place(k, feet: a.feet), far = hypot(x.x - y.x, x.y - y.y); worst = max(worst, far); if far > 0.03 { faults.append("\(id) leaps \(far) at \(t)") } } }
                // Whoever turns round stays where they are.
                if let q = last[id], q.isFlipped != p.isFlipped { let k = CGPoint(x: a.middle.midX, y: a.feet.y), far = abs(p.place(k, feet: a.feet).x - q.place(k, feet: a.feet).x); if far > 0.03 { faults.append("\(id) turns round \(far) away at \(t)") } }
            }
            last = all
        }
        #expect(faults.isEmpty, "\(build) \(n): \(faults.count), \(faults.prefix(4))")
        #expect(worst > 0.001)
    }
    @Test func aThingStaysBesideItsHolder() {
        for b in Build.allCases {
            let c = film(Self.room(b), [d(.take, 0, 1.5, with: 2), d(.walk, 1.5, 3, to: CGPoint(x: 0.6, y: 0.55)), d(.walk, 4.5, 3, to: CGPoint(x: 0.3, y: 0.55))]), a = c.actors[1]!, t = c.actors[2]!
            var ways: Set<Int> = []
            for i in 45...240 {
                let p = c.poses(at: Double(i) / 30), body = p[1]!.place(CGPoint(x: a.middle.midX, y: a.feet.y), feet: a.feet), x = p[2]!.place(CGPoint(x: t.box.midX, y: t.box.maxY), feet: t.feet)
                ways.insert(Int(((x.x - body.x) * 1000 * (p[1]!.isFlipped ? -1 : 1)).rounded()))
                #expect(abs(x.x - body.x) < a.box.width / 2 + t.box.width && abs(x.x - body.x) > a.middle.width * 0.4 && body.y - x.y > 0.01 && body.y - x.y < 0.03, "\(b) \(i)")
            }
            #expect(ways.max()! - ways.min()! < 2, "always just as far")
        }
        // A spoon is at the hand all the time, and the arm hardly moves.
        let c = film(Self.room(.thin), [d(.take, 0, 1, with: 5), d(.eat, 1, 3.2, with: 4)]), a = c.actors[1]!, t = c.actors[5]!
        for i in 30...150 { let s = c.state(at: Double(i) / 30), h = s.held[5]!, arm = a.arms.first { h.arms.contains($0.number) }!, hand = s.poses[1]!.place(s.poses[1]!.bend(arm).on(a.tip(arm), arm.pivot), feet: a.feet), grip = s.poses[5]!.place(CGPoint(x: t.box.minX + h.grip.x * t.box.width, y: t.box.minY + h.grip.y * t.box.height), feet: t.feet); #expect(hypot(hand.x - grip.x, hand.y - grip.y) < 0.0001, "\(i)"); #expect(abs(s.poses[1]!.bend(arm).turn) <= 0.16) }
    }
    @Test func aChairThatIsBroughtIsRightBehindItsHolder() {
        // The chair was drawn behind the table, and they stand before it.
        var page = Self.room(.thin)
        page.steps.append(page.steps.remove(at: page.steps.firstIndex { $0.id == 1 }!))
        page.play([d(.take, 0, 1.5, who: [1], with: 2), d(.put, 1.5, 1.5, who: [1], to: CGPoint(x: 0.6, y: 0.55), with: 2), d(.sit, 3, 1.5, who: [1], with: 2)])
        let ids = page.layers.compactMap(\.id.step)
        #expect(ids.firstIndex(of: 2)! < ids.firstIndex(of: 1)! && ids.firstIndex(of: 3)! < ids.firstIndex(of: 2)!)
    }
    @Test func jumpingOntoATableEndsStandingOnIt() throws {
        for b in Build.allCases {
            var page = Self.room(b)
            let top = page.actors[3]!.seat!.y
            page.play([d(.jump, 0, 2.5, with: 3)], turns: b != .pixel)
            let box = page.layers.first { $0.name == "man" }!.box, table = page.layers.first { $0.name == "table" }!.box, ids = page.layers.map(\.id)
            #expect(box.maxY >= top - 0.001 && box.maxY < top + 0.031 && box.midX > table.minX && box.midX < table.maxX, "\(b) \(box) \(top)")
            #expect(ids.firstIndex(of: .step(1))! > ids.firstIndex(of: .step(3))!, "before the table")
            #expect(page.steps.first { $0.id == 1 }?.isSeated == false)
        }
        // Up in an arc, over the edge and softly down; a place on the sofa does as well, also for a walk.
        let c = film(Self.room(.thin), [d(.jump, 0, 2.5, with: 3)]), y = stride(from: 0.0, through: 2.5, by: 0.05).map { c.poses(at: $0)[1]!.by.y }
        #expect(y.min()! < y.last! - 0.005 && abs(y[y.count - 2] - y.last!) < 0.002)
        #expect(c.lifts(at: 0.2).isEmpty && !c.lifts(at: 2).isEmpty)
        for v in [Deed.Verb.jump, .walk, .hop] { let f = film(Self.room(.thin), [d(v, 0, 2, to: CGPoint(x: 0.15, y: 0.475))]), s = f.actors[8]!.seat!; #expect(abs(f.actors[1]!.feet.y + f.poses(at: 3)[1]!.by.y - s.y) < 0.031, "\(v)") }
        let act = try #require(Self.room(.thin).act(["do": "jump", "steps": [2], "with": 4, "to": [Int](), "for": 2], own: nil))
        #expect(act.verb == .jump && act.with == 3)
    }
    @Test func whoSitsHasTheLegsAsTheyWereDrawn() {
        for b in [Build.thin, .front, .plain, .dog] {
            let before = Self.room(b)
            var page = before
            page.play([d(.sit, 0, 1.5, with: 2)])
            let old = before.steps.first { $0.id == 1 }!.sketch, new = page.steps.first { $0.id == 1 }!.sketch, dx = new[0].bounds.minX - old[0].bounds.minX, dy = new[0].bounds.minY - old[0].bounds.minY
            for (x, y) in zip(old, new) where !new.contains(where: { $0.seated?.bend != nil }) { #expect(K.near(x.bounds.offsetBy(dx: dx, dy: dy), y.bounds, 0.001) || page.steps.first { $0.id == 1 }!.faces != before.steps.first { $0.id == 1 }!.faces, "\(b)") }
            for (x, y) in zip(old, new) { #expect(abs(x.bounds.width - y.bounds.width) < 0.001 && abs(x.bounds.height - y.bounds.height) < 0.001, "\(b): nothing is longer or shorter") }
            #expect(page.steps.first { $0.id == 1 }!.isSeated)
            // And back on the ground.
            page.play([d(.stand, 0, 1)])
            for (x, y) in zip(old, page.steps.first { $0.id == 1 }!.sketch) { #expect(abs(x.bounds.maxY - y.bounds.maxY) < 0.002 && y.seated == nil, "\(b)") }
        }
        // The body rests on the seat.
        let c = film(Self.room(.front), [d(.sit, 0, 1.5, with: 2)]), a = c.actors[1]!, low = c.poses(at: 2)[1]!.place(CGPoint(x: a.middle.midX, y: a.middle.maxY), feet: a.feet)
        #expect(abs(low.y - 0.465) < 0.012 && low.x > 0.49 && low.x < 0.6)
        // Legs that are much too long do not go through the floor.
        let l = film(Self.room(.tall), [d(.sit, 0, 1.5, with: 2)])
        #expect(l.poses(at: 2)[1]!.place(l.actors[1]!.feet, feet: l.actors[1]!.feet).y < 0.55 + Calm.nearer + 0.001)
    }
    /// What the stage shows last is what stands on the page.
    @Test(arguments: Build.allCases, [0, 1]) func theEndIsWhatThePageKeeps(build: Build, n: Int) throws {
        // Those who leave are gone, so the last of the first film is left out.
        let acts = Self.films[n].filter { $0.verb != .leave }
        var page = Self.room(build)
        page.play(acts, turns: build != .pixel)
        let f = try #require(page.film), before = try #require(page.beforeFilm), cast = before.cast(f.acts), c = Choreography(actors: cast.people, acts: f.acts, turns: build != .pixel, calm: f.calm), all = c.poses(at: .infinity)
        #expect(f.isCalm == true)
        for id in [1, 2, 5, 7] {
            let p = all[id]!, a = c.actors[id]!, was = cast.page.steps.first { $0.id == id }!, now = page.steps.first { $0.id == id }!
            for (x, y) in zip(was.sketch, now.sketch) {
                let m = CGPoint(x: x.bounds.midX, y: x.bounds.midY), q = p.place(x.limb.map { p.bend($0).on(m, $0.pivot) } ?? m, feet: a.feet)
                #expect(hypot(q.x - y.bounds.midX, q.y - y.bounds.midY) < 0.002, "\(build) \(n) \(id)")
            }
        }
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page)) == page)
    }
    @Test func aWayThatIsTooFarTakesLonger() {
        var page = Self.room(.thin)
        page.play([d(.walk, 0, 0.5, to: CGPoint(x: 0.9, y: 0.55)), d(.nod, 0.5, 1), d(.walk, 0, 0.5, who: [7], to: CGPoint(x: 0.3, y: 0.55))])
        let a = page.film!.acts
        #expect(a[0].lasts > 2.2 && abs(a[1].at - a[0].ends) < 0.1 && a[2].at == 0 && a[1].lasts == 1)
        page = Self.room(.thin)
        page.play([d(.walk, 0, 3, to: CGPoint(x: 0.5, y: 0.55)), d(.nod, 3, 1)])
        #expect(page.film!.acts.map(\.at) == [0, 3] && page.film!.lasts == 4)
    }
    @Test func whatWasLivelyGoesOnCalmly() throws {
        // Left sitting with bent legs, and gone on with calmly from there.
        var page = Self.room(.thin)
        page.play([d(.sit, 0, 1, with: 2), d(.take, 1, 1, with: 5)], calm: false)
        #expect(page.film?.calm == false)
        let c = film(page, [d(.nod, 0, 1)]), p = c.poses(at: 0)[1]!, a = c.actors[1]!
        #expect(p.rest.isSeated && a.limbs.keys.allSatisfy { p.bend($0) == Bend() } && abs(p.place(CGPoint(x: 0, y: a.middle.maxY), feet: a.feet).y - 0.465) < 0.012)
        // A film from before there were two ways is shown calm, and the page is left that way once it is played again.
        page.film!.isCalm = nil
        let text = String(decoding: try JSONEncoder().encode(page), as: UTF8.self)
        #expect(!text.contains("isCalm"))
        page = try JSONDecoder().decode(BoardPage.self, from: Data(text.utf8))
        #expect(page.film!.calm)
        var other = page
        page.renew(turns: true)
        #expect(page.film?.isCalm == true && page.steps != other.steps && page.steps.first { $0.id == 1 }!.isSeated)
        // Not when something was changed by hand since.
        other.transform(.step(1), by: CGPoint(x: 0.05, y: 0), scale: 1)
        let kept = other
        other.renew(turns: true)
        #expect(other == kept)
    }
    @Test func theStageShowsItTheSameWay() async throws {
        for calm in [true, false] {
            var page = Self.room(.thin)
            page.play([d(.walk, 0, 3, to: CGPoint(x: 0.5, y: 0.55))], calm: calm)
            let stage = try #require(await StageScene.make(page, film: page.film, isLive: false, style: .finePen, width: 600, scale: 1) { _ in nil })
            let arms = zip(stage.owners, stage.places(at: 1.4)).filter { $0.0.who == 1 && $0.0.limb == .arm }.map { abs($0.1[1]) }
            #expect(arms.count == 2 && arms.allSatisfy { calm ? $0 < 0.001 : $0 > 0.03 })
        }
        // In small squares, and in the scenes of a storyboard, nothing is turned either.
        var page = Self.room(.pixel)
        page.play([d(.sit, 0, 1.5, with: 2), d(.wave, 1.5, 1)], turns: false)
        let stage = try #require(await StageScene.make(page, film: page.film, isLive: true, style: .pixel, width: 600, scale: 1) { _ in nil })
        for i in 0..<30 { for (o, p) in zip(stage.owners, stage.places(at: Double(i) / 10)) where o.who == 1 { #expect(abs(p[1]) < 0.0001 && abs(p[2]) < 0.0001) } }
    }
    @Test func aStoryboardPlaysCalmlyToo() {
        var page = BoardPage(title: "")
        page.tiles = [K.tile(1, [1, 1, 1, 1]), K.tile(2, [2, 1, 1, 1])]
        let box = Tile.box(1, 1), small = DoingTests.man(200).map { $0.scaled(0.4, around: CGPoint(x: 0.2, y: 0.55), by: CGPoint(x: box.midX - 0.2, y: box.maxY - 0.02 - 0.55)) }
        page.steps = [K.step(1, "man", small, tile: 1), K.step(2, "dog", [K.box(600, 250, 640, 330)], tile: 2)]
        page.play([Deed(verb: .jump, who: [1], at: 0, lasts: 1.4, tile: 1), Deed(verb: .walk, who: [2], at: 0, lasts: 2, to: CGPoint(x: 0.7, y: 0.33), tile: 2)])
        #expect(page.film?.isCalm == true && page.film!.acts[1].at > 1.4 && page.steps[0].sketch[0].bounds.maxX <= box.maxX)
        page.play([Deed(verb: .jump, who: [1], at: 0, lasts: 1, tile: 1)], calm: false)
        #expect(page.film?.acts.count == 1 && page.film?.calm == false, "two ways are never in one film")
    }
    @Test func friendsInABoatStayInIt() {
        var page = Self.room(.thin)
        page.steps.append(K.step(20, "boat", [K.box(100, 480, 420, 600, .brown)])); page.steps.append(K.step(21, "girl", DoingTests.man(330)))
        let c = film(page, [d(.slide, 0, 3, who: [20, 1, 21], to: CGPoint(x: 0.7, y: 0.6))]), p = c.poses(at: 4)
        #expect(p[20]!.by == p[1]!.by && p[1]!.by == p[21]!.by && p[1]!.by.x > 0.3)
    }
    @Test func aHugIsCloseAndTheArmsStay() {
        let c = film(Self.room(.thin), [d(.walk, 0, 3, to: CGPoint(x: 0.6, y: 0.55)), d(.hug, 3, 3, with: 7), d(.walk, 6, 1, to: CGPoint(x: 0.78, y: 0.55)), d(.hug, 7, 2, with: 7)]), a = c.actors[1]!, b = c.actors[7]!, p = c.poses(at: 4.6)
        let gap = b.box.minX - a.box.maxX - p[1]!.by.x
        #expect(gap < 0 && gap > -0.03 && p[1]!.turn > 0.02 && p[7]!.turn < -0.02 && p[1]!.limbs.isEmpty && p[7]!.limbs.isEmpty)
        #expect(abs(c.poses(at: 7)[1]!.by.x - c.poses(at: 9)[1]!.by.x) < 0.001, "nobody backs away for a hug")
    }
    @Test func theBoardPlaysAnOldFilmAgain() async throws {
        let d = Desk3()
        await d.draws("A fox", Desk3.step("fox"))
        d.center.ask("It walks")
        await d.asked(2)
        await d.answer(#"{"page":1,"title":"","name":"","say":"","draw":[{"k":"act","do":"walk","steps":[1],"to":[900,560],"with":0,"at":0,"for":3}]}"#)
        #expect(d.center.page.film?.isCalm == true)
        d.center.movesLively = { true }
        d.center.playAgain()
        #expect(d.center.page.film?.isCalm == true && d.center.isAgain, "as it was played")
        d.center.filmEnds()
    }
    @Test func theAIIsToldToBeCalm() {
        let text = BoardPrompt.instructions(.finePen, moves: true)
        #expect(text.contains("CALM AND RIGHT") && text.contains("one or two for each character") && !PictureArt.craft.contains("2 to 5 movements") && !Preferences().movesLively)
    }

    // MARK: What a critical eye found

    @Test func oneLandsBesideTheCakeAndTheFriend() {
        var page = Self.room(.thin)
        page.steps.append(K.step(30, "cake", [K.box(745, 400, 800, 431, .red)]))
        let c = film(page, [d(.jump, 0, 2.5, with: 3)]), a = c.actors[1]!, x = c.poses(at: 3)[1]!.place(CGPoint(x: a.middle.midX, y: a.feet.y), feet: a.feet).x
        #expect(x + a.middle.width / 2 < 0.745, "\(x)")
        // On the sofa, beside the one who sits there.
        let s = film(Self.room(.thin), [d(.sit, 0, 1, who: [7], to: CGPoint(x: 0.12, y: 0.44), with: 8), d(.jump, 1, 2.5, with: 8)]), p = s.poses(at: 4), one = s.moved(a, p[1]!), two = s.moved(s.actors[7]!, p[7]!)
        #expect(min(one.maxX, two.maxX) - max(one.minX, two.minX) < 0.03, "\(one) \(two)")
    }
    @Test func oneSitsBesideWhoCameFirst() {
        let c = film(Self.room(.front), [d(.sit, 0, 1, who: [7], to: CGPoint(x: 0.1, y: 0.44), with: 8), d(.sit, 1, 2, with: 8)]), p = c.poses(at: 4), a = c.actors[1]!, b = c.actors[7]!
        #expect(p[1]!.place(CGPoint(x: a.middle.midX, y: 0.5), feet: a.feet).x - p[7]!.place(CGPoint(x: b.middle.midX, y: 0.5), feet: b.feet).x > 0.1)
    }
    @Test func whoLeavesTheSofaComesDownFirst() {
        for v in [Deed.Verb.leave, .walk] {
            let c = film(Self.room(.thin), [d(.jump, 0, 2.5, with: 8), v == .leave ? d(.leave, 2.5, 4) : d(.walk, 2.5, 3, with: 7)]), a = c.actors[1]!
            #expect(c.poses(at: 2.5)[1]!.by.y < -0.04)
            #expect(a.feet.y + c.poses(at: v == .leave ? 4.6 : 6)[1]!.by.y > 0.545, "\(v): on the floor again")
        }
    }
    @Test func theBodyStandsWhereItWasSent() {
        // The tail reaches far to one side, and lies on the other one once the mouse has turned round.
        var page = Self.room(.thin)
        page.steps[page.steps.firstIndex { $0.id == 1 }!].sketch.append(Self.part(K.box(60, 500, 185, 510), .tail, 1, 185, 505))
        for x in [0.5, 0.1] { let c = film(page, [d(.walk, 0, 3, to: CGPoint(x: x, y: 0.55))]), a = c.actors[1]!; #expect(abs(c.poses(at: 4)[1]!.place(CGPoint(x: a.middle.midX, y: a.feet.y), feet: a.feet).x - x) < 0.001) }
    }
    @Test func whoWalksNearerToUsGoesBefore() {
        // The friend was drawn last, and stands farther away.
        var page = Self.room(.thin)
        page.steps.removeAll { $0.id == 3 }
        let empty = page
        page.play([d(.walk, 0, 3, to: CGPoint(x: 0.84, y: 0.59))])
        func at(_ id: Int) -> Int { page.layers.firstIndex { $0.id == .step(id) }! }
        #expect(at(1) > at(7) && at(6) > at(7))
        page = empty
        page.steps.append(page.steps.remove(at: page.steps.firstIndex { $0.id == 1 }!))
        page.play([d(.walk, 0, 3, who: [1], to: CGPoint(x: 0.84, y: 0.52))])
        #expect(at(1) < at(7))
    }
    @Test func aChairThatIsCarriedCoversNobody() {
        // Two stand close together, and the one in front takes a chair to the side of the other.
        var page = Self.room(.thin)
        page.steps.removeAll { $0.id == 7 }
        let table = page.steps.firstIndex { $0.id == 3 }!
        page.steps.append(page.steps.remove(at: table))
        page.steps.insert(K.step(7, "friend", DoingTests.man(260)), at: page.steps.firstIndex { $0.id == 1 }!)
        page.play([d(.take, 0, 1.5, who: [1], with: 2)])
        let ids = page.layers.compactMap(\.id.step)
        #expect(ids.firstIndex(of: 2)! < ids.firstIndex(of: 7)! && ids.firstIndex(of: 7)! < ids.firstIndex(of: 1)!)
    }
    @Test func theHandThatIsSeenTakesTheSpoon() {
        var page = Self.room(.thin)
        let n = page.steps.firstIndex { $0.id == 1 }!, near = film(page, [d(.take, 0, 1, with: 5)]).state(at: 2).held[5]!.arms
        // That arm is now behind the body, and only the other one is seen.
        let behind = page.steps[n].sketch.filter { $0.limb?.kind == .arm && near.contains($0.limb!.number) }
        page.steps[n].sketch.removeAll { $0.limb?.kind == .arm && near.contains($0.limb!.number) }
        page.steps[n].sketch.insert(contentsOf: behind.map { var i = $0; i.shape = .box(CGRect(x: 0.19, y: 0.38, width: 0.01, height: 0.05), round: false); i.limb!.pivot = CGPoint(x: 0.195, y: 0.38); return i }, at: 0)
        let c = film(page, [d(.take, 0, 1, with: 5)])
        #expect(c.actors[1]!.hidden.count == 1 && c.state(at: 2).held[5]!.arms != near && c.state(at: 2).held[5]!.arms.count == 1)
    }
    @Test func aWaveGoesAwayFromTheBody() {
        for b in [Build.thin, .front] {
            let c = film(Self.room(b), [d(.wave, 0, 2)]), a = c.actors[1]!, p = c.poses(at: 1)[1]!
            guard let arm = p.limbs.keys.first(where: { $0.kind == .arm }) else { Issue.record("\(b): no wave"); continue }
            let hand = p.bend(arm).on(a.tip(arm), arm.pivot), was = a.tip(arm)
            #expect(hand.y < was.y - 0.01 && abs(hand.x - a.middle.midX) > abs(was.x - a.middle.midX), "\(b)")
        }
    }
    @Test func nobodyLeavesThroughAFriend() {
        // It looks at the friend on the right, and the left side is free.
        let c = film(Self.room(.thin), [d(.leave, 0, 3)])
        #expect(c.poses(at: 2)[1]!.by.x < -0.05)
    }
    @Test func glassesStayWhenTheEyesBlink() async throws {
        for glasses in [false, true] {
            var page = Self.room(.thin)
            let n = page.steps.firstIndex { $0.id == 1 }!, k = page.steps[n].sketch.firstIndex { $0.face?.kind == .eyes }!
            page.steps[n].sketch[k].solid = true
            if glasses { var side = K.line([205, 345, 235, 343]); (side.face, side.limb) = (page.steps[n].sketch[k].face, page.steps[n].sketch[k].limb); page.steps[n].sketch.insert(side, at: k + 1) }
            page.play([d(.nod, 0, 1)])
            let stage = try #require(await StageScene.make(page, film: page.film, isLive: true, style: .finePen, width: 600, scale: 1) { _ in nil })
            let open = (0..<150).flatMap { stage.eyes(of: 1, at: Double($0) / 15) }
            #expect(!open.isEmpty && open.contains { $0 < 0.6 } == !glasses, "\(glasses) \(open.min() ?? 9)")
        }
    }
}

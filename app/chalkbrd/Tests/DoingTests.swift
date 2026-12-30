import Foundation
import SpriteKit
import Testing

private typealias K = BoardKit

/// Sitting, holding, eating in the lively way: all of it with real drawings of different builds.
@Suite struct DoingTests {
    private static func part(_ i: PadItem, _ kind: Limb.Kind, _ n: Int, _ x: Double, _ y: Double) -> PadItem { var i = i; i.limb = Limb(kind: kind, number: n, pivot: CGPoint(x: x / 1000, y: y / 1000)); return i }
    private static func face(_ i: PadItem, _ kind: Face.Kind) -> PadItem { var i = i; i.face = Face(kind: kind, pivot: CGPoint(x: i.bounds.midX, y: i.bounds.midY)); return i }
    /// A round belly on thin legs, 240 high, its feet at 550.
    static func man(_ x: Double, legs: Double = 90) -> [PadItem] {
        let hip = 550 - legs
        return [K.box(x - 50, hip - 100, x + 50, hip + 5, .blue), part(K.line([x - 12, hip - 10, x - 12, 550]), .leg, 1, x - 12, hip - 10), part(K.line([x + 12, hip - 10, x + 12, 550]), .leg, 2, x + 12, hip - 10),
                part(K.line([x - 34, hip - 80, x - 45, hip]), .arm, 1, x - 34, hip - 80), part(K.line([x + 34, hip - 80, x + 45, hip]), .arm, 2, x + 34, hip - 80),
                part(K.box(x - 35, hip - 170, x + 35, hip - 100, .orange), .head, 1, x, hip - 100), face(part(K.line([x + 5, hip - 120, x + 25, hip - 120]), .head, 1, x, hip - 100), .mouth), face(part(K.box(x + 5, hip - 150, x + 15, hip - 140), .head, 1, x, hip - 100), .eyes)]
    }
    static func dog(_ x: Double) -> [PadItem] {
        [K.box(x - 90, 450, x + 90, 510, .brown)] + [-75.0, -60, 60, 75].enumerated().map { n, o in part(K.line([x + o, 490, x + o, 550]), .leg, n + 1, x + o, 490) } + [part(K.box(x + 70, 400, x + 150, 465, .brown), .head, 1, x + 85, 455)]
    }
    static let chair = [K.box(500, 390, 512, 550, .brown), K.box(500, 465, 590, 480, .brown), K.box(576, 480, 588, 550, .brown)]
    /// 1 man, 2 chair, 3 table, 4 soup, 5 spoon, 6 scarf, 7 ghost, 8 dog, 9 cup.
    static func room(_ faces: Faces = .right, legs: Double = 90) -> BoardPage {
        var p = BoardPage(title: "Kitchen")
        p.steps = [K.step(1, "man", man(200, legs: legs)), K.step(2, "chair", chair), K.step(3, "table", [K.box(620, 430, 840, 445, .brown), K.box(640, 445, 655, 550, .brown), K.box(805, 445, 820, 550, .brown)]), K.step(4, "soup", [K.box(660, 405, 700, 430, .red)]), K.step(5, "spoon", [K.line([720, 428, 780, 426])]),
                   K.step(6, "scarf", [part(K.box(165, 550 - legs - 110, 235, 550 - legs - 95, .red), .cloth, 1, 170, 550 - legs - 100)]), K.step(7, "ghost", [K.box(20, 400, 80, 550)]), K.step(8, "dog", dog(400)), K.step(9, "cup", [K.box(790, 400, 815, 430, .blue)])]
        p.steps[0].faces = faces; p.steps[7].faces = .right
        return p
    }
    private func d(_ v: Deed.Verb, _ at: Double, _ lasts: Double, who: [Int] = [1], to: CGPoint? = nil, with: Int? = nil) -> Deed { Deed(verb: v, who: who, at: at, lasts: lasts, to: to, with: with) }
    private func film(_ p: BoardPage, _ acts: [Deed], turns: Bool = true) -> Choreography { Choreography(actors: p.cast(acts).people, acts: acts, turns: turns, calm: false) }
    private func leg(_ c: Choreography, _ n: Int = 1, _ id: Int = 1) -> Limb { c.actors[id]!.legs.first { $0.number == n }! }
    private func foot(_ c: Choreography, _ t: Double, _ n: Int = 1) -> CGPoint { let a = c.actors[1]!, p = c.poses(at: t)[1]!, l = leg(c, n); return p.place(p.bend(l).on(a.tip(l), l.pivot), feet: a.feet) }
    private func low(_ c: Choreography, _ t: Double) -> CGPoint { let a = c.actors[1]!; return c.poses(at: t)[1]!.place(CGPoint(x: a.middle.midX, y: a.middle.maxY), feet: a.feet) }

    @Test func oneSitsOnTheChairAndStaysSo() {
        let c = film(Self.room(), [d(.sit, 0, 2, with: 2), d(.wave, 2, 1), d(.eat, 3, 1.6), d(.nod, 5, 1), d(.reach, 6, 1, to: CGPoint(x: 0.9, y: 0.2))])
        for t in [2.0, 2.6, 3.9, 5.5, 6.5, 9] {
            #expect(c.poses(at: t)[1]!.rest.isSeated, "\(t)")
            #expect(abs(low(c, t).y - 0.465) < 0.012 && low(c, t).x > 0.49 && low(c, t).x < 0.6, "on the seat at \(t): \(low(c, t))")
            // Both legs lie forward, away from the back of the chair, and do not go into the ground.
            for n in [1, 2] { let f = foot(c, t, n); #expect(f.x > low(c, t).x + 0.05 && f.y < 0.552 && f.y < low(c, t).y + 0.06, "leg \(n) at \(t)") }
        }
        #expect(!c.poses(at: 0.1)[1]!.isFlipped && c.poses(at: 0.6)[1]!.limbs[leg(c)] != 0, "it walks there")
    }
    @Test func fromTheFrontTheLegsAreShort() {
        let c = film(Self.room(.front), [d(.sit, 0, 1)]), p = c.poses(at: 3)[1]!
        #expect(p.bend(leg(c)).high < 0.7 && foot(c, 3, 1).x < foot(c, 0, 1).x && foot(c, 3, 2).x > foot(c, 0, 2).x, "a little outward")
        #expect(abs(low(c, 3).y - 0.55) < 0.01 && foot(c, 3).y < 0.59)
    }
    @Test func atOnceMeansFromTheFirstPicture() throws {
        let page = Self.room(), act = try #require(page.act(["do": "sit", "steps": [1], "with": 2, "at": 0, "for": 0], own: nil))
        #expect(act.lasts == 0 && act.who == [1, 6], "the scarf comes along")
        #expect(film(page, [act]).poses(at: 0)[1]!.rest.isSeated && abs(low(film(page, [act]), 0).y - 0.465) < 0.012)
        #expect(page.act(["do": "take", "steps": [1], "with": 0], own: nil) == nil && page.act(["do": "walk", "steps": [1], "for": 0], own: nil)!.lasts == 0.3)
    }
    @Test func whoWalksGetsUpFirst() {
        let c = film(Self.room(), [d(.sit, 0, 1), d(.walk, 1, 3, to: CGPoint(x: 0.7, y: 0.55)), d(.sit, 4, 1), d(.stand, 5, 1)])
        #expect(c.poses(at: 1.3)[1]!.by.x == 0 && c.poses(at: 1.3)[1]!.rest.isSeated)
        #expect(c.poses(at: 2.5)[1]!.rest == Rest() && c.poses(at: 4)[1]!.rest == Rest() && c.poses(at: 5)[1]!.rest.isSeated && c.poses(at: 6)[1]!.rest == Rest())
        #expect(abs(foot(c, 6).x - 0.688) < 0.002 && abs(foot(c, 6).y - 0.55) < 0.002)
    }
    @Test func theLegsComeBackAsTheyWereDrawn() throws {
        var page = Self.room()
        let before = page
        page.play([d(.sit, 0, 1, who: [1, 6], with: 2)], calm: false)
        #expect(page.steps[0].isSeated && page.told(1).contains("STEP 1 \"man\" facing right sitting") && !before.told(1).contains("sitting"))
        #expect(page.steps[0].sketch[1].bounds.width > page.steps[0].sketch[1].bounds.height, "the leg lies")
        #expect(page.steps[0].sketch[0].bounds.maxY < 0.48 && page.steps[5].sketch[0].bounds.midX > 0.5, "with the scarf")
        #expect(page.beforeFilm?.items == before.items)
        // Kept in a file, and gone on with there.
        page = try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(page))
        var other = page
        page.play([d(.wave, 0, 1)], calm: false)
        #expect(page.items == other.items, "a wave leaves no trace")
        page.play([d(.stand, 0, 1, who: [1, 6])], calm: false)
        for i in 0..<8 { let a = page.steps[0].sketch[i], b = before.steps[0].sketch[i]; #expect(a.seated == nil && K.near(a.bounds, b.bounds.offsetBy(dx: page.steps[0].sketch[0].bounds.minX - b.bounds.minX + (b.bounds.minX - before.steps[0].sketch[0].bounds.minX), dy: 0), 0.001), "line \(i)") }
        #expect(page.steps[0].sketch[5].shape != before.steps[0].sketch[5].shape && { if case .box = page.steps[0].sketch[5].shape { true } else { false } }(), "a head is a box again")
        // Moved by hand while it sat, made larger and seen from the other side.
        other.transform(.step(1), by: CGPoint(x: -0.2, y: 0), scale: 0.5)
        other.play([d(.walk, 0, 2, to: CGPoint(x: 0.1, y: 0.55))], calm: false)
        let l = other.steps[0].sketch[1].bounds
        #expect(l.width < 0.001 && abs(l.height - 0.05) < 0.001 && other.steps[0].faces == .left && !other.steps[0].isSeated)
        #expect(abs(other.steps[0].sketch[1].limb!.pivot.y - l.minY) < 0.001)
    }
    @Test func carriedToTheNextPageItStillCanGetUp() throws {
        var page = Self.room()
        page.play([d(.sit, 0, 1, with: 2)], calm: false)
        let fed = K.feed(K.answer(#"{"page":2,"title":"Living room","name":"man","say":"","faces":"right","draw":[{"k":"carry","page":1,"steps":[1],"by":[-200,0],"size":80}]}"#), to: K.board(page)), next = try #require(fed.board.pages.last)
        #expect(next.steps[0].isSeated)
        var up = next
        up.play([Deed(verb: .stand, who: [next.steps[0].id], at: 0, lasts: 1)], calm: false)
        let l = up.steps[0].sketch[1].bounds
        #expect(l.width < 0.001 && abs(l.height - 0.08) < 0.001 && !up.steps[0].isSeated)
    }
    @Test func whatIsAddedToOneWhoSitsStandsUpToo() {
        var page = Self.room()
        page.play([d(.sit, 0, 1, with: 2)], calm: false)
        let head = page.steps[0].sketch[5].bounds
        var hat = K.step(10, "man", [K.box(head.minX * 1000, head.minY * 1000 - 20, head.maxX * 1000, head.minY * 1000)])
        hat.on = 1
        page.steps.append(hat)
        page.play([d(.stand, 0, 1)], calm: false)
        #expect(abs(page.steps.last!.sketch[0].bounds.maxY - page.steps[0].sketch[5].bounds.minY) < 0.001)
    }

    @Test func aChairIsBroughtAndSatOn() {
        let acts = [d(.take, 0, 1.5, with: 2), d(.walk, 1.5, 2, to: CGPoint(x: 0.25, y: 0.55)), d(.put, 3.5, 1, to: CGPoint(x: 0.35, y: 0.55), with: 2), d(.sit, 4.5, 1, with: 2)], c = film(Self.room(), acts), t = c.actors[2]!, a = c.actors[1]!
        #expect(c.state(at: 2).held[2]?.isBig == true && c.state(at: 4.4).held.isEmpty)
        for x in [1.6, 2, 2.6, 3.2] { let p = c.poses(at: x), at = p[2]!.place(t.feet, feet: t.feet), body = p[1]!.place(a.feet, feet: a.feet); #expect(at.y < 0.54 && at.y > 0.45 && abs(at.x - body.x) < 0.13, "before the body at \(x)") }
        let end = c.poses(at: 9)
        #expect(abs(end[2]!.place(t.feet, feet: t.feet).x - 0.35) < 0.001 && abs(end[2]!.place(t.feet, feet: t.feet).y - 0.55) < 0.001 && end[1]!.rest.isSeated)
        // It walked to the left with it: the chair was turned round as well.
        var page = Self.room()
        page.play(acts, calm: false)
        let ids = page.layers.map(\.id)
        #expect(ids.firstIndex(of: .step(2))! < ids.firstIndex(of: .step(1))!, "one sits before the chair")
        #expect(abs(page.steps[1].sketch[0].bounds.maxY - 0.55) < 0.002)
    }
    @Test func theSpoonFollowsTheHand() {
        let acts = [d(.sit, 0, 1, with: 2), d(.take, 1, 1, with: 5), d(.eat, 2, 3.2, with: 4), d(.wave, 5.2, 1)], c = film(Self.room(), acts), a = c.actors[1]!, t = c.actors[5]!
        for x in stride(from: 2.0, through: 7, by: 0.1) {
            let s = c.state(at: x), h = s.held[5]!, arm = a.arms.first { h.arms.contains($0.number) }!, m = s.poses[1]!, hand = m.place(m.bend(arm).on(a.tip(arm), arm.pivot), feet: a.feet), grip = s.poses[5]!.place(CGPoint(x: t.box.minX + h.grip.x * t.box.width, y: t.box.minY + h.grip.y * t.box.height), feet: t.feet)
            #expect(hypot(hand.x - grip.x, hand.y - grip.y) < 0.0001, "\(x)")
        }
        // Still in the hand on the kept page, and in the next film.
        var page = Self.room()
        page.play(acts, calm: false)
        #expect(page.steps[4].held?.by == 1 && page.told(1).contains("held by step 1"))
        let spoon = page.steps[4].sketch[0].bounds
        let next = film(page, [d(.nod, 0, 1)]), box = next.actors[5]!, q = next.poses(at: 0)[5]!, mid = q.place(CGPoint(x: box.box.midX, y: box.box.midY), feet: box.feet)
        #expect(hypot(mid.x - spoon.midX, mid.y - spoon.midY) < 0.004, "no jump between two films")
        page.play([d(.put, 0, 1, with: 5)], calm: false)
        #expect(page.steps[4].held == nil && page.steps[4].sketch[0].bounds.height < 0.01 && abs(page.steps[4].sketch[0].bounds.maxY - 0.43) < 0.03 && page.steps[0].isSeated)
        #expect(page.steps[0].sketch[4].seated?.bend.map { abs($0.turn) < 1 } ?? true)
    }
    @Test func aSpoonIsHeldAtItsHandle() throws {
        // Drawn aslant, its round end up at the left.
        let handle: [CGPoint] = (0...10).map { CGPoint(x: 0.5 + Double($0) * 0.005, y: 0.4 + Double($0) * 0.006) }
        let bowl: [CGPoint] = (0..<12).map { CGPoint(x: 0.495 + cos(Double($0)) * 0.009, y: 0.392 + sin(Double($0)) * 0.009) }
        let s = try #require(Rod(handle + bowl))
        #expect((s.thin == 0 ? s.a : s.b).x > 0.54 && s.thin != nil)
        #expect(Rod(K.box(100, 100, 130, 125).bounds.insetBy(dx: 0, dy: 0).corners) == nil)
    }
    @Test func theFoodGetsLessAndIsGone() {
        let page = Self.room(), c = film(page, [d(.eat, 0, 4.8, with: 4)]), sizes = stride(from: 0.0, through: 4.8, by: 0.1).map { c.poses(at: $0)[4]!.high }
        #expect(sizes.first == 1 && zip(sizes, sizes.dropFirst()).allSatisfy { $0 >= $1 } && sizes.contains { $0 > 0.6 && $0 < 0.7 } && c.poses(at: 5)[4]!.alpha == 0)
        let chews = stride(from: 0.0, through: 4.8, by: 0.03).compactMap { c.poses(at: $0)[1]!.chew }
        #expect(chews.max()! > 0.9 && chews.allSatisfy { $0 >= 0 && $0 <= 1 } && c.poses(at: 5)[1]!.chew == nil)
        // The hand is at the mouth about every 1.6 seconds.
        let a = c.actors[1]!, near = stride(from: 0.0, through: 4.8, by: 0.05).map { t -> Bool in let p = c.poses(at: t)[1]!; return a.arms.contains { let h = p.bend($0).on(a.tip($0), $0.pivot); return hypot(h.x - a.lips.x, h.y - a.lips.y) < 0.045 } }
        #expect(zip(near, near.dropFirst()).count { !$0 && $1 } == 3)
        var eaten = page
        eaten.play([d(.eat, 0, 4.8, with: 4)], calm: false)
        #expect(eaten.layers.first { $0.name == "soup" }?.isHidden == true && eaten.beforeFilm?.hidden == nil)
        var some = page
        some.play([d(.eat, 0, 1.6, with: 4)], calm: false)
        #expect(some.layers.first { $0.name == "soup" }?.isHidden == false && some.steps[3].sketch[0].bounds.height < 0.02, "one bite leaves some")
        // A cup goes to the mouth and back, and does not get smaller.
        let cup = film(page, [d(.eat, 0, 3.2, with: 9)])
        #expect(cup.poses(at: 1)[9]!.by != .zero && cup.poses(at: 1)[9]!.high == 1 && hypot(cup.poses(at: 4)[9]!.by.x, cup.poses(at: 4)[9]!.by.y) < 0.0001 && cup.poses(at: 4)[9]!.alpha == 1)
        #expect(BoardPage.isVessel("Cup of tea") && BoardPage.isVessel("blue mug") && BoardPage.isVessel("杯子") && !BoardPage.isVessel("cupcake") && !BoardPage.isVessel("apple"))
    }
    @Test func reachingAndLooking() {
        let c = film(Self.room(), [d(.reach, 0, 2, to: CGPoint(x: 0.3, y: 0.3)), d(.look, 2, 1, to: CGPoint(x: 0.6, y: 0.05)), d(.wave, 5, 1)]), a = c.actors[1]!, head = a.head!
        let p = c.poses(at: 1)[1]!, hands = a.arms.map { p.place(p.bend($0).on(a.tip($0), $0.pivot), feet: a.feet) }
        #expect(hands.contains { hypot($0.x - 0.3, $0.y - 0.3) < 0.03 } && c.poses(at: 2)[1]!.rest == Rest())
        #expect(c.poses(at: 3)[1]!.bend(head).turn < -0.1 && c.poses(at: 4.9)[1]!.bend(head) == c.poses(at: 3)[1]!.bend(head), "up, and it stays so")
        #expect(c.poses(at: 6)[1]!.bend(head) == Bend())
        #expect(film(Self.room(), [d(.look, 0, 1, to: CGPoint(x: 0.6, y: 0.62))]).poses(at: 2)[1]!.bend(head).turn > 0.02)
        // Behind it: it turns round. Without a head the eyes go.
        #expect(film(Self.room(), [d(.look, 0, 1, to: CGPoint(x: 0.02, y: 0.3))]).poses(at: 2)[1]!.isFlipped)
        #expect(film(Self.room(), [d(.look, 0, 1, who: [7], to: CGPoint(x: 0.9, y: 0.3))]).poses(at: 2)[7]!.rest.gaze.x > 0)
        var page = Self.room()
        page.play([d(.look, 0, 1, to: CGPoint(x: 0.6, y: 0.05))], calm: false)
        #expect(page.steps[0].sketch[5].seated != nil && !page.steps[0].isSeated)
        page.play([d(.nod, 0, 1)], calm: false)
        #expect(page.steps[0].sketch[5] == Self.room().steps[0].sketch[5])
    }
    @Test func aDogSitsOnItsHindPart() {
        let c = film(Self.room(), [d(.sit, 0, 1, who: [8])]), a = c.actors[8]!, p = c.poses(at: 2)[8]!
        func at(_ x: Double, _ y: Double) -> CGPoint { p.place(CGPoint(x: x, y: y), feet: a.feet) }
        #expect(at(0.33, 0.49).y > 0.51 && abs(at(0.4675, 0.49).y - 0.49) < 0.01, "the hind part goes down, the front stays")
        for l in a.legs { let f = p.place(p.bend(l).on(a.tip(l), l.pivot), feet: a.feet); #expect(f.y < 0.565, "no foot below the ground") }
        for l in a.legs.suffix(2) { let h = p.place(l.pivot, feet: a.feet), f = p.place(p.bend(l).on(a.tip(l), l.pivot), feet: a.feet); #expect(abs(f.x - h.x) < 0.002, "the front legs stand straight") }
        let g = film(Self.room(), [d(.sit, 0, 1, who: [7])]).poses(at: 2)[7]!
        #expect(g.rest.high < 1 && g.rest.high > 0.8 && abs(g.rest.by.y) < 0.001, "a ghost sinks a little")
    }
    @Test func aPivotFarOffDoesNotFlingTheLeg() {
        var page = Self.room()
        for i in [1, 2] { page.steps[0].sketch[i].limb!.pivot.y = 0.2 }
        let c = film(page, [d(.sit, 0, 1, with: 2)]), low = low(c, 2)
        for n in [1, 2] { let f = foot(c, 2, n); #expect(f.x > low.x && f.x < low.x + 0.2 && abs(f.y - low.y) < 0.08, "\(n) \(f)") }
    }
    @Test func inPixelsNothingIsTurned() async throws {
        var page = Self.room()
        page.play([d(.sit, 0, 1, with: 2)], turns: false, calm: false)
        let b = page.steps[0].sketch[1].bounds
        #expect(b.width < 0.001 && b.midY < 0.55 - 0.045, "upright, but forward and up")
        page.play([d(.stand, 0, 1)], turns: false, calm: false)
        #expect(abs(page.steps[0].sketch[1].bounds.maxY - 0.55) < 0.001)
        let stage = try #require(await StageScene.make(page, film: page.film, isLive: false, style: .pixel, width: 600, scale: 1) { _ in nil })
        for t in stride(from: 0.0, through: 1, by: 0.1) { for p in stage.places(at: t) { #expect(abs(p[1]) < 0.0001 && abs(p[2]) < 0.0001) } }
    }
    @Test func aStoryboardStaysInItsTile() {
        var page = BoardPage(title: "")
        page.tiles = [K.tile(1, [1, 1, 1, 1]), K.tile(2, [2, 1, 1, 1])]
        let box = Tile.box(1, 1), small = Self.man(200).map { $0.scaled(0.5, around: CGPoint(x: 0.2, y: 0.55), by: CGPoint(x: box.midX - 0.2, y: box.maxY - 0.02 - 0.55)) }
        page.steps = [K.step(1, "man", small, tile: 1), K.step(2, "chair", [K.box(600, 250, 640, 330)], tile: 2)]
        page.steps[0].faces = .right
        page.play([Deed(verb: .take, who: [1], at: 0, lasts: 1, with: 2, tile: 1), Deed(verb: .sit, who: [1], at: 1, lasts: 1, to: CGPoint(x: 0.9, y: box.maxY - 0.02), tile: 1)], calm: false)
        #expect(page.steps[0].sketch[0].bounds.maxX <= box.maxX + 0.01 && page.steps[0].isSeated && !page.layers[0].isHidden)
    }
    @Test func twoAtOnceAndASofaForAll() {
        var page = Self.room()
        page.steps.append(K.step(10, "man", Self.man(320))); page.steps.append(K.step(11, "stool", [K.box(40, 480, 100, 490), K.box(45, 490, 50, 550)])); page.steps.append(K.step(12, "sofa", [K.box(600, 400, 960, 480), K.box(590, 470, 970, 550)]))
        page.steps[9].name = "boy"
        let c = film(page, [d(.take, 0, 1, with: 2), d(.take, 0, 1, who: [10], with: 11), d(.walk, 1, 2, who: [1, 10], to: CGPoint(x: 0.5, y: 0.55)), d(.put, 3, 1, with: 2), d(.put, 3, 1, who: [10], with: 11), d(.sit, 4, 2, who: [1, 10], with: 12)])
        #expect(c.state(at: 2).held[2]?.by == 1 && c.state(at: 2).held[11]?.by == 10)
        let p = c.poses(at: 3), q = c.poses(at: 7)
        func x(_ p: [Int: Pose], _ id: Int) -> Double { p[id]!.place(c.actors[id]!.feet, feet: c.actors[id]!.feet).x }
        #expect(abs(x(p, 10) - x(p, 1)) > 0.08, "they do not end in each other")
        #expect(x(q, 10) - x(q, 1) > 0.1 && q[1]!.rest.isSeated && q[10]!.rest.isSeated, "side by side")
        let seat = BoardPage.seat(Self.chair.map(\.bounds), page.layers[1].box, name: "chair", faces: .front)
        #expect(abs(seat.y - 0.465) < 0.001 && seat.back == .left && seat.left > 0.49 && seat.right < 0.6)
        #expect(abs(c.actors[11]!.seat!.y - 0.48) < 0.001 && c.actors[11]!.seat!.back == nil)
    }
    /// Every part of everybody, thirty times a second: nothing leaps, whatever build and whatever comes after what.
    @Test(arguments: [(Faces.right, 90.0, true), (.left, 90, true), (.front, 90, true), (.right, 20, true), (.front, 30, false)]) func nothingLeaps(faces: Faces, legs: Double, turns: Bool) {
        let page = Self.room(faces, legs: legs), acts = [d(.take, 0, 1.5, who: [1, 6], with: 2), d(.walk, 1.5, 1.5, who: [1, 6], to: CGPoint(x: 0.4, y: 0.55)), d(.put, 3, 1.2, who: [1, 6], to: CGPoint(x: 0.55, y: 0.55), with: 2), d(.sit, 4.2, 1.2, who: [1, 6], with: 2), d(.take, 5.4, 1, with: 5), d(.eat, 6.4, 3.2, with: 4), d(.put, 9.6, 1, with: 5), d(.eat, 10.6, 3.2, with: 9), d(.look, 13.8, 1, to: CGPoint(x: 0.9, y: 0.05)), d(.reach, 14.8, 1.4, with: 9), d(.stand, 16.2, 1, who: [1, 6]), d(.sit, 17.2, 1, who: [1, 6]), d(.walk, 18.2, 2, who: [1, 6], to: CGPoint(x: 0.15, y: 0.55)), d(.sit, 0, 1, who: [8]), d(.look, 1, 1, who: [8], with: 3), d(.jump, 3, 1, who: [8])]
        let c = film(page, acts, turns: turns)
        func points(_ t: Double) -> [(String, Bool, CGPoint)] {
            let p = c.poses(at: t)
            return p.keys.sorted().flatMap { id -> [(String, Bool, CGPoint)] in
                let a = c.actors[id]!, q = p[id]!
                return [("\(id) feet", q.isFlipped, q.place(a.feet, feet: a.feet)), ("\(id) top", q.isFlipped, q.place(CGPoint(x: a.box.midX, y: a.box.minY), feet: a.feet))] + a.limbs.keys.sorted { "\($0)" < "\($1)" }.map { ("\(id) \($0.kind)\($0.number)", q.isFlipped, q.place(q.bend($0).on(a.tip($0), $0.pivot), feet: a.feet)) }
            }
        }
        var last = points(0)
        for i in 1...630 {
            let now = points(Double(i) / 30)
            for (a, b) in zip(last, now) where a.1 == b.1 { let far = hypot(a.2.x - b.2.x, a.2.y - b.2.y); #expect(far < 0.05, "\(a.0) at \(Double(i) / 30): \(far)"); #expect(b.2.x.isFinite && b.2.y.isFinite) }
            last = now
        }
        // Who stands still does not slide.
        let feet = stride(from: 16.0, through: 16.2, by: 0.05).map { c.poses(at: $0)[1]!.by }
        #expect(feet.allSatisfy { $0 == feet[0] })
    }
    @Test func theLastPictureIsThePage() async throws {
        // What the stage shows in the end is where the lines lie on the page.
        var page = Self.room()
        page.play([d(.sit, 0, 1, with: 2), d(.look, 1, 1, to: CGPoint(x: 0.9, y: 0.05))], calm: false)
        let c = film(page.beforeFilm!, page.film!.acts), a = c.actors[1]!, p = c.poses(at: 5)[1]!
        for l in a.legs + a.arms { let t = p.place(p.bend(l).on(a.tip(l), l.pivot), feet: a.feet); #expect(page.steps[0].sketch.contains { i in i.limb?.kind == l.kind && i.limb?.number == l.number && i.bounds.insetBy(dx: -0.002, dy: -0.002).contains(t) }, "\(l.kind) \(l.number)") }
        #expect(await StageScene.make(page, film: page.film, isLive: true, style: .finePen, width: 300, scale: 1) { _ in nil } != nil)
    }
    @Test func oldBoardsOpenAndUndoWorks() throws {
        // A step and a line as they were written before anybody could sit.
        let page = Self.room(), old = String(decoding: try JSONEncoder().encode(page), as: UTF8.self)
        #expect(!old.contains("seated") && !old.contains("held"))
        #expect(try JSONDecoder().decode(BoardPage.self, from: Data(old.utf8)) == page)
        var board = K.board(page), history = History()
        history.note(board, group: 1)
        board.pages[0].play([d(.sit, 0, 1, with: 2), d(.take, 1, 1, with: 5)], calm: false)
        let after = board
        board = history.undo(board)!
        #expect(board.pages[0] == page)
        #expect(history.redo(board, group: 2)?.pages == after.pages)
    }
    @Test func aStoolStaysWhenWhoSatOnItLeaves() throws {
        var page = Self.room()
        page.steps[1].name = "stool"; page.steps[1].sketch = [K.box(180, 480, 220, 490, .brown)]
        #expect(try #require(page.act(["do": "leave", "steps": [1], "for": 2], own: nil)).who == [1])
    }
    // MARK: What a second look found

    @Test func aChairStillInTheHandsIsPutDownFirst() {
        let c = film(Self.room(), [d(.take, 0, 1, with: 2), d(.walk, 1, 1, to: CGPoint(x: 0.35, y: 0.55)), d(.sit, 2, 2, with: 2)]), t = c.actors[2]!, s = c.state(at: 5), p = s.poses[2]!
        #expect(s.held.isEmpty && abs(p.place(t.feet, feet: t.feet).y - 0.55) < 0.001, "it stands on the ground")
        let l = p.place(CGPoint(x: t.box.minX, y: 0.465), feet: t.feet).x, r = p.place(CGPoint(x: t.box.maxX, y: 0.465), feet: t.feet).x
        #expect(s.poses[1]!.rest.isSeated && abs(low(c, 5).y - 0.465) < 0.012 && low(c, 5).x > min(l, r) && low(c, 5).x < max(l, r), "and is sat on")
    }
    @Test func nobodyCarriesTheChairTheySitOn() {
        let c = film(Self.room(), [d(.sit, 0, 1, with: 2), d(.take, 1, 1.5, with: 2), d(.leave, 2.5, 2)]), p = c.poses(at: 2.5)[1]!
        #expect(!p.rest.isSeated && abs(p.rest.by.y) < 0.001 && c.state(at: 2.5).held[2]?.by == 1)
    }
    @Test func eatenOutOfTheHandLeavesItEmpty() {
        let acts = [d(.take, 0, 1, with: 4), d(.eat, 1, 3.2, with: 4)], c = film(Self.room(), acts), s = c.state(at: 5)
        #expect(s.held.isEmpty && s.poses[4]!.alpha == 0 && c.actors[1]!.arms.allSatisfy { s.poses[1]!.bend($0) == Bend() }, "the arm hangs down again")
        let hands = stride(from: 3.6, through: 4.4, by: 1.0 / 30).map { t in c.actors[1]!.arms.map { let a = c.actors[1]!, p = c.poses(at: t)[1]!; return p.place(p.bend($0).on(a.tip($0), $0.pivot), feet: a.feet) } }
        for (a, b) in zip(hands, hands.dropFirst()) { for (x, y) in zip(a, b) { #expect(hypot(x.x - y.x, x.y - y.y) < 0.05, "and does not drop at once") } }
        var page = Self.room()
        page.play(acts, calm: false)
        #expect(page.steps[3].held == nil && page.layers.first { $0.name == "soup" }?.isHidden == true)
    }
    @Test func whoIsGoneTakesAlongWhatTheyHold() throws {
        var page = Self.room()
        page.play([d(.take, 0, 1, with: 5), d(.vanish, 1, 1)], calm: false)
        #expect(page.layers.first { $0.name == "spoon" }?.isHidden == true, "no spoon stays in the air")
        page.play([d(.appear, 0, 1)], calm: false)
        #expect(page.layers.first { $0.name == "spoon" }?.isHidden == false && film(page.beforeFilm!, page.film!.acts).poses(at: 0)[5]!.alpha == 0, "and it is there again with them")
        page = Self.room()
        page.play([d(.leave, 0, 2, to: CGPoint(x: 0, y: 0.55))], calm: false)
        #expect(page.steps[0].faces == .right, "who is gone keeps the drawing, and so the side it looks to")
    }
    @Test func whoGivesSomethingAwayLetsTheArmDown() {
        var page = Self.room()
        page.steps.append(K.step(10, "boy", Self.man(860)))
        let c = film(page, [d(.take, 0, 1, with: 5), d(.take, 1, 2, who: [10], with: 5)]), s = c.state(at: 4)
        #expect(s.held[5]?.by == 10 && c.actors[1]!.arms.allSatisfy { s.poses[1]!.bend($0) == Bend() })
        let half = c.actors[1]!.arms.map { c.poses(at: 2.99)[1]!.bend($0).turn }
        #expect(half.allSatisfy { abs($0) < 0.05 }, "little by little")
    }
    @Test func whoComesLaterFindsAFreePlaceOnTheSofa() {
        var page = Self.room()
        page.steps.append(K.step(10, "sofa", [K.box(500, 400, 900, 480), K.box(490, 470, 910, 550)])); page.steps.append(K.step(11, "boy", Self.man(320))); page.steps.append(K.step(12, "girl", Self.man(420)))
        page.play([d(.sit, 0, 1, with: 10)], calm: false)
        let first = page.steps[0].sketch[0].bounds
        page.play([d(.sit, 0, 1, who: [11, 12], with: 10)], calm: false)
        let b = page.steps[10].sketch[0].bounds, g = page.steps[11].sketch[0].bounds
        #expect(page.steps[0].sketch[0].bounds == first)
        for (x, y) in [(first, b), (first, g), (b, g)] { #expect(abs(x.midX - y.midX) > x.width * 0.95, "nobody sits in another's lap: \(x.midX) \(y.midX)") }
        #expect(min(b.minX, g.minX) > 0.48 && max(b.maxX, g.maxX) < 0.92)
        // Whoever got up meanwhile leaves the middle to the next one.
        page.play([d(.walk, 0, 1, who: [1, 11, 12], to: CGPoint(x: 0.2, y: 0.55)), d(.sit, 1, 1, with: 10)], calm: false)
        #expect(abs(page.steps[0].sketch[0].bounds.midX - 0.7) < 0.02)
    }
    @Test func aChairIsPutDownFacingTheTable() {
        for (x, isRight) in [(0.55, false), (0.92, true)] {
            for way in [0.1, 0.45] {
                let c = film(Self.room(), [d(.take, 0, 1, with: 2), d(.walk, 1, 1, to: CGPoint(x: way, y: 0.55)), d(.put, 2, 1.5, to: CGPoint(x: x, y: 0.55), with: 2), d(.sit, 3.5, 1, with: 2), d(.eat, 4.5, 3.2, with: 4)]), t = c.actors[2]!, p = c.poses(at: 6)
                let back = p[2]!.place(CGPoint(x: t.box.minX, y: t.box.minY), feet: t.feet).x, middle = p[2]!.place(t.feet, feet: t.feet).x
                #expect((back > middle) == isRight, "at \(x) from \(way)")
                #expect(p[1]!.isFlipped == isRight, "one looks at the plate")
            }
        }
    }
    @Test func oneTurnsToThePlateOnAStool() {
        let c = film(Self.room(), [d(.walk, 0, 1, to: CGPoint(x: 0.9, y: 0.55)), d(.eat, 1, 3.2, with: 4)])
        #expect(!c.poses(at: 1.05)[1]!.isFlipped && c.poses(at: 1.4)[1]!.isFlipped && c.poses(at: 5)[1]!.isFlipped)
    }
    @Test func aChairIsNotCarriedThroughTheFace() {
        let c = film(Self.room(), [d(.take, 0, 1, with: 2)]), t = c.actors[2]!, a = c.actors[1]!, p = c.poses(at: 1), near = p[2]!.place(CGPoint(x: t.box.minX, y: t.box.minY), feet: t.feet).x
        #expect(near > a.skull!.maxX - 0.012, "\(near)")
        for l in a.arms { let h = p[1]!.place(p[1]!.bend(l).on(a.tip(l), l.pivot), feet: a.feet), b = p[2]!.place(t.feet, feet: t.feet); #expect(h.x > b.x - t.box.width / 2 - 0.02 && h.x < b.x + t.box.width / 2, "the hands are at it") }
    }
    @Test func withoutAMouthItEatsBelowTheEyes() {
        var page = Self.room()
        for i in page.steps[0].sketch.indices { page.steps[0].sketch[i].face = nil }
        let a = page.actors[1]!
        #expect(a.lips.y > a.skull!.midY + 0.01 && a.lips.y < a.skull!.maxY)
    }
    @Test func theHandAtTheMouthIsSeen() async throws {
        // The arms are drawn first, so that the head would lie over them.
        var page = Self.room()
        let all = page.steps[0].sketch
        page.steps[0].sketch = Array(all[3...4]) + all[0...2] + all[5...]
        page.play([d(.take, 0, 1, with: 5), d(.eat, 1, 3.2, with: 4)], calm: false)
        let stage = try #require(await StageScene.make(page, film: page.film, isLive: false, style: .finePen, width: 600, scale: 1) { _ in nil }), who = stage.owners
        func top(_ t: Double, _ kind: Limb.Kind) -> Double { zip(who, stage.places(at: t)).filter { $0.0.0 == 1 && $0.0.1 == kind }.map { $0.1[8] }.max()! }
        func spoon(_ t: Double) -> Double { zip(who, stage.places(at: t)).filter { $0.0.0 == 5 }.map { $0.1[8] }.min()! }
        #expect(top(0.5, .arm) < top(0.5, .head) && top(1.95, .arm) > top(1.95, .head) && spoon(1.95) > top(1.95, .arm) && top(9, .arm) < top(9, .head))
    }
    /// The longest meal there can be is worked out quickly enough for sixty pictures a second.
    @Test func aLongMealIsQuick() {
        var page = Self.room()
        for i in 0..<5 { page.steps.append(K.step(20 + i, "guest \(i)", Self.man(150 + Double(i) * 150))) }
        let acts = (0..<80).map { n in d([.take, .put, .sit, .eat, .walk][n % 5], Double(n) * 0.45, 0.45, who: [n % 6 == 0 ? 1 : 19 + n % 6], to: n % 5 == 4 ? CGPoint(x: 0.5, y: 0.55) : nil, with: [2, 2, 2, 4, nil][n % 5]) }, c = film(page, acts)
        let took = ContinuousClock().measure { for i in 0..<50 { _ = c.state(at: 38 + Double(i) * 0.01); _ = c.lifts(at: 38) } }
        #expect(took < .milliseconds(50 * 12), "\(took / 50) each, unoptimised")
    }
    @Test func aSittingDogLeansTheOtherWayWhenItTurns() {
        let c = film(Self.room(), [d(.sit, 0, 1, who: [8]), d(.turn, 1, 1, who: [8])]), a = c.actors[8]!, p = c.poses(at: 3)[8]!
        #expect(p.place(CGPoint(x: 0.33, y: 0.49), feet: a.feet).y > 0.51 && abs(p.place(CGPoint(x: 0.4675, y: 0.49), feet: a.feet).y - 0.49) < 0.012)
    }
    @Test func anAnswerCanAskForAMeal() throws {
        func act(_ v: String, _ with: Int, _ at: Double, _ to: String = "") -> String { #"{"k":"act","do":"\#(v)","steps":[1],"to":[\#(to)],"with":\#(with),"at":\#(at),"for":1.5}"# }
        let fed = K.feed(K.answer(K.mark(page: 1, name: "lit screen", #"{"k":"act","do":"appear","steps":[0],"to":[],"with":0,"at":6,"for":0.5}"#, K.b(850, 300, 950, 380, "blue")), K.mark(page: 1, say: "They sit down", act("take", 2, 0), act("put", 2, 1.5, "560,550"), act("sit", 2, 3), act("eat", 4, 4.5), act("reach", 10, 6), act("look", 10, 7.5))), to: K.board(Self.room()), chunk: 9)
        let acts = try #require(fed.reply.acts.values.first)
        #expect(acts.map(\.verb) == [.appear, .take, .put, .sit, .eat, .reach, .look] && acts[1].with == 2 && acts[1].who == [1, 6] && acts[5].with == 10)
        let text = BoardPrompt.instructions(.finePen, moves: true)
        #expect(text.contains("A MEAL") && text.contains("SWITCHED ON"))
    }
}
private extension CGRect { var corners: [CGPoint] { [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: maxX, y: maxY), CGPoint(x: minX, y: maxY)] } }

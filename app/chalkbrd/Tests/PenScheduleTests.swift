import Foundation
import Testing

/// The hand of a sheet with a clock of its own: the very decisions the sheet draws by, without sleeping.
struct FakeHand {
    typealias Instant = ContinuousClock.Instant
    var hand = PenSchedule()
    var now = ContinuousClock.now
    let start: Instant
    /// When each line began and ended, in seconds, in the order they began; and those that moved or changed colour.
    var drawn: [(line: Int, begin: Double, end: Double)] = [], changed: Set<Int> = []
    /// The sticks over the sheet as it heard of them last.
    var out: Set<String> = []
    var steps = 0
    init() { start = now }
    var time: Double { start.duration(to: now) / .seconds(1) }
    static func sheet(_ items: [PadItem], pauses: [Double]? = nil, marks: [Int]? = nil, from drawn: Int = 0, said: Set<Int> = [], speaks: Bool = false, together: Bool = true, scale: CGFloat = 1) -> PenSchedule.Sheet {
        let lines = items.indices.map { PenSchedule.Line(id: $0, mark: marks?[$0] ?? 0, item: items[$0], pause: pauses?[$0] ?? 0.4) }
        return .init(lines, frames: Pad.frames(items, width: Pad.wide), gone: Pad.replaced(items), from: drawn, said: said, speaks: speaks, together: together, scale: scale)
    }
    /// One step. What it is told to wait for must lie ahead, or the app would hang. Nil when it is done.
    @discardableResult mutating func step(_ sheet: PenSchedule.Sheet, _ change: (inout PenSchedule.Moment) -> Void = { _ in }) -> PenSchedule.Move? {
        var m = PenSchedule.Moment(now: now), heard = out
        change(&m)
        let before = hand.drawn, step = hand.next(sheet, m) { heard = $0 }
        (out, steps) = (heard, steps + 1)
        switch step {
        case .wait(let until): #expect(until > now, "waits for nothing at \(hand.drawn)"); now = max(until, now)
        case .change(let until): changed.formUnion(before..<hand.drawn); now = until
        case .paper: changed.insert(before)
        case .begin(let i):
            let end = hand.busy.last?.until ?? now
            #expect(!drawn.contains { $0.line == i })
            drawn.append((i, time, start.duration(to: end) / .seconds(1)))
        case .done: return nil
        }
        return step
    }
    /// To the end, or for so many steps.
    mutating func run(_ sheet: PenSchedule.Sheet, steps most: Int = 5000, _ change: (inout PenSchedule.Moment) -> Void = { _ in }) {
        for _ in 0..<most { if step(sheet, change) == nil { return } }
        if most == 5000 { Issue.record("never done, at \(hand.drawn)") }
    }
}

@MainActor @Suite struct PenScheduleTests {
    private func line(_ y: Double, _ color: LessonColor?) -> PadItem { PadItem(shape: .line([CGPoint(x: 0.1, y: y), CGPoint(x: 0.6, y: y), CGPoint(x: 0.8, y: y)], tip: false, closed: false, smooth: false), text: "", color: color, isQuiet: false) }

    @Test func oneLineAfterTheOtherWithOneStickAndSeveralWithMore() {
        let items = [line(0.1, .red), line(0.2, .blue), line(0.3, .red)]
        var one = FakeHand(), many = FakeHand()
        one.run(FakeHand.sheet(items, together: false))
        #expect(one.drawn.map(\.line) == [0, 1, 2] && zip(one.drawn, one.drawn.dropFirst()).allSatisfy { $1.begin >= $0.end - 1e-6 })
        many.run(FakeHand.sheet(items))
        // Blue draws beside red; the second red line waits for its stick.
        #expect(many.drawn.map(\.line) == [0, 1, 2] && many.drawn[1].begin == 0 && many.drawn[2].begin >= many.drawn[0].end - 1e-6)
        #expect(one.out.isEmpty && many.out.isEmpty && many.hand.busy.isEmpty)
    }
    @Test func aStickGoesHomeOnceItsColourIsDone() {
        let sheet = FakeHand.sheet([line(0.1, .red), line(0.2, .blue), line(0.3, .blue)])
        var hand = FakeHand()
        hand.step(sheet)
        #expect(hand.out == ["red", "blue"])
        while hand.drawn.count < 3 { hand.step(sheet) }
        #expect(hand.out == ["blue"])
        // The last line of a step whose next stroke is still on its way: the stick waits for it.
        hand.run(sheet) { $0.isStreaming = true }
        #expect(hand.out == ["blue"])
    }
    @Test func pausedItFinishesItsLineAndBeginsNoOther() {
        let sheet = FakeHand.sheet([line(0.1, .red), line(0.2, .red)])
        var hand = FakeHand()
        hand.step(sheet)
        hand.run(sheet, steps: 100) { $0.isPaused = true }
        #expect(hand.drawn.count == 1 && hand.time > 5)
        hand.run(sheet)
        #expect(hand.drawn.count == 2)
    }
    @Test func skippedAllOfItIsThere() {
        let sheet = FakeHand.sheet((0..<5).map { line(Double($0) / 10, .red) })
        var hand = FakeHand()
        hand.step(sheet)
        hand.step(sheet) { $0.skipped = true }
        #expect(hand.hand.drawn == 5 && hand.out.isEmpty && hand.step(sheet) == nil)
    }
    @Test func theHandHasAsLongAsTheVoiceStillNeeds() {
        let items = (0..<6).map { line(Double($0) / 10, .red) }, sheet = FakeHand.sheet(items, said: [0], speaks: true)
        for voice in [2.0, 4] {
            var hand = FakeHand()
            for _ in 0..<500 { let left = max(0, voice - hand.time); if hand.step(sheet, { $0.isNow = { _ in true }; $0.voiceLeft = { left } }) == nil { break } }
            #expect(abs(hand.time - voice) < voice * 0.25, "\(voice) \(hand.time)")
        }
        // The voice is done: the rest takes a few seconds, however much it is.
        var late = FakeHand()
        late.run(FakeHand.sheet((0..<20).map { line(Double($0) / 40, .red) }, said: [0], speaks: true)) { $0.trails = true }
        #expect(late.time < 6, "\(late.time)")
    }
    @Test func thePaperTurnsBeforeAnythingIsDrawnOnIt() {
        var hand = FakeHand()
        hand.run(FakeHand.sheet([line(0.1, .red), PadItem(paper: .night), line(0.2, .blue)]))
        #expect(hand.drawn.map(\.line) == [0, 2] && hand.drawn[1].begin >= hand.drawn[0].end + PageView.fade - 1e-6)
    }
    /// "Move the pond to the right and put waves on it", the waves written first: they lie on the moved pond, which comes after them.
    @Test func wavesDoNotWaitForAPondThatIsMovedBelowThemLater() throws {
        func item(_ m: [String: Any]) throws -> PadItem { try #require(PadItem.all(m).first) }
        let pond = try item(["k": "b", "p": [50, 200, 350, 500], "f": "oval", "c": "blue"]), waves = try item(["k": "scatter", "p": [600, 250, 800, 450], "n": 9, "size": 20, "f": "dash", "c": "ink"])
        var wipe = PadItem(paper: .light); (wipe.paper, wipe.erases) = (nil, [0])
        let items = [pond, waves, wipe, pond.copy(of: 0, by: CGPoint(x: 0.5, y: 0))]
        #expect(Pad.body(of: 1, in: items) == 3 && Pad.grounds(items).isEmpty)
        var hand = FakeHand()
        hand.run(FakeHand.sheet(items))
        #expect(hand.drawn.map(\.line) == [0, 1] && hand.changed == [2, 3])
    }
    /// What is deleted is wiped off with the eraser: no stick of chalk comes for it, not the black one either.
    @Test func theEraserWipesAndNoChalkComes() {
        var wipe = PadItem(paper: .light); (wipe.paper, wipe.erases) = (nil, [0])
        #expect(EraserWipes.wipes(wipe) && !EraserWipes.wipes(PadItem(paper: .night)) && !EraserWipes.wipes(line(0.1, .red)))
        var hand = PenSchedule(), sticks: [Set<String>] = []
        hand.takes(2, passed: 1)
        let sheet = FakeHand.sheet([line(0.1, .red), wipe])
        guard case .begin(1) = hand.next(sheet, PenSchedule.Moment(now: .now, isNow: { _ in false }, voiceLeft: { nil }), sticks: { sticks.append($0) }) else { Issue.record("it does not wipe"); return }
        #expect(sticks.allSatisfy(\.isEmpty) && hand.leads[1] == 0)
        // To and fro, all the way down the thing, and gone at the end.
        let box = CGRect(x: 100, y: 50, width: 80, height: 180), way = stride(from: 0.0, through: 1, by: 0.02).map { EraserWipes.at($0, in: box).at }
        #expect(way.allSatisfy { box.insetBy(dx: -0.01, dy: -0.01).contains($0) } && way.last!.y == box.maxY && way.map(\.x).max()! > 178 && EraserWipes.seen(0) == 0 && EraserWipes.seen(0.5) == 1 && EraserWipes.seen(1) == 0)
    }
    /// Whatever a line is told to wait for, even itself or one that never comes, the hand goes on.
    @Test func nothingMakesItWaitForEver() {
        let items = (0..<4).map { line(Double($0) / 10, [.red, .blue][$0 % 2]) }
        for grounds in [[0: [3], 1: [0]], [0: [0], 1: [1], 2: [2], 3: [3]], [2: [3], 3: [2]], [0: [99]]] as [[Int: Set<Int>]] {
            var sheet = FakeHand.sheet(items), hand = FakeHand()
            sheet.grounds = grounds
            hand.run(sheet, steps: 200)
            #expect(Set(hand.drawn.map(\.line)) == [0, 1, 2, 3] && hand.hand.busy.isEmpty, "\(grounds)")
        }
    }
    @Test func whatWasKnownOfALineGoesWithIt() {
        func post(_ x: Double, up: Bool, tip: Bool = false) -> PadItem { PadItem(shape: .line([CGPoint(x: x, y: up ? 0.5 : 0.1), CGPoint(x: x, y: up ? 0.1 : 0.5)], tip: tip, closed: false, smooth: false), text: "", color: .red, isQuiet: false) }
        let items = [post(0.1, up: false), post(0.15, up: false)]
        var hand = FakeHand()
        hand.run(FakeHand.sheet(items))
        // The second post is drawn from below, where the hand is.
        #expect(hand.hand.turned == [1])
        // Undone, and an arrow comes in its place that is there at once.
        hand.hand.takes(1, passed: 0)
        #expect(hand.hand.turned.isEmpty && Set(hand.hand.leads.keys) == [0] && Set(hand.hand.lasts.keys) == [0])
        hand.hand.takes(2, passed: 0)
        hand.step(FakeHand.sheet([items[0], post(0.15, up: false, tip: true)])) { $0.skipped = true }
        #expect(hand.hand.drawn == 2 && hand.hand.turned.isEmpty)
    }
}

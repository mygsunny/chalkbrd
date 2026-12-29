import Foundation
import Testing

struct KeyHoldTests {
    /// Plays keys over time: each step is how long it lasts and what is held, looked at every 1/60 s.
    private func play(_ steps: [(Double, ModifierKeys)], other at: Set<Int> = [], _ look: (ModifierKeys, Bool, Double) -> Void) {
        var now = 0.0, frame = 0
        for (length, down) in steps {
            let end = now + length
            while now < end { look(down, at.contains(frame), now); now += 1 / 60; frame += 1 }
        }
    }

    @Test func controlPressedTwiceQuickly() {
        var tap = TwiceTap(), fired = 0
        play([(0.1, []), (0.12, [.control]), (0.15, []), (0.12, [.control]), (0.3, [])]) { if tap.update([.control], down: $0, other: $1, at: $2) { fired += 1 } }
        #expect(fired == 1)
    }

    @Test func notTwiceWhenSlowHeldOrWithAnotherKey() {
        func fires(_ steps: [(Double, ModifierKeys)], other: Set<Int> = []) -> Int {
            var tap = TwiceTap(), fired = 0
            play(steps, other: other) { if tap.update([.control], down: $0, other: $1, at: $2) { fired += 1 } }
            return fired
        }
        // Too long apart.
        #expect(fires([(0.12, [.control]), (0.8, []), (0.12, [.control]), (0.3, [])]) == 0)
        // Held too long.
        #expect(fires([(0.6, [.control]), (0.1, []), (0.12, [.control]), (0.3, [])]) == 0)
        // Control and Command, as to talk.
        #expect(fires([(0.12, [.control, .command]), (0.1, []), (0.12, [.control, .command]), (0.3, [])]) == 0)
        // Control-C, Control-V.
        #expect(fires([(0.12, [.control]), (0.1, []), (0.12, [.control]), (0.3, [])], other: [3]) == 0)
        // Off.
        var tap = TwiceTap()
        let off = tap.update([], down: [.control], other: false, at: 0)
        #expect(!off)
    }

    @Test func heldKeysStartAfterAMomentAndEndWhenLetGo() {
        var held = HeldKeys(), events: [HeldKeys.Event] = []
        play([(0.1, []), (0.8, [.control, .fn]), (0.05, [.control]), (0.2, [])]) { if let e = held.update([.control, .fn], down: $0, other: $1, at: $2) { events.append(e) } }
        #expect(events == [.start, .finish])
        // A quick tap starts nothing.
        events = []
        play([(0.15, [.control, .fn]), (0.3, [])]) { if let e = held.update([.control, .fn], down: $0, other: $1, at: $2) { events.append(e) } }
        #expect(events.isEmpty)
        // A key typed with them was something else.
        events = []
        held = HeldKeys()
        play([(0.6, [.control, .fn]), (0.2, [])], other: [30]) { if let e = held.update([.control, .fn], down: $0, other: $1, at: $2) { events.append(e) } }
        #expect(events == [.start, .cancel])
    }

    @Test func titlesAndRules() {
        #expect(KeyHold(keys: [.control, .option]).title == "⌃⌥")
        #expect(KeyHold(keys: [.fn, .control], twice: true).title == "⌃fn ×2")
        #expect(KeyHold(keys: [.control]).isEnough == false)
        #expect(KeyHold(keys: [.control], twice: true).isEnough)
        #expect(KeyHold(keys: []).isOff)
        // Saved and read back.
        let data = try! JSONEncoder().encode(KeyHold(keys: [.control, .fn], twice: true))
        #expect(try! JSONDecoder().decode(KeyHold.self, from: data) == KeyHold(keys: [.control, .fn], twice: true))
    }
}

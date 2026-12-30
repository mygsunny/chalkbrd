import SwiftUI

/// What the hand of one sheet does next: which line it begins and how long that takes, what it waits for, and which sticks of chalk stay out.
/// The sheet asks again and again, and sleeps in between; there is no clock and no view in here, so that all of it can be tested.
struct PenSchedule: Equatable {
    typealias Instant = ContinuousClock.Instant
    struct Line: Identifiable { var id: Int, mark: Int, item: PadItem, pause: Double }
    /// A line being drawn: when it is done, and its colour. One at a time while it goes with the voice;
    /// when nothing is waited for, up to `PageView.most` at once, each of another colour, as the chalk has a stick of each.
    struct Busy: Equatable { var until: Instant, stroke: Int, ink: String }

    /// The lines before this one are drawn or being drawn.
    var drawn = 0
    var busy: [Busy] = []
    /// Lines begun ahead of their turn, after `drawn`, and the line begun last, which has the pen.
    var ahead: Set<Int> = []
    var latest: Int?
    /// Where each colour's stick last stopped, on the sheet; and how long each line waits for its stick to get to it.
    var lastAt: [String: CGPoint] = [:]
    var leads: [Int: Double] = [:]
    /// The lines drawn from their other end.
    var turned: Set<Int> = []
    /// How long each line takes, once it has begun.
    var lasts: [Int: Double] = [:]
    /// By when it should be finished, since another sheet waits for it.
    private var due: Instant?
    /// By when its paper has turned: a line drawn meanwhile would be seen neither on the one nor on the other.
    private var turnsUntil: Instant?
    /// By when the pen should be done once the voice is: what is left then takes a few seconds, however much it is.
    private var trailsUntil: Instant?

    /// All that is on the sheet, from when a line comes in until the next one does.
    struct Sheet {
        let lines: [Line], items: [PadItem], frames: [CGRect?], gone: [Int: Int], erasers: Set<Int>
        /// What each line waits for.
        var grounds: [Int: Set<Int>]
        /// The steps with a sentence, and whether it is spoken aloud.
        let said: Set<Int>, speaks: Bool
        var base: PaperTone?
        /// Several sticks may draw at once.
        let together: Bool
        let scale: CGFloat
        init(_ lines: [Line], frames: [CGRect?], gone: [Int: Int], from drawn: Int = 0, grounds known: [Int: Set<Int>]? = nil, said: Set<Int> = [], speaks: Bool = false, together: Bool = true, scale: CGFloat = 1) {
            (self.lines, self.frames, self.gone, self.said, self.speaks, self.together, self.scale) = (lines, frames, gone, said, speaks, together, scale)
            items = lines.map(\.item)
            erasers = Set(lines.filter { $0.item.isEraser }.map(\.id))
            grounds = known ?? Pad.grounds(items, from: drawn)
        }
        /// A line goes with the voice while what it belongs to is being said; one that is behind no longer waits for anything. Then the chalk draws it after all the others are done;
        /// otherwise as soon as its colour is free, beside up to `PageView.most` others.
        func alone(_ s: Line, _ m: Moment) -> Bool { !together || erasers.contains(s.id) || s.item.replaces != nil || speaks && said.contains(s.mark) && m.isNow(s.mark) }
    }
    /// How things stand when it is asked.
    struct Moment {
        var now: Instant
        /// All of it is to be there at once.
        var skipped = false
        var isPaused = false, isStreaming = false
        /// Another sheet waits for the pen.
        var othersWait = false
        /// The voice is done, and this is the first drawing about a new sheet.
        var trails = false, isOpening = false
        var isNow: (Int) -> Bool = { _ in false }
        var voiceLeft: () -> Double? = { nil }
    }
    enum Move: Equatable {
        /// Nothing to do before then.
        case wait(Instant)
        /// This line is drawn from now on.
        case begin(Int)
        /// Lines that are there move or change their colour, until then.
        case change(Instant)
        /// The paper is another one.
        case paper
        case done
    }

    static func lines(_ marks: [Step], pace: Double = 1) -> [Line] {
        marks.flatMap { m in zip(m.sketch, PageView.times(m, pace: pace)).map { (m.id, $0, $1) } }.enumerated().map { Line(id: $0.offset, mark: $0.element.0, item: $0.element.1, pause: $0.element.2) }
    }

    /// The sheet has this many lines now, and those before `passed` were jumped over.
    mutating func takes(_ count: Int, passed: Int) {
        // Written again from where this answer began; what was there before stays.
        drawn = min(drawn, count)
        ahead = ahead.filter { $0 > drawn && $0 < count }
        // A line that gets the number of one that is gone has nothing to do with it: an arrow would point the wrong way.
        turned = turned.filter { $0 < count }
        (leads, lasts) = (leads.filter { $0.key < count }, lasts.filter { $0.key < count })
        if passed > drawn { drawn = passed; ahead = ahead.filter { $0 > passed }; busy.removeAll { $0.stroke < passed } }
        catchUp()
        trailsUntil = nil
    }
    /// Nothing is on the sheet any more.
    mutating func wipe() { (drawn, busy, ahead, latest, lastAt, leads, lasts, turned) = (0, [], [], nil, [:], [:], [:], []) }
    mutating func skip(to count: Int) { (drawn, ahead) = (count, []) }
    private mutating func catchUp() { while ahead.remove(drawn) != nil { drawn += 1 } }

    /// The sticks that stay out: those that draw, and those with lines still to draw. One whose colour is done goes home.
    private mutating func stay(_ sheet: Sheet, _ m: Moment, _ sticks: (Set<String>) -> Void) {
        // Only lines that could begin soon: those in reach, before one that goes with the voice.
        let left = sheet.lines[min(drawn, sheet.lines.count)...].prefix(PageView.lookAhead).prefix { !sheet.alone($0, m) }.filter { !ahead.contains($0.id) }.map { PageView.key($0.item) }
        let keep = PageView.staying(busy.filter { !sheet.erasers.contains($0.stroke) }.map(\.ink), left), last = latest.flatMap { sheet.items.indices.contains($0) ? PageView.key(sheet.items[$0]) : nil }
        sticks(keep)
        // One that went home starts from the dock again.
        lastAt = lastAt.filter { keep.contains($0.key) || $0.key == last }
    }

    /// The next thing to do: it draws, waits for a moment that is still to come, or is done, whatever is on the sheet. `sticks` hears which colours stay over the sheet, whenever that is looked at.
    mutating func next(_ sheet: Sheet, _ m: Moment, sticks: (Set<String>) -> Void) -> Move {
        let lines = sheet.lines, now = m.now
        guard drawn < lines.count else {
            // The last lines are still being drawn; each stick goes home when its own is done.
            while let soonest = busy.map(\.until).min() {
                if soonest > now { return .wait(soonest) }
                busy.removeAll { $0.until <= now }
                // The next stroke of the step is on its way: the stick waits here for it, not at the dock.
                if !busy.isEmpty || !m.isStreaming { stay(sheet, m, sticks) }
            }
            return .done
        }
        if m.skipped { skip(to: lines.count); busy = []; sticks([]); return .done }
        // Paused, the line that is being drawn is finished and no other begins.
        if m.isPaused { trailsUntil = nil; return .wait(now + .milliseconds(60)) }
        if let turnsUntil, turnsUntil > now { return .wait(turnsUntil) }
        busy.removeAll { $0.until <= now }
        stay(sheet, m, sticks)
        let first = lines[drawn], last = busy.map(\.until).max()
        // Lines that are moved or recoloured are drawn already: all of them change together, without the chalk, once the lines before are done.
        let copies = lines[(drawn + 1)...].prefix { $0.item.replaces != nil }.count
        if first.item.replaces != nil || first.item.isEraser && first.item.paper == nil && copies > 0 {
            if let last { return .wait(last) }
            latest = nil
            drawn += 1 + copies
            return .change(now + .seconds(Arrives.time))
        }
        if let tone = first.item.paper {
            if let last { return .wait(last) }
            latest = nil
            if tone != Pad.paper(sheet.items, shown: { $0 < drawn }, base: sheet.base) { turnsUntil = now + .seconds(PageView.fade) }
            drawn += 1
            return .paper
        }
        let next: Line
        if sheet.alone(first, m) {
            if let last { return .wait(last) }
            // Its outline first, when that is a line of its own.
            next = sheet.grounds[first.id]?.filter { $0 > first.id && $0 < lines.count && !ahead.contains($0) }.min().map { lines[$0] } ?? first
        } else {
            // The first line whose colour is free and that is not begun yet, in this step or the ones after it that are here already,
            // up to a line that goes with the voice or wipes: a colour waits only for its own stick.
            let reach = lines[drawn...].prefix(PageView.lookAhead).prefix { !sheet.alone($0, m) }.count
            let free = PageView.next(sheet.items, reach: reach, grounds: sheet.grounds, gone: sheet.gone, drawn: drawn, ahead: ahead, busy: Set(busy.map(\.stroke)), inks: Set(busy.map(\.ink)))
            if free == nil, let soonest = busy.map(\.until).min() { return .wait(soonest) }
            // Nothing is being drawn and still every line waits: the first one goes on, or the app would hang here.
            next = free.map { lines[$0] } ?? first
        }
        begin(next, sheet, m)
        stay(sheet, m, sticks)
        return .begin(next.id)
    }

    /// How long a line takes, and from which end it is drawn.
    private mutating func begin(_ next: Line, _ sheet: Sheet, _ m: Moment) {
        let ink = PageView.key(next.item), now = m.now
        // The line waits for its stick to get to where it begins, from the dock or from its last line, so that they move together.
        let eraser = sheet.erasers.contains(next.id), turns = PageView.turns(next.item, from: lastAt[ink])
        if turns { turned.insert(next.id) } else { turned.remove(next.id) }
        let ends = PageView.ends(turns ? PageView.turned(next.item) : next.item, sheet.frames[next.id])
        let waits = m.othersWait, late = waits || sheet.speaks && !m.isNow(next.mark), undone = sheet.lines[drawn...].filter { !ahead.contains($0.id) }
        // With a voice, the hand has as long as the voice still needs: faster with much to draw, slower with little.
        let trails = !waits && m.trails
        if trails, trailsUntil == nil { trailsUntil = now + .seconds(PageView.trailing) }
        let voiceLeft = waits ? nil : m.voiceLeft() ?? (trails ? trailsUntil.map { max(0.4, now.duration(to: $0) / .seconds(1)) } : nil)
        let share = voiceLeft.map { voice in
            let real = undone.filter { $0.item.replaces == nil }, single = real.filter { sheet.alone($0, m) }, beside = real.filter { !sheet.alone($0, m) }
            let each = Dictionary(grouping: beside) { PageView.key($0.item) }.values.map { $0.reduce(0) { $0 + $1.pause + PageView.hop } }
            // Lines beside each other take as long as the colour with the most to do, or as all of them shared among the sticks.
            let work = single.reduce(0) { $0 + $1.pause + PageView.hop } + max(each.max() ?? 0, each.reduce(0, +) / Double(PageView.most))
            let share = PageView.share(of: voice, work: work)
            return trails ? min(1, max(0.3, share)) : m.isOpening ? min(1, share) : share
        }
        let lead = eraser ? 0 : PageView.lead(from: lastAt[ink], to: ends.start, scale: sheet.scale) * (share.map { max(0.35, min(1, $0)) } ?? (late ? 0.7 : 1))
        leads[next.id] = lead
        if !eraser { lastAt[ink] = ends.end }
        // Faster when it is behind the voice, and more so while another sheet waits for the pen: that one is being talked about.
        due = waits ? due ?? now + .seconds(PageView.catchUp) : nil
        let isShape = PageView.isShape(next.item), left = undone.reduce(0) { $0 + $1.pause }
        let lasting = max(PageView.seen(next.item), share.map { PageView.paced(next.pause, isShape, $0) } ?? (late ? PageView.hurried(next.pause, isShape, left: left, within: due.map { now.duration(to: $0) / .seconds(1) }) : next.pause))
        lasts[next.id] = lasting
        busy.append(Busy(until: now + .seconds(lasting + lead), stroke: next.id, ink: ink))
        latest = next.id
        if next.id == drawn { drawn += 1; catchUp() } else { ahead.insert(next.id) }
    }
}

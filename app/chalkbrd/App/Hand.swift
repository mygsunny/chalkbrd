import AppKit
import Observation

/// Drawing and pointing by hand while the microphone listens: draws with a stick of chalk, circles something or rubs it out with the eraser.
/// What was drawn and circled goes along with what is said.
@Observable final class Hand {
    /// Somebody talks, and the chalk is out.
    private(set) var isOn = false
    private(set) var tool: Tray.Tool?
    /// The microphone stays open without the keys: clicks are for the page as long as nothing is held.
    var isFree = false
    /// The line that is being drawn, in the places of the page.
    private(set) var line: HandLine?
    /// What was circled and pointed out, and stays to be seen until it is sent.
    private(set) var rings: [[CGPoint]] = []
    private(set) var ways: [[CGPoint]] = []
    /// Where the eraser went since the last words: what is asked to go is what lies there.
    private(set) var rubs: [[CGPoint]] = []
    @ObservationIgnored let tray = Tray()
    @ObservationIgnored weak var cover: HandOverlay.Cover?
    /// The chalk flew into the hand by itself, and nothing was drawn with it yet: whoever only talks is not held to it.
    @ObservationIgnored private var isGiven = false
    /// The chalk that was in the hand last, which comes again the next time. After the eraser it is the blue one.
    @ObservationIgnored var lastInk: () -> HandInk = { .blue }
    @ObservationIgnored var keepInk: (HandInk) -> Void = { _ in }
    /// There is no bare pointer: a chalk flies to it at once, or what was in the hand before the tray was away for a moment.
    func pickUp() {
        let was = tool, now = was ?? .chalk(lastInk())
        tray.take(now, slowly: true)
        // The keys were pressed again before the chalk was home: the tray holds it still and tells of nothing.
        if tool != now { tool = now }
        isGiven = was == nil
    }
    @ObservationIgnored unowned let center: BoardCenter
    @ObservationIgnored var mode: () -> HandMode = { .reference }
    /// Where the three ways to go on are in the window, for a click with the keys held.
    @ObservationIgnored var modes: [HandMode: CGRect] = [:]
    /// Where the bar with its buttons is, while it is seen: clicks there are for it.
    @ObservationIgnored var bar = CGRect.zero
    var showsBar = false
    @ObservationIgnored var choose: (HandMode) -> Void = { _ in }
    /// Where the page is in the window, from its top left corner.
    @ObservationIgnored var frame = CGRect.zero
    /// Of everything drawn since the last words: what goes along with the next, by the lines as they were drawn.
    @ObservationIgnored private var fresh: [UUID] = []
    @ObservationIgnored private var before: [UUID] = []
    /// What was shown until the keys were let go, or the page was turned: it waits for its words, one after the other.
    struct Closing: Equatable { var id = UUID(), spot: Spot?, chalk: HandInk? }
    @ObservationIgnored private(set) var closings: [Closing] = []
    /// The page all of it lies on.
    private(set) var page: UUID?
    /// The chalk is away for a moment, as while another app is in front.
    var isHidden = false { didSet { if isHidden, isHidden != oldValue { release(); path = [] } } }
    /// Where the pointer was last, for "put a cat here" without a mark.
    @ObservationIgnored private var at: CGPoint?
    @ObservationIgnored private var path: [CGPoint] = []
    @ObservationIgnored private var pressed: [CGPoint] = []
    @ObservationIgnored private(set) var isPressing = false
    /// When something was drawn, rubbed or circled last, and when a line was drawn, by the clock of the system.
    @ObservationIgnored private var touchedAt: Double?
    @ObservationIgnored private var drewAt = -1000.0
    @ObservationIgnored var clock: () -> Double = { ProcessInfo.processInfo.systemUptime }
    var lastTouch: Double? { isPressing ? clock() : touchedAt }
    /// Something is pointed at or drawn, the first since the last words.
    @ObservationIgnored var onFirst: () -> Void = {}

    init(_ center: BoardCenter) {
        self.center = center
        tray.overBoard = { [unowned self] p in cover.flatMap { c in c.place(onScreen: p).map(c.bounds.contains) } == true }
        tray.onThrough = { [unowned self] kind, p in
            guard let at = cover?.place(onScreen: p) else { return }
            switch kind { case .down: press(at); case .drag: drag(at); case .up: release() }
        }
        tray.onHeld = { [unowned self] in tool = $0; isGiven = false; path = []; pressed = [] }
    }

    func begin() {
        guard !isOn else { return }
        (isOn, isHidden, tool, line, rings, ways, rubs, path, pressed, isPressing, at) = (true, false, nil, nil, [], [], [], [], [], false, nil)
        if page != center.pageID { before = [] } else { before = Array((before + fresh).suffix(200)) }
        (page, fresh) = (center.pageID, [])
        sheets = [:]
    }
    /// What is drawn from one press of the keys to its end lies on a layer of its own, and each colour on another: colours tell one thing from another.
    @ObservationIgnored private var sheets: [HandInk: UUID] = [:]
    /// The keys are let go: what there is by now belongs to what was said.
    func lift() {
        guard isOn else { return }
        release()
        closings.append(Closing(spot: gathered(), chalk: chalk))
        moved()
        end()
    }
    func end() {
        guard isOn else { return }
        release()
        switch tool { case .chalk(let ink): keepInk(ink); case .eraser: keepInk(.blue); case nil: break }
        (isOn, isHidden, line, path) = (false, false, nil, [])
        // The ring stays until the words are there.
        if closings.isEmpty { (rings, ways, rubs) = ([], [], []) }
    }
    private func moved() { before = Array((before + fresh).suffix(200)); fresh = [] }
    /// The page was turned while the chalk is out: what was shown on the one before stays with it.
    private func follow() {
        guard isOn, page != center.pageID else { return }
        if isPressing { (isPressing, line, pressed) = (false, nil, []) }
        if let spot = gathered(marksOnly: true) { closings.append(Closing(spot: spot, chalk: chalk)) }
        (page, rings, ways, rubs, path, fresh, before, at) = (center.pageID, [], [], [], [], [], [], nil)
    }
    /// What goes along with these words, once.
    func take(_ words: String) -> Spot? {
        follow()
        if !closings.isEmpty {
            let first = closings.removeFirst(), spot = first.spot
            if closings.isEmpty, !isOn { (rings, ways, rubs) = ([], [], []) }
            return words.isEmpty ? spoken(spot) : meant(spot, words, first.chalk) ?? earlier(words, first.chalk)
        }
        guard isOn, !isPressing else { return earlier(words, chalk) }
        if words.isEmpty {
            // Nothing was said: a drawing speaks for itself, and what is circled with the eraser goes.
            guard var spot = gathered(marksOnly: true) else { return nil }
            spot.lines.removeAll { !fresh.contains($0.root) }
            (rings, path) = ([], [])
            moved()
            return spoken(spot)
        }
        guard let spot = meant(gathered(), words, chalk) else { rubs = []; return earlier(words, chalk) }
        (rings, ways, rubs, path) = ([], [], [], [])
        moved()
        return spot
    }
    /// The eraser that only corrected a line is no word about anything: it counts when something is to go.
    private func meant(_ spot: Spot?, _ words: String, _ chalk: HandInk?) -> Spot? {
        guard HandShape.asksAway(words) else {
            var plain = spot
            plain?.rubs = []
            // A dot that was made by chance is no drawing to be followed: it only says where, whichever chalk it was.
            if let lines = plain?.lines, !lines.isEmpty, lines.allSatisfy({ HandShape.length($0.points) < 0.03 }) { plain?.mode = .generate }
            return plain?.isEmpty == false ? plain : nil
        }
        // Also when nothing was drawn or circled with it: "delete the tree" means no tree while a chalk is in the hand.
        var out = spot ?? Spot(mode: mode(), page: page)
        out.chalk = chalk
        return out.isEmpty && chalk == nil ? nil : out
    }
    private var chalk: HandInk? { if case .chalk(let ink) = tool, !isGiven || !fresh.isEmpty { ink } else { nil } }
    /// What becomes of a drawing to which nothing was said, and of what the eraser went round.
    private func spoken(_ spot: Spot?) -> Spot? {
        guard var spot else { return nil }
        // A dot or a dash is no drawing yet.
        spot.lines.removeAll { mode() == .asIs && $0.ink != .rainbow }
        if !spot.lines.contains(where: { $0.points.count > 2 || HandShape.length($0.points) > 0.05 }) { spot.lines = [] }
        (spot.ways, spot.rubs) = ([], [])
        return spot.isEmpty ? nil : spot
    }
    /// Said a moment later, of what was drawn before: "it jumps".
    /// With the pointer everything said is a request like any other, "add a sun": unless the words name the drawing itself.
    private func earlier(_ words: String, _ chalk: HandInk?) -> Spot? {
        guard !words.isEmpty, center.pageID == page else { return nil }
        let all = Set(before + fresh), left = (center.page.ink ?? []).filter { all.contains($0.root) }
        guard clock() - drewAt < 20 && (chalk != nil || HandShape.asksAway(words)) ? HandShape.meansDrawing(words) : HandShape.namesDrawing(words) else { return nil }
        // "Delete it": what was drawn last, in the colour of that chalk.
        let meant = HandShape.asksAway(words) ? left.filter { $0.ink == left.last?.ink } : left
        guard !meant.isEmpty else { return nil }
        var spot = Spot(lines: meant, mode: mode(), page: page)
        spot.isEarlier = true
        return spot
    }
    /// The words are over: what still waited for them does so no longer.
    func forget(_ id: UUID?) { if let id, let i = closings.firstIndex(where: { $0.id == id }) { closings.remove(at: i) }; if closings.isEmpty, !isOn { (rings, ways, rubs) = ([], [], []) } }
    private var hasFresh: Bool { (center.board[page ?? UUID()]?.ink ?? []).contains { fresh.contains($0.root) } }
    /// Something was pointed at or drawn since the last words.
    var hasMarks: Bool { follow(); return isOn && !isPressing && (!closings.isEmpty || !rings.isEmpty || !ways.isEmpty || !rubs.isEmpty || hasFresh) }
    /// Drawn a while ago, the hand rests, and nothing was said to it.
    var isSilent: Bool { follow(); return isOn && !isPressing && (!closings.isEmpty || hasFresh || !rings.isEmpty || clock() - wentAt > 4 && HandShape.openRing(path) != nil) && clock() - (touchedAt ?? 0) > 4 }
    /// In the middle of a line, or between two of them: words that come now belong to it.
    var isDrawing: Bool { isOn && (isPressing || clock() - drewAt < 1) }

    private func gathered(marksOnly: Bool = false) -> Spot? {
        let ink = center.board[page ?? center.pageID]?.ink ?? []
        // Most of the way round something is a ring as well, also when its ends do not meet.
        if tool == .eraser, rings.isEmpty, rubs.isEmpty, let open = HandShape.openRing(path) { path = []; circle(open.map(onPage)) }
        // What was drawn now, and what was drawn earlier and is circled now.
        var spot = Spot(rings: rings, ways: ways, lines: ink.filter { l in fresh.contains(l.root) || rings.contains { r in l.points.count { HandShape.holds(r, $0, within: reach) } * 2 > l.points.count } }, rubs: rubs, mode: mode(), page: page)
        spot.reach = reach
        // The rainbow in the hand, and nothing drawn with it: what is asked for goes where the pointer is.
        if !marksOnly, tool == .chalk(.rainbow), !spot.lines.contains(where: { $0.ink == .rainbow }), rings.isEmpty, let at { spot.lines.append(HandLine(ink: .rainbow, points: [at, CGPoint(x: at.x + 0.002, y: at.y)])) }
        return spot.isEmpty ? nil : spot
    }
    /// When the eraser moved last without being pressed.
    @ObservationIgnored private var wentAt = 0.0
    private var reach: Double { HandShape.reach / max(1, frame.width) }
    private func touch() { if !hasMarks { onFirst() }; touchedAt = clock() }

    // MARK: The pointer, in the window from its top left corner

    private func onPage(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - frame.minX) / max(1, frame.width), y: (p.y - frame.minY) / max(1, frame.width)) }
    private func isThere(_ p: CGPoint) -> Bool { p.x > -0.01 && p.x < 1.01 && p.y > -0.01 && p.y < Pad.height + 0.01 }
    /// The eraser moves over the page without being pressed: when its way closes a ring, that is what is meant. The bare pointer points at nothing.
    func move(to p: CGPoint) {
        guard isOn, !isHidden else { return }
        follow()
        let q = onPage(p)
        if isThere(q) { at = q }
        guard tool == .eraser, !isPressing else { path = []; return }
        if let last = path.last, hypot(p.x - last.x, p.y - last.y) < 1.5 { return }
        path.append(p)
        wentAt = clock()
        if path.count > 1200 { path.removeFirst(path.count - 1200) }
        guard let ring = HandShape.ring(path) else { return }
        path = [p]
        circle(ring.map(onPage))
    }
    private func circle(_ ring: [CGPoint]) {
        let ring = HandShape.simple(ring), box = HandLine(ink: .gray, points: ring).box
        guard box.intersects(CGRect(x: 0, y: 0, width: 1, height: Pad.height)) else { return }
        touch()
        // Round the same thing once more: only the new one stays.
        rings.removeAll { let b = HandLine(ink: .gray, points: $0).box, i = b.intersection(box); return !i.isNull && i.width * i.height > 0.6 * min(b.width * b.height, box.width * box.height) }
        rings.append(ring)
    }
    func press(_ p: CGPoint) {
        guard isOn, !isHidden else { return }
        follow()
        center.stopReading()
        if tool != nil { touch() }
        guard tool != nil else { return }
        (isPressing, pressed, path) = (true, [p], [])
        switch tool {
        case .chalk(let ink): line = HandLine(ink: ink, points: [onPage(p)])
        case .eraser: center.beginRubbing(); rub(p, p)
        case nil: break
        }
    }
    func drag(_ p: CGPoint) {
        guard isPressing, let last = pressed.last, hypot(p.x - last.x, p.y - last.y) > 1 else { return }
        pressed.append(p)
        switch tool {
        case .chalk: line?.points.append(onPage(p))
        case .eraser: rub(last, p)
        case nil: break
        }
    }
    func release() {
        guard isPressing else { return }
        isPressing = false
        touchedAt = clock()
        switch tool {
        case .chalk(let ink):
            guard var new = line else { break }
            line = nil
            if new.points.count == 1 { new.points.append(CGPoint(x: new.points[0].x + 0.002, y: new.points[0].y)) }
            // Nothing that lies beside the page.
            guard new.points.contains(where: isThere) else { break }
            new.points = HandShape.simple(new.points, within: 0.0009).map { CGPoint(x: min(1, max(0, $0.x)), y: min(Pad.height, max(0, $0.y))) }
            new.ink = ink
            new.sheet = sheets[ink, default: UUID()]
            sheets[ink] = new.sheet
            fresh.append(new.id)
            center.draw(new)
            drewAt = clock()
        case .eraser:
            center.endRubbing()
            // Pressed as well a ring is a ring.
            if let ring = HandShape.isRing(pressed) ? pressed : HandShape.openRing(pressed) { circle(ring.map(onPage)) } else { rubs.append(HandShape.simple(pressed.map(onPage), within: 0.003)) }
        case nil: break
        }
        pressed = []
    }
    private func rub(_ a: CGPoint, _ b: CGPoint) {
        let long = Tray.length(tray.shown) / max(1, frame.width), half = CGSize(width: long / 2 + reach, height: max(0.012, long * Tray.eraserShape / 2) + reach), from = onPage(a), to = onPage(b)
        center.rub(from: from, to: to, half: half)
    }
    #if DEBUG
    /// The path is what the pointer did, for tests.
    var told: String { "on \(isOn) tool \(String(describing: tool)) rings \(rings.count) ways \(ways.count) ink \((center.page.ink ?? []).map { "\($0.ink.rawValue) \($0.points.count)" }) closings \(closings.count)" }
    #endif
}

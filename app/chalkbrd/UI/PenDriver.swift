import SwiftUI

/// Takes the sticks of chalk along the lines of a sheet while these are drawn, by a clock of its own that runs just as each line does. The lines themselves are animated by
/// SwiftUI, which does not say reliably how far they are: with several at once the chalk only pointed at where a line would begin, and the line then came without it.
final class PenDriver {
    enum Part { case pen, beside, none }
    /// A line while it is drawn: since when, how long it waits for its stick and how long it takes, and where on the sheet it is by then.
    private struct Run { var start: Double, delay: Double, seconds: Double, isEven: Bool, ink: LessonColor?, tone: ChalkTone }
    private struct Place { var tip: (Double) -> CGPoint?, frame: CGRect, scale: CGFloat }
    private var runs: [Int: Run] = [:], places: [Int: Place] = [:]
    private var holder: Int?, beside: Set<Int> = [], timer: Timer?
    weak var pen: PenHand?
    /// Hears the same as the pen, for tests.
    var onTip: ((Int, Part, CGPoint, Double) -> Void)?
    var clock: () -> Double = { CACurrentMediaTime() }
    /// The way a line gets faster and slower. Writing goes evenly.
    static let start = UnitPoint(x: 0.3, y: 0.15), end = UnitPoint(x: 0.65, y: 0.95)
    private static let curve = UnitCurve.bezier(startControlPoint: start, endControlPoint: end)

    /// One line has the pen, and others are drawn beside it by the sticks of their own colours.
    func now(_ holder: Int?, beside: Set<Int>) { (self.holder, self.beside) = (holder, beside) }
    func part(_ line: Int) -> Part { line == holder ? .pen : beside.contains(line) ? .beside : .none }
    func begin(_ line: Int, delay: Double, seconds: Double, isEven: Bool, ink: LessonColor?, tone: ChalkTone) {
        runs[line] = Run(start: clock(), delay: delay, seconds: max(0.01, seconds), isEven: isEven, ink: ink, tone: tone)
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1 / 120, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.step() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        step()
    }
    /// Where the line is in the window. `tip`: from how far it is to where its end is then.
    func place(_ line: Int, _ frame: CGRect, scale: CGFloat, tip: @escaping (Double) -> CGPoint?) { places[line] = Place(tip: tip, frame: frame, scale: scale) }
    func forget(_ line: Int) { (runs[line], places[line]) = (nil, nil) }
    /// How far a line is now, from 0 to 1. Before its stick has got there it is at its beginning.
    private func far(_ r: Run, _ now: Double) -> Double { let t = min(1, max(0, (now - r.start - r.delay) / r.seconds)); return r.isEven ? t : Self.curve.value(at: t) }
    func step() {
        let now = clock()
        for (line, r) in runs {
            let drawn = far(r, now)
            if let p = places[line], let at = p.tip(drawn) {
                let to = CGPoint(x: p.frame.minX + at.x * p.scale, y: p.frame.minY + at.y * p.scale)
                onTip?(line, part(line), to, drawn)
                if let pen { switch part(line) { case .pen: pen.move(to: to, at: drawn, ink: r.ink, tone: r.tone); case .beside: pen.along(to, ink: r.ink, tone: r.tone); case .none: break } }
                #if DEBUG
                if Self.tells { Log.line("tip \(line) \(String(format: "%.3f", drawn)) \(part(line)) \(r.ink?.rawValue ?? "ink")") }
                #endif
            }
            // Done, it rests where it stopped until it has another line or the drawing is finished.
            if now >= r.start + r.delay + r.seconds { runs[line] = nil }
        }
        if runs.isEmpty { timer?.invalidate(); timer = nil }
    }
    #if DEBUG
    static let tells = ProcessInfo.processInfo.environment["CHALK_TIPS"] != nil
    #endif
}

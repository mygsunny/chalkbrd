import AppKit
import SwiftUI

/// Where the pen of a page reports to: the marker or the chalk.
final class PenHooks {
    var isOn: () -> Bool = { false }
    var onPen: (NSPoint?, LessonColor?) -> Void = { _, _ in }
    var onPenAlong: (NSPoint?, LessonColor?) -> Void = { _, _ in }
    var onPenTone: (ChalkTone) -> Void = { _ in }
    /// The colours that draw at the same time, and whether several may.
    var onTogether: (Set<String>) -> Void = { _ in }
    var drawsTogether: () -> Bool = { false }
}

/// Tells the marker where the line that is being drawn has got to. One for each window that is drawn in.
final class PenHand {
    private weak var window: NSWindow?
    private let hooks: PenHooks
    /// The last of them that drew something holds the pen.
    private static weak var holder: PenHand?
    private var last: CGPoint?
    /// When this one last drew further, and how far it had got. Its sheet being dragged or its page scrolled is not drawing.
    private var movedAt = Date.distantPast, progress: Double?
    init(_ window: NSWindow, _ hooks: PenHooks) {
        (self.window, self.hooks) = (window, hooks)
        // The pen rests on the sheet, also when that is dragged.
        NotificationCenter.default.addObserver(self, selector: #selector(moved), name: NSWindow.didMoveNotification, object: window)
        NotificationCenter.default.addObserver(self, selector: #selector(moved), name: NSWindow.didResizeNotification, object: window)
    }
    @objc private func moved(_ note: Notification) { if Self.holder === self, let last { move(to: last, at: progress, ink: lastInk) } }
    private var lastInk: LessonColor?
    /// The chalk or the marker goes along. While it is away, such as in the hand of whoever draws, the lines draw themselves.
    var isMarker: Bool { hooks.isOn() }
    /// In the window, from its upper left corner. `drawn` is how far the drawing has got: only that going on counts as drawing.
    func move(to p: CGPoint, at drawn: Double? = nil, ink: LessonColor? = nil, tone: ChalkTone? = nil) {
        guard let window, window.isVisible, p.x.isFinite, p.y.isFinite else { return }
        // Two drawings at the same moment, such as one on the screen and one on the notepad: the pen stays with the one that has it until
        // that one pauses, instead of flying between them at every frame.
        guard Self.holder === self || Self.mayTake(heldFor: Self.holder.map { Date.now.timeIntervalSince($0.movedAt) }) else {
            return
        }
        Self.holder = self
        if drawn == nil || drawn != progress { (movedAt, progress) = (.now, drawn) }
        (last, lastInk) = (p, ink)
        if ink == nil, let tone { hooks.onPenTone(tone) }
        hooks.onPen(Self.onScreen(p, Self.room(window)), ink)
    }
    /// Several colours may draw at the same time: there is a stick of each.
    var mayDrawTogether: Bool { isMarker && hooks.drawsTogether() }
    /// A line of another colour that is drawn at the same time as the pen's, to the stick of that colour; nil sends it home.
    func along(_ p: CGPoint?, ink: LessonColor?, tone: ChalkTone? = nil) {
        guard let window else { return }
        if ink == nil, p != nil, let tone { hooks.onPenTone(tone) }
        hooks.onPenAlong(p.flatMap { window.isVisible && $0.x.isFinite && $0.y.isFinite ? Self.onScreen($0, Self.room(window)) : nil }, ink)
    }
    /// The colours drawing at the same time now on this one's sheet. Sheets draw at the same time too: the chalk keeps out the colours of all of them.
    func together(_ inks: Set<String>) {
        Self.sets[ObjectIdentifier(self)] = inks.isEmpty ? nil : inks
        hooks.onTogether(Self.sets.values.reduce(into: Set()) { $0.formUnion($1) })
    }
    /// Its window is gone, and so are its colours: a stick would wait for a sheet nobody sees.
    isolated deinit { if Self.sets[ObjectIdentifier(self)] != nil { together([]) } }
    private static var sets: [ObjectIdentifier: Set<String>] = [:]
    func lift() {
        guard Self.holder === self else { return }
        Self.holder = nil
        (last, progress) = (nil, nil)
        hooks.onPen(nil, nil)
    }
    /// Another drawing may take the pen when nobody holds it, or when the one holding it has not moved it for a moment.
    static func mayTake(heldFor idle: Double?) -> Bool { idle.map { $0 >= pause } ?? true }
    static let pause = 0.35
    /// What is drawn in lies below the title bar.
    private static func room(_ w: NSWindow) -> NSRect { w.contentView.map { w.convertToScreen($0.convert($0.bounds, to: nil)) } ?? w.frame }
    static func onScreen(_ p: CGPoint, _ window: NSRect) -> NSPoint { NSPoint(x: window.minX + p.x, y: window.maxY - p.y) }
}
extension EnvironmentValues { @Entry var pen: PenHand? }

/// How far the part of a drawing that lies between two moments has got.
nonisolated func share(_ drawn: Double, _ from: Double, _ to: Double) -> Double { min(1, max(0, (drawn - from) / max(0.001, to - from))) }

/// Letters that appear one after the other, the newest still pale, as if they were written.
struct Written: TextRenderer {
    var drawn: Double, after = 0.0, until = 1.0
    /// Drawn around the letters in the colour of the paper instead, this far: words stay readable where a line runs behind them.
    var halo: CGFloat = 0
    var animatableData: Double { get { drawn } set { drawn = newValue } }
    /// Some Chinese handwriting stands out far above and below its line. None at the sides, which would move centred text.
    var displayPadding: EdgeInsets { EdgeInsets(top: 24, leading: 0, bottom: 24, trailing: 0) }
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let glyphs = layout.flatMap { $0.flatMap { $0 } }, front = share(drawn, after, until) * Double(glyphs.count + Self.pale)
        for (i, glyph) in glyphs.enumerated() {
            let ink = min(1, max(0, (front - Double(i)) / Double(Self.pale)))
            guard ink > 0 else { break }
            var c = context
            c.opacity = ink
            guard halo > 0 else { c.draw(glyph); continue }
            // So many that its edge is round, and no row of bumps.
            for a in 0..<20 { let turn = Double(a) * .pi / 10; var around = c; around.translateBy(x: cos(turn) * halo, y: sin(turn) * halo); around.draw(glyph) }
        }
    }
    static let pale = 2

    /// Where the letters are, in the order they are written.
    static func places(_ layouts: Text.LayoutKey.Value, _ g: GeometryProxy) -> [CGRect] {
        layouts.flatMap { l in
            let o = g[l.origin]
            return l.layout.flatMap { line in line.flatMap { run in run.map { let b = $0.typographicBounds; return CGRect(x: o.x + b.origin.x, y: o.y + b.origin.y - b.ascent * 0.72, width: b.width, height: b.ascent * 0.72) } } }
        }
    }
    /// The hand goes up and down a little within every letter. `part` runs from 0 to 1 over all of them.
    static func tip(_ letters: [CGRect], _ part: Double) -> CGPoint? {
        guard !letters.isEmpty else { return nil }
        let at = min(1, max(0, part)) * Double(letters.count), i = min(letters.count - 1, Int(at)), r = letters[i], f = at - Double(i)
        // A Chinese character is as wide as it is high and takes more strokes.
        let strokes = r.width > r.height ? 2.0 : 1, rest = part >= 1
        return CGPoint(x: r.minX + r.width * f, y: r.maxY - (rest ? 0 : r.height * 0.32 * (0.5 - 0.5 * cos(2 * .pi * f * strokes))))
    }
}

/// The pen at the place where the drawing has got to. It sees every step of the animation, because it is animated along with it.
struct Nib: View, @MainActor Animatable {
    var drawn: Double
    /// The colour that is drawn with, for the chalk of that colour. Nil is the ink of the writing.
    var ink: LessonColor? = nil
    /// What it looks like without a colour.
    var tone = ChalkTone.black
    /// Asked at the moment itself: a drawing that fades away is still animated, but the pen is elsewhere by then.
    var mayReport: () -> Bool = { true }
    /// One of the lines drawn at the same time as the pen's, by the stick of its own colour.
    var along = false
    let path: (Double) -> CGPoint?
    var animatableData: Double { get { drawn } set { drawn = newValue } }
    @Environment(\.pen) private var pen
    var body: some View {
        if along {
            if let pen, pen.isMarker, let p = path(drawn) {
                // Done, it rests where it stopped until it has another line or the drawing is finished.
                Color.clear.frame(width: 1, height: 1).onGeometryChange(for: CGPoint.self) { let f = $0.frame(in: .global); return CGPoint(x: f.midX, y: f.midY) } action: { pen.along($0, ink: ink, tone: tone) }
                    .position(p)
            }
        } else if let p = path(drawn) {
            ZStack {
                if let pen, pen.isMarker {
                    Color.clear.frame(width: 1, height: 1).onGeometryChange(for: CGPoint.self) { let f = $0.frame(in: .global); return CGPoint(x: f.midX, y: f.midY) } action: { if mayReport() { pen.move(to: $0, at: drawn, ink: ink, tone: tone) } }
                }
            }.position(p)
        }
    }
}


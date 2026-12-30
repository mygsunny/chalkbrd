import SwiftUI

/// The eraser goes to and fro over a thing that is taken away, and is gone again when it is done.
struct EraserWipes: View, @MainActor Equatable {
    /// What it wipes off, in points of the layout.
    let box: CGRect, k: CGFloat, seconds: Double
    @State private var done = 0.0
    static let time = 1.5
    /// Something goes for good; the paper is only turned, and what is moved or recoloured is not wiped.
    static func wipes(_ item: PadItem) -> Bool { item.isEraser && item.paper == nil && item.erases?.isEmpty == false }
    static func == (a: Self, b: Self) -> Bool { a.box == b.box && a.k == b.k }
    var body: some View {
        Wiping(box: box, k: k, done: done).onAppear { withAnimation(.linear(duration: max(0.4, seconds))) { done = 1 } }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
    /// Its way in rows, one below the other, with soft turns at their ends, and which way it is pushed.
    static func at(_ part: Double, in box: CGRect) -> (at: CGPoint, push: Double) {
        let rows = 2 * max(2, min(5, (box.height / 60).rounded())), t = min(1, max(0, part)) * rows * .pi
        return (CGPoint(x: box.midX - box.width / 2 * cos(t), y: box.minY + box.height * min(1, max(0, part))), sin(t))
    }
    /// It comes, and goes, while it moves.
    static func seen(_ done: Double) -> Double { min(1, min(done / 0.1, (1 - done) / 0.14)) }

    private struct Wiping: View, @MainActor Animatable {
        let box: CGRect, k: CGFloat
        var done: Double
        var animatableData: Double { get { done } set { done = newValue } }
        var body: some View {
            let p = EraserWipes.at(done, in: box), long = Pad.wide * 0.085 * k, high = long * 161 / 600
            // The felt clings to the paper and lags behind.
            ZStack {
                Image("eraser-felt").resizable().interpolation(.high).frame(width: long, height: high).offset(x: -p.push * high * 0.24, y: high * 0.1)
                Image("eraser").resizable().interpolation(.high).frame(width: long, height: high)
            }.shadow(color: .black.opacity(0.3), radius: 3 * k, y: 2 * k).rotationEffect(.degrees(-14)).position(x: p.at.x * k, y: p.at.y * k).opacity(max(0, EraserWipes.seen(done)))
        }
    }
}

import SwiftUI

/// Feels the pointer rest at the left or right edge, and is nothing for clicks: they reach the page below.
struct EdgeSense: NSViewRepresentable {
    /// How wide the strip is that slides in here.
    let strip: CGFloat, isLeft: Bool, isOpen: Bool, change: (Bool) -> Void
    func makeNSView(context: Context) -> Feeler { Feeler() }
    func updateNSView(_ v: Feeler, context: Context) { (v.strip, v.isLeft, v.isOpen, v.change) = (strip, isLeft, isOpen, change) }

    final class Feeler: NSView {
        var strip: CGFloat = 0, isLeft = true, isOpen = false, change: (Bool) -> Void = { _ in }
        override init(frame: NSRect) {
            super.init(frame: frame)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self))
        }
        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func mouseEntered(with e: NSEvent) { change(true) }
        // Further in over the strip that has come: from there on the strip itself notices when the pointer leaves.
        override func mouseExited(with e: NSEvent) { if !isOpen || !Self.isOver(e.locationInWindow, strip: strip, isLeft: isLeft, in: window?.frame.size ?? .zero) { change(false) } }
        static func isOver(_ at: CGPoint, strip: CGFloat, isLeft: Bool, in size: CGSize) -> Bool {
            let x = isLeft ? at.x : size.width - at.x
            return x > 0 && x < strip && at.y > 0 && at.y < size.height
        }
    }
}

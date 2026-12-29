import AppKit

/// A borderless window that follows the mouse when it is pressed anywhere on it and moved a little, also where what it shows takes the click.
/// A click that does not move still reaches what it lands on; typing in a text field and selecting its text stay as they were.
class HandMovedPanel: NSPanel {
    /// Put somewhere by hand: the app leaves it there.
    var dragged = false
    /// Where the press began, on the screen, and where the window was then.
    private var press: (mouse: NSPoint, origin: NSPoint)?
    private(set) var isMoving = false
    static let slack: CGFloat = 4
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            isMoving = false
            press = types(at: event.locationInWindow) ? nil : (onScreen(event), frame.origin)
        case .leftMouseDragged:
            guard let press else { break }
            let now = onScreen(event), dx = now.x - press.mouse.x, dy = now.y - press.mouse.y
            if !isMoving, hypot(dx, dy) > Self.slack { isMoving = true; dragged = true }
            if isMoving { setFrameOrigin(NSPoint(x: press.origin.x + dx, y: press.origin.y + dy)); return }
        case .leftMouseUp:
            press = nil
            if isMoving {
                isMoving = false
                // What was pressed lets go far away, so a button that was held while the window moved is not pressed by it.
                if let away = NSEvent.mouseEvent(with: .leftMouseUp, location: NSPoint(x: -10_000, y: -10_000), modifierFlags: event.modifierFlags, timestamp: event.timestamp,
                                                 windowNumber: windowNumber, context: nil, eventNumber: event.eventNumber, clickCount: event.clickCount, pressure: 0) { super.sendEvent(away) }
                return
            }
        default: break
        }
        super.sendEvent(event)
    }
    /// Where the mouse was on the screen when it moved. Not from its place in the window, which may have moved since the event was made.
    private func onScreen(_ event: NSEvent) -> NSPoint {
        guard let at = event.cgEvent?.location, let top = NSScreen.screens.first?.frame.maxY else { return convertPoint(toScreen: event.locationInWindow) }
        return NSPoint(x: at.x, y: top - at.y)
    }
    /// Text that is typed in or selected takes the drag.
    private func types(at point: NSPoint) -> Bool {
        guard let view = contentView, let hit = view.hitTest(view.superview?.convert(point, from: nil) ?? point) else { return false }
        return hit is NSText || hit is NSTextField || hit.enclosingScrollView?.documentView is NSText
    }
}

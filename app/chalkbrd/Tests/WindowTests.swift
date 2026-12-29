import AppKit
import Testing

@Suite struct WindowTests {
    @Test func theSidesFeelThePointerAndLetClicksThrough() throws {
        let v = EdgeSense.Feeler(frame: NSRect(x: 0, y: 0, width: PageStrip.edge, height: 500)); var told: [Bool] = []
        (v.strip, v.change) = (PageStrip.width, { told.append($0) })
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 500), styleMask: [.borderless], backing: .buffered, defer: true); w.isReleasedWhenClosed = false; w.contentView?.addSubview(v)
        #expect(PageStrip.edge == 28 && v.trackingAreas.count == 1 && v.hitTest(NSPoint(x: 10, y: 100)) == nil)
        func e(_ kind: NSEvent.EventType, _ x: CGFloat) throws -> NSEvent { try #require(NSEvent.enterExitEvent(with: kind, location: NSPoint(x: x, y: 100), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)) }
        v.mouseEntered(with: try e(.mouseEntered, 10)); v.mouseExited(with: try e(.mouseExited, 40))
        #expect(told == [true, false], "only passed by: nothing opens")
        v.isOpen = true; v.mouseExited(with: try e(.mouseExited, 40)); #expect(told == [true, false], "on over the open strip: it stays")
        v.mouseExited(with: try e(.mouseExited, -3)); #expect(told == [true, false, false], "out of the window")
        #expect(EdgeSense.Feeler.isOver(CGPoint(x: 760, y: 9), strip: 236, isLeft: false, in: CGSize(width: 800, height: 500)) && !EdgeSense.Feeler.isOver(CGPoint(x: 803, y: 9), strip: 236, isLeft: false, in: CGSize(width: 800, height: 500)))
    }

    /// White strips were seen beside a page, as the window was a little wider than it.
    @Test func theWindowHasTheShapeOfAPage() {
        let room = NSRect(x: 0, y: 0, width: 1512, height: 945)
        for f in [NSRect(x: 100, y: 60, width: 1306, height: 804), NSRect(x: 0, y: 0, width: 3000, height: 400), NSRect(x: 1400, y: 900, width: 900, height: 900)] {
            let s = BoardWindowController.shaped(f, in: room)
            #expect(abs(s.width * Pad.height - s.height) <= 0.51 && room.contains(s) && s.width >= BoardWindowController.least.width, "\(s)")
        }
        #expect(BoardWindowController.shaped(NSRect(x: 100, y: 60, width: 1306, height: 804), in: room).width == 1306)
        #expect(BoardView.wide(CGSize(width: 1728, height: 1000)) == 1600 && BoardView.wide(CGSize(width: 3440, height: 1440)) == 2304)
    }
    /// Hidden while one draws, there when the pointer is at the upper edge, and not gone at the first slip.
    @Test func theBarComesWithThePointer() async throws {
        #expect(WindowBar.isWanted(at: 5, isShown: false) && !WindowBar.isWanted(at: 35, isShown: false) && WindowBar.isWanted(at: 35, isShown: true) && !WindowBar.isWanted(at: 60, isShown: true) && !WindowBar.isWanted(at: nil, isShown: true))
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 500), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true), b = WindowBar(w)
        w.isReleasedWhenClosed = false
        #expect(!b.isShown && w.styleMask.contains(.fullSizeContentView) && (b.alpha == 0 || b.isAlways) && w.standardWindowButton(.closeButton) != nil)
        // By these names macOS tells of the pointer: under others nobody would ever hear of it.
        #expect([#selector(NSResponder.mouseMoved(with:)), #selector(NSResponder.mouseEntered(with:)), #selector(NSResponder.mouseExited(with:))].allSatisfy(b.responds))
        b.pointer(at: 4); #expect(b.isShown)
        b.pointer(at: 200); b.pointer(at: 10); try await Task.sleep(for: .milliseconds(600)); #expect(b.isShown)
        b.pointer(at: nil); #expect(b.isShown); try await Task.sleep(for: .milliseconds(700)); #expect(!b.isShown)
    }
    @Test(arguments: [NSRect(x: 0, y: 40, width: 1512, height: 900), NSRect(x: 0, y: 0, width: 3440, height: 1415), NSRect(x: 0, y: 0, width: 1024, height: 700)])
    func theFirstWindowLeavesRoomAround(_ room: NSRect) {
        let r = BoardWindowController.first(in: room, bar: 32)
        #expect(room.insetBy(dx: 10, dy: 10).contains(r) && r.width >= BoardWindowController.least.width && r.height >= BoardWindowController.least.height)
        #expect(r.width < room.width * 0.82)
    }
}

import AppKit
import Testing

@MainActor struct ChalkEdgeTests {
    @Test func theDockGoesPastAnyEdgeWithATenthLeft() {
        let display = NSRect(x: 0, y: 0, width: 1500, height: 1000), size = NSSize(width: 200, height: 100)
        // Pushed far out to the left and below: 20 of its 200 wide and 10 of its 100 high stay on the display.
        let low = Chalk.kept(NSPoint(x: -5000, y: -5000), size: size, on: display)
        #expect(abs(low.x - -180) < 0.001 && abs(low.y - -90) < 0.001)
        // To the right and above, the same.
        let high = Chalk.kept(NSPoint(x: 9000, y: 9000), size: size, on: display)
        #expect(abs(high.x - 1480) < 0.001 && abs(high.y - 990) < 0.001)
        // Anywhere on the display it stays where it was put.
        #expect(Chalk.kept(NSPoint(x: 600, y: 400), size: size, on: display) == NSPoint(x: 600, y: 400))
    }
}

import CoreGraphics
import Foundation
import Testing

@Suite struct DragTests {
    @Test func aPageLandsWhereItIsDraggedTo() {
        let p = PageStrip.pitch
        #expect(PageStrip.place(from: 1, by: 0, count: 8) == 1 && PageStrip.place(from: 1, by: p * 0.4, count: 8) == 1)
        #expect(PageStrip.place(from: 1, by: p * 2, count: 8) == 3 && PageStrip.place(from: 3, by: -p * 1.6, count: 8) == 1)
        #expect(PageStrip.place(from: 6, by: p * 9, count: 8) == 7 && PageStrip.place(from: 2, by: -p * 9, count: 8) == 0)
    }
    @Test func aBoardGoesBeforeTheOneItIsDroppedOnOrToTheEndOfAGroup() {
        let a = UUID(), b = UUID(), places: [LibraryView.Spot: CGRect] = [.card(a): CGRect(x: 0, y: 0, width: 100, height: 80), .card(b): CGRect(x: 120, y: 0, width: 100, height: 80), .group("Space"): CGRect(x: 0, y: 0, width: 800, height: 80)]
        #expect(LibraryView.target(CGPoint(x: 150, y: 40), places, moving: a) == .card(b))
        #expect(LibraryView.target(CGPoint(x: 50, y: 40), places, moving: a) == .group("Space"), "never before itself")
        #expect(LibraryView.target(CGPoint(x: 500, y: 40), places, moving: a) == .group("Space") && LibraryView.target(CGPoint(x: 500, y: 400), places, moving: a) == nil)
    }
}

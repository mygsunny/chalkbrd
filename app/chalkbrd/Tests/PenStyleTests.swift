import SwiftUI
import Testing

/// What is special about single pens, and how they are chosen.
@Suite struct PenStyleTests {
    /// Dark gray and never green, with chalk left from many times of wiping, but nowhere so much that chalk could not be read on it.
    @Test func theBlackboardIsWipedSlate() throws {
        let b = Shade.board, d = Slate.dust(800, 500), mean = d.reduce(0, +) / Float(d.count), most = Double(d.max()!)
        #expect(abs(b.r - b.g) < 4 && abs(b.g - b.b) < 4 && b.r < 60 && DrawingStyle.pens[4] == .blackboard)
        #expect(mean > 0.04 && mean < 0.14 && d.min()! < 0.03 && most > 0.18)
        #expect(Shade.chalk.contrast(b.mixed(most, of: Shade(226, 228, 230))) > 4.5)
        // The same one every time.
        #expect(Slate.dust(200, 125) == Slate.dust(200, 125) && Slate.image?.width == 1600)
    }
    /// The dark specks in chalk, half as strong as they were, and adjustable down to none.
    @Test func theSpecksInChalkCanBeAdjusted() throws {
        func dark(_ part: Double) throws -> Int {
            let i = try #require(Grain.image(.chalk, .board, part)); var d = [UInt8](repeating: 0, count: i.width * i.height * 4)
            CGContext(data: &d, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
            return stride(from: 3, to: d.count, by: 4).reduce(0) { $0 + Int(d[$1]) }
        }
        let full = try dark(1), half = try dark(0.5), none = try dark(0)
        #expect(none == 0 && abs(Double(half) / Double(full) - 0.5) < 0.03 && Preferences().chalkSpecks == 0.5)
    }
    /// Half as wobbly as it was, straight when it is set to nothing, and no other pen follows.
    @Test func howMuchItWobblesCanBeAdjusted() {
        #expect(Preferences().wobble == 0.5 && abs(DrawingStyle.wobbly.wobble - 1.3) < 0.001 && DrawingStyle.finePen.wobble == 0 && DrawingStyle.crayon.wobble == 0.7)
        let line = [CGPoint(x: 0, y: 0), CGPoint(x: 300, y: 0)]
        func far(_ w: CGFloat) -> CGFloat { Brush.shaken(line, w).map { abs($0.y) }.max() ?? 0 }
        #expect(far(0) == 0 && far(1.3) > 0 && abs(far(1.3) / far(2.6) - 0.5) < 0.1)
    }
    /// Nine of them and nothing else, three in a row, the blackboard in the middle.
    @Test func thePickerShowsTheNinePens() {
        #expect(DrawingStyle.pens.count == 9 && Set(DrawingStyle.pens) == Set(DrawingStyle.allCases))
        #expect(DrawingStyle.pens == [.finePen, .vibrant, .marker, .wobbly, .blackboard, .watercolour, .crayon, .pencil, .detailed])
        #expect(Set(DrawingStyle.pens.map(\.title)).count == 9 && DrawingStyle.pens.allSatisfy { !$0.note.isEmpty })
    }
    @Test func anyPenShowsWhatIsThere() async {
        let d = Desk3()
        await d.draws("A castle", Desk3.step("castle"))
        let pages = d.center.board.pages
        for style in DrawingStyle.pens.reversed() { d.center.setStyle(style); #expect(d.center.board.style == style && d.center.board.pages == pages) }
        d.center.setStyle(.crayon); d.center.undo()
        #expect(d.center.board.style == .finePen)
    }
}

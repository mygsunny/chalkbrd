import AppKit
import Testing

@MainActor struct ChalkTests {
    @Test func everyColourOfTheNotepadsHasAStick() {
        // Brown is drawn by the orange one.
        #expect(Set(Chalk.inks.compactMap(\.self)) == Set(LessonColor.allCases).subtracting([.brown]))
        #expect(PadItem(shape: .box(.init(x: 0, y: 0, width: 1, height: 1), round: false), text: "", color: .brown, isQuiet: false).chalk == .orange)
        // The drawn sticks and the marker are pictures of the app; tests run without its pictures, unless they are there.
        let pictures = NSImage(named: "board-marker") != nil
        for ink in Chalk.inks {
            #expect(ChalkPicture.image(ink, style: .soft, length: 46, thick: 9) != nil)
            for tone in [ChalkTone.black, .gray, .white] { #expect(ChalkPicture.image(ink, tone, style: .soft, length: 46, thick: 9) != nil) }
            if pictures { #expect(ChalkPicture.image(ink, style: .drawn, length: 46, thick: 12) != nil && MarkerTint.image(ink) != nil) }
        }
    }
    @Test func theSpinningCircleGrowsAndShrinksAsSet() {
        let m = SpinMotion(small: 0.4, large: 2)
        #expect(abs(m.size(at: 0) - 0.4) < 1e-9 && abs(m.size(at: 0.5) - 2) < 1e-9 && abs(m.size(at: 1) - 0.4) < 1e-9)
        let all = stride(from: 0.0, through: 3, by: 0.01).map(m.size)
        #expect(all.allSatisfy { $0 >= 0.4 - 1e-9 && $0 <= 2 + 1e-9 } && m.widest == 2)
        // Softly: no jump from one frame to the next.
        #expect(zip(all, all.dropFirst()).allSatisfy { abs($0 - $1) < 0.06 })
        #expect(SpinMotion(grows: false, small: 0.4, large: 2).size(at: 0.5) == 1)
        #expect(SpinMotion(pace: 2).rounds == 2 * SpinMotion().rounds && SpinMotion(speed: 0.5).turns == 0.5 * SpinMotion().turns)
    }
    @Test func theHeavyEndMovesLess() {
        // A stick rising from its tip to the upper right: its far end is the top.
        let up = 50.0 * .pi / 180
        #expect(Chalk.pivot(angle: up, length: 100, weight: .top, heaviness: 1) == 100)
        #expect(Chalk.pivot(angle: up, length: 100, weight: .bottom, heaviness: 1) == 0)
        #expect(Chalk.pivot(angle: up, length: 100, weight: .top, heaviness: 0) == 50 && Chalk.pivot(angle: up, length: 100, weight: .even, heaviness: 1) == 50)
        // Hanging down from its tip, the tip is the top; lying flat, it has none.
        #expect(Chalk.pivot(angle: -.pi / 2, length: 100, weight: .top, heaviness: 0.5) == 25)
        #expect(Chalk.pivot(angle: 0, length: 100, weight: .top, heaviness: 1) == 50)
        // In a fan the tip is the top of every stick, in the upper half and the lower half alike.
        for angle in [-Double.pi / 2, Double.pi / 2, 0.3, -2.5] {
            #expect(Chalk.pivot(angle: angle, length: 100, weight: .top, heaviness: 1, tipIsTop: true) == 0)
            #expect(Chalk.pivot(angle: angle, length: 100, weight: .bottom, heaviness: 1, tipIsTop: true) == 100)
        }
        #expect(Preferences().chalkWeight == .top && Preferences().chalkFloatRange == 1 && Preferences().chalkFloatSpeed == 1)
    }
    @Test func theMarkerTakesTheColourAndKeepsItsWhite() throws {
        // Half the marker's blue, half white.
        let c = try #require(CGContext(data: nil, width: 2, height: 1, bitsPerComponent: 8, bytesPerRow: 8, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.setFillColor(NSColor(srgbRed: 0.12, green: 0.4, blue: 0.8, alpha: 1).cgColor); c.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        c.setFillColor(NSColor.white.cgColor); c.fill(CGRect(x: 1, y: 0, width: 1, height: 1))
        let image = try #require(c.makeImage())
        let orange = NSBitmapImageRep(cgImage: try #require(MarkerTint.tinted(image, .orange)))
        let o = try #require(orange.colorAt(x: 0, y: 0)?.usingColorSpace(.sRGB)), w = try #require(orange.colorAt(x: 1, y: 0)?.usingColorSpace(.sRGB))
        #expect(o.redComponent > o.blueComponent + 0.3 && w.redComponent > 0.95 && w.blueComponent > 0.95)
        let ink = NSBitmapImageRep(cgImage: try #require(MarkerTint.tinted(image, nil)))
        let g = try #require(ink.colorAt(x: 0, y: 0)?.usingColorSpace(.sRGB))
        #expect(abs(g.redComponent - g.blueComponent) < 0.02 && g.redComponent < 0.4)
    }
    @Test func everyLookOfTheChalkHasItsWayToLie() throws {
        #expect(CursorLook.marker.chalk == nil && CursorLook.single.chalk == nil)
        #expect(CursorLook.allCases.compactMap(\.chalk) == Chalk.Mode.allCases.filter { $0 != .single })
        #expect(CursorLook.allCases.filter(\.isDock) == [.chalkStack, .chalkFan, .chalkRow, .chalkColumn])
        // A look from a newer version costs none of the other settings.
        let read = Preferences(saved: Data(#"{"cursorLook":"brush","chalkSize":1.5,"chalkDock":[30,40]}"#.utf8))
        #expect(read.cursorLook == Preferences().cursorLook && read.chalkSize == 1.5 && read.chalkDock == CGPoint(x: 30, y: 40))
    }
}

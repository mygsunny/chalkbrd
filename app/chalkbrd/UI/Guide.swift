import SwiftUI

/// What an empty page shows: how to use it, in pictures. All of them are drawings that were made in just this way, in the style of the board.
struct Guide: View {
    let style: DrawingStyle, paper: PaperTone, ink: Color, keys: KeyHold, showsKeys: Bool
    static let size = CGSize(width: 980, height: 500)
    private static let pictures: [String: BoardPage] = Bundle.main.url(forResource: "guide", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([String: BoardPage].self, from: $0) } ?? [:]
    private var hand: Handwriting { .shared }
    var body: some View {
        VStack(spacing: 20) {
            hand.text("What shall we draw?", 42)
            if showsKeys {
                HStack(spacing: 10) {
                    hand.text("Hold", 25)
                    ForEach(keys.keys.parts, id: \.name) { KeyCap(symbol: $0.symbol, name: $0.name, ink: ink) }
                    hand.text("and, while you hold them:", 25)
                }
            }
            HStack(alignment: .top, spacing: 26) {
                card("Say it") {
                    drawing("kid", height: 112).position(x: 58, y: 105)
                    Bubble("A cat, please!", ink).position(x: 96, y: 18)
                    arrow.position(x: 138, y: 104)
                    drawing("cat", height: 138).position(x: 216, y: 92)
                }
                card("Draw it") {
                    InkLines(lines: Self.figure, paper: paper, width: 560).frame(width: 90, height: 160, alignment: .topLeading).position(x: 66, y: 92)
                    Image("chalk-drawn-blue").resizable().interpolation(.high).frame(width: 68, height: 18).rotationEffect(.degrees(-50), anchor: .leading).position(x: 142, y: 146)
                    arrow.position(x: 150, y: 66)
                    drawing("friend", height: 142).position(x: 226, y: 92)
                }
                card("Circle it with the eraser") {
                    drawing("cat", height: 96).position(x: 62, y: 108)
                    Rings(rings: [Self.ring], ways: [], width: 300).frame(width: 128, height: 128, alignment: .topLeading).position(x: 64, y: 108)
                    Bubble("Make it a dog!", ink).position(x: 92, y: 22)
                    ZStack { Image("eraser-felt").resizable().interpolation(.high).frame(width: 46, height: 18).offset(x: 3, y: 3); Image("eraser").resizable().interpolation(.high).frame(width: 46, height: 18) }.rotationEffect(.degrees(-14)).position(x: 122, y: 162)
                    arrow.position(x: 153, y: 108)
                    drawing("dog", height: 130).position(x: 228, y: 98)
                }
            }
            HStack(spacing: 26) {
                tool("Click a chalk to change color") { Image("chalk-drawn-yellow").resizable().interpolation(.high).frame(width: 60, height: 16) }
                tool("The rainbow makes something new") { Image("chalk-drawn-rainbow").resizable().interpolation(.high).frame(width: 60, height: 16) }
                tool("The eraser also deletes") { ZStack { Image("eraser-felt").resizable().interpolation(.high).frame(width: 50, height: 19).offset(x: 3, y: 3); Image("eraser").resizable().interpolation(.high).frame(width: 50, height: 19) } }
            }
            hand.text(showsKeys ? "Let go, and it comes to life. Tap the keys once to tell a whole story, and again when you are done." : "Click the microphone below and tell a story, or type it.", 20).opacity(0.85)
        }
        .foregroundStyle(ink).frame(width: Self.size.width, height: Self.size.height)
        .accessibilityElement(children: .ignore).accessibilityLabel("How it works. Hold \(keys.spoken). Say what to draw, or click a chalk and draw it, or circle something with the eraser and say what to change. Let go, and it comes to life. Tap the keys once to tell a whole story, and again when you are done.")
    }
    private func card(_ title: String, @ViewBuilder _ picture: () -> some View) -> some View {
        VStack(spacing: 8) { ZStack { picture() }.frame(width: 300, height: 176); hand.text(title, 23) }
    }
    private func tool(_ title: String, @ViewBuilder _ picture: () -> some View) -> some View { HStack(spacing: 10) { picture().shadow(color: .black.opacity(0.25), radius: 2, y: 1); hand.text(title, 19) } }
    /// One of the drawings, as large as it fits.
    private func drawing(_ name: String, height: CGFloat) -> some View {
        let page = Self.pictures[name] ?? BoardPage(), box = page.layers.reduce(CGRect.null) { $0.isNull ? $1.box : $0.union($1.box) }, b = box.isNull ? CGRect(x: 0, y: 0, width: 1, height: 1) : box.insetBy(dx: -0.008, dy: -0.008), width = height / b.height
        return StillPage(page: page, style: style, width: width, part: .pieces(page.pieces)).offset(x: -b.minX * width, y: -b.minY * width).frame(width: b.width * width, height: height, alignment: .topLeading).clipped()
    }
    private var arrow: some View {
        Canvas { c, _ in
            var p = Path()
            p.move(to: CGPoint(x: 3, y: 15)); p.addQuadCurve(to: CGPoint(x: 40, y: 13), control: CGPoint(x: 20, y: 6))
            p.move(to: CGPoint(x: 31, y: 5)); p.addLine(to: CGPoint(x: 41, y: 13)); p.addLine(to: CGPoint(x: 30, y: 20))
            c.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        }.frame(width: 46, height: 26)
    }
    /// A stick figure as a child draws it: the one the finished one was made of.
    private static let figure: [HandLine] = [[70, 47, 76, 23, 100, 12, 126, 21, 134, 45, 126, 69, 102, 81, 78, 71, 70, 49], [102, 81, 104, 167], [40, 117, 104, 109, 156, 89], [104, 167, 80, 247], [104, 167, 134, 245]].map { v in
        HandLine(ink: .blue, points: stride(from: 0, to: v.count, by: 2).map { CGPoint(x: Double(v[$0]) / 1000 - 0.03, y: Double(v[$0 + 1]) / 1000 + 0.005) })
    }
    private static let ring: [CGPoint] = (0..<40).map { let a = Double($0) / 40 * 2 * .pi; return CGPoint(x: 0.213 + (0.19 + 0.006 * sin(a * 3)) * cos(a), y: 0.213 + (0.19 + 0.008 * cos(a * 2)) * sin(a)) }
}

/// A key as it looks on the keyboard, drawn by hand.
private struct KeyCap: View {
    let symbol: String, name: String, ink: Color
    var body: some View {
        HStack(spacing: 7) { Text(symbol).font(.system(size: 19, weight: .semibold)); Handwriting.shared.text(name, 20) }
            .padding(.horizontal, 13).frame(height: 40)
            .background { RoundedRectangle(cornerRadius: 9).stroke(ink.opacity(0.4), lineWidth: 2.2).offset(y: 3.5); RoundedRectangle(cornerRadius: 9).fill(ink.opacity(0.07)); RoundedRectangle(cornerRadius: 9).stroke(ink, lineWidth: 2.2) }
    }
}
/// What is said.
private struct Bubble: View {
    let text: String, ink: Color
    init(_ text: String, _ ink: Color) { (self.text, self.ink) = (text, ink) }
    var body: some View {
        Handwriting.shared.text(text, 18).padding(.horizontal, 12).padding(.vertical, 5)
            .background { Tail().stroke(ink, style: StrokeStyle(lineWidth: 2.2, lineJoin: .round)) }
    }
    private nonisolated struct Tail: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path(roundedRect: r, cornerRadius: r.height * 0.45)
            p.move(to: CGPoint(x: r.minX + 22, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX + 18, y: r.maxY + 12)); p.addLine(to: CGPoint(x: r.minX + 36, y: r.maxY))
            return p
        }
    }
}

/// Two arrows on an empty page to what waits at its edges: the pages on the left, the things on the page on the right.
struct SideHints: View {
    let ink: Color, scale: CGFloat
    var body: some View {
        HStack {
            hint("Your pages", "All of them: move the mouse here", isLeft: true)
            Spacer(minLength: 0)
            hint("Layers", "All things on the page: move the mouse here", isLeft: false)
        }
        // Beside the bar, where the guide leaves room.
        .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, max(84 * scale, 78)).foregroundStyle(ink)
        .accessibilityElement(children: .ignore).accessibilityLabel("Your pages slide in at the left edge, the layers of the page at the right edge.")
    }
    private func hint(_ title: String, _ what: String, isLeft: Bool) -> some View {
        VStack(alignment: isLeft ? .leading : .trailing, spacing: 1) {
            arrow(isLeft)
            Handwriting.shared.text(title, 22 * scale)
            Handwriting.shared.text(what, 14.5 * scale).opacity(0.75)
        }.padding(.horizontal, 12)
    }
    /// A little bent, as one draws it by hand, its tip at the edge.
    private func arrow(_ isLeft: Bool) -> some View {
        Canvas { c, size in
            var p = Path()
            p.move(to: CGPoint(x: 78, y: 30)); p.addQuadCurve(to: CGPoint(x: 5, y: 17), control: CGPoint(x: 44, y: 2))
            p.move(to: CGPoint(x: 19, y: 4)); p.addLine(to: CGPoint(x: 4, y: 17)); p.addLine(to: CGPoint(x: 22, y: 26))
            if !isLeft { p = p.applying(CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -84, y: 0)) }
            c.stroke(p.applying(CGAffineTransform(scaleX: scale, y: scale)), with: .color(ink), style: StrokeStyle(lineWidth: 3 * scale, lineCap: .round, lineJoin: .round))
        }.frame(width: 84 * scale, height: 36 * scale)
    }
}

import SwiftUI

/// The keys to hold, as they look on the keyboard, drawn by hand. They are the same in every style, behind the things on the page.
struct GuideKeys: View {
    let keys: [GuideLook.Cap], ink: Color, width: CGFloat
    var body: some View {
        ForEach(keys, id: \.self) { key in
            let s = key.size * width, edge = RoundedRectangle(cornerRadius: 9 * s)
            HStack(spacing: 7 * s) {
                if key.symbol != key.name { Text(key.symbol).font(.system(size: 19 * s, weight: .semibold)) }
                Handwriting.shared.text(key.name, 20 * s)
            }
            .fixedSize().frame(width: key.width * width, height: 40 * s)
            .background { edge.stroke(ink.opacity(0.4), lineWidth: 2.2 * s).offset(y: 3.5 * s); edge.fill(ink.opacity(0.07)); edge.stroke(ink, lineWidth: 2.2 * s) }
            .foregroundStyle(ink).position(x: key.at.x * width, y: key.at.y * width)
        }.accessibilityHidden(true)
    }
}

/// Two arrows on an empty page to what waits at its edges: the pages on the left, the things on the page on the right.
struct SideHints: View {
    let ink: Color, scale: CGFloat
    /// Inside of the frame that some arts have around the page.
    var inset: CGFloat = 12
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
        }.padding(.horizontal, inset)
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

/// The same for the bar in which one types: an arrow down to where it comes up, for as long as it is away.
struct BarHint: View {
    let ink: Color, scale: CGFloat
    var inset: CGFloat = 12
    var body: some View {
        VStack(spacing: 1) {
            Handwriting.shared.text("Or type it", 22 * scale)
            Handwriting.shared.text("The text prompt: move the mouse here", 14.5 * scale).opacity(0.75)
            Canvas { c, _ in
                var p = Path()
                p.move(to: CGPoint(x: 13, y: 3)); p.addQuadCurve(to: CGPoint(x: 21, y: 41), control: CGPoint(x: 27, y: 20))
                p.move(to: CGPoint(x: 8, y: 29)); p.addLine(to: CGPoint(x: 21, y: 42)); p.addLine(to: CGPoint(x: 31, y: 26))
                c.stroke(p.applying(CGAffineTransform(scaleX: scale, y: scale)), with: .color(ink), style: StrokeStyle(lineWidth: 3 * scale, lineCap: .round, lineJoin: .round))
            }.frame(width: 40 * scale, height: 46 * scale)
        }
        .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, inset).foregroundStyle(ink)
        .accessibilityElement(children: .ignore).accessibilityLabel("The bar to type in comes up at the lower edge.")
    }
}

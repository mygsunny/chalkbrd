import SwiftUI

/// An engineer's drawing on a sheet of blueprint paper: line work only. A closed shape hides what is behind it with the bare sheet, and what a line means is said
/// by its kind: visible, hidden, centre, section, dimension.
struct BlueprintArt: Art {
    static let manners = ["visible", "thin", "hidden", "center", "phantom", "section", "section2", "stone", "earth", "wood", "liquid", "break", "dimension", "leader", "balloon", "detail", "list", "solid"]
    let guide = ArtGuide(role: "a master draughtsman with a sense of humour, who draws everything in the world as a charming, exact engineer's blueprint", craft: """
    AN ENGINEER'S BLUEPRINT: white lines on a blue sheet. NOTHING HAS A FILLED COLOUR. A closed shape is an outline whose inside is bare blue sheet and hides what is behind it, so draw from back to front. The sheet, its grid, border and title block are there already: draw no sky, no background, no frame. Empty blue is good; the picture is one big clear MAIN VIEW, 55 to 70 percent of the page, plus what an engineer adds to it. Leave the corner right of 740 and below 555 empty: the title block lies there. Texts, measures and all that matters keep between 35 and 965 across and 80 and 590 down.
      - HOW THINGS ARE BUILT. As a toy maker would plan them: every body of TRUE CIRCLES (box "oval" as wide as high), ruled straight lines and a few long smooth curves, seen exactly from the side or from the front, never in perspective. Straight things are exactly level or upright. Side by side parts share an edge exactly. The app draws construction lines, centre crosses and small overshoots by itself.
      - "m", the kind of line, says what it means: "visible" the thick outline of all that is seen: bodies, trunks, houses. "thin" for what lies on a body or far away: fur, feathers, folds, leaves, hills. "hidden" dashed: an edge inside or behind, such as roots under the ground or bones in a wing; it hides nothing. "center" chain-dotted axis, through a body or along a path. "phantom" dash and two dots: where a moving thing was or will be, such as a tail swung to the other side or the arc of the moon; it hides nothing. CUT PARTS, closed shapes: "section" lines at 45 degrees, "section2" the other way for the part next to it, "stone", "earth", "wood" (an oval gets age rings), "liquid" for water, lava, juice. OPEN lines: "earth" is the ground with soil marks under it, "liquid" a water level with its triangle mark, "break" a zigzag where something long is cut short. "solid" is all white, only for things under 24 wide: pupils, a nose, a button.
      - MEASURES. {"k":"w","m":"dimension"} is a complete dimension with its figure. Its box runs from edge to edge of what is measured: lying, 40 high, close under or over the thing; or upright, 44 wide and as tall as the thing, close beside it. Its short ends become the extension lines, its whole box lies in free blue, and a lying one gives each letter of its figure 14 and 50 more. "t" is the figure: "45 cm", "approx. 3 km". A line "os" with "dimension" is an angle or an arc.
      - NAMES belong to this art, ALSO IN A STORY: every page has 3 to 6 texts and 1 to 3 dimensions. A name is 1 to 3 words that say what a part is FOR, and it has a leader: {"k":"l","f":"o","m":"leader"} of 3 points from ON the thing, slanting out, then level for 25 AWAY from the thing to the text. A text on the right begins 10 after the end of the leader. A text on the left ends 6 before it, so its "p" is that end minus 6 minus 16 for each letter: a leader that ends at 300 has "ear radar" (9 letters) at 150. Names stand in free blue space, in a column, at least 45 below each other, never on a body, never crossing leaders. For stories the names and measures are playful and kind: the tail of a fox is "steering", its nose "berry finder", "3 naps long". FOR A REAL EXPLANATION all are true and useful: figures only when known, else "approx." or none.
      - ONE EXTRA VIEW belongs to the first page of a board and to every explanation, in a step of its own named "detail view", in the free third of the page beside the main view, so plan its room. Whichever tells most: A MAGNIFIED DETAIL, the best one: a "detail" ring 50 to 80 wide around a small part (an eye, a paw, a knot, a gas bubble), a big "detail" true circle 190 to 230 wide in free blue, one "thin" line from ring to circle that crosses nothing else, and IN the circle the same part drawn anew 3 times larger in 3 to 6 strokes that stay 15 away from its edge, with a surprise in it, such as the sun mirrored in the eye; below it a "mid" text such as "eye 3:1". Or a part pulled out along a "center" line; or a small front view; or a parts list: {"k":"w","m":"list","t":"kite; tail; string"}, 2 to 4 short names, 40 letters in all, 210 wide, 40 high for each name and 40 more, with "balloon" boxes {"k":"w","m":"balloon","t":"1"}, 44 by 44, at the ends of leaders.
      - A FACE is what one looks at first: large and friendly, never cold. An eye is a true circle 34 to 44 wide, "visible", and well inside it a "solid" true circle 22 to 28 wide, which gets a spark by itself; small animals have only the "solid" one, 18 to 24 wide. A brow "thin"; a smile is one "visible" smooth line of 3 points that turns up at its end. Heads are a third of the height, as in a good toy.
      - FOX sitting, side view facing left, 300 wide and 330 high, to be moved and scaled (the main character is 330 to 430 high): tail "cs" [215,300,290,290,325,215,300,120,275,150,270,220,220,255] with a "thin" zigzag across its tip; body "cs" [85,325,95,215,110,150,165,140,215,200,240,280,232,322,160,328]; haunch a true circle [140,215,250,325]; front leg "c" [92,328,92,300,112,290,112,215,142,215,142,328]; far ear "c" [66,66,80,-6,108,54]; head "c" [0,118,62,58,166,62,154,128,100,162,40,142]; near ear "c" [106,62,142,-8,168,66]; nose "solid" [-10,106,12,128]; eye ring [66,72,104,110], its dot [70,78,94,102]; smile "os" [22,124,46,132,66,114]; cheek and chest bib "thin". Other animals are built in the same way, from their own real silhouette. BIRDS: egg body, wing of long feathers in ruled rows, legs straight.
      - PEOPLE from the front or side: head a true circle 90 wide, hair as a closed "visible" shape with "thin" strands, body and skirt ruled trapezoids with a seam, arms and legs long closed shapes 26 wide with true circles as joints at shoulder, elbow, knee; mittens or hands as small circles, shoes ruled.
      - TREES: a trunk of two ruled or gently curved edges in one closed shape, with an "oval" cut of "wood" 50 to 70 wide showing the age rings, a crown of 5 to 7 big TRUE CIRCLES, "visible", 120 to 210 wide, that overlap one another like balls in a box and hide the top of the trunk, no single leaves, a level branch out into free blue where somebody sits on it, roots "hidden" under the "earth" line.
      - WATER: a "liquid" level line, "cyan", with 2 or 3 "thin" ripples; a sea is a "liquid" closed section, a river a channel cut into the ground, with slanting banks, its level a little below the grass. WIND: "cyan" thin arrows, all parallel. SUN AND MOON: a true circle with "thin" ruled rays or a "section" for the dark side, on a "phantom" arc that shows its way, with its hour beside it. NIGHT is still a blue sheet: the moon, a "scatter" of "star" (small crosses, 15 to 30), one measured angle. MOVEMENT: a "phantom" copy of the outline and an arrow along the way. HILLS far away: one "thin" "pale" line, and since they are drawn after the main things, that step ends with {"k":"order","steps":[its own number],"photo":false,"to":"back","of":0}, or the line would run across the tree. CLOUD: a flat ruled base and arcs over it, "thin".
      - THINGS THAT WORK (a volcano, an engine, a heart) are a LARGE SECTION: cut in the middle, each layer with a filling of its own, "section", "section2", "stone", "earth", "liquid", parts that hold the same liquid joined in ONE closed shape, arrows for what flows, balloons or leaders with true names in the order of what happens.
      - A step holds 4 to 12 strokes. The first step is the main character or thing itself, not the ground. All names, leaders and dimensions of a page, 8 to 14 strokes, are its LAST step, called "notes": only then is it seen where free blue is left. Before a name is placed, think what lies in its room: it must lie on nothing, no star, no hill line, no other name. An upright dimension stands at a side where no names are. Nothing in front ever hides a face or ears: a branch, an arm or a string keeps 30 away from them.
    """, colors: [("white", 0xEEF5FF), ("cyan", 0x86E1FF), ("pale", 0xA9C8EE), ("yellow", 0xFFD94A), ("red", 0xFF8F7A)],
        colorRule: "\"white\" is for nearly everything. \"cyan\" only for water, air and wind, \"pale\" for what is far away. ONE accent on a page, \"yellow\" or for danger and heat \"red\", for the one thing it is about and nothing else: the kite, the lava, the moon. Colours are colours of lines, never of areas.",
        manners: manners, strokes: 14, points: 14, steps: "5 to 8", isFull: false, without: ["hatch"])
    let letters = ArtLetters(font: "DINAlternate-Bold", color: Self.white, isCapital: true, halo: Self.blue.color, titleSize: 17)

    static let blue = Shade(26, 74, 132), white = Shade(hex: 0xEEF5FF).color
    /// The room of the frame around the page, and of the block in its corner.
    static let edge: CGFloat = 11, block = CGRect(x: 446, y: 341, width: 143, height: 23)

    func margin(_ s: ArtStroke) -> CGFloat { s.isFilled ? 24 : 16 }
    func words(_ s: ArtStroke) -> Color { Self.writesItself(s) ? .clear : s.manner == "balloon" ? s.tint.color : Self.white }

    // MARK: The sheet

    func ground(_ size: CGSize, _ c: inout GraphicsContext) { Self.bare(Path(CGRect(origin: .zero, size: size)), &c) }
    /// The bare sheet inside a shape. All of the page is in one picture that stays where it is, so that a shape covers what is behind it and its edge is not seen in the paper.
    static func bare(_ area: Path, _ c: inout GraphicsContext, squared: Bool = true) {
        let b = area.boundingRect.insetBy(dx: -1, dy: -1)
        guard !area.isEmpty, b.width < 5000 else { return }
        if let sheet { c.fill(area, with: .tiledImage(Image(decorative: sheet, scale: 1), scale: 600 / CGFloat(sheet.width))) } else { c.fill(area, with: .color(blue.color)) }
        guard squared else { return }
        var g = c
        g.clip(to: area)
        for (gap, tone) in [(12.0, 0.075), (60, 0.13)] {
            g.stroke(Path { p in
                for x in stride(from: (b.minX / gap).rounded(.up) * gap, through: b.maxX, by: gap) { p.move(to: CGPoint(x: x, y: b.minY)); p.addLine(to: CGPoint(x: x, y: b.maxY)) }
                for y in stride(from: (b.minY / gap).rounded(.up) * gap, through: b.maxY, by: gap) { p.move(to: CGPoint(x: b.minX, y: y)); p.addLine(to: CGPoint(x: b.maxX, y: y)) }
            }, with: .color(Color(red: 0.75, green: 0.9, blue: 1).opacity(tone)), lineWidth: gap > 20 ? 0.7 : 0.45)
        }
    }
    private static let folds: (across: [CGFloat], down: [CGFloat]) = ([200, 400], [187.5])
    /// The exposure that is not quite even, the fibres of the paper and its folds.
    private static let sheet: CGImage? = {
        let k: CGFloat = 2.5, w = 1500, h = 1000
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let all = CGRect(x: 0, y: 0, width: w, height: h)
        c.setFillColor(CGColor(srgbRed: blue.r / 255, green: blue.g / 255, blue: blue.b / 255, alpha: 1)); c.fill(all)
        c.interpolationQuality = .high
        if let cloud = clouds(300, 200) { c.draw(cloud, in: all) }
        // Fibres lie along the sheet.
        if let grain = noise(256, 256, 3, 15) { c.draw(grain, in: CGRect(x: 0, y: 0, width: 330, height: 256), byTiling: true); c.draw(grain, in: CGRect(x: 60, y: 90, width: 700, height: 420), byTiling: true) }
        // Where the lamp reached less the sheet is lighter, towards its edges.
        let tones = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 0.10), CGColor(gray: 0, alpha: 0), CGColor(srgbRed: 0.55, green: 0.75, blue: 0.95, alpha: 0.17)] as CFArray, locations: [0, 0.5, 1])!
        c.drawRadialGradient(tones, startCenter: CGPoint(x: 780, y: 560), startRadius: 0, endCenter: CGPoint(x: 750, y: 500), endRadius: 980, options: .drawsAfterEndLocation)
        // A fold is a small step: light on one side and dark on the other.
        let fold = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 1, alpha: 0), CGColor(gray: 1, alpha: 0.085), CGColor(gray: 0, alpha: 0.17), CGColor(gray: 0, alpha: 0)] as CFArray, locations: [0, 0.49, 0.51, 1])!
        for x in folds.across { c.saveGState(); c.clip(to: CGRect(x: x * k - 30, y: 0, width: 60, height: CGFloat(h))); c.drawLinearGradient(fold, start: CGPoint(x: x * k - 30, y: 0), end: CGPoint(x: x * k + 30, y: 0), options: []); c.restoreGState() }
        for y in folds.down { let v = CGFloat(h) - y * k; c.saveGState(); c.clip(to: CGRect(x: 0, y: v - 30, width: CGFloat(w), height: 60)); c.drawLinearGradient(fold, start: CGPoint(x: 0, y: v + 30), end: CGPoint(x: 0, y: v - 30), options: []); c.restoreGState() }
        return c.makeImage()
    }()
    /// Where the bath took more or less: soft patches in three sizes, drawn out a little downwards, as the water ran off.
    private static func clouds(_ w: Int, _ h: Int) -> CGImage? {
        func dot(_ x: Int, _ y: Int, _ k: Int) -> Double { let v = sin(Double(x) * 127.1 + Double(y) * 311.7 + Double(k) * 74.7) * 43758.5453; return v - v.rounded(.down) }
        func soft(_ x: Double, _ y: Double, _ k: Int) -> Double {
            let i = Int(x), j = Int(y), u = x - Double(i), v = y - Double(j), s = u * u * u * (u * (u * 6 - 15) + 10), t = v * v * v * (v * (v * 6 - 15) + 10)
            return (dot(i, j, k) * (1 - s) + dot(i + 1, j, k) * s) * (1 - t) + (dot(i, j + 1, k) * (1 - s) + dot(i + 1, j + 1, k) * s) * t
        }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let u = Double(x) / 60, v = Double(y) / 90, n = soft(u, v, 1) * 0.55 + soft(u * 2.7 + v, v * 2.3, 2) * 0.3 + soft(u * 7 + v, v * 5, 3) * 0.15
            let far = (n - 0.5) * 2, a = min(60, abs(far) * 78), light = far > 0 ? a : 0, o = (y * w + x) * 4
            (bytes[o], bytes[o + 1], bytes[o + 2], bytes[o + 3]) = (UInt8(light * 0.5), UInt8(light * 0.8), UInt8(light), UInt8(a))
        } }
        return picture(&bytes, w, h)
    }
    private static func picture(_ bytes: inout [UInt8], _ w: Int, _ h: Int) -> CGImage? { CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage() }
    /// Light and dark specks, always the same.
    private static func noise(_ w: Int, _ h: Int, _ seed: UInt64, _ far: Double) -> CGImage? {
        var x = seed &* 0x9E37_79B9_7F4A_7C15 | 1, bytes = [UInt8](repeating: 0, count: w * h * 4)
        for i in 0..<w * h {
            x ^= x << 13; x ^= x >> 7; x ^= x << 17
            let v = Double(x >> 11) / Double(1 << 53) * 2 - 1, a = UInt8(abs(v) * far), light = v > 0 ? Double(a) : 0
            (bytes[i * 4], bytes[i * 4 + 1], bytes[i * 4 + 2], bytes[i * 4 + 3]) = (UInt8(light * 0.6), UInt8(light * 0.85), UInt8(light), a)
        }
        return picture(&bytes, w, h)
    }

    /// The frame with its zones, the block in the corner, and the wear that also takes a little of the lines.
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {
        let page = CGRect(origin: .zero, size: size), e = Self.edge, inner = page.insetBy(dx: e, dy: e), thin = Self.thin(&c)
        var worn = Path(), scuffs = Path()
        for i in 0..<240 {
            func r(_ k: Double) -> CGFloat { let v = sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453; return v - v.rounded(.down) }
            // Most of it along the folds, where the sheet was opened again and again.
            let at = i < 150 ? (i % 3 == 0 ? CGPoint(x: r(1) * size.width, y: Self.folds.down[0] + (r(2) - 0.5) * 3) : CGPoint(x: Self.folds.across[i % 2] + (r(2) - 0.5) * 3, y: r(1) * size.height)) : CGPoint(x: r(1) * size.width, y: r(2) * size.height)
            let l = 0.5 + r(3) * (i < 150 ? 5 : 1.6), isFlat = i % 3 == 0
            if i % 2 == 0 { worn.addEllipse(in: CGRect(x: at.x, y: at.y, width: isFlat ? l : 0.7, height: isFlat ? 0.7 : l)) } else { scuffs.addEllipse(in: CGRect(x: at.x, y: at.y, width: isFlat ? l * 1.6 : 0.5, height: isFlat ? 0.5 : l * 1.6)) }
        }
        c.fill(worn, with: .color(Self.blue.color.opacity(0.75)))
        c.fill(scuffs, with: .color(Color(red: 0.8, green: 0.9, blue: 1).opacity(0.28)))
        // The picture ends at the frame.
        var rim = c
        rim.clip(to: Path { $0.addRect(page); $0.addRect(inner) }, style: FillStyle(eoFill: true))
        Self.bare(Path(page), &rim, squared: false)
        let line = GraphicsContext.Shading.color(Self.white.opacity(0.92))
        c.stroke(Path(page.insetBy(dx: 2.6, dy: 2.6)), with: .color(Self.white.opacity(0.55)), lineWidth: 0.5 * thin)
        c.stroke(Path(inner), with: line, lineWidth: 1.5)
        var ticks = Path()
        func small(_ t: String, _ at: CGPoint, _ size: CGFloat = 6.4, _ anchor: UnitPoint = .center, _ tone: Double = 0.85) { c.draw(Text(verbatim: t).font(.custom("DINAlternate-Bold", size: size)).foregroundStyle(Self.white.opacity(tone)), at: at, anchor: anchor) }
        for i in 0..<8 {
            let w = page.width / 8, x = w * CGFloat(i)
            if i > 0 { ticks.move(to: CGPoint(x: x, y: 2.6)); ticks.addLine(to: CGPoint(x: x, y: e)); ticks.move(to: CGPoint(x: x, y: size.height - e)); ticks.addLine(to: CGPoint(x: x, y: size.height - 2.6)) }
            for y in [e / 2 + 1.3, size.height - e / 2 - 1.3] { small("\(i + 1)", CGPoint(x: x + w / 2, y: y)) }
        }
        for i in 0..<5 {
            let h = page.height / 5, y = h * CGFloat(i)
            if i > 0 { ticks.move(to: CGPoint(x: 2.6, y: y)); ticks.addLine(to: CGPoint(x: e, y: y)); ticks.move(to: CGPoint(x: size.width - e, y: y)); ticks.addLine(to: CGPoint(x: size.width - 2.6, y: y)) }
            for x in [e / 2 + 1.3, size.width - e / 2 - 1.3] { small(["A", "B", "C", "D", "E"][i], CGPoint(x: x, y: y + h / 2)) }
        }
        c.stroke(ticks, with: line, lineWidth: 0.6 * thin)
        // The block: how it is seen, in what scale, by whom. Its name stands in the block at the top.
        let b = Self.block.offsetBy(dx: size.width - 600, dy: size.height - 375)
        Self.bare(Path(b), &c, squared: false)
        c.stroke(Path(b), with: line, lineWidth: 1.3)
        c.stroke(Path { p in for x in [31.0, 80] { p.move(to: CGPoint(x: b.minX + x, y: b.minY)); p.addLine(to: CGPoint(x: b.minX + x, y: b.maxY)) } }, with: line, lineWidth: 0.6 * thin)
        c.stroke(Path { p in
            let y = b.midY, x = b.minX + 5
            p.addLines([CGPoint(x: x, y: y - 2.6), CGPoint(x: x + 8, y: y - 5), CGPoint(x: x + 8, y: y + 5), CGPoint(x: x, y: y + 2.6)]); p.closeSubpath()
            p.addEllipse(in: CGRect(x: x + 11, y: y - 5, width: 10, height: 10)); p.addEllipse(in: CGRect(x: x + 13.4, y: y - 2.6, width: 5.2, height: 5.2))
        }, with: line, lineWidth: 0.7 * thin)
        for (x, name, what) in [(34.0, "SCALE", "NOT TO SCALE"), (83, "DRAWN BY EAR", "CHALKBRD")] {
            small(name, CGPoint(x: b.minX + x, y: b.minY + 6), 4.4, .leading, 0.7)
            small(what, CGPoint(x: b.minX + x, y: b.minY + 15), 7.2, .leading, 1)
        }
    }
    /// The name of the page in a block that hangs in the corner of the frame.
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let left = r.minX - 18 + Self.edge, top = r.midY - 21 + Self.edge, box = CGRect(x: left, y: top, width: r.maxX - left + 11, height: 22), line = GraphicsContext.Shading.color(Self.white.opacity(0.92))
        // The title stands at the same place on every page, so the sheet behind it is the one that is there.
        var sheet = c
        sheet.translateBy(x: r.minX - 18, y: r.midY - 21)
        Self.bare(Path(box.offsetBy(dx: 18 - r.minX, dy: 21 - r.midY)), &sheet, squared: false)
        c.stroke(Path(box), with: line, lineWidth: 1.4)
        c.stroke(Path { $0.move(to: CGPoint(x: box.maxX + 2.4, y: top)); $0.addLine(to: CGPoint(x: box.maxX + 2.4, y: box.maxY + 2.4)); $0.addLine(to: CGPoint(x: left, y: box.maxY + 2.4)) }, with: line, lineWidth: 0.5)
    }

    // MARK: The lines

    /// How much thicker a fine line must be on a small picture, so that it does not vanish there.
    private static func thin(_ c: inout GraphicsContext) -> CGFloat { max(1, pow(1 / max(0.05, hypot(c.transform.a, c.transform.b)), 0.6)) }
    /// A white line in blueprint paper has bled a little into the sheet.
    private static func ink(_ p: Path, _ s: ArtStroke, _ c: inout GraphicsContext, _ width: CGFloat, _ tone: Double = 1, dash: [CGFloat] = [], cap: CGLineCap = .round, join: CGLineJoin = .round) {
        let w = width < 1 ? width * thin(&c) : max(width, 0.8 * thin(&c)), style = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: dash.isEmpty ? cap : .butt, lineJoin: join, miterLimit: 5, dash: dash) }
        if width > 1 { c.stroke(p, with: .color(s.tint.color.opacity(0.13 * tone)), style: style(w + 2.2)) }
        c.stroke(p, with: .color(s.tint.color.opacity(tone)), style: style(w))
    }
    /// A thing made of a kind of line that lies over others without hiding them.
    private static let sheer: Set = ["hidden", "center", "phantom", "dimension", "leader"]
    private static let cuts: Set = ["section", "section2", "stone", "earth", "wood", "liquid"]
    private static func writesItself(_ s: ArtStroke) -> Bool { s.manner == "list" || s.manner == "dimension" }
    /// Where a measure with a figure stands: never on the frame of the sheet, where it would be cut.
    private static func room(_ s: ArtStroke) -> CGRect? {
        guard s.manner == "dimension", !s.item.text.isEmpty, let f = s.frame else { return nil }
        let isFlat = f.width >= f.height, x = min(max(f.midX, edge + 11), 600 - edge - 11), y = min(max(f.midY, edge + 11), 375 - edge - 11)
        return isFlat ? CGRect(x: f.minX, y: y - min(12, f.height / 2), width: f.width, height: min(24, f.height)) : CGRect(x: x - min(13, f.width / 2), y: f.minY, width: min(26, f.width), height: f.height)
    }
    /// A circle that was meant to be one is a true one.
    private static func ring(_ s: ArtStroke) -> (at: CGPoint, r: CGFloat)? {
        guard case .box(_, let round) = s.item.shape, round || s.manner == "balloon", let f = s.frame ?? Optional(s.bounds) else { return nil }
        if s.manner == "balloon" { return (CGPoint(x: f.midX, y: f.midY), max(11, min(f.width, f.height) / 2)) }
        return abs(f.width - f.height) < 0.13 * max(f.width, f.height) ? (CGPoint(x: f.midX, y: f.midY), (f.width + f.height) / 4) : nil
    }
    private static func circle(_ at: CGPoint, _ r: CGFloat) -> [CGPoint] { (0..<72).map { let a = -Double.pi / 2 + Double($0) / 36 * .pi; return CGPoint(x: at.x + r * cos(a), y: at.y + r * sin(a)) } }
    /// The line that is drawn, a closed one back to where it began.
    private static func track(_ s: ArtStroke) -> [CGPoint] {
        if let f = room(s) { return f.width >= f.height ? [CGPoint(x: f.minX, y: f.midY), CGPoint(x: f.maxX, y: f.midY)] : [CGPoint(x: f.midX, y: f.maxY), CGPoint(x: f.midX, y: f.minY)] }
        let way = ring(s).map { circle($0.at, $0.r) } ?? s.way
        return s.isFilled ? way + way.prefix(1) : way
    }
    /// Construction lines first, then the pen, then what fills it.
    private static func pen(_ s: ArtStroke) -> Double { s.isFilled ? s.part(0.1, 0.62) : s.part(0, 0.94) }
    func hand(_ s: ArtStroke) -> CGPoint? { s.many == nil ? ArtStroke.first(Self.pen(s), of: Self.track(s)).last : nil }

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        if s.many != nil { return pieces(s, &c) }
        let line = Self.track(s), done = Self.pen(s), now = ArtStroke.first(done, of: line)
        guard now.count > 1 else { return }
        if s.isFilled, !s.item.isChart, s.manner != "dimension" || s.item.text.isEmpty { return closed(s, line, now, &c) }
        if s.item.isChart, s.isFilled { return closed(s, line, now, &c) }
        switch s.manner {
        case "dimension": dimension(s, line, now, &c)
        default: open(s, line, now, &c)
        }
    }

    // MARK: Closed shapes

    private func closed(_ s: ArtStroke, _ line: [CGPoint], _ now: [CGPoint], _ c: inout GraphicsContext) {
        let b = ArtStroke.path(line).boundingRect, small = min(b.width, b.height), area = ArtStroke.path(line, closed: true), m = s.manner, ring = Self.ring(s)
        if m == "solid" {
            c.fill(ArtStroke.path(now, closed: true), with: .color(s.tint.color))
            Self.ink(ArtStroke.path(now), s, &c, 0.6)
            // A spark of bare sheet makes a dot an eye.
            if let ring, ring.r > 2.6, s.drawn > 0.8 { let r = ring.r * 0.3; Self.bare(Path(ellipseIn: CGRect(x: ring.at.x + ring.r * 0.32 - r, y: ring.at.y - ring.r * 0.34 - r, width: r * 2, height: r * 2)), &c, squared: false) }
            return
        }
        if Self.sheer.contains(m) || m == "detail" && b.width < 100 {
            let (w, dash): (CGFloat, [CGFloat]) = switch m { case "hidden": (1.15, [6, 3]); case "center": (0.75, [14, 3, 2.5, 3]); case "phantom": (0.95, [13, 2.6, 2.4, 2.6, 2.4, 2.6]); case "detail": (1.25, []); default: (0.75, []) }
            return Self.ink(ArtStroke.path(now), s, &c, w, m == "center" || m == "phantom" ? 0.85 : 1, dash: dash)
        }
        // What is behind goes as the line closes around it.
        Self.bare(s.drawn >= 1 ? area : ArtStroke.path(now, closed: true), &c)
        let isBody = !["thin", "break", "balloon", "list", "detail"].contains(m) && s.item.text.isEmpty && !s.item.isChart
        if isBody { construction(s, line, ring, &c) }
        if Self.cuts.contains(m) || s.item.isChart, s.drawn > 0.62 { var g = c; g.clip(to: area); filling(s, b, &g) }
        let width: CGFloat = m == "thin" || m == "break" || m == "list" ? 0.8 : m == "balloon" ? 1.2 : m == "detail" ? 2.3 : small < 12 ? 1 : small < 30 ? 1.35 : 1.75
        if s.isSmooth || ring != nil { Self.ink(ArtStroke.path(now), s, &c, width) } else {
            Self.ink(ArtStroke.path(now, closed: s.drawn >= 1), s, &c, width, join: .miter)
            if isBody { Self.ink(past(line, by: min(5, small * 0.12), upTo: Self.pen(s)), s, &c, 0.8, 0.9) }
        }
        if m == "detail", let ring { Self.ink(ArtStroke.path(ArtStroke.first(s.part(0.5, 1), of: Self.circle(ring.at, ring.r - 3.4) + [CGPoint(x: ring.at.x, y: ring.at.y - ring.r + 3.4)])), s, &c, 0.6) }
        if m == "list" { list(s, b, &c) }
    }
    /// Where two ruled edges meet, each runs out a little past the corner, finer than the edge itself.
    private func past(_ line: [CGPoint], by far: CGFloat, upTo part: Double) -> Path {
        let edges = Array(zip(line, line.dropFirst())), n = edges.count, isClosed = line.first == line.last
        var left = Brush.length(line) * part
        return Path { p in
            for (i, (a, b)) in edges.enumerated() {
                let l = hypot(b.x - a.x, b.y - a.y)
                left -= l
                guard left >= -0.01, isClosed || i < n - 1 else { return }
                let (d, e) = edges[(i + 1) % n], m = hypot(e.x - d.x, e.y - d.y)
                guard l > 7, m > 7, abs(remainder(atan2(e.y - d.y, e.x - d.x) - atan2(b.y - a.y, b.x - a.x), 2 * .pi)) > 0.5 else { continue }
                p.move(to: b); p.addLine(to: CGPoint(x: b.x + (b.x - a.x) / l * far, y: b.y + (b.y - a.y) / l * far))
                p.move(to: b); p.addLine(to: CGPoint(x: b.x - (e.x - d.x) / m * far, y: b.y - (e.y - d.y) / m * far))
            }
        }
    }
    /// What a draughtsman lays down first and leaves on the sheet: edges that run on, the circle a bend is taken from, the cross in the middle of a round thing.
    private func construction(_ s: ArtStroke, _ line: [CGPoint], _ ring: (at: CGPoint, r: CGFloat)?, _ c: inout GraphicsContext) {
        let part = s.part(0, 0.3), b = ArtStroke.path(line).boundingRect
        if let ring {
            guard ring.r > 6 else { return }
            let far = ring.r + min(9, 3 + ring.r * 0.12)
            for a in 0..<4 {
                let x = cos(Double(a) * .pi / 2), y = sin(Double(a) * .pi / 2)
                Self.ink(ArtStroke.path([ring.at, CGPoint(x: ring.at.x + x * far * part, y: ring.at.y + y * far * part)]), s, &c, 0.6, 0.62, dash: ring.r > 16 ? [4, 2.4, 1.8, 2.4, 9, 2.4, 1.8, 2.4, 9, 2.4, 1.8, 2.4, 14, 2.4, 1.8, 2.4] : [])
            }
        } else if s.isSmooth {
            guard min(b.width, b.height) > 34 else { return }
            let room = b.insetBy(dx: -20, dy: -20)
            for bend in Self.bends(line) {
                let whole = Self.circle(bend.at, bend.r)
                // One that is cut off in the air looks like a mistake.
                guard whole.count(where: { room.contains($0) }) * 5 > whole.count * 4 else { continue }
                Self.ink(Path { p in
                    var isOn = false
                    for q in whole.prefix(Int(Double(whole.count) * part)) + (part >= 1 ? whole.prefix(1) : []) { if room.contains(q) { if isOn { p.addLine(to: q) } else { p.move(to: q) }; isOn = true } else { isOn = false } }
                    p.move(to: CGPoint(x: bend.at.x - 3, y: bend.at.y)); p.addLine(to: CGPoint(x: bend.at.x + 3, y: bend.at.y)); p.move(to: CGPoint(x: bend.at.x, y: bend.at.y - 3)); p.addLine(to: CGPoint(x: bend.at.x, y: bend.at.y + 3))
                }, s, &c, 0.5, 0.42)
            }
        } else if line.count < 10 {
            Self.ink(Path { p in
                for (i, (a, q)) in zip(line, line.dropFirst()).enumerated() {
                    let l = hypot(q.x - a.x, q.y - a.y)
                    guard l > 24 else { continue }
                    let x = (q.x - a.x) / l, y = (q.y - a.y) / l, back = 7 + 8 * s.chance(i, 1), far = (l + 7 + 8 * s.chance(i, 2) + back) * part - back
                    p.move(to: CGPoint(x: a.x - x * back, y: a.y - y * back)); p.addLine(to: CGPoint(x: a.x + x * far, y: a.y + y * far))
                }
            }, s, &c, 0.5, 0.42)
        }
    }
    /// The two best places where a curve is a part of a circle.
    private static func bends(_ line: [CGPoint]) -> [(at: CGPoint, r: CGFloat)] {
        let all = Brush.length(line), p = Array(ArtStroke.even(line, step: all / 60).prefix(60)), n = p.count
        guard n > 40 else { return [] }
        var found: [(score: CGFloat, i: Int, at: CGPoint, r: CGFloat)] = []
        for i in 0..<n {
            for w in [5, 7, 9] {
                let a = p[(i + n - w) % n], b = p[i], e = p[(i + w) % n]
                let d = 2 * (a.x * (b.y - e.y) + b.x * (e.y - a.y) + e.x * (a.y - b.y))
                guard abs(d) > 1 else { continue }
                let aa = a.x * a.x + a.y * a.y, bb = b.x * b.x + b.y * b.y, ee = e.x * e.x + e.y * e.y
                let m = CGPoint(x: (aa * (b.y - e.y) + bb * (e.y - a.y) + ee * (a.y - b.y)) / d, y: (aa * (e.x - b.x) + bb * (a.x - e.x) + ee * (b.x - a.x)) / d), r = hypot(a.x - m.x, a.y - m.y)
                guard r > 11, r < 80 else { continue }
                let off = [w / 2, -w / 2, w - 1, 1 - w].map { k in let q = p[(i + k + n) % n]; return abs(hypot(q.x - m.x, q.y - m.y) - r) }.max()! / r
                if off < 0.05 { found.append((CGFloat(w * 2) * all / 60 / r - off * 8, i, m, r)) }
            }
        }
        found.sort { $0.score > $1.score }
        guard let best = found.first, best.score > 0.9 else { return [] }
        let other = found.first { f in f.score > 0.9 && min(abs(f.i - best.i), n - abs(f.i - best.i)) > n / 5 && hypot(f.at.x - best.at.x, f.at.y - best.at.y) > 12 }
        return ([best] + (other.map { [$0] } ?? [])).map { ($0.at, $0.r) }
    }

    /// What a cut part is made of, in the signs of the trade. It is clipped to the part, and comes line by line.
    private func filling(_ s: ArtStroke, _ b: CGRect, _ c: inout GraphicsContext) {
        let part = s.part(0.62, 1)
        func marks(_ n: Int, _ add: (Int, inout Path) -> Void) { Self.ink(Path { p in for i in 0..<Int(Double(n) * part) { add(i, &p) } }, s, &c, 0.65, 0.8) }
        /// Places in staggered rows, a little off each.
        func places(_ gap: CGSize) -> [CGPoint] {
            let across = max(1, Int(b.width / gap.width) + 2), down = max(1, Int(b.height / gap.height) + 1), k = max(1, (across * down) / 1200)
            return stride(from: 0, to: across * down, by: k).map { i in let y = i / across; return CGPoint(x: b.minX + (CGFloat(i % across) - (y % 2 == 0 ? 0 : 0.5) + 0.35 * s.chance(i, 1)) * gap.width, y: b.minY + (CGFloat(y) + 0.4 + 0.25 * s.chance(i, 2)) * gap.height) }
        }
        switch s.manner {
        case "liquid":
            let at = places(CGSize(width: 24, height: 6.5))
            marks(at.count) { i, p in let l = 7 + 9 * s.chance(i, 3); p.move(to: at[i]); p.addLine(to: CGPoint(x: at[i].x + l, y: at[i].y)) }
        case "stone":
            let at = places(CGSize(width: 13, height: 10))
            marks(at.count) { i, p in
                let q = at[i], r = 1.4 + 1.8 * s.chance(i, 3), a = 6.3 * s.chance(i, 4)
                if s.chance(i, 5) < 0.45 { p.addLines((0..<3).map { CGPoint(x: q.x + r * cos(a + Double($0) * 2.1), y: q.y + r * sin(a + Double($0) * 2.1)) }); p.closeSubpath() } else { p.move(to: q); p.addLine(to: CGPoint(x: q.x + 0.6, y: q.y + 0.2)) }
            }
        case "earth":
            let at = places(CGSize(width: 27, height: 15))
            marks(at.count) { i, p in for k in 0..<3 { let x = at[i].x + CGFloat(k) * 3.4, l: CGFloat = 6.5; if i % 2 == 0 { p.move(to: CGPoint(x: x, y: at[i].y + l)); p.addLine(to: CGPoint(x: x + l, y: at[i].y)) } else { p.move(to: CGPoint(x: x, y: at[i].y)); p.addLine(to: CGPoint(x: x + l, y: at[i].y + l)) } } }
        case "wood":
            if case .box(_, true) = s.item.shape {
                // One ring for each year, no two as far apart.
                let n = max(3, Int(min(b.width, b.height) / 2 / 4)), mid = CGPoint(x: b.midX + b.width * 0.05, y: b.midY - b.height * 0.03)
                marks(n) { i, p in
                    let t = (Double(i) + 0.75 + 0.3 * s.chance(i, 1)) / (Double(n) + 0.5), at = CGPoint(x: mid.x + (b.midX - mid.x) * t, y: mid.y + (b.midY - mid.y) * t)
                    p.addLines((0..<40).map { k in let a = Double(k) / 20 * .pi, w = t * (1 + 0.03 * sin(3 * a + s.chance(1, 2) * 6) + 0.015 * sin(5 * a)); return CGPoint(x: at.x + b.width / 2 * w * cos(a), y: at.y + b.height / 2 * w * sin(a)) }); p.closeSubpath()
                }
            } else {
                let isTall = b.height > b.width, l = isTall ? b.height : b.width, n = max(2, Int((isTall ? b.width : b.height) / 5))
                marks(n) { i, p in p.addLines((0...24).map { k in let t = CGFloat(k) / 24, y = (CGFloat(i) + 0.5) * 5 + 1.6 * sin(Double(t) * 7 + Double(i) * 0.7) * s.chance(i, 1); return isTall ? CGPoint(x: b.minX + y, y: b.minY + t * l) : CGPoint(x: b.minX + t * l, y: b.minY + y) }) }
            }
        default:
            // The other way and closer for the part beside it, so that two parts are told apart.
            let isOther = s.manner == "section2", gap: CGFloat = isOther ? 4.4 : 6, n = min(220, Int((b.width + b.height) / gap) + 1)
            marks(n) { i, p in
                let x = b.minX + CGFloat(i) * gap
                if isOther { p.move(to: CGPoint(x: x - b.height, y: b.minY)); p.addLine(to: CGPoint(x: x, y: b.maxY)) } else { p.move(to: CGPoint(x: x, y: b.minY)); p.addLine(to: CGPoint(x: x - b.height, y: b.maxY)) }
            }
        }
    }
    /// The parts with their numbers, in ruled rows. "kite; tail; string"
    private func list(_ s: ArtStroke, _ b: CGRect, _ c: inout GraphicsContext) {
        let names = s.item.text.split { ";,/\n".contains($0) }.map { $0.trimmingCharacters(in: .whitespaces).uppercased() }.filter { !$0.isEmpty }, row = b.height / CGFloat(names.count + 1), part = s.part(0.4, 1)
        var lines = Path()
        for i in 0..<names.count { lines.move(to: CGPoint(x: b.minX, y: b.minY + row * CGFloat(i + 1))); lines.addLine(to: CGPoint(x: b.minX + b.width * part, y: b.minY + row * CGFloat(i + 1))) }
        lines.move(to: CGPoint(x: b.minX + 22, y: b.minY + row)); lines.addLine(to: CGPoint(x: b.minX + 22, y: b.minY + row + (b.height - row) * part))
        Self.ink(lines, s, &c, 0.7)
        for i in 0...names.count where Double(i) / Double(names.count + 1) < part {
            let y = b.minY + row * (CGFloat(i) + 0.5)
            write(i == 0 ? "PARTS LIST" : names[i - 1], s, at: CGPoint(x: i == 0 ? b.midX : b.minX + 28, y: y), room: CGSize(width: b.width - (i == 0 ? 10 : 33), height: row), size: i == 0 ? 11 : 13, i == 0 ? .center : .leading, &c)
            if i > 0 { write("\(i)", s, at: CGPoint(x: b.minX + 11, y: y), room: CGSize(width: 20, height: row), size: 13, .center, &c) }
        }
    }
    private func write(_ t: String, _ s: ArtStroke, at: CGPoint, room: CGSize, size: CGFloat, _ anchor: UnitPoint, _ c: inout GraphicsContext) {
        let wide = Self.width(t, size), fits = min(1, room.width / max(1, wide), room.height / size / 1.02)
        c.draw(Text(verbatim: t).font(.custom(letters.font, size: size * fits)).foregroundStyle(s.tint.color), at: at, anchor: anchor)
    }
    private static func width(_ t: String, _ size: CGFloat) -> CGFloat { t.unicodeScalars.reduce(0) { $0 + size * ($1.value > 0x2e80 ? 1.03 : $1 == " " || $1 == "." || $1 == "I" ? 0.28 : 0.57) } }

    // MARK: Open lines

    private func open(_ s: ArtStroke, _ line: [CGPoint], _ now: [CGPoint], _ c: inout GraphicsContext) {
        let l = Brush.length(line), m = s.manner, end = now[now.count - 1]
        if s.isArrow, m != "leader" {
            // The shaft stops inside the head, so that the tip stays sharp.
            let head = min(13, max(7, l * 0.25)), shaft = ArtStroke.first(max(0, 1 - head * 0.8 / max(1, Brush.length(now))), of: now)
            Self.ink(ArtStroke.path(shaft), s, &c, m == "thin" || m == "center" ? 0.85 : 1.6, dash: m == "hidden" ? [6, 3] : m == "phantom" ? [13, 2.6, 2.4, 2.6, 2.4, 2.6] : m == "center" ? [14, 3, 2.5, 3] : [], cap: .butt)
            return tip(end, from: Self.before(now, head), head, s, &c)
        }
        switch m {
        case "thin": Self.ink(ArtStroke.path(now), s, &c, 0.8)
        case "hidden": Self.ink(ArtStroke.path(now), s, &c, 1.15, dash: [6, 3])
        case "center": Self.ink(ArtStroke.path(now), s, &c, 0.75, 0.9, dash: [14, 3, 2.5, 3])
        case "phantom": Self.ink(ArtStroke.path(now), s, &c, 0.95, 0.85, dash: [13, 2.6, 2.4, 2.6, 2.4, 2.6])
        case "leader":
            Self.ink(ArtStroke.path(now), s, &c, 0.8)
            c.fill(Path(ellipseIn: CGRect(x: line[0].x - 1.9, y: line[0].y - 1.9, width: 3.8, height: 3.8)), with: .color(s.tint.color))
        case "earth":
            Self.ink(ArtStroke.path(now), s, &c, 1.6)
            // Groups of three short lines, as soil is shown.
            let at = ArtStroke.even(now, step: 9)
            Self.ink(Path { p in for (i, q) in at.enumerated() where i % 5 < 3 { let l = 8.5 - CGFloat(i % 5) * 1.6; p.move(to: CGPoint(x: q.x + 4, y: q.y + 1)); p.addLine(to: CGPoint(x: q.x + 4 - l, y: q.y + 1 + l)) } }, s, &c, 0.7, 0.85)
        case "liquid":
            Self.ink(ArtStroke.path(now), s, &c, 1.5)
            guard l > 60, s.drawn > 0.5 else { return }
            let q = ArtStroke.even(line, step: l / 20).dropFirst(2).first { $0.x > 34 && $0.x < 566 } ?? line[0]
            Self.ink(Path { p in
                p.addLines([CGPoint(x: q.x, y: q.y - 1), CGPoint(x: q.x - 4.5, y: q.y - 8.5), CGPoint(x: q.x + 4.5, y: q.y - 8.5)]); p.closeSubpath()
                for (i, w) in [9.0, 5, 2].enumerated() { let y = q.y + 3.4 * CGFloat(i + 1); p.move(to: CGPoint(x: q.x - w, y: y)); p.addLine(to: CGPoint(x: q.x + w, y: y)) }
            }, s, &c, 0.8)
        case "break": Self.ink(zigzag(now, l), s, &c, 0.9)
        default:
            Self.ink(ArtStroke.path(now), s, &c, l < 14 ? 1 : l < 40 ? 1.25 : 1.5, join: s.isSmooth ? .round : .miter)
            if !s.isSmooth, line.count < 9 { Self.ink(past(line, by: min(5, l * 0.06), upTo: Self.pen(s)), s, &c, 0.8, 0.9) }
        }
    }
    /// A long line with a sharp Z in it here and there: something goes on that is not drawn.
    private func zigzag(_ now: [CGPoint], _ whole: CGFloat) -> Path {
        let gap = whole / max(1, (whole / 95).rounded()), l = Brush.length(now)
        guard now.count > 1, l > 0 else { return Path() }
        var out: [CGPoint] = [now[0]], far = gap / 2
        while far + 5 < l {
            let a = ArtStroke.first((far - 5) / l, of: now).last!, b = ArtStroke.first((far + 5) / l, of: now).last!, x = (b.x - a.x) / 10, y = (b.y - a.y) / 10
            out += [a, CGPoint(x: a.x + x * 3 - y * 8, y: a.y + y * 3 + x * 8), CGPoint(x: b.x - x * 3 + y * 8, y: b.y - y * 3 - x * 8), b]
            far += gap
        }
        return ArtStroke.path(out + [now[now.count - 1]])
    }
    /// The point that lies `far` before the end of a line.
    private static func before(_ p: [CGPoint], _ far: CGFloat) -> CGPoint { ArtStroke.first(max(0, 1 - far / max(0.001, Brush.length(p))), of: p).last ?? p[0] }
    /// A long slim head, filled.
    private func tip(_ at: CGPoint, from: CGPoint, _ size: CGFloat, _ s: ArtStroke, _ c: inout GraphicsContext) {
        let l = max(0.001, hypot(at.x - from.x, at.y - from.y)), x = (at.x - from.x) / l, y = (at.y - from.y) / l, w = size * 0.26, k = CGPoint(x: at.x - x * size, y: at.y - y * size)
        c.fill(ArtStroke.path([at, CGPoint(x: k.x - y * w, y: k.y + x * w), CGPoint(x: k.x + y * w, y: k.y - x * w)], closed: true), with: .color(s.tint.color))
    }
    /// From one extension line to the other, with a head at each end and the figure in a gap of it.
    private func dimension(_ s: ArtStroke, _ line: [CGPoint], _ now: [CGPoint], _ c: inout GraphicsContext) {
        let text = s.item.text.uppercased(), size = Pad.font(false, s.item), l = Brush.length(line), head = min(8, l * 0.3)
        if let f = Self.room(s) {
            // A figure too long for its place is written smaller, and the heads point inwards from outside when there is no room left for them.
            let isFlat = f.width >= f.height, full = Self.width(text, size), fits = min(1, max(0.7, (l - 2 * head - 14) / max(1, full))), wide = min(full * fits + 8, l - 2), isTight = wide > l - 2 * head - 2
            let a = line[0], b = line[1], u = CGPoint(x: (b.x - a.x) / l, y: (b.y - a.y) / l)
            Self.ink(Path { p in
                for q in [a, b] { if isFlat { p.move(to: CGPoint(x: q.x, y: f.minY)); p.addLine(to: CGPoint(x: q.x, y: f.maxY)) } else { p.move(to: CGPoint(x: f.minX, y: q.y)); p.addLine(to: CGPoint(x: f.maxX, y: q.y)) } }
            }, s, &c, 0.65, 0.8 * s.part(0, 0.2))
            let room = isFlat ? CGRect(x: f.midX - wide / 2, y: f.midY - size / 2, width: wide, height: size) : CGRect(x: f.midX - size / 2, y: f.midY - wide / 2, width: size, height: wide), done = l * Self.pen(s), stop = (l - wide) / 2
            // The sheet is bare behind the figure, so it is read also on top of other lines.
            Self.bare(Path(room), &c)
            func at(_ t: CGFloat) -> CGPoint { CGPoint(x: a.x + u.x * t, y: a.y + u.y * t) }
            if isTight {
                Self.ink(Path { p in p.move(to: at(-head - 5)); p.addLine(to: at(-head)); if done >= l { p.move(to: at(l + head)); p.addLine(to: at(l + head + 5)) } }, s, &c, 0.75)
            } else {
                Self.ink(Path { p in
                    p.move(to: at(min(done, head))); p.addLine(to: at(min(done, stop)))
                    if done > l - stop { p.move(to: at(l - stop)); p.addLine(to: at(min(done, l - head))) }
                }, s, &c, 0.75)
            }
            if done > head { tip(a, from: isTight ? at(-head) : b, head, s, &c) }
            if done >= l { tip(b, from: isTight ? at(l + head) : a, head, s, &c) }
            // Upright it is read from the right.
            guard s.drawn > 0.6 else { return }
            var g = c
            g.translateBy(x: f.midX, y: f.midY)
            if !isFlat { g.rotate(by: .degrees(-90)) }
            g.clip(to: Path(CGRect(x: -wide / 2 - 4, y: -20, width: (wide + 8) * s.part(0.6, 1), height: 40)))
            return write(text, s, at: .zero, room: CGSize(width: wide - 4, height: 40), size: size, .center, &g)
        }
        Self.ink(ArtStroke.path(now), s, &c, 0.75)
        tip(line[0], from: ArtStroke.first(min(1, head / l), of: line).last ?? line[1], head, s, &c)
        if s.drawn > 0.94 { tip(line[line.count - 1], from: Self.before(line, head), head, s, &c) }
        guard line.count == 2 else { return }
        let x = (line[1].x - line[0].x) / l * 6, y = (line[1].y - line[0].y) / l * 6
        Self.ink(Path { p in for q in [line[0], line[1]] { p.move(to: CGPoint(x: q.x - y, y: q.y + x)); p.addLine(to: CGPoint(x: q.x + y, y: q.y - x)) } }, s, &c, 0.65)
    }
    /// Windows, planks, leaves, stars: thin, one after the other. What has an inside hides what is behind it.
    private func pieces(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let all = s.pieces, shown = all.prefix(Int((Double(all.count) * s.drawn).rounded(.up)))
        var lines = Path(), insides = Path(), dots = Path()
        for piece in shown { for l in piece {
            if s.many?.what == .dot { dots.addEllipse(in: CGRect(x: l.points[0].x - 1.1, y: l.points[0].y - 1.1, width: 2.2, height: 2.2)); continue }
            let p = l.smooth ? Brush.curve(l.points, closed: l.closed) : l.points
            lines.addLines(p)
            if l.closed { lines.closeSubpath(); insides.addLines(p); insides.closeSubpath() }
        } }
        if s.many?.isArea == true { Self.bare(insides, &c, squared: false) }
        c.fill(dots, with: .color(s.tint.color.opacity(0.9)))
        Self.ink(lines, s, &c, 0.85, 0.95)
    }
}

import SwiftUI
import Accelerate

/// Colored paper, cut with scissors and laid on each other in a deep frame: every stroke is a sheet with a grain, a cut edge that catches the light, and a shadow as long as it stands high.
struct CutPaperArt: Art {
    let guide = ArtGuide(
        role: "a master of layered cut paper, who builds deep pictures and lovable paper puppets with nothing but scissors, painted papers and glue",
        craft: """
        PAPER CUT-OUT. The page is a deep frame with sheets of paper standing one behind the other in it, lit from the top left. The app gives every piece its grain, its bright cut edge and its shadow. You decide SHAPES, LAYERS and PAPERS.
          - EVERYTHING IS A CUT PIECE. No outlines, no contour lines, no thin marks for grass, bark or fur: cut a shape instead. Nearly all strokes are "cs" (round, for bodies, heads, hills, leaves, clouds) or "c" (sharp, for ears, beaks, roofs, kites). Silhouettes that would be known as a black shadow alone. Exaggerate: big heads, small paws, sweeping tails, fat leaves.
          - "s" IS HOW HIGH A PIECE STANDS, 1 to 5; its shadow gets longer: 1 lies flat (eyes, cheeks, spots, inner ears), 2 normal, 3 stands off (heads, arms, crowns, near hills), 4 and 5 far in front (what frames the scene at the very front). Pieces that lie on each other in ONE body never have the same colour: change it a little, lighter or darker, so that each is seen. On an open line "o" or "os" and on an arrow, "s" is instead how WIDE the strip of paper is, in the numbers of the page: 4 a string, 8 a stalk, 26 to 40 an arm or leg, 14 an arrow. A strip gets narrower to its end.
          - "m" IS THE PAPER. Every page mixes at least four of them, each where it says something:
            plain: smooth colored card, for skies, faces, eyes, small things.
            tissue: tissue paper painted by hand with broad streaky strokes of "d" over "c", for the big sheets that should live: water, fur, trunks, leaves, sunset, lava. The streaks follow the long side. "d" is a near colour, lighter or a neighbour, such as orange over red, teal over blue.
            torn: torn by hand, with a rough WHITE edge of fibres: clouds, foam of waves, snow, smoke, far mountains, breaking rock.
            dots, stripes: printed with "d": clothes, kites, mushrooms, fields, blankets, a scarf. One or two in a picture, never on a face.
            fold: creased along its middle, one half in light and one in shade, "d" the colour of the shaded half: one leaf, a wing, a kite, a petal, a boat, a tent, a roof, a peak: things that are alike on both sides, never the ground.
            curl: bent round like a roll, light in the middle: trunks, tails, legs, snakes, horns, towers.
            fringe: the edge snipped into a fringe all around: a mane, fur, feathers, a bushy tail, a tuft or a bank of grass, a fire.
            hole: NOT a piece but a hole cut into the sheets below it, with the shadow inside; "c" is what is seen deep in it. For a hollow in a tree, a cave, a window, the chamber in a volcano, the inside of what is cut open.
          - LAYERS MAKE THE SPACE. From back to front: a sky of 3 to 5 stacked bands, the first a box over the whole page, each next one a wide "cs" with a waved upper edge from x 0 to 1000 that runs down to the bottom, its colour one step on (such as rose, coral, apricot, butter); then far hills, pale and near the colour of the sky; middle hills stronger; the ground; the characters; and at the very front, "s" 5, something dark and large that is cut off by the edge of the page: a branch with leaves in a top corner, or in a bottom corner 3 to 5 big single leaves or blades, each a slim pointed "cs" of its own that grows from below the page and bends another way, fold or plain. It never covers a face. Every sheet reaches far under the one before it.
          - A SUN or MOON is 3 discs on each other, the biggest behind and closest to the sky, "s" 1, 2, 2; the craters of a moon are flat pieces a step darker. WATER is 3 to 5 sheets over the whole width with waved upper edges (6 to 9 points, 15 to 30 up and down), each lower and darker or lighter than the last, two of them tissue, the shore one torn. No lines on it; a light on it is 3 or 4 flat lens shapes.
          - A TREE: a strong trunk with 2 or 3 thick boughs in one "cs" of tissue or curl, wide at the roots; a crown of 4 to 6 big round sheets that overlap like clouds, dark ones behind, light ones in front, "s" 2 then 3; then 2 scatters of leaves over them in other greens or golds, their areas a little larger than the crown, so that leaves stand out over its edge.
          - scatter IS CUT SNIPPETS, no lines: "dash" pointed LEAVES turned every way (foliage, leaves that fall, a meadow), "dot" round confetti (snow, blossoms, bubbles, spray, sparks), "star" stars, "wave" thin crescents (ripples), "tree" little trees with a trunk for a far wood. "size" 18 to 44, "n" 8 to 45. Always over an area that is given by numbers, never []. rows are windows, bricks or planks of paper.
          - A CHARACTER IS A PUPPET of 10 to 16 clever pieces, each tucked 15 to 25 under the next, in this order: tail, far leg or arm, body, belly or shirt, near legs, neck or scarf, ears, inner ears, head, mask or cheeks, eyes, light in the eyes, nose, mouth, blush. It is LARGE, the head at least 170 wide for the main one. It looks to where the story is, the body leaning, never stiff.
          - THE FACE is what everybody loves. For a head W wide with its middle at 0,0: eyes low and far apart, at x -0.2 W and +0.2 W, y +0.02 W, dark ovals 0.12 W wide and 0.15 W high, each with a white dot of 0.045 W near its top left, which is NEVER left out, as it makes them alive; with lids or lashes when it is tired or sweet: a leaf shape of the colour of the head over the top half of the eye. Nose at y +0.2 W, a round triangle 0.15 W wide. Mouth right below: a smile "os" of 3 points, 0.16 W wide, "s" 5, or an open one: a half moon with a red tongue in it. Blush: flat ovals 0.15 W by 0.1 W at x -0.33 W and +0.33 W, y +0.14 W, both or none. Nose and mouth are two pieces. Face before finery: leave out a shoe rather than a light in an eye. Two eyes always, unless it is seen right from the side.
            A fox: the head a "cs" shield, wide at the cheeks, with a soft point at the chin: [-0.5W,-0.05W, -0.3W,-0.32W, 0,-0.36W, 0.3W,-0.32W, 0.5W,-0.05W, 0.25W,0.26W, 0,0.42W, -0.25W,0.26W]; ears "c" 0.3 W wide and 0.4 W high BEHIND it, "fold", with dark ones in them; two cream cheeks "cs", each a drop from the side of the face to the nose; tail longer than the body, tissue, with a cream tip, a pointed drop. A dog has hanging ears IN FRONT of the head and a pale snout; an owl a wide round head without neck, two big cream discs with eyes of three circles, a "fold" beak, wings "fold" and small half round feathers on the breast; a cat, a bear, a rabbit by their ears.
            A SITTING ANIMAL, seen from the front, with its head W wide at 0,0: the body a "cs" pear from y 0.25W to 1.35W, 0.45W wide at the neck and 0.85W at the hips; a haunch at each side, an oval 0.36W wide around y 1.08W, in a slightly other tone; the breast a pale drop; two front legs side by side down the middle, each a "cs" 0.17W wide from y 0.65W to 1.34W in a darker tone, and a small oval paw under each; the tail comes out behind a hip and sweeps up beside the body. Walking or running: seen from the side, the body a long bean, four legs that swing, head and tail up.
            People: hair as one big shape behind the head and a second one, the fringe, over the forehead; head an oval, skin in warm natural tones, ears; neck; clothes in one bold patterned sheet; arms and legs strips that bend at the elbow ("os" with 3 points) and end in a round hand or a shoe; hair, scarf and skirt blow with the wind.
          - LIGHT comes from choice of paper, not from shading: warm pale sheets behind, deep ones in front, and the main character in the ONE colour that nothing else on the page has. At NIGHT sheets are midnight blue, indigo and plum, never black; the moon and lit windows are the only warm light, stars are cut snippets, and green things that come over from the day are recoloured to deep blue-green.
          - AN EXPLANATION is a paper model cut open: strata as stacked sheets, a hole for what is inside, tissue for what flows and glows, strips with "a" as arrows of a strong colour, and names on calm pale places beside it. Big, few, clear.
          - COMPOSITION: one big idea on the page. The main one fills a third of the page or more, its face about on a third of the width, with calm paper around the head; strings, arms and branches begin where they are held or grow and cross nobody's face or body; two characters stand clear of each other with paper between them, and a hand that holds something is in front, in free sky.
        """,
        colorRule: "Choose a family of 6 to 8 paper colours for the page before you begin, with one light, one dark and one that glows, each used in 2 or 3 steps from far to near. Rich and warm like dyed paper, such as #F2A65A, #E4572E, #2E5E4E, #1F3A5F, #F6E7C8, #C8553D, #7A9E7E; neither neon nor gray; the darkest is #2A2733. \"d\" is a second colour only with tissue, dots, stripes and fold, else \"\".",
        manners: ["plain", "tissue", "torn", "dots", "stripes", "fold", "curl", "fringe", "hole"], hasSecond: true, hasSize: true,
        strokes: 22, points: 12, steps: "5 to 8", without: ["hatch"])
    let letters = ArtLetters(font: "Futura-CondensedExtraBold", color: Shade(46, 40, 52).color, halo: Shade(251, 245, 231).color, titleSize: 22)
    private static let card = Shade(246, 238, 222), dusk = Shade(34, 22, 44)

    func margin(_ s: ArtStroke) -> CGFloat { 30 + CGFloat(s.many?.size ?? 0) * ArtStroke.wide * 0.7 }

    // MARK: Painting

    func paint(_ s: ArtStroke, _ c: inout GraphicsContext) {
        if s.many != nil { return snippets(s, &c) }
        let sheet = PaperSheet.of(s)
        guard !sheet.shape.isEmpty else { return }
        let at = sheet.corner(s), small = max(sheet.box.width, sheet.box.height)
        c.translateBy(x: at.x, y: at.y)
        if sheet.isStrip {
            // A strip is rolled out along its way.
            if s.drawn < 1 {
                let way = PaperSheet.way(s).map { CGPoint(x: $0.x - at.x, y: $0.y - at.y) }
                c.clip(to: ArtStroke.path(ArtStroke.first(s.part(0, 0.92), of: way)).strokedPath(StrokeStyle(lineWidth: sheet.wide + 24, lineCap: .butt, lineJoin: .round)))
            }
            return lay(sheet, s, lift: 0, &c)
        }
        if sheet.manner == .hole {
            // It is cut out, from the top to the bottom.
            if s.drawn < 1 { c.clip(to: Path(CGRect(x: -30, y: -30, width: sheet.box.width + 60, height: 30 + (sheet.box.height + 30) * Self.out(s.drawn)))) }
            return hole(sheet, s, &c)
        }
        // A snippet is laid down by hand: it comes from above, a little turned, and its shadow draws in below it. A sheet that ends at the edge of the page is pushed in from there.
        let up = 1 - Self.out(s.part(0, 0.8))
        if up > 0 {
            if let from = sheet.from { c.translateBy(x: from.x * up, y: from.y * up) } else {
                c.opacity = s.part(0, 0.12)
                let m = CGPoint(x: sheet.box.midX, y: sheet.box.midY), k = 1 + min(0.22, 16 / max(1, small)) * up
                c.translateBy(x: m.x - 5 * up, y: m.y - 9 * up)
                c.scaleBy(x: k, y: k)
                if small < 160 { c.rotate(by: .degrees((s.chance(1) - 0.5) * 22 * up)) }
                c.translateBy(x: -m.x, y: -m.y)
            }
        }
        lay(sheet, s, lift: up, &c)
    }
    private static func out(_ t: Double) -> Double { 1 - pow(1 - t, 3) }

    /// One piece of paper with its shadow. `lift`: how far it still is above its place.
    private func lay(_ p: PaperSheet, _ s: ArtStroke, lift: Double, _ c: inout GraphicsContext) {
        if let shadow = p.shadow {
            var under = c
            if lift > 0 { under.translateBy(x: 5 * lift, y: 9 * lift); under.opacity *= 1 - 0.45 * lift }
            under.draw(Image(decorative: shadow.image, scale: 1), in: shadow.box)
        }
        let base = p.colour, tiny = min(p.box.width, p.box.height) < 7
        // The thickness of the paper, on the side that lies in the shade.
        let deep = min(0.85, 0.28 + 0.17 * p.level)
        if !tiny { c.fill(p.shape.offsetBy(dx: deep * 0.6, dy: deep), with: .color(base.mixed(0.42, of: Self.dusk).color)) }
        if p.manner == .torn { c.fill(p.shape, with: .color(base.mixed(0.86, of: Shade(255, 253, 246)).color)) }
        let face = p.face ?? p.shape
        var on = c
        c.fill(face, with: .color(base.color))
        on.clip(to: p.shape)
        if p.manner == .torn { Self.grain(p, s, &on, strength: 1) }
        on.clip(to: face)
        surface(p, s, &on)
        if !tiny { Self.grain(p, s, &on, strength: min(1, 0.3 + min(p.box.width, p.box.height) / 60) * (base.light < 0.3 ? 0.65 : 1)) }
        light(p, base, tiny: tiny, &on)
    }

    /// What is on the paper: paint, print, a crease or a bend.
    private func surface(_ p: PaperSheet, _ s: ArtStroke, _ c: inout GraphicsContext) {
        let b = p.box, base = p.colour, far = hypot(b.width, b.height) / 2 + 20
        /// Turned so that x runs along the long side, around the middle.
        func along() -> GraphicsContext { var t = c; t.translateBy(x: p.middle.x, y: p.middle.y); t.rotate(by: .radians(p.turn)); return t }
        switch p.manner {
        case .tissue:
            var t = along()
            if let tile = PaperTile.tissue(base, p.second) {
                let o = CGPoint(x: s.chance(3) * 400, y: s.chance(4) * 300)
                t.fill(Path(CGRect(x: -far, y: -far, width: far * 2, height: far * 2)), with: .tiledImage(Image(decorative: tile, scale: 1), origin: CGPoint(x: -far - o.x, y: -far - o.y), sourceRect: CGRect(x: 0, y: 0, width: 1, height: 1), scale: 1 / PaperTile.tissueScale * p.tissueSize))
            }
        case .dots:
            let gap = max(5.5, min(17, min(b.width, b.height) / 5.5)), n = Int(far / gap) + 1
            let t = along()
            t.fill(Path { d in for y in -n...n { for x in -n...n {
                let i = y * 97 + x, r = gap * (0.25 + 0.04 * s.chance(i, 5))
                d.addEllipse(in: CGRect(x: (CGFloat(x) + (y % 2 == 0 ? 0 : 0.5)) * gap - r + (s.chance(i, 6) - 0.5) * 0.9, y: CGFloat(y) * gap * 0.87 - r + (s.chance(i, 7) - 0.5) * 0.9, width: 2 * r, height: 2 * r))
            } } }, with: .color(p.second.color))
        case .stripes:
            let gap = max(6, min(22, max(b.width, b.height) / 8)), n = Int(far / gap) + 1
            let t = along()
            t.fill(Path { d in for x in -n...n {
                let o = CGFloat(x) * gap, w = gap * (0.44 + 0.08 * s.chance(x, 5)), e = (0..<4).map { (s.chance(x * 9 + $0, 6) - 0.5) * gap * 0.12 }
                d.addLines([CGPoint(x: o + e[0], y: -far), CGPoint(x: o + w + e[1], y: -far), CGPoint(x: o + w + e[2], y: far), CGPoint(x: o + e[3], y: far)]); d.closeSubpath()
            } }, with: .color(p.second.color))
        case .fold:
            // The side that looks to the light is bright, the other is in shade, darkest at the crease.
            var t = along()
            let shadeIsBelow = cos(p.turn) * 0.8 - sin(p.turn) * 0.6 > 0, side: CGFloat = shadeIsBelow ? 1 : -1, half = max(4, p.across / 2)
            let low = CGRect(x: -far, y: shadeIsBelow ? 0 : -far, width: far * 2, height: far)
            t.fill(Path(low), with: .color((s.paint.other == nil ? base.mixed(0.2, of: Self.dusk) : p.second.mixed(0.06, of: Self.dusk)).color))
            t.scaleBy(x: 1, y: side)
            t.draw(PaperTile.crease, in: CGRect(x: -far, y: -half, width: far * 2, height: half * 2))
            t.fill(Path(CGRect(x: -far, y: -0.65, width: far * 2, height: 0.6)), with: .color(.white.opacity(0.4)))
        case .curl:
            var t = along()
            let half = max(3, p.across / 2 * 1.05)
            if cos(p.turn) * 0.8 - sin(p.turn) * 0.6 <= 0 { t.scaleBy(x: 1, y: -1) }
            t.fill(Path(CGRect(x: -far, y: half - 0.5, width: far * 2, height: far)), with: .color(Self.dusk.color.opacity(0.5)))
            t.draw(PaperTile.roll, in: CGRect(x: -far, y: -half, width: far * 2, height: half * 2))
        case .fringe:
            // The cuts run on into the sheet.
            c.stroke(p.cuts, with: .color(base.mixed(0.45, of: Self.dusk).color.opacity(0.5)), lineWidth: 0.45)
            c.stroke(p.cuts.offsetBy(dx: 0.5, dy: 0.25), with: .color(base.lighter(0.4).color.opacity(0.6)), lineWidth: 0.35)
        default: break
        }
        // No sheet is lit quite evenly.
        let soft = max(b.width, b.height) > 420 ? 0.5 : 1.0
var g = c
        g.opacity *= soft
        g.draw(PaperTile.daylight, in: b.insetBy(dx: -8, dy: -8))
    }
    /// The cut edge: a thin light line, bright where it looks to the light.
    private func light(_ p: PaperSheet, _ base: Shade, tiny: Bool, _ c: inout GraphicsContext) {
        let edge = p.face ?? p.shape
        if tiny { return c.stroke(edge, with: .color(base.lighter(0.35).color.opacity(0.35)), lineWidth: 0.5) }
        c.stroke(edge, with: .color(base.lighter(0.42).color.opacity(0.55)), lineWidth: 0.9)
        guard p.manner != .torn else { return }
        // Only what lies between the piece and the same piece moved a little: a crescent on the side of the light, another on the side of the shade.
        let far = 0.55 + 0.12 * p.level
        func crescent(_ d: CGFloat) -> Path { Path { $0.addPath(edge); $0.addPath(edge.offsetBy(dx: d * 0.7, dy: d)) } }
        c.fill(crescent(far), with: .color(.white.opacity(base.light > 0.8 ? 0.85 : 0.5)), style: FillStyle(eoFill: true))
        c.fill(crescent(-far * 0.8), with: .color(Self.dusk.color.opacity(0.2)), style: FillStyle(eoFill: true))
    }
    private static func grain(_ p: PaperSheet, _ s: ArtStroke, _ c: inout GraphicsContext, strength: Double) {
        guard let tile = PaperTile.grain else { return }
        var g = c
        g.opacity *= strength
        g.fill(Path(p.box.insetBy(dx: -30, dy: -30)), with: .tiledImage(Image(decorative: tile, scale: 1), origin: CGPoint(x: s.chance(1, 2) * -200, y: s.chance(2, 2) * -200), sourceRect: CGRect(x: 0, y: 0, width: 1, height: 1), scale: 1 / PaperTile.grainScale))
    }
    /// A hole in the sheets below: what is seen in it lies deep, in the shadow of its edge.
    private func hole(_ p: PaperSheet, _ s: ArtStroke, _ c: inout GraphicsContext) {
        // The far edge catches the light.
        c.fill(p.shape.offsetBy(dx: 0.7, dy: 1), with: .color(p.colour.mixed(0.7, of: Shade(255, 248, 235)).color))
        c.fill(p.shape, with: .color(p.colour.color))
        var on = c
        on.clip(to: p.shape)
        Self.grain(p, s, &on, strength: 1)
        if let shadow = p.shadow { on.draw(Image(decorative: shadow.image, scale: 1), in: shadow.box) }
    }

    // MARK: Many small ones

    private func snippets(_ s: ArtStroke, _ c: inout GraphicsContext) {
        let p = PaperSnippets.of(s), at = p.corner(s), n = p.all.count
        guard n > 0 else { return }
        c.translateBy(x: at.x, y: at.y)
        // One after the other is laid down.
        let now = s.drawn * (Double(n) + 3), first = s.drawn >= 1 ? n : max(0, min(n, Int(now) - 2))
        if first == n { if let shadow = p.shadow { c.draw(Image(decorative: shadow.image, scale: 1), in: shadow.box) } } else {
            // Until all lie there each has a plain one of its own.
            for i in 0..<first { for d in [0.8, 1.5, 2.2] { c.fill(p.all[i].shape.offsetBy(dx: d * 0.7, dy: d), with: .color(Self.dusk.color.opacity(0.16))) } }
        }
        for i in 0..<n {
            let one = p.all[i], up = i < first ? 0 : 1 - Self.out(min(1, max(0, (now - Double(i)) / 3)))
            guard up < 1 else { break }
            var on = c
            if up > 0 {
                on.translateBy(x: one.at.x - 3 * up, y: one.at.y - 8 * up); on.scaleBy(x: 1 + 0.5 * up, y: 1 + 0.5 * up); on.rotate(by: .degrees(50 * up)); on.translateBy(x: -one.at.x, y: -one.at.y)
                on.opacity = min(1, (1 - up) * 2)
                on.fill(one.shape.offsetBy(dx: 1 + 3 * up, dy: 1.6 + 7 * up), with: .color(Self.dusk.color.opacity(0.22)))
            }
            on.fill(one.shape.offsetBy(dx: 0.3, dy: 0.5), with: .color(one.colour.mixed(0.4, of: Self.dusk).color))
            on.fill(one.shape, with: .color(one.colour.color))
            if let dark = one.dark { on.fill(dark, with: .color(one.darkColour.color)) }
            on.stroke(one.shape, with: .color(one.colour.lighter(0.5).color.opacity(0.55)), lineWidth: 0.35)
        }
        if s.drawn >= 1, p.size > 5, let tile = PaperTile.grain {
            var on = c
            on.clip(to: Path { q in for one in p.all { q.addPath(one.shape) } })
            on.fill(Path(p.box.insetBy(dx: -p.size, dy: -p.size)), with: .tiledImage(Image(decorative: tile, scale: 1), scale: 1 / PaperTile.grainScale))
        }
    }

    // MARK: The frame

    func ground(_ size: CGSize, _ c: inout GraphicsContext) {
        PaperTile.warm
        let all = Path(CGRect(origin: .zero, size: size))
        c.fill(all, with: .color(Self.card.color))
        if let tile = PaperTile.grain { c.fill(all, with: .tiledImage(Image(decorative: tile, scale: 1), scale: 1 / PaperTile.grainScale)) }
    }
    /// The page is seen through a window cut into thick card, whose shadow falls on the picture.
    func finish(_ size: CGSize, _ c: inout GraphicsContext) {
        let f = PaperFrame.of(size)
        if let shadow = f.shadow { c.draw(Image(decorative: shadow.image, scale: 1), in: shadow.box) }
        c.fill(f.rim, with: .color(Shade(255, 252, 244).color), style: FillStyle(eoFill: true))
        c.fill(f.card, with: .color(Self.card.color), style: FillStyle(eoFill: true))
        if let tile = PaperTile.grain { c.fill(f.card, with: .tiledImage(Image(decorative: tile, scale: 1), scale: 1 / PaperTile.grainScale), style: FillStyle(eoFill: true)) }
        c.stroke(f.window, with: .color(Shade(176, 158, 134).color.opacity(0.55)), lineWidth: 0.4)
    }
    /// A torn strip of paper for the title.
    func plate(_ r: CGRect, _ c: inout GraphicsContext) {
        let p = PaperSheet.plate(CGSize(width: r.width + 22, height: r.height + 5))
        c.translateBy(x: r.minX - 11, y: r.minY - 2)
        if let shadow = p.shadow { c.draw(Image(decorative: shadow.image, scale: 1), in: shadow.box) }
        c.fill(p.shape, with: .color(Shade(255, 253, 248).color))
        c.fill(p.face ?? p.shape, with: .color(Shade(251, 245, 231).color))
        if let tile = PaperTile.grain { c.fill(p.shape, with: .tiledImage(Image(decorative: tile, scale: 1), scale: 1 / PaperTile.grainScale)) }
    }
    func words(_ s: ArtStroke) -> Color {
        let on = PaperSheet.colour(s), dark = Shade(46, 40, 52), light = Shade(255, 250, 238)
        return (on.contrast(dark) >= on.contrast(light) ? dark : light).color
    }
    /// The hand holds the piece it lays down, and pushes a sheet in at its edge.
    func hand(_ s: ArtStroke) -> CGPoint? {
        if s.many != nil {
            let p = PaperSnippets.of(s), at = p.corner(s)
            guard !p.all.isEmpty else { return nil }
            let one = p.all[min(p.all.count - 1, max(0, Int(s.drawn * Double(p.all.count))))].at
            return CGPoint(x: at.x + one.x, y: at.y + one.y)
        }
        let p = PaperSheet.of(s)
        guard !p.isStrip, p.manner != .hole else { return nil }
        let up = 1 - Self.out(s.part(0, 0.8)), b = s.bounds
        if let from = p.from {
            let lead = CGPoint(x: from.x > 0 ? b.minX : from.x < 0 ? b.maxX : b.midX, y: from.y > 0 ? b.minY : from.y < 0 ? b.maxY : b.midY)
            return CGPoint(x: min(596, max(4, lead.x + from.x * up)), y: min(371, max(4, lead.y + from.y * up)))
        }
        return CGPoint(x: b.midX - 5 * up, y: b.midY - 9 * up)
    }
}

// MARK: Cut once

/// What is worked out once for a piece: where the scissors went, its shadow, and which way it lies. Everything from its own corner, so that it can be moved.
final class PaperSheet {
    enum Manner: String { case plain, tissue, torn, dots, stripes, fold, curl, fringe, hole }
    var shape = Path(), face: Path?, cuts = Path(), shadow: PaperShadow?, box = CGRect.zero, manner = Manner.plain, level = 2.0, isStrip = false, wide: CGFloat = 0
    /// Where a sheet that ends at the edge of the page is pushed in from.
    var from: CGPoint?
    var middle = CGPoint.zero, turn = 0.0, across: CGFloat = 0
    var colour = Shade.cream, second = Shade.cream
    var tissueSize: CGFloat { min(1, max(0.42, max(box.width, box.height) / 260)) }
    func corner(_ s: ArtStroke) -> CGPoint { s.bounds.origin }

    private static let known = PaperShelf<PaperSheet>(most: 260, bytes: 70_000_000) { $0.shadow?.bytes ?? 0 }
    static func of(_ s: ArtStroke) -> PaperSheet {
        let way = Self.way(s), o = way.dropFirst().reduce(way.first ?? .zero) { CGPoint(x: min($0.x, $1.x), y: min($0.y, $1.y)) }
        var h = Hasher()
        // Rounded, as a piece that was moved has the same shape but for the last figures. A little off, as many places lie just between two round ones.
        for p in way { h.combine(Int(((p.x - o.x) * 50 + 0.137).rounded())); h.combine(Int(((p.y - o.y) * 50 + 0.137).rounded())); h.combine(edge(p)) }
        h.combine(s.item.paint); h.combine(s.item.color); h.combine(s.isFilled); h.combine(s.isArrow); h.combine(s.item.isChart)
        return known.get(h.finalize()) { PaperSheet(s, way, o) }
    }
    /// A thin strip that turns, such as a smile, is bent and has no corner, however it was asked for.
    static func way(_ s: ArtStroke) -> [CGPoint] {
        let p = s.corners
        guard !s.isFilled, !s.isArrow, !s.item.isChart, s.size > 0, s.size < 14, p.count == 3 else { return s.way }
        let m = CGPoint(x: 2 * p[1].x - (p[0].x + p[2].x) / 2, y: 2 * p[1].y - (p[0].y + p[2].y) / 2)
        return (0...24).map { let t = CGFloat($0) / 24, u = 1 - t; return CGPoint(x: u * u * p[0].x + 2 * u * t * m.x + t * t * p[2].x, y: u * u * p[0].y + 2 * u * t * m.y + t * t * p[2].y) }
    }
    /// At which edges of the page a point lies.
    private static func edge(_ p: CGPoint) -> Int { (p.x < 1.5 ? 1 : p.x > ArtStroke.wide - 1.5 ? 2 : 0) + (p.y < 1.5 ? 4 : p.y > ArtStroke.wide * Pad.height - 1.5 ? 8 : 0) }
    /// No two sheets of one colour are dyed quite alike.
    static func colour(_ s: ArtStroke) -> Shade {
        var base = s.tint
        if s.item.paint == nil, let c = s.item.color {
            base = switch c { case .red: Shade(214, 72, 56); case .orange: Shade(236, 140, 62); case .yellow: Shade(240, 192, 80); case .green: Shade(92, 146, 92); case .teal: Shade(62, 148, 146); case .blue: Shade(66, 118, 176); case .purple: Shade(130, 96, 160); case .pink: Shade(230, 134, 146); case .brown: Shade(140, 92, 64) }
        }
        // Painted tissue is uneven by itself, and sheets of the same colours share one picture.
        guard !s.item.isChart, s.manner != "tissue" else { return base }
        let a = (s.chance(11) - 0.5) * 0.07
        return a > 0 ? base.lighter(a) : base.darker(-a)
    }
    /// The colour of the print: the asked one, or the same paper some steps lighter or darker.
    private static func print(_ s: ArtStroke, _ base: Shade) -> Shade { s.paint.other == nil ? base.light > 0.55 ? base.mixed(0.22, of: Shade(120, 50, 30)) : base.lighter(0.26) : s.second }

    private init() {}
    private init(_ s: ArtStroke, _ full: [CGPoint], _ o: CGPoint) {
        guard full.count > 1 else { return }
        (colour, manner) = (Self.colour(s), Manner(rawValue: s.manner) ?? .plain)
        second = Self.print(s, colour)
        var way = full.map { p -> CGPoint in
            // Over the edge of the page, so that no cut edge is seen there.
            let e = Self.edge(p)
            guard s.isFilled else { return CGPoint(x: p.x - o.x, y: p.y - o.y) }
            return CGPoint(x: p.x - o.x + (e & 1 > 0 ? -18 : e & 2 > 0 ? 18 : 0), y: p.y - o.y + (e & 4 > 0 ? -18 : e & 8 > 0 ? 18 : 0))
        }
        func size(_ p: [CGPoint]) -> CGRect { p.dropFirst().reduce(CGRect(origin: p[0], size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) } }
        if s.isFilled {
            level = min(5, max(1, s.size > 0 ? s.size : 2))
            let sides = full.reduce(0) { $0 | Self.edge($1) }, b = size(way)
            // Pushed in from the edge where it lies, the lower one first, as the ground does.
            if b.width > 240 || b.height > 240 {
                if sides & 8 > 0, sides & 4 == 0 { from = CGPoint(x: 0, y: b.height) } else if sides & 4 > 0, sides & 8 == 0 { from = CGPoint(x: 0, y: -b.height) } else if sides & 1 > 0 { from = CGPoint(x: -b.width, y: 0) } else if sides & 2 > 0 { from = CGPoint(x: b.width, y: 0) }
            }
        } else {
            isStrip = true
            wide = s.item.isChart ? 2 : max(1.6, min(60, (s.size > 0 ? s.size : s.isArrow ? 14 : 8) * 0.6))
            level = wide < 4 ? 1.3 : 2.2
            way = Self.strip(way, wide, isArrow: s.isArrow, isEven: s.item.isChart || wide < 4)
        }
        box = size(way)
        let least = min(box.width, box.height)
        if !s.item.isChart { way = Self.scissors(way, far: min(0.35, least * 0.012), s) }
        lie(way)
        if manner == .fold, s.isFilled, !s.isSmooth { crease(s.corners.map { CGPoint(x: $0.x - o.x, y: $0.y - o.y) }) }
        switch manner {
        case .torn:
            let out = Self.tear(way, s, least)
            (shape, face) = (ArtStroke.path(out.0, closed: true), ArtStroke.path(out.1, closed: true))
        case .fringe:
            let out = Self.snip(way, s, least)
            (shape, cuts) = (ArtStroke.path(out.0, closed: true), out.1)
        default: shape = ArtStroke.path(way, closed: true)
        }
        if manner == .hole { shadow = PaperShadow.inside(shape, box, level: max(3, level)) } else {
            // A small piece cannot stand high.
            shadow = PaperShadow.under(shape, box, level: min(level, max(0.5, least / 9)))
        }
    }
    static func plate(_ size: CGSize) -> PaperSheet {
        plates.get(Int(size.width * 4) * 4096 + Int(size.height * 4)) {
            let p = PaperSheet(), s = ArtStroke(item: PadItem(shape: .box(CGRect(x: 0, y: 0, width: size.width / 600, height: size.height / 600), round: false), text: "", color: nil, isQuiet: false), frame: nil)
            let way = [CGPoint(x: 2, y: 1), CGPoint(x: size.width, y: 0), CGPoint(x: size.width - 3, y: size.height), CGPoint(x: 0, y: size.height - 1.5)], out = tear(way, s, 60)
            (p.shape, p.face, p.box) = (ArtStroke.path(out.0, closed: true), ArtStroke.path(out.1, closed: true), CGRect(origin: .zero, size: size))
            p.shadow = PaperShadow.under(p.shape, p.box, level: 2.4)
            return p
        }
    }
    private static let plates = PaperShelf<PaperSheet>(most: 12, bytes: 4_000_000) { $0.shadow?.bytes ?? 0 }

    /// Which way it lies: its long axis through its middle, and how far it reaches across.
    private func lie(_ p: [CGPoint]) {
        let e = ArtStroke.even(p, step: max(1, Brush.length(p) / 160), closed: true), n = CGFloat(max(1, e.count))
        // The middle of the area, not of the corners.
        var a: CGFloat = 0, mx: CGFloat = 0, my: CGFloat = 0
        for (q, r) in zip(p, p.dropFirst() + p.prefix(1)) { let k = q.x * r.y - r.x * q.y; a += k; mx += (q.x + r.x) * k; my += (q.y + r.y) * k }
        middle = abs(a) > 1 ? CGPoint(x: mx / (3 * a), y: my / (3 * a)) : CGPoint(x: box.midX, y: box.midY)
        var xx: CGFloat = 0, yy: CGFloat = 0, xy: CGFloat = 0
        for q in e { let x = q.x - middle.x, y = q.y - middle.y; xx += x * x; yy += y * y; xy += x * y }
        turn = Double(atan2(2 * xy, xx - yy) / 2)
        let u = CGPoint(x: -sin(turn), y: cos(turn))
        across = 2 * (e.reduce(0) { let d = ($1.x - middle.x) * u.x + ($1.y - middle.y) * u.y; return $0 + d * d } / n).squareRoot() * 1.45
    }

    /// Three or four corners are creased from corner to corner, so that both halves are alike: a kite along its spine, an ear or a tent from its tip.
    private func crease(_ p: [CGPoint]) {
        func area(_ q: [CGPoint]) -> CGFloat { zip(q, q.dropFirst() + q.prefix(1)).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y } / 2 }
        func far(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }
        let ends: (CGPoint, CGPoint)
        if p.count == 3 {
            let i = (0..<3).max { far(p[$0], p[($0 + 1) % 3]) + far(p[$0], p[($0 + 2) % 3]) < far(p[$1], p[($1 + 1) % 3]) + far(p[$1], p[($1 + 2) % 3]) }!, a = p[(i + 1) % 3], b = p[(i + 2) % 3]
            ends = (p[i], CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2))
        } else if p.count == 4 {
            let one = abs(area([p[0], p[1], p[2]]) - area([p[0], p[2], p[3]])), two = abs(area([p[1], p[2], p[3]]) - area([p[1], p[3], p[0]]))
            // Along the spine; of two that are alike the longer one.
            let whole = max(1, abs(area(p))), isTie = abs(one - two) < whole * 0.08
            ends = (isTie ? far(p[0], p[2]) > far(p[1], p[3]) : one < two) ? (p[0], p[2]) : (p[1], p[3])
        } else { return }
        middle = CGPoint(x: (ends.0.x + ends.1.x) / 2, y: (ends.0.y + ends.1.y) / 2)
        turn = Double(atan2(ends.1.y - ends.0.y, ends.1.x - ends.0.x))
        let u = CGPoint(x: -sin(turn), y: cos(turn))
        across = 2 * (p.map { abs(($0.x - middle.x) * u.x + ($0.y - middle.y) * u.y) }.max() ?? 0)
    }

    // MARK: Scissors

    private static func normal(_ p: [CGPoint], _ i: Int) -> CGPoint {
        let n = p.count, a = p[(i + n - 1) % n], b = p[(i + 1) % n], d = max(0.001, hypot(b.x - a.x, b.y - a.y))
        return CGPoint(x: (b.y - a.y) / d, y: (a.x - b.x) / d)
    }
    /// 1 when the normals point outward.
    private static func side(_ p: [CGPoint]) -> CGFloat { zip(p, p.dropFirst() + p.prefix(1)).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y } > 0 ? 1 : -1 }
    /// Scissors cut a curve in short straight snips, and no long edge quite straight.
    private static func scissors(_ p: [CGPoint], far: CGFloat, _ s: ArtStroke) -> [CGPoint] {
        guard p.count > 2, far > 0.02 else { return p }
        // Two halves, or a closed way would have no ends to begin from.
        let half = p.count / 2
        let q = thin(Array(p[0...half]), far).dropLast() + thin(Array(p[half...]) + [p[0]], far).dropLast()
        var out: [CGPoint] = []
        for (i, (a, b)) in zip(q, q.dropFirst() + q.prefix(1)).enumerated() {
            out.append(a)
            let d = hypot(b.x - a.x, b.y - a.y), n = Int(d / 46)
            guard n > 0 else { continue }
            for k in 1...n { let t = (CGFloat(k) + 0.4 * CGFloat(s.chance(i, k) - 0.5)) / CGFloat(n + 1), o = CGFloat(s.chance(i, k + 40) - 0.5) * 2.2 * far; out.append(CGPoint(x: a.x + (b.x - a.x) * t + (b.y - a.y) / d * o, y: a.y + (b.y - a.y) * t - (b.x - a.x) / d * o)) }
        }
        return out
    }
    /// Only the points that a way needs to stay as near to itself as `far`.
    private static func thin(_ p: [CGPoint], _ far: CGFloat) -> [CGPoint] {
        guard p.count > 2, let a = p.first, let b = p.last else { return p }
        let d = hypot(b.x - a.x, b.y - a.y)
        var most: CGFloat = 0, at = 0
        for i in 1..<(p.count - 1) {
            let off = d < 0.001 ? hypot(p[i].x - a.x, p[i].y - a.y) : abs((b.x - a.x) * (p[i].y - a.y) - (b.y - a.y) * (p[i].x - a.x)) / d
            if off > most { (most, at) = (off, i) }
        }
        return most <= far ? [a, b] : thin(Array(p[0...at]), far).dropLast() + thin(Array(p[at...]), far)
    }
    /// A soft up and down along a way, from -1 to 1.
    private static func wave(_ s: ArtStroke, _ x: CGFloat, _ k: Int) -> CGFloat { let i = Int(x.rounded(.down)), t = x - CGFloat(i), u = t * t * (3 - 2 * t); return CGFloat(s.chance(i, k)) * 2 * (1 - u) + CGFloat(s.chance(i + 1, k)) * 2 * u - 1 }
    /// Torn: a rough edge, and inside it the color, which tore off a little further in.
    private static func tear(_ p: [CGPoint], _ s: ArtStroke, _ least: CGFloat) -> ([CGPoint], [CGPoint]) {
        let k = min(1, max(0.25, least / 46)), step = 1.5 * max(0.5, k), e = ArtStroke.even(p, step: step, closed: true), side = side(p), n = e.count
        guard n > 8 else { return (p, p) }
        var out: [CGPoint] = [], inner: [CGPoint] = []
        for i in 0..<n {
            let x = CGFloat(i) * step / k, m = normal(e, i), ends = min(1, CGFloat(min(i, n - i)) / 8)
            let o = (wave(s, x / 24, 21) * 1.9 + wave(s, x / 7, 22) * 1.0 + wave(s, x / 2.1, 23) * 0.55) * k * ends * side
            let w = (0.7 + 3.4 * pow((wave(s, x / 17, 24) + 1) / 2, 1.6) + 0.8 * wave(s, x / 3, 25) * 0.7) * k * -side
            out.append(CGPoint(x: e[i].x + m.x * o, y: e[i].y + m.y * o))
            inner.append(CGPoint(x: e[i].x + m.x * (o + w), y: e[i].y + m.y * (o + w)))
        }
        return (out, inner)
    }
    /// Snipped into a fringe all around, and the cuts between the blades.
    private static func snip(_ p: [CGPoint], _ s: ArtStroke, _ least: CGFloat) -> ([CGPoint], Path) {
        let base = min(7.5, max(2.2, least / 9)), long = min(13, max(2.4, least * 0.17)), e = ArtStroke.even(p, step: base, closed: true), side = side(p), n = e.count
        guard n > 5 else { return (p, Path()) }
        var out: [CGPoint] = [], cuts = Path()
        for i in 0..<n {
            let a = e[i], b = e[(i + 1) % n], m = normal(e, i), l = long * (0.65 + 0.7 * CGFloat(s.chance(i, 31))) * side, lean = (0.35 + 0.5 * CGFloat(s.chance(i, 32) - 0.5)) * abs(l), d = max(0.001, hypot(b.x - a.x, b.y - a.y)), t = CGPoint(x: (b.x - a.x) / d, y: (b.y - a.y) / d)
            // No blades where the edge turns inward: they would lie across each other.
            let c = e[(i + 2) % n], z = e[(i + n - 1) % n], inward = min((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x), (a.x - z.x) * (b.y - a.y) - (a.y - z.y) * (b.x - a.x)) * side / (d * d) < -0.45
            out.append(a)
            guard d < base * 2, !inward else { continue }
            out.append(CGPoint(x: a.x + (b.x - a.x) * 0.08 + m.x * l * 0.5 + t.x * lean * 0.18, y: a.y + (b.y - a.y) * 0.08 + m.y * l * 0.5 + t.y * lean * 0.18))
            out.append(CGPoint(x: (a.x + b.x) / 2 + m.x * l + t.x * lean, y: (a.y + b.y) / 2 + m.y * l + t.y * lean))
            out.append(CGPoint(x: a.x + (b.x - a.x) * 0.95 + m.x * l * 0.45 + t.x * lean * 0.3, y: a.y + (b.y - a.y) * 0.95 + m.y * l * 0.45 + t.y * lean * 0.3))
            cuts.move(to: a); cuts.addLine(to: CGPoint(x: a.x - m.x * l * 0.75 - t.x * lean * 0.3, y: a.y - m.y * l * 0.75 - t.y * lean * 0.3))
        }
        return (out, cuts)
    }
    /// A strip along a way, a little narrower to its end, or with a head.
    private static func strip(_ way: [CGPoint], _ wide: CGFloat, isArrow: Bool, isEven: Bool) -> [CGPoint] {
        var e = ArtStroke.even(way, step: max(1, min(3, wide / 3)))
        if let last = way.last, let end = e.last, hypot(last.x - end.x, last.y - end.y) > 0.3 { e.append(last) }
        guard e.count > 1 else { return way }
        let isShort = !isArrow && wide < 7 && Brush.length(way) < 16 * wide
        let head = isArrow ? min(max(9, wide * 1.7), Brush.length(way) * 0.45) : 0, tip = e[e.count - 1]
        if isArrow { while e.count > 2, hypot(e[e.count - 1].x - tip.x, e[e.count - 1].y - tip.y) < head { e.removeLast() } }
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in e.indices {
            let a = e[max(0, i - 1)], b = e[min(e.count - 1, i + 1)], d = max(0.001, hypot(b.x - a.x, b.y - a.y)), t = CGFloat(i) / CGFloat(e.count - 1)
            // A short thin one, such as a smile, is pointed and round at both ends.
            let w = wide / 2 * (isShort ? 0.35 + 0.8 * sin(.pi * t).squareRoot() : isEven ? 1 : isArrow ? 0.7 + 0.3 * t : 1.06 - 0.36 * t), n = CGPoint(x: (b.y - a.y) / d * w, y: (a.x - b.x) / d * w)
            left.append(CGPoint(x: e[i].x + n.x, y: e[i].y + n.y)); right.append(CGPoint(x: e[i].x - n.x, y: e[i].y - n.y))
        }
        if isArrow, let end = e.last {
            let d = max(0.001, hypot(tip.x - end.x, tip.y - end.y)), u = CGPoint(x: (tip.x - end.x) / d, y: (tip.y - end.y) / d), w = head * 0.68
            left += [CGPoint(x: end.x + u.y * w - u.x * 1.5, y: end.y - u.x * w - u.y * 1.5), tip, CGPoint(x: end.x - u.y * w - u.x * 1.5, y: end.y + u.x * w - u.y * 1.5)]
        }
        return left + right.reversed()
    }
}

/// The snippets of a scatter or the panes of rows, each cut and dyed a little otherwise.
final class PaperSnippets {
    struct One { var at: CGPoint, shape: Path, dark: Path?, colour: Shade, darkColour: Shade }
    var all: [One] = [], shadow: PaperShadow?, size: CGFloat = 6, box = CGRect.zero
    func corner(_ s: ArtStroke) -> CGPoint { s.bounds.origin }
    private static let known = PaperShelf<PaperSnippets>(most: 80, bytes: 30_000_000) { $0.shadow?.bytes ?? 0 }
    static func of(_ s: ArtStroke) -> PaperSnippets {
        guard let r = s.many else { return PaperSnippets() }
        let o = s.bounds.origin
        var h = Hasher()
        for p in s.way { h.combine(Int(((p.x - o.x) * 50 + 0.137).rounded())); h.combine(Int(((p.y - o.y) * 50 + 0.137).rounded())) }
        h.combine(r.kind); h.combine(r.what); h.combine(r.across); h.combine(r.down); h.combine(r.size); h.combine(s.item.paint)
        return known.get(h.finalize()) { PaperSnippets(s, r, o) }
    }
    private init() {}
    private init(_ s: ArtStroke, _ r: Repeat, _ o: CGPoint) {
        let base = s.tint, dusk = Shade(34, 22, 44), sun = Shade(255, 214, 120), isRow = r.kind != .scatter
        box = CGRect(origin: .zero, size: s.bounds.size)
        size = isRow ? 6 : max(3, r.size * ArtStroke.wide)
        for (i, piece) in s.pieces.enumerated() {
            let p = piece.flatMap(\.points).map { CGPoint(x: $0.x - o.x, y: $0.y - o.y) }
            guard let first = p.first else { continue }
            let b = p.dropFirst().reduce(CGRect(origin: first, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }, m = CGPoint(x: b.midX, y: b.midY)
            // Some lighter, some in the colour of the sun, some in the shade.
            let v = s.chance(i, 1), colour = isRow ? base.lighter(v * 0.1) : v < 0.3 ? base.mixed(0.05 + v * 0.7, of: dusk) : v < 0.62 ? base : base.mixed((v - 0.6) * 0.85, of: base.light > 0.8 ? Shade(255, 255, 255) : sun)
            let k = size / 2 * (0.68 + 0.6 * s.chance(i, 2)), turn = s.chance(i, 3) * 2 * .pi
            func at(_ x: CGFloat, _ y: CGFloat, _ a: Double) -> CGPoint { CGPoint(x: m.x + (x * cos(a) - y * sin(a)) * k, y: m.y + (x * sin(a) + y * cos(a)) * k) }
            var one = One(at: m, shape: Path(), dark: nil, colour: colour, darkColour: colour.mixed(0.17, of: dusk))
            switch (r.kind, r.what) {
            case (.rows, .box): one.shape = ArtStroke.path(p, closed: true)
            case (.rows, .dash), (.rows, .post):
                let w = max(1.2, min(4, r.room * ArtStroke.wide * 0.25)), up = b.height > b.width
                one.shape = Path(up ? CGRect(x: m.x - w / 2, y: b.minY, width: w, height: b.height) : CGRect(x: b.minX, y: m.y - w / 2, width: b.width, height: w))
            case (.rows, _): let w = max(1.4, min(9, r.room * ArtStroke.wide * 0.3)); one.shape = Path(ellipseIn: CGRect(x: m.x - w / 2, y: m.y - w / 2, width: w, height: w))
            case (_, .star):
                one.shape = ArtStroke.path((0..<10).map { j in let a = Double(j) / 10 * 2 * .pi, q = CGFloat(j % 2 == 0 ? 1 : 0.42) * (0.93 + 0.14 * s.chance(i * 11 + j, 6)); return at(q * cos(a), q * sin(a), turn) }, closed: true)
            case (_, .wave):
                // A crescent that lies level.
                let a = (s.chance(i, 5) - 0.5) * 0.24, h = 0.24 + 0.12 * s.chance(i, 6)
                one.shape = Path { q in q.move(to: at(-1.1, 0.1, a)); q.addQuadCurve(to: at(1.1, 0.1, a), control: at(0, -h * 2.4, a)); q.addQuadCurve(to: at(-1.1, 0.1, a), control: at(0.1, -h * 0.7, a)); q.closeSubpath() }
            case (_, .tree):
                // Upright, with a trunk, half of it in the shade.
                let a = (s.chance(i, 5) - 0.5) * 0.12, isFir = s.chance(0, 9) > 0.5, k2 = 1.25
                let crown: [CGPoint] = isFir ? [at(0, -1.3 * k2, a), at(0.62 * k2, 0.55, a), at(-0.62 * k2, 0.55, a)] : (0..<9).map { j in let t = Double(j) / 9 * 2 * .pi - 1.57, q = 0.72 + 0.1 * s.chance(i * 9 + j, 7); return at(q * cos(t), -0.35 + q * 1.15 * sin(t), a) }
                one.shape = Path { q in q.addLines([at(-0.1, 0.35, a), at(0.1, 0.35, a), at(0.13, 1.05, a), at(-0.13, 1.05, a)]); q.closeSubpath(); q.addLines(crown); q.closeSubpath() }
                one.dark = Path { q in q.addLines(isFir ? [at(0, -1.3 * k2, a), at(0.62 * k2, 0.55, a), at(0.06, 0.55, a)] : [at(0, -1.1, a)] + crown[1...4] + [at(0.03, 0.4, a)]); q.closeSubpath() }
            case (_, .dash):
                // A leaf with a crease.
                let h = 0.4 + 0.16 * s.chance(i, 6)
                one.shape = Path { q in q.move(to: at(-1.05, 0, turn)); q.addQuadCurve(to: at(1.05, 0, turn), control: at(-0.1, -h * 2, turn)); q.addQuadCurve(to: at(-1.05, 0, turn), control: at(-0.1, h * 2, turn)); q.closeSubpath() }
                // The half that looks down.
                let low: CGFloat = cos(turn) - 0.5 * sin(turn) > 0 ? 1 : -1
                one.dark = Path { q in q.move(to: at(-1.05, 0, turn)); q.addQuadCurve(to: at(1.05, 0, turn), control: at(0, 0.14, turn)); q.addQuadCurve(to: at(-1.05, 0, turn), control: at(-0.1, low * h * 2, turn)); q.closeSubpath() }
            default: one.shape = ArtStroke.path((0..<11).map { j in let a = Double(j) / 11 * 2 * .pi, q = 0.62 + 0.07 * s.chance(i * 11 + j, 6); return at(q * cos(a), q * sin(a), turn) }, closed: true)
            }
            all.append(one)
        }
        shadow = PaperShadow.under(Path { q in for one in all { q.addPath(one.shape) } }, box.insetBy(dx: -size, dy: -size), level: isRow ? 1 : min(2.2, max(0.6, size / 9)))
    }
}

/// The window of the deep frame.
final class PaperFrame {
    var window = Path(), card = Path(), rim = Path(), shadow: PaperShadow?
    private static let known = PaperShelf<PaperFrame>(most: 3, bytes: 8_000_000) { $0.shadow?.bytes ?? 0 }
    static func of(_ size: CGSize) -> PaperFrame {
        known.get(Int(size.width * 4) * 8192 + Int(size.height * 4)) {
            let f = PaperFrame(), all = CGRect(origin: .zero, size: size), w = 6.5
            // Cut by hand: no side is quite straight.
            let q: [CGPoint] = [CGPoint(x: w + 0.4, y: w - 0.3), CGPoint(x: size.width * 0.37, y: w + 0.7), CGPoint(x: size.width * 0.71, y: w - 0.5), CGPoint(x: size.width - w, y: w + 0.4), CGPoint(x: size.width - w - 0.8, y: size.height * 0.45), CGPoint(x: size.width - w + 0.3, y: size.height - w), CGPoint(x: size.width * 0.58, y: size.height - w - 0.8), CGPoint(x: size.width * 0.2, y: size.height - w + 0.4), CGPoint(x: w - 0.3, y: size.height - w - 0.3), CGPoint(x: w + 0.7, y: size.height * 0.6)]
            f.window = ArtStroke.path(q, closed: true)
            let inner = f.window.applying(CGAffineTransform(translationX: size.width / 2, y: size.height / 2).scaledBy(x: 1 - 1.5 / size.width, y: 1 - 1.5 / size.height).translatedBy(x: -size.width / 2, y: -size.height / 2))
            f.card = Path { $0.addRect(all); $0.addPath(f.window) }
            f.rim = Path { $0.addRect(all); $0.addPath(inner) }
            f.shadow = PaperShadow.inside(f.window, all, level: 3.2)
            return f
        }
    }
}

/// The soft shadow of a piece as a small picture: a blur needs few points, is worked out once, and is the same on the screen and in print.
final class PaperShadow {
    let image: CGImage, box: CGRect
    var bytes: Int { image.bytesPerRow * image.height }
    private init(_ image: CGImage, _ box: CGRect) { (self.image, self.box) = (image, box) }

    /// Light from the top left: the higher a piece lies, the longer and softer. A second, tight one shows where it touches.
    static func under(_ shape: Path, _ box: CGRect, level h: Double) -> PaperShadow? {
        make(shape, box, reach: 4 + h * 6, h, isInside: false)
    }
    static func inside(_ shape: Path, _ box: CGRect, level h: Double) -> PaperShadow? { make(shape, box, reach: 2, h, isInside: true) }

    private static func make(_ shape: Path, _ box: CGRect, reach: CGFloat, _ h: Double, isInside: Bool) -> PaperShadow? {
        // Nothing of it is seen far beyond the page.
        let b = box.insetBy(dx: -reach, dy: -reach), k: CGFloat = max(b.width, b.height) > 260 ? 1.2 : 2.2, w = Int((b.width * k).rounded(.up)), n = Int((b.height * k).rounded(.up))
        guard w > 1, n > 1, w < 2400, n < 2400 else { return nil }
        func mask(_ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat) -> [UInt8] {
            var a = [UInt8](repeating: 0, count: w * n)
            a.withUnsafeMutableBytes { m in
                guard let c = CGContext(data: m.baseAddress, width: w, height: n, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
                c.setFillColor(gray: isInside ? 1 : 0, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: w, height: n))
                c.translateBy(x: 0, y: CGFloat(n)); c.scaleBy(x: k, y: -k); c.translateBy(x: dx - b.minX, y: dy - b.minY)
                c.setFillColor(gray: isInside ? 0 : 1, alpha: 1); c.addPath(shape.cgPath); c.fillPath()
            }
            // Three even ones make a soft one.
            let r = UInt32(max(1, blur * k)) | 1
            guard r > 1 else { return a }
            var t = a
            for _ in 0..<3 { a.withUnsafeMutableBytes { x in t.withUnsafeMutableBytes { y in
                var from = vImage_Buffer(data: x.baseAddress, height: UInt(n), width: UInt(w), rowBytes: w), to = vImage_Buffer(data: y.baseAddress, height: UInt(n), width: UInt(w), rowBytes: w)
                vImageBoxConvolve_Planar8(&from, &to, nil, 0, 0, r, r, 0, vImage_Flags(kvImageEdgeExtend))
            } }; swap(&a, &t) }
            return a
        }
        let far = h * (0.8 + 0.12 * h), long = mask(0.35 + 0.8 * far, 0.5 + 1.2 * far, 0.5 + 0.85 * far), near = mask(0.25, 0.45, 0.8)
        var out = [UInt8](repeating: 0, count: w * n * 4)
        let strong = isInside ? 0.62 : 0.5, tight = isInside ? 0.2 : 0.3
        for i in 0..<w * n where long[i] > 0 || near[i] > 0 {
            let a = 1 - (1 - Double(long[i]) / 255 * strong) * (1 - Double(near[i]) / 255 * tight)
            out[i * 4] = UInt8(30 * a); out[i * 4 + 1] = UInt8(16 * a); out[i * 4 + 2] = UInt8(42 * a); out[i * 4 + 3] = UInt8(255 * a)
        }
        return PaperTile.image(out, w, n).map { PaperShadow($0, CGRect(x: b.minX, y: b.minY, width: CGFloat(w) / k, height: CGFloat(n) / k)) }
    }
}

/// Paper as such: its grain, and tissue painted by hand. Tiles that fit on to each other.
nonisolated enum PaperTile {
    static let grainScale: CGFloat = 3, tissueScale: CGFloat = 2
    static func image(_ bytes: [UInt8], _ w: Int, _ h: Int) -> CGImage? {
        guard let from = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: from, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
    /// Light and shade that run out, as small pictures: in a PDF a gradient between clear colours loses what is clear in it and would cover the page.
    private static func shade(_ w: Int, _ h: Int, _ at: (Double, Double) -> Double) -> Image {
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let v = at((Double(x) + 0.5) / Double(w), (Double(y) + 0.5) / Double(h)), a = min(1, abs(v)), i = (y * w + x) * 4
            (out[i], out[i + 1], out[i + 2], out[i + 3]) = v > 0 ? (UInt8(255 * a), UInt8(255 * a), UInt8(255 * a), UInt8(255 * a)) : (UInt8(34 * a), UInt8(22 * a), UInt8(44 * a), UInt8(255 * a))
        } }
        return image(out, w, h).map { Image(decorative: $0, scale: 1) } ?? Image(systemName: "square")
    }
    /// From the top left, over a whole sheet.
    static let daylight = shade(96, 96) { x, y in let t = (x + y) / 2; return t < 0.45 ? 0.13 * (1 - t / 0.45) : t > 0.55 ? -0.16 * (t - 0.55) / 0.45 : 0 }
    /// Across a crease: above it light, below it shade, both strongest at it.
    static let crease = shade(2, 128) { _, y in y < 0.5 ? 0.26 * y * 2 : -0.28 * (1 - y) * 2 }
    /// Across a sheet that is bent round.
    static let roll = shade(2, 128) { _, y in y < 0.13 ? -0.16 * (1 - y / 0.13) : y < 0.33 ? 0.32 * pow((y - 0.13) / 0.2, 1.5) : y < 0.53 ? 0.32 * pow((0.53 - y) / 0.2, 1.5) : -0.5 * pow((y - 0.53) / 0.47, 1.2) }
    /// Soft hills that begin again after `w` and `h` points, from 0 to 1. `x` and `y`: how many of them lie beside and below each other.
    private static func hills(_ w: Int, _ h: Int, _ x: Int, _ y: Int, _ seed: Int) -> [Float] {
        var g = [Float](repeating: 0, count: x * y), r = UInt64(seed &* 7919 &+ 17)
        for i in g.indices { r = r &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; g[i] = Float(r >> 40) / Float(1 << 24) }
        func ease(_ n: Int, _ cells: Int) -> [(Int, Int, Float)] { (0..<n).map { let f = Float($0) * Float(cells) / Float(n), i = Int(f), t = f - Float(i); return (i % cells, (i + 1) % cells, t * t * (3 - 2 * t)) } }
        let xs = ease(w, x), ys = ease(h, y)
        var out = [Float](repeating: 0, count: w * h)
        for b in 0..<h { let (y0, y1, v) = ys[b]; for a in 0..<w { let (x0, x1, u) = xs[a]; let p = g[y0 * x + x0], q = g[y0 * x + x1], s = g[y1 * x + x0], t = g[y1 * x + x1]; out[b * w + a] = (p + (q - p) * u) * (1 - v) + (s + (t - s) * u) * v } }
        return out
    }
    /// White and dark specks to lay over any colour: the tooth of the paper lit from the side, clouds in the pulp, and single fibres.
    static let grain: CGImage? = {
        let n = 600, fine = hills(n, n, 300, 300, 1), mid = hills(n, n, 150, 150, 2), wide = hills(n, n, 11, 13, 3), hair = hills(n, n, 40, 280, 4)
        var out = [UInt8](repeating: 0, count: n * n * 4)
        for y in 0..<n { for x in 0..<n {
            let i = y * n + x, j = (y + n - 2) % n * n + (x + n - 2) % n
            let slope = (fine[i] - fine[j]) * 0.5 + (mid[i] - mid[j]) * 0.6, v = slope * 0.115 + (wide[i] - 0.5) * 0.04 + (hair[i] - 0.5) * 0.045 + 0.006, a = min(0.25, abs(v))
            let c = UInt8(255 * a)
            if v > 0 { (out[i * 4], out[i * 4 + 1], out[i * 4 + 2]) = (c, c, c) }
            out[i * 4 + 3] = c
        } }
        // Fibres of the pulp, a few longer ones among them.
        out.withUnsafeMutableBytes { m in
            guard let c = CGContext(data: m.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            var r = UInt64(99)
            func any() -> CGFloat { r = r &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return CGFloat(r >> 40) / CGFloat(1 << 24) }
            c.setLineCap(.round)
            for i in 0..<420 {
                let x = any() * 600, y = any() * 600, a = any() * 2 * .pi, l = 6 + 22 * any() * any(), bend = (any() - 0.5) * l
                c.setStrokeColor(i % 5 < 3 ? CGColor(gray: 1, alpha: 0.08 + 0.14 * any()) : CGColor(red: 0.2, green: 0.1, blue: 0.15, alpha: 0.04 + 0.08 * any()))
                c.setLineWidth(0.8 + any() * 0.9)
                // Also where it begins again on the other side.
                for dx in [-600.0, 0, 600] { for dy in [-600.0, 0, 600] where abs(x + dx - 300) < 340 && abs(y + dy - 300) < 340 {
                    c.move(to: CGPoint(x: x + dx, y: y + dy)); c.addQuadCurve(to: CGPoint(x: x + dx + l * cos(a), y: y + dy + l * sin(a)), control: CGPoint(x: x + dx + l / 2 * cos(a) - bend * sin(a), y: y + dy + l / 2 * sin(a) + bend * cos(a)))
                } }
                c.strokePath()
            }
        }
        return image(out, n, n)
    }()

    private static let tw = 900, th = 640
    /// How a broad brush went over the tissue, in dabs that lie across each other: where the second colour lies, and how thick the hairs of the brush left it.
    private static let brush: (cover: [Float], hairs: [Float]) = {
        var cover = [Float](repeating: 0, count: tw * th), hairs = cover, r = UInt64(4242)
        func any() -> Float { r = r &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Float(r >> 40) / Float(1 << 24) }
        for n in 0..<150 {
            let long = 130 + 300 * any(), wide = 16 + 44 * any(), x0 = any() * Float(tw), y0 = any() * Float(th), bend = (any() - 0.5) * 70, tilt = (any() - 0.5) * 0.34, paint: Float = n % 5 < 2 ? 0 : n % 5 == 4 ? 0.55 : 1, thick = (any() - 0.5) * 0.5
            // Each hair of the brush holds more or less paint, and runs dry at a place of its own.
            let hold = (0..<64).map { _ in any() }, tone = (0..<64).map { _ in any() - 0.5 }
            for a in 0..<Int(long) {
                let u = Float(a) / long, mid = y0 + bend * (u - u * u) * 4 + tilt * Float(a)
                // Between two rows of points, or a leaning stroke would have steps.
                let low = Int(mid.rounded(.down)), part = mid - Float(low)
                for c in 1..<Int(wide) {
                    let b = Float(c) - part, v = b / wide * 47, h = Int(v), f = v - Float(h), held = hold[h] + (hold[h + 1] - hold[h]) * f, hair = tone[h] + (tone[h + 1] - tone[h]) * f, rim = min(b, wide - b)
                    let ends = min(1, max(0, (u - 0.05 * held) * 24)) * min(1, max(0, (0.62 + 0.4 * held - u) * 7)), k = ends * min(1, rim / 2.2) * (0.62 + 0.34 * held)
                    guard k > 0 else { continue }
                    let i = ((low + c) % th + th) % th * tw + (Int(x0) + a) % tw
                    cover[i] += (paint - cover[i]) * k
                    // Where the brush ended its edge the paint is thicker.
                    hairs[i] += (hair * 0.75 + thick * 0.5 + (rim < 3 ? -0.12 : 0) - hairs[i]) * k
                }
            }
        }
        // Spatters.
        for _ in 0..<90 {
            let x = Int(any() * Float(tw)), y = Int(any() * Float(th)), q = 1.2 + any() * any() * 5, c: Float = any() < 0.5 ? 0 : 1, n = Int(q) + 1
            for b in -n...n { for a in -n...n { let k = min(1, max(0, q + 0.5 - Float(a * a + b * b).squareRoot())), i = (y + b + th) % th * tw + (x + a + tw) % tw; cover[i] += (c - cover[i]) * k; hairs[i] += (c * 0.3 - hairs[i]) * k } }
        }
        return (cover, hairs)
    }()
    /// Worked out beside everything else as soon as a page in this art is seen, or the first tissue would hold up the pen.
    static let warm: Void = { _ = Task.detached(priority: .userInitiated) { _ = brush } }()
    @MainActor private static let painted = PaperShelf<PaperPicture>(most: 14, bytes: 34_000_000) { $0.image.map { $0.bytesPerRow * $0.height } ?? 0 }
    @MainActor static func tissue(_ a: Shade, _ b: Shade) -> CGImage? {
        painted.get([a.r, a.g, a.b, b.r, b.g, b.b].reduce(7) { ($0 &* 257) &+ Int($1) }) {
            let (cover, hairs) = brush
            var out = [UInt8](repeating: 255, count: tw * th * 4)
            let p = [Float(a.r), Float(a.g), Float(a.b)], q = [Float(b.r), Float(b.g), Float(b.b)]
            out.withUnsafeMutableBufferPointer { o in cover.withUnsafeBufferPointer { cover in hairs.withUnsafeBufferPointer { hairs in
                for i in 0..<tw * th {
                    let t = cover[i], h = hairs[i], light = h > 0 ? h * 0.34 : 0, dark = h < 0 ? 1 + h * 0.36 : 1
                    for k in 0..<3 { var v = p[k] + (q[k] - p[k]) * t; v = (v + (255 - v) * light) * dark; o[i * 4 + k] = UInt8(min(255, max(0, v))) }
                }
            } } }
            return PaperPicture(image(out, tw, th))
        }.image
    }
}
final class PaperPicture { let image: CGImage?; init(_ image: CGImage?) { self.image = image } }

/// Keeps what was worked out last, up to a number and a weight.
final class PaperShelf<Thing: AnyObject> {
    private var all: [Int: (thing: Thing, used: Int, weight: Int)] = [:], clock = 0, weight = 0
    private let most: Int, bytes: Int, weigh: (Thing) -> Int
    init(most: Int, bytes: Int, weigh: @escaping (Thing) -> Int) { (self.most, self.bytes, self.weigh) = (most, bytes, weigh) }
    var count: Int { all.count }
    func get(_ key: Int, _ make: () -> Thing) -> Thing {
        clock += 1
        if let known = all[key] { all[key]?.used = clock; return known.thing }
        let new = make(), w = weigh(new)
        all[key] = (new, clock, w); weight += w
        if all.count > most || weight > bytes {
            // The oldest quarter goes, so that this is not done for every piece.
            for (k, v) in all.sorted(by: { $0.value.used < $1.value.used }).prefix(max(1, all.count / 4)) where k != key { all[k] = nil; weight -= v.weight }
        }
        return new
    }
}

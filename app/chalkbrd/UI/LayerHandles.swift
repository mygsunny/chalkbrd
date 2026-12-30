import SwiftUI

/// Takes hold of the things on the page: a click picks one, a drag moves it, its corner makes it larger or smaller.
struct LayerHandles: View {
    let studio: Studio, width: CGFloat
    @State private var under: LayerID?
    /// What the drag began on. Nothing: an empty place on the page.
    @State private var held: LayerID?
    @State private var isHolding = false
    /// A rectangle that is drawn to take hold of several things, in shares of the page; with Shift they come to those that are picked.
    @State private var band: CGRect?
    @State private var isAdding = false
    static var hasShift: Bool { (NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).contains(.shift) }
    /// How far outside of a thing its border is drawn.
    private static let border: CGFloat = 7
    private var center: BoardCenter { studio.center }
    private var inStyle: Bool { studio.preferences.value.handlesInStyle && center.board.style != .painted }
    /// Drawn with the pen of the board, in the places of the view it lies in.
    private func styled(_ what: StyledHandle.What, _ part: Double = 1) -> some View { StyledHandle(what: what, style: center.board.style, paper: center.paper, width: width).equatable().compositingGroup().opacity(strength * part).allowsHitTesting(false) }
    /// Never so faint that it takes no mouse.
    private var strength: Double { min(1, max(Preferences.handleStrengths.lowerBound, studio.preferences.value.handleStrength)) }
    /// What the frame goes round: the one that is picked or under the pointer, or all that are picked.
    private func framed(_ layers: [Layer]) -> Layer? {
        guard center.isGroup, let id = center.selected else { return layers.first { $0.id == (center.selected ?? under) } }
        let all = layers.filter { center.isChosen($0.id) && !$0.isHidden }
        return all.isEmpty ? nil : Layer(id: id, name: "\(all.count) things", box: all.reduce(CGRect.null) { $0.union($1.box) })
    }
    private func taken(_ band: CGRect, _ layers: [Layer]) -> [Layer] { let ids = Set(center.seen(center.page).things(in: band)); return layers.filter { ids.contains($0.id) } }
    @ViewBuilder private func outline(_ r: CGRect) -> some View { if inStyle { styled(.frame(r.insetBy(dx: -4, dy: -4)), 0.6) } else { plainOutline(r) } }
    private func plainOutline(_ r: CGRect) -> some View { RoundedRectangle(cornerRadius: 5).strokeBorder(Color.accentColor.opacity(strength), lineWidth: 1.5).frame(width: r.width + 8, height: r.height + 8).offset(x: r.minX - 4, y: r.minY - 4).allowsHitTesting(false) }
    /// What a drag that begins here takes along. On bare paper, and on a meadow or a sky that is not picked, it draws a rectangle instead.
    private func grip(at p: CGPoint) -> LayerID? {
        let page = center.seen(center.page), margin = Self.border / width, hit = center.isGroup ? page.thing(at: p, margin: margin) : page.handle(at: p, picked: center.selected, margin: margin)
        return hit.flatMap { page.isGround($0) && !center.isChosen($0) ? nil : $0 }
    }
    /// Where the corners take hold: a little outside, clear of hands and feet, far enough from each other on a small thing, and never beyond the page.
    private func corners(_ r: CGRect, _ s: Double, _ by: CGPoint) -> (left: CGFloat, right: CGFloat, top: CGFloat, bottom: CGFloat) {
        let w = r.width * s, h = r.height * s, x = max(12, (84 - w) / 2), y = max(12, (84 - h) / 2), o = CGPoint(x: r.midX - w / 2 + by.x, y: r.midY - h / 2 + by.y), edge: CGFloat = 24
        func kept(_ v: CGFloat, _ from: CGFloat, _ all: CGFloat) -> CGFloat { min(max(v, edge - from), all - edge - from) }
        return (kept(-x, o.x, width), kept(w + x, o.x, width), kept(-y, o.y, width * Pad.height), kept(h + y, o.y, width * Pad.height))
    }
    private func knob(_ symbol: String, _ help: String, _ id: String) -> some View { knob(help, id) { Image(systemName: symbol).font(.system(size: 21, weight: .bold)).foregroundStyle(signColour) } }
    /// White on a blueprint, where the handles are only lines.
    private var signColour: Color { inStyle && center.board.style == .blueprint ? .white : .accentColor }
    private func knob(_ help: String, _ id: String, @ViewBuilder _ sign: () -> some View) -> some View {
        sign().frame(width: 44, height: 44).background { if inStyle { StyledHandle(what: .circle(CGRect(x: 2, y: 2, width: 40, height: 40)), style: center.board.style, paper: center.paper, width: width).equatable() } else { Circle().fill(.white) } }.overlay { if !inStyle { Circle().strokeBorder(Color.accentColor, lineWidth: 3) } }
            // As one picture, or the lines would be seen through each other.
            .compositingGroup().opacity(strength)
            .contentShape(Circle().inset(by: -4)).help(help).accessibilityLabel(help).accessibilityIdentifier(id)
    }
    /// Within six degrees of every 45 it stays there. Counted from how the thing first stood, however often it was turned since: `tilt` is how far it leans already.
    static func rested(_ a: Double, from tilt: Double = 0) -> Double { let step = Double.pi / 4, all = tilt + a, near = (all / step).rounded() * step; return abs(all - near) < 0.105 ? near - tilt : a }
    var body: some View {
        let layers = center.layers, on = { (r: CGRect) in CGRect(x: r.minX * width, y: r.minY * width, width: r.width * width, height: r.height * width) }
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect)
                .onContinuousHover(coordinateSpace: .local) { p in
                    guard !isHolding else { return }
                    let new: LayerID? = if case .active(let at) = p { center.page.thing(at: CGPoint(x: at.x / width, y: at.y / width), margin: Self.border / width) } else { nil }
                    if new != under { under = new }
                }
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { v in
                    let from = CGPoint(x: v.startLocation.x / width, y: v.startLocation.y / width)
                    if !isHolding { isHolding = true; isAdding = Self.hasShift; held = isAdding ? nil : grip(at: from); studio.leaveField() }
                    guard hypot(v.translation.width, v.translation.height) > 4 || center.dragged != nil || band != nil else { return }
                    guard let held else { band = CGRect(x: from.x, y: from.y, width: v.translation.width / width, height: v.translation.height / width).standardized; return }
                    if !center.isChosen(held) { center.select(held) }
                    guard let id = center.selected else { return }
                    let box = center.dragged?.box ?? center.seen(center.page).frame(center.chosen)
                    guard !box.isNull else { return }
                    center.dragged = (id, CGPoint(x: v.translation.width / width, y: v.translation.height / width), 1, 0, box)
                }.onEnded { v in
                    if let d = center.dragged { center.dragged = nil; center.moveChosen(by: d.by) } else if let band { center.select(center.seen(center.page).things(in: band), adding: isAdding) } else {
                        // A click on what is picked already lets it go again, and so does one beside everything.
                        let hit = center.seen(center.page).thing(at: CGPoint(x: v.startLocation.x / width, y: v.startLocation.y / width), margin: Self.border / width)
                        if isAdding { if let hit { center.toggle(hit) } } else { center.select(hit == center.selected && !center.isGroup ? nil : hit) }
                    }
                    (held, isHolding, band) = (nil, false, nil)
                })
            if let band {
                ForEach(taken(band, layers)) { l in outline(on(l.box)) }
                Rectangle().fill(Color.accentColor.opacity(0.12)).overlay { Rectangle().strokeBorder(Color.accentColor, lineWidth: 1.5) }.frame(width: band.width * width, height: band.height * width).offset(x: band.minX * width, y: band.minY * width).allowsHitTesting(false)
            }
            if center.isGroup, center.dragged == nil { ForEach(layers.filter { center.isChosen($0.id) && !$0.isHidden }) { l in outline(on(l.box)) } }
            if band == nil, let l = framed(layers), !l.isHidden {
                let isPicked = l.id == center.selected, r = on(l.box).insetBy(dx: -Self.border, dy: -Self.border), d = center.dragged?.id == l.id ? center.dragged : nil, s = d?.scale ?? 1
                ZStack(alignment: .topLeading) {
                    // An art takes its time to paint, and a frame that grows is painted anew with every move. One larger than the page would lose its edges.
                    if inStyle, isPicked, !(center.board.style.isArt && (s != 1 || r.width > width || r.height > width * Pad.height)) { styled(.frame(CGRect(x: 0, y: 0, width: r.width * s, height: r.height * s))) } else { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor.opacity(isPicked ? strength : min(0.45, strength)), style: StrokeStyle(lineWidth: isPicked ? 2 : 1.5, dash: isPicked ? [] : [6, 5])).allowsHitTesting(false) }
                    if isPicked {
                        // Above its middle, in the ink of the page; below it where there is no room above.
                        let isDark = center.board.style.isDarkGround || center.paper.isDark, high = r.midY - r.height * s / 2 + (d?.by.y ?? 0) * width
                        let size = ThingName.size(l.name, on: CGSize(width: r.width * s, height: r.height * s), from: studio.preferences.value.nameLeast, to: studio.preferences.value.nameSize)
                        ThingName(name: l.name, style: center.board.style, size: size).foregroundStyle(isDark ? Shade.chalk.color : .black).fixedSize()
                            .shadow(color: isDark ? .black.opacity(0.6) : .white, radius: 2).shadow(color: isDark ? .black.opacity(0.5) : .white.opacity(0.9), radius: 4)
                            .position(x: r.width * s / 2, y: ThingName.place(size, top: high, height: r.height * s, room: width * Pad.height - (studio.hand.showsBar ? 115 : 4))).allowsHitTesting(false).zIndex(1)
                        let at = corners(r, s, CGPoint(x: (d?.by.x ?? 0) * width, y: (d?.by.y ?? 0) * width))
                        // Turned around its middle, as far as the corner is taken round it.
                        knob("arrow.clockwise", "Turn it. It rests at every eighth of a turn.", "layer.turn").position(x: at.right, y: at.top)
                            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { v in
                                let from = CGPoint(x: at.right - r.width / 2, y: at.top - r.height / 2)
                                center.dragged = (l.id, .zero, 1, Self.rested(atan2(from.y + v.translation.height, from.x + v.translation.width) - atan2(from.y, from.x), from: center.page.tilt(center.chosen)), l.box)
                            }.onEnded { _ in if let d = center.dragged { center.dragged = nil; center.turnChosen(by: d.turn) } })
                        Button { center.flip(center.chosen) } label: { knob("arrow.left.and.right", "Flip it: left and right change places", "layer.flip") }.buttonStyle(.plain).position(x: at.left, y: at.bottom)
                        knob("Make it larger or smaller", "layer.size") { ResizeSign(colour: signColour).frame(width: 24, height: 24) }
                            .position(x: at.right, y: at.bottom)
                            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { v in
                                let half = CGPoint(x: r.width / 2, y: r.height / 2), far = hypot(half.x, half.y)
                                // Around its middle, as far as the corner is drawn out.
                                center.dragged = (l.id, .zero, max(0.1, min(8, ((half.x + v.translation.width) * half.x + (half.y + v.translation.height) * half.y) / max(1, far * far))), 0, l.box)
                            }.onEnded { _ in if let d = center.dragged { center.dragged = nil; center.moveChosen(by: d.by, scale: d.scale) } })
                    }
                }
                .frame(width: r.width * s, height: r.height * s, alignment: .topLeading)
                .rotationEffect(.radians(d?.turn ?? 0))
                .offset(x: r.midX - r.width * s / 2 + (d?.by.x ?? 0) * width, y: r.midY - r.height * s / 2 + (d?.by.y ?? 0) * width)
            }
            // Who is picked can be posed: a dot at each hand and foot, at the head and the tail.
            if let id = center.selected, !center.isGroup, center.dragged == nil {
                ForEach(center.bent.map { [$0.joint] } ?? center.seen(center.page).joints(id)) { j in
                    let long = hypot(j.tip.x - j.pivot.x, j.tip.y - j.pivot.y) * width, at = j.tip.turned(center.bent?.by ?? 0, about: j.pivot)
                    // Smaller on somebody small, or it would hide the hand it is for.
                    let size = min(28, max(14, long * 0.45))
                    if long > 14 {
                        ZStack { if inStyle { StyledHandle(what: .dot(CGRect(x: 1, y: 1, width: size - 2, height: size - 2)), style: center.board.style, paper: center.paper, width: width).equatable() } else { Circle().fill(Color.accentColor).overlay { Circle().strokeBorder(.white, lineWidth: size > 20 ? 3 : 2) }.shadow(color: .black.opacity(0.35), radius: 1.5) } }.frame(width: size, height: size).compositingGroup().opacity(strength).contentShape(Circle().inset(by: -4))
                            .help("Move the \(j.kind.rawValue)").accessibilityLabel("Move the \(j.kind.rawValue)").accessibilityIdentifier("layer.joint.\(j.id)")
                            .position(x: at.x * width, y: at.y * width)
                            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { v in
                                let from = CGPoint(x: (j.tip.x - j.pivot.x) * width, y: (j.tip.y - j.pivot.y) * width)
                                center.bent = Bent(id: id, joint: j, by: atan2(from.y + v.translation.height, from.x + v.translation.width) - atan2(from.y, from.x), lines: center.bent?.lines ?? center.page.lines(of: j, id))
                            }.onEnded { _ in if let b = center.bent { center.bent = nil; center.bendLayer(b) } })
                    }
                }
            }
        }
        .frame(width: width, height: width * Pad.height, alignment: .topLeading)
        .contextMenu {
            // Of what is under the pointer; on bare paper of the page.
            if let id = under ?? (center.isHandling ? center.selected : nil), let i = layers.firstIndex(where: { $0.id == id }) { EditMenu(studio: studio, ids: center.meant(id)); Divider(); LayerMenu(center: center, layer: layers[i], place: i, count: layers.count) } else { EditMenu(studio: studio, ids: []) }
        }
    }
}

/// The frame, a round handle or a dot as the board itself would draw it: with its lines, its grain and its colours.
struct StyledHandle: View, @MainActor Equatable {
    enum What: Equatable { case frame(CGRect), circle(CGRect), dot(CGRect) }
    /// In points of the view it lies in.
    let what: What
    let style: DrawingStyle, paper: PaperTone
    /// How wide the page is.
    let width: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            switch what {
            case .frame(let r): let q = Repeat.corners(on(r)); stroke(q + [q[0]], isFilled: false, isSmooth: false, .line)
            case .dot(let r): stroke(ring(r), isFilled: true, isSmooth: true, .line)
            case .circle(let r):
                // White in the middle, so that the sign in it is read, and round it a line of the board.
                if style.art == nil { Circle().fill(.white).frame(width: r.width - 2, height: r.height - 2).position(x: r.midX, y: r.midY) } else { stroke(ring(r), isFilled: true, isSmooth: true, .light) }
                let q = ring(r)
                stroke(q + [q[0]], isFilled: false, isSmooth: true, .line)
            }
        }.environment(\.colorScheme, .light)
    }
    private enum Tone { case line, light }
    /// Drawn in the middle of a page and then put where it belongs: at the edge of one some arts let a shape run over it.
    private var aside: CGPoint { let r = switch what { case .frame(let r), .dot(let r), .circle(let r): r }; return CGPoint(x: width / 2 - r.midX, y: width * Pad.height / 2 - r.midY) }
    private func on(_ r: CGRect) -> CGRect { let o = aside; return CGRect(x: (r.minX + o.x) / width, y: (r.minY + o.y) / width, width: r.width / width, height: r.height / width) }
    /// Points and no oval box: that is a speech bubble in some of the arts.
    private func ring(_ r: CGRect) -> [CGPoint] { let q = on(r); return (0..<16).map { let a = -2.2 + Double($0) / 16 * 2 * .pi; return CGPoint(x: q.midX + q.width / 2 * cos(a), y: q.midY + q.height / 2 * sin(a)) } }
    private func stroke(_ points: [CGPoint], isFilled: Bool, isSmooth: Bool, _ tone: Tone) -> some View {
        var out = PadItem(shape: .line(points, tip: false, closed: isFilled, smooth: isSmooth), text: "", color: .blue, isQuiet: false)
        (out.solid, out.strong) = (true, isFilled ? true : nil)
        if let art = style.art {
            // The blue the art has, or its lightest colour; an art that mixes its colours freely takes ours.
            let wish = tone == .light ? Shade(240, 246, 255) : Shade(20, 110, 240), own: UInt32 = tone == .light ? 0xF0F6FF : 0x146EF0
            let known = art.guide.colors.min { Shade(hex: $0.hex).distance(wish) < Shade(hex: $1.hex).distance(wish) }
            out.paint = Paint(tint: known?.hex ?? .init(own), name: known?.name ?? (tone == .light ? "#F0F6FF" : "#146EF0"))
        }
        return StrokeView(item: out, frame: nil, k: width / Pad.wide, still: true, seconds: 0, holdsPen: false, style: style, paper: style.paper ?? paper).offset(x: -aside.x, y: -aside.y)
    }
}
/// A square that opens at its upper left corner, where an arrow goes out of it and another one points back: the sign for making something larger or smaller.
struct ResizeSign: View {
    var colour = Color.accentColor
    private nonisolated struct Lines: Shape {
        let lines: [[CGPoint]]
        /// Laid out on a sheet of 360, of which 41 to 319 are used.
        func path(in r: CGRect) -> Path { Path { p in for l in lines { p.addLines(l.map { CGPoint(x: r.minX + ($0.x - 41) / 278 * r.width, y: r.minY + ($0.y - 41) / 278 * r.height) }) } } }
    }
    private nonisolated struct Frame: Shape {
        func path(in r: CGRect) -> Path {
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + (x - 41) / 278 * r.width, y: r.minY + (y - 41) / 278 * r.height) }
            let a: CGFloat = 52.5, b: CGFloat = 307.5, round = 36 / 278 * r.width
            return Path { p in
                p.move(to: at(200, b))
                p.addArc(tangent1End: at(a, b), tangent2End: at(a, a), radius: round); p.addArc(tangent1End: at(a, a), tangent2End: at(b, a), radius: round); p.addArc(tangent1End: at(b, a), tangent2End: at(b, b), radius: round)
                p.addLine(to: at(b, 200))
            }
        }
    }
    private static let out = Lines(lines: [[CGPoint(x: 224, y: 307), CGPoint(x: 307, y: 307), CGPoint(x: 307, y: 224)], [CGPoint(x: 246, y: 246), CGPoint(x: 303, y: 303)]])
    private static let back = Lines(lines: [[CGPoint(x: 137, y: 221), CGPoint(x: 137, y: 138), CGPoint(x: 220, y: 138)], [CGPoint(x: 141, y: 142), CGPoint(x: 206, y: 207)]])
    var body: some View {
        GeometryReader { g in
            let thick = g.size.width * 27 / 278
            ZStack {
                Frame().stroke(colour.opacity(0.45), lineWidth: thick)
                Self.out.stroke(colour, style: StrokeStyle(lineWidth: thick * 1.1, lineJoin: .round))
                Self.back.stroke(colour, style: StrokeStyle(lineWidth: thick * 1.1, lineJoin: .round))
            }
        }.rotationEffect(.degrees(180)).accessibilityHidden(true)
    }
}
/// The name of a thing in the letters of the title of its page: the handwriting, or those of the art.
struct ThingName: View {
    let name: String, style: DrawingStyle, size: CGFloat
    /// It grows with its thing, as far as the settings allow.
    static func size(_ name: String, on thing: CGSize, from least: Double, to most: Double) -> Double {
        // Not much wider than the thing itself.
        let wide = Double(thing.width) * 1.15 / max(1, name.reduce(0) { $0 + ($1.unicodeScalars.allSatisfy { $0.value > 0x2e7f } ? 1 : 0.5) })
        return max(least, min(most, (Double(thing.width * thing.height)).squareRoot() * 0.15, wide))
    }
    /// The middle of it, from the top of the thing: above it, else below it. Where that is beyond `room`, how far down the page is free before the bar, at the foot of the thing.
    static func place(_ size: Double, top: Double, height: Double, room: Double) -> Double {
        top > size * 1.55 ? -size * 0.72 : max(size * 0.8, min(height + size * 0.8, room - top - size * 0.8))
    }
    var body: some View {
        let text = name.isEmpty ? "Thing" : name.prefix(1).uppercased() + name.dropFirst()
        if let l = style.art?.letters { l.text(text, size * 0.86) } else { Handwriting.shared.text(text, size) }
    }
}
/// What every Mac app has in the menu of the right mouse button, with its keys. `ids`: none on bare paper.
struct EditMenu: View {
    let studio: Studio, ids: [LayerID]
    private var center: BoardCenter { studio.center }
    var body: some View {
        if ids.count > 1 { Text("\(ids.count) things") } else if let l = center.layers.first(where: { $0.id == ids.first }) { Text(l.name.isEmpty ? "Thing" : l.name) }
        if !ids.isEmpty {
            Button("Cut") { studio.cutThings(ids) }.keyboardShortcut("x")
            Button("Copy") { studio.copyThings(ids) }.keyboardShortcut("c")
        }
        Button("Paste") { studio.pasteAnything() }.keyboardShortcut("v").disabled(!studio.canPaste)
        if !ids.isEmpty {
            Button("Duplicate") { studio.duplicateThings(ids) }.keyboardShortcut("d")
            Button("Delete", role: .destructive) { center.remove(ids) }.keyboardShortcut(.delete, modifiers: [])
        }
        Divider()
        Button("Select All") { center.selectAll() }.keyboardShortcut("a").disabled(center.layers.isEmpty)
        if center.selected != nil { Button("Select Nothing") { center.select(nil) }.keyboardShortcut("a", modifiers: [.command, .shift]) }
        Divider()
        Button("Undo") { center.undo() }.keyboardShortcut("z").disabled(!center.canUndo)
        Button("Redo") { center.redo() }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!center.canRedo)
    }
}
struct LayerMenu: View {
    let center: BoardCenter, layer: Layer, place: Int, count: Int
    var body: some View {
        let all = center.meant(layer.id)
        Button("Bring to Front") { center.arrange(all) { _, n in n - 1 } }.disabled(all.count == 1 && place == count - 1)
        Button("Bring Forward") { center.arrange(all) { i, _ in i + 1 } }.disabled(all.count == 1 && place == count - 1)
        Button("Send Backward") { center.arrange(all) { i, _ in i - 1 } }.disabled(all.count == 1 && place == 0)
        Button("Send to Back") { center.arrange(all) { _, _ in 0 } }.disabled(all.count == 1 && place == 0)
        Divider()
        Button("Flip Left to Right") { center.flip(all) }
        Button("Flip Upside Down") { center.flip(all, isUpsideDown: true) }
        Button("Turn Right") { center.turn(all, by: .pi / 2) }
        Button("Turn Left") { center.turn(all, by: -.pi / 2) }
        if layer.hasDrawing { Divider(); Button(layer.isAsDrawn ? "Show the Finished Picture" : "Show My Drawing") { center.showDrawing(layer.id, !layer.isAsDrawn) } }
        Divider()
        Button(layer.isHidden ? "Show" : "Hide") { center.hide(all, !layer.isHidden) }
    }
}

/// All things on the page at the right edge, the front one at the top. They slide in when the pointer rests there.
struct LayerStrip: View {
    let studio: Studio, top: CGFloat
    @State private var task: Task<Void, Never>?
    @State private var dragged: (id: LayerID, by: CGFloat)?
    private var center: BoardCenter { studio.center }
    static let width: CGFloat = 236, row: CGFloat = 58, pitch: CGFloat = 64
    /// Shift, or Command as in every list.
    private static var adds: Bool { !(NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).isDisjoint(with: [.shift, .command]) }
    /// The place from the back of a row that was dragged so far down. The list begins with the front.
    static func place(from i: Int, by far: CGFloat, count: Int) -> Int { min(count - 1, max(0, i - Int((far / pitch).rounded()))) }
    var body: some View {
        ZStack(alignment: .trailing) {
            EdgeSense(strip: Self.width, isLeft: false, isOpen: studio.showsLayers) { over in if studio.preferences.value.stripOnHover && !studio.hand.isOn || !over { rest(over, 0.22) } }.frame(width: PageStrip.edge)
            if studio.showsLayers { list.transition(.move(edge: .trailing)) }
        }
        .frame(maxHeight: .infinity, alignment: .trailing).animation(.spring(duration: 0.3), value: studio.showsLayers)
    }
    private func rest(_ over: Bool, _ seconds: Double) {
        task?.cancel()
        task = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled, over || dragged == nil { studio.showsLayers = over } }
    }
    private var list: some View {
        let page = center.seen(center.page), layers = Array(page.layers.reversed())
        return ScrollView(.vertical) {
            VStack(spacing: Self.pitch - Self.row) {
                Text("Layers").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.white.opacity(0.75)).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12)
                if layers.isEmpty { Text("What is drawn shows up here, one row for each thing.").font(.system(size: 12)).foregroundStyle(Color.white.opacity(0.75)).padding(12) }
                ForEach(Array(layers.enumerated()), id: \.element.id) { n, l in row(l, place: layers.count - 1 - n, count: layers.count, page) }
            }.padding(.vertical, 14).padding(.top, top)
        }.scrollIndicators(.never)
            .frame(width: Self.width).background(.regularMaterial).overlay(alignment: .leading) { Rectangle().fill(.black.opacity(0.35)).frame(width: 1) }
            .environment(\.colorScheme, .dark).shadow(color: .black.opacity(0.3), radius: 12)
            .onHover { rest($0, $0 ? 0 : 0.45) }.accessibilityElement(children: .contain).accessibilityLabel("Layers")
    }
    private func shift(_ i: Int, _ id: LayerID, _ count: Int) -> CGFloat {
        guard let d = dragged, let from = center.layers.firstIndex(where: { $0.id == d.id }) else { return 0 }
        if d.id == id { return d.by }
        let to = Self.place(from: from, by: d.by, count: count)
        return from < i && i <= to ? Self.pitch : to <= i && i < from ? -Self.pitch : 0
    }
    private func row(_ l: Layer, place i: Int, count: Int, _ page: BoardPage) -> some View {
        let isPicked = center.isChosen(l.id), isHeld = dragged?.id == l.id
        return HStack(spacing: 9) {
            LayerPicture(studio: studio, page: page, layer: l).frame(width: 78, height: 78 * Pad.height).clipShape(.rect(cornerRadius: 5)).opacity(l.isHidden ? 0.35 : 1)
            ThingName(name: l.name, style: center.board.style, size: 15).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).opacity(l.isHidden ? 0.5 : 1)
            VStack(spacing: 2) {
                Button { center.hideLayer(l.id, !l.isHidden) } label: { Image(systemName: l.isHidden ? "eye.slash" : "eye").font(.system(size: 13)).frame(width: 26, height: l.hasDrawing ? 23 : 30).contentShape(.rect) }.buttonStyle(.plain).foregroundStyle(Color.white.opacity(0.75)).help(l.isHidden ? "Show" : "Hide").accessibilityLabel(l.isHidden ? "Show \(l.name)" : "Hide \(l.name)")
                // The chalk it was made of. Not where there was none.
                if l.hasDrawing {
                    let title = l.isAsDrawn ? "Show the finished picture" : "Show my own drawing"
                    Button { center.showDrawing(l.id, !l.isAsDrawn) } label: { Image(systemName: "scribble.variable").font(.system(size: 13, weight: .medium)).frame(width: 26, height: 23).background(l.isAsDrawn ? Color.accentColor : .clear, in: .rect(cornerRadius: 6)).contentShape(.rect) }
                        .buttonStyle(.plain).foregroundStyle(Color.white.opacity(l.isAsDrawn ? 1 : 0.75)).help(title).accessibilityLabel("\(title): \(l.name)").accessibilityIdentifier("layer.drawing")
                }
            }
        }
        .padding(.horizontal, 7).frame(width: Self.width - 16, height: Self.row).background(isPicked ? Color.accentColor.opacity(0.45) : .white.opacity(isHeld ? 0.2 : 0.06), in: .rect(cornerRadius: 9)).contentShape(.rect)
        .offset(y: shift(i, l.id, count)).shadow(color: .black.opacity(isHeld ? 0.5 : 0), radius: 8).zIndex(isHeld ? 1 : 0)
        .animation(isHeld ? nil : .easeOut(duration: 0.16), value: shift(i, l.id, count))
        .onTapGesture { if Self.adds { center.toggle(l.id) } else { center.select(isPicked && !center.isGroup ? nil : l.id) } }
        .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .global).onChanged { dragged = (l.id, $0.translation.height) }.onEnded { v in
            dragged = nil
            center.arrangeLayer(l.id, to: Self.place(from: i, by: v.translation.height, count: count))
        })
        .contextMenu { EditMenu(studio: studio, ids: center.meant(l.id)); Divider(); LayerMenu(center: center, layer: l, place: i, count: count) }
        .accessibilityElement(children: .contain).accessibilityLabel(l.name).accessibilityAddTraits(isPicked ? .isSelected : []).accessibilityIdentifier("layer.\(i)")
    }
}

/// A thing on its own, as large as fits.
private struct LayerPicture: View {
    let studio: Studio, page: BoardPage, layer: Layer
    var body: some View {
        let style = studio.center.board.style
        Group { if let image = studio.thumbs.layer(layer, page, style, photo: studio.photo) { Image(nsImage: image).resizable() } else { Rectangle().fill((style.paper ?? page.paper).sheet) } }
    }
}

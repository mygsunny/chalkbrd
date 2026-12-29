import SwiftUI

/// Takes hold of the things on the page: a click picks one, a drag moves it, its corner makes it larger or smaller.
struct LayerHandles: View {
    let studio: Studio, width: CGFloat
    @State private var under: LayerID?
    /// What the drag began on. Nothing: an empty place on the page.
    @State private var held: LayerID?
    @State private var isHolding = false
    private var center: BoardCenter { studio.center }
    var body: some View {
        let layers = center.layers, on = { (r: CGRect) in CGRect(x: r.minX * width, y: r.minY * width, width: r.width * width, height: r.height * width) }
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect)
                .onContinuousHover(coordinateSpace: .local) { p in
                    guard !isHolding else { return }
                    let new: LayerID? = if case .active(let at) = p { center.page.layer(at: CGPoint(x: at.x / width, y: at.y / width)) } else { nil }
                    if new != under { under = new }
                }
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { v in
                    if !isHolding { isHolding = true; held = center.page.layer(at: CGPoint(x: v.startLocation.x / width, y: v.startLocation.y / width)); studio.leaveField() }
                    guard let held, hypot(v.translation.width, v.translation.height) > 4 || center.dragged != nil else { return }
                    center.select(held)
                    guard let box = center.dragged?.box ?? layers.first(where: { $0.id == held })?.box else { return }
                    center.dragged = (held, CGPoint(x: v.translation.width / width, y: v.translation.height / width), 1, box)
                }.onEnded { v in
                    if let d = center.dragged { center.dragged = nil; center.moveLayer(d.id, by: d.by) } else {
                        // A click on what is picked already lets it go again, and so does one beside everything.
                        center.select(held == center.selected ? nil : held)
                    }
                    (held, isHolding) = (nil, false)
                })
            if let l = layers.first(where: { $0.id == (center.selected ?? under) }), !l.isHidden {
                let isPicked = l.id == center.selected, r = on(l.box).insetBy(dx: -7, dy: -7), d = center.dragged?.id == l.id ? center.dragged : nil, s = d?.scale ?? 1
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor.opacity(isPicked ? 0.95 : 0.45), style: StrokeStyle(lineWidth: isPicked ? 2 : 1.5, dash: isPicked ? [] : [6, 5])).allowsHitTesting(false)
                    if isPicked {
                        Text(l.name.isEmpty ? "Thing" : l.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 3).background(Color.accentColor, in: .capsule).fixedSize().offset(x: 0, y: -26).allowsHitTesting(false)
                        Circle().fill(.white).overlay { Circle().strokeBorder(Color.accentColor, lineWidth: 2.5) }.frame(width: 16, height: 16).contentShape(Circle().inset(by: -8))
                            .position(x: r.width * s, y: r.height * s)
                            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { v in
                                let half = CGPoint(x: r.width / 2, y: r.height / 2), far = hypot(half.x, half.y)
                                // Around its middle, as far as the corner is drawn out.
                                center.dragged = (l.id, .zero, max(0.1, min(8, ((half.x + v.translation.width) * half.x + (half.y + v.translation.height) * half.y) / max(1, far * far))), l.box)
                            }.onEnded { _ in if let d = center.dragged { center.dragged = nil; center.moveLayer(d.id, by: d.by, scale: d.scale) } })
                    }
                }
                .frame(width: r.width * s, height: r.height * s, alignment: .topLeading)
                .offset(x: r.midX - r.width * s / 2 + (d?.by.x ?? 0) * width, y: r.midY - r.height * s / 2 + (d?.by.y ?? 0) * width)
            }
        }
        .frame(width: width, height: width * Pad.height, alignment: .topLeading)
        .contextMenu {
            if let id = center.selected ?? under, let i = layers.firstIndex(where: { $0.id == id }) { LayerMenu(center: center, layer: layers[i], place: i, count: layers.count) }
        }
    }
}

struct LayerMenu: View {
    let center: BoardCenter, layer: Layer, place: Int, count: Int
    var body: some View {
        Text(layer.name.isEmpty ? "Thing" : layer.name)
        Button("Bring to Front") { center.arrangeLayer(layer.id, to: count - 1) }.disabled(place == count - 1)
        Button("Bring Forward") { center.arrangeLayer(layer.id, to: place + 1) }.disabled(place == count - 1)
        Button("Send Backward") { center.arrangeLayer(layer.id, to: place - 1) }.disabled(place == 0)
        Button("Send to Back") { center.arrangeLayer(layer.id, to: 0) }.disabled(place == 0)
        Divider()
        Button(layer.isHidden ? "Show" : "Hide") { center.hideLayer(layer.id, !layer.isHidden) }
        Button("Remove", role: .destructive) { center.removeLayer(layer.id) }
    }
}

/// All things on the page at the right edge, the front one at the top. They slide in when the pointer rests there.
struct LayerStrip: View {
    let studio: Studio, top: CGFloat
    @State private var task: Task<Void, Never>?
    @State private var dragged: (id: LayerID, by: CGFloat)?
    private var center: BoardCenter { studio.center }
    static let width: CGFloat = 236, row: CGFloat = 58, pitch: CGFloat = 64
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
        let isPicked = center.selected == l.id, isHeld = dragged?.id == l.id
        return HStack(spacing: 9) {
            LayerPicture(studio: studio, page: page, layer: l).frame(width: 78, height: 78 * Pad.height).clipShape(.rect(cornerRadius: 5)).opacity(l.isHidden ? 0.35 : 1)
            Text(l.name.isEmpty ? "Thing" : l.name).font(.system(size: 12.5, weight: isPicked ? .semibold : .regular)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).opacity(l.isHidden ? 0.5 : 1)
            Button { center.hideLayer(l.id, !l.isHidden) } label: { Image(systemName: l.isHidden ? "eye.slash" : "eye").font(.system(size: 13)).frame(width: 26, height: 30).contentShape(.rect) }.buttonStyle(.plain).foregroundStyle(Color.white.opacity(0.75)).help(l.isHidden ? "Show" : "Hide").accessibilityLabel(l.isHidden ? "Show \(l.name)" : "Hide \(l.name)")
        }
        .padding(.horizontal, 7).frame(width: Self.width - 16, height: Self.row).background(isPicked ? Color.accentColor.opacity(0.45) : .white.opacity(isHeld ? 0.2 : 0.06), in: .rect(cornerRadius: 9)).contentShape(.rect)
        .offset(y: shift(i, l.id, count)).shadow(color: .black.opacity(isHeld ? 0.5 : 0), radius: 8).zIndex(isHeld ? 1 : 0)
        .animation(isHeld ? nil : .easeOut(duration: 0.16), value: shift(i, l.id, count))
        .onTapGesture { center.select(isPicked ? nil : l.id) }
        .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .global).onChanged { dragged = (l.id, $0.translation.height) }.onEnded { v in
            dragged = nil
            center.arrangeLayer(l.id, to: Self.place(from: i, by: v.translation.height, count: count))
        })
        .contextMenu { LayerMenu(center: center, layer: l, place: i, count: count) }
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

import SwiftUI

/// The bar at the bottom of the board: the microphone, what is typed, and what can be done with the page.
struct CommandBar: View {
    let studio: Studio
    var isTyping: FocusState<Bool>.Binding
    private var center: BoardCenter { studio.center }
    var body: some View {
        VStack(spacing: 8) {
            if let (text, url) = studio.earProblem { note(text) { if let url { Button("Open Settings") { NSWorkspace.shared.open(url) } } } }
            if let text = center.problem { note(text) { if center.canTryAgain { Button("Try Again") { center.tryAgain() } } } }
            if let text = studio.store.problem { note(text) {} }
            HStack(spacing: 4) {
                button(studio.isOpen ? "stop.fill" : "mic.fill", studio.isOpen ? "Stop listening" : "Tell a story: the microphone stays open", "bar.mic", tint: studio.isOpen ? .red : nil) { studio.toggleMicrophone() }
                TextField(center.awaits == nil ? "Say or type what to draw" : "Say or type who and what to paint", text: Binding { studio.command } set: { studio.command = $0 }).textFieldStyle(.plain).font(.system(size: 16)).focused(isTyping).frame(width: 330).padding(.horizontal, 8)
                    .onSubmit { studio.submit(); isTyping.wrappedValue = false }.onExitCommand { studio.command = ""; isTyping.wrappedValue = false }.accessibilityIdentifier("bar.field")
                button("photo.badge.plus", "Put a photo on the page", "bar.photo") { studio.choosePhoto() }
                line
                button("arrow.uturn.backward", "Undo", "bar.undo", isOn: center.canUndo) { center.undo() }
                button("arrow.uturn.forward", "Redo", "bar.redo", isOn: center.canRedo) { center.redo() }
                button("stop.circle", "Stop drawing", "bar.stop", isOn: center.isBusy || !center.jobs.isEmpty) { center.stop() }
                line
                Picker("", selection: Binding { center.isStoryboard } set: { center.setStoryboard($0) }) {
                    Image(systemName: "rectangle").accessibilityLabel("Picture").help("One large picture on a page").tag(false)
                    Image(systemName: "rectangle.grid.3x2").accessibilityLabel("Storyboard").help("Storyboard: a grid of scenes on a page").tag(true)
                }.pickerStyle(.segmented).labelsHidden().fixedSize().accessibilityIdentifier("bar.mode")
                StyleMenu(studio: studio)
                button("books.vertical", "Library", "bar.library") { center.save(); studio.showsLibrary = true }
                Menu {
                    Button("New Board", systemImage: "plus.rectangle") { studio.newBoard() }
                    Button("New Page", systemImage: "doc.badge.plus") { center.addPage() }
                    if center.page.film != nil { Button("Play the Movement Again", systemImage: "play.circle") { center.playAgain() } }
                    Button(center.isReading ? "Stop Reading" : "Read It to Me", systemImage: "speaker.wave.2") { center.readAloud() }
                    Button("Bring a Picture to Life… (alpha)", systemImage: "sparkles.rectangle.stack") { studio.bringPictureToLife() }
                    Divider()
                    Button("Save as PDF…", systemImage: "square.and.arrow.down") { studio.exportPDF() }
                    Button("Save as a Movie, GIF or Living Page…", systemImage: "film") { studio.exportMovie() }
                    Button("Save This Page as a Picture…", systemImage: "photo") { studio.exportPicture() }
                    Button("Print…", systemImage: "printer") { studio.printBoard() }
                    Divider()
                    Toggle("Animate Characters", isOn: Binding { studio.preferences.value.animates } set: { studio.preferences.value.animates = $0 })
                    Picker("Movement", selection: Binding { studio.preferences.value.movesLively } set: { studio.preferences.value.movesLively = $0 }) { Text("Calm").tag(false); Text("Lively (alpha)").tag(true) }.pickerStyle(.menu).disabled(!studio.preferences.value.animates)
                    Toggle("Live Background", isOn: Binding { studio.preferences.value.livesOn } set: { studio.preferences.value.livesOn = $0 })
                    Divider()
                    Button("Settings…", systemImage: "gearshape") { studio.showSettings() }
                    Button("Hide the Board", systemImage: "eye.slash") { studio.hideBoard() }
                } label: { Image(systemName: "ellipsis").font(.system(size: 16, weight: .medium)).frame(width: 34, height: 34).contentShape(.rect) }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().accessibilityLabel("More").accessibilityIdentifier("bar.more")
            }
            .padding(.horizontal, 10).padding(.vertical, 6).background(.regularMaterial, in: .capsule).overlay { Capsule().strokeBorder(.white.opacity(0.14)) }.shadow(color: .black.opacity(0.28), radius: 14, y: 5)
        }.environment(\.colorScheme, .dark)
    }
    private var line: some View { Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 20).padding(.horizontal, 4) }
    private func button(_ symbol: String, _ title: String, _ id: String, tint: Color? = nil, isOn: Bool = true, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(tint ?? .primary).frame(width: 34, height: 34).contentShape(.rect) }
            .buttonStyle(.plain).disabled(!isOn).opacity(isOn ? 1 : 0.35).help(title).accessibilityLabel(title).accessibilityIdentifier(id)
    }
    private func note(_ text: String, @ViewBuilder _ more: () -> some View) -> some View {
        HStack(spacing: 10) { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange); Text(text).font(.system(size: 13)); more() }
            .padding(.horizontal, 14).padding(.vertical, 8).background(.regularMaterial, in: .capsule)
    }
}

/// What kind of movie, how much of the story, and how sharp: below the name in the save panel.
struct MovieForm: View {
    @State var order: MovieOrder
    let hasPages: Bool, changed: (MovieOrder) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Format:", selection: $order.kind) { ForEach(MovieOrder.Kind.allCases) { Text($0.title).tag($0) } }.accessibilityIdentifier("movie.kind")
            Text(order.kind == .movie && order.isHEVC ? "A good third smaller and as sharp. For newer devices: some Windows PCs cannot play it." : order.kind.note).font(.caption).foregroundStyle(.secondary)
            if order.kind != .gif {
                Picker("Size:", selection: $order.lines) { ForEach(MovieOrder.sizes, id: \.self) { Text(verbatim: "\($0)p").tag($0) } }.pickerStyle(.segmented).fixedSize()
                if order.kind == .movie { Picker("Compression:", selection: $order.isHEVC) { Text(verbatim: "H.264").tag(false); Text(verbatim: "HEVC").tag(true) }.pickerStyle(.segmented).fixedSize().accessibilityIdentifier("movie.codec") }
                if hasPages { Picker("Pages:", selection: $order.isWhole) { Text("The whole story").tag(true); Text("Only this page").tag(false) }.pickerStyle(.segmented).fixedSize() }
                HStack(spacing: 18) {
                    Toggle("Title and “The End”", isOn: $order.hasCards).disabled(hasPages && !order.isWhole).accessibilityIdentifier("movie.cards")
                    Toggle("Subtitles", isOn: $order.hasSubtitles).accessibilityIdentifier("movie.subtitles")
                    Toggle("Music", isOn: $order.hasMusic).help("Soft music that the app composes for this story").accessibilityIdentifier("movie.music")
                }.padding(.top, 2)
            }
        }.padding(16).frame(width: 480, height: 226, alignment: .topLeading).onChange(of: order) { changed(order) }
    }
}
/// The styles with a small drawing of each.
struct StyleMenu: View {
    let studio: Studio
    var body: some View {
        Button { studio.picksStyle.toggle() } label: { Image(systemName: "paintpalette").font(.system(size: 16, weight: .medium)).frame(width: 34, height: 34).contentShape(.rect) }
            .buttonStyle(.plain).help("Art style").accessibilityLabel("Art style").accessibilityIdentifier("bar.style")
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(StyleAnchor.space)).midX } action: { studio.styleButton = $0 }
    }
}
/// Where the styles open from: the lower edge of the window, below the button. It stays there while the bar goes away, so they always stand above it and never jump.
struct StyleAnchor: View {
    static let space = "board"
    let studio: Studio
    @State private var room: CGFloat = 800
    var body: some View {
        Color.clear.frame(width: 34, height: 2)
            .popover(isPresented: Binding { studio.picksStyle } set: { studio.picksStyle = $0 }, arrowEdge: .top) { StylePicker(studio: studio, height: room) { studio.picksStyle = false } }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { _ in measure() }
            .onChange(of: studio.picksStyle, initial: true) { measure() }
    }
    /// No taller than what is free above the edge, or macOS would put it at the side.
    private func measure() {
        guard let w = studio.window, let screen = w.screen ?? NSScreen.main else { return }
        room = Self.room(window: w.frame, screen: screen.visibleFrame)
    }
    static func room(window: CGRect, screen: CGRect) -> CGFloat { min(836, max(300, screen.maxY - max(window.minY, screen.minY) - 44)) }
}
/// All styles. One that the open board cannot turn into is offered on a new board.
struct StylePicker: View {
    let studio: Studio
    var height: CGFloat = 836
    let close: () -> Void
    @State private var wanted: DrawingStyle?
    var body: some View {
        // Below the styles and not over them, or a click could land on what is behind it.
        VStack(spacing: 0) {
            StyleGrid(chosen: studio.center.board.style, look: studio.center.board.likeness?.painted, isFree: studio.center.mayTurn, onLook: { l in close(); studio.paint(in: l) }) { s in if studio.center.mayTurn(into: s) { studio.center.setStyle(s); wanted = nil } else { wanted = s } }
                if let s = wanted {
                    Divider()
                    HStack(spacing: 12) {
                        Text("This board stays in \(studio.center.board.style.title). \(s.title) begins on a new one.").font(.system(size: 13))
                        Spacer()
                        Button("New Board in \(s.title)") { wanted = nil; close(); studio.newBoard(s) }.buttonStyle(.borderedProminent).accessibilityIdentifier("style.new")
                    }.padding(12)
                }
            }
            .frame(width: 660, height: height)
    }
}
/// What the palette offers, in its order: the pens in one folder, the arts, the looks a photo is painted in, and oil.
nonisolated enum StyleTile: Hashable {
    case pens, style(DrawingStyle), look(PaintedLook), back
    /// `withLooks`: not where a style for new boards is chosen, as those begin with a photo.
    @MainActor static func all(withLooks: Bool) -> [StyleTile] { [.pens] + DrawingStyle.arts.dropLast().map(StyleTile.style) + (withLooks ? PaintedLook.allCases.map(StyleTile.look) : []) + DrawingStyle.arts.suffix(1).map(StyleTile.style) }
    /// Inside the folder. The way back is the last one.
    @MainActor static var inFolder: [StyleTile] { DrawingStyle.pens.map(StyleTile.style) + [.back] }
}
struct StyleGrid: View {
    let chosen: DrawingStyle
    /// The look of a painted board.
    var look: PaintedLook?
    /// What the board that is open can be shown in.
    var isFree: (DrawingStyle) -> Bool = { _ in true }
    var width: CGFloat = 628
    /// Nil where they cannot be chosen.
    var onLook: ((PaintedLook) -> Void)?
    let choose: (DrawingStyle) -> Void
    @State private var isInPens = false
    private var wide: CGFloat { (width - 20) / 3 }
    private var size: CGSize { CGSize(width: wide - 4, height: (wide - 4) * Pad.height) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if isInPens { heading("Pen styles", "One drawing, nine pens: the same drawing with other lines and colors. You can switch at any time.") } else { heading("Art styles", "Each draws in its own way, so a board stays in the one it was begun in.") }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(wide), spacing: 10, alignment: .top), count: 3), alignment: .leading, spacing: 10) {
                    ForEach(isInPens ? StyleTile.inFolder : StyleTile.all(withLooks: onLook != nil), id: \.self) { tile($0) }
                }
            }.padding(14)
        }.id(isInPens)
    }
    private func heading(_ title: String, _ note: String) -> some View { VStack(alignment: .leading, spacing: 1) { Text(title).font(.system(size: 14, weight: .semibold)); Text(note).font(.system(size: 12)).foregroundStyle(.secondary) } }
    @ViewBuilder private func tile(_ t: StyleTile) -> some View {
        switch t {
        case .pens:
            card("Pen styles", isOn: DrawingStyle.pens.contains(chosen), id: "style.pens", help: "Nine pens for one and the same drawing.") { isInPens = true } picture: { folder }
        case .back:
            card("Back", isOn: false, id: "style.back", help: "All art styles") { isInPens = false } picture: { Color.primary.opacity(0.07).overlay { Image(systemName: "chevron.left").font(.system(size: 34, weight: .medium)).foregroundStyle(.secondary) } }
        case .style(let s):
            card(s.title, caution: s.caution, isOn: s == chosen, id: "style.\(s.rawValue)", help: s.note) { choose(s) } picture: {
                if s.isArt, let image = Self.picture(s) { Image(nsImage: image).resizable() } else { StillPage(page: .sample, style: s, width: size.width) }
            }.opacity(isFree(s) ? 1 : 0.6)
        case .look(let l):
            card(l.title, note: l.caution, isOn: chosen == .painted && look == l, id: "style.look.\(l.rawValue)", help: l.note + " Say what happens, or add a photo of who it is about. " + PaintedLook.usage) { onLook?(l) } picture: {
                if let image = LookSheet.picture(l) { Color.clear.overlay(alignment: .top) { Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fill) } }
            }
        }
    }
    /// All nine, small, as they lie in it.
    private var folder: some View {
        let gap: CGFloat = 5, w = (size.width - gap * 4) / 3, h = (size.height - gap * 4) / 3
        return Color.primary.opacity(0.1).overlay {
            VStack(spacing: gap) { ForEach(0..<3, id: \.self) { y in HStack(spacing: gap) { ForEach(DrawingStyle.pens[y * 3..<y * 3 + 3], id: \.self) { StillPage(page: .sample, style: $0, width: w).frame(width: w, height: h).clipShape(.rect(cornerRadius: 3)) } } } }
        }
    }
    private func card(_ title: String, caution: String? = nil, note: String? = nil, isOn: Bool, id: String, help: String, _ act: @escaping () -> Void, @ViewBuilder picture: () -> some View) -> some View {
        Button(action: act) {
            VStack(spacing: 4) {
                picture().frame(width: size.width, height: size.height).clipShape(.rect(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(isOn ? Color.accentColor : .primary.opacity(0.15), lineWidth: isOn ? 3 : 1) }
                HStack(spacing: 4) {
                    Text(title).font(.system(size: 12, weight: isOn ? .semibold : .regular))
                    if let caution { Text(caution).font(.system(size: 11, weight: .medium)).foregroundStyle(.orange) }
                }.lineLimit(1).minimumScaleFactor(0.6)
                if let note { Text(note).font(.system(size: 11, weight: .medium)).foregroundStyle(.orange).padding(.top, -3) }
            }.contentShape(.rect)
        }.buttonStyle(.plain).help(help).accessibilityLabel([title, caution ?? note].compactMap { $0 }.joined(separator: ", ")).accessibilityIdentifier(id)
    }
    /// The same scene, drawn in each art by the AI and kept with the app.
    private static func picture(_ s: DrawingStyle) -> NSImage? { Bundle.main.url(forResource: "style-\(s.rawValue)", withExtension: "jpg").flatMap(NSImage.init(contentsOf:)) }
}
extension BoardPage {
    /// A house on a hill with a tree, to show what a style looks like.
    static let sample: BoardPage = {
        let strokes: [[String: Any]] = [
            ["k": "b", "p": [760, 60, 890, 190], "f": "oval", "c": "strong yellow"],
            ["k": "l", "p": [0, 470, 220, 400, 520, 430, 800, 390, 1000, 430, 1000, 620, 0, 620], "f": "c", "c": "green"], ["k": "scatter", "p": [], "n": 26, "size": 26, "f": "dash", "c": "green"],
            ["k": "b", "p": [320, 250, 600, 450], "f": "rect", "c": "red"],
            ["k": "l", "p": [280, 260, 460, 110, 640, 260], "f": "c", "c": "blue"], ["k": "hatch", "p": [], "gap": 14, "f": "shade", "c": "blue"],
            ["k": "b", "p": [360, 290, 430, 350], "f": "rect", "c": "strong yellow"], ["k": "b", "p": [490, 330, 555, 450], "f": "rect", "c": "orange"],
            ["k": "b", "p": [140, 330, 170, 440], "f": "rect", "c": "orange"], ["k": "l", "p": [155, 130, 240, 190, 230, 320, 155, 350, 80, 320, 70, 190], "f": "cs", "c": "strong green"],
        ]
        var items: [PadItem] = [], body: PadItem?
        for s in strokes { let new = PadItem.all(s, in: body); if PadItem.isBody(s) { body = new.last }; items += new }
        return BoardPage(steps: [Step(id: 1, name: "house", sketch: Pad.solid(items, named: "house"))])
    }()
}

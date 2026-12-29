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
                TextField("Say or type what to draw", text: Binding { studio.command } set: { studio.command = $0 }).textFieldStyle(.plain).font(.system(size: 16)).focused(isTyping).frame(width: 330).padding(.horizontal, 8)
                    .onSubmit { studio.submit(); isTyping.wrappedValue = false }.onExitCommand { studio.command = ""; isTyping.wrappedValue = false }.accessibilityIdentifier("bar.field")
                button("photo.badge.plus", "Put a photo on the page", "bar.photo") { studio.choosePhoto() }
                line
                button("arrow.uturn.backward", "Undo", "bar.undo", isOn: center.canUndo) { center.undo() }
                button("arrow.uturn.forward", "Redo", "bar.redo", isOn: center.canRedo) { center.redo() }
                button("stop.circle", "Stop drawing", "bar.stop", isOn: center.isBusy || !center.jobs.isEmpty) { center.stop() }
                line
                StyleMenu(studio: studio)
                button("books.vertical", "Library", "bar.library") { center.save(); studio.showsLibrary = true }
                Menu {
                    Button("New Board", systemImage: "plus.rectangle") { studio.newBoard() }
                    Button("New Page", systemImage: "doc.badge.plus") { center.addPage() }
                    if center.page.film != nil { Button("Play the Movement Again", systemImage: "play.circle") { center.playAgain() } }
                    Button(center.isReading ? "Stop Reading" : "Read It to Me", systemImage: "speaker.wave.2") { center.readAloud() }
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
    @State private var isOpen = false
    var body: some View {
        Button { isOpen.toggle() } label: { Image(systemName: "paintpalette").font(.system(size: 16, weight: .medium)).frame(width: 34, height: 34).contentShape(.rect) }
            .buttonStyle(.plain).help("Pen style").accessibilityLabel("Pen style").accessibilityIdentifier("bar.style")
            .popover(isPresented: $isOpen, arrowEdge: .top) { StylePicker(studio: studio) }
    }
}
/// The nine pens, each with the same small drawing. The board that is open can be shown with another one at any time.
struct StylePicker: View {
    let studio: Studio
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) { Text("Pen styles").font(.system(size: 14, weight: .semibold)); Text("One drawing, nine pens: the same drawing with other lines and colors. You can switch at any time.").font(.system(size: 12)).foregroundStyle(.secondary) }
            StyleGrid(chosen: studio.center.board.style) { studio.center.setStyle($0) }
        }.padding(16)
    }
}
struct StyleGrid: View {
    let chosen: DrawingStyle
    var width: CGFloat = 628
    let choose: (DrawingStyle) -> Void
    private var wide: CGFloat { (width - 20) / 3 }
    private var size: CGSize { CGSize(width: wide - 4, height: (wide - 4) * Pad.height) }
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(wide), spacing: 10, alignment: .top), count: 3), alignment: .leading, spacing: 10) { ForEach(DrawingStyle.pens, id: \.self) { tile($0) } }.frame(width: width)
    }
    private func tile(_ s: DrawingStyle) -> some View {
        Button { choose(s) } label: {
            VStack(spacing: 4) {
                StillPage(page: .sample, style: s, width: size.width).frame(width: size.width, height: size.height).clipShape(.rect(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(s == chosen ? Color.accentColor : .primary.opacity(0.15), lineWidth: s == chosen ? 3 : 1) }
                Text(s.title).font(.system(size: 12, weight: s == chosen ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.6)
            }.contentShape(.rect)
        }.buttonStyle(.plain).help(s.note).accessibilityLabel(s.title).accessibilityIdentifier("style.\(s.rawValue)")
    }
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

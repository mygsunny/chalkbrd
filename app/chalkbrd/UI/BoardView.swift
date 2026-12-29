import SwiftUI
import UniformTypeIdentifiers

/// The whole window: the page, and what slides in at its edges when it is wanted.
struct BoardView: View {
    let studio: Studio, pen: PenHand
    /// Room at the top where nothing is drawn.
    let top: CGFloat
    @State private var isAtBar = false
    @State private var isNear = false
    @State private var isDropped = false
    @State private var height: CGFloat = 0
    /// The width the page is laid out for. While the window is being resized the page is only shown larger or smaller, and laid out once, when the hand rests: anew at every step would stall.
    @State private var settled: CGFloat = 0
    @FocusState private var isTyping: Bool
    private var center: BoardCenter { studio.center }

    /// How wide the page is laid out.
    static func wide(_ room: CGSize) -> CGFloat { min(room.width, room.height / Pad.height) }
    var body: some View {
        GeometryReader { g in
            let room = CGSize(width: g.size.width, height: g.size.height - top), page = center.page, width = Self.wide(room), laid = settled > 0 ? settled : width
            ZStack(alignment: .topLeading) {
                PaperView(paper: center.paper, style: center.board.style, k: width / Pad.wide).animation(.easeInOut(duration: PageView.fade), value: center.paper)
                ZStack(alignment: .topLeading) {
                    PageLayer(studio: studio, page: page, board: center.board.id, style: center.board.style, width: laid)
                        .id(page.id)
                        .transition(.push(from: center.turnsBack ? .leading : .trailing))
                }
                .animation(.easeInOut(duration: 0.38), value: page.id)
                .frame(width: laid, height: laid * Pad.height).environment(\.isResizing, laid != width).scaleEffect(width / laid).position(x: g.size.width / 2, y: top + room.height / 2)
                PaintsAhead(studio: studio, width: laid)
                if !studio.showsLibrary {
                    if page.isEmpty, !center.isBusy, center.hearing == .none, !studio.hand.isOn {
                        // On every page that is still empty, not only on the first.
                        Welcome(studio: studio, room: room).position(x: g.size.width / 2, y: top + room.height * 0.42)
                        if studio.preferences.value.stripOnHover, studio.isReady { SideHints(ink: center.paper.ink, scale: min(1.2, max(0.72, room.width / 1190))).frame(width: g.size.width, height: g.size.height).allowsHitTesting(false) }
                    }
                    footer.frame(width: g.size.width, height: g.size.height, alignment: .bottom)
                    PageStrip(studio: studio, top: top).frame(height: g.size.height)
                    LayerStrip(studio: studio, top: top).frame(width: g.size.width, height: g.size.height, alignment: .trailing)
                } else {
                    // The bar of the window comes over the uppermost part, where the pointer brings it.
                    LibraryView(studio: studio).padding(.top, top + WindowBar.high).background(Color(nsColor: .windowBackgroundColor)).transition(.opacity)
                }
                if lightsUp { Glow(size: studio.preferences.value.edgeGlow).frame(width: g.size.width, height: g.size.height).transition(.opacity) }
                if !studio.showsLibrary { HandOverlay(hand: studio.hand, frame: CGRect(x: (g.size.width - width) / 2, y: top + (room.height - width * Pad.height) / 2, width: width, height: width * Pad.height)) }
                status.padding(.top, top + (studio.showsLibrary ? 70 : 14)).padding(.trailing, 18).frame(width: g.size.width, alignment: .trailing)
                if isDropped { RoundedRectangle(cornerRadius: 18).strokeBorder(.blue, lineWidth: 5).padding(8).allowsHitTesting(false) }
            }
            .animation(.easeInOut(duration: 0.5), value: lightsUp)
            .task(id: width) {
                if settled > 0, settled != width { try? await Task.sleep(for: .milliseconds(180)) }
                if !Task.isCancelled { settled = width }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: studio.showsLibrary)
        .environment(\.pen, pen)
        // Only looked at, so that nothing lies between the pointer and the page.
        .onContinuousHover(coordinateSpace: .local) { p in if case .active(let at) = p { let near = at.y > height - (showsBar ? 150 : 34); if near != isNear { isNear = near } } else if isNear { isNear = false } }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .onChange(of: studio.wantsField) { isTyping = true }
        .onChange(of: center.board.title, initial: true) { _, t in studio.window?.title = t.isEmpty ? "chalkbrd" : t }
        .onDrop(of: [.fileURL, .image], isTargeted: $isDropped) { drop($0) }
        .alert("Send photos to ChatGPT?", isPresented: Binding { studio.asksToShare != nil } set: { if !$0, studio.asksToShare != nil { studio.share(false) } }) {
            Button("Put It on the Page") { studio.share(true) }
            Button("Cancel", role: .cancel) { studio.share(false) }
        } message: { Text("A photo on a page is sent to ChatGPT with what you ask about that page, so that it can draw after it. It is kept in this board on your Mac.") }
        .ignoresSafeArea()
    }

    /// The first thing is said for an empty page, or thought about: until the pen begins.
    private var lightsUp: Bool { studio.preferences.value.edgeGlow > 0.05 && !studio.showsLibrary && center.page.isEmpty && (center.hearing != .none || studio.stage != .off || center.work != .idle || !center.jobs.isEmpty || studio.hand.isOn) }
    /// What is said, and the bar.
    private var footer: some View {
        VStack(spacing: 12) {
            let isHeard = center.hearing != .none, text = isHeard ? String(center.heard.suffix(140)) : studio.preferences.value.captions ? center.caption : ""
            if !text.isEmpty { Caption(text: text, isHeard: isHeard, scale: studio.preferences.value.captionScale).transition(.opacity) }
            VStack(spacing: 10) {
                // Also while somebody draws, when the bar itself is away: then in its place.
                let showsModes = showsBar || studio.hand.isOn && !studio.hand.isHidden
                ModeBar(studio: studio).offset(y: showsBar ? 0 : showsModes ? 50 : 90).opacity(showsModes ? 1 : 0)
                CommandBar(studio: studio, isTyping: $isTyping)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { studio.hand.bar = $0 }
                    .onChange(of: showsBar, initial: true) { studio.hand.showsBar = showsBar }
                    .offset(y: showsBar ? 0 : 90).opacity(showsBar ? 1 : 0)
            }.onHover { isAtBar = $0 }
        }
        .padding(.bottom, 16)
        .animation(.spring(duration: 0.32), value: showsBar).animation(.spring(duration: 0.32), value: studio.hand.isOn)
    }
    private var showsBar: Bool { !studio.preferences.value.hidesBar || isAtBar || isNear || isTyping || NSWorkspace.shared.isVoiceOverEnabled || !studio.command.isEmpty || center.problem != nil || studio.earProblem != nil || studio.store.problem != nil || center.board.isEmpty || Launch.showsBar }

    @ViewBuilder private var status: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if let t = center.tale { Pill(text: "Page \(t.page) of \(t.of) of the story", symbol: "book.pages", color: .blue) }
            if let m = studio.movie {
                HStack(spacing: 8) { Pill(text: "Making the movie, \(Int(m.done * 100)) %", symbol: "film", color: .blue); Button("Stop") { m.task.cancel() }.buttonStyle(.bordered) }
            }
            switch studio.stage {
            case .off: EmptyView()
            case .opening: Pill(text: "One moment", symbol: "mic.fill", color: .red, pulses: true)
            case .listening:
                if studio.isWriting { Pill(text: "Writing down what you said", symbol: "text.bubble", color: .blue) }
                Pill(text: !studio.isOpen ? "Listening" : studio.preferences.value.talksWithKeys ? "Listening. Tap \(studio.preferences.value.talkKeys.title) to stop" : "Listening. Press Escape to stop", symbol: "mic.fill", color: .red, pulses: true)
            case .finishing: Pill(text: "Writing down what you said", symbol: "text.bubble", color: .blue)
            }
            if center.isLost { Pill(text: "Connection lost, trying again", symbol: "wifi.exclamationmark", color: .orange) }
            else if center.work == .thinking, center.drawing == nil { Pill(text: "Thinking", symbol: "pencil.and.scribble", color: .blue, pulses: true) }
            if !center.jobs.isEmpty { Pill(text: center.jobs.count == 1 ? "Working on what you showed" : "Working on \(center.jobs.count) things at once", symbol: "hand.draw", color: .blue, pulses: true) }
            if center.isReading { Pill(text: "Reading aloud", symbol: "speaker.wave.2.fill", color: .blue) }
            if studio.showsLibrary, let p = studio.store.problem { Pill(text: p, symbol: "exclamationmark.triangle.fill", color: .orange) }
            if let n = center.notice { Pill(text: n, symbol: "info.circle", color: .gray) }
        }.animation(.easeInOut(duration: 0.2), value: center.notice).allowsHitTesting(false)
    }
    private func drop(_ all: [NSItemProvider]) -> Bool {
        guard let one = all.first else { return false }
        if one.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            _ = one.loadObject(ofClass: URL.self) { url, _ in if let url { Task { @MainActor in studio.add(photoFile: url) } } }
        } else {
            _ = one.loadDataRepresentation(for: .image) { data, _ in if let data { Task { @MainActor in if let image = Picture.image(from: data) { studio.add(photo: image) } } } }
        }
        return true
    }
}

/// The photos of a page and what is drawn on it.
private struct PageLayer: View {
    let studio: Studio, page: BoardPage, board: UUID, style: DrawingStyle, width: CGFloat
    var body: some View {
        let isGone = studio.center.board.id != board
        ZStack(alignment: .topLeading) {
            PageView(center: studio.center, page: isGone ? page : studio.center.seen(page), style: style, width: width, isGone: isGone, photo: studio.photo, pictures: studio.thumbs).allowsHitTesting(false)
            LayerHandles(studio: studio, width: width)
            if !isGone { InkLayer(studio: studio, page: page, paper: studio.center.paper, width: width).allowsHitTesting(false) }
        }.frame(width: width, height: width * Pad.height, alignment: .topLeading)
    }
}

struct Pill: View {
    let text: String, symbol: String, color: Color
    var pulses = false
    var body: some View {
        Label { Text(text) } icon: { Image(systemName: symbol).symbolEffect(.pulse, isActive: pulses) }
            .font(.system(size: 13, weight: .medium)).foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 7)
            .background(color == .gray ? Color.black.opacity(0.72) : color.opacity(0.9), in: .capsule).shadow(color: .black.opacity(0.2), radius: 5, y: 2)
    }
}

private struct Caption: View {
    let text: String, isHeard: Bool, scale: Double
    var body: some View {
        Text(text).font(.system(size: 21 * scale, weight: .medium)).multilineTextAlignment(.center).lineLimit(2).truncationMode(.head).foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 9).background(isHeard ? Color(red: 0.45, green: 0.1, blue: 0.1).opacity(0.82) : .black.opacity(0.72), in: .rect(cornerRadius: 14)).frame(maxWidth: 900).allowsHitTesting(false)
    }
}

/// On a board with nothing on it: how to talk to it.
private struct Welcome: View {
    let studio: Studio, room: CGSize
    /// All of the guide is seen in a small window as well.
    private var scale: CGFloat { min(1.25, room.width * 0.95 / Guide.size.width, room.height * (studio.mayListen ? 0.77 : 0.63) / Guide.size.height) }
    var body: some View {
        let ink = studio.center.paper.ink, keys = studio.preferences.value.talkKeys, hand = Handwriting.shared
        VStack(spacing: 14) {
            switch studio.account.readiness {
            case .ready, .connecting:
                Guide(style: studio.center.board.style, paper: studio.center.paper, ink: ink, keys: keys, showsKeys: studio.preferences.value.talksWithKeys).scaleEffect(scale).frame(width: Guide.size.width * scale, height: Guide.size.height * scale)
                if !studio.mayListen { Button("Allow the Microphone") { studio.askForMicrophone() }.controlSize(.large).buttonStyle(.borderedProminent) }
            default:
                hand.text(studio.account.title, 40)
                Text(studio.account.detail).font(.system(size: 15)).frame(maxWidth: 460).multilineTextAlignment(.center)
                SignInButtons(studio: studio)
            }
        }.foregroundStyle(ink).environment(\.colorScheme, .light)
    }
}
struct SignInButtons: View {
    let studio: Studio
    /// The settings are open already.
    var isInSettings = false
    var body: some View {
        HStack {
            if studio.account.usesKey { if studio.account.readiness != .ready { if !isInSettings { Button("Open Settings") { studio.showSettings() } }; Button("Check Again") { studio.account.reconnect() } } }
            else if studio.account.challenge != nil { Text("Finish signing in in your browser."); Button("Cancel") { studio.account.cancelSignIn() } }
            else if studio.account.readiness == .signedOut || studio.account.readiness == .unsupported { Button("Sign In with ChatGPT") { studio.account.signIn { NSWorkspace.shared.open($0) } }.buttonStyle(.borderedProminent) }
            else if studio.account.readiness != .ready { Button("Check Again") { studio.account.reconnect() } }
            if let p = studio.account.signInProblem { Text(p).foregroundStyle(.orange) }
        }.controlSize(.large)
    }
}

extension EnvironmentValues {
    /// The window is just being resized. What moves is a view of AppKit, which is not made larger with the rest: the page itself is seen meanwhile.
    @Entry var isResizing = false
}

import AppKit
import Carbon.HIToolbox
import Observation
import ProviderKit
import SwiftUI
import UniformTypeIdentifiers

/// Everything the app has, tied together: the account, the board, the voice, the ear and the chalk.
@Observable final class Studio {
    @ObservationIgnored let preferences: PreferenceStore
    @ObservationIgnored let account: Account
    @ObservationIgnored let center: BoardCenter
    @ObservationIgnored let store: BoardStore
    @ObservationIgnored let narrator: Narrator
    @ObservationIgnored let memory: SoundMemory
    @ObservationIgnored let hooks = PenHooks()
    @ObservationIgnored let ear = Ear()
    @ObservationIgnored private(set) lazy var talk = Talk(ear: ear)
    @ObservationIgnored let marker = Marker()
    @ObservationIgnored let chalk = Chalk()
    @ObservationIgnored let hand: Hand
    @ObservationIgnored let thumbs = Thumbs()
    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored var showBoard: () -> Void = {}
    @ObservationIgnored var hideBoard: () -> Void = {}
    @ObservationIgnored var showSettings: () -> Void = {}

    var showsLibrary = false { didSet { if showsLibrary != oldValue { applyVisible() } } }
    /// Goes up when the typing field is asked for from the menu.
    var wantsField = 0
    var showsStrip = false
    /// The things on the page, at the right edge.
    var showsLayers = false
    /// The page was clicked: what is typed next is for the page.
    func leaveField() { window?.makeFirstResponder(nil) }
    /// Something was typed, or the pointer is at the bar.
    var command = ""
    private(set) var stage = Talk.Stage.off
    private(set) var isOpen = false
    /// The microphone cannot be used, with the page of System Settings that changes it.
    private(set) var earProblem: (text: String, settings: URL?)?
    private(set) var mayListen = false
    @ObservationIgnored private var escape: SharedKey?
    @ObservationIgnored private(set) var answers: [Answer] = []

    private let provider: any GenerationProvider
    init(preferences: PreferenceStore, provider: any GenerationProvider, voice: any Voice, memory: SoundMemory, vault: (any KeyVault)? = nil) {
        (self.preferences, self.memory) = (preferences, memory)
        account = Account(provider: provider, vault: vault)
        self.provider = provider
        narrator = Narrator(voice: voice)
        store = BoardStore(preferences.value.libraryFolder.map { URL(filePath: $0, directoryHint: .isDirectory) } ?? BoardStore.standard)
        center = BoardCenter(provider: provider, narrator: narrator, store: store)
        hand = Hand(center)
        narrator.rate = { preferences.value.speechRate }
        narrator.isAllowed = { preferences.value.narrate }
        center.speaks = { preferences.value.narrate }
        center.speaksInPauses = { switch preferences.value.speaksInPauses { case .headphones: AudioInput.hasHeadphones; case .always: true; case .never: false } }
        center.eagerness = { preferences.value.eagerness }
        center.choice = { preferences.value.chosen }
        center.mayShare = { preferences.value.sharesPhotos }
        hand.mode = { preferences.value.handMode }
        hand.choose = { preferences.value.handMode = $0 }
        hand.tray.onMoved = { preferences.value.trayMoved = $0 }
        center.marks = { [unowned self] in hand.take($0) }
        center.hasMarks = { [unowned self] in hand.hasMarks }
        center.isSilent = { [unowned self] in hand.isSilent }
        center.isDrawing = { [unowned self] in hand.isDrawing }
        center.closing = { [unowned self] in hand.closings.first?.id }
        center.forget = { [unowned self] in hand.forget($0) }
        hand.onFirst = { [unowned self] in center.markBegins() }
        talk.lastHand = { [unowned self] in hand.lastTouch }
        center.onClosing = { [unowned self] in saveVoice() }
        center.closeMicrophone = { [unowned self] in talk.cancel() }
        center.newPaper = { preferences.value.paper }
        center.animates = { preferences.value.animates }
        center.movesLively = { preferences.value.movesLively }
        center.livesOn = { preferences.value.livesOn }
        center.newStyle = { preferences.value.drawingStyle }
        center.models = { [account] in try await account.currentModels() }
        center.onProblem = { [account] in if [.signedOut, .unsupportedAccount, .notInstalled].contains($0.kind) { account.reconnect() } }
        center.onAnswer = { [unowned self] a in
            answers.append(a)
            Log.line("answer live \(a.isLive) done \(a.isDone) letter \(a.firstLetter ?? -1) stroke \(a.firstStroke ?? -1) total \(a.total ?? -1) sent \(a.sent) received \(a.received) in \(a.usage?.input ?? 0) cached \(a.usage?.cached ?? 0) out \(a.usage?.output ?? 0) reasoning \(a.usage?.reasoning ?? 0) \(a.model) \(a.effort)")
        }
        center.onOpened = { [unowned self] id in
            preferences.lastBoard = id
            applyVisible()
            // Seen until the first page is painted.
            if let first = NSImage(contentsOf: store.pictureFile(id)) { thumbs.keep(first, center.board.pages[0], center.board.style) }
            // Unpacking a long story takes a moment, which the board does not wait for.
            Task {
                let clips = await store.voice(id)
                guard center.board.id == id else { return }
                for s in clips where !memory.has(s.text) { memory.keep(s.text, s.samples) }
            }
        }
        store.picture = { [thumbs, store] board in thumbs.jpeg(board.pages[0], board, store) }
        listen()
    }

    func start() {
        account.start()
        store.load()
        if let last = preferences.lastBoard, store.has(last), store.card(last)?.trashed == nil { center.open(last) } else { center.setStyleQuietly(preferences.value.drawingStyle) }
        Picture.warmUp()
        // Put somewhere before its display was noted: that was this one.
        if preferences.value.chalkDock != nil, preferences.value.chalkDockScreen == nil { preferences.value.chalkDockScreen = NSScreen.main?.frame }
        applyTalking()
        mayListen = !Ear.isUndecided
    }
    func stop() async {
        talk.cancel()
        center.shutDown()
        narrator.close()
        await store.finishWriting()
        await account.stop()
    }
    /// The sentences of the board as they were heard.
    func saveVoice() {
        let said = center.board.pages.flatMap(\.steps).map(\.say).filter { !$0.isEmpty }
        let texts = said.map { Narrator.Line($0).text }.filter(memory.has)
        guard store.lacksVoice(center.board.id, texts) else { return }
        store.saveVoice(center.board.id, texts.compactMap { t in memory.clip(t).map { (t, $0) } })
    }
    var isReady: Bool { account.readiness == .ready || account.readiness == .connecting }

    // MARK: Talking

    private func listen() {
        ear.device = { [unowned self] in preferences.value.microphone }
        ear.language = preferences.value.spoken
        ear.onLanguage = { [unowned self] in preferences.value.spoken = $0 }
        ear.onOlder = { [unowned self] in center.tell("This Mac has no speech model for this language. Add it in System Settings, Keyboard, Dictation, for longer stories.") }
        ear.onWords = { [unowned self] settled, tail in
            Log.line("words settled \(LiveFeed.words(settled).count) tail \(LiveFeed.words(tail).count) | \(tail.suffix(60))")
            center.hear(settled: settled, tail: tail)
        }
        center.lastSound = { [unowned self] in ear.lastSound }
        ear.writer = { [unowned self] in
            guard preferences.value.writer == .chatGPT, account.readiness == .ready else { return nil }
            return { [unowned self] sound, hints, before in try await write(sound, hints, before) }
        }
        ear.onWriting = { [unowned self] in isWriting = $0 }
        // Who and what is on the board: "Pip" is no "pip".
        ear.hints = { [unowned self] in center.board.pages.flatMap(\.steps).map(\.name).filter { !$0.isEmpty } + [center.board.title].filter { !$0.isEmpty } }
        center.onDeaf = { [unowned self] in ear.isDeaf = $0 && !AudioInput.hasHeadphones }
        talk.takesMouse = { [unowned self] in hand.isOn || window?.isKeyWindow == true }
        talk.limit = { [unowned self] in preferences.value.silenceLimit }
        // From any app: the board comes to the front.
        // Held for a moment only, the keys may still be part of another app's shortcut: the board comes once it is clear that they are not.
        talk.onBegin = { [unowned self] in earProblem = nil; center.listen(.held); if window?.isKeyWindow == true, !showsLibrary { handOut() } }
        talk.onMeant = { [unowned self] in showsLibrary = false; showBoard(); handOut() }
        talk.onHeld = { [unowned self] in if $0 { handOut() } else if stage != .opening { hand.lift(); applyVisible() } }
        talk.onStage = { [unowned self] new in
            stage = new
            // What there is on the page when the keys are let go belongs to what was said till then.
            if case .finishing = new { hand.lift(); applyVisible() }
            if new == .off, center.hearing != .none { center.stopListening("", isDropped: true) }
            if new == .off {
                // Drawn while the words before were written down: the same hand goes on, or that is a drawing without words.
                if !talk.isWaiting { hand.end() }
                applyVisible()
                while !hand.isOn, !hand.closings.isEmpty { center.drawnInSilence() }
            }
            showMood()
        }
        talk.onFree = { [unowned self] free in
            isOpen = free
            hand.isFree = free
            if free { center.listen(.open) }
            // Escape closes the microphone, and what was drawn stays.
            escape = free ? SharedKey(HotKeyCombo(keyCode: UInt32(kVK_Escape), modifiers: 0)) { [unowned self] in talk.finish() } : nil
        }
        talk.onEnd = { [unowned self] text in center.stopListening(text) }
        talk.onReady = { [unowned self] in mayListen = true; center.tell("Ready. \(preferences.value.talksWithKeys ? "Hold \(preferences.value.talkKeys.spoken)" : "Click the microphone") and say what to draw.") }
        talk.onProblem = { [unowned self] error in
            showsLibrary = false
            showBoard()
            earProblem = (error.localizedDescription + ((error as? Ear.Problem)?.settings == nil ? "" : " Switch it on in System Settings, Privacy & Security."), (error as? Ear.Problem)?.settings)
        }
    }
    /// What was said is on its way to ChatGPT to be written down.
    private(set) var isWriting = false
    /// By the model that draws when it can listen, else by one that can.
    private func write(_ sound: Data, _ hints: [String], _ before: String) async throws -> String {
        let all = try await account.currentModels(), own = preferences.value.chosen.resolved(in: all).model
        guard let model = all.first(where: { $0.id == own && $0.hears }) ?? all.first(where: \.hears) else { throw ProviderError(.modelUnavailable) }
        let request = GenerationRequest(baseInstructions: Dictation.rules, input: Dictation.input(hints: hints, before: before), model: model.id, effort: model.efforts.first?.id ?? model.defaultEffort, tier: model.tiers.first?.id, sounds: [sound])
        var text = ""
        for try await e in provider.generate(request) {
            switch e { case .delta(let d): text += d; case .textReset: text = ""; case .finished(let r): let id = r.threadID, provider = provider; Task { await provider.release(threadID: id) }; default: break }
        }
        return Dictation.said(text)
    }
    /// The microphone button: as a tap of the keys.
    func toggleMicrophone() { talk.tap() }
    func askForMicrophone() { Task { do { try await ear.askPermission(); mayListen = true } catch { talk.onProblem(error) } } }

    func applyTalking() {
        let p = preferences.value
        if Grain.strength.chalk != p.chalkSpecks { Grain.strength.chalk = p.chalkSpecks }
        if Grain.strength.wobble != p.wobble { Grain.strength.wobble = p.wobble }
        talk.keys = p.talkKeys.keys
        talk.stays = p.talkStays
        talk.isOn = p.talkKey && !p.talkKeys.isOff && (!Launch.isTest || Launch.hasKeys)
        // Single: the marker or one stick of chalk, which takes the colour it draws with.
        let mode: Chalk.Mode? = p.cursorLook == .single ? (p.singleTool == .chalk ? .single : nil) : p.cursorLook.chalk
        marker.color = p.markerColor
        marker.distance = p.markerDistance
        (marker.flyBack, chalk.flyBack) = (max(0.25, p.flyBackSpeed), max(0.25, p.flyBackSpeed))
        marker.showsPen = mode == nil
        marker.recolors = p.cursorLook == .single && mode == nil
        (chalk.mode, chalk.distance, chalk.dockScreen, chalk.dock) = (mode ?? .trail, p.markerDistance, p.chalkDockScreen, p.chalkDock)
        chalk.look = Chalk.Look(style: p.chalkStyle, size: p.chalkSize, speed: p.trailSpeed, length: p.trailLength, spacing: p.dockSpacing, fanDegrees: p.fanDegrees, fanReach: p.fanReach,
                                weight: p.chalkWeight, heaviness: p.chalkHeaviness, floatRange: p.chalkFloatRange, floatSpeed: p.chalkFloatSpeed, swing: p.chalkSwing)
        chalk.front = LessonColor(rawValue: p.markerColor.rawValue) ?? .blue
        if hand.isOn { hand.tray.show(trayLook) }
        applyVisible()
    }
    private var trayLook: Tray.Look { let p = preferences.value; return Tray.Look(place: p.tray, moved: p.trayMoved, isUpright: p.trayUpright, fan: p.trayFan, style: p.chalkStyle, size: p.chalkSize * Tray.larger, spacing: p.dockSpacing, lightning: p.trayLightning, glow: p.trayGlow) }
    /// The keys are held, or the microphone is open: the chalk, the eraser and the rainbow fly to the edge of the screen.
    private func handOut() {
        guard !hand.isOn, window?.isVisible == true, !showsLibrary, let screen = window?.screen ?? NSScreen.main else { return }
        let from = chalk.whereabouts
        hand.isFree = isOpen
        hand.begin()
        // The usual chalk makes room: there is only one of each. Asked for from another app, the board is in front in a moment.
        hand.tray.open(trayLook, on: screen, from: from)
        hand.pickUp()
        if NSApp.isActive || Launch.isTest { applyVisible() } else { chalk.isOn = false }
    }
    #if DEBUG
    func testHand(_ on: Bool) { if on { handOut() } else { hand.end(); applyVisible() } }
    #endif
    /// The chalk belongs to the board: over other apps it would only be in the way.
    func applyVisible() {
        // Nor does it lie over the library, or wait for nothing while the Mac reduces motion.
        let p = preferences.value, isSeen = window?.isVisible == true && (NSApp.isActive || Launch.isTest) && !showsLibrary && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, mode: Chalk.Mode? = p.cursorLook == .single ? (p.singleTool == .chalk ? .single : nil) : p.cursorLook.chalk
        // The chalk that somebody draws with is away as well while there is nothing to draw on, and comes back.
        if hand.isOn {
            let mayDraw = window?.isVisible == true && window?.isMiniaturized == false && (NSApp.isActive || Launch.isTest) && !showsLibrary
            if !mayDraw { hand.isHidden = true } else if hand.isHidden || !hand.tray.isOut, let screen = window?.screen { hand.isHidden = false; hand.tray.open(trayLook, on: screen, from: chalk.whereabouts); hand.pickUp() } else if let screen = window?.screen { hand.tray.move(to: screen); hand.tray.show(trayLook) }
        }
        if !hand.isOn || hand.isHidden, hand.tray.isOut { hand.tray.close { [weak self] in self?.applyVisible() } }
        let isAway = hand.isOn && !hand.isHidden || hand.tray.isFlying
        let chalky = p.marker && isSeen && mode != nil && !isAway, marked = p.marker && isSeen && mode == nil && !isAway
        if chalky, !chalk.isOn { marker.write(at: nil) }
        if !chalky, chalk.isOn { chalk.write(at: nil, ink: nil) }
        chalk.home = { [weak self] in self?.window?.screen }
        chalk.isOn = chalky
        marker.isOn = marked
        if hooks.drawsTogether() == false { chalk.together = [] }
    }
    private func showMood() {
        marker.mood = switch stage { case .opening, .listening: .listening; case .finishing: .thinking; case .off: .idle }
    }
    func connectPens() {
        hooks.isOn = { [unowned self] in chalk.isOn || marker.isOn }
        hooks.onPen = { [unowned self] p, ink in chalk.isOn ? chalk.write(at: p, ink: ink) : marker.write(at: p, ink: ink) }
        hooks.onPenAlong = { [unowned self] p, ink in if chalk.isOn { chalk.along(at: p, ink: ink) } }
        hooks.onPenTone = { [unowned self] in chalk.tone = $0 }
        hooks.onTogether = { [unowned self] in chalk.together = $0 }
        hooks.drawsTogether = { [unowned self] in chalk.isOn && chalk.mode != .single }
        chalk.onDocked = { [unowned self] in (preferences.value.chalkDock, preferences.value.chalkDockScreen) = ($0, window?.screen?.frame) }
    }

    // MARK: What is typed

    func submit() {
        let text = command
        command = ""
        center.ask(text)
    }

    // MARK: Photos

    /// A photo goes to ChatGPT with the next request, which is said once.
    var asksToShare: CGImage?
    func add(photo image: CGImage) {
        guard preferences.value.sharesPhotos else { asksToShare = image; return }
        Task {
            guard let jpeg = await Picture.jpeg(image), let small = Picture.image(from: jpeg), let id = center.addPhoto(small, jpeg) else { return }
            let words = await Picture.words(in: image)
            if !words.isEmpty { center.read(words, on: id) }
        }
    }
    func share(_ yes: Bool) {
        let image = asksToShare
        asksToShare = nil
        guard yes, let image else { return }
        preferences.value.sharesPhotos = true
        add(photo: image)
    }
    func add(photoFile url: URL) {
        let isOpen = url.startAccessingSecurityScopedResource()
        defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
        if let data = try? Data(contentsOf: url), let image = Picture.image(from: data) { add(photo: image) } else { center.tell("This file is not a picture.") }
    }
    func choosePhoto() {
        let panel = NSOpenPanel()
        (panel.allowedContentTypes, panel.allowsMultipleSelection, panel.message) = (Picture.kinds, false, "Choose a photo to put on the page.")
        run(panel) { [unowned self] in if let url = panel.url { add(photoFile: url) } }
    }
    @discardableResult func pastePhoto() -> Bool {
        let board = NSPasteboard.general
        if let url = (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingContentsConformToTypes: [UTType.image.identifier]]) as? [URL])?.first { add(photoFile: url); return true }
        guard let data = board.data(forType: .png) ?? board.data(forType: .tiff), let image = Picture.image(from: data) else { return false }
        add(photo: image)
        return true
    }
    func photo(_ id: UUID) -> NSImage? { thumbs.photo(id) { [store, center] in store.photo(id, of: center.board.id) } }

    // MARK: Taking pages out

    func exportPDF() {
        guard !center.board.isEmpty else { return center.tell("There is nothing on this board yet.") }
        let panel = NSSavePanel()
        (panel.allowedContentTypes, panel.nameFieldStringValue) = ([.pdf], Export.name(center.board.title) + ".pdf")
        run(panel) { [unowned self] in
            guard let url = panel.url, let data = Export.pdf(center.board, photo: photo) else { return }
            do { try data.write(to: url, options: .atomic); center.tell("Saved as \(url.lastPathComponent).") } catch { center.tell(error.localizedDescription) }
        }
    }
    /// A movie, a small moving picture or a living page of what is on the board.
    private(set) var movie: (done: Double, task: Task<Void, Never>)?
    @ObservationIgnored private var order = MovieOrder()
    func exportMovie() {
        guard !center.board.isEmpty else { return center.tell("There is nothing on this board yet.") }
        guard movie == nil else { return center.tell("A movie is being made already.") }
        let panel = NSSavePanel(), name = Export.name(center.board.title)
        order.isWhole = center.board.pages.filter(\.isSeen).count > 1
        let form = NSHostingView(rootView: MovieForm(order: order, hasPages: center.board.pages.filter(\.isSeen).count > 1) { [unowned self, unowned panel] new in order = new; panel.allowedContentTypes = [new.kind.type] })
        form.frame.size = form.fittingSize
        (panel.allowedContentTypes, panel.nameFieldStringValue, panel.accessoryView) = ([order.kind.type], name, form)
        run(panel) { [unowned self] in if let url = panel.url { make(order, to: url) } }
    }
    func make(_ order: MovieOrder, to url: URL) {
        let board = center.board, pages = order.isWhole && order.kind != .gif ? board.pages : [center.page], clips = memory
        let task = Task {
            do {
                try await Movie.make(board, pages, order, to: url, isLive: preferences.value.livesOn, clip: { clips.clip($0) }, photo: photo) { [weak self] d in self?.movie?.done = d }
                center.tell("Saved as \(url.lastPathComponent).")
            } catch { if !(error is CancellationError) { center.tell(error.localizedDescription) } }
            movie = nil
        }
        movie = (0, task)
    }
    func exportPicture() {
        let panel = NSSavePanel(), page = center.page
        (panel.allowedContentTypes, panel.nameFieldStringValue) = ([.png], Export.name(page.title.isEmpty ? center.board.title : page.title) + ".png")
        run(panel) { [unowned self] in
            guard let url = panel.url, let data = Export.png(page, center.board, photo: photo) else { return }
            do { try data.write(to: url, options: .atomic) } catch { center.tell(error.localizedDescription) }
        }
    }
    func printBoard() {
        guard let data = Export.pdf(center.board, photo: photo), let window else { return }
        Export.printer(data)?.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }
    private func run(_ panel: NSSavePanel, then: @escaping () -> Void) {
        guard let window else { return }
        panel.beginSheetModal(for: window) { if $0 == .OK { then() } }
    }
    func moveLibrary() {
        let panel = NSOpenPanel()
        (panel.canChooseDirectories, panel.canChooseFiles, panel.canCreateDirectories, panel.prompt, panel.message) = (true, false, true, "Move Library", "All boards with their photos and voice are moved to this folder.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        moveLibrary(to: url)
    }
    func moveLibrary(to url: URL) {
        center.save()
        Task {
            await store.finishWriting()
            do { try await store.move(to: url); preferences.value.libraryFolder = url.standardizedFileURL == BoardStore.standard.standardizedFileURL ? nil : url.path } catch { center.tell("The library could not be moved. \(error.localizedDescription)") }
        }
    }
    func open(_ id: UUID) {
        center.open(id)
        showsLibrary = false
    }
    func newBoard() {
        center.newBoard()
        showsLibrary = false
    }
}

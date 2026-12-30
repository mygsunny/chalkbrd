import AppKit
import ProviderKit
import SwiftUI

/// The pages of the settings, with what is set on each, so that a test can see that none is forgotten.
enum SettingsPage: String, CaseIterable, Identifiable {
    case account, talking, voice, drawing, chalk, library
    var id: String { rawValue }
    var title: String { switch self { case .account: "Account & AI"; case .talking: "Talking"; case .voice: "Voice"; case .drawing: "Drawing"; case .chalk: "Chalk"; case .library: "Library" } }
    var symbol: String { switch self { case .account: "person.crop.circle"; case .talking: "mic"; case .voice: "speaker.wave.2"; case .drawing: "paintpalette"; case .chalk: "pencil.tip"; case .library: "books.vertical" } }
    /// The keys of `Preferences` that are set on this page.
    var keys: [String] {
        switch self {
        case .account: ["artist", "usesKey", "keyArtist"]
        case .talking: ["talkKey", "talkKeys", "talkStays", "microphone", "writer", "silenceLimit", "eagerness", "hotKey"]
        case .voice: ["narrate", "speaker", "speechRate", "speaksInPauses", "captions", "captionScale"]
        case .drawing: ["drawingStyle", "paper", "englishFont", "chineseFont", "englishSize", "chineseSize", "stripOnHover", "hidesBar", "theme", "animates", "movesLively", "livesOn", "chalkSpecks", "wobble", "nameLeast", "nameSize", "handleStrength", "handlesInStyle", "showsTitles"]
        case .chalk: ["handMode", "tray", "trayMoved", "chalkDockScreen", "trayUpright", "trayFan", "trayLightning", "trayGlow", "edgeGlow", "marker", "cursorLook", "singleTool", "markerColor", "markerDistance", "chalkStyle", "chalkSize", "flyBackSpeed", "trailSpeed", "trailLength", "dockSpacing", "fanDegrees", "fanReach", "chalkWeight", "chalkHeaviness", "chalkFloatRange", "chalkFloatSpeed", "chalkSwing", "chalkDock"]
        case .library: ["libraryFolder", "sharesPhotos"]
        }
    }
    /// What can be looked for: what each row is called, and other words for it.
    var words: [String] {
        switch self {
        case .account: ["Sign in, account, ChatGPT plan, usage", "OpenAI API key, billed for each use", "AI model", "How long it thinks, effort", "Speed of the AI, fast"]
        case .talking: ["Talk with keys", "Keys to hold or tap, Control and Shift", "Shortcut that shows and hides the board", "Microphone", "Speech to text: ChatGPT or this Mac", "Close the microphone after silence", "How soon it begins to draw in a story"]
        case .voice: ["Say sentences aloud, sound, mute", "Voice of ChatGPT or the Mac", "Speed of the voice", "Speak in pauses, headphones", "Captions, subtitles", "Size of the captions"]
        case .drawing: ["Art style of new boards, pen style", "Blackboard, dark specks in the chalk", "Wobbly lines, how wobbly", "Paper, cream or dark", "English handwriting, font", "Chinese handwriting, font", "Size of the letters", "Names of things, smallest and largest size", "Title on the pages", "Pages at the left edge", "Hide the bar", "Light and dark appearance, theme", "Movement: animate characters", "Movement, calm or lively", "Live background, wind"]
        case .chalk: ["Draw by hand: as it is, polish or generate", "Where the chalk flies, edge of the screen, left right top bottom", "Vertical or horizontal, how far it is fanned out", "Lightning, flashes", "Glow at the tips of the chalk", "Rainbow light at the edge of the window", "Show the chalk", "Chalk dock or trail, marker, cursor", "First color of the chalk", "Drawn or soft chalk", "Size of the chalk", "Speed back home", "Space between the sticks", "How far the dock opens", "Floating and swing"]
        case .library: ["Folder of the library", "Move the library", "Send photos to ChatGPT, privacy"]
        }
    }
    static func found(_ search: String) -> [(page: SettingsPage, row: String)] {
        let parts = search.split(separator: " ")
        return parts.isEmpty ? [] : allCases.flatMap { p in p.words.filter { w in parts.allSatisfy { (w + " " + p.title).localizedStandardContains($0) } }.map { (p, $0) } }
    }
    /// Kept, but nothing somebody sets.
    static let silent = ["hasSeenWelcome", "spoken", "lastInk", "beginsInChalk"]
}

struct SettingsView: View {
    let studio: Studio
    @State var page = SettingsPage.account
    @State private var search = ""
    private var p: Binding<Preferences> { Binding { studio.preferences.value } set: { studio.preferences.value = $0 } }
    var body: some View {
        VStack(spacing: 0) {
        TextField("Search the settings", text: $search).textFieldStyle(.roundedBorder).padding(.horizontal, 20).padding(.top, 12).accessibilityIdentifier("settings.search")
        if !search.isEmpty {
            let found = SettingsPage.found(search)
            List { ForEach(found.indices, id: \.self) { i in Button { page = found[i].page; search = "" } label: { Label { VStack(alignment: .leading) { Text(found[i].row); Text(found[i].page.title).font(.caption).foregroundStyle(.secondary) } } icon: { Image(systemName: found[i].page.symbol) }.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain) }; if found.isEmpty { Text("Nothing found.").foregroundStyle(.secondary) } }
        } else {
            // Not tabs in the title bar: in a window this wide macOS puts all of them away behind an arrow.
            Picker("Page", selection: $page) { ForEach(SettingsPage.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented).labelsHidden().padding(.horizontal, 20).padding(.top, 12).accessibilityIdentifier("settings.page")
            Form { rows(page) }.formStyle(.grouped).id(page)
        }
        }.frame(width: 620, height: 560)
            .safeAreaInset(edge: .bottom) { Text("chalkbrd \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")").font(.caption).foregroundStyle(.tertiary).padding(.bottom, 6) }
    }
    @ViewBuilder private func rows(_ page: SettingsPage) -> some View {
        switch page {
        case .account: account
        case .talking: talking
        case .voice: voice
        case .drawing: drawing
        case .chalk: chalk
        case .library: library
        }
    }

    @ViewBuilder private var account: some View {
        if studio.account.takesKey { Section("Drawn with") {
            Picker("Drawn with", selection: p.usesKey) { Text("ChatGPT sign-in").tag(false); Text("OpenAI API key").tag(true) }.pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("account.key")
            Text(p.wrappedValue.usesKey ? "Everything drawn and written down is billed by OpenAI to your API account." : "Uses your ChatGPT plan. The API key is never used by itself, also not when the plan is used up.").font(.caption).foregroundStyle(.secondary)
            KeyRow(account: studio.account)
        } }
        Section(p.wrappedValue.usesKey ? "OpenAI API" : "ChatGPT") {
            VStack(alignment: .leading, spacing: 6) { Text(studio.account.title).font(.headline); Text(studio.account.detail).foregroundStyle(.secondary); SignInButtons(studio: studio, isInSettings: true) }
            ForEach(studio.account.limits?.limits ?? []) { l in
                if let w = l.primary { ProgressView(value: min(1, w.usedPercent / 100)) { Text("\(l.name ?? "Usage"): \(Int(w.usedPercent)) % used") } currentValueLabel: { if let d = w.resetsAt { Text("Opens again \(d.formatted(.relative(presentation: .named)))") } } }
            }
        }.onAppear { studio.account.refreshUsage() }
        Section("The AI that draws") {
            let models = studio.account.models, lane = p.wrappedValue.usesKey ? p.keyArtist : p.artist, now = lane.wrappedValue.resolved(in: models), model = models.first { $0.id == now.model }
            Picker("Model", selection: lane.model) { Text(p.wrappedValue.usesKey ? "The best one" : "ChatGPT's choice").tag(String?.none); ForEach(models) { Text($0.name).tag(String?.some($0.id)) } }
            Picker("Thinks", selection: lane.effort) { if model == nil { Text(lane.wrappedValue.effort.capitalized).tag(lane.wrappedValue.effort) }; ForEach(model?.efforts ?? []) { Text($0.name.capitalized).tag($0.id) } }
            Picker("Speed", selection: lane.tier) { Text("Standard").tag(String?.none); ForEach(model?.tiers ?? []) { Text($0.name).tag(String?.some($0.id)) } }
            Text("Less thinking and a faster speed draw the first line sooner. A faster speed \(p.wrappedValue.usesKey ? "costs more" : "may use up your plan sooner").").font(.caption).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private var talking: some View {
        Section("Keys") {
            Toggle("Talk with keys", isOn: p.talkKey)
            Picker("The keys", selection: p.talkStays) { Text("Hold while you talk and draw").tag(false); Text("Hold to start, hold again to stop").tag(true) }.accessibilityIdentifier("talk.stays")
            LabeledContent("Hold to ask, tap to tell a story") { KeyHoldField(hold: p.talkKeys, name: "talking", standard: Preferences.talkDefault) }
            LabeledContent("Show and hide the board") { HotKeyField(combo: p.hotKey) }
        }
        Section("Microphone") {
            Picker("Microphone", selection: p.microphone) { Text("As in System Settings").tag(String?.none); ForEach(AudioInput.all()) { Text($0.name).tag(String?.some($0.id)) } }
            Picker("What you say is written down by", selection: p.writer) { ForEach(Dictation.Writer.allCases, id: \.self) { Text($0.title).tag($0) } }
            if p.wrappedValue.writer == .chatGPT { Text("The sound goes to ChatGPT with your sign-in and counts towards your plan. The words are there about three seconds after you stop. When ChatGPT cannot be reached, this Mac writes them down.").font(.caption).foregroundStyle(.secondary) }
            Picker("An open microphone closes after", selection: p.silenceLimit) { ForEach(Preferences.silenceLimits, id: \.self) { Text($0 < 60 ? "\(Int($0)) seconds of silence" : $0 == 60 ? "a minute of silence" : "\(Int($0 / 60)) minutes of silence").tag($0) } }
        }
        Section("While you tell a story") {
            Picker("Begin to draw", selection: p.eagerness) { ForEach(LiveFeed.Eagerness.allCases, id: \.self) { Text($0.title).tag($0) } }
            Text("Sooner means more requests to ChatGPT, and more that is corrected later.").font(.caption).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private var voice: some View {
        Section {
            Toggle("Say a short sentence with what is drawn", isOn: p.narrate)
            Picker("Voice", selection: p.speaker) { ForEach(Preferences.Speaker.allCases, id: \.self) { Text($0.title).tag($0) } }
            Picker("Speed", selection: p.speechRate) { ForEach(Preferences.speechRates, id: \.self) { Text("\($0.formatted(.number.precision(.fractionLength(0...2))))×").tag($0) } }
            Picker("Speak in your pauses while the microphone is open", selection: p.speaksInPauses) { ForEach(Preferences.PauseSpeech.allCases, id: \.self) { Text($0.title).tag($0) } }
            Text("On loudspeakers the Mac would hear itself, so it does not listen while it speaks, and can miss how your story goes on. Without headphones it stays silent while you talk, and says the last sentences when you are done.").font(.caption).foregroundStyle(.secondary)
        }
        Section("Captions") {
            Toggle("Write what is said below the page", isOn: p.captions)
            LabeledContent("Size") { Slider(value: p.captionScale, in: Preferences.captionScales).frame(width: 220) }
        }
    }
    @ViewBuilder private var drawing: some View {
        Section("Style of new boards") { StyleGrid(chosen: p.wrappedValue.drawingStyle, width: 520) { studio.preferences.value.drawingStyle = $0; studio.center.setStyleQuietly($0) }.frame(maxWidth: .infinity) }
        Section("Pen styles") {
            LabeledContent("Wobbly: how much the lines wobble") { HStack { Text("Not").foregroundStyle(.secondary); Slider(value: p.wobble, in: 0...1, step: 0.05).frame(width: 200).accessibilityIdentifier("pens.wobble"); Text("Much").foregroundStyle(.secondary) } }
            LabeledContent("Blackboard: dark specks in the chalk") { HStack { Text("None").foregroundStyle(.secondary); Slider(value: p.chalkSpecks, in: 0...1, step: 0.05).frame(width: 200).accessibilityIdentifier("board.specks"); Text("Strong").foregroundStyle(.secondary) } }
        }
        Section("Movement (alpha)") {
            Toggle("Animate characters", isOn: p.animates)
            Text("“The fox walks to the bear and gives it a hug”: who is there already acts it out instead of being drawn again.").font(.caption).foregroundStyle(.secondary)
            Picker("Movement", selection: p.movesLively) { Text("Calm").tag(false); Text("Lively (alpha)").tag(true) }.pickerStyle(.segmented).disabled(!p.wrappedValue.animates)
            Text("Calm: everyone glides softly, and nothing is ever out of place. Lively: arms and legs move too, not always rightly.").font(.caption).foregroundStyle(.secondary)
            Toggle("Live background", isOn: p.livesOn)
            Text("Wind blows, trees sway, water flows and snow falls for as long as you look at the page.").font(.caption).foregroundStyle(.secondary)
        }
        Section("Paper") {
            Picker("Paper of new boards", selection: Binding { p.wrappedValue.paper } set: { studio.preferences.value.paper = $0; studio.center.setStyleQuietly(p.wrappedValue.drawingStyle) }) { Text("Cream").tag(PaperTone.light); Text("Dark blue").tag(PaperTone.night) }.pickerStyle(.segmented)
            Text("A scene that needs the other one still gets it: a night is always dark.").font(.caption).foregroundStyle(.secondary)
        }
        Section("Handwriting") {
            FontRow(title: "English", family: p.englishFont, size: p.englishSize, sample: "The quick brown fox")
            FontRow(title: "Chinese", family: p.chineseFont, size: p.chineseSize, sample: "你好，画一只猫")
        }
        Section("Names of things") {
            // One never passes the other.
            nameSize("Smallest size", Binding { p.wrappedValue.nameLeast } set: { p.wrappedValue.nameLeast = $0; p.wrappedValue.nameSize = max($0, p.wrappedValue.nameSize) }, "things.name.least")
            nameSize("Largest size", Binding { p.wrappedValue.nameSize } set: { p.wrappedValue.nameSize = $0; p.wrappedValue.nameLeast = min($0, p.wrappedValue.nameLeast) }, "things.name.most")
            Text("The name above a picked thing grows with it, between these two.").font(.caption).foregroundStyle(.secondary)
        }
        Section("Frame around a picked thing") {
            LabeledContent("Opacity") { HStack { Slider(value: Binding { p.wrappedValue.handleStrength } set: { p.wrappedValue.handleStrength = ($0 * 20).rounded() / 20 }, in: Preferences.handleStrengths).frame(width: 220).accessibilityIdentifier("things.handles"); Text("\(Int((p.wrappedValue.handleStrength * 100).rounded())) %").monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing) } }
            Text("How strongly the frame, its round handles and the dots for arms and legs are seen.").font(.caption).foregroundStyle(.secondary)
            Toggle("Draw them in the style of the board", isOn: p.handlesInStyle).accessibilityIdentifier("things.handles.style")
        }
        Section("The board") {
            Toggle("Title on the pages", isOn: p.showsTitles)
            Toggle("Pages slide in at the left edge", isOn: p.stripOnHover)
            Toggle("Hide the bar when it is not used", isOn: p.hidesBar)
            Picker("Library and settings", selection: p.theme) { ForEach(Preferences.Theme.allCases, id: \.self) { Text($0.title).tag($0) } }
        }
    }
    @ViewBuilder private var chalk: some View {
        Section("Drawing by hand, while the talk keys are held") {
            Picker("What you draw is", selection: p.handMode) { ForEach(HandMode.allCases, id: \.self) { Text($0.title).tag($0) } }.pickerStyle(.segmented).accessibilityIdentifier("hand.mode")
            Text(p.wrappedValue.handMode.detail + " The rainbow chalk always generates.").font(.caption).foregroundStyle(.secondary)
            Picker("The chalk flies to this edge of the screen", selection: Binding { p.wrappedValue.tray } set: { p.wrappedValue.tray = $0; p.wrappedValue.trayMoved = .zero }) { ForEach(TrayPlace.allCases, id: \.self) { Text($0.title).tag($0) } }
            Picker("It lies there", selection: p.trayUpright) { Text("Vertically").tag(true); Text("Horizontally").tag(false) }.pickerStyle(.segmented)
            LabeledContent("Fanned out") { HStack { Text("Straight").foregroundStyle(.secondary); Slider(value: p.trayFan, in: 0...180, step: 5).frame(width: 200).accessibilityIdentifier("tray.fan"); Text("Half circle").foregroundStyle(.secondary) } }
            HStack { Text("Drag it with the mouse to put it anywhere else.").font(.caption).foregroundStyle(.secondary); Spacer(); Button("Back to the Edge") { studio.preferences.value.trayMoved = .zero }.disabled(p.wrappedValue.trayMoved == .zero) }
            LabeledContent("Lightning when it arrives") { HStack { Text("None").foregroundStyle(.secondary); Slider(value: p.trayLightning, in: 0...2, step: 0.1).frame(width: 200).accessibilityIdentifier("tray.lightning"); Text("Strong").foregroundStyle(.secondary) } }
            LabeledContent("Glow at the tips") { HStack { Text("None").foregroundStyle(.secondary); Slider(value: p.trayGlow, in: 0...2, step: 0.1).frame(width: 200).accessibilityIdentifier("tray.glow"); Text("Large").foregroundStyle(.secondary) } }
            LabeledContent("Rainbow light at the edge of an empty page") { HStack { Text("None").foregroundStyle(.secondary); Slider(value: p.edgeGlow, in: 0...2, step: 0.1).frame(width: 200).accessibilityIdentifier("edge.glow"); Text("Wide").foregroundStyle(.secondary) } }
        }
        Section {
            Toggle("Show the chalk that draws", isOn: p.marker)
            Picker("Look", selection: p.cursorLook) { ForEach(CursorLook.allCases, id: \.self) { Text($0.title).tag($0) } }
            if p.wrappedValue.cursorLook == .single { Picker("Tool", selection: p.singleTool) { ForEach(SingleTool.allCases, id: \.self) { Text($0.title).tag($0) } } }
            let chalky = p.wrappedValue.cursorLook.chalk != nil || p.wrappedValue.cursorLook == .single && p.wrappedValue.singleTool == .chalk
            Picker("First color", selection: p.markerColor) { ForEach(MarkerColor.allCases, id: \.self) { Text($0.title).tag($0) } }
            if chalky { Picker("Chalk", selection: p.chalkStyle) { ForEach(ChalkStyle.allCases, id: \.self) { Text($0.title).tag($0) } }; slider("Size", p.chalkSize, 0.5...2.5) }
            slider("Speed back home", p.flyBackSpeed, 0.5...4)
        }.disabled(false)
        Section(p.wrappedValue.cursorLook.isDock ? "Dock" : "Trail") {
            if p.wrappedValue.cursorLook.isDock {
                if [.chalkRow, .chalkColumn].contains(p.wrappedValue.cursorLook) { slider("Space between the sticks", p.dockSpacing, 0...30) }
                if p.wrappedValue.cursorLook == .chalkFan { slider("How far it opens", p.fanDegrees, 30...360); slider("Reach", p.fanReach, 0.5...2.5) }
                Button("Put the Dock Back in Its Place") { studio.preferences.value.chalkDock = nil; studio.preferences.value.chalkDockScreen = nil }.disabled(p.wrappedValue.chalkDock == nil)
            } else { slider("Distance from the pointer", p.markerDistance, 0...80); if p.wrappedValue.cursorLook == .chalkTrail { slider("Speed", p.trailSpeed, 0...1); slider("Length", p.trailLength, 0...1) } }
        }
        if p.wrappedValue.cursorLook.chalk != nil || p.wrappedValue.singleTool == .chalk && p.wrappedValue.cursorLook == .single { Section("Floating") {
            Picker("Heavy end", selection: p.chalkWeight) { ForEach(FloatWeight.allCases, id: \.self) { Text($0.title).tag($0) } }
            slider("How heavy", p.chalkHeaviness, 0...1); slider("How far", p.chalkFloatRange, 0...3); slider("How fast", p.chalkFloatSpeed, 0.2...3); slider("Swing", p.chalkSwing, 0...3)
        } }
    }
    @ViewBuilder private var library: some View {
        Section("Where the boards are") {
            LabeledContent("Folder") { Text(studio.store.folder.deletingLastPathComponent().path(percentEncoded: false)).textSelection(.enabled).lineLimit(2).truncationMode(.middle) }
            HStack { Button("Move the Library…") { studio.moveLibrary() }; Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([studio.store.folder]) }; if p.wrappedValue.libraryFolder != nil { Button("Back to the Usual Place") { studio.moveLibrary(to: BoardStore.standard); } } }
        }
        Section("Photos") {
            Toggle("Photos may be sent to ChatGPT", isOn: p.sharesPhotos)
            Text("A photo goes along with what you ask about its page, and when you speak of the photo later on the same board. Off: no photo is sent, also none that is on a page already.").font(.caption).foregroundStyle(.secondary)
        }
    }
    private func nameSize(_ title: String, _ value: Binding<Double>, _ id: String) -> some View {
        LabeledContent(title) { HStack { Slider(value: Binding { value.wrappedValue } set: { value.wrappedValue = $0.rounded() }, in: 12...120).frame(width: 220).accessibilityIdentifier(id); Text("\(Int(value.wrappedValue))").monospacedDigit().foregroundStyle(.secondary).frame(width: 30, alignment: .trailing) } }
    }
    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View { LabeledContent(title) { Slider(value: value, in: range).frame(width: 220) } }
}

private struct FontRow: View {
    let title: String
    @Binding var family: String
    @Binding var size: Double
    let sample: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker(title, selection: $family) { ForEach(Self.families, id: \.self) { Text($0).tag($0) }; if !Self.families.contains(family) { Text("\(family) (not on this Mac)").tag(family) } }
            HStack { Text(sample).font(.custom(family, size: 20 * size)).lineLimit(1); Spacer(); Slider(value: $size, in: Handwriting.sizes).frame(width: 140).accessibilityLabel("\(title) size") }
        }
    }
    private static let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }
}

/// A shortcut with an ordinary key: press the new one.
private struct HotKeyField: View {
    @Binding var combo: HotKeyCombo?
    @State private var monitor: Any?
    @State private var token = 0
    @State private var warning: String?
    var body: some View {
        VStack(alignment: .trailing) {
            HStack {
                Text(monitor != nil ? "Press the keys…" : combo?.title ?? "Off").foregroundStyle(monitor != nil ? .secondary : .primary)
                Button(monitor != nil ? "Cancel" : "Change") { monitor != nil ? stop() : record() }
                Button("Off") { stop(); combo = nil }.disabled(combo == nil)
            }
            if let warning { Text(warning).font(.caption).foregroundStyle(.orange) }
        }.onDisappear { stop() }
    }
    private func record() {
        warning = nil
        token = KeyRecorder.begin(stop: stop)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 { stop(); return nil }
            guard let new = HotKeyCombo(event: e) else { warning = "Use Command or Control with another key."; return nil }
            if HotKey.isSystemShortcut(new) { warning = "macOS uses \(new.title) itself."; return nil }
            combo = new
            stop()
            return nil
        }
    }
    private func stop() { if let m = monitor { NSEvent.removeMonitor(m); KeyRecorder.end(token) }; monitor = nil }
}

/// The API key: typed in once, kept in the Keychain, and never shown again.
private struct KeyRow: View {
    let account: Account
    @State private var typed = ""
    @State private var asksToRemove = false
    var body: some View {
        HStack {
            SecureField(account.hasKey ? "A key is kept in the Keychain" : "sk-…", text: $typed).textFieldStyle(.roundedBorder).onSubmit(keep).accessibilityIdentifier("account.key.field").accessibilityLabel("OpenAI API key")
            Button(account.hasKey ? "Replace" : "Keep", action: keep).disabled(typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if account.hasKey { Button("Remove", role: .destructive) { asksToRemove = true } }
        }.confirmationDialog("Remove the API key from this Mac?", isPresented: $asksToRemove) { Button("Remove", role: .destructive) { account.keep(key: nil) } } message: { Text("The key itself stays valid. To end it, delete it on OpenAI's page.") }
        if let p = account.keyProblem { Text(p).font(.caption).foregroundStyle(.orange) }
        HStack {
            Text("It stays in the Keychain of this Mac and is sent to OpenAI alone.").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Link("Get a key", destination: URL(string: "https://platform.openai.com/api-keys")!).font(.caption)
        }
    }
    private func keep() { let key = typed; typed = ""; account.keep(key: key) }
}

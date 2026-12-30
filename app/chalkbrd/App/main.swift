import AppKit
import ProviderKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var studio: Studio!
    private var board: BoardWindowController!
    private var hotKey: HotKey?
    private var natural: NaturalVoice?
    private var stopped = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        let preferences = PreferenceStore(defaults: Launch.defaults)
        let vault = Launch.vault, provider = SwitchingProvider(plan: Launch.provider, key: OpenAIProvider(vault: vault), usesKey: preferences.value.usesKey)
        natural = Launch.naturalVoice(provider, preferences)
        let memory = SoundMemory(), hasNatural = natural != nil
        natural?.onVoiceChanged = { memory.clear() }
        memory.voice = { preferences.value.speaker == .chatGPT && hasNatural ? "ChatGPT" : "Mac \(SystemVoice.id(chinese: false) ?? "") \(SystemVoice.id(chinese: true) ?? "")" }
        let voice = RememberingVoice(natural ?? Launch.plainVoice(preferences), memory: memory) { StretchPlayer(volume: Launch.isMuted ? 0 : 1) }
        studio = Studio(preferences: preferences, provider: provider, voice: voice, memory: memory, vault: vault)
        studio.center.painter = Painter(Launch.painter)
        board = BoardWindowController(studio)
        preferences.onChange = { [unowned self] old in changed(from: old) }
        NSApp.mainMenu = MainMenu.make(studio)
        applyTheme()
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        // The Dock keeps an icon of its own for each app, also when a new version brings another one: it is told.
        if let icon = Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap(NSImage.init(contentsOf:)) { NSApp.applicationIconImage = icon }
        studio.start()
        registerHotKey()
        board.show()
        #if DEBUG
        DebugHook.start(studio)
        #endif
    }
    private func changed(from old: Preferences) {
        let new = studio.preferences.value
        if old.speaker != new.speaker { natural?.settingChanged() }
        if old.speechRate != new.speechRate { natural?.speedChanged() }
        if old.narrate, !new.narrate { studio.center.silence(); studio.narrator.standDown() }
        if old.hotKey != new.hotKey { registerHotKey() }
        if old.theme != new.theme { applyTheme() }
        if old.usesKey != new.usesKey { studio.account.use(key: new.usesKey) }
        studio.applyTalking()
    }
    private func applyTheme() { NSApp.appearance = switch studio.preferences.value.theme { case .system: nil; case .light: NSAppearance(named: .aqua); case .dark: NSAppearance(named: .darkAqua) } }
    private func registerHotKey() {
        hotKey = nil
        guard !Launch.isTest, let combo = studio.preferences.value.hotKey else { return }
        do { hotKey = try HotKey(combo) { [unowned self] in board.toggle() } } catch { studio.center.tell("The shortcut \(combo.title) could not be used. Choose another one in Settings.") }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { board.show(); return false }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
    /// Saves first, but never holds up quitting for more than a few seconds.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        func finish() {
            guard !stopped else { return }
            stopped = true
            sender.reply(toApplicationShouldTerminate: true)
        }
        Task { await studio.stop(); finish() }
        Task { try? await Task.sleep(for: .seconds(6)); finish() }
        return .terminateLater
    }
}

extension Launch {
    static let defaults: UserDefaults = {
        #if DEBUG
        if let folder = ProcessInfo.processInfo.environment["CHALK_DEBUG"], let own = UserDefaults(suiteName: "com.chalkbrd.debug." + URL(filePath: folder).lastPathComponent) {
            // As the installed app is set, read only, so that a test behaves like it.
            let installed = UserDefaults.standard.data(forKey: "preferences")
            var p = Preferences(saved: installed)
            if installed == nil { p = Preferences() }
            (p.libraryFolder, p.hotKey, p.sharesPhotos, p.drawingStyle) = (folder + "/library", nil, true, DrawingStyle(rawValue: ProcessInfo.processInfo.environment["CHALK_STYLE"] ?? "") ?? .finePen)
            own.removeObject(forKey: "lastBoard")
            own.set(try? JSONEncoder().encode(p), forKey: "preferences")
            return own
        }
        #endif
        return .standard
    }()
    static var isMuted: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["CHALK_MUTED"] != nil
        #else
        false
        #endif
    }
    static var provider: any GenerationProvider {
        #if DEBUG
        if let replay = ReplayProvider.fromEnvironment { return replay }
        #endif
        return CodexProvider()
    }
    /// The Beta and the usual app each keep a key of their own; a test copy never sees either.
    static var vault: any KeyVault { isTest ? MemoryVault() : KeychainVault(service: Bundle.main.bundleIdentifier ?? "com.chalkbrd.app") }
    /// A process of its own, in which the image tool may run.
    static var painter: any GenerationProvider {
        var configuration = CodexConfiguration()
        configuration.paints = true
        return CodexProvider(configuration)
    }
    static func plainVoice(_ preferences: PreferenceStore) -> any Voice {
        #if DEBUG
        if ProcessInfo.processInfo.environment["CHALK_SILENT"] != nil { return SilentVoice() }
        #endif
        return SystemVoice(volume: isMuted ? 0 : 1) { preferences.value.speechRate }
    }
    /// Nil when the AI connection has no voice, or nothing may be heard.
    static func naturalVoice(_ provider: any GenerationProvider, _ preferences: PreferenceStore) -> NaturalVoice? {
        let plain = plainVoice(preferences)
        guard plain is SystemVoice, let provider = provider as? any SpeechProvider else { return nil }
        return NaturalVoice(live: liveVoice(provider, preferences, volume: isMuted ? 0 : 1), mac: plain) { preferences.value.speaker == .chatGPT }
    }
    private static func liveVoice(_ provider: any SpeechProvider, _ preferences: PreferenceStore, volume: Double) -> PacedVoice {
        let rate = { preferences.value.speechRate }
        // Another call can take over, so there is no reason to wait long for a silent one.
        var times = LiveVoice.Times()
        times.silence = 2.5
        let fast = FastVoice(rate: rate, player: StretchPlayer(volume: Float(volume))) { [times] take in LiveVoice(provider: provider, times: times, isHeard: false) { VoicePage(recorder: take) } }
        let tape = SentenceTape()
        return PacedVoice(normal: LiveVoice(provider: provider, tape: tape) { VoicePage(volume: volume, keeper: { tape.add($0) }) }, fast: fast, rate: rate)
    }
}

let delegate = AppDelegate()        // NSApplication does not keep its delegate alive.
NSApplication.shared.delegate = delegate
#if DEBUG
TestWindows.start()
NSApplication.shared.setActivationPolicy(Launch.isTest && !TestWindows.isOn ? .accessory : .regular)
#else
NSApplication.shared.setActivationPolicy(.regular)
#endif
NSApplication.shared.run()

import Carbon.HIToolbox
import Foundation
import Observation

struct HotKeyCombo: Codable, Equatable {
    var keyCode = UInt32(kVK_ANSI_B)
    var modifiers = UInt32(cmdKey | optionKey | controlKey)
}

/// What draws: a marker beside the pointer, or sticks of chalk that trail behind it or wait in a dock of their own.
enum CursorLook: String, Codable, CaseIterable {
    case marker, single, chalkTrail, chalkStack, chalkFan, chalkRow, chalkColumn
    var title: String {
        switch self {
        case .marker: "Marker"; case .single: "One tool"; case .chalkTrail: "Chalk trail"; case .chalkStack: "Chalk dock, stacked"; case .chalkFan: "Chalk dock, fanned out"
        case .chalkRow: "Chalk dock, in a row"; case .chalkColumn: "Chalk dock, in a column"
        }
    }
    var chalk: Chalk.Mode? {
        switch self { case .marker, .single: nil; case .chalkTrail: .trail; case .chalkStack: .stack; case .chalkFan: .fan; case .chalkRow: .row; case .chalkColumn: .column }
    }
    var isDock: Bool { switch self { case .chalkStack, .chalkFan, .chalkRow, .chalkColumn: true; default: false } }
}
enum SingleTool: String, Codable, CaseIterable { case marker, chalk; var title: String { rawValue.capitalized } }
enum MarkerColor: String, Codable, CaseIterable { case blue, red, yellow, green, purple; var title: String { rawValue.capitalized } }

struct Preferences: Codable, Equatable {
    enum Theme: String, Codable, CaseIterable { case system, light, dark; var title: String { self == .system ? "As the Mac" : rawValue.capitalized } }
    /// The AI that draws.
    var artist = LaneChoice()
    /// Reached with an API key of the person's own, which costs money for each use, instead of the sign-in with ChatGPT. Only ever changed by hand.
    var usesKey = false
    /// The AI that draws with the key: never faster, and so dearer, than asked for here.
    var keyArtist = LaneChoice()
    var chosen: LaneChoice { usesKey ? keyArtist : artist }
    var theme = Theme.system
    /// The handwriting: font families.
    var englishFont = Handwriting.english, chineseFont = Handwriting.chinese
    var englishSize = 1.0, chineseSize = 1.0
    /// One short sentence is said with what is drawn.
    var narrate = true
    /// With the microphone open, in the pauses of who is talking. On loudspeakers the Mac would hear itself, so what is said meanwhile is not heard, and a
    /// story loses words: only with headphones, unless asked for.
    enum PauseSpeech: String, Codable, CaseIterable {
        case headphones, always, never
        var title: String { switch self { case .headphones: "With headphones"; case .always: "Always"; case .never: "Never" } }
    }
    var speaksInPauses = PauseSpeech.headphones
    /// Who writes down what is said into the microphone.
    var writer = Dictation.Writer.chatGPT
    var speechRate = 1.0
    static let speechRates = Array(stride(from: 1.0, through: 4, by: 0.25))
    enum Speaker: String, Codable, CaseIterable { case chatGPT, mac; var title: String { self == .chatGPT ? "ChatGPT" : "Mac" } }
    var speaker = Speaker.chatGPT
    /// What is said is written below the page.
    var captions = true
    var captionScale = 1.0
    /// How much of the dark board is seen through chalk, from none to a lot.
    var chalkSpecks = 0.5
    /// How far the lines of the wobbly style stray, from not at all to far.
    var wobble = 0.5
    /// The title in the corner of the page that is open. Small pictures, PDF and movies always have it.
    var showsTitles = true
    /// The name above a picked thing grows with it, from the one to the other, in points.
    var nameLeast = 25.0, nameSize = 44.0
    /// How strongly the blue frame, its round handles and the dots at hands and feet are seen over the drawing.
    var handleStrength = 0.35
    static let handleStrengths = 0.1...1.0
    /// They are drawn with the pen of the board, in chalk on a chalk board and in clay on one of clay.
    var handlesInStyle = false
    static let captionScales = 0.6...2.0
    /// How new boards are drawn.
    var drawingStyle = DrawingStyle.chalk
    /// Chalk became the style of new boards in 2.13; who still had the fine pen, which was it before, gets it once.
    var beginsInChalk = true
    /// Alpha: characters that are there act out what is told, and a page moves by itself while it is looked at.
    var animates = true, livesOn = true
    /// Alpha: arms and legs swing. Otherwise everybody glides calmly, as they were drawn.
    var movesLively = false
    /// What new boards are drawn on, unless what is drawn asks for the other.
    var paper = PaperTone.light
    /// The microphone to listen with, as macOS identifies it. Nil is the one chosen in System Settings.
    var microphone: String?
    /// Held to ask, tapped to tell a story.
    var talkKeys = Preferences.talkDefault
    static let talkDefault = KeyHold(keys: [.control, .shift])
    var talkKey = true
    /// Held once, the microphone and the chalk stay until the keys are held again.
    var talkStays = false
    var talksWithKeys: Bool { talkKey && !talkKeys.isOff }
    /// The language that was spoken last is listened for first.
    var spoken = SpokenLanguage.english
    /// Shows and hides the board.
    var hotKey: HotKeyCombo? = HotKeyCombo()
    /// An open microphone closes by itself after this many seconds without a voice.
    var silenceLimit = 60.0
    static let silenceLimits = [30.0, 60, 120, 300]
    var eagerness = LiveFeed.Eagerness.normal
    /// The pages slide in when the pointer rests at the left edge.
    var stripOnHover = true
    /// The bar goes when it is not used.
    var hidesBar = true
    var libraryFolder: String?
    /// Photos go to ChatGPT with what is asked about them. Off, it is asked before the first one.
    var sharesPhotos = true
    var hasSeenWelcome = false

    // Drawing by hand
    /// Where the chalk flies while the keys are held.
    var tray = TrayPlace.right
    /// Dragged from there: how far, in points.
    var trayMoved = CGPoint.zero
    /// How far it is fanned out, in degrees: 0 is a straight row.
    var trayFan = 50.0
    /// On top of each other, or side by side.
    var trayUpright = true
    /// How strongly it flashes when the chalk has arrived: 0 not at all, 1 as the lightning of the spinning chalk.
    var trayLightning = 1.0
    /// How large the light at the tips of the chalk is: 0 none.
    var trayGlow = 1.0
    /// How wide the rainbow at the edge of the window is while the first thing is said: 0 none.
    var edgeGlow = 1.0
    var handMode = HandMode.reference
    /// The chalk that was used last.
    var lastInk = HandInk.blue

    // The chalk
    var marker = true
    var markerColor = MarkerColor.blue
    var markerDistance = 9.0
    var cursorLook = CursorLook.chalkColumn
    /// Where the dock was put by hand, and the display it was put on: on another one it keeps its distance from the same edge. Nil is the usual place.
    var chalkDock: CGPoint?, chalkDockScreen: CGRect?
    var singleTool = SingleTool.chalk
    var chalkStyle = ChalkStyle.drawn
    var chalkSize = 1.5
    var trailSpeed = 0.5, trailLength = 0.5
    var flyBackSpeed = 1.0
    var dockSpacing = 26.0
    var fanDegrees = 180.0, fanReach = 1.1
    var chalkWeight = FloatWeight.top
    var chalkHeaviness = 0.8, chalkFloatRange = 1.0, chalkFloatSpeed = 1.0, chalkSwing = 1.0

    /// One unreadable value, for example from a newer version, must not cost the user all the others.
    init(saved: Data?) {
        self.init()
        guard let saved, let values = try? JSONSerialization.jsonObject(with: saved) as? [String: Any],
              var merged = (try? JSONEncoder().encode(self)).flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) else { return }
        for (key, value) in values {
            var trial = merged
            trial[key] = value
            if let data = try? JSONSerialization.data(withJSONObject: trial), let read = try? JSONDecoder().decode(Preferences.self, from: data) { (merged, self) = (trial, read) }
        }
        if values["beginsInChalk"] == nil, drawingStyle == .finePen { drawingStyle = .chalk }
        // Encoding leaves nil out, so a shortcut the user removed is told apart from one never set.
        if values["hotKey"] == nil { hotKey = nil }
        speechRate = min(4, max(1, (speechRate * 4).rounded() / 4))
    }
    init() {}
}

@Observable final class PreferenceStore {
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored var onChange: (_ old: Preferences) -> Void = { _ in }
    var value: Preferences {
        didSet {
            guard value != oldValue else { return }
            defaults.set(try? JSONEncoder().encode(value), forKey: "preferences")
            write()
            onChange(oldValue)
        }
    }
    /// The board to open again at the next launch.
    var lastBoard: UUID? {
        get { defaults.string(forKey: "lastBoard").flatMap(UUID.init) }
        set { defaults.set(newValue?.uuidString, forKey: "lastBoard") }
    }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        value = Preferences(saved: defaults.data(forKey: "preferences"))
        write()
    }
    private func write() { Handwriting.shared.use(english: value.englishFont, chinese: value.chineseFont, englishSize: value.englishSize, chineseSize: value.chineseSize) }
}

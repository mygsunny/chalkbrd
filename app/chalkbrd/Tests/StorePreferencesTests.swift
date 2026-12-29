import CoreGraphics
import Foundation
import Testing

/// Settings that live only as long as the test: nothing is written into the user's own.
nonisolated private final class MemoryDefaults: UserDefaults {
    nonisolated(unsafe) var all: [String: Any] = [:]
    override func object(forKey key: String) -> Any? { all[key] }
    override func data(forKey key: String) -> Data? { all[key] as? Data }
    override func string(forKey key: String) -> String? { all[key] as? String }
    override func set(_ value: Any?, forKey key: String) { all[key] = value }
}

struct StorePreferencesTests {
    private func data(_ values: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: values) }
    private func values(_ p: Preferences) -> [String: Any] { try! JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any] }

    @Test func savedValuesComeBack() throws {
        var p = Preferences()
        p.artist = LaneChoice(model: "gpt-x", effort: "high", tier: "fast")
        (p.theme, p.drawingStyle, p.speechRate, p.microphone, p.hotKey, p.chalkDock, p.libraryFolder) = (.dark, .crayon, 2.25, "usb", nil, CGPoint(x: 3, y: 4), "/tmp/somewhere")
        p.talkKeys = KeyHold(keys: [.option], twice: true)
        #expect(Preferences(saved: try JSONEncoder().encode(p)) == p)
        #expect(Preferences(saved: nil) == Preferences())
        #expect(Preferences(saved: Data("broken".utf8)) == Preferences())
    }
    @Test func oneUnreadableValueCostsNoOther() {
        var saved = values(Preferences())
        (saved["drawingStyle"], saved["theme"], saved["silenceLimit"], saved["talkKeys"], saved["captions"], saved["somethingNew"]) = ("hologram", "dark", "long", 5, false, ["x": 1])
        let p = Preferences(saved: data(saved))
        #expect(p.drawingStyle == .finePen && p.silenceLimit == 60 && p.talkKeys == Preferences.talkDefault)
        #expect(p.theme == .dark && !p.captions && p.hotKey == HotKeyCombo())
    }
    @Test func whatWasNotSavedYetIsTheDefault() {
        var saved = values(Preferences())
        saved["eagerness"] = nil
        saved["captionScale"] = nil
        saved["marker"] = false
        let p = Preferences(saved: data(saved))
        #expect(p.eagerness == .normal && p.captionScale == 1 && !p.marker)
    }
    @Test(arguments: [(0.2, 1.0), (1.1, 1.0), (1.13, 1.25), (3.9, 4.0), (50, 4.0)]) func speedIsOneThatCanBeChosen(saved: Double, used: Double) {
        let p = Preferences(saved: data(["speechRate": saved]))
        #expect(p.speechRate == used && Preferences.speechRates.contains(used))
    }

    @Test func everySettingIsOnOnePage() {
        // Also those that are nil, which a saved file leaves out.
        let all = Mirror(reflecting: Preferences()).children.compactMap(\.label), placed = SettingsPage.allCases.flatMap(\.keys) + SettingsPage.silent
        #expect(all.count > 40)
        #expect(placed.count == Set(placed).count, "Twice: \(Dictionary(grouping: placed, by: \.self).filter { $0.value.count > 1 }.keys)")
        #expect(Set(all).subtracting(placed).isEmpty, "On no page: \(Set(all).subtracting(placed))")
        #expect(Set(placed).subtracting(all).isEmpty, "Not there any more: \(Set(placed).subtracting(all))")
    }
    @Test func changesAreWrittenOnce() {
        let defaults = MemoryDefaults(suiteName: nil)!, store = PreferenceStore(defaults: defaults), id = UUID()
        var changes = 0
        store.onChange = { old in changes += 1; #expect(old.captions) }
        store.value.captions = false
        store.value.captions = false
        #expect(changes == 1)
        store.lastBoard = id
        let later = PreferenceStore(defaults: defaults)
        #expect(!later.value.captions && later.lastBoard == id)
        later.lastBoard = nil
        #expect(PreferenceStore(defaults: defaults).lastBoard == nil)
    }
}

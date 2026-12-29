import AppKit
import SwiftUI

extension KeyHold {
    /// In words, such as "Control and Command".
    var spoken: String {
        let names = keys.parts.map { $0.name == "fn" ? "fn" : $0.name.capitalized }
        let joined = names.count > 1 ? names.dropLast().joined(separator: ", ") + " and " + names.last! : names.first ?? "no keys"
        return twice ? "\(joined) twice" : joined
    }
}

/// The keys of a shortcut of modifier keys as small key caps, with a button to change them: press the new keys together and let go.
struct KeyHoldField: View {
    @Binding var hold: KeyHold
    /// What it does, as the others call it.
    let name: String
    let standard: KeyHold
    /// The other shortcuts with their names as they are now, which this one may not repeat or get in the way of.
    var others: () -> [(name: String, hold: KeyHold)] = { [] }
    @State private var recording = false
    @State private var seen: ModifierKeys = []
    @State private var warning: String?
    @State private var watch: Timer?
    @State private var token = 0

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 6) {
                if recording {
                    Text(seen.isEmpty ? "Press the keys…" : seen.parts.map(\.symbol).joined(separator: " ") + (hold.twice ? " ×2" : ""))
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                } else if hold.isOff {
                    Text("Off").font(.system(size: 12)).foregroundStyle(.secondary)
                } else {
                    ForEach(hold.keys.parts, id: \.name) { part in cap("\(part.symbol == part.name ? "" : part.symbol + " ")\(part.name)") }
                    if hold.twice { Text("×2").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary) }
                }
                Button(recording ? "Cancel" : "Change") { recording ? stop() : record() }
                    .accessibilityIdentifier("keys.change")
                Menu {
                    Button("Use Default (\(standard.title))") { set(standard) }.disabled(hold == standard)
                    Button("Turn Off") { stop(); hold.keys = [] }.disabled(hold.isOff)
                } label: { Image(systemName: "ellipsis") }
                .menuStyle(.button).menuIndicator(.hidden).fixedSize().buttonStyle(.borderless).accessibilityLabel("More")
            }
            if let warning { Text(warning).font(.system(size: 11)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.trailing) }
        }
        .onDisappear { stop() }
        .accessibilityElement(children: .contain).accessibilityValue(hold.title)
    }

    private func cap(_ text: String) -> some View {
        Text(text).font(.system(size: 12, weight: .medium)).lineLimit(1).fixedSize()
            .padding(.horizontal, 8).frame(height: 24)
            .background(Color.primary.opacity(0.06), in: .rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.15), lineWidth: 1) }
    }

    /// The keys are only looked at, as when they are used.
    private func record() {
        (seen, warning) = ([], nil)
        token = KeyRecorder.begin(stop: stop)
        recording = true
        watch?.invalidate()
        let t = Timer(timeInterval: 1 / 60, repeats: true) { _ in
            MainActor.assumeIsolated {
                let down = ModifierKeys(CGEventSource.flagsState(.combinedSessionState))
                if !down.isEmpty { seen.formUnion(down) }
                else if !seen.isEmpty { take(seen) }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        watch = t
    }
    private func take(_ keys: ModifierKeys) {
        let new = KeyHold(keys: keys, twice: hold.twice)
        guard new.isEnough else {
            seen = []
            warning = "Hold at least two keys together, so that one of them keeps its usual job."
            return
        }
        set(new)
    }
    private func set(_ new: KeyHold) {
        stop()
        if let problem = Self.clash(new, named: name, with: others()) { warning = problem; return }
        (hold, warning) = (new, nil)
    }
    /// Why a shortcut cannot be used next to the others, or nil. Held keys that overlap would start together; and push to talk also
    /// listens after a single tap of its keys, so keys pressed twice that hold all of them would start it as well.
    static func clash(_ new: KeyHold, named name: String, with others: [(name: String, hold: KeyHold)]) -> String? {
        guard !new.isOff else { return nil }
        for other in others where !other.hold.isOff {
            let a = new, b = other.hold
            if a == b { return "\(a.title) is already used for \(other.name)." }
            let held = !a.twice && !b.twice && (a.keys.isSubset(of: b.keys) || b.keys.isSubset(of: a.keys))
            let tapped = (name == "push to talk" && b.twice && a.keys.isSubset(of: b.keys)) || (other.name == "push to talk" && a.twice && b.keys.isSubset(of: a.keys))
            if held || tapped { return "\(a.title) gets in the way of \(other.name) (\(b.title)). Choose other keys." }
        }
        return nil
    }
    private func stop() {
        watch?.invalidate()
        watch = nil
        if recording { KeyRecorder.end(token) }
        (recording, seen) = (false, [])
    }
}

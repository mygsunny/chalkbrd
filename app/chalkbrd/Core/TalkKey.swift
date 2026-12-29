import Foundation

nonisolated enum SpokenLanguage: String, Codable, CaseIterable {
    case english = "en-US", chinese = "zh-CN"
    var other: SpokenLanguage { self == .english ? .chinese : .english }
}

/// What one recogniser made of it, and how sure it is from 0 to 1. It says that only at the end.
struct Heard: Equatable {
    var text: String, confidence = 0.0
    /// The one that understood. The Chinese recogniser writes English in Latin letters, or finds similar sounding characters with little sureness.
    static func likelier(_ all: [(language: SpokenLanguage, heard: Heard)]) -> String {
        let english = all.first { $0.language == .english }?.heard ?? Heard(text: ""), chinese = all.first { $0.language == .chinese }?.heard ?? Heard(text: "")
        guard !chinese.text.isEmpty, Phrase.isChinese(chinese.text) else { return english.text.isEmpty ? chinese.text : english.text }
        if english.text.isEmpty { return chinese.text }
        return chinese.confidence >= english.confidence ? chinese.text : english.text
    }
}

/// Two keys such as Control and Shift alone, as a key to talk with. Holding them listens until they are let go; a tap keeps the microphone open until the next one.
/// They are also half of many shortcuts, so any other key or a click takes it back.
struct TalkKey {
    enum Event { case start, finish, cancel }
    /// `again` and `passing`: pressed once more while it listens by itself, to end it or as part of a shortcut.
    private enum State: Equatable { case up, pressed(Double), holding(Double), free, again(Double), passing, spoiled }
    private var state = State.up
    /// Let go within this time without a word said, it was a tap. Held longer it is a request, also when its words come a moment later.
    static let tap = 0.45
    /// Also held, it goes on listening when the keys are let go, until they are pressed again.
    var stays = false
    /// It listens on by itself, until the next tap.
    var isFree: Bool { switch state { case .free, .again, .passing: true; default: false } }

    /// `down`: both keys are held. `else`: another key, modifier or mouse button was used with them. `heard`: there are words already.
    /// For less than `delay` it may still become a shortcut.
    mutating func update(down: Bool, else other: Bool, heard: Bool, delay: Double = 0.18, at now: Double) -> Event? {
        switch state {
        case .up:
            if down { state = other ? .spoiled : .pressed(now) }
        case .pressed(let since):
            if other { state = down ? .spoiled : .up } else if !down { state = .free; return .start } else if now - since >= delay { state = .holding(since); return .start }
        case .holding(let since):
            if other { state = down ? .spoiled : .up; return .cancel }
            guard !down else { break }
            if stays || !heard && now - since < Self.tap { state = .free } else { state = .up; return .finish }
        case .free:
            if down { state = other ? .passing : .again(now) }
        case .again(let since):
            if other { state = down ? .passing : .free } else if !down { state = .up; return .finish } else if now - since >= delay { state = .spoiled; return .finish }
        case .passing:
            if !down { state = .free }
        case .spoiled:
            if !down { state = .up }
        }
        return nil
    }
    /// Held long enough, or let go again after a tap, that it can hardly be the beginning of a shortcut.
    func isMeant(at now: Double) -> Bool { switch state { case .holding(let since): now - since >= Self.tap; case .free, .again, .passing: true; default: false } }
    /// The words before are still being written down: the same press counts as soon as they are there.
    mutating func again() { state = .up }
    /// Listening ended for another reason.
    mutating func reset() {
        switch state {
        case .up, .free: state = .up
        default: state = .spoiled
        }
    }
}

/// When an open microphone closes by itself: never while somebody talks or pauses to think, only when it was forgotten.
struct TalkPause {
    let start: Double, limit: Double
    private var last: (text: String, at: Double)
    init(at now: Double, limit: Double) { (start, self.limit, last) = (now, limit, ("", now)) }
    /// `sound`: when a voice was last heard.
    /// `hand`: when somebody drew last, which is as good as a word.
    mutating func isOver(_ text: String, sound: Double?, hand: Double? = nil, free: Bool, at now: Double) -> Bool {
        if text != last.text { last = (text, now) }
        if let hand, hand > last.at { last.at = hand }
        // Keys that something lies on.
        guard free else { return now - start > 600 }
        // Noise in the room counts for less than words: without a new one for four times as long nobody is telling anything.
        return now - max(last.at, sound ?? start) > limit || now - last.at > limit * 4
    }
}

/// What was said so far. After a pause the recogniser may begin again with nothing, and what it had must not be lost.
struct Transcript {
    private(set) var text = ""
    private(set) var settled = ""
    /// `closes`: the recogniser is done with this stretch of speech.
    mutating func take(_ new: String, closes: Bool) {
        let new = new.trimmingCharacters(in: .whitespacesAndNewlines)
        if !new.isEmpty {
            // Sometimes it goes on with the whole text instead.
            if !settled.isEmpty, new.lowercased().hasPrefix(settled.lowercased().prefix(max(1, settled.count * 4 / 5))) { settled = "" }
            text = settled.isEmpty ? new : settled + (Phrase.isChinese(settled) ? "" : " ") + new
        }
        if closes { settled = text }
    }
}

import SwiftUI

/// What a stroke is painted with in an art style that has a language of its own (see `Art`): any colour, and how the tool is used. Nil in the pen styles of batch 1.
nonisolated struct Paint: Codable, Equatable, Hashable {
    /// The colour, as 0xRRGGBB, and the word it was asked for with, so that the AI is told of it in the same way.
    var tint: Int, name: String
    /// A second colour, for what runs from one to the other.
    var other: Int?, otherName: String?
    /// One of the art's own ways to use its tool, such as "dab" or "shout".
    var manner: String?
    /// A figure whose meaning the art says: how broad a brush is, how high clay stands.
    var size: Double?

    var shade: Shade { Shade(hex: tint) }
    /// Where a colour runs to; the same one when it does not.
    var second: Shade { Shade(hex: other ?? tint) }

    /// "#RRGGBB", or a colour the art has a name for. Unknown words are the first of its colours, never nothing.
    static func hex(_ word: String, _ known: [(name: String, hex: Int)]) -> Int? {
        let w = word.trimmingCharacters(in: .whitespaces).lowercased()
        if let own = known.first(where: { $0.name.lowercased() == w }) { return own.hex }
        guard w.hasPrefix("#") else { return nil }
        let digits = String(w.dropFirst())
        if digits.count == 3, let v = Int(digits, radix: 16) { return ((v >> 8) & 15) * 0x110000 + ((v >> 4) & 15) * 0x1100 + (v & 15) * 0x11 }
        return digits.count == 6 ? Int(digits, radix: 16) : nil
    }
    /// The stick of chalk nearest to a colour, for the hand that draws it. Nil: black, white and gray.
    static func chalk(_ hex: Int) -> LessonColor? {
        let s = Shade(hex: hex), high = max(s.r, s.g, s.b), low = min(s.r, s.g, s.b)
        guard high - low > 34, high > 50 else { return nil }
        let h: Double = high == s.r ? (s.g - s.b) / (high - low) * 60 : high == s.g ? 120 + (s.b - s.r) / (high - low) * 60 : 240 + (s.r - s.g) / (high - low) * 60, hue = h < 0 ? h + 360 : h
        switch hue {
        case ..<14, 345...: return high > 200 && low > 120 ? .pink : .red
        case ..<44: return high < 170 ? .brown : .orange
        case ..<68: return .yellow
        case ..<165: return .green
        case ..<195: return .teal
        case ..<250: return .blue
        case ..<295: return .purple
        default: return .pink
        }
    }
}

nonisolated extension Shade {
    init(hex: Int) { self.init(Double((hex >> 16) & 255), Double((hex >> 8) & 255), Double(hex & 255)) }
    /// How light it looks, from 0 to 1.
    var light: Double { (0.299 * r + 0.587 * g + 0.114 * b) / 255 }
    func lighter(_ part: Double) -> Shade { mixed(part, of: Shade(255, 255, 255)) }
    func darker(_ part: Double) -> Shade { mixed(part, of: Shade(0, 0, 0)) }
}

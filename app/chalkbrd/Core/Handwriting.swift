import AppKit
import Observation
import SwiftUI

/// The two fonts of the notepads and of what is written on the screen: one for Chinese characters, one for everything else.
@Observable final class Handwriting {
    static let shared = Handwriting()
    static let english = "Noteworthy", chinese = "HongLeiXiaozhitiao"
    private(set) var english = Handwriting.english
    private(set) var chinese = Handwriting.chinese
    /// What the user wants larger or smaller; 1 is the normal size.
    private(set) var englishSize = 1.0
    private(set) var chineseSize = 1.0
    static let sizes = 0.7...1.6
    @ObservationIgnored private var known: [String: NSFont] = [:]
    /// How much room the chosen fonts need compared with what the pages are laid out for.
    private(set) var wide = (latin: 1.0, han: 1.0)
    /// Some Chinese handwriting fills little of its square and would look lost next to the letters and numbers.
    @ObservationIgnored private var larger = 1.0
    /// What its characters move together, as a part of their size.
    @ObservationIgnored private var closer = 0.0

    func use(english: String, chinese: String, englishSize: Double = 1, chineseSize: Double = 1) {
        let sizes = [englishSize, chineseSize].map { min(Self.sizes.upperBound, max(Self.sizes.lowerBound, $0)) }
        guard (english, chinese) != (self.english, self.chinese) || sizes != [self.englishSize, self.chineseSize] || known.isEmpty else { return }
        Self.load
        (known, larger, closer, self.englishSize, self.chineseSize) = ([:], 1, 0, 1, 1)
        (self.english, self.chinese) = (english, chinese)
        func width(_ text: String, _ han: Bool) -> Double { (text as NSString).size(withAttributes: [.font: font(100, han: han)]).width / Double(text.count) / 100 }
        let look = Self.look(font(100, han: true))
        larger = min(1.45, max(1, 1.05 / look.height))
        closer = max(0, look.advance - look.width - 0.14)
        let usual = Self.find(Self.english, 100, true).map { ("The quick brown fox 0123" as NSString).size(withAttributes: [.font: $0]).width / 24 / 100 } ?? 0.5
        let latin = width("The quick brown fox 0123", false) / usual
        known = [:]
        // Never narrower: text that has more room than it needs looks fine, the other way round it would shrink.
        wide = (min(1.6, max(1, latin)), min(1.5, max(1, (width("物价上涨的原因", true) - closer * larger) / 1.02)))
        wide = (wide.latin * sizes[0], wide.han * sizes[1])
        known = [:]
        (self.englishSize, self.chineseSize) = (sizes[0], sizes[1])
    }

    func font(_ size: CGFloat, han: Bool, bold: Bool = true) -> NSFont {
        let key = "\(size) \(han) \(bold)"
        if let font = known[key] { return font }
        // A font that has been removed from this Mac since.
        let names = han ? [chinese, "HanziPen SC", "PingFang SC"] : [english, Self.english]
        let size = han ? size * larger * chineseSize : size * englishSize
        let font = names.lazy.compactMap { Self.find($0, size, bold) }.first ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular)
        known[key] = font
        return font
    }
    /// How much of its square a usual character fills, and how far it is to the next one.
    private static func look(_ font: NSFont) -> (width: Double, height: Double, advance: Double) {
        let text = Array("国物价上涨需求".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: text.count), boxes = [CGRect](repeating: .zero, count: text.count)
        CTFontGetGlyphsForCharacters(font, text, &glyphs, text.count)
        CTFontGetBoundingRectsForGlyphs(font, .horizontal, glyphs, &boxes, text.count)
        let n = Double(text.count) * font.pointSize, all = CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, nil, text.count)
        return (boxes.reduce(0) { $0 + $1.width } / n, max(0.1, boxes.reduce(0) { $0 + $1.height } / n), all / n)
    }
    private static func find(_ family: String, _ size: CGFloat, _ bold: Bool) -> NSFont? {
        let manager = NSFontManager.shared
        return (bold ? manager.font(withFamily: family, traits: .boldFontMask, weight: 9, size: size) : nil) ?? manager.font(withFamily: family, traits: [], weight: 5, size: size)
            ?? own[family].flatMap { NSFont(name: $0.name, size: size) }
    }

    /// What the labels of a model need to look like this.
    func face(han: Bool) -> (font: NSFont, scale: Double, closer: Double, tall: Double) {
        let font = font(100, han: han)
        // A line is 16 for text of 12. Some fonts, such as Zapfino, reach far above and below it.
        let sample = CTLineCreateWithAttributedString(NSAttributedString(string: han ? "国涨喷" : "ABQdfgjy", attributes: [.font: font]))
        let size = han ? chineseSize : englishSize, ink = CTLineGetBoundsWithOptions(sample, .useGlyphPathBounds).height / 100 / size * 12 / 16
        return (font, font.pointSize / 100, han ? closer : 0, max(1, size) * min(2.5, max(1, ink)))
    }
    /// The page that draws the labels can read only the fonts that came with macOS. It finds those that macOS fetched later by name, but then draws another font.
    static func isReadableByAll(_ font: NSFont) -> Bool { (CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL)?.path.hasPrefix("/System/Library/Fonts/") ?? false }
    /// One font as a file of its own, because many files hold several.
    nonisolated static func file(_ font: CTFont) -> Data? {
        // The list holds plain numbers where other lists hold objects.
        guard let list = CTFontCopyAvailableTables(font, []) else { return nil }
        let tags = (0..<CFArrayGetCount(list)).map { UInt32(truncatingIfNeeded: UInt(bitPattern: CFArrayGetValueAtIndex(list, $0))) }.sorted()
        let tables = tags.compactMap { tag in CTFontCopyTable(font, tag, []).map { (tag, $0 as Data) } }
        guard tables.count > 5, tables.count < 200 else { return nil }
        var out = Data(), body = Data(capacity: tables.reduce(0) { $0 + $1.1.count + 4 })
        func put(_ x: UInt32) { withUnsafeBytes(of: x.bigEndian) { out.append(contentsOf: $0) } }
        func put(_ x: Int) { withUnsafeBytes(of: UInt16(x).bigEndian) { out.append(contentsOf: $0) } }
        let isPostScript = tables.contains { $0.0 == 0x43464620 || $0.0 == 0x43464632 }, n = tables.count, power = Int(log2(Double(n)))
        put(isPostScript ? 0x4F54544F : 0x00010000 as UInt32)
        put(n); put(16 << power); put(power); put(n * 16 - (16 << power))
        for (tag, data) in tables {
            // No checksums: nothing that reads the file here looks at them, and they take long for a font with every Chinese character.
            put(tag); put(0 as UInt32); put(UInt32(12 + n * 16 + body.count)); put(UInt32(data.count))
            body.append(data)
            body.append(Data(count: (4 - data.count % 4) % 4))
        }
        return out + body
    }

    /// Chinese characters and their punctuation in one font, the rest in the other, also within one line.
    /// `room` is the height of the place it goes to. English lines are fitted into it; Chinese ones may stand out above and below, where a font like
    /// this has nothing but air, and then the letters and numbers among them get the size they would have had alone.
    func text(_ text: String, _ size: CGFloat, bold: Bool = true, room: CGFloat = .infinity) -> Text {
        let latin = font(size, han: false, bold: bold), line = (latin.ascender - latin.descender + latin.leading) / englishSize
        let fitted = standsOut(text) && line > room ? size * room / line : size
        var out = AttributedString()
        for run in Self.runs(text) {
            var part = AttributedString(run.text)
            part.font = Font(font(run.han ? size : fitted, han: run.han, bold: bold) as CTFont)
            if run.han, closer > 0 { part.kern = -closer * larger * chineseSize * size }
            out += part
        }
        // Read here, so that a view that shows the text is drawn again when another font is chosen.
        _ = (english, chinese, englishSize, chineseSize)
        return Text(out)
    }
    /// The same for a text view, whose words can be marked.
    func written(_ text: String, _ size: CGFloat, bold: Bool = true) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for run in Self.runs(text) {
            var look: [NSAttributedString.Key: Any] = [.font: font(size, han: run.han, bold: bold)]
            if run.han, closer > 0 { look[.kern] = -closer * larger * chineseSize * size }
            out.append(NSAttributedString(string: run.text, attributes: look))
        }
        return out
    }
    /// Text at its normal English size is fitted into the height of its place. Anything else keeps the size that was asked for.
    func standsOut(_ text: String) -> Bool { Self.hasChinese(text) || englishSize != 1 }
    /// How much taller a line has to be than for normal letters.
    func tall(_ text: String) -> Double { max(1, Self.hasChinese(text) ? chineseSize : englishSize) }
    static func hasChinese(_ text: String) -> Bool { text.unicodeScalars.contains(where: isHan) }
    static func runs(_ text: String) -> [(text: String, han: Bool)] {
        var out: [(text: String, han: Bool)] = []
        for c in text {
            // A space belongs to whatever it follows.
            let han = c == " " ? out.last?.han ?? false : c.unicodeScalars.first.map(isHan) ?? false
            if out.last?.han == han { out[out.count - 1].text.append(c) } else { out.append((String(c), han)) }
        }
        return out
    }
    private static func isHan(_ c: Unicode.Scalar) -> Bool { (0x2e80...0x9fff).contains(c.value) || (0xf900...0xfaff).contains(c.value) || (0xfe30...0xfe4f).contains(c.value) || (0xff00...0xffef).contains(c.value) || (0x20000...0x3ffff).contains(c.value) }

    // MARK: What there is to choose from

    struct Choice: Identifiable, Hashable { var id, title: String }
    /// Fonts in the user's own folder that macOS has not switched on, which happens after copying the file there. By family.
    private static var own: [String: (name: String, title: String)] = [:]
    private static let load: Void = {
        let folder = URL.libraryDirectory.appending(path: "Fonts"), offered = Set(NSFontManager.shared.availableFontFamilies)
        for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where ["ttf", "otf", "ttc", "otc"].contains(file.pathExtension.lowercased()) {
            for d in CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? [] {
                guard let family = CTFontDescriptorCopyAttribute(d, kCTFontFamilyNameAttribute) as? String, !offered.contains(family), own[family] == nil else { continue }
                // For this app only, and only while it runs.
                CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
                own[family] = (CTFontCopyPostScriptName(CTFontCreateWithFontDescriptor(d, 12, nil)) as String, file.deletingPathExtension().lastPathComponent)
            }
        }
    }()
    static func title(_ family: String) -> String {
        if family == chinese { return "Hong Lei Xiao Zhi Tiao" }
        return own[family]?.title ?? NSFontManager.shared.localizedName(forFamily: family, face: nil)
    }
    static func choices(han: Bool) -> [Choice] {
        load
        let sample = (han ? "的学国涨货膨" : "AaGgQz09%$").unicodeScalars
        return (NSFontManager.shared.availableFontFamilies + own.keys).filter { family in
            guard !family.hasPrefix("."), let font = find(family, 12, false) else { return false }
            // Pictures and signs also claim to have letters.
            return sample.allSatisfy(font.coveredCharacterSet.contains) && font.fontDescriptor.symbolicTraits.rawValue >> 28 != 12
        }.map { Choice(id: $0, title: title($0)) }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }.reduce(into: []) { if $0.last?.id != $1.id { $0.append($1) } }
    }
}

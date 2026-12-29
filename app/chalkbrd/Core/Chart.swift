import Foundation

/// Bars or lines for the notepad. The AI gives the figures only; how high and where follows from them here, so a chart is never guessed by eye.
nonisolated struct Chart {
    struct Series { var name: String, values: [Double], color: LessonColor? }
    var isLine: Bool
    var box: CGRect
    var names: [String], unit: String
    var series: [Series]

    /// Only what can be drawn truthfully counts: as many figures as names, and at least one that is not zero.
    init?(_ m: [String: Any]) {
        let full = Pad.scale
        isLine = m["kind"] as? String == "line"
        names = (m["names"] as? [Any] ?? []).prefix(8).map { Words.clean($0, 14) }
        unit = Words.clean(m["unit"], 14)
        let count = names.count
        series = (m["series"] as? [Any] ?? []).prefix(2).compactMap { $0 as? [String: Any] }.compactMap { s in
            let values = (s["values"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.filter { $0.isFinite && abs($0) < 1e16 }
            return values.count == count ? Series(name: Words.clean(s["name"], 14), values: values, color: (s["color"] as? String).flatMap(LessonColor.init)) : nil
        }
        guard count > 1, !series.isEmpty, series.contains(where: { $0.values.contains { $0 != 0 } }) else { return nil }
        let b = (m["box"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue }.map { min(2, max(0, $0 / full)) }
        guard b.count == 4 else { return nil }
        // Large enough to be read, and on the sheet.
        let w = min(0.94, max(0.38, abs(b[2] - b[0]))), h = min(Pad.height - Pad.head - 0.03, max(0.26, abs(b[3] - b[1])))
        box = CGRect(x: min(max(0.03, min(b[0], b[2])), 0.97 - w), y: min(max(Pad.head, min(b[1], b[3])), Pad.height - 0.02 - h), width: w, height: h)
    }

    /// What stands before and after a figure: "$ billion" is "$" and "B".
    private static func affixes(_ unit: String) -> (before: String, after: String) {
        var rest = unit.trimmingCharacters(in: .whitespaces), before = ""
        if let c = rest.first, "$€£¥".contains(c) { before = String(c); rest = rest.dropFirst().trimmingCharacters(in: .whitespaces) }
        switch rest.lowercased() {
        case "percent", "per cent": return (before, "%")
        case "dollar", "dollars", "usd": return ("$", "")
        case "euro", "euros", "eur": return ("€", "")
        case "thousand", "k": return (before, "K")
        case "million",
             "m" where !before.isEmpty, "mn": return (before, "M")
        case "billion", "b", "bn": return (before, "B")
        case "trillion",
             "t" where !before.isEmpty, "tn": return (before, "T")
        default: return (before, rest)
        }
    }
    func label(_ v: Double, short: Bool = false) -> String {
        let (before, after) = Self.affixes(unit), size = abs(v), plain = FloatingPointFormatStyle<Double>.number.locale(Locale(identifier: "en"))
        // A lone "K", "M" or "T" can be kelvin, metres or tonnes, so it never changes the figure.
        let isSymbol = before.isEmpty && ["K", "M", "T"].contains(unit.trimmingCharacters(in: .whitespaces).uppercased())
        // "36K" in billions is said as 36 trillion.
        if !isSymbol, let factor = ["K": 1e3, "M": 1e6, "B": 1e9, "T": 1e12][after], size >= 1e6 || short && size >= 1000 {
            return (v < 0 ? "-" : "") + before + (size * factor).formatted(plain.notation(.compactName).precision(.fractionLength(0...1)))
        }
        let n = if v == 0 { "0" } else if size >= 1e6 || short && size >= 1000 { size.formatted(plain.notation(.compactName).precision(.fractionLength(0...1))) }
            else if size >= 100 { size.formatted(plain.precision(.fractionLength(0))) } else if size >= 1 { size.formatted(plain.precision(.fractionLength(0...2))) } else { size.formatted(plain.precision(.significantDigits(1...2))) }
        let joined = after.isEmpty || !isSymbol && ["%", "K", "M", "B", "T"].contains(after) || after.unicodeScalars.allSatisfy { $0.value > 0x2e80 }
        return (v < 0 ? "-" : "") + before + n + (joined ? "" : " ") + after
    }

    /// The strokes in the order in which a pen would make them.
    @MainActor var items: [PadItem] {
        let line = 0.04, values = series.flatMap(\.values), both = series.count > 1
        var low = min(0, values.min()!), high = max(0, values.max()!)
        // Bars are compared by their length, so they always begin at zero. A line is read by its slope and may begin higher.
        if isLine, values.min()! > 0, high - values.min()! < high * 0.6 { low = values.min()! - max(high - values.min()!, high * 0.05) * 0.5 }
        let spread = high - low
        let key = both && !isLine ? line : 0, side = both && isLine ? 0.2 : 0.02
        let plot = CGRect(x: box.minX + 0.02, y: box.minY + line + key, width: box.width - 0.02 - side, height: box.height - 2 * line - key - (low < 0 ? line : 0))
        func y(_ v: Double) -> Double { plot.maxY - (v - low) / spread * plot.height }
        let slot = plot.width / Double(names.count), zero = y(max(0, low))
        func middle(_ i: Int) -> Double { plot.minX + slot * (Double(i) + 0.5) }
        func text(_ t: String, _ x: Double, _ y: Double, _ room: Double, quiet: Bool = false, left: Bool = false) -> PadItem { PadItem(shape: .text(at: CGPoint(x: x, y: y), centred: !left, big: false), text: t, color: nil, isQuiet: quiet, room: room) }
        func stroke(_ path: [CGPoint], _ color: LessonColor?, quiet: Bool = false) -> PadItem { PadItem(shape: .line(path, tip: false, closed: false, smooth: false), text: "", color: color, isQuiet: quiet) }

        var out = [stroke([CGPoint(x: plot.minX, y: plot.minY - line * 0.6), CGPoint(x: plot.minX, y: zero), CGPoint(x: plot.maxX, y: zero)], nil)]
        let under = low < 0 ? plot.maxY + line * 1.5 : plot.maxY + line * 0.55
        // Names that would be too narrow to read are left out between the first and the last.
        let widest = names.map { Pad.width($0, Pad.font(false)) / Pad.wide }.max() ?? 0, step = isLine ? max(1, Int((widest * 0.8 / slot).rounded(.up))) : 1
        func name(_ i: Int) -> PadItem? {
            guard !names[i].isEmpty, i % step == 0 && (i == 0 || names.count - 1 - i >= step) || i == names.count - 1 else { return nil }
            return text(names[i], middle(i), under, slot * Double(step) * 0.98, quiet: true)
        }
        if isLine {
            out += names.indices.compactMap(name)
            let last = names.count - 1, ends = series.map { y($0.values[last]) }, isClose = both && abs(ends[0] - ends[1]) < line
            // The figure of the upper line stands above it and that of the lower one below, and never on each other. Equal ones are written once.
            func figures(_ i: Int) -> [Double?] {
                func beside(_ v: Double, _ above: Bool) -> Double { min(max(plot.minY - line * 0.72, y(v) + (above ? -1 : 1) * line * 0.75), plot.maxY - line * 0.4) }
                let v = series.map { $0.values[i] }
                guard both, v[0] != v[1] else { return [beside(v[0], true), nil] }
                let top = v[0] > v[1] ? 0 : 1, below = beside(v[1 - top], false), above = min(beside(v[top], true), below - line * 0.85)
                return top == 0 ? [above, below] : [below, above]
            }
            let first = figures(0), final = figures(last)
            for (k, s) in series.enumerated() {
                out.append(stroke(s.values.enumerated().map { CGPoint(x: middle($0.offset), y: y($0.element)) }, s.color))
                if let at = first[k] { out.append(text(label(s.values[0]), middle(0), at, 0.18)) }
                if let at = final[k] { out.append(text(label(s.values[last]), middle(last), at, 0.18)) }
                guard both, !s.name.isEmpty else { continue }
                // Beside the end of its line. Lines that end together have their names further out, behind the figures.
                let up = ends[k] < ends[1 - k] || ends[k] == ends[1 - k] && k == 0
                let wide = series.map { min(0.18, Pad.width(label($0.values[last]), Pad.font(false)) / Pad.wide) }.max()!
                let x = middle(last) + (isClose ? max(0.03, wide / 2 + 0.01) : 0.03), at = isClose ? min((ends[0] + ends[1]) / 2, plot.maxY - line * 0.9) + (up ? -1 : 1) * line * 0.5 : min(ends[k], plot.maxY - line * 0.4)
                out.append(text(s.name, x, at, max(0.06, 0.99 - x), left: true))
            }
        } else {
            if both {
                for (k, s) in series.enumerated() where !s.name.isEmpty {
                    let x = plot.minX + 0.03 + Double(k) * plot.width / 2
                    out.append(PadItem(shape: .box(CGRect(x: x, y: box.minY + 0.012, width: 0.034, height: 0.034), round: false), text: "", color: s.color, isQuiet: s.color == nil))
                    out.append(text(s.name, x + 0.05, box.minY + line / 2, plot.width / 2 - 0.09, left: true))
                }
            }
            let width = slot * 0.68 / Double(series.count)
            for i in names.indices {
                for (k, s) in series.enumerated() {
                    let v = s.values[i], x = middle(i) + (Double(k) - Double(series.count) / 2) * width, top = y(v)
                    if v != 0 { out.append(PadItem(shape: .box(CGRect(x: x + 0.004, y: min(top, zero), width: width - 0.008, height: max(0.006, abs(top - zero))), round: false), text: "", color: s.color, isQuiet: s.color == nil, room: 0)) }
                    // Two figures share the room of their pair, which is wider than the bars.
                    let room = slot * (both ? 0.48 : 0.95), full = label(v), fits = Pad.width(full, Pad.font(false)) / Pad.wide * 0.6 <= room
                    out.append(text(fits ? full : label(v, short: true), both ? middle(i) + (k == 0 ? -0.245 : 0.245) * slot : x + width / 2, v < 0 ? top + line * 0.55 : top - line * 0.55, room))
                }
                if let n = name(i) { out.append(n) }
            }
        }
        return out
    }
}

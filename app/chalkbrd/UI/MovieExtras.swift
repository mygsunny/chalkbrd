import SpriteKit
import SwiftUI

/// What makes a movie of a story: its title, its end, what is said as text, and which music fits.

/// The title before a story and "The End" after it, as on a photo slide of Keynote: the first picture of the story over the whole screen, sharp, and only where the words stand
/// soft and dark; on it large plain white letters without an outline. The page that follows is the same picture, so that the words seem to leave it.
struct MovieCard: Equatable {
    enum Kind { case title, end }
    var kind: Kind, text: String
    var lasts: Double { kind == .title ? 2.6 : 2.4 }
    static func title(_ board: Board) -> MovieCard? {
        let text = [board.title, board.pages.first?.title ?? ""].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
        return text.map { MovieCard(kind: .title, text: $0) }
    }
    static func end(_ board: Board) -> MovieCard { MovieCard(kind: .end, text: Handwriting.hasChinese(title(board)?.text ?? "") ? "完" : "The End") }
    /// When a line is there, and how it comes: one after the other, in the pace of the art.
    static func seen(_ line: Int, at t: Double, rate: Double) -> Double { Choreography.ease(((t * rate + 0.001).rounded(.down) / rate - 0.3 - Double(line) * 0.22) / 0.45) }

    /// The picture behind the words.
    func ground(_ page: BoardPage, _ style: DrawingStyle, _ size: CGSize, photo: @escaping (UUID) -> NSImage?) -> CGImage? {
        var page = page
        page.title = ""
        return Self.picture(CardGround(page: page, style: style, size: size, isEnd: kind == .end, lines: CardWords(text: text, style: style, isEnd: kind == .end, k: 1).lines.count, photo: photo), size)
    }
    /// How far below its place a line is while it comes, in shares of the height of the page.
    static func below(_ seen: Double) -> Double { (1 - seen) * 0.045 }
    /// Each line of the words as a picture as large as the page.
    func lines(_ page: BoardPage, _ style: DrawingStyle, _ size: CGSize) -> [CGImage] {
        let look = CardWords(text: text, style: style, isEnd: kind == .end, isPale: CardGround.isPale(style, style.paper ?? page.paper), k: size.width / Pad.wide)
        return look.lines.indices.compactMap { i in Self.picture(CardWords(text: text, style: style, isEnd: look.isEnd, isPale: look.isPale, k: look.k, only: i), size) }
    }
    static func picture(_ v: some View, _ size: CGSize) -> CGImage? { let r = ImageRenderer(content: v.frame(width: size.width, height: size.height).clipped().environment(\.colorScheme, .light)); r.scale = 1; return r.cgImage }
}

/// The page itself. Towards the words it goes softly out of focus and into the dark; small squares stay squares.
struct CardGround: View {
    let page: BoardPage, style: DrawingStyle, size: CGSize, isEnd: Bool, lines: Int, photo: (UUID) -> NSImage?
    /// A drawing on light paper stays whole and clear down to its lower edge, without any fading: its dark words have a small white shadow instead.
    static func isPale(_ style: DrawingStyle, _ paper: PaperTone) -> Bool { !paper.isDark && (!style.isArt || style == .inkBrush) }
    private var isPale: Bool { Self.isPale(style, style.paper ?? page.paper) }
    private var ink: Color { isPale ? (style.paper ?? page.paper).sheet : .black }
    /// Where it begins, higher for more lines.
    private var top: CGFloat { lines > 2 ? 0.08 : lines == 2 ? 0.24 : 0.38 }
    var body: some View {
        let k = size.width / Pad.wide, paper = style.paper ?? page.paper
        ZStack {
            PaperView(paper: paper, style: style, k: k)
            if let whole = MovieCard.picture(StillPage(page: page, style: style, width: size.width, photo: photo), size) {
                let image = Image(decorative: whole, scale: 1).resizable()
                image.frame(width: size.width, height: size.height)
                if style != .pixel, isEnd || !isPale {
                    // Larger than the page, or its soft edge would be seen.
                    image.frame(width: size.width + 40 * k, height: size.height + 25 * k).blur(radius: (isEnd ? 11 : 9) * k).frame(width: size.width, height: size.height).clipped()
                        .mask { if isEnd { Rectangle() } else { LinearGradient(stops: [.init(color: .clear, location: top + 0.08), .init(color: .black, location: 0.8)], startPoint: .top, endPoint: .bottom) } }
                }
            }
            if isEnd { ink.opacity(isPale ? 0.72 : 0.5) } else if !isPale {
                // Eased, so that nobody sees where it begins.
                LinearGradient(stops: (0...8).map { let x = Double($0) / 8; return .init(color: ink.opacity(0.82 * x * x * (3 - 2 * x)), location: top + (1 - top) * x) }, startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

/// The words of a card in two or three lines at most, at the lower left, or in the middle at the end.
struct CardWords: View {
    let text: String, style: DrawingStyle, isEnd: Bool
    /// Dark letters, on light paper.
    var isPale = false
    let k: CGFloat
    /// Nil: all of them.
    var only: Int?
    private static let glow: [CGFloat] = [24, 24, 18, 18, 12, 7], margin: CGFloat = 36, most: CGFloat = 500
    private var isHan: Bool { Handwriting.hasChinese(text) }
    /// The handwriting of the notepads in every style: never the letters of the Mac or of an art. It is small for its size.
    private var tallest: CGFloat { isHan ? 62 : 70 }
    private func written(_ line: String, _ size: CGFloat) -> Text { Handwriting.shared.text(line, size) }
    /// How wide a line is in letters of 100.
    private func width(_ line: String) -> CGFloat { Handwriting.shared.written(line, 100).size().width }
    /// What a line of Chinese handwriting is higher than its characters need, in shares of its size: some of these fonts have lines twice as high.
    private var loose: CGFloat { let one = Handwriting.shared.written("国", 100).size(); return max(0, one.height - width("国国国国") / 4 * 1.12) / 100 }
    var lines: [String] { Self.broken(text, isHan: isHan) { width($0) * tallest / 100 } room: { Self.most } }
    var body: some View {
        let lines = lines, widest = lines.map(width).max() ?? 1, size = min(tallest, Self.most / widest * 100, lines.count > 2 ? 56 : 100)
        let gap = size * (isHan ? -loose : -0.5) * k
        /// All lines in their places, each as `look` makes it.
        func stack(_ look: @escaping (Int, Text) -> some View) -> some View { VStack(alignment: isEnd ? .center : .leading, spacing: gap) { ForEach(lines.indices, id: \.self) { i in look(i, written(lines[i], size * k)).fixedSize() } } }
        func isShown(_ i: Int) -> Bool { only == nil || only == i }
        return ZStack {
            if isPale {
                // One wide, quiet white glow around the whole line, without an edge of its own. It never lies over the letters of another line, such as the tail of a p.
                ZStack {
                    stack { i, line in ZStack { ForEach(0..<Self.glow.count, id: \.self) { n in line.foregroundStyle(.white.opacity(0.53)).blur(radius: Self.glow[n] * k) } }.opacity(isShown(i) ? 1 : 0) }
                    stack { i, line in line.foregroundStyle(.black).opacity(isShown(i) ? 0 : 1) }.blendMode(.destinationOut)
                }.compositingGroup()
            }
            stack { i, line in line.foregroundStyle(isPale ? Shade(29, 29, 31).color : .white).shadow(color: .black.opacity(isPale ? 0 : 0.28), radius: 7 * k, y: 1.5 * k).opacity(isShown(i) ? 1 : 0) }
        }
        .padding(.leading, isEnd ? 0 : Self.margin * k).padding(.bottom, isEnd ? 0 : (isHan ? 30 - size * loose / 2 : 15) * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isEnd ? .center : .bottomLeading)
    }
    /// As few lines as fit, and as even as they can be.
    static func broken(_ text: String, isHan: Bool, width: (String) -> CGFloat, room: () -> CGFloat) -> [String] {
        let words = isHan ? text.map(String.init) : text.split(separator: " ").map(String.init), gap = isHan ? "" : " "
        guard words.count > 1, width(text) > room() else { return [text] }
        func even(_ n: Int) -> [String] {
            var best: (wide: CGFloat, lines: [String]) = (.infinity, [text])
            func go(_ from: Int, _ left: Int, _ done: [String]) {
                if left == 1 { let all = done + [words[from...].joined(separator: gap)], w = all.map(width).max()!; if w < best.wide { best = (w, all) }; return }
                for to in stride(from: from + 1, through: words.count - left + 1, by: 1) { go(to, left - 1, done + [words[from..<to].joined(separator: gap)]) }
            }
            go(0, n, [])
            return best.lines
        }
        let two = even(2)
        return words.count > 2 && two.map(width).max()! > room() * 1.45 ? even(3) : two
    }
}
/// What is said, in pieces of at most two lines, each with the moments it comes and goes, in seconds of its page.
struct Subtitle: Equatable {
    var text: String, from: Double, to: Double
    static let font: CGFloat = 17, wide: CGFloat = 440

    static func all(_ reel: Reel) -> [Subtitle] {
        var out: [Subtitle] = []
        for v in reel.voice {
            let pieces = pieces(v.text), all = Double(max(1, pieces.reduce(0) { $0 + $1.count })), long = Double(v.sound.count) / Reel.rate
            var at = 0, from = 0.0
            for (n, p) in pieces.enumerated() {
                at += p.count
                let to = n == pieces.count - 1 ? long : quiet(v.sound, around: long * Double(at) / all)
                out.append(Subtitle(text: p, from: v.at + from, to: v.at + to))
                from = to
            }
        }
        // It stays a moment longer, and does not blink when the next one follows.
        for i in out.indices { let next = i + 1 < out.count ? out[i + 1].from : reel.lasts; out[i].to = next - out[i].to < 0.6 ? next : out[i].to + 0.4 }
        return out
    }
    private static func width(_ text: String) -> CGFloat { (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: font, weight: .semibold)]).width }
    static func lines(_ text: String) -> [String] { CardWords.broken(text, isHan: Handwriting.hasChinese(text), width: width) { wide } }
    /// Cut where one would breathe: at a comma if there is one near the middle, else between two words.
    static func pieces(_ text: String) -> [String] {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines), isHan = Handwriting.hasChinese(text)
        guard !text.isEmpty else { return [] }
        // Two lines are never quite full.
        guard width(text) > wide * 1.8 else { return [text] }
        let words = isHan ? text.map(String.init) : text.split(separator: " ").map(String.init), gap = isHan ? "" : " "
        guard words.count > 1 else { return [text] }
        let whole = Double(text.count), cut = (1..<words.count).min { a, b in cost(a) < cost(b) }!
        func cost(_ n: Int) -> Double {
            let first = words[..<n].joined(separator: gap), breathes = first.last.map { ",.;:!?，。；：！？、—".contains($0) } ?? false
            return abs(Double(first.count) / whole - 0.5) + (breathes ? 0 : 0.22) + (isHan && words[n].first.map { ",.;:!?，。；：！？、".contains($0) } == true ? 1 : 0)
        }
        return pieces(words[..<cut].joined(separator: gap)) + pieces(words[cut...].joined(separator: gap))
    }
    /// The quietest moment near this one: where one breathes, the text changes.
    private static func quiet(_ sound: [Float], around t: Double) -> Double {
        let n = Int(0.06 * Reel.rate), middle = Int(t * Reel.rate), far = Int(0.7 * Reel.rate)
        let best = stride(from: max(0, middle - far), to: min(sound.count - n, middle + far), by: n / 2).map { i in (i, sound[i..<i + n].reduce(Float(0)) { $0 + abs($1) } * (1 + Float(abs(i - middle)) / Float(far))) }.min { $0.1 < $1.1 }
        return best.map { Double($0.0 + n / 2) / Reel.rate } ?? t
    }
    /// White on a dark strip, which can be read on every art.
    func picture(_ size: CGSize) -> CGImage? {
        let k = size.width / Pad.wide
        let r = ImageRenderer(content: Text(verbatim: Self.lines(text).joined(separator: "\n")).font(.system(size: Self.font * k, weight: .semibold)).multilineTextAlignment(.center).lineSpacing(1 * k).foregroundStyle(.white).fixedSize()
            .padding(.horizontal, 10 * k).padding(.vertical, 4 * k).background(.black.opacity(0.66), in: .rect(cornerRadius: 6 * k)))
        r.scale = 1
        return r.cgImage
    }
}

extension BoardPage {
    private static let stormy = ["storm", "thunder", "lightning", "hurricane", "tempest", "blizzard", "gale", "暴风", "风暴", "雷", "闪电", "暴雨", "狂风"]
    private static let nightly = ["night", "goodnight", "midnight", "moon", "moonlight", "asleep", "bedtime", "lullaby", "dream", "dreams", "夜", "月亮", "睡", "晚安", "星星"]
    private static let lively = ["danc", "party", "jump", "bounc", "laugh", "giggl", "boogie", "leap", "race", "play", "hooray", "silly", "funny", "跳", "派对", "笑", "玩", "跑"]
    /// Which music fits: by what is told of it, how dark it is or becomes, and what is done on it.
    var mood: Music.Mood {
        let told = ([title] + steps.map(\.say)).joined(separator: " . ").lowercased().replacing(/after the (storm|rain|thunder)\w*|(暴风雨|雨|风暴)(过|之)?后/, with: ""), words = Set(told.split { !$0.isLetter }.map(String.init))
        // A longer word may go on: storm, stormy, storms.
        func tells(_ all: [String]) -> Bool { all.contains { w in w.first!.isASCII ? words.contains { $0 == w || w.count > 3 && w != "night" && $0.hasPrefix(w) } : told.contains(w) } }
        let verbs = Set(film?.acts.map(\.verb) ?? [])
        if tells(Self.stormy) { return .storm }
        if paper.isDark || verbs.contains(.darken) || (shades.values.max() ?? 0) > 0.4 || tells(Self.nightly) { return .night }
        return tells(Self.lively) || !verbs.isDisjoint(with: [.dance, .jump, .hop, .spin, .run]) ? .playful : .calm
    }
}

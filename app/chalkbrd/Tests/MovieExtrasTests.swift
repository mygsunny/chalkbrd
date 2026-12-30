import AVFoundation
import SwiftUI
import Testing

private typealias K = BoardKit

@Suite(.serialized) struct MovieExtrasTests {
    private let scenes: [(lasts: Double, mood: Music.Mood)] = [(2.6, .playful), (11, .calm), (12, .playful), (13, .storm), (14, .night), (30, .calm), (2.4, .calm)]
    private var total: Double { scenes.reduce(0) { $0 + $1.lasts } }
    private func page(_ title: String = "", _ says: String...) -> BoardPage {
        var p = BoardPage(title: title)
        p.steps = [K.step(1, "hill", [K.box(0, 400, 1000, 625, .green, solid: true)])] + says.enumerated().map { Step(id: $0.offset + 2, say: $0.element) }
        return p
    }
    private func story(_ title: String, _ pages: [BoardPage]) -> Board { var b = Board(); (b.title, b.pages) = (title, pages); return b }

    // MARK: Music

    @Test func aBoardAlwaysGetsTheSameMusicAndAnotherOneAnother() {
        let a = Music.compose(scenes, seed: "one"), b = Music.compose(scenes, seed: "one"), c = Music.compose(scenes, seed: "two")
        #expect(a.notes == b.notes && a.notes != c.notes)
    }
    @Test func everyNoteIsOfTheScaleAndTheChordsAreUnderTheTune() {
        for seed in ["a", "b", "c", "d", "e", "f"] {
            let s = Music.compose(scenes, seed: seed), scale = Set(Music.scale)
            #expect(s.notes.allSatisfy { scale.contains((($0.pitch - s.tonic) % 12 + 12) % 12) && $0.at >= 0 && $0.at < total && (30...96).contains($0.pitch) })
            // On the first beat the tune sings a note of the chord.
            for bar in s.bars {
                guard let first = s.notes.first(where: { $0.voice == .tune && $0.at >= bar.at && $0.at < bar.at + 0.02 }) else { continue }
                let chord = Set([0, 2, 4].map { Music.pitch(bar.chord + $0, s.tonic) % 12 })
                #expect(chord.contains(first.pitch % 12), "\(seed) \(bar)")
            }
            // It comes home at the end.
            #expect(s.bars.last?.chord == 0 && s.bars.dropLast().last?.chord == 4 && total - s.bars.last!.at < 7)
        }
    }
    @Test func aBarDoesNotComeAgainSoon() {
        for seed in ["a", "b", "c"] {
            let s = Music.compose([(200, .calm)], seed: seed), eighth = Music.Mood.calm.bar / 8
            let bars = s.bars.dropLast().map { b in s.notes.filter { $0.voice == .tune && $0.loud > 0.2 && $0.at >= b.at - 0.001 && $0.at < b.at + eighth * 7.99 }.map { [Int((($0.at - b.at) / eighth).rounded(.down)), $0.pitch] } }.filter { $0.count > 1 }
            #expect(zip(bars, bars.dropFirst()).allSatisfy { $0 != $1 } && Set(bars).count * 2 > bars.count, "\(Set(bars).count) of \(bars.count)")
        }
    }
    @Test func theMusicTurnsWithTheStory() {
        let s = Music.compose(scenes, seed: "a"), at = { (t: Double) in s.bars.last { $0.at <= t }!.mood }
        #expect(at(8) == .calm && at(20) == .playful && at(34) == .storm && at(48) == .night && at(70) == .calm)
        // No bar is left out between two of them.
        #expect(zip(s.bars, s.bars.dropFirst()).allSatisfy { abs($1.at - $0.at - $0.mood.bar) < 1e-6 })
    }
    @Test func itIsSoftCleanAndWithoutClicks() {
        let short: [(lasts: Double, mood: Music.Mood)] = [(6, .playful), (8, .storm), (8, .night)], rate = 24_000.0, x = Music.play(Music.compose(short, seed: "a"), lasts: 22, rate: rate)
        let most = x.map(abs).max()!, step = zip(x, x.dropFirst()).map { abs($1 - $0) }.max()!
        #expect(x.count == 528_000 && abs(Music.level(x) - 0.045) < 0.006 && most < 0.31, "\(Music.level(x)) \(most)")
        // A click is a jump: no tone as high as this one makes steps as large as these.
        #expect(step < 0.09 && abs(x[0]) < 1e-4 && abs(x.last!) < 1e-4, "\(step)")
    }
    @Test func itGoesDownWhileSomebodySpeaks() {
        let r = Music.space(for: [(2, 3), (3.4, 5)], count: 10_000, rate: 1000)
        #expect(r[1000] == 1 && abs(Double(r[2000]) - Music.duck) < 0.01 && abs(Double(r[3200]) - Music.duck) < 0.01 && abs(Double(r[4900]) - Music.duck) < 0.01 && r[6000] == 1)
        #expect(zip(r, r.dropFirst()).allSatisfy { abs($1 - $0) < 0.01 } && abs(20 * log10(Music.duck) + 12) < 0.01)
        // A loud voice with music under it does not crackle.
        #expect(Music.mix([1, -1, 0.5], [0.3, -0.3, 0.1], [1, 1, 1]).allSatisfy { abs($0) < 1 })
    }
    @Test func theMoodIsReadFromThePage() {
        #expect(page("The Meadow", "The fox looks at a flower.").mood == .calm && page("", "They danced all day.").mood == .playful && page("", "A stormy wind blew.").mood == .storm && page("Goodnight, Little Fox").mood == .night)
        #expect(page("", "After the storm the sun came out.").mood == .calm && page("", "The knight had a nightingale.").mood == .calm && page("", "月亮出来了，小狐狸睡着了。").mood == .night)
        var dark = page("", "The fox sits down.")
        dark.base = .night
        #expect(dark.mood == .night)
    }

    // MARK: Subtitles

    @Test func longSentencesAreShownInPiecesOfTwoLines() {
        let long = "Far beyond the last blue island, where nobody had ever rowed before, the little fox and his enormous friend found a quiet beach, and there they built the tallest castle that anybody had ever seen in the whole wide world."
        for text in [long, "Short.", "在很远很远的大海上，小狐狸划着船，遇见了一只非常大的蓝色鲸鱼，它们一起唱歌跳舞，一直玩到太阳落山，月亮升起来，星星也出来了，然后它们慢慢地游回了家。"] {
            let pieces = Subtitle.pieces(text)
            #expect(pieces.allSatisfy { Subtitle.lines($0).count <= 2 && !$0.isEmpty } && pieces.joined(separator: Handwriting.hasChinese(text) ? "" : " ") == text, "\(pieces)")
        }
        #expect(Subtitle.pieces(long).count > 1)
    }
    @Test func aPieceChangesWhereOneBreathes() {
        // Two halves of two seconds with a rest after 2.2 seconds.
        let sound = (0..<96_000).map { i in (52_800..<56_400).contains(i) ? 0 : sin(Float(i) * 0.06) * 0.4 }
        let text = "The little fox went out into the bright and windy morning to look for his very best friend, and the bear was waiting for him under the oldest and tallest tree."
        var reel = Reel(page("", text)) { _ in sound }
        let all = Subtitle.all(reel)
        #expect(all.count == 2 && abs(all[0].to - reel.voice[0].at - 2.27) < 0.12 && all[0].to == all[1].from && all[1].to > reel.voice[0].at + 4, "\(all)")
        reel = Reel(page("", text), isRead: true) { _ in nil }
        #expect(reel.voice.count == 1 && !reel.isHeard && reel.voice[0].text == text && reel.lasts > 8)
        #expect(Reel(page("", text)) { _ in nil }.voice.isEmpty)
    }

    // MARK: Title and end

    @Test func theEndIsInTheLanguageOfTheStory() {
        #expect(MovieCard.end(story("The Fox", [page()])).text == "The End" && MovieCard.end(story("小狐狸", [page()])).text == "完")
        #expect(MovieCard.title(story("", [page("A Page")]))?.text == "A Page" && MovieCard.title(story("", [page()])) == nil)
    }
    @Test func aLongTitleIsBrokenEvenly() {
        let wide = { (s: String) in CGFloat(s.count) * 10 }
        #expect(CardWords.broken("One Two", isHan: false, width: wide) { 100 } == ["One Two"])
        #expect(CardWords.broken("One Two Three Four", isHan: false, width: wide) { 100 } == ["One Two", "Three Four"])
        #expect(CardWords.broken("One Two Three Four Five Six", isHan: false, width: wide) { 80 }.count == 3)
    }
    @Test func everyStyleHasATitleThatIsSeen() throws {
        let size = CGSize(width: 384, height: 240), card = MovieCard(kind: .title, text: "The Fox")
        for style in DrawingStyle.allCases {
            let lines = card.lines(page(), style, size), rep = NSBitmapImageRep(cgImage: try #require(lines.first)), xs = (0..<384).filter { x in (0..<240).contains { (rep.colorAt(x: x, y: $0)?.alphaComponent ?? 0) > 0.5 } }
            #expect(lines.count == 1 && xs.count > 100 && xs.first! > 5 && xs.last! < 379, "\(style)")
            #expect(card.ground(page(), style, size) { _ in nil } != nil)
            // Plain letters at the lower left, white, or dark on light paper: no outline in another colour around them.
            let dots = xs.flatMap { x in (0..<240).compactMap { y in rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) } }.filter { $0.alphaComponent > 0.97 }
            #expect(!dots.isEmpty && dots.allSatisfy { d in let isPale = CardGround.isPale(style, style.paper ?? .light), v = [d.redComponent, d.greenComponent, d.blueComponent]; return isPale || v.min()! > 0.9 }
                && (!CardGround.isPale(style, style.paper ?? .light) || dots.filter { $0.redComponent < 0.2 }.count > 200) && xs.first! < 40, "\(style)")
        }
    }
    /// Chinese handwriting with its high lines covered the faces: two lines stand close together, low on the page.
    @Test func aChineseTitleStandsLowAndClose() throws {
        let lines = MovieCard(kind: .title, text: "风筝和小乌鸦的春天").lines(page(), .painted, CGSize(width: 384, height: 240))
        func rows(_ i: CGImage) -> [Int] { let r = NSBitmapImageRep(cgImage: i); return (0..<240).filter { y in stride(from: 0, to: 384, by: 2).contains { (r.colorAt(x: $0, y: y)?.alphaComponent ?? 0) > 0.6 } } }
        #expect(lines.count == 2)
        let one = rows(lines[0]), two = rows(lines[1])
        #expect(one.first! > 90 && two.last! < 236 && two.first! - one.last! < 24 && two.first! > one.first! + 25, "\(one.first!) \(one.last!) \(two.first!) \(two.last!)")
    }
    @Test func aMovieHasAllOfItAndOnePageOfManyHasNoEnd() async throws {
        let board = story("The Hill", [page("One", "A hill."), page("Two", "The same hill.")])
        func long(_ pages: [BoardPage], _ order: MovieOrder) async throws -> (Double, Int) {
            let url = FileManager.default.temporaryDirectory.appending(path: "movie-\(UUID().uuidString).mp4")
            defer { try? FileManager.default.removeItem(at: url) }
            try await Movie.make(board, pages, order, to: url, isLive: false, clip: { _ in nil }, photo: { _ in nil }) { _ in }
            let movie = AVURLAsset(url: url)
            return (try await movie.load(.duration).seconds, try await movie.loadTracks(withMediaType: .audio).count)
        }
        var order = MovieOrder(lines: 480)
        let whole = try await long(board.pages, order), one = try await long([board.pages[0]], order)
        order.hasCards = false
        let plain = try await long(board.pages, order)
        (order.hasMusic, order.hasSubtitles) = (true, true)
        let rich = try await long([board.pages[0]], order)
        #expect(abs(whole.0 - plain.0 - 5) < 0.15 && abs(one.0 - 3.5) < 0.1 && whole.1 == 0 && rich.1 == 1, "\(whole) \(one) \(plain) \(rich)")
    }
    @Test func theLivingPageHasItsTextsAndItsMusic() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "movie-\(UUID().uuidString).html"), board = story("The Hill", [page("One", "A </script> hill.")])
        defer { try? FileManager.default.removeItem(at: url) }
        try await Movie.make(board, board.pages, MovieOrder(kind: .page, lines: 480, hasSubtitles: true, hasMusic: true), to: url, isLive: false, clip: { _ in nil }, photo: { _ in nil }) { _ in }
        let html = try String(contentsOf: url, encoding: .utf8), from = try #require(html.range(of: #"type="application/json">"#)?.upperBound), to = try #require(html[from...].range(of: "</script>")?.lowerBound)
        let data = try #require(try JSONSerialization.jsonObject(with: Data(html[from..<to].utf8)) as? [String: Any]), pages = try #require(data["pages"] as? [[String: Any]])
        #expect(pages.count == 3 && pages[0]["card"] as? Bool == true && data["said"] as? Bool == true && (data["music"] as? String)?.hasPrefix("data:audio/mp4") == true)
        #expect((pages[1]["said"] as? [[Any]])?.first?.last as? String == "A </script> hill." && pages[1]["voice"] == nil && pages[1]["at"] as? Double == 2.6)
    }
}

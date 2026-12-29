import AVFoundation
import ImageIO
import SpriteKit
import SwiftUI
import Testing

private typealias K = BoardKit

@Suite(.serialized) struct MovieTests {
    /// Two pages, on the second one a box walks to the right; every sentence is a tone of one second.
    private var story: Board {
        var a = BoardPage(title: "One"), b = BoardPage(title: "Two")
        a.steps = [K.step(1, "hill", [K.box(0, 400, 1000, 625, .green, solid: true)])]
        a.steps[0].say = "A hill."
        b.steps = [K.step(2, "fox", [K.box(50, 300, 200, 560, .orange, solid: true)]), Step(id: 3, say: "Off it goes.")]
        b.play([Deed(verb: .slide, who: [2], at: 0, lasts: 2, to: CGPoint(x: 0.8, y: 0.56))])
        var board = Board()
        (board.pages, board.title) = ([a, b], "A <b>story</b> & more")
        return board
    }
    private let tone: (String) -> [Float]? = { _ in (0..<24_000).map { sin(Float($0) * 0.06) * 0.4 } }
    private func made(_ kind: MovieOrder.Kind, _ board: Board, one: Bool = false, voice: Bool = true) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "movie-\(UUID().uuidString).\(kind.type.preferredFilenameExtension!)")
        try await Movie.make(board, one ? [board.pages[1]] : board.pages, MovieOrder(kind: kind, hasCards: false), to: url, isLive: true, clip: voice ? tone : { _ in nil }, photo: { _ in nil }) { _ in }
        return url
    }
    private func middle(_ i: CGImage) -> Double? {
        // Where the orange box is, from left to right.
        let rep = NSBitmapImageRep(cgImage: i), y = Int(Double(i.height) * 0.72), xs = stride(from: 0, to: i.width, by: 4).filter { x in guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }; return c.redComponent - c.blueComponent > 0.12 && c.redComponent > c.greenComponent + 0.05 }
        return xs.isEmpty ? nil : Double(xs.reduce(0, +)) / Double(xs.count) / Double(i.width)
    }

    @Test func theSizeIsWhatWasAskedFor() {
        #expect(MovieOrder(kind: .movie, lines: 480).size == CGSize(width: 768, height: 480) && MovieOrder.sizes.contains(MovieOrder().lines))
        #expect(MovieOrder(kind: .movie).size == CGSize(width: 1152, height: 720) && MovieOrder(kind: .page, lines: 1080).size == CGSize(width: 1728, height: 1080) && MovieOrder(kind: .gif, lines: 1080).size == CGSize(width: 480, height: 300))
    }
    @Test func whatHappensWaitsForWhatIsTold() {
        let reels = story.pages.map { Reel($0, clip: tone) }
        #expect(reels[0].voice.count == 1 && reels[1].voice.count == 1 && reels[1].voice[0].at > reels[1].filmAt && reels[1].lasts > reels[1].filmAt + 2)
        var both = story.pages[1]
        both.steps[0].say = "Here is a fox."
        let reel = Reel(both, clip: tone)
        #expect(reel.voice.count == 2 && reel.voice[0].at + 1 < reel.filmAt && reel.voice[1].at >= reel.filmAt)
    }
    @Test func aMovieHasPictureVoiceAndMovement() async throws {
        let url = try await made(.movie, story), movie = AVURLAsset(url: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let picture = try #require(try await movie.loadTracks(withMediaType: .video).first), sound = try await movie.loadTracks(withMediaType: .audio), reels = story.pages.map { Reel($0, clip: tone) }, long = try await movie.load(.duration).seconds
        #expect(try await picture.load(.naturalSize) == CGSize(width: 1152, height: 720) && sound.count == 1)
        #expect(abs(long - reels[0].lasts - reels[1].lasts) < 0.15)
        let take = AVAssetImageGenerator(asset: movie)
        (take.requestedTimeToleranceBefore, take.requestedTimeToleranceAfter) = (.zero, .zero)
        var at: [Double] = []
        for t in [reels[1].filmAt, reels[1].filmAt + 1, reels[1].lasts - 0.2] { at.append(try #require(middle(try await take.image(at: CMTime(seconds: reels[0].lasts + max(0.5, t), preferredTimescale: 600)).image))) }
        // Not once more a movie that stands still, or a corner of one.
        #expect(at[0] < 0.2 && at[1] > at[0] + 0.15 && at[2] > 0.72, "\(at)")
    }
    @Test func withoutAVoiceThereIsNoSoundTrack() async throws {
        let url = try await made(.movie, story, one: true, voice: false)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try await AVURLAsset(url: url).loadTracks(withMediaType: .audio).isEmpty)
    }
    @Test func hevcIsMarkedAsAppleWantsIt() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "movie-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: url) }
        try await Movie.make(story, story.pages, MovieOrder(lines: 480, isHEVC: true), to: url, isLive: true, clip: tone, photo: { _ in nil }) { _ in }
        let movie = AVURLAsset(url: url), picture = try #require(try await movie.loadTracks(withMediaType: .video).first), form = try #require(try await picture.load(.formatDescriptions).first)
        // "hvc1": with the other mark, "hev1", an iPhone plays only the sound.
        #expect(CMFormatDescriptionGetMediaSubType(form) == 0x6876_6331, "hvc1")
        let sound = try await movie.loadTracks(withMediaType: .audio), plays = try await movie.load(.isPlayable)
        #expect(sound.count == 1 && plays)
    }
    @Test func aGifRepeatsAndMoves() async throws {
        let url = try await made(.gif, story, one: true)
        defer { try? FileManager.default.removeItem(at: url) }
        let g = try #require(CGImageSourceCreateWithURL(url as CFURL, nil)), n = CGImageSourceGetCount(g)
        let all = CGImageSourceCopyProperties(g, nil) as? [CFString: Any], loops = (all?[kCGImagePropertyGIFDictionary] as? [CFString: Any])?[kCGImagePropertyGIFLoopCount] as? Int
        #expect(n > 15 && loops == 0)
        let a = try #require(CGImageSourceCreateImageAtIndex(g, 0, nil)), z = try #require(CGImageSourceCreateImageAtIndex(g, n - 1, nil))
        #expect(a.width == 480 && middle(a)! < 0.2 && middle(z)! > 0.7)
    }
    @Test func aLivingPageHoldsAllItNeeds() async throws {
        let url = try await made(.page, story)
        defer { try? FileManager.default.removeItem(at: url) }
        let html = try String(contentsOf: url, encoding: .utf8)
        #expect(html.contains("<title>A &lt;b>story&lt;/b> &amp; more</title>") && !html.contains("{{") && !html.contains("http://") && !html.contains("https://"))
        let from = try #require(html.range(of: #"type="application/json">"#)?.upperBound), to = try #require(html[from...].range(of: "</script>")?.lowerBound)
        let data = try #require(try JSONSerialization.jsonObject(with: Data(html[from..<to].utf8)) as? [String: Any]), pages = try #require(data["pages"] as? [[String: Any]])
        #expect(pages.count == 2 && pages.allSatisfy { ($0["voice"] as? String)?.hasPrefix("data:audio/mp4") == true && ($0["under"] as? String)?.hasPrefix("data:image/") == true })
        // Its place is written down only where it changes.
        let fox = try #require((pages[1]["parts"] as? [[String: Any]])?.first?["t"] as? [Any])
        #expect(fox.count == 9 && fox[0] is NSNumber && (fox[4] as? [Double]).map { $0.last! - $0[0] > 300 } == true)
        #expect(html.utf8.count < 400_000)
    }
    /// A photo has no transparency, and is seen in a browser.
    @Test func aPhotoIsSeenInALivingPage() throws {
        let plain = try #require(CGContext(data: nil, width: 320, height: 180, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        plain.setFillColor(CGColor(srgbRed: 0.4, green: 0.7, blue: 0.9, alpha: 1)); plain.fill(CGRect(x: 0, y: 0, width: 320, height: 180))
        let whole = try #require(plain.makeImage()), text = try #require(LivingPage.packed(whole, isOpaque: false)), data = try #require(Data(base64Encoded: String(text.split(separator: ",")[1]))), back = try #require(Picture.image(from: data))
        var dot = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &dot, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(back, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        #expect(dot[3] > 250 && dot[2] > 150)
    }
    @Test func whatIsStoppedLeavesNothing() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "movie-\(UUID().uuidString)"), url = folder.appending(path: "a.mp4"), board = story
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let task = Task { try await Movie.make(board, board.pages, MovieOrder(), to: url, isLive: true, clip: { _ in nil }, photo: { _ in nil }) { _ in } }
        try await Task.sleep(for: .milliseconds(60))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }
    @Test func aRoundEndsWhereItBegan() {
        // All that moves by itself fits into one round, or a page that is played for ever would jump.
        let box = CGRect(x: 0.2, y: 0.2, width: 0.2, height: 0.3)
        for a in Alive.allCases { for t in [0.3, 4.1, 11.7] {
            let p = a.pose(t, box, seed: 0.3), q = a.pose(t + Alive.round, box, seed: 0.3), turn = (q.turn - p.turn) / (2 * .pi)
            #expect(hypot(p.by.x - q.by.x, p.by.y - q.by.y) < 1e-6 && abs(p.high - q.high) < 1e-6 && abs(p.alpha - q.alpha) < 1e-6 && abs(turn - turn.rounded()) < 1e-6, "\(a)")
            let b = a.bend(0.4, 0.7, t, seed: 0.3, isHung: true), c = a.bend(0.4, 0.7, t + Alive.round, seed: 0.3, isHung: true)
            #expect(hypot(b.x - c.x, b.y - c.y) < 1e-6, "\(a)")
            #expect(abs(sin((Alive.gust(t, 0.3) - Alive.gust(t + Alive.round, 0.3)) * .pi)) < 1e-6 && abs(sin((Alive.fallen(t, 0.3, high: 0.4) - Alive.fallen(t + Alive.round, 0.3, high: 0.4)) * .pi)) < 1e-6)
        } }
    }
}

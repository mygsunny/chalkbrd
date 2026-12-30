import AVFoundation
import AppKit
import ImageIO
import Metal
import SpriteKit
import SwiftUI
import UniformTypeIdentifiers
import VideoToolbox

/// Takes the movement out of the app: as a movie with its voice, as a small picture that moves, or as a page that lives in any browser.
struct MovieOrder: Equatable {
    enum Kind: String, CaseIterable, Identifiable {
        case movie, gif, page
        var id: String { rawValue }
        var title: String { switch self { case .movie: "Movie (MP4)"; case .gif: "Small moving picture (GIF)"; case .page: "Living page for the browser (HTML)" } }
        var note: String {
            switch self {
            case .movie: "Sharp, with the voice. Plays almost everywhere."
            case .gif: "Repeats by itself in chats. Small and without a voice, up to eight seconds."
            case .page: "One small file that moves for as long as it is open, as Flash did."
            }
        }
        var type: UTType { switch self { case .movie: .mpeg4Movie; case .gif: .gif; case .page: .html } }
    }
    var kind = Kind.movie, isWhole = true
    /// Lines from top to bottom.
    var lines = 720
    /// HEVC: a smaller file for newer devices. Otherwise H.264, which plays almost everywhere.
    var isHEVC = false
    /// A title before the story and "The End" after it; what is said as text; music under it. A GIF has none of them.
    var hasCards = true, hasSubtitles = false, hasMusic = false
    static let sizes = [480, 720, 1080]
    /// Even numbers, as movies need them.
    var size: CGSize { let h = kind == .gif ? 300 : lines; return CGSize(width: Double(Int((Double(h) / Pad.height / 2).rounded()) * 2), height: Double(h)) }
}

/// What is seen and heard of one page, and when.
struct Reel {
    var page: BoardPage
    /// The sentences with the moment each begins, in seconds of this page. One that was never read aloud is silence, where it can be read.
    var voice: [(at: Double, sound: [Float], text: String, who: Int?)] = []
    /// It is no page of the story but its title or its end.
    var card: MovieCard?
    var filmAt = 0.6, lasts = 3.5
    nonisolated static let rate = FastVoice.sampleRate
    static let pause = 0.3

    /// First what is there is told, then what happens on it happens, with its own sentence.
    init(_ page: BoardPage, isRead: Bool = false, clip: (String) -> [Float]?) {
        self.page = page
        let brought = Set(page.film?.acts.flatMap { $0.verb.brings ? $0.who : [] } ?? []), happens = { (s: Step) in page.film != nil && (s.sketch.isEmpty || brought.contains(s.id)) }
        var t = 0.35
        func say(_ steps: [Step]) { for s in steps where !s.say.isEmpty { if let said = clip(Narrator.Line(s.say).text) ?? (isRead ? Self.silence(s.say) : nil) { let sound = Loudness.pitched(said, page.cents(s)); voice.append((t, sound, s.say, s.by)); t += Double(sound.count) / Self.rate + Self.pause } } }
        say(page.steps.filter { !happens($0) })
        filmAt = max(0.6, t)
        t = filmAt + 0.1
        say(page.steps.filter(happens))
        lasts = max(voice.isEmpty ? 0 : t + 0.5, page.film.map { filmAt + $0.lasts + 1.4 } ?? 0, page.isAlive ? 6 : 3.5)
    }
    /// Whose mouth is open at a moment.
    func speaking(_ t: Double) -> (who: Int, level: Double)? { voice.last { $0.at <= t && t < $0.at + Double($0.sound.count) / Self.rate }.flatMap { v in v.who.map { ($0, Loudness.level(v.sound, at: t - v.at)) } } }
    init(_ card: MovieCard, over page: BoardPage) { (self.card, self.page, lasts) = (card, page, card.lasts) }
    /// A living page stays for a moment before it turns.
    var rests: Double { card == nil ? 0.8 : 0 }
    /// As long as one needs to read it.
    private static func silence(_ text: String) -> [Float] { [Float](repeating: 0, count: Int((0.8 + Double(text.count) / (Handwriting.hasChinese(text) ? 5 : 16)) * rate)) }
    var isHeard: Bool { voice.contains { $0.sound.contains { $0 != 0 } } }
}

@MainActor enum Movie {
    struct Failure: LocalizedError { var errorDescription: String? { "The movie could not be made." } }
    static let fade = 0.45
    #if DEBUG
    static let quality = Double(ProcessInfo.processInfo.environment["CHALK_Q"] ?? "") ?? 0.62
    #else
    static let quality = 0.62
    #endif

    /// `done` goes from 0 to 1. Cancelled, nothing is left behind.
    static func make(_ board: Board, _ pages: [BoardPage], _ order: MovieOrder, to url: URL, isLive: Bool, clip: (String) -> [Float]?, photo: @escaping (UUID) -> NSImage?, done: @escaping (Double) -> Void) async throws {
        let isGif = order.kind == .gif, seen = pages.filter(\.isSeen)
        var reels = seen.map { Reel($0, isRead: order.hasSubtitles && !isGif, clip: isGif ? { _ in nil } : clip) }
        guard let first = seen.first, let last = seen.last else { throw Failure() }
        // One page of many is not the whole story.
        if order.hasCards, !isGif, seen.count == board.pages.count(where: \.isSeen) {
            if let title = MovieCard.title(board) { reels.insert(Reel(title, over: first.beforeFilm ?? first), at: 0) }
            reels.append(Reel(.end(board), over: last))
        }
        let temporary = url.deletingLastPathComponent().appending(path: ".\(UUID().uuidString).\(url.pathExtension)")
        defer { try? FileManager.default.removeItem(at: temporary) }
        switch order.kind {
        case .movie: try await film(reels, board, order, to: temporary, isLive: isLive, photo: photo, done: done)
        case .gif: try await gif(reels[0], board.style, order.size, to: temporary, isLive: isLive, photo: photo, done: done)
        case .page: try await LivingPage.write(reels, board, order, to: temporary, isLive: isLive, photo: photo, done: done)
        }
        try Task.checkCancellation()
        _ = try FileManager.default.replaceItemAt(url, withItemAt: temporary)
    }

    /// The page as a stage with its paper and its title, for one moment after the other.
    static func stage(_ reel: Reel, _ style: DrawingStyle, _ size: CGSize, isLive: Bool, photo: @escaping (UUID) -> NSImage?) async throws -> StageScene {
        if let card = reel.card {
            let scene = StageScene(size: size)
            scene.isMovie = true
            guard let ground = card.ground(reel.page, style, size, photo: photo) else { throw Failure() }
            _ = scene.lay(ground, at: -100)
            for (i, line) in card.lines(reel.page, style, size).enumerated() { scene.lay(line, at: Double(i)).name = "line" }
            return scene
        }
        guard let scene = await StageScene.make(reel.page, film: reel.page.film, isLive: isLive, style: style, width: size.width, scale: 1, always: true, photo: photo) else { try Task.checkCancellation(); throw Failure() }
        let (under, over) = layers(reel.page, style, size)
        scene.size = size
        if let under { _ = scene.lay(under, at: -100) }
        if let over { _ = scene.lay(over, at: 1000) }
        (scene.filmAt, scene.isMovie, scene.speaking) = (reel.filmAt, true, { reel.speaking($0) })
        return scene
    }
    static func layers(_ page: BoardPage, _ style: DrawingStyle, _ size: CGSize) -> (under: CGImage?, over: CGImage?) {
        let k = size.width / Pad.wide, paper = style.paper ?? page.paper
        func picture(_ v: some View) -> CGImage? { let r = ImageRenderer(content: v.frame(width: size.width, height: size.height, alignment: .topLeading).clipped().environment(\.colorScheme, .light)); r.scale = 1; return r.cgImage }
        return (picture(ZStack(alignment: .topLeading) { PaperView(paper: paper, style: style, k: k); if let tiles = page.tiles { TileGrounds(tiles: tiles, paper: paper, k: k) } }),
                picture(ZStack(alignment: .topLeading) {
                    if page.isStoryboard { TileFrames(page: page, paper: paper, style: style, k: k) }
                    ArtFinish(style: style, k: k)
                    if page.ink != nil { InkLines(lines: (page.beforeFilm ?? page).inkOnTop, paper: style.ground(paper), width: size.width) }
                    PageTitle(text: page.painted == nil ? page.title : "", paper: paper, k: k, art: style.art, isStill: true)
                }))
    }

    // MARK: A movie

    private static func film(_ reels: [Reel], _ board: Board, _ order: MovieOrder, to url: URL, isLive: Bool, photo: @escaping (UUID) -> NSImage?, done: (Double) -> Void) async throws {
        let style = board.style, size = order.size, isHEVC = order.isHEVC, camera = try Camera(size), writer = try AVAssetWriter(outputURL: url, fileType: .mp4), fps: Int32 = 30, all = reels.reduce(0) { $0 + $1.lasts }
        let picture = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: isHEVC ? AVVideoCodecType.hevc : .h264, AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height),
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [kVTCompressionPropertyKey_Quality as String: quality, AVVideoProfileLevelKey: isHEVC ? kVTProfileLevel_HEVC_Main_AutoLevel as String : AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalDurationKey: 4]])
        let feed = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: picture, sourcePixelBufferAttributes: nil)
        writer.add(picture)
        // The voice and the music, laid out over the whole length. Without them there is no track.
        var talk = Talk(await Self.sound(reels, music: order.hasMusic ? board.id.uuidString : nil))
        var sound: AVAssetWriterInput?
        if !talk.isEmpty {
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: Reel.rate, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 56_000])
            writer.add(input)
            sound = input
        }
        writer.shouldOptimizeForNetworkUse = true
        guard writer.startWriting() else { throw writer.error ?? Failure() }
        writer.startSession(atSourceTime: .zero)
        var isWhole = false
        defer { if !isWhole { writer.cancelWriting() } }
        var frame = 0, before = 0.0, last: CGImage?
        for (n, reel) in reels.enumerated() {
            let scene = try await stage(reel, style, size, isLive: isLive, photo: photo), veil = last.map { scene.lay($0, at: 2000) }
            let count = Int((reel.lasts * Double(fps)).rounded()), lines = scene["line"], rate = style.moving.rate
            let said: [(Subtitle, SKSpriteNode)] = !order.hasSubtitles ? [] : Subtitle.all(reel).compactMap { s in
                s.picture(size).map { image in
                    let node = scene.lay(image, at: 1500)
                    (node.size, node.position.y) = (CGSize(width: image.width, height: image.height), size.height * 0.035 + CGFloat(image.height) / 2)
                    return (s, node)
                }
            }
            for i in 0..<count {
                try Task.checkCancellation()
                while !picture.isReadyForMoreMediaData { try talk.feed(sound, upTo: .infinity); try await Task.sleep(for: .milliseconds(3)); if writer.status == .failed { throw writer.error ?? Failure() } }
                let t = Double(i) / Double(fps)
                for (k, l) in lines.enumerated() { let p = MovieCard.seen(k, at: t, rate: rate); l.alpha = style.moving.isSharp ? p.rounded() : p; l.position.y = size.height * (0.5 - MovieCard.below(style.moving.isSharp ? p.rounded() : p)) }
                for (s, node) in said { node.isHidden = !(s.from..<s.to).contains(t) }
                veil?.alpha = max(0, 1 - Choreography.ease(t / fade))
                guard let buffer = camera.shoot(scene, at: t), feed.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps)) else { throw writer.error ?? Failure() }
                frame += 1
                try talk.feed(sound, upTo: before + t + 1)
                if i == count - 1, n < reels.count - 1 { last = camera.picture(buffer) }
                if i % 6 == 0 { done((before + t) / all); await Task.yield() }
            }
            before += reel.lasts
        }
        picture.markAsFinished()
        while try !talk.feed(sound, upTo: .infinity) { try await Task.sleep(for: .milliseconds(3)); if writer.status == .failed { throw writer.error ?? Failure() } }
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure() }
        isWhole = true
        done(1)
    }
    /// All sentences as one long sound, handed over in small pieces as the writer takes them.
    private struct Talk {
        private var samples: [Float] = [], at = 0, isDone = false, format: CMAudioFormatDescription?
        var isEmpty: Bool { samples.isEmpty }
        init(_ sound: [Float]) {
            samples = sound
            var form = AudioStreamBasicDescription(mSampleRate: Reel.rate, mFormatID: kAudioFormatLinearPCM, mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 1, mBitsPerChannel: 32, mReserved: 0)
            CMAudioFormatDescriptionCreate(allocator: nil, asbd: &form, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &format)
        }
        /// Whether all of it is given.
        @discardableResult mutating func feed(_ input: AVAssetWriterInput?, upTo time: Double) throws -> Bool {
            guard let input, let format, !isDone else { return true }
            while at < samples.count, Double(at) / Reel.rate < time, input.isReadyForMoreMediaData {
                let n = min(4800, samples.count - at)
                var block: CMBlockBuffer?, out: CMSampleBuffer?
                CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: n * 4, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: n * 4, flags: 0, blockBufferOut: &block)
                guard let block else { throw Failure() }
                _ = samples[at..<at + n].withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: n * 4) }
                CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: n, presentationTimeStamp: CMTime(value: CMTimeValue(at), timescale: CMTimeScale(Reel.rate)), packetDescriptions: nil, sampleBufferOut: &out)
                guard let out, input.append(out) else { throw Failure() }
                at += n
            }
            // Said at once: the pictures would wait for more sound for ever.
            if at >= samples.count { input.markAsFinished(); isDone = true }
            return isDone
        }
    }
    static func sound(_ reels: [Reel], music seed: String? = nil) async -> [Float] {
        guard seed != nil || reels.contains(where: \.isHeard) else { return [] }
        var voice = [Float](repeating: 0, count: Int(reels.reduce(0) { $0 + $1.lasts } * Reel.rate)), before = 0.0, spoken: [(from: Double, to: Double)] = []
        for r in reels {
            for v in r.voice {
                let from = Int((before + v.at) * Reel.rate)
                for (i, x) in v.sound.enumerated() where from + i < voice.count { voice[from + i] = x }
                if v.sound.contains(where: { $0 != 0 }) { spoken.append((before + v.at, before + v.at + Double(v.sound.count) / Reel.rate)) }
            }
            before += r.lasts
        }
        guard let seed else { return voice }
        let scenes = reels.map { (lasts: $0.lasts, mood: $0.page.mood) }, said = voice, times = spoken
        let loud = Music.loud(below: reels.flatMap(\.voice).map(\.sound))
        return await Task.detached { Music.under(said, spoken: times, scenes, seed: seed, loud: loud, rate: Reel.rate) }.value
    }

    // MARK: A small moving picture

    static let longestGif = 8.0
    private static func gif(_ reel: Reel, _ style: DrawingStyle, _ size: CGSize, to url: URL, isLive: Bool, photo: @escaping (UUID) -> NSImage?, done: (Double) -> Void) async throws {
        let camera = try Camera(size), scene = try await stage(reel, style, size, isLive: isLive, photo: photo), each = 0.08
        let from = max(0, reel.filmAt - 0.5), long = min(longestGif, reel.lasts - from), count = Int(long / each)
        var shots: [(image: CGImage, lasts: Double)] = [], before: Data?
        for i in 0..<count {
            try Task.checkCancellation()
            guard let buffer = camera.shoot(scene, at: from + Double(i) * each), let image = camera.picture(buffer) else { throw Failure() }
            // A picture that is the same as the one before is that one for longer: clay stands still between two moves.
            let bytes = image.dataProvider?.data as Data?
            if bytes != nil, bytes == before { shots[shots.count - 1].lasts += each } else { shots.append((image, each)); before = bytes }
            if i % 5 == 0 { done(Double(i) / Double(count) * 0.7); await Task.yield() }
        }
        // The last one stays for a moment before it begins again.
        if reel.page.film != nil, !shots.isEmpty { shots[shots.count - 1].lasts += 0.9 }
        let kept = shots
        try await Task.detached {
            guard let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, kept.count, nil) else { throw Failure() }
            CGImageDestinationSetProperties(out, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            for s in kept { CGImageDestinationAddImage(out, s.image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: s.lasts, kCGImagePropertyGIFUnclampedDelayTime: s.lasts]] as CFDictionary) }
            guard CGImageDestinationFinalize(out) else { throw Failure() }
        }.value
        done(1)
    }
}

/// Takes pictures of a stage without a window.
@MainActor final class Camera {
    private let device: any MTLDevice, queue: any MTLCommandQueue, renderer: SKRenderer, size: CGSize, depth: any MTLTexture
    private var cache: CVMetalTextureCache?, pool: CVPixelBufferPool?
    init(_ size: CGSize) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw Movie.Failure() }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float_stencil8, width: Int(size.width), height: Int(size.height), mipmapped: false)
        (d.usage, d.storageMode) = (.renderTarget, .private)
        guard let depth = device.makeTexture(descriptor: d) else { throw Movie.Failure() }
        (self.device, self.queue, self.size, self.depth, renderer) = (device, queue, size, depth, SKRenderer(device: device))
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        CVPixelBufferPoolCreate(nil, nil, [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey: Int(size.width), kCVPixelBufferHeightKey: Int(size.height), kCVPixelBufferMetalCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &pool)
        guard cache != nil, pool != nil else { throw Movie.Failure() }
    }
    func shoot(_ scene: StageScene, at t: Double) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?, held: CVMetalTexture?
        guard let pool, let cache, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer,
              CVMetalTextureCacheCreateTextureFromImage(nil, cache, buffer, nil, .bgra8Unorm, Int(size.width), Int(size.height), 0, &held) == kCVReturnSuccess, let texture = held.flatMap(CVMetalTextureGetTexture), let commands = queue.makeCommandBuffer() else { return nil }
        CVBufferSetAttachment(buffer, kCVImageBufferCGColorSpaceKey, CGColorSpace(name: CGColorSpace.sRGB)!, .shouldPropagate)
        let pass = MTLRenderPassDescriptor()
        (pass.colorAttachments[0].texture, pass.colorAttachments[0].loadAction, pass.colorAttachments[0].storeAction, pass.colorAttachments[0].clearColor) = (texture, .clear, .store, MTLClearColor(red: 1, green: 1, blue: 1, alpha: 1))
        (pass.depthAttachment.texture, pass.stencilAttachment.texture) = (depth, depth)
        (pass.depthAttachment.loadAction, pass.stencilAttachment.loadAction, pass.depthAttachment.clearDepth) = (.clear, .clear, 1)
        if renderer.scene !== scene { renderer.scene = scene; renderer.ignoresSiblingOrder = true }
        // First the scene is made ready for this moment, or it would be the one before it.
        scene.size = CGSize(width: size.width, height: size.height)
        scene.turn(to: t)
        renderer.update(atTime: t)
        renderer.render(withViewport: CGRect(origin: .zero, size: size), commandBuffer: commands, renderPassDescriptor: pass)
        commands.commit()
        commands.waitUntilCompleted()
        return commands.error == nil ? buffer : nil
    }
    func picture(_ buffer: CVPixelBuffer) -> CGImage? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        return CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: w, height: h, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.makeImage()
    }
}

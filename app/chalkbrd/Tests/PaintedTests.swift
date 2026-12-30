import AppKit
import CoreGraphics
import Foundation
import ImageIO
@testable import ProviderKit
import Synchronization
import Testing
import UniformTypeIdentifiers

/// Paints a plain picture for everything, and thinks out two scenes.
final class Brushes: GenerationProvider {
    let displayName = "Brushes", signOutWarning: String? = nil, asked = Mutex<[String]>([]), now = Mutex((running: 0, most: 0)), picture: Data
    /// Another answer than the plain one, a picture or words.
    let own: @Sendable (GenerationRequest) -> GenerationEvent?
    init(_ picture: Data, own: @escaping @Sendable (GenerationRequest) -> GenerationEvent? = { _ in nil }) { (self.picture, self.own) = (picture, own) }
    func connect() async throws {}
    func state() async -> ConnectionState { .connected(version: "1") }
    func updates() async -> AsyncStream<ProviderUpdate> { AsyncStream { $0.finish() } }
    func account() async throws -> AccountState { .signedIn(plan: "pro") }
    func models() async throws -> [ProviderModel] { [ProviderModel(id: "m", name: "M", summary: "", efforts: [.init(id: "medium", name: "", summary: "")], defaultEffort: "medium", tiers: [], isDefault: true)] }
    func usageLimits() async throws -> UsageLimits { UsageLimits(included: true, limits: []) }
    func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { throw ProviderError(.signInFailed) }
    func waitForSignIn(_ id: String) async throws -> AccountState { .signedIn(plan: "pro") }
    func cancelSignIn(_ id: String) async {}
    func cancel(_ id: GenerationRequest.ID) async {}
    func release(threadID: String) async {}
    func restart() async throws {}
    func shutdown() async {}
    func diagnostics() async -> String { "" }
    static let plan = #"{"title":"A Spring Day","topic":"Stories","pages":[{"title":"The Lake","picture":"She stands at the lake.","says":[{"text":"The lake was quiet.","by":"teller","voice":"normal"}],"weather":"petals"},{"title":"The Beach","picture":"She sits on the beach.","says":[{"text":"How lucky I am!","by":"the girl with braids","voice":"high"}],"weather":"none"}]}"#
    func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        asked.withLock { $0.append(request.input) }
        return AsyncThrowingStream { out in
            let task = Task {
                if request.baseInstructions == PaintedPrompt.painter {
                    self.now.withLock { $0.running += 1; $0.most = max($0.most, $0.running) }
                    try? await Task.sleep(for: .milliseconds(20))
                    self.now.withLock { $0.running -= 1 }
                    out.yield(self.own(request) ?? .picture(self.picture))
                } else { out.yield(self.own(request) ?? .delta(Self.plan)) }
                out.yield(.finished(.init(text: "done", threadID: "t", model: "m", usage: nil))); out.finish()
            }
            out.onTermination = { _ in task.cancel() }
        }
    }
}

@Suite struct PaintedTests {
    private func plain(_ w: Int = 320, _ h: Int = 180) throws -> CGImage {
        let c = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        c.setFillColor(CGColor(srgbRed: 0.4, green: 0.7, blue: 0.9, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        return try #require(c.makeImage())
    }
    @Test func aPaintedPictureCoversThePage() {
        for (w, h) in [(1672.0, 941.0), (1024, 1024), (1000, 625)] { let b = Painted.place(width: w, height: h); #expect(b.minX <= 0.0001 && b.minY <= 0.0001 && b.maxX >= 0.9999 && b.maxY >= Pad.height - 0.0001 && abs(b.width / b.height - w / h) < 0.001) }
    }
    @Test func thePlanIsRead() throws {
        let p = try #require(PaintedPrompt.read(Brushes.plan))
        #expect(p.title == "A Spring Day" && p.scenes.count == 2 && p.scenes[0].weather == .petals && p.scenes[0].says[0].voice == nil && p.scenes[1].says[0].voice == .high && p.scenes[1].says[0].who == "the girl with braids" && p.scenes[0].says[0].who.isEmpty)
        #expect(PaintedPrompt.read("{}") == nil && PaintedPrompt.read(#"{"pages":[{"title":"x"}]}"#) == nil)
        #expect((try? JSONSerialization.jsonObject(with: Data(PaintedPrompt.schema.utf8))) != nil)
    }
    @Test func howItIsPaintedIsHeard() {
        #expect(Words.look("turn this photo into anime") == .some(.soft) && Words.look("make a bright anime of it") == .some(.film) && Words.look("make it a classic TV anime") == .some(.series) && Words.look("copy the art style and let them sit") == .some(nil) && Words.look("make them all sit down") == nil)
        #expect(!DrawingStyle.arts.contains(.painted) && DrawingStyle.arts.contains(.anime) && DrawingStyle.arts.contains(.chibi) && !DrawingStyle.painted.turns(into: .anime))
    }
    /// The face never bends; the hair moves a little, and after a round all is where it was.
    @Test func onlyTheHairMoves() {
        let f = CGRect(x: 0.4, y: 0.2, width: 0.2, height: 0.25)
        var most = 0.0
        for i in 0..<480 { let t = Double(i) / 20
            let face = PaintedLayers.breath(f.midX + 0.02, f.midY - 0.03, t, face: f), hair = PaintedLayers.breath(f.minX - 0.08, f.minY - 0.02, t, face: f)
            #expect(hypot(face.x, face.y) < 0.0005 && hypot(hair.x, hair.y) < 0.01)
            most = max(most, hypot(hair.x, hair.y))
        }
        let a = PaintedLayers.breath(0.2, 0.1, 0.7, face: f), b = PaintedLayers.breath(0.2, 0.1, 0.7 + PaintedLayers.round, face: f)
        #expect(most > 0.002 && abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9)
    }
    /// A drawn head with two eyes and a mouth, a little moved in the second picture, where its eyes are closed: also an animal, which the Mac knows no face of.
    private func head(eyes: Bool, dx: CGFloat = 0, dy: CGFloat = 0, twoHeads: Bool = false) throws -> CGImage {
        let c = try #require(CGContext(data: nil, width: 640, height: 400, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        c.translateBy(x: 0, y: 400); c.scaleBy(x: 1, y: -1)
        c.setFillColor(CGColor(srgbRed: 0.5, green: 0.7, blue: 0.5, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 640, height: 400))
        for x in twoHeads ? [160.0, 460] : [160] {
            c.setFillColor(CGColor(srgbRed: 0.9, green: 0.65, blue: 0.3, alpha: 1)); c.fillEllipse(in: CGRect(x: x - 80 + dx, y: 110 + dy, width: 160, height: 170))
            c.setFillColor(CGColor(srgbRed: 0.5, green: 0.3, blue: 0.1, alpha: 1)); for e in [-90.0, 50] { c.fill(CGRect(x: x + e + dx, y: 90 + dy, width: 40, height: 60)) }; c.fillEllipse(in: CGRect(x: x - 12 + dx, y: 205 + dy, width: 24, height: 16))
            c.setFillColor(CGColor(gray: 0.05, alpha: 1)); for e in [-42.0, 18] { c.fillEllipse(in: CGRect(x: x + e + dx, y: eyes ? 160 + dy : 172 + dy, width: 24, height: eyes ? 26 : 3)) }
            c.fill(CGRect(x: x - 20 + dx, y: 240 + dy, width: 40, height: 4))
        }
        return try #require(c.makeImage())
    }
    private func being(_ x: Double) -> Being { Being(name: "dog", isPerson: false, head: CGRect(x: (x - 90) / 640, y: 90.0 / 400, width: 180.0 / 640, height: 195.0 / 400), eyes: [CGRect(x: (x - 44) / 640, y: 158.0 / 400, width: 28.0 / 640, height: 30.0 / 400), CGRect(x: (x + 16) / 640, y: 158.0 / 400, width: 28.0 / 640, height: 30.0 / 400)], mouth: nil) }
    @Test func everyFaceGetsItsOwnClosedEyes() async throws {
        let full = try head(eyes: true, twoHeads: true), shut = try head(eyes: false, dx: 5, dy: -4, twoHeads: true)
        for x in [160.0, 460] {
            let p = try #require(await Cutter.patch(.eyes, being(x), full, shut)), image = try #require(Cutter.image(p.png))
            // Over its own two eyes, and no larger than a part of the head.
            #expect(abs(p.box.midX * 640 - x) < 6 && p.box.midY * 400 > 162 && p.box.midY * 400 < 184 && p.box.width * 640 < 125 && p.box.height * 400 < 70)
            // In the middle of an eye there is now the colour of the head, not the black of the open one.
            var d = [UInt8](repeating: 0, count: image.width * image.height * 4)
            CGContext(data: &d, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let u = Int((x - 30) - p.box.minX * 640), v = Int(165 - p.box.minY * 400), k = (v * image.width + u) * 4
            #expect(d[k + 3] > 240 && d[k] > 180, "\(x) \(d[k]) \(d[k + 3])")
        }
        // Nothing has changed, or it is another picture: it is left as it is.
        #expect(await Cutter.patch(.eyes, being(160), full, full) == nil)
        #expect(await Cutter.patch(.eyes, being(160), full, try plain(640, 400)) == nil)
    }
    @Test func theFacesAreRead() {
        let all = PaintedPrompt.faces(#"{"beings":[{"name":"girl with braids","kind":"person","head":[100,100,300,350],"eyes":[[150,200,180,215],[220,200,250,215]],"mouth":[180,270,220,285],"says":[1]},{"name":"gray cat","kind":"animal","head":[400,300,500,400],"eyes":[[420,330,440,345],[900,10,920,20]],"mouth":[],"says":[]},{"name":"x","kind":"animal","head":[],"eyes":[],"mouth":[],"says":[]}]}"#, high: 625)
        #expect(all.map(\.name) == ["girl with braids", "gray cat"] && all[0].eyes.count == 2 && all[0].says == [1] && all[0].isPerson && !all[1].isPerson)
        // An eye far away from its head is none.
        #expect(all[1].eyes.count == 1 && all[1].mouth == nil && abs(all[0].head.maxY - 0.56) < 0.001)
        #expect((try? JSONSerialization.jsonObject(with: Data(PaintedPrompt.finderSchema.utf8))) != nil && PaintedPrompt.faces("{}", high: 625).isEmpty)
    }
    @Test func anOldPaintedPageStillBlinks() {
        var p = Painted(full: UUID(), box: CGRect(x: 0, y: 0, width: 1, height: 0.625))
        #expect(p.everyone.isEmpty)
        p.shut = .init(file: UUID(), box: CGRect(x: 0.4, y: 0.2, width: 0.1, height: 0.05))
        #expect(p.everyone.count == 1 && p.everyone[0].shut == p.shut)
    }
    /// Between two heads that are close to each other neither face moves.
    @Test func inAGroupNoFaceMoves() {
        let heads = [CGRect(x: 0.2, y: 0.2, width: 0.12, height: 0.16), CGRect(x: 0.34, y: 0.22, width: 0.12, height: 0.16)]
        for i in 0..<100 { for h in heads { let d = PaintedLayers.breath(h.midX + 0.03, h.midY + 0.02, Double(i) * 0.25, faces: heads); #expect(hypot(d.x, d.y) < 0.0004) } }
    }
    @Test func whereNobodyIsNothingIsCutOut() async throws { let i = try plain(); #expect(await Cutter.front(i, back: i) == nil) }
    @Test func aPhotoBecomesAPaintedStory() async throws {
        let image = try plain(), jpeg = try #require(Cutter.data(image, .jpeg)), provider = Brushes(jpeg), folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let c = BoardCenter(provider: provider, narrator: Narrator(voice: FakeVoice1()), store: BoardStore(folder))
        (c.painter, c.models, c.speaks, c.livesOn) = (Painter(provider), { try await provider.models() }, { false }, { true })
        c.bringToLife(image, jpeg, then: "she has a lovely day", as: .film)
        for _ in 0..<600 where c.isBusy || !c.pending.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        #expect(c.board.style == .painted && c.board.pages.count == 3 && c.board.title == "A Spring Day" && c.problem == nil)
        #expect(c.board.pages.allSatisfy { $0.painted != nil && $0.photos.count == 1 && $0.photos[0].isPage == true && $0.isSeen })
        let last = try #require(c.board.pages.last?.steps.first)
        #expect(last.by == last.id && c.board.pages[2].cents(last) == Timbre.high.cents && c.board.pages[1].steps.first?.by == nil)
        // All later pictures are painted after the first one, and never too many at once.
        #expect(c.board.likeness?.model == c.board.pages[0].painted?.full && provider.now.withLock { $0.most } <= Painter.most)
        let kept = try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(c.board))
        #expect(kept == c.board)
    }
    /// "A girl and her dog find a boat", said on an empty board of a look: nobody gave a photo, so who it is about is invented and painted first.
    @Test(arguments: [true, false]) func aPaintedBoardBeginsWithWordsAlone(isStory: Bool) async throws {
        let jpeg = try #require(Cutter.data(try plain(), .jpeg)), folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let first = #"{"title":"The Little Boat","topic":"Stories","page":"By the Lake","picture":"Nell, six, in a red coat, and an old gray dog.","more":\#(isStory),"says":[{"text":"It was very early.","by":"teller","voice":"normal"}],"weather":"dust"}"#
        let inventor = PaintedPrompt.inventor, provider = Brushes(jpeg) { $0.baseInstructions == inventor ? .delta(first) : nil }
        let c = BoardCenter(provider: provider, narrator: Narrator(voice: FakeVoice1()), store: BoardStore(folder))
        (c.painter, c.models, c.speaks, c.livesOn) = (Painter(provider), { try await provider.models() }, { false }, { true })
        c.beginPainted(.series)
        #expect(c.awaits == .series && c.board.isEmpty && c.board.style == .painted)
        c.ask("A girl and her dog find a boat")
        for _ in 0..<600 where c.isBusy || !c.pending.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        #expect(c.problem == nil && c.board.title == "The Little Boat" && c.board.pages.count == (isStory ? 3 : 1) && c.awaits == nil)
        #expect(c.board.pages[0].painted?.words?.contains("Nell") == true && c.board.pages[0].steps.first?.say == "It was very early." && c.board.likeness?.model == c.board.pages[0].painted?.full)
        let asked = provider.asked.withLock { $0 }
        #expect(asked[0].contains("find a boat") && asked[1].contains("Nell, six") && asked.contains { $0.contains("PAGE 1 IS ITS BEGINNING") } == isStory)
    }
    /// Another style chosen before anything was painted: it is a plain board again.
    @Test func anEmptyPaintedBoardCanBecomeAnother() {
        let provider = Brushes(Data()), c = BoardCenter(provider: provider, narrator: Narrator(voice: FakeVoice1()), store: nil)
        c.beginPainted(.soft); c.setStyle(.crayon)
        #expect(c.board.style == .crayon && c.board.likeness == nil && c.awaits == nil)
    }
    @Test func whatCannotBeReadIsPaintedAsItWasSaid() {
        let o = PaintedPrompt.opening("nonsense", wish: "a red cat"); #expect(o.scene.picture == "a red cat" && o.goesOn)
        #expect(PaintedPrompt.invent("a cat", .film, withSample: true).contains("Nobody and nothing of it") && PaintedPrompt.looks() != PaintedPrompt.looks())
        #expect((try? JSONSerialization.jsonObject(with: Data(PaintedPrompt.inventorSchema.utf8))) != nil)
    }
    /// The look is shown and not only told, and nobody of that picture is asked for.
    @Test func theFilmLookIsShown() throws {
        let sample = try Data(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Styles/look-soft.jpg")), i = try #require(Cutter.image(sample))
        #expect(i.width > 1000 && sample.count < 1_500_000 && PaintedLook.series.sample == nil && PaintedLook.film.sample == nil)
        #expect(PaintedPrompt.fromPhoto(.soft, withSample: true).contains("nobody and nothing of it") && !PaintedPrompt.fromPhoto(.series).contains("SECOND"))
        #expect(!PaintedLook.soft.words.contains("\n") && PaintedLook.soft.words.contains(PaintedLook.calm) && PaintedLook.soft.light.contains(PaintedLook.calm) && !PaintedLook.allCases.contains { $0.words.contains("a third") || $0.light.contains("a third") } && PaintedLook.film.words.contains("crisp dark ink lines"))
        // Each look has its picture in the chooser.
        let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Styles")
        #expect(PaintedLook.allCases.allSatisfy { FileManager.default.fileExists(atPath: folder.appending(path: "look-\($0.rawValue).jpg").path) })
        // Boards from before go on as they were painted, and no look is another's.
        #expect(PaintedLook(rawValue: "film")?.title == "Painted Anime, Bright" && Set(PaintedLook.allCases.map(\.title)).count == 3 && Set(PaintedLook.allCases.map(\.words)).count == 3)
        for l in PaintedLook.allCases { let p = PaintedPrompt.fromPhoto(l); #expect(p.components(separatedBy: "Keep the framing").count == 2 && p.hasSuffix(PaintedPrompt.end)) }
    }
    @Test func onlyItsOwnPictureIsForgotten() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory), folder = root.appending(path: "generated_images/a", directoryHint: .isDirectory), other = root.appending(path: "sessions/a", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        for f in [folder, other] { try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true); try Data([1]).write(to: f.appending(path: "x.png")) }
        try Data([1]).write(to: folder.appending(path: "y.png"))
        for f in [folder, other] { CodexProvider.forget(f.appending(path: "x.png").path) }
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "x.png").path) && FileManager.default.fileExists(atPath: folder.appending(path: "y.png").path) && FileManager.default.fileExists(atPath: other.appending(path: "x.png").path))
        #expect(CodexInstallation.paintingFeatures.isSubset(of: CodexInstallation.unwantedFeatures))
    }
    /// A photo has no transparency, and is seen in a browser.
    @Test func aPhotoIsSeenInALivingPage() throws {
        let text = try #require(LivingPage.packed(try plain(), isOpaque: false)), data = try #require(Data(base64Encoded: String(text.split(separator: ",")[1]))), back = try #require(Cutter.image(data))
        var dot = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &dot, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(back, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        #expect(dot[3] > 250 && dot[2] > 150)
    }
}

@Suite struct WindowTests {
    @Test func theSidesFeelThePointerAndLetClicksThrough() throws {
        let v = EdgeSense.Feeler(frame: NSRect(x: 0, y: 0, width: PageStrip.edge, height: 500)); var told: [Bool] = []
        (v.strip, v.change) = (PageStrip.width, { told.append($0) })
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 500), styleMask: [.borderless], backing: .buffered, defer: true); w.isReleasedWhenClosed = false; w.contentView?.addSubview(v)
        #expect(PageStrip.edge == 28 && v.trackingAreas.count == 1 && v.hitTest(NSPoint(x: 10, y: 100)) == nil)
        func e(_ kind: NSEvent.EventType, _ x: CGFloat) throws -> NSEvent { try #require(NSEvent.enterExitEvent(with: kind, location: NSPoint(x: x, y: 100), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil)) }
        v.mouseEntered(with: try e(.mouseEntered, 10)); v.mouseExited(with: try e(.mouseExited, 40))
        #expect(told == [true, false], "only passed by: nothing opens")
        v.isOpen = true; v.mouseExited(with: try e(.mouseExited, 40)); #expect(told == [true, false], "on over the open strip: it stays")
        v.mouseExited(with: try e(.mouseExited, -3)); #expect(told == [true, false, false], "out of the window")
        #expect(EdgeSense.Feeler.isOver(CGPoint(x: 760, y: 9), strip: 236, isLeft: false, in: CGSize(width: 800, height: 500)) && !EdgeSense.Feeler.isOver(CGPoint(x: 803, y: 9), strip: 236, isLeft: false, in: CGSize(width: 800, height: 500)))
    }

    /// White strips were seen beside a painted page, as the window was a little wider than it.
    @Test func theWindowHasTheShapeOfAPage() {
        let room = NSRect(x: 0, y: 0, width: 1512, height: 945)
        for f in [NSRect(x: 100, y: 60, width: 1306, height: 804), NSRect(x: 0, y: 0, width: 3000, height: 400), NSRect(x: 1400, y: 900, width: 900, height: 900)] {
            let s = BoardWindowController.shaped(f, in: room)
            #expect(abs(s.width * Pad.height - s.height) <= 0.51 && room.contains(s) && s.width >= BoardWindowController.least.width, "\(s)")
        }
        #expect(BoardWindowController.shaped(NSRect(x: 100, y: 60, width: 1306, height: 804), in: room).width == 1306)
        #expect(BoardView.wide(CGSize(width: 1728, height: 1000), isPainted: true) == 1728 && BoardView.wide(CGSize(width: 1728, height: 1000), isPainted: false) == 1600 && BoardView.wide(CGSize(width: 3440, height: 1440), isPainted: true) == 2304)
    }
    @Test func aPaintedPageIsNotPicked() {
        var p = BoardPage(); p.photos = [Photo(box: CGRect(x: 0, y: 0, width: 1, height: 0.625), isPage: true)]
        #expect(p.layer(at: CGPoint(x: 0.5, y: 0.3)) == nil)
        p.photos[0].isPage = nil; #expect(p.layer(at: CGPoint(x: 0.5, y: 0.3)) != nil)
    }
    /// Hidden while one draws, there when the pointer is at the upper edge, and not gone at the first slip.
    @Test func theBarComesWithThePointer() async throws {
        #expect(WindowBar.isWanted(at: 5, isShown: false) && !WindowBar.isWanted(at: 35, isShown: false) && WindowBar.isWanted(at: 35, isShown: true) && !WindowBar.isWanted(at: 60, isShown: true) && !WindowBar.isWanted(at: nil, isShown: true))
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 500), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true), b = WindowBar(w)
        w.isReleasedWhenClosed = false
        #expect(!b.isShown && w.styleMask.contains(.fullSizeContentView) && (b.alpha == 0 || b.isAlways) && w.standardWindowButton(.closeButton) != nil)
        // By these names macOS tells of the pointer: under others nobody would ever hear of it.
        #expect([#selector(NSResponder.mouseMoved(with:)), #selector(NSResponder.mouseEntered(with:)), #selector(NSResponder.mouseExited(with:))].allSatisfy(b.responds))
        b.pointer(at: 4); #expect(b.isShown)
        b.pointer(at: 200); b.pointer(at: 10); try await Task.sleep(for: .milliseconds(600)); #expect(b.isShown)
        b.pointer(at: nil); #expect(b.isShown); try await Task.sleep(for: .milliseconds(700)); #expect(!b.isShown)
    }
    @Test(arguments: [NSRect(x: 0, y: 40, width: 1512, height: 900), NSRect(x: 0, y: 0, width: 3440, height: 1415), NSRect(x: 0, y: 0, width: 1024, height: 700)])
    func theFirstWindowLeavesRoomAround(_ room: NSRect) {
        let r = BoardWindowController.first(in: room, bar: 32)
        #expect(room.insetBy(dx: 10, dy: 10).contains(r) && r.width >= BoardWindowController.least.width && r.height >= BoardWindowController.least.height)
        #expect(r.width < room.width * 0.82)
    }
}

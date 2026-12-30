import CoreGraphics
import Foundation
@testable import ProviderKit
import Synchronization
import Testing

/// Answers by what it is asked for, as the AI would, and may be slow or fail with one part.
private final class Copyist: GenerationProvider {
    let displayName = "Copyist", signOutWarning: String? = nil, asked = Mutex<[String]>([]), broken: String?
    init(broken: String? = nil) { self.broken = broken }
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
    static let survey = #"{"look":"Thick even lines, flat fillings.","people":[{"name":"big pig","look":"round","box":[100,100,300,400],"faces":"right","voice":"deep","depth":3}],"things":[{"name":"table","look":"blue","box":[400,300,700,480],"depth":1},{"name":"pot","look":"gray","box":[500,250,600,330],"depth":2}],"built":[{"name":"window","look":"white","box":[400,0,600,200]}],"room":"A yellow wall.","title":"Two Pigs","topic":"Animals"}"#
    static let draw = ##""draw":[{"k":"b","p":[100,100,900,900],"f":"oval","c":"#FFAACC","d":"#CC6688","m":"lined","s":20},{"k":"l","p":[400,800,400,980],"f":"o","c":"#FFAACC","d":"","m":"line","s":30}]"##
    func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        asked.withLock { $0.append(request.input) }
        let isSurvey = request.input.hasPrefix("THE PICTURE is"), isRoom = request.input.contains("DRAW THE ROOM"), fails = broken.map { request.input.contains("DRAW \"\($0)\"") } ?? false
        let text = isSurvey ? Self.survey : isRoom || request.baseInstructions.contains("the bare room") ? ##"{"steps":[{"name":"wall","draw":[{"k":"b","p":[0,0,1000,625],"f":"rect","c":"#FFE58B","d":"","m":"flat","s":0}]}]}"## : "{" + Self.draw + (request.baseInstructions.contains("JOINTS") ? #","joints":[{"is":"leg","n":[2],"at":[400,800]}]}"# : "}")
        return AsyncThrowingStream { out in
            if fails { return out.finish(throwing: ProviderError(.declined)) }
            out.yield(.started(threadID: "t", model: "m")); out.yield(.delta(text)); out.yield(.finished(.init(text: text, threadID: request.id.uuidString, model: "m", usage: nil))); out.finish()
        }
    }
}

@Suite struct LikenessTests {
    private func picture(_ w: Int = 800, _ h: Int = 450) throws -> CGImage {
        let c = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        c.setFillColor(CGColor(red: 1, green: 0.9, blue: 0.5, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        return try #require(c.makeImage())
    }
    @Test func aPictureFillsThePage() {
        let wide = Likeness.place(width: 1296, height: 730), tall = Likeness.place(width: 600, height: 900)
        #expect(wide.width == 1 && wide.minY > 0 && wide.maxY < Pad.height && tall.height == Pad.height && abs(tall.midX - 0.5) < 0.001)
        // A window that is cut off at the top is seen with the room above it, up to the page's edge; one in the middle is not.
        let page = CGRect(x: 0, y: -40, width: 1000, height: 625), cut = Likeness.crop(CGRect(x: 400, y: 0, width: 200, height: 180), in: page, high: 560), free = Likeness.crop(CGRect(x: 400, y: 200, width: 100, height: 100), in: page, high: 560)
        #expect(cut.minY == -40 && free.minY > 150 && page.contains(cut) && free.width == free.height)
    }
    @Test func theSurveySaysWhoLiesOverWhom() throws {
        let s = try #require(Likeness.read(survey: Copyist.survey, high: 560))
        #expect(s.things.map(\.name) == ["window", "table", "pot", "big pig"] && s.things.last?.voice == .deep && s.things.last?.faces == .right && s.things[0].isBuilt)
        #expect(Likeness.read(survey: "{}", high: 560) == nil && Likeness.read(survey: #"{"look":"x","people":[{"name":"a","box":[5]}]}"#, high: 560)?.things.isEmpty == true)
    }
    @Test func theFormsAreJSON() { for s in [Likeness.surveySchema, Likeness.figureSchema, Likeness.thingSchema, Likeness.roomSchema] { #expect((try? JSONSerialization.jsonObject(with: Data(s.utf8))) != nil) } }
    @Test func aMistakenThicknessIsNoBlob() {
        let out = Likeness.placed([["k": "l", "p": [100, 100, 100, 160], "f": "o", "c": "#FFAFE0", "m": "line", "s": 1000], ["k": "b", "p": [0, 0, 100, 100], "f": "oval", "c": "#FFAFE0", "m": "see", "s": 25]], side: CGSize(width: 1000, height: 1000), on: CGRect(x: 100, y: 200, width: 500, height: 500))
        #expect(out[0]["s"] as? Double == 13.5 && out[0]["p"] as? [Double] == [150, 250, 150, 280] && (out[1]["s"] as? NSNumber)?.doubleValue == 25)
    }
    private func read(_ p: Copyist, rounds: Int = 1) async throws -> (Board, String) {
        let reader = PictureReader(provider: p, model: "m", effort: "medium", tier: nil, rounds: rounds)
        var board = Board(), text = "", partial = PartialObject(), id = 0
        (board.style, board.likeness) = (.copied, Likeness(photo: UUID(), width: 800, height: 450))
        reader.onSurvey = { board.likeness?.look = $0.look }
        var reply = Reply(board, current: board.pages[0].id)
        for try await e in reader.read(try picture()) { if case .delta(let d) = e { text += d; for piece in partial.push(d) { _ = reply.take(piece, &board) { id += 1; return id } } } }
        return (board, text)
    }
    @Test func everyPartIsAThingOfItsOwn() async throws {
        let p = Copyist(), (board, text) = try await read(p)
        #expect(try JSONSerialization.jsonObject(with: Data(text.utf8)) is [String: Any])
        let page = board.pages[0], pig = try #require(page.steps.last)
        #expect(page.steps.map(\.name) == ["wall", "window", "table", "pot", "big pig"] && board.title == "Two Pigs" && board.likeness?.look == "Thick even lines, flat fillings.")
        // It lies on the page where it is in the picture, and has a leg that can move.
        let b = pig.sketch[0].bounds, place = Likeness.place(width: 800, height: 450)
        #expect(abs(b.midX - 0.2) < 0.01 && abs(b.midY - (place.minY + 0.25)) < 0.01 && pig.sketch[1].limb?.kind == .leg && pig.faces == .right && pig.tone == .deep)
        // The pig is looked at a second time, against the picture.
        #expect(p.asked.withLock { $0.count { $0.hasPrefix("The first picture is the original") } } >= 2)
    }
    @Test func onePartThatFailsDoesNotTakeTheOthers() async throws {
        #expect(try await read(Copyist(broken: "pot")).0.pages[0].steps.map(\.name) == ["wall", "window", "table", "big pig"])
        #expect(try await read(Copyist(), rounds: 0).0.pages[0].steps.count == 5)
    }
    @Test func theBoardGoesOnWithThePicture() throws {
        var board = Board()
        (board.style, board.likeness) = (.copied, Likeness(photo: UUID(), width: 800, height: 450, look: "Thick even lines.", cast: "\"big pig\": round."))
        let back = try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(board))
        #expect(back == board && BoardPrompt.input(board, current: board.pages[0].id, words: "They sit down", isOpen: false, hasPictures: true).contains("Thick even lines."))
        // It is not one of the styles to choose, and nothing else turns into it.
        #expect(!DrawingStyle.arts.contains(.copied) && DrawingStyle.copied.isArt && !DrawingStyle.copied.turns(into: .clay))
    }
    @Test func whatIsSaidOfAPhoto() {
        for w in ["Animate all the characters", "bring this to life", "copy the art style and create new scenes", "make them all sit down", "让它们动起来"] { #expect(Words.wantsLife(w), "\(w)") }
        for w in ["draw a step-by-step guide on how to replace this outlet", "what is this?", "make the sofa green"] { #expect(!Words.wantsLife(w), "\(w)") }
    }
    /// Seen as a whole once more: the pot is drawn anew in its place, and a spoon that was missing comes before it.
    @Test func theLastLookPutsThingsRight() async throws {
        let faults = Likeness.faults(#"{"faults":[{"step":4,"over":0,"name":"x","what":"too small","look":"gray","box":[500,250,600,330]},{"step":0,"over":4,"name":"spoon","what":"missing","look":"silver","box":[520,200,560,260]},{"step":0,"over":3,"name":"table edge","what":"missing","look":"blue","box":[450,400,650,470]},{"step":77,"over":0,"name":"","what":"","look":"","box":[1,1,2,2]}]}"#, on: try await read(Copyist(), rounds: 0).0.pages[0])
        #expect(faults.map(\.thing.name) == ["pot", "spoon", "table edge"] && faults[1].piece == nil && faults[2].piece == "table" && faults[0].step == 4 && faults[1].step == nil && faults[1].over == 4 && !faults[0].thing.isAlive)
        // All of the pot, not only the piece that was named.
        #expect(faults[0].thing.box.contains(CGRect(x: 500, y: 250, width: 100, height: 80)))
    }
    @Test func theNearerOneIsKept() throws {
        func flat(_ g: CGFloat, _ part: CGRect? = nil, _ c: CGColor = CGColor(red: 0.2, green: 0.7, blue: 0.3, alpha: 1)) throws -> CGImage {
            let x = try #require(CGContext(data: nil, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            x.setFillColor(CGColor(srgbRed: g, green: g, blue: g, alpha: 1)); x.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            if let part { x.setFillColor(c); x.fill(part) }
            return try #require(x.makeImage())
        }
        let seat = CGRect(x: 40, y: 40, width: 120, height: 60), real = try flat(1, seat), with = try flat(PictureReader.bare, seat), without = try flat(PictureReader.bare)
        #expect(PictureReader.gap(real, with, beside: without) < 5 && PictureReader.gap(real, without, beside: with) > 50)
    }
    /// Hundreds of lines are not told one by one, and never without saying so: their numbers would be guessed.
    @Test func aCharacterIsToldAsAWhole() async throws {
        let page = try await read(Copyist(), rounds: 0).0.pages[0], text = page.told(1, isWhole: true)
        #expect(text.contains("STEP 5 \"big pig\" facing right voice deep live breathe in [") && text.contains("Changed only as a whole") && !text.contains("#8"))
        #expect(text.contains("STEP 1 \"wall\" #0 in"))
    }
    @Test func whatIsInTheHandStaysThere() {
        func line(_ p: [CGPoint], _ limb: Limb? = nil) -> PadItem { var i = PadItem(shape: .line(p, tip: false, closed: false, smooth: false), text: "", color: nil, isQuiet: false); i.limb = limb; return i }
        let left = Limb(kind: .arm, number: 1, pivot: CGPoint(x: 0.4, y: 0.3)), right = Limb(kind: .arm, number: 2, pivot: CGPoint(x: 0.6, y: 0.3))
        let body = PadItem(shape: .box(CGRect(x: 0.4, y: 0.2, width: 0.2, height: 0.3), round: true), text: "", color: nil, isQuiet: false), knife = PadItem(shape: .box(CGRect(x: 0.28, y: 0.32, width: 0.04, height: 0.02), round: false), text: "", color: nil, isQuiet: false)
        var page = BoardPage(steps: [Step(id: 1, name: "pig", sketch: [body, line([left.pivot, CGPoint(x: 0.3, y: 0.33)], left), line([right.pivot, CGPoint(x: 0.7, y: 0.33)], right)]), Step(id: 2, name: "knife", sketch: [knife]), Step(id: 3, name: "lamp", sketch: [PadItem(shape: .box(CGRect(x: 0.9, y: 0.1, width: 0.05, height: 0.05), round: true), text: "", color: nil, isQuiet: false)])])
        page.hold("knife", by: "pig"); page.hold("lamp", by: "pig"); page.hold("knife", by: "nobody")
        #expect(page.steps[1].held?.by == 1 && page.steps[1].held?.arms == [1] && page.steps[2].held == nil)
    }
    /// Whoever is carried to the next page looks the way they looked, whatever the answer says of it: seated, their legs would bend backwards.
    @Test func whoIsCarriedLooksTheSameWay() async throws {
        var board = try await read(Copyist(), rounds: 0).0, id = board.highest
        var reply = Reply(board, current: board.pages[0].id)
        _ = reply.take(.init(key: "act", json: "\"draw\"", index: nil), &board) { 0 }
        _ = reply.take(.init(key: "marks", json: #"{"page":2,"title":"Next","name":"big pig","say":"","by":0,"faces":"left","voice":"tiny","live":"breathe","draw":[{"k":"carry","page":1,"steps":[5],"by":[0,0],"size":100}],"joints":[]}"#, index: 0), &board) { id += 1; return id }
        #expect(board.pages.count == 2 && board.pages[1].steps.last?.faces == .right && board.pages[1].steps.last?.tone == .deep)
    }
    @Test func aShadowIsNoPartOfTheBody() {
        var shade = PadItem(shape: .box(CGRect(x: 0.1, y: 0.5, width: 0.2, height: 0.02), round: true), text: "", color: nil, isQuiet: false), body = shade
        (shade.paint, body.paint) = (Paint(tint: 0, name: "#000000", manner: "see", size: 25), Paint(tint: 0, name: "#000000", manner: "flat"))
        #expect(shade.isShade && !body.isShade)
    }
    /// Dots of two units are eyes, and are never thrown away for being small.
    @Test func smallEyesStay() {
        for style in [DrawingStyle.copied, .finePen] {
            let c = style == .copied ? "#111111" : "ink", eye = PadItem.all(["k": "b", "p": [300, 200, 302, 203], "f": "oval", "c": c, "d": "", "m": "flat", "s": 0], art: style.art?.guide), mouth = PadItem.all(["k": "l", "p": [300, 210, 302, 211, 304, 210], "f": "os", "c": c, "d": "", "m": "line", "s": 1], art: style.art?.guide)
            #expect(eye.count == 1 && mouth.count == 1, "\(style)")
        }
    }
    @Test func anIncompleteFaceIsNoticed() {
        func oval(_ x: Double, _ y: Double, _ w: Double, _ m: String = "flat") -> [String: Any] { ["k": "b", "p": [x - w / 2, y - w / 2, x + w / 2, y + w / 2], "f": "oval", "c": "#111111", "d": "", "m": m, "s": 0] }
        let head = oval(500, 500, 400), left = oval(420, 450, 30), right = oval(580, 450, 30), light = oval(424, 446, 8), nose = oval(500, 520, 20), mouth: [String: Any] = ["k": "l", "p": [440, 590, 500, 620, 560, 590], "f": "os", "c": "#111111", "d": "", "m": "line", "s": 6], fringe = oval(420, 440, 160)
        func joint(_ k: String, _ n: [Int]) -> [String: Any] { ["is": k, "n": n, "at": [500, 500]] }
        func faults(_ d: [[String: Any]], _ j: [[String: Any]], eyes: Int = 2) -> [String] { Likeness.faults(d, j, eyes: eyes, nose: true, mouth: true) }
        let whole = [head, left, right, light, nose, mouth], names = [joint("eyes", [2, 3, 4]), joint("nose", [5]), joint("mouth", [6])], single = [head, left, light, nose, mouth], short = [joint("eyes", [2, 3]), joint("nose", [4]), joint("mouth", [5])]
        #expect(faults(whole, names).isEmpty)
        #expect(faults(single, short) == ["only 1 of 2 eyes is there"])
        #expect(faults(single, short, eyes: 1).isEmpty)
        #expect(faults([head, nose, mouth], [joint("nose", [2]), joint("mouth", [3])]) == ["both eyes are missing"])
        #expect(faults([head], []).count == 3)
        // Hair that was drawn over an eye.
        #expect(faults(whole + [fringe], names) == ["an eye is covered by what was drawn after it"])
    }
    @Test func whoHasNoFaceIsFound() {
        func item(_ limb: Limb.Kind?, _ face: Face.Kind? = nil) -> PadItem { var i = PadItem(shape: .box(CGRect(x: 0.4, y: 0.2, width: 0.1, height: 0.1), round: true), text: "", color: nil, isQuiet: false); i.limb = limb.map { Limb(kind: $0, number: 1, pivot: .zero) }; i.face = face.map { Face(kind: $0, pivot: .zero) }; return i }
        var page = BoardPage(steps: [Step(id: 1, name: "girl", sketch: [item(.head), item(.head, .mouth)]), Step(id: 2, name: "fox", sketch: [item(.head, .eyes), item(.head, .mouth)]), Step(id: 3, name: "tree", sketch: [item(nil)])])
        #expect(page.incomplete([1, 2, 3]).map(\.name) == ["girl"] && page.incomplete([1]).first?.lacks == "eyes" && page.incomplete([2, 3]).isEmpty)
        page.steps.append(Step(id: 4, name: "girl", sketch: [item(.head, .eyes)], on: 1))
        #expect(page.incomplete([1, 2, 3, 4]).isEmpty)
    }
}

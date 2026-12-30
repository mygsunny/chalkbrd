import CoreGraphics
import Foundation
@testable import ProviderKit
import Synchronization
import Testing
@testable import chalkbrd

/// What was painted once is used again.
@Suite struct StockTests {
    private func canvas(_ w: Int, _ h: Int, _ c: (Double, Double, Double)) throws -> CGContext {
        let g = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        g.setFillColor(CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)); g.fill(CGRect(x: 0, y: 0, width: w, height: h))
        g.translateBy(x: 0, y: CGFloat(h)); g.scaleBy(x: 1, y: -1)
        return g
    }
    private func dot(_ i: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
        var d = [UInt8](repeating: 0, count: i.width * i.height * 4)
        CGContext(data: &d, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
        return Array(d[(y * i.width + x) * 4..<(y * i.width + x) * 4 + 4])
    }
    /// Two figures and a loose hair of the first.
    private func sheet() throws -> CGImage {
        let c = try canvas(600, 400, (0, 0.78, 0.31))
        c.setFillColor(CGColor(srgbRed: 0.8, green: 0.2, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 80, y: 60, width: 100, height: 320)); c.fill(CGRect(x: 192, y: 70, width: 6, height: 30))
        c.setFillColor(CGColor(srgbRed: 0.2, green: 0.2, blue: 0.8, alpha: 1)); c.fillEllipse(in: CGRect(x: 380, y: 200, width: 120, height: 180))
        return try #require(c.makeImage())
    }
    @Test func theSheetIsCutIntoItsFigures() async throws {
        let i = try sheet(), all = try #require(await Cutter.figures(i, count: 2))
        #expect(all.count == 2 && all[0].box.midX < 0.3 && all[1].box.midX > 0.6)
        #expect(abs(all[0].box.maxX * 600 - 200) < 9 && abs(Double(all[1].image.height) - 180) < 18)
        #expect(dot(all[0].image, all[0].image.width / 2 - 20, 100)[3] == 255 && dot(all[1].image, 1, 1)[3] == 0)
        // One too many is asked for, or it is no sheet at all.
        #expect(await Cutter.figures(i, count: 3) == nil)
        #expect(await Cutter.figures(try #require(try canvas(300, 200, (0.5, 0.5, 0.9)).makeImage()), count: 1) == nil)
    }
    private func figure(_ id: String, cm: Double, half: Bool = false) -> Stock.Figure { .init(id: id, who: id, pose: "", isHalf: half, cm: cm, file: UUID(), size: CGSize(width: 100, height: 300), face: nil) }
    @Test func whoIsFartherAwayIsSmaller() throws {
        var s = Stock.Setting(horizon: 250, grownY: 550, grownHigh: 300)
        s.spots = [.init(id: "f1", x: 300, y: 550, ground: 550, share: 0, isTurned: false), .init(id: "f2", x: 600, y: 400, ground: 400, share: 0, isTurned: true)]
        let all = Stock.laid(s, [figure("f1", cm: 175), figure("f2", cm: 175)], high: 625).seats
        // From the back to the front.
        #expect(all.map(\.id) == ["f2", "f1"] && all[0].isTurned)
        #expect(abs(all[1].box.height * 625 - 300) < 0.5 && abs(all[0].box.height * 625 - 150) < 0.5 && abs(all[1].box.maxY * 625 - 550) < 0.5)
        // From nearer all is larger.
        s.view = CGRect(x: 100, y: 200, width: 680, height: 425)
        #expect(abs(Stock.laid(s, [figure("f1", cm: 175), figure("f2", cm: 175)], high: 625).seats[1].box.height * 425 - 300) < 0.5)
        // Seen to the waist they come up from the lower edge.
        s.spots = [.init(id: "f3", x: 500, y: 0, ground: 0, share: 0.8, isTurned: false)]
        let near = try #require(Stock.laid(s, [figure("f3", cm: 90, half: true)], high: 625).seats.first)
        #expect(near.box.maxY > 1 && abs(near.box.height - 0.8) < 0.01)
    }
    /// The girl who stood far back at the lake, as small as a finger.
    @Test func nobodyIsLostInAWidePlace() {
        for (x, g) in [(270.0, 455.0), (900, 440), (100, 380)] {
            var s = Stock.Setting(horizon: 334, grownY: 460, grownHigh: 153)
            s.spots = [.init(id: "f1", x: x, y: g, ground: g, share: 0, isTurned: false)]
            let b = Stock.laid(s, [figure("f1", cm: 163)], high: 625).seats[0].box
            #expect(b.height > 0.4 && b.maxY <= 1 && b.minY >= 0 && b.minX > -0.05 && b.maxX < 1.05, "\(b)")
        }
    }
    /// Closed eyes near the edge of a head do not reach over it, and the evening light leaves no ring.
    @Test func aPieceStaysOnItsFigure() throws {
        let c = try canvas(100, 100, (0, 0, 0)); c.clear(CGRect(x: 0, y: 0, width: 100, height: 100)); c.setFillColor(CGColor(srgbRed: 1, green: 0.8, blue: 0.7, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 50, height: 100))
        let head = try #require(c.makeImage()), lid = try #require(try canvas(40, 40, (0.9, 0.6, 0.5)).makeImage()), png = try #require(Cutter.data(lid, .png))
        let cut = try #require(Cutter.trimmed(png, box: CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4), on: head).flatMap(Cutter.image))
        #expect(dot(cut, 5, 20)[3] == 255 && dot(cut, 30, 20)[3] == 0)
        let lit = Cutter.dressed(head, isTurned: true, .evening)
        #expect(dot(lit, 80, 50)[2] < 165 && dot(lit, 80, 50)[0] == 255 && dot(lit, 80, 50)[3] == 255 && dot(lit, 20, 50)[3] == 0)
    }
    @Test func aSceneIsPutTogether() async throws {
        let place = try #require(try canvas(800, 500, (0.4, 0.8, 0.4)).makeImage()), one = try #require(try canvas(50, 150, (0.9, 0.1, 0.1)).makeImage())
        let j = try #require(await Cutter.join(place, view: CGRect(x: 0, y: 0, width: 1, height: 1), [.init(image: one, seat: .init(id: "a", box: CGRect(x: 0.4, y: 0.3, width: 0.1, height: 0.48)), isHalf: false)]))
        let full = try #require(Cutter.image(j.full)), front = try #require(Cutter.image(j.front)), back = try #require(Cutter.image(j.back))
        #expect(full.width == Cutter.wide && abs(Double(full.height) - 1200) < 2 && front.width == full.width && back.width == full.width)
        #expect(dot(full, 860, 600)[0] > 200 && dot(back, 860, 600)[0] < 130 && dot(front, 100, 100)[3] == 0)
        // Its shadow lies on the floor beside it.
        #expect(dot(full, 990, 910)[1] < dot(back, 990, 910)[1] - 15)
    }
    @Test func theCameraGoesNearerAndThePageStaysCovered() {
        let box = CGRect(x: -0.01, y: 0, width: 1.02, height: 0.64)
        for h in [CGRect(x: 0.02, y: 0.05, width: 0.1, height: 0.12), CGRect(x: 0.85, y: 0.4, width: 0.08, height: 0.1), CGRect(x: 0.4, y: 0.2, width: 0.3, height: 0.4)] {
            let m = Stock.closer([h], box: box), b = box.applying(m)
            #expect(b.minX <= 0.0001 && b.minY <= 0.0001 && b.maxX >= 0.9999 && b.maxY >= Pad.height - 0.0001 && m.a >= 1 && m.a <= 1.8)
            #expect(CGRect(x: 0, y: 0, width: 1, height: Pad.height).insetBy(dx: -0.001, dy: -0.001).contains(h.applying(m)))
        }
        #expect(Stock.closer([], box: box) == .identity)
    }
    @Test func namesAreMatchedByTheirWords() {
        #expect(Stock.match("the girl with braids", ["bearded man", "girl with braids"]) == 1 && Stock.match("Father", ["the dog"]) == nil && Stock.match("golden dog", ["gray cat", "golden retriever", "old golden dog"]) == 2)
        var all = [Painted.Who(name: "bearded man", head: CGRect(x: 0, y: 0, width: 0.1, height: 0.1)), Painted.Who(name: "boy", head: CGRect(x: 0.5, y: 0, width: 0.2, height: 0.2))]
        BoardCenter.say([Step(id: 1, name: "the bearded man", say: "a", by: 1), Step(id: 2, name: "somebody", say: "b", by: 2), Step(id: 3, say: "c")], &all)
        #expect(all[0].says == [1] && all[1].says == [2])
    }
    @Test func thePlanSaysHowEachPageIsMade() throws {
        let text = #"{"title":"Cake","topic":"Family","cast":[{"id":"f1","who":"bearded man","pose":"standing","size":"whole","cm":185},{"id":"f2","who":"girl","pose":"standing","size":"half","cm":70},{"id":"f1","who":"x","pose":"","size":"whole","cm":1}],"places":[{"id":"p1","picture":"A garden."}],"pages":[{"title":"A","how":"set","of":0,"near":"","place":"p1","figures":["f1","f1","f2"],"picture":"They stand.","says":[],"weather":"none"},{"title":"B","how":"again","of":1,"near":"girl","place":"","figures":[],"picture":"She looks.","says":[],"weather":"none"},{"title":"C","how":"paint","of":0,"near":"","place":"p1","figures":["f2"],"picture":"A hug.","says":[],"weather":"none"},{"title":"D","how":"set","of":0,"near":"","place":"","figures":[],"picture":"Nobody.","says":[],"weather":"none"}]}"#
        let p = try #require(PaintedPrompt.read(text))
        #expect(p.scenes.map(\.how) == [.set(place: "p1", figures: ["f1", "f2"]), .again(of: 1, near: "girl"), .paint(place: "p1", figures: ["f2"]), .paint(place: "")])
        #expect(p.cast.count == 2 && p.cast[1].isHalf && p.places.count == 1 && PaintedPrompt.sheets(p.cast).count == 2)
        #expect((try? JSONSerialization.jsonObject(with: Data(PaintedPrompt.stagerSchema.utf8))) != nil)
    }
    @Test func theStagersAnswerIsMadeSafe() throws {
        let s = try #require(PaintedPrompt.setting(#"{"horizon":240,"grown":{"y":560,"high":300},"view":[700,500,400],"light":"evening","figures":[{"id":"f1","x":1300,"y":600,"ground":500,"turn":true,"share":0},{"id":"zz","x":1,"y":1,"ground":1,"turn":false,"share":0}]}"#, ["f1"], high: 625))
        #expect(s.view.width == 600 && s.view.maxX <= 1000 && s.view.maxY <= 625 && s.light == .evening && s.spots == [.init(id: "f1", x: 1000, y: 600, ground: 600, share: 0, isTurned: true)])
        // Somebody was forgotten.
        #expect(PaintedPrompt.setting(#"{"horizon":240,"grown":{"y":560,"high":300},"view":[0,0,1000],"light":"plain","figures":[]}"#, ["f1"], high: 625) == nil)
    }
    @Test func theNounCountsMoreThanTheAdjective() {
        #expect(Stock.match("young woman", ["young boy", "woman in apron"]) == 1 && Stock.match("the girls", ["old man", "girl with braids"]) == 1)
        // Two are meant alike: then it is nobody.
        #expect(Stock.match("the girl", ["girl with braids", "girl with bun"]) == nil && Stock.match("女孩", ["old man", "女孩"]) == 1)
    }
    @Test func inAWidePlaceTheyKeepTheirOrderAndNobodyIsCutOff() {
        var s = Stock.Setting(horizon: 334, grownY: 460, grownHigh: 153)
        s.spots = [.init(id: "f1", x: 100, y: 450, ground: 450, share: 0, isTurned: false), .init(id: "f2", x: 800, y: 452, ground: 452, share: 0, isTurned: false), .init(id: "f3", x: 900, y: 455, ground: 455, share: 0, isTurned: false)]
        let b = Stock.laid(s, ["f1", "f2", "f3"].map { figure($0, cm: 165) }, high: 625).seats.map(\.box)
        #expect(b[0].midX < b[1].midX && b[2].midX - b[1].midX > 0.08 && b.allSatisfy { $0.minX > -0.02 && $0.maxX < 1.02 }, "\(b)")
        // Seen to the waist, before a part of the place.
        s.view = CGRect(x: 400, y: 100, width: 600, height: 375); s.spots = [.init(id: "h", x: 700, y: 0, ground: 0, share: 0.8, isTurned: false)]
        #expect(abs(Stock.laid(s, [figure("h", cm: 90, half: true)], high: 625).seats[0].box.midX - 0.5) < 0.01)
    }
    /// The AI counted from f1 again.
    @Test func aNewFigureNeverTakesTheIdOfAKeptOne() {
        var stock = Stock(); stock.figures = [figure("f1", cm: 170), figure("f2", cm: 100)]; stock.places = [.init(id: "p1", words: "A lake.", file: UUID())]
        let scenes = [PaintedPrompt.Scene(title: "", picture: "x", how: .set(place: "p1", figures: ["f1", "f2"]))]
        let plan = PaintedPrompt.renumbered(("", "", scenes, [.init(id: "f1", who: "a cat", pose: "sits", isHalf: false, cm: 30), .init(id: "f2", who: "f2", pose: "", isHalf: false, cm: 100)], [.init(id: "p1", words: "A lake.")]), stock)
        #expect(plan.cast.map(\.id) == ["f3"] && plan.places.isEmpty && plan.scenes[0].how == .set(place: "p1", figures: ["f3", "f2"]))
    }
    @Test func keptFiguresGoBackOnGreen() async throws {
        let cuts = try #require(await Cutter.figures(try sheet(), count: 2)), (green, places) = try #require(Cutter.onGreen(cuts.map(\.image))), again = try #require(await Cutter.figures(green, count: 2))
        for (a, b) in zip(places, again) { #expect(abs(a.box.midX - b.box.midX) < 0.02 && abs(a.box.height - b.box.height) < 0.04) }
    }
    /// The cat beside the large dog, which was seen without its head.
    @Test func nobodyIsSeenWithoutAHead() {
        let box = CGRect(x: 0, y: 0, width: 1, height: Pad.height), cat = CGRect(x: 0.6, y: 0.39, width: 0.06, height: 0.07), dog = CGRect(x: 0.33, y: 0.18, width: 0.14, height: 0.13), m = Stock.closer([cat], others: [dog], box: box)
        let c = cat.applying(m), d = dog.applying(m)
        #expect(m.a > 1.2 && (d.minY > -0.005 || d.maxX < 0.02) && c.maxY < Pad.height && c.minY > 0 && box.applying(m).minY <= 0.0001, "\(m) \(d)")
        // A large face comes nearer all the same.
        #expect(Stock.closer([CGRect(x: 0.2, y: 0.18, width: 0.2, height: 0.19)], box: box).a > 1.15)
    }
    @Test func aMouthWithGreenInItIsLeftOut() throws {
        let c = try canvas(40, 40, (0.9, 0.6, 0.4)); c.setFillColor(CGColor(srgbRed: 0, green: 0.78, blue: 0.31, alpha: 1)); c.fill(CGRect(x: 5, y: 5, width: 12, height: 12))
        let whole = try #require(try canvas(100, 100, (0.9, 0.6, 0.4)).makeImage()), bad = try #require(c.makeImage().flatMap { Cutter.data($0, .png) }), good = try #require(try canvas(40, 40, (0.9, 0.6, 0.4)).makeImage().flatMap { Cutter.data($0, .png) })
        let box = CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4)
        #expect(Cutter.trimmed(bad, box: box, on: whole) == nil && Cutter.trimmed(good, box: box, on: whole) != nil)
    }
    /// A place with a table of three colours; and the same table alone on green, a little moved.
    private func table(only: Bool, dx: CGFloat = 0) throws -> CGImage {
        let c = only ? try canvas(800, 500, (0, 0.78, 0.31)) : try canvas(800, 500, (0.5, 0.7, 0.9))
        if !only { c.setFillColor(CGColor(srgbRed: 0.7, green: 0.8, blue: 0.4, alpha: 1)); c.fill(CGRect(x: 0, y: 250, width: 800, height: 250)) }
        c.setFillColor(CGColor(srgbRed: 0.95, green: 0.95, blue: 0.95, alpha: 1)); c.fill(CGRect(x: 200 + dx, y: 300, width: 400, height: 40))
        c.setFillColor(CGColor(srgbRed: 0.45, green: 0.25, blue: 0.1, alpha: 1)); for x in [220.0, 560] { c.fill(CGRect(x: x + dx, y: 340, width: 20, height: 80)) }
        c.setFillColor(CGColor(srgbRed: 0.8, green: 0.2, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 250 + dx, y: 270, width: 40, height: 30))
        return try #require(c.makeImage())
    }
    @Test func aTableIsCutOutOfItsPlace() async throws {
        let place = try table(only: false), cut = try #require(await Cutter.thing(try table(only: true, dx: 7), of: place)), i = try #require(Cutter.image(cut.png))
        #expect(i.width == 800 && abs(cut.box.minX * 800 - 200) < 5 && abs(cut.box.maxX * 800 - 600) < 5 && abs(cut.box.maxY * 500 - 420) < 5)
        // The table is solid, and what is seen between its legs is not.
        #expect(dot(i, 400, 320)[3] == 255 && dot(i, 230, 400)[3] == 255 && dot(i, 400, 380)[3] == 0 && dot(i, 400, 200)[3] == 0)
        // Something else than what is in the place.
        #expect(await Cutter.thing(try #require(try canvas(800, 500, (0, 0.78, 0.31)).makeImage()), of: place) == nil)
    }
    @Test func whoStandsBehindATableIsCoveredByIt() async throws {
        let place = try table(only: false), thing = try #require(await Cutter.thing(try table(only: true), of: place).flatMap { Cutter.image($0.png) })
        let man = try #require(try canvas(50, 200, (0.1, 0.1, 0.9)).makeImage()), cake = try #require(try canvas(40, 20, (0.9, 0.1, 0.9)).makeImage())
        // Far behind the table's front legs, and a cake on it.
        let j = try #require(await Cutter.join(place, view: CGRect(x: 0, y: 0, width: 1, height: 1), [.init(image: cake, seat: .init(id: "c", box: CGRect(x: 0.6, y: 0.57, width: 0.06, height: 0.05)), isHalf: false), .init(image: man, seat: .init(id: "m", box: CGRect(x: 0.45, y: 0.3, width: 0.1, height: 0.52), isBehind: true), isHalf: false)], thing: thing))
        let full = try #require(Cutter.image(j.full)), front = try #require(Cutter.image(j.front)), cover = try #require(j.cover.flatMap(Cutter.image))
        #expect(dot(full, 960, 500)[2] > 200 && dot(full, 960, 500)[0] < 60)      // his chest
        #expect(dot(full, 960, 768)[0] > 215)                                    // the table top before him
        #expect(dot(full, 960, 900)[2] > 200 && dot(full, 960, 900)[0] < 60)      // his legs under it
        #expect(dot(full, 1210, 710)[0] > 200 && dot(full, 1210, 710)[1] < 60)    // the cake on it
        // On the stage the table is a layer of its own, with a hole where the cake is, and he goes on behind it.
        #expect(dot(cover, 960, 768)[3] == 255 && dot(cover, 1210, 740)[3] == 0 && dot(front, 960, 768)[2] > 200)
    }
    @Test func theStagerPutsThemBehindTheTable() throws {
        let text = #"{"horizon":240,"grown":{"y":560,"high":300},"view":[0,0,1000],"light":"plain","figures":[{"id":"f1","x":500,"y":540,"ground":540,"turn":false,"share":0,"behind":true},{"id":"f2","x":600,"y":400,"ground":520,"turn":false,"share":0,"behind":false}]}"#
        let s = try #require(PaintedPrompt.setting(text, ["f1", "f2"], high: 625, front: CGRect(x: 0.2, y: 0.6, width: 0.6, height: 0.24)))
        #expect(s.spots[0].isBehind && s.spots[0].ground < 500 && !s.spots[1].isBehind && s.spots[1].ground == 520)
        #expect(Stock.laid(s, [figure("f1", cm: 175), figure("f2", cm: 30)], high: 625).seats.map(\.id) == ["f1", "f2"])
        // Nothing to stand behind: then nobody does.
        #expect(PaintedPrompt.setting(text, ["f1", "f2"], high: 625)?.spots.contains { $0.isBehind } == false)
    }
    /// The planner told the same table in other words for each page, and it was cut out three times.
    @Test func aThingIsNamedByWhatItIs() {
        let a = "the long wooden table with the white linen cloth"
        #expect(Stock.thing(a + ", covering only the legs of the woman and girl") == a && Stock.thing(a + ", behind which the girl stands") == a && Stock.thing(a) == a && Stock.thing("") == "")
        #expect(Stock.noun(a) == "table" && Stock.noun("the honey-colored wooden counter, with the basket of lemons on top") == "counter")
    }
    /// The whole way, from the plan to the pages: a cast and a place are painted, the table is cut out once for two pages, and a third is an earlier one from nearer.
    @Test func aStoryIsMadeFromTheStock() async throws {
        func jpeg(_ i: CGImage) throws -> Data { try #require(Cutter.data(i, .png)) }
        let plan = #"{"title":"Market","topic":"Family","cast":[{"id":"f1","who":"girl","pose":"standing","size":"whole","cm":165},{"id":"f2","who":"old man","pose":"standing","size":"whole","cm":175}],"places":[{"id":"p1","picture":"A market."}],"pages":[{"title":"A","how":"set","of":0,"near":"","place":"p1","figures":["f1"],"behind":"the long table, covering her legs","picture":"She stands there.","says":[{"text":"Good morning!","by":"the girl","voice":"high"}],"weather":"none"},{"title":"B","how":"set","of":0,"near":"","place":"p1","figures":["f1","f2"],"behind":"the table with the red box","picture":"He comes.","says":[],"weather":"none"},{"title":"C","how":"again","of":3,"near":"girl","place":"","figures":[],"behind":"","picture":"She smiles.","says":[{"text":"Free today.","by":"girl","voice":"high"}],"weather":"none"}]}"#
        let finder = #"{"beings":[{"name":"girl","kind":"person","head":[130,150,300,400],"eyes":[[160,250,190,270],[220,250,250,270]],"mouth":[180,330,230,350],"says":[]}]}"#
        let sheet = try jpeg(try sheet()), place = try jpeg(try table(only: false)), thing = try jpeg(try table(only: true)), plain = try #require(try canvas(320, 200, (0.4, 0.7, 0.9)).makeImage()), cuts = Mutex(0)
        let provider = Brushes(try jpeg(plain)) { r in
            switch r.baseInstructions {
            case PaintedPrompt.painter where r.input.hasPrefix("Paint a character sheet"): return .picture(sheet)
            case PaintedPrompt.painter where r.input.contains("the background of an animated film"): return .picture(place)
            case PaintedPrompt.painter where r.input.contains("is left, complete and unchanged"): cuts.withLock { $0 += 1 }; return .picture(thing)
            case PaintedPrompt.planner: return .delta(plan)
            case PaintedPrompt.finder: return .delta(finder)
            case PaintedPrompt.stager:
                let two = r.input.contains("f2:")
                return .delta(#"{"horizon":240,"grown":{"y":520,"high":330},"view":[0,0,1000],"light":"plain","figures":[{"id":"f1","x":450,"y":480,"ground":480,"turn":false,"share":0,"behind":true}"# + (two ? #",{"id":"f2","x":700,"y":580,"ground":580,"turn":true,"share":0,"behind":false}"# : "") + "]}")
            default: return nil
            }
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let c = BoardCenter(provider: provider, narrator: Narrator(voice: FakeVoice1()), store: BoardStore(folder))
        (c.painter, c.models, c.speaks, c.livesOn) = (Painter(provider), { try await provider.models() }, { false }, { true })
        c.bringToLife(plain, try jpeg(plain), then: "she sells lemons", as: .film)
        for _ in 0..<1500 where c.isBusy || c.isLayering > 0 || !c.pending.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        #expect(c.problem == nil && c.board.pages.count == 4 && c.board.stock?.figures.count == 2)
        // Two pages, one table: it was cut out once.
        #expect(c.board.stock?.places.first?.fronts?.count == 1 && cuts.withLock { $0 } == 1)
        let p = c.board.pages.compactMap(\.painted)
        #expect(p.count == 4 && p[1].cover != nil && p[2].cover != nil && p[1].seats?.first?.isBehind == true && p[2].seats?.map(\.id) == ["f1", "f2"])
        // From nearer it is the same picture, with the table still before her.
        #expect(p[3].full == p[2].full && p[3].cover == p[2].cover && p[3].box.width >= p[2].box.width)
        #expect(try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(c.board)) == c.board)
    }
    /// The girl in her market stall, of whom only the head and shoulders were seen.
    @Test func theCameraGoesNearerToWhoStandsBehindACounter() {
        var s = Stock.Setting(horizon: 310, grownY: 459, grownHigh: 212)
        s.spots = [.init(id: "f1", x: 358, y: 440, ground: 440, share: 0, isTurned: false, isBehind: true)]
        let n = Stock.filled(s, [figure("f1", cm: 165)], high: 625), b = Stock.laid(s, [figure("f1", cm: 165)], high: 625).seats[0].box
        // She stays where she stands, and is seen whole down to the floor.
        #expect(n.view.width == 540 && n.spots == s.spots && b.minY > 0 && b.maxY <= 1 && b.height > 0.45 && b.minX > 0 && b.maxX < 1, "\(n.view) \(b)")
    }
    /// Two at the garden table, each on the chair they were cut out with: of them the head and chest are worth seeing, so it is nearer still.
    @Test func whoSitsAtATableIsSeenNear() {
        func sitting(_ id: String, _ cm: Double) -> Stock.Figure { var f = figure(id, cm: cm); f.pose = "sitting upright on a plain wooden chair, seen from the front"; return f }
        #expect(sitting("f1", 130).sits && !figure("f1", cm: 130).sits)
        var s = Stock.Setting(horizon: 290, grownY: 480, grownHigh: 240)
        s.spots = [.init(id: "f1", x: 440, y: 470, ground: 470, share: 0, isTurned: false, isBehind: true), .init(id: "f2", x: 560, y: 470, ground: 470, share: 0, isTurned: false, isBehind: true)]
        let sat = Stock.filled(s, [sitting("f1", 130), sitting("f2", 112)], high: 625), stood = Stock.filled(s, [figure("f1", cm: 130), figure("f2", cm: 112)], high: 625)
        #expect(sat.view.width < stood.view.width && sat.spots == s.spots && sat.view.minX >= 0 && sat.view.maxX <= 1000)
        for b in Stock.laid(s, [sitting("f1", 130), sitting("f2", 112)], high: 625).seats { #expect(b.box.minY > 0 && b.box.minX > 0 && b.box.maxX < 1) }
    }
    /// The girl at the shore had orange skin under a bright blue sky, because the story said it was evening.
    @Test func theLightIsThatOfThePlace() throws {
        func place(_ sky: (Double, Double, Double), _ ground: (Double, Double, Double)) throws -> CGImage {
            let c = try canvas(320, 200, ground); c.setFillColor(CGColor(srgbRed: sky.0, green: sky.1, blue: sky.2, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 320, height: 90)); return try #require(c.makeImage())
        }
        let day = try place((0.2, 0.45, 0.9), (0.8, 0.75, 0.7)), dusk = try place((0.95, 0.6, 0.5), (0.4, 0.45, 0.3)), night = try place((0.08, 0.1, 0.25), (0.15, 0.2, 0.25))
        #expect(Cutter.light(.evening, in: day) == .plain && Cutter.light(.night, in: day) == .plain && Cutter.light(.shade, in: day) == .shade)
        #expect(Cutter.light(.evening, in: dusk) == .evening && Cutter.light(.night, in: night) == .night)
    }
    /// Their feet were seen before the legs of the table, as they were placed for a nearer picture than the one that was drawn.
    @Test func whoSitsBehindTheTableIsBehindItsFeetInThePicture() throws {
        let front = CGRect(x: 0.19, y: 0.465, width: 0.62, height: 0.227), text = #"{"horizon":218,"grown":{"y":432,"high":350},"view":[165,85,670],"light":"plain","figures":[{"behind":true,"id":"f1","x":453,"y":398,"ground":398,"turn":false,"share":0}]}"#
        let s = try #require(PaintedPrompt.setting(text, ["f1"], high: 620, front: front)), l = Stock.laid(s, [figure("f1", cm: 130)], high: 620), b = l.seats[0].box
        #expect(l.view.width < 670)
        // Back in the places of the painted place: the feet where they were said to be, over the foot of the table, and the head over its top.
        let feet = l.view.minY + b.maxY * l.view.height, crown = l.view.minY + b.minY * l.view.height
        #expect(abs(feet - 398) < 0.5 && feet < front.maxY * 620 && crown < front.minY * 620 - 40, "\(feet) \(crown)")
    }
    /// The fisherman's boots were seen before the wall of the counter, as only its beam and posts had been cut out. Between the legs of a table the floor stays seen.
    @Test(arguments: [true, false]) func aWallBetweenThePostsBelongsToTheCounter(isWall: Bool) async throws {
        func draw(_ c: CGContext, all: Bool) {
            if all { c.setFillColor(CGColor(srgbRed: 0.75, green: 0.5, blue: 0.35, alpha: 1)); c.fill(CGRect(x: 0, y: 200, width: 640, height: 200)); if isWall { c.setFillColor(CGColor(srgbRed: 0.35, green: 0.2, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 100, y: 190, width: 440, height: 110)) } }
            for i in 0..<22 { c.setFillColor(CGColor(srgbRed: 0.9, green: 0.3 + Double(i % 3) * 0.1, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 100 + i * 20, y: 180, width: 20, height: 24)) }
            c.setFillColor(CGColor(srgbRed: 0.6, green: 0.3, blue: 0.1, alpha: 1)); for x in [100, 310, 520] { c.fill(CGRect(x: x, y: 200, width: 20, height: 100)) }
        }
        let place = try canvas(640, 400, (0.4, 0.6, 0.9)), only = try canvas(640, 400, (0, 200 / 255, 80 / 255)); draw(place, all: true); draw(only, all: false)
        let ground = try #require(place.makeImage()), alone = try #require(only.makeImage()), cut = try #require(await Cutter.thing(alone, of: ground)), i = try #require(Cutter.image(cut.png))
        #expect((dot(i, 200, 270)[3] > 200) == isWall && dot(i, 200, 350)[3] == 0 && dot(i, 200, 190)[3] > 200 && dot(i, 200, 150)[3] == 0)
    }
    /// Turquoise is not far from the green around a thing that is cut out: it is solid all the same, up to its edge.
    @Test func aTurquoiseCounterIsNotSeenThrough() async throws {
        func draw(_ c: CGContext) { for i in 0..<22 { c.setFillColor(CGColor(srgbRed: 0.1 + Double(i % 3) * 0.05, green: 0.62 + Double(i % 4) * 0.04, blue: 0.5, alpha: 1)); c.fill(CGRect(x: 100 + i * 20, y: 180, width: 20, height: 120)) }
            // Boards and nails, so that it can be laid on itself to the dot.
            c.setFillColor(CGColor(srgbRed: 0.05, green: 0.2, blue: 0.3, alpha: 1)); for i in 0..<9 { c.fill(CGRect(x: 118 + i * 47, y: 190 + (i * 37) % 90, width: 9, height: 14)) } }
        let place = try canvas(640, 400, (0.9, 0.8, 0.7)), only = try canvas(640, 400, (0, 200 / 255, 80 / 255)); draw(place); draw(only)
        let ground = try #require(place.makeImage()), alone = try #require(only.makeImage()), cut = try #require(await Cutter.thing(alone, of: ground)), i = try #require(Cutter.image(cut.png))
        for x in stride(from: 114, to: 526, by: 7) { for y in [194, 240, 286] { #expect(dot(i, x, y)[3] == 255, "\(x) \(y)") } }
        #expect(dot(i, 90, 240)[3] == 0 && dot(i, 300, 170)[3] == 0 && dot(i, 300, 310)[3] == 0)
    }
    @Test func nobodyIsTwiceInAPicture() {
        func new(_ id: String, _ who: String) -> PaintedPrompt.NewFigure { .init(id: id, who: who, pose: "", isHalf: false, cm: 60) }
        let scenes = [PaintedPrompt.Scene(picture: "tea", how: .set(place: "p1", figures: ["f4", "f2", "f6", "f5"]))], stock = Stock(places: [], figures: [figure("f2", cm: 60)])
        var s = stock; s.figures[0].who = "Bramble"
        let plan = PaintedPrompt.onlyOnce(("", "", scenes, [new("f4", "girl"), new("f5", "bramble"), new("f6", "fox")], []), s)
        #expect(plan.scenes[0].how == .set(place: "p1", figures: ["f4", "f6", "f5"]))
    }
    /// The kite over the hill had its shadow in the middle of the sky.
    @Test func whatFliesCastsNoShadowInTheSky() {
        var s = Stock.Setting(horizon: 300, grownY: 480, grownHigh: 240)
        s.spots = [.init(id: "f1", x: 300, y: 470, ground: 470, share: 0, isTurned: false), .init(id: "f2", x: 600, y: 170, ground: 480, share: 0, isTurned: false)]
        let seats = Stock.laid(s, [figure("f1", cm: 170), figure("f2", cm: 60)], high: 625).seats
        #expect(seats.first { $0.id == "f2" }?.isAloft == true && seats.first { $0.id == "f1" }?.isAloft == nil)
    }
    /// Loose hairs in the light had a green edge, and a shadow on the green joined two figures.
    @Test func fineHairBringsNoGreenAlong() async throws {
        let c = try canvas(600, 400, (0, 0.78, 0.31))
        c.setFillColor(CGColor(srgbRed: 0, green: 0.5, blue: 0.2, alpha: 1)); c.fill(CGRect(x: 60, y: 370, width: 480, height: 14))
        c.setFillColor(CGColor(srgbRed: 0.35, green: 0.22, blue: 0.16, alpha: 1)); c.fill(CGRect(x: 80, y: 60, width: 100, height: 312)); c.fill(CGRect(x: 380, y: 100, width: 100, height: 272))
        c.setFillColor(CGColor(srgbRed: 0.35, green: 0.22, blue: 0.16, alpha: 0.6)); for i in 0..<8 { c.fill(CGRect(x: 90.4 + Double(i) * 10, y: 40, width: 1.5, height: 22)) }
        // An olive bag stays olive.
        c.setFillColor(CGColor(srgbRed: 0.42, green: 0.46, blue: 0.26, alpha: 1)); c.fill(CGRect(x: 100, y: 150, width: 60, height: 60))
        let whole = try #require(c.makeImage()), all = try #require(await Cutter.figures(whole, count: 2)), i = all[0].image
        var d = [UInt8](repeating: 0, count: i.width * i.height * 4), green = 0
        CGContext(data: &d, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
        for k in stride(from: 0, to: d.count, by: 4) where d[k + 3] > 30 && Int(d[k + 1]) > Int(max(d[k], d[k + 2])) + 14 { green += 1 }
        #expect(green == 0)
        let bag = dot(i, i.width / 2, Int(180 - all[0].box.minY * 400))
        #expect(bag[3] == 255 && bag[1] > 112)
    }
}

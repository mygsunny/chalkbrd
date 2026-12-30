import Foundation
import SwiftUI
import Testing

private typealias K = BoardKit

@Suite struct LayerTests {
    /// Ground, a tree behind a fox, and snow over everything.
    private var scene: BoardPage {
        var p = BoardPage(title: "Snow")
        p.steps = [K.step(1, "ground", [K.box(0, 400, 1000, 625, .green, solid: true)]), K.step(2, "tree", [K.box(400, 100, 600, 450, .brown, solid: true), K.box(350, 80, 650, 250, .green, solid: true)]),
                   K.step(3, "fox", [K.box(450, 300, 560, 480, .orange, solid: true)]), K.step(4, "snow", PadItem.all(["k": "scatter", "p": [0, 0, 1000, 625], "n": 60, "size": 10, "f": "dot", "c": "ink"]))]
        p.photos = [Photo(box: CGRect(x: 0.5, y: 0.1, width: 0.3, height: 0.3))]
        return p
    }
    private func names(_ p: BoardPage) -> [String] { p.layers.map(\.name) }

    /// A dog came as a body and a head, and the head could be dragged off.
    @Test func aHeadBelongsToTheBodyItTouches() {
        func part(_ id: Int, _ r: CGRect, _ kinds: [Limb.Kind], x: Double = 0) -> Step {
            Step(id: id, name: "Golden retriever", sketch: [PadItem(shape: .box(r.offsetBy(dx: x, dy: 0), round: false), text: "", color: .orange, isQuiet: false)] + kinds.enumerated().map { n, k in
                var i = PadItem(shape: .box(CGRect(x: r.midX + x, y: r.midY, width: 0.01, height: 0.01), round: false), text: "", color: .orange, isQuiet: false)
                i.limb = Limb(kind: k, number: n + 1, pivot: CGPoint(x: r.midX + x, y: r.midY))
                return i
            })
        }
        let body = CGRect(x: 0.2, y: 0.34, width: 0.2, height: 0.17), head = CGRect(x: 0.39, y: 0.25, width: 0.1, height: 0.1)
        var page = BoardPage(steps: [part(6, body, [.leg, .tail])])
        for new in [part(7, head, [.head]), part(8, body, [.leg, .tail], x: 0.3), part(9, head, [.head], x: 0.3)] { let was = page.layers; page.steps.append(new); page.settle(new.id, was: was) }
        // The second dog has its own body and its own head.
        #expect(page.steps.map(\.on) == [nil, 6, nil, 8] && page.layers.count == 2)
        // A board from before: joined when it is opened, unless the head lies elsewhere by now.
        var old = BoardPage(steps: [part(6, body, [.leg, .tail]), part(7, head, [.head])])
        old.mend()
        #expect(old.steps[1].on == 6)
        var apart = BoardPage(steps: [part(6, body, [.leg, .tail]), part(7, CGRect(x: 0.42, y: 0.1, width: 0.1, height: 0.1), [.head])])
        apart.mend()
        #expect(apart.steps[1].on == nil)
    }
    @Test func everythingIsALayerOfItsOwn() {
        #expect(names(scene) == ["Photo", "ground", "tree", "fox", "snow"])
        #expect(scene.layers[2].lines == [1, 2] && scene.layers[2].box.width > 0.29)
    }
    /// A dog with a face, and a cloud that was drawn after it: beside it, over its face, or around its feet.
    private func dog(_ name: String, _ x: Int, _ y: Int) -> BoardPage {
        var p = BoardPage(), eyes = K.box(520, 210, 540, 230, .blue, solid: true)
        eyes.face = Face(kind: .eyes, pivot: CGPoint(x: 0.53, y: 0.22))
        p.steps = [K.step(1, "Meadow", [K.box(0, 400, 1000, 625, .green, solid: true)]), K.step(2, "Dog", [K.box(300, 300, 500, 480, .brown, solid: true), K.box(480, 180, 600, 300, .brown, solid: true), eyes]), K.step(3, name, [K.box(Double(x), Double(y), Double(x + 150), Double(y + 60), .blue, solid: true)])]
        return p
    }
    /// The dog ran across the meadow into a cloud that covered its head.
    @Test(arguments: ["Clouds", "White cloud", "crescent moon", "云"]) func whatIsFarAwayNeverCoversAFace(name: String) {
        let beside = dog(name, 800, 100), over = dog(name, 480, 190)
        for p in [beside, over] { #expect(names(p) == ["Meadow", name, "Dog"] && p.pieces == [.line(0), .line(4), .line(1), .line(2), .line(3)]) }
        // Who sits in a cloud has it before the legs.
        #expect(names(dog(name, 320, 440)) == ["Meadow", "Dog", name])
    }
    @Test func onlyWhatIsFarGoesBack() {
        for near in ["Cloud of dust", "Dust cloud", "Moon reflection", "Sunflower", "Hat"] { #expect(names(dog(near, 480, 190)) == ["Meadow", "Dog", near]) }
        // Put in front by hand it stays there.
        var p = dog("Clouds", 480, 190); p.arrange(.step(3), to: 2)
        #expect(names(p) == ["Meadow", "Dog", "Clouds"])
        // The sun of another scene keeps its place.
        var q = dog("Sun", 480, 190); q.steps[1].tile = 1; q.steps[2].tile = 2
        #expect(names(q) == ["Meadow", "Dog", "Sun"])
    }
    @Test func aPhotoCanLieOnTop() {
        var p = scene
        let photo = p.layers[0].id
        p.arrange(photo, to: 4)
        #expect(names(p).last == "Photo" && p.pieces.last == .photo(photo.photo!))
        p.arrange(photo, to: 2)
        #expect(names(p) == ["ground", "tree", "Photo", "fox", "snow"])
        #expect(p.pieces == [.line(0), .line(1), .line(2), .photo(photo.photo!), .line(3), .line(4)])
        // Something that is drawn later is in front.
        p.steps.append(K.step(5, "star", [K.box(10, 10, 40, 40, .yellow)]))
        #expect(names(p).last == "star")
    }
    @Test func onlyTheThingItselfIsMoved() {
        var p = scene
        let before = p.items, tree = p.layers[2].id
        p.transform(tree, by: CGPoint(x: 0.2, y: 0.05))
        #expect(K.near(p.items[1].bounds, before[1].bounds.offsetBy(dx: 0.2, dy: 0.05)) && K.near(p.items[2].bounds, before[2].bounds.offsetBy(dx: 0.2, dy: 0.05)))
        #expect([0, 3, 4].allSatisfy { p.items[$0] == before[$0] } && p.items.count == before.count)
        p.transform(tree, by: .zero, scale: 0.5)
        #expect(abs(p.layers[2].box.width - 0.15) < 0.001)
        p.transform(tree, by: CGPoint(x: 9, y: 9))
        #expect(p.layers[2].box.minX < 1 && p.layers[2].box.minY < Pad.height, "a corner stays on the page")
    }
    @Test func aThingGoesAsAWhole() {
        var p = scene
        p.setHidden(p.layers[2].id, true)
        #expect(!p.pieces.contains(.line(1)) && names(p).contains("tree") && p.layers[2].isHidden)
        #expect(p.layer(at: CGPoint(x: 0.42, y: 0.2)) != .step(2))
        p.setHidden(.step(2), false)
        #expect(p.hidden == nil && p.pieces.contains(.line(1)))
        p.remove(.step(2))
        #expect(names(p) == ["Photo", "ground", "fox", "snow"])
    }
    @Test func theThingUnderThePointer() {
        let p = scene
        // The snow lies over all of it and still lets the fox be taken.
        #expect(p.layer(at: CGPoint(x: 0.5, y: 0.35)) == .step(3))
        #expect(p.layer(at: CGPoint(x: 0.42, y: 0.2)) == .step(2))
        #expect(p.layer(at: CGPoint(x: 0.1, y: 0.5)) == .step(1))
        #expect(p.layer(at: CGPoint(x: 0.75, y: 0.15)) == p.layers[0].id)
        #expect(p.layer(at: CGPoint(x: 0.1, y: 0.1)) == .step(4))
    }
    @Test func aTreeThatIsDrawnAnewStaysBehindTheFox() {
        let out = K.feed(K.answer(K.mark(page: 1, name: "Tree", #"{"k":"erase","steps":[2],"items":[]}"#, K.b(380, 60, 620, 460, "red"))), to: K.board(scene), chunk: 6).board.pages[0]
        #expect(names(out).map { $0.lowercased() } == ["photo", "ground", "tree", "fox", "snow"])
        #expect(out.pieces.firstIndex(of: .line(6))! < out.pieces.firstIndex(of: .line(3))!)
    }
    @Test func aHatForTheFoxIsOnItsLayerAndASecondFoxIsNot() {
        let out = K.feed(K.answer(K.mark(page: 1, name: "fox", K.b(470, 300, 540, 340, "blue")), K.mark(page: 1, name: "fox", K.b(800, 300, 900, 480, "orange"))), to: K.board(scene)).board.pages[0]
        #expect(names(out) == ["Photo", "ground", "tree", "fox", "snow", "fox"])
        #expect(out.layers[3].lines == [3, 5])
    }
    @Test func whatIsAskedForIsPutInFront() {
        func after(_ order: String) -> [String] { names(K.feed(K.answer(K.mark(page: 1, say: "There", order)), to: K.board(scene), chunk: 5).board.pages[0]) }
        #expect(after(#"{"k":"order","steps":[],"photo":true,"to":"front","of":0}"#).last == "Photo")
        #expect(after(#"{"k":"order","steps":[2],"photo":false,"to":"before","of":3}"#) == ["Photo", "ground", "fox", "tree", "snow"])
        #expect(after(#"{"k":"order","steps":[3],"photo":false,"to":"behind","of":2}"#) == ["Photo", "ground", "fox", "tree", "snow"])
        #expect(after(#"{"k":"order","steps":[4],"photo":false,"to":"back","of":0}"#).first == "snow")
        #expect(after(#"{"k":"order","steps":[99],"photo":false,"to":"front","of":0}"#) == names(scene))
        // The AI is told how they lie.
        var p = scene
        p.arrange(p.layers[0].id, to: 4)
        #expect(p.told(1).contains("LAYERS from back to front: step 1, step 2, step 3, step 4, photo"))
        #expect(BoardPrompt.input(K.board(p), current: p.id, words: "make it red", isOpen: false, selected: .step(2)).contains("PICKED step 2 \"tree\""))
    }
    @Test func layersByHandAreUndone() async {
        let d = Desk3()
        await d.book("castle")
        await d.draws("Add a dragon", Desk3.step("dragon"))
        let ids = d.center.layers.map(\.id), before = d.center.page
        d.center.select(ids[0])
        d.center.moveLayer(ids[0], by: CGPoint(x: 0.1, y: 0.1))
        d.center.arrangeLayer(ids[0], to: 1)
        #expect(d.center.layers.map(\.id) == [ids[1], ids[0]] && d.center.page != before)
        d.center.undo(); d.center.undo()
        #expect(d.center.page == before)
        d.center.redo()
        #expect(d.center.page.items[0].bounds != before.items[0].bounds)
        d.center.removeLayer(ids[0])
        #expect(d.center.selected == nil && d.center.layers.map(\.id) == [ids[1]])
        d.center.duplicatePage(d.center.pageID)
        #expect(d.center.layers.count == 1)
    }
    @Test func theOrderChangesThePictureAndIsKept() throws {
        var p = scene
        let one = Export.picture(p, .finePen, width: 200, scale: 1)?.tiffRepresentation
        p.arrange(.step(3), to: 1)
        #expect(Export.picture(p, .finePen, width: 200, scale: 1)?.tiffRepresentation != one)
        #expect(try JSONDecoder().decode(BoardPage.self, from: JSONEncoder().encode(p)) == p)
        #expect(LayerStrip.place(from: 4, by: LayerStrip.pitch * 2, count: 5) == 2 && LayerStrip.place(from: 0, by: -LayerStrip.pitch * 9, count: 5) == 4)
    }
}

import CoreGraphics
import Foundation
import Testing

/// Nobody goes without eyes or a mouth, and whoever is carried along stays who they are.
@Suite struct WholeFaceTests {
    /// Whoever is carried to the next page looks the way they looked, whatever the answer says of it: seated, their legs would bend backwards.
    @Test func whoIsCarriedLooksTheSameWay() {
        var pig = BoardKit.step(1, "big pig", [BoardKit.box(100, 200, 300, 400, .pink), BoardKit.box(180, 380, 200, 480, .pink)])
        pig.sketch[1].limb = Limb(kind: .leg, number: 1, pivot: CGPoint(x: 0.19, y: 0.38))
        (pig.faces, pig.tone) = (.right, .deep)
        var board = BoardKit.board(BoardPage(steps: [pig])), id = board.highest
        var reply = Reply(board, current: board.pages[0].id)
        _ = reply.take(.init(key: "act", json: "\"draw\"", index: nil), &board) { 0 }
        _ = reply.take(.init(key: "marks", json: #"{"page":2,"title":"Next","name":"big pig","say":"","by":0,"faces":"left","voice":"tiny","live":"breathe","draw":[{"k":"carry","page":1,"steps":[1],"by":[0,0],"size":100}],"joints":[]}"#, index: 0), &board) { id += 1; return id }
        #expect(board.pages.count == 2 && board.pages[1].steps.last?.faces == .right && board.pages[1].steps.last?.tone == .deep)
    }
    /// Dots of two units are eyes, and are never thrown away for being small.
    @Test func smallEyesStay() {
        #expect(PadItem.all(["k": "b", "p": [300, 200, 302, 203], "f": "oval", "c": "ink"]).count == 1 && PadItem.all(["k": "l", "p": [300, 210, 302, 211, 304, 210], "f": "os", "c": "ink"]).count == 1)
    }
    @Test func whoHasNoFaceIsFound() {
        func item(_ limb: Limb.Kind?, _ face: Face.Kind? = nil) -> PadItem { var i = PadItem(shape: .box(CGRect(x: 0.4, y: 0.2, width: 0.1, height: 0.1), round: true), text: "", color: nil, isQuiet: false); i.limb = limb.map { Limb(kind: $0, number: 1, pivot: .zero) }; i.face = face.map { Face(kind: $0, pivot: .zero) }; return i }
        var page = BoardPage(steps: [Step(id: 1, name: "girl", sketch: [item(.head), item(.head, .mouth)]), Step(id: 2, name: "fox", sketch: [item(.head, .eyes), item(.head, .mouth)]), Step(id: 3, name: "tree", sketch: [item(nil)])])
        #expect(page.incomplete([1, 2, 3]).map(\.name) == ["girl"] && page.incomplete([1]).first?.lacks == "eyes" && page.incomplete([2, 3]).isEmpty)
        page.steps.append(Step(id: 4, name: "girl", sketch: [item(.head, .eyes)], on: 1))
        #expect(page.incomplete([1, 2, 3, 4]).isEmpty)
    }
}

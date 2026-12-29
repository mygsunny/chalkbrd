import Foundation
import Testing

/// Boards and settings from another version of the app: they open, and nothing on them is lost.
@Suite struct OtherVersionTests {
    private let folder = StoreFolder()
    private static let id = "411B69EE-D019-4EE1-B474-1534A9AADB09"
    /// A board of one page with a blue and a red box. `more`: fields of the board, the page, a step and a line.
    private func board(_ style: String, board: String = "", page: String = "", step: String = "", line: String = "") -> Data {
        func box(_ x: Double, _ color: String) -> String { #"{"shape":{"box":{"_0":[[\#(x),0.2],[0.3,0.2]],"round":false}},"text":"","color":"\#(color)","isQuiet":false,"isChart":false\#(line)}"# }
        return Data(#"{"format":1,"id":"\#(Self.id)","title":"The Boat","topic":"","style":"\#(style)","said":[]\#(board),"pages":[{"id":"A7CF562B-D16A-4D55-8035-C50F649D6DF9","title":"At sea","photos":[]\#(page),"steps":[{"id":1,"name":"sea","say":"The sea is calm.","sketch":[\#(box(0.1, "blue"))]\#(step)},{"id":2,"name":"boat","say":"","sketch":[\#(box(0.5, "red"))]\#(step)}]}]}"#.utf8)
    }
    private func laid(_ data: Data) throws -> (store: BoardStore, id: UUID) {
        let id = try #require(UUID(uuidString: Self.id))
        try folder.write(card: JSONSerialization.jsonObject(with: JSONEncoder().encode(BoardCard(id: id, title: "Old"))) as! [String: Any], pages: data)
        return (folder.again(), id)
    }

    @Test func aBoardInAnUnknownStyleOpensWithTheFinePen() async throws {
        let (store, id) = try laid(board("hologram")), read = try store.load(id).0
        #expect(read.style == .finePen && read.title == "The Boat" && read.pages[0].items.map(\.color) == [.blue, .red])
        let desk = Desk3(store: store)
        desk.center.open(id)
        #expect(desk.center.problem == nil && desk.center.board == read)
        desk.center.setStyle(.crayon)
        desk.center.save()
        await store.finishWriting()
        let later = try folder.again().load(id).0
        #expect(later.style == .crayon && later.pages == read.pages)
    }
    @Test func aPageSavedWithFieldsThisVersionDoesNotKnowIsAnOrdinaryPage() throws {
        let plain = try JSONDecoder().decode(Board.self, from: board("finePen"))
        let (store, id) = try laid(board("finePen", board: #","mood":{"a":1}"#, page: #","weather":[{"id":1,"wind":2,"paper":"night"}]"#, step: #","scent":1"#, line: #","glitter":1.5"#)), read = try store.load(id).0
        #expect(read == plain && read.pages[0].paper == .light)
        let desk = Desk3(store: store)
        desk.center.open(id)
        #expect(desk.center.problem == nil && desk.center.board == plain)
        #expect(try Pixels(read.pages[0], .finePen).changed(Pixels(BoardPage(), .finePen)) > 2_000)
    }
    @Test func anUnknownStyleCostsNoOtherSetting() throws {
        var saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(Preferences())) as? [String: Any])
        (saved["drawingStyle"], saved["captionScale"]) = ("hologram", 1.5)
        let p = Preferences(saved: try JSONSerialization.data(withJSONObject: saved))
        #expect(p.drawingStyle == .finePen && p.captionScale == 1.5)
    }
    @Test(arguments: ["hologram", ""]) func aNameNobodyKnowsIsTheFinePen(name: String) throws {
        #expect(try JSONDecoder().decode([DrawingStyle].self, from: JSONEncoder().encode([name, "crayon"])) == [.finePen, .crayon])
    }
    @Test func theNineKeepTheirNames() throws {
        #expect(try JSONDecoder().decode([DrawingStyle].self, from: JSONEncoder().encode(DrawingStyle.allCases)) == DrawingStyle.allCases)
        #expect(DrawingStyle.allCases.map(\.rawValue) == ["finePen", "vibrant", "marker", "wobbly", "watercolour", "crayon", "blackboard", "pencil", "detailed"])
    }
}

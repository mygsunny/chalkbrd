import SwiftUI
import Testing

/// What is special about oil paint.
@Suite struct OilArtTests {
    private let art = OilArt()
    private func item(_ m: [String: Any]) throws -> PadItem { try #require(PadItem.all(["k": "l", "f": "cs", "c": "#C06030", "d": "#503A70", "m": "broad", "s": 24].merging(m) { $1 }, art: art.guide).first) }
    private func plan(_ i: PadItem, frame: CGRect? = nil) throws -> OilPlan { try #require(OilStore.plan(ArtStroke(item: i, frame: frame))) }
    private static let body: [Any] = [300, 200, 420, 160, 560, 230, 540, 420, 400, 480, 280, 380]

    /// Moved on the page it is the very same painting, and nothing is worked out again.
    @Test func aMovedThingKeepsItsDabs() throws {
        let one = try item(["p": Self.body]), other = try item(["p": Self.body.enumerated().map { ($1 as! Int) + ($0 % 2 == 0 ? 90 : -40) }])
        #expect(try plan(one) === plan(other))
        #expect(try plan(one) !== plan(item(["p": Self.body, "m": "fur"])))
    }
    /// The brush goes on from where it was: more and more touches, the dark mass first, and each frame only the new ones.
    @Test func paintComesTouchByTouch() throws {
        let p = try plan(item(["p": Self.body])), counts = stride(from: 0.0, through: 1, by: 0.1).map(p.count)
        #expect(counts == counts.sorted() && counts[0] == 0 && counts[5] > counts[2] && counts.last == p.touches.count && p.touches.count > 60)
        guard case .dab(let first) = p.touches[0], case .dab(let last) = p.touches.last else { Issue.record("no dabs"); return }
        #expect(first.wide > last.wide && first.relief < last.relief)
        for t in [0.2, 0.6, 1] { #expect(p.place(t) != nil) }
    }
    /// Skies, hills and long lines stay within what a frame can bear.
    @Test(arguments: OilManner.allCases) func thereAreNeverTooManyTouches(manner: OilManner) throws {
        for s in [1, 60] { for shape in [["k": "b", "f": "rect", "p": [0, 0, 1000, 625]], ["f": "os", "p": [0, 300, 500, 100, 1000, 500]]] as [[String: Any]] {
            let n = try plan(item(shape.merging(["m": manner.rawValue, "s": s]) { $1 })).touches.count
            #expect(n > 0 && n < 9000, "\(manner) \(s): \(n)")
        } }
    }
    /// A full page has no bare place, also at its corners and its edges; what is seen of light has no edge.
    @Test func aSkyCoversThePage() throws {
        let sky = try #require(OilStore.image(plan(item(["k": "b", "f": "rect", "p": [0, 0, 1000, 625], "m": "level"])), drawn: 1, density: 0.5))
        let data = try #require(sky.dataProvider?.data as Data?), w = sky.width, k = Double(w) / 628
        func covers(_ x: Double, _ y: Double) -> Int { Int(data[(Int((y + 14) * k) * w + Int((x + 14) * k)) * 4 + 3]) }
        for (x, y) in [(2.0, 2.0), (598, 2), (2, 373), (598, 373), (300, 2), (300, 373), (300, 180)] { #expect(covers(x, y) > 240, "\(x) \(y)") }
        let glow = try #require(OilStore.image(plan(item(["k": "b", "f": "oval", "p": [100, 100, 500, 500], "m": "glow"])), drawn: 1, density: 0.5)), g = try #require(glow.dataProvider?.data as Data?)
        let middle = Int(g[(glow.height / 2 * glow.width + glow.width / 2) * 4 + 3]), rim = Int(g[(glow.height / 2 * glow.width + glow.width / 14) * 4 + 3])
        #expect(middle > 120 && rim < middle / 3, "\(middle) \(rim)")
    }
    /// A large picture asks for no more pixels than are kept, a small one for as few as it shows.
    @Test func sharpnessHasALimit() {
        let page = CGSize(width: 628, height: 403)
        #expect(OilStore.sharpness(0.5, page) == 0.6 && OilStore.sharpness(5, page) < 2.4 && OilStore.sharpness(5, CGSize(width: 40, height: 40)) == 5)
    }
}

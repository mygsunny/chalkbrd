import CoreGraphics
import Foundation
import Testing

struct BoardTileTests {
    typealias K = BoardKit
    @Test func theGridFillsThePageBelowTheTitle() {
        let all = (1...2).flatMap { r in (1...3).map { Tile.box($0, r) } }
        for (i, a) in all.enumerated() {
            #expect(a.minY > Pad.head && a.maxY < Pad.height && a.minX > 0 && a.maxX < 1)
            for b in all.dropFirst(i + 1) { #expect(!a.intersects(b)) }
        }
        #expect(K.near(Tile.box(1, 1, 3, 2), all.dropFirst().reduce(all[0]) { $0.union($1) }))
        #expect(K.near(Tile.box(2, 1, 2, 1), all[1].union(all[2])))
    }
    @Test func placesAreKeptOnTheGrid() {
        #expect(Tile(id: 1, [3, 2, 3, 2])?.at == [3, 2, 1, 1])
        #expect(Tile(id: 1, [2, 1, 9, 9])?.cells == [2, 3, 5, 6])
        for bad in [[], [1, 1, 1], [0, 1, 1, 1], [4, 1, 1, 1], [1, 3, 1, 1], [1, 1, 0, 1], [1, 1, 1, -1]] { #expect(Tile(id: 1, bad) == nil) }
    }
    @Test func aTakenPlaceIsAnsweredWithAFreeOne() {
        let one = K.tile(1, [1, 1, 2, 1])
        #expect(Tile.free(K.tile(2, [3, 1, 1, 1]), beside: [one])?.at == [3, 1, 1, 1])
        #expect(Tile.free(K.tile(2, [1, 1, 2, 1]), beside: [one])?.at == [1, 2, 2, 1])
        // No room for four: smaller, and on nothing.
        let less = Tile.free(K.tile(2, [1, 1, 2, 2]), beside: [one])
        #expect(less.map { $0.cells.isDisjoint(with: one.cells) } == true)
        // Its own tiles are not in its way.
        #expect(Tile.free(K.tile(1, [1, 1, 3, 2]), beside: [one])?.at == [1, 1, 3, 2])
        #expect(Tile.free(K.tile(2, [1, 1, 1, 1]), beside: [K.tile(1, [1, 1, 3, 2])]) == nil)
    }

    // MARK: Photos

    private let sheet = CGRect(x: 0, y: 0, width: 1, height: Pad.height).insetBy(dx: -0.0001, dy: -0.0001)
    @Test func aPhotoGoesOnTheLeftOfAnEmptyPage() {
        let r = Photo.place(width: 4000, height: 3000, on: BoardPage())
        #expect(r.minX < 0.05 && r.width == 0.44 && r.minY >= Pad.head)
        #expect(abs(r.height / r.width - 0.75) < 0.001)
    }
    @Test func aSecondPhotoGoesWhereThereIsRoom() {
        var page = BoardPage(steps: [K.step(1, "house", [K.box(20, 80, 480, 600)])])
        let a = Photo.place(width: 100, height: 100, on: page)
        #expect(a.minX > 0.5)
        page.photos = [Photo(box: a)]
        let b = Photo.place(width: 100, height: 100, on: page), i = a.intersection(b)
        #expect(b.minX > 0.5 && (i.isNull || i.width * i.height < a.width * a.height * 0.5))
    }
    /// Such as the screenshot of a long web page.
    @Test(arguments: [(100.0, 100.0), (3000, 1000), (1000, 3000), (1200, 24000), (5000, 100), (0, 0)]) func aPhotoOfAnyShapeLiesOnThePage(_ size: (Double, Double)) {
        for page in [BoardPage(), BoardPage(steps: [K.step(1, "x", [K.box(20, 80, 480, 600)])])] { #expect(sheet.contains(Photo.fitted(Photo.place(width: size.0, height: size.1, on: page)))) }
    }
    @Test func aPhotoThatIsPulledStaysOnThePageInItsProportions() {
        #expect(Photo.fitted(CGRect(x: 0.2, y: 0.2, width: 0.3, height: 0.2)) == CGRect(x: 0.2, y: 0.2, width: 0.3, height: 0.2))
        for r in [CGRect(x: -1, y: -1, width: 0.3, height: 0.2), CGRect(x: 0.9, y: 0.6, width: 0.3, height: 0.2), CGRect(x: 0, y: 0, width: 3, height: 2), CGRect(x: 0.5, y: 0.5, width: 0.001, height: 0.001), CGRect(x: 0, y: 0, width: 0.1, height: 5)] {
            let f = Photo.fitted(r)
            #expect(sheet.contains(f))
            #expect(abs(f.height / f.width - r.height / r.width) < 0.001 * r.height / r.width)
        }
        #expect(abs(Photo.fitted(CGRect(x: 0.5, y: 0.5, width: 0.001, height: 0.001)).width - Photo.least) < 0.0001)
    }
}

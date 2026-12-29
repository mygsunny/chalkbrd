import CoreGraphics
import Testing

struct PhotoTests {
    typealias K = BoardKit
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

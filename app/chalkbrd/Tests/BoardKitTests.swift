import CoreGraphics
import Foundation

/// What the tests of the board share: strokes, pages and answers in few words.
enum BoardKit {
    static func line(_ p: [Double], closed: Bool = false, color: LessonColor? = nil) -> PadItem {
        PadItem(shape: .line(stride(from: 0, to: p.count - 1, by: 2).map { CGPoint(x: p[$0] / 1000, y: p[$0 + 1] / 1000) }, tip: false, closed: closed, smooth: false), text: "", color: color, isQuiet: false)
    }
    static func box(_ l: Double, _ t: Double, _ r: Double, _ b: Double, _ color: LessonColor? = nil, solid: Bool = false) -> PadItem {
        var out = PadItem(shape: .box(CGRect(x: l / 1000, y: t / 1000, width: (r - l) / 1000, height: (b - t) / 1000), round: false), text: "", color: color, isQuiet: false)
        out.solid = solid ? true : nil
        return out
    }
    static func text(_ x: Double, _ y: Double, _ words: String) -> PadItem { PadItem(shape: .text(at: CGPoint(x: x / 1000, y: y / 1000), centred: true, big: false), text: words, color: nil, isQuiet: false) }
    static func step(_ id: Int, _ name: String, _ sketch: [PadItem], tile: Int? = nil) -> Step { Step(id: id, name: name, sketch: sketch, tile: tile) }
    /// What an answer asks for, such as {"k":"move",...}.
    static func stroke(_ json: String) -> [PadItem] { PadItem.all(PartialObject.value(json) as! [String: Any]) }
    static func tile(_ id: Int, _ at: [Int]) -> Tile { Tile(id: id, at)! }
    static func board(_ pages: BoardPage...) -> Board { var b = Board(); b.pages = pages; return b }

    static func mark(page: Int = 0, tile: Int? = nil, at: [Int] = [], title: String = "", name: String = "", say: String = "", _ draw: String...) -> String {
        "{\"page\":\(page)," + (tile.map { "\"tile\":\($0),\"at\":\(at)," } ?? "") + "\"title\":\"\(title)\",\"name\":\"\(name)\",\"say\":\"\(say)\",\"draw\":[\(draw.joined(separator: ","))]}"
    }
    static func answer(_ marks: String...) -> String { "{\"act\":\"draw\",\"to\":0,\"marks\":[\(marks.joined(separator: ","))],\"title\":\"\",\"topic\":\"\"}" }
    static func b(_ l: Int, _ t: Int, _ r: Int, _ b: Int, _ c: String = "ink") -> String { #"{"k":"b","p":[\#(l),\#(t),\#(r),\#(b)],"f":"rect","c":"\#(c)"}"# }
    static func l(_ p: Int..., f: String = "o", c: String = "ink") -> String { #"{"k":"l","p":\#(p),"f":"\#(f)","c":"\#(c)"}"# }

    struct Result { var board: Board, reply: Reply, events: [Reply.Event] }
    /// Gives an answer to a board as the app does. `chunk`: so many letters at a time. Nil: every step only when it is whole.
    static func feed(_ json: String, to board: Board, current: Int = 0, chunk: Int? = nil) -> Result {
        var out = Result(board: board, reply: Reply(board, current: board.pages[current].id), events: []), reader = PartialObject(), serial = board.highest
        func next() -> Int { serial += 1; return serial }
        let all = Array(json), size = chunk ?? all.count
        for from in stride(from: 0, to: all.count, by: size) {
            for piece in reader.push(String(all[from..<min(all.count, from + size)])) { out.events += out.reply.take(piece, &out.board, next: next) }
            if chunk != nil, let piece = reader.unfinished() { out.events += out.reply.take(unfinished: piece, &out.board, next: next) }
        }
        return out
    }
    /// A board without what is new every time.
    struct Plain: Equatable { var titles: [String], tiles: [[Tile]?], steps: [[Step]] }
    static func plain(_ b: Board) -> Plain { Plain(titles: b.pages.map(\.title), tiles: b.pages.map(\.tiles), steps: b.pages.map { $0.steps.enumerated().map { i, s in var s = s; s.id = i; return s } }) }
    /// The numbers of what is still seen on a page.
    static func seen(_ p: BoardPage) -> [PadItem] { p.lines.joined().sorted().map { p.items[$0] } }
    static func near(_ a: CGRect, _ b: CGRect, _ off: Double = 0.0001) -> Bool { [a.minX - b.minX, a.minY - b.minY, a.maxX - b.maxX, a.maxY - b.maxY].allSatisfy { abs($0) < off } }
}

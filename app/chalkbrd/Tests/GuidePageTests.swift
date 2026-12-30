import SwiftUI
import Testing
@testable import chalkbrd

/// The instructions on an empty page are things like all others, and still nothing of one's own.
@Suite(.serialized) struct GuidePageTests {
    init() {
        func read(_ name: String) -> [String: BoardPage] { let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Resources/Guide/\(name).json"); return try! JSONDecoder().decode([String: BoardPage].self, from: Data(contentsOf: file)) }
        if GuideLook.pictures.isEmpty { (GuideLook.pictures, GuideLook.artPictures) = (read("guide"), read("guide-arts")) }
    }
    private static let keys = [("⌃", "control"), ("⇧", "shift")]
    private func look(_ style: DrawingStyle, grid: Bool = false, keys: [(String, String)] = Self.keys, shows: Bool = true) -> GuideLook { GuideLook(style: style, keys: keys, showsKeys: shows, isGrid: grid) }
    private func desk(store: BoardStore? = nil) -> Desk3 { let d = Desk3(store: store); d.center.guide = { self.look($0, grid: $1) }; d.center.updateDemo(); return d }
    private func ball(_ id: Int = 1) -> Step { Step(id: id, name: "ball", sketch: [PadItem(shape: .box(CGRect(x: 0.4, y: 0.3, width: 0.1, height: 0.1), round: true), text: "", color: .red, isQuiet: false)]) }
    private func at(_ c: BoardCenter, _ name: String) throws -> Layer { try #require(c.page.layers.first { $0.name == name }) }

    /// In every style: all of it on the page, words beside each other and not on each other, each picture and each line of words a thing of its own.
    @Test func itFitsInEveryStyle() {
        for style in DrawingStyle.pens + [.cutPaper, .comic, .pixel, .inkBrush, .clay, .glass, .blueprint, .anime, .chibi, .oil] {
            for (n, look) in [look(style), look(style, grid: true), look(style, shows: false), look(style, keys: [("⌃", "control"), ("⌥", "option"), ("⇧", "shift"), ("⌘", "command")])].enumerated() {
                var p = BoardPage()
                p.steps = look.steps(from: -1000)
                let ids = p.steps.map(\.id), items = p.items, frames = Pad.frames(items, width: Pad.wide, letters: style.art?.letters)
                #expect(Set(ids).count == ids.count && ids.allSatisfy { $0 < 0 && $0 > -2000 } && p.layers.count > (style.takesHand ? 26 : 11) - (n == 2 ? 2 : 0) && p.layers.allSatisfy { !$0.name.isEmpty })
                for l in p.layers { #expect(l.box.minX > -0.03 && l.box.maxX < 1.03 && l.box.minY > 0 && l.box.maxY < Pad.height + 0.005, "\(style) \(n) \(l.name) \(l.box)") }
                // The frame is a little wider than what is written in it.
                let words = items.indices.filter { !items[$0].text.isEmpty }.compactMap { i in frames[i].map { (items[i].text, $0.insetBy(dx: min($0.width / 4, 7 + $0.width * 0.09), dy: $0.height * 0.2)) } }
                for (i, a) in words.enumerated() { for b in words[(i + 1)...] { #expect(!a.1.intersects(b.1), "\(style) \(n): \(a.0) on \(b.0)") } }
            }
        }
    }
    /// The keys look the same in every style and are no things: nobody can move, copy or delete them, and the words beside them leave them room.
    @Test func theKeysStayAsTheyAre() throws {
        let four = [("⌃", "control"), ("⌥", "option"), ("⇧", "shift"), ("⌘", "command")]
        for style in DrawingStyle.pens + [.cutPaper, .comic, .pixel, .inkBrush, .clay, .glass, .blueprint, .anime, .chibi, .oil] {
            for keys in [Self.keys, four] {
                let look = look(style, keys: keys), row = look.row
                var p = BoardPage()
                p.steps = look.steps(from: -1000)
                #expect(row.caps.map(\.name) == keys.map(\.1) && !p.layers.contains { $0.name.hasSuffix("key") })
                #expect(zip(row.caps, row.caps.dropFirst()).allSatisfy { $0.at.x + $0.width / 2 < $1.at.x - $1.width / 2 })
                let words = p.layers.filter { ["Hold", "While you hold them"].contains($0.name) }
                #expect(words.count == 2 && words[0].box.midX < row.caps[0].at.x - row.caps[0].width / 2 && words[1].box.midX > row.caps.last!.at.x + row.caps.last!.width / 2)
            }
        }
        #expect(look(.chalk).row.caps.map(\.size) == look(.clay).row.caps.map(\.size) && look(.chalk, shows: false).row.caps.isEmpty)
        let d = desk(), c = d.center
        #expect(c.page.guideKeys?.count == 2 && c.page.only(c.page.layers[0].id).guideKeys == nil)
        c.listen(.held)
        #expect(c.page.guideKeys == nil)
        c.stopListening("")
        #expect(c.page.guideKeys?.count == 2)
    }
    @Test func theFiguresCanBePosed() throws {
        let d = desk(), c = d.center
        func joints(_ name: String) throws -> [Joint] { c.page.joints(try at(c, name).id) }
        let kid = try joints("Kid"), friend = try joints("Friend"), chalk = try joints("Chalk figure"), cat = try joints("Cat"), dog = try joints("Dog"), drawn = try at(c, "Friend").hasDrawing
        #expect(Set(kid.map(\.kind)).isSuperset(of: [.arm, .head]) && friend.count == 5 && chalk.count == 5 && drawn)
        #expect(Set(cat.map(\.kind)) == [.tail, .head] && Set(dog.map(\.kind)) == [.tail, .head])
        // In an art the chalk is still chalk.
        c.setStyle(.clay)
        let isChalk = try at(c, "Chalk figure").isAsDrawn
        #expect(isChalk)
    }
    /// It fills the page and is nothing: not for the AI, the file, the PDF, or for what a new page is.
    @Test func thePageStillCountsAsEmpty() throws {
        let d = desk(), c = d.center, id = c.pageID
        #expect(c.page.isGuide && c.page.isEmpty && !c.page.isSeen && c.board.isEmpty && c.board.highest == 0 && !c.canUndo)
        #expect(c.board.withoutDemo.pages == [BoardPage(id: id, base: c.page.base)] && c.page.copy.steps.isEmpty)
        c.addPage()
        #expect(c.board.pages.count == 1)
        #expect(Export.pdf(c.board) == nil)
        c.setStoryboard(true)
        #expect(c.page.isGuide && c.page.isStoryboard && c.page.items.contains { $0.text.hasPrefix("Six scenes") })
    }
    /// Things are moved, and everything is forgotten as soon as somebody speaks. When nothing comes of it, it is there again as it was.
    @Test func itIsPlayedWithAndGoes() throws {
        let d = desk(), c = d.center, id = c.pageID, before = c.page
        c.select(try at(c, "Dog").id); c.moveChosen(by: CGPoint(x: -0.1, y: 0.05))
        #expect(c.page != before && c.canUndo && c.board.isEmpty && c.page.isGuide)
        c.undo()
        #expect(c.page.items == before.items && c.canRedo)
        c.redo()
        #expect(c.page.items != before.items && c.page.isGuide)
        c.listen(.held)
        #expect(c.pageID == id && c.page.steps.isEmpty && !c.page.isGuide && !c.canUndo && c.selected == nil)
        c.stopListening("")
        #expect(c.page.isGuide && c.page.items == before.items)
    }
    @Test func whatIsAskedForComesOnABlankPage() async throws {
        let d = desk(), c = d.center, id = c.pageID
        c.select(try at(c, "Cat").id); c.moveChosen(by: CGPoint(x: 0.1, y: 0))
        c.ask("a red ball")
        #expect(c.pageID == id && c.page.steps.isEmpty)
        await d.asked(1)
        #expect(!c.page.isGuide && !BoardPrompt.input(c.board, current: id, words: "a red ball", isOpen: false).contains("eraser also"))
        // Taken back while the AI thinks: the instructions are there again, and there is nothing more to take back.
        c.undo()
        #expect(c.page.isGuide && !c.canUndo)
        c.redo()
        #expect(c.board.pages.count == 1)
        let e2 = desk(), e = e2.center
        e.ask("a red ball")
        await e2.asked(1)
        e.stop()
        #expect(e.page.isGuide && !e.canUndo)
    }
    /// A second page, on a board with something on the first.
    @Test func laterPagesHaveItToo() throws {
        let d = desk(), c = d.center
        c.change("draw") { b in b.pages[0] = b.pages[0].bare; b.pages[0].steps = [self.ball()] }
        #expect(!c.page.isGuide && c.page.layers.count == 1)
        c.addPage()
        #expect(c.board.pages.count == 2 && c.page.isGuide && !c.board.isEmpty && c.board.pages.filter(\.isSeen).count == 1)
        // Tried out and redone here, while the board has something of its own.
        c.select(try at(c, "Kid").id); c.moveChosen(by: CGPoint(x: 0, y: 0.1))
        let moved = c.page.items
        c.undo(); c.redo()
        #expect(c.page.items == moved && c.page.isGuide)
        // The ball is moved: that can be taken back, whatever becomes of the instructions.
        c.turn(to: c.board.pages[0].id)
        c.select(.step(1)); c.moveChosen(by: CGPoint(x: 0.2, y: 0))
        c.listen(.held); c.stopListening("")
        #expect(c.canUndo)
        c.undo()
        #expect(c.board.pages[0].items[0].bounds.minX == 0.4 && c.board.pages.count == 2)
        c.redo()
        #expect(abs(c.board.pages[0].items[0].bounds.minX - 0.6) < 1e-9)
    }
    /// What is one's own does not go under with it, and what is copied from it stays with it.
    @Test func pastingOnIt() throws {
        let d = desk(), c = d.center
        c.paste(c.clip([try at(c, "Dog").id]), named: "duplicate")
        #expect(c.page.isGuide && c.page.layers.count { $0.name == "Dog" } == 2 && c.board.isEmpty)
        var own = BoardPage()
        own.steps = [ball(7)]
        var clip = own.clip([.step(7)])
        clip.style = c.board.style
        #expect(c.paste(clip) && !c.page.isGuide && c.page.layers.map(\.name) == ["ball"] && !c.board.isEmpty)
        c.undo()
        #expect(c.page.isGuide && c.board.isEmpty)
    }
    @Test func itFollowsTheStyleAndTheSettings() throws {
        let d = desk(), c = d.center
        c.setStyle(.finePen)
        let pens = c.page.items
        c.setStyle(.wobbly)
        #expect(c.page.items == pens)
        // A chalk is as thick everywhere, and has lines of its own.
        c.setStyle(.chalk)
        #expect(c.page.isGuide && c.page.items != pens)
        c.setStyle(.comic)
        #expect(c.page.isGuide && c.page.items != pens && c.page.items.contains { $0.paint != nil })
        c.guide = { self.look($0, grid: $1, shows: false) }
        c.updateDemo()
        #expect(c.page.items.contains { $0.text.hasPrefix("Click the microphone") } && !c.page.layers.contains { $0.name == "Hold" })
        // Nobody is signed in, or the chalk is out.
        c.guide = { _, _ in nil }
        c.updateDemo()
        #expect(!c.page.isGuide && c.page.steps.isEmpty)
        c.guide = { self.look($0, grid: $1) }; c.isDrawnOn = { true }
        c.updateDemo()
        #expect(!c.page.isGuide)
    }
    /// Words grow with the frame, wherever they stand.
    @Test func wordsAreMadeLarger() throws {
        var p = BoardPage()
        p.steps = [Step(id: 1, name: "Words", sketch: [PadItem(shape: .text(at: CGPoint(x: 0.5, y: 0.3), centred: true, big: false), text: "Hello there", color: nil, isQuiet: false)])]
        let a = p.layers[0].box
        p.transform(.step(1), by: .zero, scale: 2)
        let b = p.layers[0].box
        #expect(p.items[0].size == 2 && abs(b.width / a.width - 2) < 0.1 && abs(b.height / a.height - 2) < 0.01 && abs(b.midX - a.midX) < 0.001)
        p.transform(.step(1), by: CGPoint(x: 0.1, y: 0))
        #expect(p.items[0].size == 2)
    }
    /// The words of the instructions have a frame that fits them, and it grows with them.
    @Test func framesFitTheWords() throws {
        let d = desk(), c = d.center, id = try at(c, "Title").id, a = try at(c, "Title").box
        #expect(a.minX > 0.3 && a.maxX < 0.7)
        c.select(id); c.moveChosen(by: .zero, scale: 1.4)
        let b = try at(c, "Title").box
        #expect(abs(b.width / a.width - 1.4) < 0.05)
    }
    /// A copy on the grid begins no scene, and a request that waits keeps its blank page.
    @Test func nothingOfItIsLeftBehind() async throws {
        let d = desk(), c = d.center
        c.setStoryboard(true)
        c.paste(c.clip([try at(c, "Dog").id]), named: "duplicate")
        c.listen(.held)
        #expect(c.page.tiles == [] && c.page.steps.isEmpty)
        c.stopListening("")
        #expect(c.page.isGuide)
        // Deleted, and brought back while somebody talks: a blank page then.
        let e2 = desk(), e = e2.center
        e.change("draw") { b in b.pages[0] = b.pages[0].bare; b.pages[0].steps = [self.ball()] }
        e.addPage()
        let id = e.pageID
        e.deletePage(id)
        e.listen(.open)
        e.undo()
        #expect(e.board.pages.count == 2 && !e.board.hasDemo)
        e.stopListening("")
        // Something of one's own without a stroke is not covered.
        let f2 = desk(), f = f2.center
        f.change("title") { $0.pages[0] = $0.pages[0].bare; $0.pages[0].title = "My day" }
        #expect(!f.page.isGuide && f.page.title == "My day")
    }
    @Test func aNewDefaultStyleIsTakenOver() throws {
        let d = desk(), c = d.center
        c.select(try at(c, "Dog").id); c.moveChosen(by: CGPoint(x: 0, y: 0.1))
        c.setStyleQuietly(.clay)
        #expect(c.board.style == .clay && c.page.isGuide && !c.canUndo)
        c.newStyle = { .crayon }
        c.newBoard()
        #expect(c.board.style == .crayon && c.page.isGuide)
    }
    /// Words that stood half beside the page are seen on it, and grow from there.
    @Test func wordsStayWhereTheyAreSeen() throws {
        var p = BoardPage()
        p.steps = [Step(id: 1, name: "One", sketch: [PadItem(shape: .text(at: CGPoint(x: 0.02, y: 0.3), centred: true, big: false), text: "The first name", color: nil, isQuiet: false)])]
        let seen = try #require(Pad.frames(p.items, width: Pad.wide)[0])
        #expect(seen.midX / Pad.wide > 0.05)
        p.transform(.step(1), by: .zero, scale: 1.1)
        let now = try #require(Pad.frames(p.items, width: Pad.wide)[0])
        // From the middle of its frame, so a little to the side, and no jump back to the edge.
        #expect(abs(now.midX - seen.midX) < 8 && p.items[0].size == 1.1)
        // Carried over in another size they go along.
        #expect(abs((p.items[0].mapped(0.5) { $0 }.size ?? 0) - 0.55) < 1e-9)
    }
}

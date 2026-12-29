import AppKit

/// The menus. Each item runs a closure, so that it says itself what it does and when it can.
enum MainMenu {
    private final class Action: NSObject, NSMenuItemValidation {
        let run: () -> Void, can: () -> Bool
        init(_ run: @escaping () -> Void, _ can: @escaping () -> Bool) { (self.run, self.can) = (run, can) }
        @objc func go() { run() }
        func validateMenuItem(_ item: NSMenuItem) -> Bool { can() }
    }
    private static func item(_ title: String, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command, can: @escaping () -> Bool = { true }, _ run: @escaping () -> Void) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: #selector(Action.go), keyEquivalent: key), a = Action(run, can)
        (i.keyEquivalentModifierMask, i.target, i.representedObject) = (mods, a, a)
        return i
    }
    private static func plain(_ title: String, _ action: Selector, _ key: String, _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem { let i = NSMenuItem(title: title, action: action, keyEquivalent: key); i.keyEquivalentModifierMask = mods; return i }
    private static func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let i = NSMenuItem(), m = NSMenu(title: title)
        items.forEach(m.addItem)
        i.submenu = m
        return i
    }
    /// Somebody types: then Undo and Paste are about the text.
    private static var editor: NSTextView? { NSApp.keyWindow?.firstResponder as? NSTextView }
    static func make(_ s: Studio) -> NSMenu {
        // Behind the library nobody sees what happens on the page.
        let onPage = { !s.showsLibrary }
        let bar = NSMenu(), c = s.center, line = NSMenuItem.separator
        bar.addItem(menu("chalkbrd", [plain("About chalkbrd", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""), line(), item("Settings…", ",") { s.showSettings() }, line(),
                                      plain("Hide chalkbrd", #selector(NSApplication.hide(_:)), "h"), plain("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]), line(), plain("Quit chalkbrd", #selector(NSApplication.terminate(_:)), "q")]))
        bar.addItem(menu("File", [item("Type What to Draw", "k") { s.showBoard(); s.showsLibrary = false; s.wantsField += 1 }, line(), item("New Board", "n") { s.newBoard() }, item("Library", "l") { c.save(); s.showsLibrary.toggle(); s.showBoard() }, line(), item("Put a Photo on the Page…", "i", can: onPage) { s.choosePhoto() }, line(),
                                  item("Save as PDF…", "s", can: { !c.board.isEmpty }) { s.exportPDF() }, item("Save as a Movie, GIF or Living Page…", "m", [.command, .shift], can: { !c.board.isEmpty }) { s.exportMovie() }, item("Save This Page as a Picture…", "s", [.command, .shift], can: { !c.page.isEmpty }) { s.exportPicture() }, line(),
                                  item("Print…", "p", can: { !c.board.isEmpty }) { s.printBoard() }, line(), item("Hide the Board", "w") { if NSApp.keyWindow === s.window || NSApp.keyWindow == nil { s.hideBoard() } else { NSApp.keyWindow?.performClose(nil) } }]))
        bar.addItem(menu("Edit", [item("Undo", "z", can: { editor.map { $0.undoManager?.canUndo == true } ?? (onPage() && c.canUndo) }) { if let e = editor { e.undoManager?.undo() } else { c.undo() } },
                                  item("Redo", "z", [.command, .shift], can: { editor.map { $0.undoManager?.canRedo == true } ?? (onPage() && c.canRedo) }) { if let e = editor { e.undoManager?.redo() } else { c.redo() } }, line(),
                                  plain("Cut", #selector(NSText.cut(_:)), "x"), plain("Copy", #selector(NSText.copy(_:)), "c"), item("Paste", "v", can: { editor != nil || onPage() }) { if let e = editor { e.paste(nil) } else if !s.pastePhoto() { c.tell("There is no picture to paste.") } }, plain("Select All", #selector(NSText.selectAll(_:)), "a")]))
        let styles = NSMenuItem(title: "Pen Style", action: nil, keyEquivalent: ""), list = NSMenu()
        for (i, style) in DrawingStyle.pens.enumerated() { list.addItem(item(style.title, "\(i + 1)", [.command, .option], can: onPage) { c.setStyle(style) }) }
        styles.submenu = list
        bar.addItem(menu("Page", [item("New Page", "n", [.command, .shift], can: onPage) { c.addPage() }, item("Duplicate Page", "d", can: { onPage() && !c.page.isEmpty }) { c.duplicatePage(c.pageID) }, item("Delete Page", can: onPage) { c.deletePage(c.pageID) }, line(),
                                  item("Next Page", String(UnicodeScalar(NSRightArrowFunctionKey)!), can: { editor != nil || onPage() && c.number < c.board.pages.count }) { if let e = editor { e.moveToEndOfLine(nil) } else { c.turn(by: 1) } }, item("Previous Page", String(UnicodeScalar(NSLeftArrowFunctionKey)!), can: { editor != nil || onPage() && c.number > 1 }) { if let e = editor { e.moveToBeginningOfLine(nil) } else { c.turn(by: -1) } }, line(),
                                  styles, line(), item("Read It to Me", "r", can: onPage) { c.readAloud() }, item("Stop Drawing", ".", can: { c.isBusy || !c.jobs.isEmpty }) { c.stop() }]))
        let picked = { onPage() && c.selected != nil }
        func move(_ to: @escaping (Int, Int) -> Int) -> () -> Void { { if let id = c.selected, let i = c.layers.firstIndex(where: { $0.id == id }) { c.arrangeLayer(id, to: to(i, c.layers.count)) } } }
        bar.addItem(menu("Layer", [item("Bring to Front", "]", [.command, .shift], can: picked, move { _, n in n - 1 }), item("Bring Forward", "]", can: picked, move { i, _ in i + 1 }), item("Send Backward", "[", can: picked, move { i, _ in i - 1 }), item("Send to Back", "[", [.command, .shift], can: picked, move { _, _ in 0 }), line(),
                                   item("Hide or Show", "h", [.command, .control], can: picked) { if let id = c.selected { c.hideLayer(id, c.page.hidden?.contains(id) != true) } }, item("Remove", String(UnicodeScalar(NSBackspaceCharacter)!), [], can: { picked() && editor == nil }) { if let id = c.selected { c.removeLayer(id) } }]))
        bar.addItem(menu("View", [item("Show Pages", "s", [.command, .control]) { s.showsStrip.toggle() }, item("Show Layers", "l", [.command, .control], can: onPage) { s.showsLayers.toggle() }]))
        return bar
    }
}

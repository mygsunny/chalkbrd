#if DEBUG
import AVFoundation
import AppKit
import SpriteKit
@testable import ProviderKit
import SwiftUI

/// Plays recorded answers instead of asking the AI, one after the other: `CHALK_REPLAY=/folder` with 1.ndjson, 2.ndjson and so on, each line {"ms":…,"delta":…}.
@MainActor final class ReplayProvider: GenerationProvider {
    let folder: URL, speed: Double
    @MainActor private static var count = 0
    nonisolated let displayName = "Recording"
    nonisolated let signOutWarning: String? = nil
    init(_ folder: URL, speed: Double) { (self.folder, self.speed) = (folder, speed) }
    static var fromEnvironment: ReplayProvider? { let e = ProcessInfo.processInfo.environment; return e["CHALK_REPLAY"].map { ReplayProvider(URL(filePath: $0, directoryHint: .isDirectory), speed: e["CHALK_REPLAY_SPEED"].flatMap(Double.init) ?? 1) } }
    func connect() async throws {}
    func state() async -> ConnectionState { .connected(version: "recording") }
    func updates() async -> AsyncStream<ProviderUpdate> { AsyncStream { $0.yield(.connection(.connected(version: "recording"))); $0.yield(.account(.signedIn(plan: "pro"))) } }
    func account() async throws -> AccountState { .signedIn(plan: "pro") }
    func models() async throws -> [ProviderModel] { [ProviderModel(id: "recorded", name: "Recorded", summary: "", efforts: [.init(id: "medium", name: "Medium", summary: "")], defaultEffort: "medium", tiers: [], isDefault: true)] }
    func usageLimits() async throws -> UsageLimits { UsageLimits(included: true, limits: []) }
    func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { throw ProviderError(.signInFailed) }
    func waitForSignIn(_ id: String) async throws -> AccountState { .signedIn(plan: "pro") }
    func cancelSignIn(_ id: String) async {}
    func cancel(_ id: GenerationRequest.ID) async {}
    func release(threadID: String) async {}
    func restart() async throws {}
    func shutdown() async {}
    func diagnostics() async -> String { "" }
    private func next() -> URL { Self.count += 1; return folder.appending(path: "\(Self.count).ndjson") }
    nonisolated func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        AsyncThrowingStream { out in
            let task = Task { @MainActor in
                do {
                    let file = self.next()
                    guard FileManager.default.fileExists(atPath: file.path) else { throw ProviderError(.busy) }
                    out.yield(.started(threadID: request.id.uuidString, model: request.model))
                    var text = "", last = 0.0
                    for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") {
                        guard let event = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any], let delta = event["delta"] as? String else { continue }
                        let ms = event["ms"] as? Double ?? 0
                        if ms - last > 8 * speed { try await Task.sleep(for: .milliseconds((ms - last) / speed)); last = ms }
                        text += delta
                        out.yield(.delta(delta))
                    }
                    out.yield(.finished(GenerationResult(text: text, threadID: request.id.uuidString, model: request.model, usage: nil)))
                    out.finish()
                } catch { out.finish(throwing: error) }
            }
            out.onTermination = { _ in task.cancel() }
        }
    }
}

/// With `CHALK_SILENT=1`: takes as long as speaking would, without a sound. The narrator's own log, printed by `spoken`, has the texts.
final class SilentVoice: Voice {
    var onEnd: () -> Void = {}
    private var speaking: Task<Void, Never>?
    func speak(_ phrases: [Phrase], rate: Double) {
        stop()
        let seconds = phrases.reduce(0.25) { $0 + Double($1.text.count) / ($1.isChinese ? 4.5 : 15) } / rate
        speaking = Task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { onEnd() }
        }
    }
    func stop() { speaking?.cancel() }
}

/// Lets a developer drive and look at the app without touching the mouse or keyboard: with `CHALK_DEBUG=/folder` it carries out the lines of
/// `/folder/in`, writes `/folder/done` after them, and puts pictures of its own window there.
enum DebugHook {
    static func start(_ studio: Studio) {
        guard let path = ProcessInfo.processInfo.environment["CHALK_DEBUG"] else { return }
        let folder = URL(filePath: path, directoryHint: .isDirectory), input = folder.appending(path: "in")
        watchStalls()
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let text = try? String(contentsOf: input, encoding: .utf8) else { continue }
                try? FileManager.default.removeItem(at: input)
                for line in text.split(separator: "\n") {
                    let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
                    await run(parts[0], parts.count > 1 ? parts[1] : "", studio, folder)
                }
                try? Data().write(to: folder.appending(path: "done"))
            }
        }
    }
    /// How long the main thread was held up, when it was for more than a few frames.
    private static func watchStalls() {
        Thread.detachNewThread {
            while true {
                let asked = Date.now, sign = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { sign.signal() }
                sign.wait()
                let held = Date.now.timeIntervalSince(asked)
                if held > 0.05 { Log.line("stall \(Int(held * 1000)) ms") }
                Thread.sleep(forTimeInterval: 0.008)
            }
        }
    }
    private static func run(_ verb: String, _ rest: String, _ s: Studio, _ folder: URL) async {
        let c = s.center
        if ["open", "page", "reopen"].contains(verb) { Log.line("do \(verb) \(rest)") }
        switch verb {
        case "wait": try? await Task.sleep(for: .seconds(Double(rest) ?? 1))
        case "ask": Log.line("asked \(rest)"); c.ask(rest)
        // Until all is written, drawn and said, at most so many seconds.
        case "idle":
            let end = Date.now.addingTimeInterval(Double(rest) ?? 120)
            var calm = 0
            while Date.now < end, calm < 8 { try? await Task.sleep(for: .milliseconds(100)); calm = c.isBusy || !c.pending.isEmpty || c.narrator.isSpeaking ? 0 : calm + 1 }
            Log.line("idle \(calm >= 8)")
        // `tell 2.5 a story`: said into the open microphone at that many words a second, as a recogniser would hand it over: a tail that is settled at the end of a sentence.
        case "tell":
            let parts = rest.split(separator: " ", maxSplits: 1), rate = Double(parts[0]) ?? 2.5
            var settled = "", tail = "", sound = ProcessInfo.processInfo.systemUptime
            let old = c.lastSound
            c.lastSound = { sound }
            c.listen(.open)
            for word in parts[1].split(separator: " ") {
                // "…" is a pause of two seconds.
                if word == "…" { settled = LiveFeed.join(settled, tail); tail = ""; c.hear(settled: settled, tail: ""); try? await Task.sleep(for: .seconds(2)); continue }
                sound = ProcessInfo.processInfo.systemUptime
                tail = LiveFeed.join(tail, String(word))
                Log.line("word \(word)")
                if word.last.map({ ".!?".contains($0) }) == true { settled = LiveFeed.join(settled, tail); tail = "" }
                c.hear(settled: settled, tail: tail)
                try? await Task.sleep(for: .seconds(1 / rate))
            }
            c.stopListening(LiveFeed.join(settled, tail))
            c.lastSound = old
        // A recording through the whole way of the microphone.
        case "mic":
            Microphone.recording = URL(filePath: rest)
            s.toggleMicrophone()
        case "mic-end": s.toggleMicrophone()
        // A recording as if the keys were held while it was said; or, with "open", told as a story. What was understood is only written into the log.
        case "dictate":
            let n = rest.split(separator: " ").map(String.init)
            guard let f = n.first, let sound = try? AVAudioFile(forReading: URL(filePath: f)) else { return Log.line("no recording") }
            Microphone.recording = URL(filePath: f)
            let ear = Ear()
            if !n.contains("mac") { ear.writer = n.contains("broken") ? { { _, _, _ in throw ProviderError(.network) } } : s.ear.writer }
            ear.onWords = { a, b in Log.line("dictated so far \(a) | \(b)") }
            do { try await ear.start() } catch { return Log.line("ear \(error)") }
            if n.contains("open") { ear.goOn() }
            try? await Task.sleep(for: .seconds(Double(sound.length) / sound.processingFormat.sampleRate + 0.1))
            let start = ContinuousClock.now, text = await ear.finish()
            Log.line("dictated \((ContinuousClock.now - start) / .milliseconds(1)) ms \(URL(filePath: f).lastPathComponent) | \(text)")
            Microphone.recording = nil
        case "careful": let n = rest.split(separator: " "); c.careful = { (n.first.map(String.init), n.count > 1 ? Int(n[1]) ?? 1 : 1, n.count > 2) }
        // With an API key in place of the sign-in: "with-key on|off"; "key words" keeps one in the memory of this copy alone.
        case "with-key": s.preferences.value.usesKey = rest != "off"; try? await Task.sleep(for: .seconds(2)); Log.line("account \(s.account.title) | \(s.account.detail) | \(s.account.models.map(\.id))")
        case "key": s.account.keep(key: rest.isEmpty ? nil : rest); try? await Task.sleep(for: .seconds(3)); Log.line("account \(s.account.title) | \(s.account.detail)")
        case "models": for m in (try? await s.account.currentModels()) ?? [] { Log.line("model \(m.id) efforts \(m.efforts.map(\.id).joined(separator: ",")) tiers \(m.tiers.map(\.id).joined(separator: ",")) default \(m.isDefault)") }
        case "look-again": c.lookAgain()
        case "choose-look": if let d = try? Data(contentsOf: URL(filePath: rest)), let i = Picture.image(from: d) { s.preferences.value.sharesPhotos = true; s.bringToLife(i, then: "they sit down") }
        case "in-style": if let t = try? String(contentsOf: URL(filePath: rest), encoding: .utf8) { c.newBoard(.copied); c.beginLike(t) }
        case "life":
            let part = rest.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            if let data = try? Data(contentsOf: URL(filePath: part[0])), let image = Picture.image(from: data), let jpeg = await Picture.jpeg(image) { c.bringToLife(image, jpeg, then: part.count > 1 ? part[1] : "", as: part.count > 2 ? PaintedLook(rawValue: part[2]) : nil) }
        // "paint out.png | one.jpg, two.jpg | words": the image tool alone, for the samples of the looks.
        case "paint":
            let part = rest.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            if part.count == 3, let painter = c.painter { if painter.model.isEmpty { painter.model = c.choice().resolved(in: (try? await c.models()) ?? []).model ?? "" }; do { try await painter.paint(part[2], part[1].split(separator: ",").compactMap { try? Data(contentsOf: URL(filePath: $0.trimmingCharacters(in: .whitespaces))) }).write(to: URL(filePath: part[0])) } catch { Log.line("paint failed \(error)") } }
        case "look": if let l = PaintedLook(rawValue: rest) { s.paint(in: l) }
        case "photo": s.add(photoFile: URL(filePath: rest)); try? await Task.sleep(for: .seconds(1.5))
        case "move-photo": let n = rest.split(separator: " ").compactMap { Double($0) }; if let p = c.page.photos.last, n.count == 3 { c.movePhoto(p.id, to: CGRect(x: n[0], y: n[1], width: n[2], height: n[2] * p.box.height / p.box.width)) }
        case "style": if let x = DrawingStyle(rawValue: rest) { c.setStyle(x) }
        case "storyboard": c.setStoryboard(rest != "off")
        case "page": c.perform(.page(Int(rest) ?? 1))
        case "add-page": c.addPage()
        case "strip": s.showsStrip = rest != "off"
        case "begin": if let x = DrawingStyle(rawValue: rest) { s.newBoard(x); c.setStyle(x) }
        // The film of the page, or how it lives, as pictures at these moments: "film name 0 1.5 3".
        case "film":
            // CHALK_FILM: how many dots wide.
            let wide = Double(ProcessInfo.processInfo.environment["CHALK_FILM"] ?? "") ?? 900
            let n = rest.split(separator: " ").map(String.init), page = c.page
            if let name = n.first, let scene = await StageScene.make(page, film: page.film, isLive: s.preferences.value.livesOn, style: c.board.style, width: wide, scale: 1, photo: s.photo) {
                let v = SKView(frame: CGRect(x: 0, y: 0, width: wide, height: wide * Pad.height)); v.allowsTransparency = true
                scene.size = v.frame.size
                for m in n.dropFirst() { guard let t = Double(m) else { continue }; scene.still(at: t); if let image = v.texture(from: scene, crop: CGRect(origin: .zero, size: v.frame.size))?.cgImage() {
                    let all = ImageRenderer(content: ZStack { PaperView(paper: c.paper, style: c.board.style, k: wide / Pad.wide); Image(decorative: image, scale: 1).resizable().frame(width: wide, height: wide * Pad.height); ArtFinish(style: c.board.style, k: wide / Pad.wide) }.frame(width: wide, height: wide * Pad.height))
                    if let out = all.cgImage { try? NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name)-\(m).png")) } } }
            } else { Log.line("film none") }
        // A click into the window of the styles, in its points from the top left.
        case "press":
            let n = rest.split(separator: " ").compactMap { Double($0) }
            guard n.count >= 2, let w = NSApp.windows.last(where: { $0.title == "Styles" }), let v = w.contentView else { return }
            // A third number: scrolled by so much instead.
            if n.count > 2 { func scroll(_ v: NSView) { if let s = v as? NSScrollView { s.contentView.scroll(to: NSPoint(x: 0, y: n[2])); s.reflectScrolledClipView(s.contentView) } else { v.subviews.forEach(scroll) } }; scroll(v); return }
            for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] { if let e = NSEvent.mouseEvent(with: kind, location: NSPoint(x: n[0], y: v.bounds.height - n[1]), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { w.sendEvent(e) } }
        case "picker": s.picksStyle = rest != "off"
        case "styles": let w = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false); w.title = "Styles"; w.isReleasedWhenClosed = false; w.contentView = NSHostingView(rootView: StylePicker(studio: s) { w.orderOut(nil) }); w.setContentSize(w.contentView!.fittingSize); w.orderBack(nil)
        // "movie movie|gif|page name [one] [plain] [said] [music]": 720p, waits until it is there and says how long it took.
        case "movie":
            let n = rest.split(separator: " ").map(String.init)
            if n.count > 1, let kind = MovieOrder.Kind(rawValue: n[0]) {
                let start = ContinuousClock.now
                if let spoken = ProcessInfo.processInfo.environment["CHALK_SAY"] {
                    // In a silent copy nothing was read aloud: the Mac's own voice, straight into files.
                    for text in s.center.board.pages.flatMap(\.steps).map({ Narrator.Line($0.say).text }) where !text.isEmpty && s.memory.clip(text) == nil {
                        let file = folder.appending(path: "say.wav"), p = Process()
                        (p.executableURL, p.arguments) = (URL(filePath: "/usr/bin/say"), ["-v", spoken, "-o", file.path, "--data-format=LEF32@24000", text])
                        try? p.run(); p.waitUntilExit()
                        if let f = try? AVAudioFile(forReading: file), let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil, let d = b.floatChannelData?[0] { s.memory.keep(text, Array(UnsafeBufferPointer(start: d, count: Int(b.frameLength)))) }
                    }
                }
                s.make(MovieOrder(kind: kind, isWhole: !n.contains("one"), lines: n.dropFirst(2).compactMap { Int($0) }.first ?? 720, isHEVC: n.contains("hevc"), hasCards: !n.contains("plain"), hasSubtitles: n.contains("said"), hasMusic: n.contains("music")), to: folder.appending(path: n[1]))
                while s.movie != nil { try? await Task.sleep(for: .milliseconds(50)) }
                Log.line("movie \(n[1]) in \(ContinuousClock.now - start)")
            }
        // The title and the end as they lie before and after the story; a drawing made with a pen in all pens. "cards a longer title" tries another one.
        // The title and the end of the open board in its own style.
        case "movie-card":
            let size = CGSize(width: 1200, height: 750), page = c.board.pages[0].beforeFilm ?? c.board.pages[0]
            for card in [MovieCard.title(c.board), .end(c.board)].compactMap({ $0 }) {
                guard let ground = card.ground(page, c.board.style, size, photo: s.photo) else { continue }
                let all = card.lines(page, c.board.style, size)
                if let out = MovieCard.picture(ZStack { ForEach(Array(([ground] + all).enumerated()), id: \.offset) { Image(decorative: $0.element, scale: 1) } }, size) { try? NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(rest)-\(card.kind == .end ? "end" : "title").png")) }
            }
        case "cards":
            var board = c.board
            if !rest.isEmpty { board.title = rest }
            for style in board.style.isArt ? [board.style] : DrawingStyle.pens { for card in [MovieCard.title(board), .end(board)].compactMap({ $0 }) {
                let size = CGSize(width: 768, height: 480), page = board.pages[0]
                guard let ground = card.ground(page, style, size, photo: s.photo) else { continue }
                let all = card.lines(page, style, size)
                if let out = MovieCard.picture(ZStack { ForEach(Array(([ground] + all).enumerated()), id: \.offset) { Image(decorative: $0.element, scale: 1) } }, size) { try? NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "card-\(style.rawValue)-\(card.kind).png")) }
            } }
        // What lies below the name in the save panel, as a picture.
        case "movie-form":
            for k in MovieOrder.Kind.allCases { let w = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.contentView = NSHostingView(rootView: MovieForm(order: MovieOrder(kind: k, isHEVC: k == .movie), hasPages: true) { _ in }); w.setContentSize(w.contentView!.fittingSize); w.orderBack(nil); try? await Task.sleep(for: .milliseconds(300)); shot(w, folder.appending(path: "form-\(k.rawValue).png")); w.orderOut(nil) }
        case "again": c.playAgain()
        // How they move from now on; "moves lively again" plays the film of every page anew that way.
        case "moves":
            let n = rest.split(separator: " ")
            s.preferences.value.movesLively = n.first == "lively"
            if n.last == "again" { c.moveAnew(calm: n.first != "lively") }
        case "layers": s.showsLayers = rest != "off"
        // "move-thing dx dy": what is picked is dragged that far, in thousandths of the page, and put down as the mouse does it.
        case "titles": s.preferences.value.showsTitles = rest != "off"
        case "handles-style": s.preferences.value.handlesInStyle = rest != "off"
        case "handles": s.preferences.value.handleStrength = Double(rest) ?? 0.35
        case "name-size": s.preferences.value.nameSize = Double(rest) ?? 44
        case "move-thing":
            let n = rest.split(separator: " ").compactMap { Double($0).map { $0 / 1000 } }
            if n.count == 2, let id = c.selected, let box = c.layers.first(where: { $0.id == id })?.box {
                for i in 1...20 { c.dragged = (id, CGPoint(x: n[0] * Double(i) / 20, y: n[1] * Double(i) / 20), 1, 0, box); try? await Task.sleep(for: .milliseconds(16)) }
                try? await Task.sleep(for: .milliseconds(200))
                Log.line("dropped")
                if let d = c.dragged { c.dragged = nil; c.moveLayer(d.id, by: d.by) }
            }
        case "flip": if let id = c.selected { c.flipLayer(id, isUpsideDown: rest == "down") }
        case "turn-thing": if let id = c.selected, let a = Double(rest) { c.turnLayer(id, by: a * .pi / 180) }
        case "hold-turn": if let id = c.selected, let a = Double(rest), let box = c.layers.first(where: { $0.id == id })?.box { c.dragged = a == 0 ? nil : (id, .zero, 1, a * .pi / 180, box) }
        case "joints": if let id = c.selected, let w = s.window { let f = s.hand.frame; for j in c.page.joints(id) { Log.line("joint \(j.id) at \(Int(f.minX + j.tip.x * f.width)) \(Int(f.minY + j.tip.y * f.width)) of \(Int(w.frame.width)) pivot \(Int(f.minX + j.pivot.x * f.width)) \(Int(f.minY + j.pivot.y * f.width)) lines \(j.lines.sorted())") } }
        // "keystroke a command" or "keystroke c control": pressed on the board, through the queue as from a keyboard.
        case "keystroke":
            let n = rest.split(separator: " ").map(String.init), codes: [String: UInt16] = ["a": 0, "c": 8, "x": 7, "v": 9, "d": 2, "z": 6, "y": 16]
            var flags: NSEvent.ModifierFlags = []
            if n.contains("command") { flags.insert(.command) }; if n.contains("control") { flags.insert(.control) }; if n.contains("shift") { flags.insert(.shift) }
            if let k = n.first, let code = codes[k], let w = s.window, let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: k, charactersIgnoringModifiers: k, isARepeat: false, keyCode: code) { if !(NSApp.mainMenu?.performKeyEquivalent(with: e) == true && flags.contains(.command)) { NSApp.postEvent(e, atStart: false) }; try? await Task.sleep(for: .milliseconds(250)) }
            Log.line("key \(rest) picked \(c.chosen.count) of \(c.layers.count): \(c.layers.map(\.name))")
        case "tilt": Log.line("tilt \(c.page.tilt(c.chosen) * 180 / .pi)"); if let b = c.layers.first(where: { $0.id == c.selected })?.box, let w = s.window { let f = s.hand.frame; Log.line("knob \(Int(f.minX + b.maxX * f.width + 19)) \(Int(f.minY + b.minY * f.width - 19)) middle \(Int(f.minX + b.midX * f.width)) \(Int(f.minY + b.midY * f.width)) \(Int(w.frame.width))") }
        case "original": if let id = c.selected { c.showDrawing(id, rest != "off") }
        case "remove": if let id = c.selected { c.removeLayer(id) }
        case "pick": c.select(c.layers.last { $0.name.localizedCaseInsensitiveContains(rest) }?.id)
        case "arrange": let p = rest.split(separator: " "); if let id = c.selected, let n = p.first.flatMap({ Int($0) }) { c.arrangeLayer(id, to: n) }
        case "library": c.save(); await s.store.finishWriting(); s.showsLibrary = rest != "off"
        // As if the pointer were so far below the upper edge; without a number only what is seen of the bar is written down.
        case "bar":
            guard let bar = (s.window?.delegate as? BoardWindowController)?.bar else { return }
            if let n = Double(rest) { bar.pointer(at: n); try? await Task.sleep(for: .seconds(1)) }
            Log.line("bar seen \(bar.isShown) alpha \(bar.alpha) | pointer \(NSEvent.mouseLocation) window \(s.window?.frame ?? .zero) \(s.window?.windowNumber ?? 0) there \(NSWindow.windowNumber(at: NSEvent.mouseLocation, belowWindowWithWindowNumber: 0))")
        // An event of the pointer for this window alone, by the way macOS brings it; the real pointer stays where it is.
        case "moved":
            guard let n = Double(rest), let w = s.window, let e = NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: 300, y: w.frame.height - n), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0) else { return }
            NSApp.postEvent(e, atStart: false)
            try? await Task.sleep(for: .milliseconds(90))
            Log.line("moved \(n) bar \((w.delegate as? BoardWindowController)?.bar.isShown == true)")
        // A click on the board, in points from the top left of its window, for this window alone.
        case "click":
            let n = rest.split(separator: " ").compactMap { Double($0) }
            guard n.count == 2, let w = s.window, let v = w.contentView else { return }
            // Given to the view that macOS finds there: a window behind others would take the first click only to come forward.
            let hit = v.hitTest(NSPoint(x: n[0], y: v.isFlipped ? n[1] : v.bounds.height - n[1]))
            for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] { if let e = NSEvent.mouseEvent(with: kind, location: NSPoint(x: n[0], y: w.frame.height - n[1]), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { w.sendEvent(e); try? await Task.sleep(for: .milliseconds(120)) } }
            Log.line("click \(rest) on \(hit.map { String(describing: type(of: $0)).prefix(24) } ?? "nothing") picked \(c.layers.first { $0.id == c.selected }?.name ?? "nothing") strip \(s.showsStrip) layers \(s.showsLayers)")
        // "mouse-drag x y dx dy": pressed there on the board, in points from its top left, moved and let go.
        case "mouse-drag":
            let n = rest.split(separator: " ").compactMap { Double($0) }
            guard n.count == 4, let w = s.window else { return }
            let flags: NSEvent.ModifierFlags = rest.hasSuffix("shift") ? .shift : []
            for i in 0...11 { let k = Double(min(i, 10)) / 10, kind: NSEvent.EventType = i == 0 ? .leftMouseDown : i == 11 ? .leftMouseUp : .leftMouseDragged
                if let e = NSEvent.mouseEvent(with: kind, location: NSPoint(x: n[0] + n[2] * k, y: w.frame.height - n[1] - n[3] * k), modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) }
                try? await Task.sleep(for: .milliseconds(20))
            }
            Log.line("dragged, picked \(c.layers.filter { c.isChosen($0.id) }.map(\.name))")
        // The hand, without the microphone: "hand on", "hand off words…", "hand take red|rainbow|eraser|none", "hand line x y x y …" in the places of the page (0 to 1000), "hand ring x y rx ry", "hand told", "hand mode asIs".
        case "hand":
            let n = rest.split(separator: " ", maxSplits: 1).map(String.init), more = n.count > 1 ? n[1] : "", f = s.hand.frame
            func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: f.minX + x / 1000 * f.width, y: f.minY + y / 1000 * f.width) }
            switch n.first {
            case "on": s.testHand(true)
            case "off": s.hand.lift(); s.testHand(false); if !c.testHanded(more) { c.ask(more) }
            case "take": s.hand.tray.take(more == "none" ? nil : more == "eraser" ? .eraser : HandInk(rawValue: more).map(Tray.Tool.chalk))
            case "line":
                let v = more.split(separator: " ").compactMap { Double($0) }, p = HandShape.dense(stride(from: 0, to: v.count - 1, by: 2).map { at(v[$0], v[$0 + 1]) }, step: 6)
                if let a = p.first { s.hand.press(a); for q in p.dropFirst() { s.hand.drag(q) }; s.hand.release() }
            case "ring":
                let v = more.split(separator: " ").compactMap { Double($0) }
                if v.count == 4 { for k in 0...70 { let a = Double(k) / 66 * 2 * .pi; s.hand.move(to: at(v[0] + v[2] * cos(a), v[1] + v[3] * sin(a))) } }
            // A pointer of its own goes that way for a second, for the tray alone.
            case "sweep":
                let v = more.split(separator: " ").compactMap { Double($0) }, mid = s.window.map { NSPoint(x: $0.frame.midX, y: $0.frame.midY) } ?? .zero, start = CACurrentMediaTime()
                if v.count == 2 { s.hand.tray.pointer = { let k = min(1.2, CACurrentMediaTime() - start) - 0.5; return NSPoint(x: mid.x + v[0] * k, y: mid.y + v[1] * k) } }
            // How evenly the frames came since it was asked last.
            case "gaps":
                let g = Tray.gaps.prefix(more.isEmpty ? .max : Int(more) ?? .max).sorted(); Tray.gaps = []
                if !g.isEmpty { Log.line("gaps \(g.count) middle \(Int(g[g.count / 2] * 1000)) worst \(Int(g.last! * 1000)) ms, over 20 ms: \(g.count { $0 > 0.02 })") }
            case "mode": if let m = HandMode(rawValue: more) { s.preferences.value.handMode = m }
            default: Log.line("hand \(s.hand.told) jobs \(c.jobs.map { "\($0.words) \($0.isRunning)" }) | \(s.hand.tray.told)")
            }
        case "jobs-done":
            let start = ContinuousClock.now
            while !c.jobs.isEmpty || c.isBusy, ContinuousClock.now - start < .seconds(Double(rest) ?? 60) { try? await Task.sleep(for: .milliseconds(200)) }
            Log.line("jobs done after \((ContinuousClock.now - start) / .milliseconds(1)) ms, left \(c.jobs.count)")
        // The pointer itself goes there, in points from the top left of the board's window: for a Mac on which nobody works.
        case "pointer":
            let n = rest.split(separator: " ").compactMap { Double($0) }
            guard n.count == 2, let w = s.window, let high = NSScreen.screens.first?.frame.height else { return }
            CGWarpMouseCursorPosition(CGPoint(x: w.frame.minX + n[0], y: high - w.frame.maxY + n[1])); CGAssociateMouseAndMouseCursorPosition(1)
        case "settings-page":
            // One page of the settings as a window of its own, scrolled to its end.
            let words = rest.split(separator: " "), up = words.count > 1 ? Double(words[1]) ?? 0 : 0
            guard let page = words.first.flatMap({ SettingsPage(rawValue: String($0)) }) else { return Log.line("no such page") }
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 590), styleMask: [.titled], backing: .buffered, defer: false)
            (w.title, w.isReleasedWhenClosed, w.contentView) = ("Settings page", false, NSHostingView(rootView: SettingsView(studio: s, page: page))); w.setContentSize(NSSize(width: 620, height: 590)); w.orderBack(nil)
            try? await Task.sleep(for: .seconds(0.6))
            func end(_ v: NSView) { if let x = v as? NSScrollView, let d = x.documentView { x.contentView.scroll(to: NSPoint(x: 0, y: max(0, d.frame.height - x.contentView.bounds.height - up))); x.reflectScrolledClipView(x.contentView) } else { v.subviews.forEach(end) } }
            if let v = w.contentView { end(v) }
        case "settings": s.showSettings()
        case "new": s.newBoard()
        case "drag":
            guard let w = s.window else { return }
            for i in 0..<60 { var f = w.frame; f.size.width += i < 30 ? 12 : -8; f.size.height += i < 30 ? 7 : -5; w.setFrame(f, display: true); try? await Task.sleep(for: .milliseconds(16)) }
        case "frame":
            let n = rest.split(separator: ",").compactMap { Double($0) }
            if n.count == 4 { s.window?.setFrame(NSRect(x: n[0], y: n[1], width: n[2], height: n[3]), display: true, animate: true) } else { s.window?.toggleFullScreen(nil) }
        case "open": if let id = UUID(uuidString: rest) { s.open(id) }
        case "reopen": c.save(); await s.store.finishWriting(); let id = c.board.id; s.newBoard(); s.open(id)
        case "usage": s.account.refreshUsage(); try? await Task.sleep(for: .seconds(3)); for l in s.account.limits?.limits ?? [] { Log.line("usage \(l.name ?? l.id) \(l.primary?.usedPercent ?? -1) of \(Int((l.primary?.duration ?? 0) / 3600)) h, \(l.secondary?.usedPercent ?? -1) of \(Int((l.secondary?.duration ?? 0) / 3600)) h") }
        case "undo": c.undo()
        case "redo": c.redo()
        case "stop": c.stop()
        case "read": c.readAloud()
        case "pdf": try? Export.pdf(c.board, photo: s.photo)?.write(to: folder.appending(path: rest.isEmpty ? "board.pdf" : rest))
        case "still": for (i, p) in c.board.pages.enumerated() { try? Export.png(p, c.board, photo: s.photo)?.write(to: folder.appending(path: "\(rest)\(i + 1).png")) }
        case "state":
            var text = "page \(c.number) of \(c.board.pages.count) work \(c.work) busy \(c.isBusy) title \(c.board.title) topic \(c.board.topic) problem \(c.problem ?? "none")"
            text += " undo \(c.history.past.count) redo \(c.history.future.count) heard \(c.heard)\n"
            for (i, p) in c.board.pages.enumerated() { text += p.told(i + 1) + "\n" }
            text += "SAID " + c.board.said.map { ($0.isBack ? "(back) " : "") + $0.text }.joined(separator: " | ") + "\n"
            text += "SPOKEN " + s.narrator.log.map(\.text).joined(separator: " | ") + "\n"
            let says: [String] = c.board.pages.flatMap(\.steps).map(\.say)
            text += "SAYS " + says.filter { !$0.isEmpty }.joined(separator: " | ") + "\n"
            try? Data(text.utf8).write(to: folder.appending(path: rest.isEmpty ? "state.txt" : rest))
        // The window as it is on screen, also behind others.
        case "shot": shot(s.window, folder.appending(path: rest))
        case "shot-settings": for w in NSApp.windows where w.title == "chalkbrd Settings" { shot(w, folder.appending(path: rest)) }
        case "quit": NSApp.terminate(nil)
        default: Log.line("unknown \(verb)")
        }
    }
    private static func shot(_ window: NSWindow?, _ to: URL) {
        guard let view = window?.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: to)
    }
}
#endif

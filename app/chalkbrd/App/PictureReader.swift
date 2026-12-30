import AppKit
import ProviderKit
import SwiftUI

/// Draws a picture again as parts that can move. The AI looks at the whole first, then at every character and thing by itself, much enlarged and with a ruler over it, all at the
/// same time; then it compares what it drew with the picture and puts it right. What comes out is an answer like any other, so the pen draws it, and Undo takes it back.
final class PictureReader {
    let provider: any GenerationProvider, model: String, effort: String, tier: String?, rounds: Int
    /// What was found out about the picture, before the first line is drawn.
    var onSurvey: (Likeness.Survey) -> Void = { _ in }
    /// How far it is, from 0 to 1.
    var onProgress: (Double) -> Void = { _ in }
    init(provider: any GenerationProvider, model: String, effort: String, tier: String?, rounds: Int = 1) { (self.provider, self.model, self.effort, self.tier, self.rounds) = (provider, model, effort, tier, rounds) }

    struct Unreadable: LocalizedError { var errorDescription: String? { "The picture could not be read. Try again, or another picture." } }
    static let failed = Unreadable()
    /// One part of many that is not answered is asked for again, and the others need not wait for ever.
    private struct TooSlow: Error {}
    static let patience = Duration.seconds(100)

    /// The answer as a stream: steps from the back to the front, each as soon as all behind it are there.
    func read(_ image: CGImage) -> AsyncThrowingStream<GenerationEvent, any Error> {
        AsyncThrowingStream { out in
            let task = Task {
                do { try await read(image, out); out.finish() } catch { out.finish(throwing: error) }
            }
            out.onTermination = { _ in task.cancel() }
        }
    }
    private func read(_ image: CGImage, _ out: AsyncThrowingStream<GenerationEvent, any Error>.Continuation) async throws {
        let high = Likeness.side * Double(image.height) / Double(image.width), full = CGRect(x: 0, y: 0, width: Likeness.side, height: high), place = Likeness.place(width: Double(image.width), height: Double(image.height))
        let k = place.width, page = CGRect(x: place.minX * Pad.scale, y: place.minY * Pad.scale, width: place.width * Pad.scale, height: place.height * Pad.scale)
        /// From the places of the picture to those of the page.
        func on(_ r: CGRect) -> CGRect { CGRect(x: page.minX + r.minX * k, y: page.minY + r.minY * k, width: r.width * k, height: r.height * k) }
        let whole = try await part(image, full, full)
        out.yield(.waiting(.thinking))
        let first = try await ask(Likeness.survey, "THE PICTURE is \(Int(Likeness.side)) wide and \(Int(high)) high on its ruler.", Likeness.surveySchema, whole, out)
        guard let survey = Likeness.read(survey: first.text, high: high) else { throw Self.failed }
        Task { await provider.release(threadID: first.threadID) }
        Log.line("picture survey \(survey.things.map { "\($0.name) \(Int($0.box.minX)),\(Int($0.box.minY)),\(Int($0.box.maxX)),\(Int($0.box.maxY))" }.joined(separator: " | "))")
        onSurvey(survey)
        onProgress(0.15)
        // The bare room, what is built into it, then things and people as they lie over each other.
        let back = CGRect(x: -page.minX / k, y: -page.minY / k, width: Pad.scale / k, height: Pad.height * Pad.scale / k), things = survey.things, count = Double(things.count + 1)
        out.yield(.delta(#"{"act":"draw","to":0,"plan":[],"marks":["#))
        var sent = 0, done = 0.0
        func one(_ work: @escaping () async throws -> [[String: Any]]) -> Task<[String], any Error> { Task { let marks = try await work().map(Self.text); done += 1; onProgress(0.15 + 0.85 * done / count); return marks } }
        // All at the same time; what lies farther back is given first.
        let all = [one { [self] in do { return try await room(image, survey, page, out) } catch let e as Unreadable { throw e } catch { try Task.checkCancellation(); Log.line("picture room again \(error)"); return try await room(image, survey, page, out) } }] + things.map { t in
            one { [self] in
                // One thing that fails must not take the whole picture with it.
                do { do { return [try await thing(image, t, survey, back, on, out)] } catch is TooSlow { return [try await thing(image, t, survey, back, on, out)] } } catch let e as ProviderError where [.usageLimit, .signedOut, .cancelled].contains(e.kind) { throw e } catch is CancellationError { throw CancellationError() } catch { Log.line("picture part failed \(t.name) \(error)"); return [] }
            }
        }
        try await withTaskCancellationHandler {
            do { for one in all { for m in try await one.value { out.yield(.delta((sent > 0 ? "," : "") + m)); sent += 1 } } } catch { for one in all { one.cancel() }; throw error }
        } onCancel: { for one in all { one.cancel() } }
        let end: [String: Any] = ["title": survey.title, "topic": survey.topic]
        let tail = String(decoding: try JSONSerialization.data(withJSONObject: end), as: UTF8.self).dropFirst()
        out.yield(.delta("]," + tail))
    }

    private static func text(_ mark: [String: Any]) -> String { (try? JSONSerialization.data(withJSONObject: mark, options: [.withoutEscapingSlashes])).map { String(decoding: $0, as: UTF8.self) } ?? "{}" }
    private typealias Out = AsyncThrowingStream<GenerationEvent, any Error>.Continuation
    private func ask(_ rules: String, _ input: String, _ schema: String, _ pictures: [Data], _ out: Out, thread: String? = nil) async throws -> (text: String, threadID: String) {
        let request = GenerationRequest(baseInstructions: rules, input: input, outputSchema: Data(schema.utf8), model: model, effort: effort, tier: tier, threadID: thread, pictures: pictures)
        var text = "", id = thread ?? "", heard = ContinuousClock.now, isLate = false
        let stream = provider.generate(request)
        // While it thinks nothing comes, and whoever waits for the whole must know that it goes on.
        let watch = Task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(3)); if Task.isCancelled { return }; if ContinuousClock.now - heard > (text.isEmpty ? Self.patience * (effort == "high" || effort == "xhigh" ? 2.5 : 1) : .seconds(40)) { isLate = true; await provider.cancel(request.id); return }; out.yield(.waiting(.thinking)) } }
        defer { watch.cancel() }
        do { for try await event in stream {
            try Task.checkCancellation()
            heard = .now
            switch event {
            case .delta(let d): text += d
            case .textReset: text = ""
            case .finished(let r): id = r.threadID
                Log.line("picture answer \(text.count) letters, \(r.usage.map { "in \($0.input) cached \($0.cachedInput) out \($0.output) reasoning \($0.reasoning)" } ?? "")")
            case .waiting(let w): out.yield(.waiting(w))
            default: break
            }
        } } catch { if isLate { throw TooSlow() }; throw error }
        if isLate { throw TooSlow() }
        try Task.checkCancellation()
        return (text, id)
    }
    private func thing(_ image: CGImage, _ t: Likeness.Thing, _ s: Likeness.Survey, _ all: CGRect, _ on: (CGRect) -> CGRect, _ out: Out) async throws -> [String: Any] {
        let crop = Likeness.crop(t.box, in: all, high: Likeness.side * Double(image.height) / Double(image.width)), side = CGSize(width: Likeness.side, height: Likeness.side * crop.height / crop.width), room = on(crop), rules = Likeness.draw + "\n" + (t.isAlive ? Likeness.figure + "\n" + BoardPrompt.joints.split(separator: "\n")[0] : Likeness.things), schema = t.isAlive ? Likeness.figureSchema : Likeness.thingSchema
        let views = try await part(image, crop, CGRect(origin: .zero, size: side))
        var answer = try await ask(rules, Likeness.ask(t, of: s), schema, views, out)
        guard var best = mark(answer.text, t, side, room, image, crop) else { throw Self.failed }
        /// What the face lacks. It is asked for again until all of it is there, at most twice more than usual.
        func lacks(_ json: String) -> [String] {
            guard t.isAlive, let m = PartialObject.value(json) as? [String: Any] else { return [] }
            return Likeness.faults(m["draw"] as? [[String: Any]] ?? [], m["joints"] as? [[String: Any]] ?? [], eyes: t.eyes, nose: t.hasNose, mouth: t.hasMouth)
        }
        let usual = t.isAlive || t.box.width * t.box.height > 12_000 ? rounds : 0
        var missing = lacks(answer.text), round = 0
        while round < usual || !missing.isEmpty && round < usual + 2 {
            round += 1
            if !missing.isEmpty { Log.line("picture face \(t.name): \(missing.joined(separator: ", "))") }
            guard let mine = await drawn(best, room) else { break }
            answer = try await ask(rules, Likeness.compare + (missing.isEmpty ? "" : " MOST IMPORTANT, the face is not complete: \(missing.joined(separator: ", ")). Draw every eye, the nose and the mouth after the head and the hair, and name them in \"joints\"."), schema, [views[0], mine], out, thread: answer.threadID)
            // A complete face goes before everything else.
            if let better = mark(answer.text, t, side, room, image, crop) { let now = lacks(answer.text); if now.count < missing.count { (best, missing) = (better, now) } else if now.count == missing.count, await nearer(views[0], [best], [better], room) { best = better } }
        }
        let id = answer.threadID
        Task { await provider.release(threadID: id) }
        return best
    }
    private func mark(_ json: String, _ t: Likeness.Thing, _ side: CGSize, _ room: CGRect, _ image: CGImage, _ crop: CGRect) -> [String: Any]? {
        guard let m = PartialObject.value(json) as? [String: Any], let draw = m["draw"] as? [[String: Any]], !draw.isEmpty else { return nil }
        return Likeness.mark(t.name, Likeness.placed(draw, side: side, on: room), joints: Likeness.placed(joints: m["joints"] as? [[String: Any]] ?? [], side: side, on: room), thing: t)
    }
    /// The room is written in the places of the page itself, as it goes on beyond the picture.
    private func room(_ image: CGImage, _ s: Likeness.Survey, _ page: CGRect, _ out: Out) async throws -> [[String: Any]] {
        let whole = CGRect(x: 0, y: 0, width: Pad.scale, height: Pad.height * Pad.scale), k = Likeness.side / page.width, back = CGRect(x: -page.minX * k, y: -page.minY * k, width: whole.width * k, height: whole.height * k)
        let views = try await part(image, back, whole), rules = Likeness.draw + "\n" + Likeness.room
        func marks(_ json: String) -> [[String: Any]]? {
            guard let m = PartialObject.value(json) as? [String: Any], let steps = m["steps"] as? [[String: Any]] else { return nil }
            let out = steps.compactMap { s in (s["draw"] as? [[String: Any]]).flatMap { $0.isEmpty ? nil : Likeness.mark(Words.clean(s["name"], 30), $0) } }
            return out.isEmpty ? nil : out
        }
        var answer = try await ask(rules, Likeness.askRoom(s), Likeness.roomSchema, views, out)
        guard var best = marks(answer.text) else { throw Self.failed }
        for _ in 0..<rounds {
            guard let mine = await drawn(best, whole) else { break }
            answer = try await ask(rules, Likeness.compare + " The people and things that are left out are missing on purpose.", Likeness.roomSchema, [views[0], mine], out, thread: answer.threadID)
            if let better = marks(answer.text) { best = better }
        }
        let id = answer.threadID
        Task { await provider.release(threadID: id) }
        return best
    }

    // MARK: The last look

    /// The whole once more against the picture: what is missing or wrong is drawn anew, and only if it comes nearer to the picture then.
    func check(_ image: CGImage, _ page: BoardPage, look: String) -> AsyncThrowingStream<GenerationEvent, any Error> {
        AsyncThrowingStream { out in
            let task = Task { do { try await check(image, page, look, out); out.finish() } catch { out.finish(throwing: error) } }
            out.onTermination = { _ in task.cancel() }
        }
    }
    private func check(_ image: CGImage, _ page: BoardPage, _ look: String, _ out: Out) async throws {
        let place = Likeness.place(width: Double(image.width), height: Double(image.height)), all = CGRect(x: 0, y: 0, width: Pad.scale, height: Pad.height * Pad.scale), k = Likeness.side / (place.width * Pad.scale)
        /// From the places of the page to those of the picture, where the parts are cut from.
        func cut(_ r: CGRect) -> CGRect { CGRect(x: (r.minX - place.minX * Pad.scale) * k, y: (r.minY - place.minY * Pad.scale) * k, width: r.width * k, height: r.height * k) }
        out.yield(.waiting(.thinking))
        guard let whole = Self.cut(image, cut(all), wide: 1400).flatMap({ Self.ruled($0, all) }).flatMap(Self.jpeg), let mine = picture(page, all, wide: 1400).flatMap({ Self.ruled($0, all) }).flatMap(Self.jpeg) else { return }
        let parts = page.steps.enumerated().map { "\($0 + 1) \"\($1.name)\"" }.joined(separator: ", ")
        let answer = try await ask(Likeness.check, "THE DRAWN PARTS, from the back to the front: \(parts).", Likeness.checkSchema, [whole, mine], out), faults = Likeness.faults(answer.text, on: page)
        Task { await provider.release(threadID: answer.threadID) }
        Log.line("picture faults \(faults.map { "\($0.step ?? 0) \($0.thing.name): \($0.what)" }.joined(separator: " | "))")
        onProgress(0.2)
        var done = 0.0, sent = 0
        let work = faults.map { f in Task { () async throws -> String? in
            defer { done += 1; onProgress(0.2 + 0.8 * done / Double(faults.count)) }
            let room = Likeness.crop(f.thing.box, in: all, high: all.height), side = CGSize(width: Likeness.side, height: Likeness.side * room.height / room.width), t = f.thing
            var views = try await part(image, cut(room), CGRect(origin: .zero, size: side))
            let old = f.step.map { n in BoardPage(steps: [page.steps[n - 1]]) }
            if let was = picture(old ?? page, room).flatMap(Self.jpeg) { views.append(was) }
            do {
                let rules = Likeness.draw + "\n" + (t.isAlive ? Likeness.figure + "\n" + BoardPrompt.joints.split(separator: "\n")[0] : Likeness.things)
                let answer = try await ask(rules, Likeness.ask(f, look: look), t.isAlive ? Likeness.figureSchema : Likeness.thingSchema, views, out)
                Task { await provider.release(threadID: answer.threadID) }
                guard var new = mark(answer.text, t, side, room, image, room) else { return nil }
                if let old, let a = picture(old, room), let b = picture(Self.page([new]), room), let real = Self.image(views[0]) {
                    let was = Self.gap(real, a, beside: b), now = Self.gap(real, b, beside: a)
                    Log.line("picture fault \(t.name) \(Int(was * 10)) to \(Int(now * 10))")
                    #if DEBUG
                    if let folder = ProcessInfo.processInfo.environment["CHALK_DEBUG"] { for (n, i) in [("real", real), ("was", a), ("now", b)] { try? Self.jpeg(i)?.write(to: URL(filePath: "\(folder)/fault \(t.name) \(n).jpg")) } }
                    #endif
                    if now > was { return nil }
                }
                let first: [String: Any] = f.step.map { ["k": "erase", "steps": [$0], "items": []] } ?? ["k": "order", "steps": [0], "photo": false, "to": "before", "of": f.over]
                if let piece = f.piece { new["name"] = piece }
                new["draw"] = [first] + (new["draw"] as? [[String: Any]] ?? [])
                // The strokes of a joint are counted without the order, but with what wipes off.
                if f.step != nil { new["joints"] = (new["joints"] as? [[String: Any]] ?? []).map { j in var j = j; j["n"] = (j["n"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue }.map { $0 + 1 }; return j } }
                return Self.text(new)
            } catch let e as ProviderError where [.usageLimit, .signedOut, .cancelled].contains(e.kind) { throw e } catch is CancellationError { throw CancellationError() } catch { return nil }
        } }
        out.yield(.delta(#"{"act":"draw","to":0,"plan":[],"marks":["#))
        try await withTaskCancellationHandler {
            do { for w in work { if let m = try await w.value { out.yield(.delta((sent > 0 ? "," : "") + m)); sent += 1 } } } catch { for w in work { w.cancel() }; throw error }
        } onCancel: { for w in work { w.cancel() } }
        out.yield(.delta(#"],"title":"","topic":""}"#))
    }
    /// How far a drawing is from the picture, wherever it or the other one has drawn something: what one of them leaves out counts as well.
    static func gap(_ real: CGImage, _ a: CGImage, beside b: CGImage) -> Double {
        let w = 260, h = max(1, 260 * a.height / a.width)
        func dots(_ i: CGImage) -> [UInt8] {
            var out = [UInt8](repeating: 0, count: w * h * 4)
            guard let c = CGContext(data: &out, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return out }
            c.interpolationQuality = .medium
            c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
            return out
        }
        let r = dots(real), x = dots(a), y = dots(b), bare = Int(Self.bare * 255)
        var sum = 0.0, n = 0.0
        for i in 0..<w * h {
            func far(_ p: [UInt8], _ q: (Int) -> Int) -> Int { (0..<3).map { abs(Int(p[i * 4 + $0]) - q($0)) }.max()! }
            guard far(x, { _ in bare }) > 6 || far(y, { _ in bare }) > 6 else { continue }
            sum += Double(min(120, far(r) { Int(x[i * 4 + $0]) })); n += 1
        }
        return n == 0 ? 0 : sum / n
    }
    private func nearer(_ real: Data, _ old: [[String: Any]], _ new: [[String: Any]], _ room: CGRect) async -> Bool {
        guard let r = Self.image(real), let a = picture(Self.page(old), room), let b = picture(Self.page(new), room) else { return true }
        let was = Self.gap(r, a, beside: b), now = Self.gap(r, b, beside: a)
        Log.line("picture \(old.first?["name"] ?? "") \(Int(was * 10)) to \(Int(now * 10))")
        return now <= was
    }
    static func image(_ jpeg: Data) -> CGImage? { CGImageSourceCreateWithData(jpeg as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }

    // MARK: Pictures for the AI

    /// A part of the picture, large, and once more with a ruler over it. `part` in the places of the picture, `ruler`: the numbers written on it.
    private func part(_ image: CGImage, _ part: CGRect, _ ruler: CGRect) async throws -> [Data] {
        guard let plain = Self.cut(image, part, wide: 1200), let ruled = Self.ruled(plain, ruler), let a = Self.jpeg(plain), let b = Self.jpeg(ruled) else { throw Self.failed }
        return [a, b]
    }
    static func cut(_ image: CGImage, _ part: CGRect, wide: Double) -> CGImage? {
        let k = Double(image.width) / Likeness.side, zoom = wide / max(part.width, part.height), w = Int(part.width * zoom), h = Int(part.height * zoom)
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.setFillColor(CGColor(gray: bare, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        c.interpolationQuality = .high
        let all = CGSize(width: Double(image.width) / k * zoom, height: Double(image.height) / k * zoom)
        c.draw(image, in: CGRect(x: -part.minX * zoom, y: Double(h) - all.height + part.minY * zoom, width: all.width, height: all.height))
        return c.makeImage()
    }
    static func ruled(_ image: CGImage, _ ruler: CGRect) -> CGImage? {
        let w = Double(image.width), h = Double(image.height), k = w / ruler.width
        guard let c = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        defer { NSGraphicsContext.restoreGraphicsState() }
        for down in [false, true] {
            let end = down ? ruler.height : ruler.width
            for n in stride(from: 0, through: end, by: 50) {
                let isMain = Int(n) % 100 == 0, at = n * k
                c.setStrokeColor(CGColor(gray: 0, alpha: isMain ? 0.5 : 0.2)); c.setLineWidth(isMain ? 1.4 : 0.8)
                c.move(to: down ? CGPoint(x: 0, y: h - at) : CGPoint(x: at, y: 0)); c.addLine(to: down ? CGPoint(x: w, y: h - at) : CGPoint(x: at, y: h)); c.strokePath()
                guard isMain else { continue }
                let label = NSAttributedString(string: "\(Int(n))", attributes: [.font: NSFont.boldSystemFont(ofSize: 17), .foregroundColor: NSColor.black, .backgroundColor: NSColor.white.withAlphaComponent(0.75)])
                for far in [0.0, 0.5] { label.draw(at: down ? CGPoint(x: 2 + far * w, y: min(h - 20, max(0, h - at - 20))) : CGPoint(x: min(w - 42, at + 2), y: h - 20 - far * h)) }
            }
        }
        return c.makeImage()
    }
    static func jpeg(_ image: CGImage) -> Data? { NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.86]) }
    /// What was drawn, seen as the picture is.
    private func drawn(_ mark: [String: Any], _ room: CGRect) async -> Data? { await drawn([mark], room) }
    private func drawn(_ marks: [[String: Any]], _ room: CGRect) async -> Data? { picture(Self.page(marks), room).flatMap(Self.jpeg) }
    /// The plain gray behind what is drawn, as beyond the edge of the picture.
    static let bare = 0.93
    static func page(_ marks: [[String: Any]]) -> BoardPage {
        let art = DrawingStyle.copied.art!.guide
        return BoardPage(steps: marks.enumerated().map { i, m in Step(id: i + 1, sketch: (m["draw"] as? [[String: Any]] ?? []).flatMap { PadItem.all($0, art: art) }) })
    }
    private func picture(_ page: BoardPage, _ room: CGRect, wide: Double = 1200) -> CGImage? {
        guard !page.items.isEmpty else { return nil }
        let width = wide / max(room.width, room.height) * Pad.scale, k = width / Pad.scale
        let r = ImageRenderer(content: Pieces(page: page, show: page.pieces, style: .copied, width: width).offset(x: -room.minX * k, y: -room.minY * k).frame(width: room.width * k, height: room.height * k, alignment: .topLeading).clipped().background(Color(white: Self.bare)).environment(\.colorScheme, .light))
        r.scale = 1
        return r.cgImage
    }
}

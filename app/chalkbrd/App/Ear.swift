import AVFoundation
import Speech

/// What a voice question needs from the Mac. Replaced in tests.
protocol Listening: AnyObject {
    var onText: (String) -> Void { get set }
    /// macOS has not asked the user yet.
    var isUndecided: Bool { get }
    /// When somebody was last heard speaking, whatever the language. Nil before that.
    var lastSound: Double? { get }
    /// Asks for the microphone and speech recognition. Throws when one of them is refused.
    func askPermission() async throws
    func start() async throws
    /// Closes the microphone and returns all that was said, in the language it was said in.
    func finish() async -> String
    func cancel()
    /// It is a story: the microphone stays open for minutes.
    func goOn()
}
extension Listening { func goOn() {} }

/// The microphone and Apple's speech recognition, on this Mac where the language allows it: the newer recogniser where this Mac has it
/// for the language, the older one otherwise. The sound is kept in memory until it is text.
/// A recogniser understands one language, and macOS runs only one at a time. So one listens along, and the other hears the same afterwards.
final class Ear: Listening {
    enum Problem: LocalizedError {
        case microphone, recognition, noInput, language
        var errorDescription: String? {
            switch self {
            case .microphone: "The microphone is switched off for chalkbrd."
            case .recognition: "Speech recognition is switched off for chalkbrd."
            case .noInput: "No microphone was found."
            case .language: "Speech recognition is not available right now."
            }
        }
        var settings: URL? {
            switch self {
            case .microphone: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
            case .recognition: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition")
            default: nil
            }
        }
    }

    var onText: (String) -> Void = { _ in }
    /// The same as it comes: what the recogniser has settled, and the words that may still change.
    var onWords: (_ settled: String, _ tail: String) -> Void = { _, _ in }
    /// What comes in is not heard for a moment, because the app itself is speaking.
    var isDeaf = false { didSet { tape?.isDeaf = isDeaf } }
    /// The language that is listened for first: that of the last request.
    var language: SpokenLanguage { get { first } set { first = newValue } }
    var onLanguage: (SpokenLanguage) -> Void = { _ in }
    /// A long story is heard by the older recogniser.
    var onOlder: () -> Void = {}
    /// The microphone to use. Nil is the one from System Settings.
    var device: () -> String? = { nil }
    /// Names that may be said, such as the parts of the open model, so that they are heard right.
    var hints: () -> [String] = { [] }
    /// Writes a recording down, with names that may come up and what was said just before. Nil: the recogniser of this Mac does it.
    var writer: () -> ((Data, [String], String) async throws -> String)? = { nil }
    /// Something that was said is being written down while the next sentence is spoken.
    var onWriting: (Bool) -> Void = { _ in }
    private var write: ((Data, [String], String) async throws -> String)?, cutter: SoundCutter?, written: [Int: String] = [:], asked = 0
    private var live: Line?, microphone: Microphone?, tape: Tape?
    /// The language of the last question listens along.
    private var first = SpokenLanguage.english { didSet { if first != oldValue { onLanguage(first) } } }
    /// Answers of an earlier question arrive late.
    private var round = 0
    var lastSound: Double? { tape?.lastSound }

    var isUndecided: Bool { Self.isUndecided }
    static var isUndecided: Bool {
        #if DEBUG
        if Microphone.recording != nil { return false }
        #endif
        return AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined || SFSpeechRecognizer.authorizationStatus() == .notDetermined
    }
    func askPermission() async throws {
        #if DEBUG
        if Microphone.recording != nil { return }
        #endif
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Problem.microphone }
        // Only a help when ChatGPT writes.
        guard await Self.mayRecognize() || writer() != nil else { throw Problem.recognition }
    }
    func start() async throws {
        // A quick tap says that it is a story before the microphone is open.
        let story = isStory
        cancel()
        isStory = story
        let mine = round, tape = Tape()
        try await askPermission()
        guard mine == round else { throw CancellationError() }
        // The microphone first: a recogniser can take a moment to be ready, and what was said meanwhile is handed to it then.
        let new = Microphone(tape, device: device())
        (microphone, self.tape) = (new, tape)
        write = writer()
        if write != nil {
            let cutter = SoundCutter()
            cutter.onPiece = { [weak self] n, sound in Task { @MainActor in self?.take(n, sound, mine) } }
            (self.cutter, tape.cutter) = (cutter, cutter)
        }
        do { try await new.open() } catch {
            if mine == round { cancel() }
            throw error
        }
        guard mine == round else { throw CancellationError() }
        let hints = Self.tidy(hints())
        var found = await Self.line(first, hints: hints)
        if found == nil, mine == round { found = await Self.line(first.other, hints: hints) }
        guard mine == round else { found?.cancel(); throw CancellationError() }
        guard let line = found else { if write != nil { if isStory { goOn() }; return }; cancel(); throw Problem.language }
        use(line)
        tape.attach(line.request)
        if isStory { goOn() }
    }
    private func use(_ line: any Line) {
        live = line
        line.onText = { [weak self, weak line] text in
            guard let self, let line, live === line else { return }
            let all = LiveFeed.join(before, line.settled)
            // Of what the Mac understands only that somebody speaks is of use then.
            if write == nil { onWords(all, String(text.dropFirst(line.settled.count)).trimmingCharacters(in: .whitespaces)) }
            onText(LiveFeed.join(before, text))
        }
    }

    // MARK: A story

    private var isStory = false, spokenIn = SpokenLanguage.english, watching: Task<Void, Never>?
    /// What recognisers that came to their end had written: the older one stops after a minute.
    private var before = ""
    /// The microphone stays open for minutes. Then only the last half minute of sound is kept, nothing is heard a second time at the end, and which of the
    /// two languages it is, is settled once, after the first sentence.
    func goOn() {
        isStory = true
        cutter?.hurry()
        guard live != nil, let tape, watching == nil else { return }
        tape.keep(seconds: 30)
        if live is Older, write == nil { onOlder() }
        let mine = round
        watching = Task { [weak self] in
            var isSettled = false
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, mine == round, !Task.isCancelled else { return }
                // None there at the moment, as without a network: a little later once more.
                guard let live else { try? await Task.sleep(for: .seconds(1)); await again(mine); continue }
                if live.isDone { await again(mine) } else if !isSettled, tape.spoken > 5 { isSettled = true; await settleLanguage(mine) }
            }
        }
    }
    private func again(_ mine: Int) async {
        guard let tape, mine == round else { return }
        if let old = live {
            // Taken over once, also when no other one is there yet.
            before = LiveFeed.join(before, old.text)
            (live, spokenIn) = (nil, old.language)
            tape.listener = nil
            tape.forget()
        }
        guard let line = await Self.line(spokenIn, hints: []) else { return }
        guard mine == round else { return line.cancel() }
        use(line)
        tape.attach(line.request)
    }
    /// The first seconds are heard in the other language as well. If that one understands them clearly better, it takes over, with all that was said so far.
    private func settleLanguage(_ mine: Int) async {
        guard let live, let tape, let other = await Self.line(live.language.other, hints: []) else { return }
        tape.play(to: other.request)
        let heard = await other.end(within: 5)
        guard mine == round, self.live === live else { return }
        let own = Heard(text: live.text, confidence: live.confidence), better = Heard.likelier([(live.language, own), (other.language, heard)])
        guard better == heard.text, better != own.text, heard.confidence > own.confidence + 0.1 || own.text.isEmpty, let line = await Self.line(other.language, hints: []) else { return }
        guard mine == round else { return line.cancel() }
        first = other.language
        tape.listener = nil
        live.cancel()
        use(line)
        tape.attach(line.request)
    }
    // MARK: Written by ChatGPT

    /// A piece of a story. Several can be on their way at once; they are put together in the order in which they were said.
    private func take(_ n: Int, _ sound: Data, _ mine: Int) {
        guard mine == round, write != nil else { return }
        asked = max(asked, n + 1)
        onWriting(true)
        Task {
            let text = await text(sound, before: together())
            guard mine == round else { return }
            written[n] = text
            onWords(together(), "")
            onWriting(written.count < asked)
        }
    }
    /// As far as there is no gap.
    private func together() -> String { var all = "", n = 0; while let t = written[n] { all = LiveFeed.join(all, t); n += 1 }; return all }
    /// By ChatGPT, and by this Mac when that cannot be reached or takes too long.
    private func text(_ sound: Data, before: String) async -> String {
        let hints = Self.tidy(hints())
        if let write {
            let start = ContinuousClock.now
            do {
                let text = try await Self.within(15) { try await write(sound, hints, before) }
                Log.line("written by ChatGPT in \((ContinuousClock.now - start) / .milliseconds(1)) ms | \(text)")
                return text
            } catch { Log.line("not written by ChatGPT: \(error)") }
        }
        return await Self.understood(sound, first)
    }
    private struct TooLate: Error {}
    private static func within(_ seconds: Double, _ work: @escaping @MainActor () async throws -> String) async throws -> String {
        try await withThrowingTaskGroup(of: String.self) { g in
            g.addTask { try await work() }
            g.addTask { try await Task.sleep(for: .seconds(seconds)); throw TooLate() }
            defer { g.cancelAll() }
            return try await g.next() ?? ""
        }
    }
    /// A recording as this Mac understands it.
    private static func understood(_ wav: Data, _ first: SpokenLanguage) async -> String {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: file) }
        guard (try? wav.write(to: file)) != nil, let sound = try? AVAudioFile(forReading: file), let all = AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: AVAudioFrameCount(max(1, sound.length))), (try? sound.read(into: all)) != nil else { return "" }
        let tape = Tape()
        tape.append(all)
        guard let line = await line(first, hints: []) else { return "" }
        tape.attach(line.request)
        tape.end()
        return await understand(line, isWhole: true, tape, hints: []) { true }
    }
    private func finishWriting(_ mine: Int) async -> String {
        // The last sound is still on its way.
        try? await Task.sleep(for: .milliseconds(80))
        guard mine == round, let cutter else { return "" }
        watching?.cancel()
        cutter.finish()
        let last = cutter.pieces
        for _ in 0..<400 where mine == round && written.count < last { try? await Task.sleep(for: .milliseconds(50)) }
        // Nobody stood out from the noise, but the Mac made out words.
        if last == 0, live?.text.isEmpty == false, let sound = cutter.whole() { written[0] = await text(sound, before: "") }
        guard mine == round else { return "" }
        let all = written.keys.sorted().compactMap { written[$0] }.reduce("", LiveFeed.join)
        if !all.isEmpty { first = Phrase.isChinese(all) ? .chinese : .english }
        onText(all)
        cancel()
        return all
    }
    func finish() async -> String {
        let mine = round
        microphone?.close()
        microphone = nil
        if write != nil { return await finishWriting(mine) }
        // Let go while the recogniser was still getting ready: it is handed all of it once it is.
        for _ in 0..<60 where live == nil && tape != nil && mine == round && before.isEmpty { try? await Task.sleep(for: .milliseconds(50)) }
        guard mine == round else { return "" }
        // Having given up before the end, it has missed something.
        let isWhole = live?.isDone == false
        guard let live, let tape else { let all = before; cancel(); return all }
        live.onText = { _ in }
        self.tape = nil
        if isStory {
            watching?.cancel()
            // A short one was over before it was clear which language it is.
            if before.isEmpty, tape.spoken <= 5 {
                let text = await Self.understand(live, isWhole: isWhole, tape, hints: []) { mine == self.round }
                guard mine == round else { return "" }
                if !text.isEmpty { first = Phrase.isChinese(text) ? .chinese : .english }
                cancel()
                return text
            }
            let last = await live.end(within: 2.5)
            guard mine == round else { return "" }
            let all = LiveFeed.join(before, last.text)
            cancel()
            return all
        }
        let text = await Self.understand(live, isWhole: isWhole, tape, hints: Self.tidy(hints())) { mine == self.round }
        guard mine == round else { return "" }
        if !text.isEmpty { first = Phrase.isChinese(text) ? .chinese : .english }
        onText(text)
        cancel()
        return text
    }
    func cancel() {
        round += 1
        microphone?.close()
        live?.cancel()
        watching?.cancel()
        (microphone, live, tape, watching, isStory, before) = (nil, nil, nil, nil, false, "")
        (write, cutter, written, asked) = (nil, nil, [:], 0)
        onWriting(false)
    }

    #if DEBUG
    static var log: [String] = []
    /// To compare the two recognisers on the same recording.
    static var forceOlder = false
    static var testHints: [String] = []
    /// Understands a recording the way it would understand somebody speaking.
    static func hear(_ file: URL, first: SpokenLanguage) async throws -> String {
        let sound = try AVAudioFile(forReading: file), tape = Tape()
        guard let line = await line(first, hints: tidy(testHints)) else { throw Problem.language }
        tape.listener = line.request
        while sound.framePosition < sound.length, let buffer = AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: 1024) {
            try sound.read(into: buffer)
            tape.append(buffer)
            try await Task.sleep(for: .seconds(Double(buffer.frameLength) / sound.processingFormat.sampleRate))
        }
        log = ["\(line is Fresh ? "new" : "old") live: \(line.text) done=\(line.isDone) sound=\(tape.lastSound != nil)"]
        let isWhole = !line.isDone, start = Date.now
        tape.end()
        let text = await understand(line, isWhole: isWhole, tape, hints: tidy(testHints)) { true }
        log.append(String(format: "%.2f s after the end", Date.now.timeIntervalSince(start)))
        return text
    }
    #endif

    private static func understand(_ live: any Line, isWhole: Bool, _ tape: Tape, hints: [String], _ isWanted: () -> Bool) async -> String {
        var all: [(language: SpokenLanguage, heard: Heard)] = [(live.language, await live.end(within: 1.8))]
        for language in [live.language.other] + (isWhole ? [] : [live.language]) where isWanted() {
            guard let line = await line(language, hints: hints) else { continue }
            guard isWanted() else { line.cancel(); break }
            tape.play(to: line.request)
            let heard = await line.end(within: 4)
            all.removeAll { $0.language == language }
            all.append((language, heard))
        }
        #if DEBUG
        log += all.map { "\($0.language.rawValue) \($0.heard.text) | \($0.heard.confidence)" }
        #endif
        return Heard.likelier(all)
    }

    /// What was heard: the newer recogniser's words, unless the dictation that listened for the names heard one that it missed.
    static func better(_ main: String, _ named: String, hints: [String]) -> String { Fresh.better(main, named, hints: hints) }
    /// At most this many names in each language go with a question, the most useful first.
    static let mostHints = 80
    static func tidy(_ hints: [String]) -> [String] {
        var seen = Set<String>(), out: [String] = [], chinese = 0, other = 0
        for h in hints {
            let h = h.trimmingCharacters(in: .whitespacesAndNewlines)
            guard h.count >= 2, h.count <= 60, !seen.contains(h.lowercased()) else { continue }
            let isChinese = Phrase.isChinese(h)
            guard (isChinese ? chinese : other) < mostHints else { continue }
            seen.insert(h.lowercased())
            out.append(h)
            if isChinese { chinese += 1 } else { other += 1 }
        }
        return out
    }
    /// The newer recogniser where this Mac has it for the language, else the older one.
    private static func line(_ language: SpokenLanguage, hints: [String]) async -> (any Line)? {
        // Each recogniser only the names in its own language.
        let hints = hints.filter { Phrase.isChinese($0) == (language == .chinese) }
        #if DEBUG
        if forceOlder { return Older(language, hints: hints) }
        #endif
        if let fresh = await Fresh.make(language, hints: hints) { return fresh }
        return Older(language, hints: hints)
    }

    /// One recogniser at work. `request` is where the sound goes.
    @MainActor private protocol Line: AnyObject {
        var language: SpokenLanguage { get }
        var request: any Hearing { get }
        var text: String { get }
        /// The part of it that does not change any more, and how sure it is of that.
        var settled: String { get }
        var confidence: Double { get }
        var isDone: Bool { get }
        var onText: (String) -> Void { get set }
        /// After the last sound was handed over.
        func end(within seconds: Double) async -> Heard
        func cancel()
    }

    /// Apple's newer recogniser, the one of Notes and Voice Memos, on this Mac. It writes numbers and punctuation as people do.
    /// It does not take names to listen for, so with names the newer dictation listens along to the same sound, and what it heard
    /// is taken instead when it found one of the names that the other missed.
    private final class Fresh: Line {
        let language: SpokenLanguage, request: any Hearing
        private(set) var isDone = false
        var onText: (String) -> Void = { _ in }
        var text: String { main.text }
        var settled: String { main.settled }
        var confidence: Double { main.confidences.isEmpty ? 0 : main.confidences.reduce(0, +) / Double(main.confidences.count) }
        private let analyzer: SpeechAnalyzer, hints: [String]
        /// What each of the two wrote so far: the settled part, and the words still being heard.
        private struct Written {
            var settled = "", text = "", confidences: [Double] = []
            mutating func take(_ text: AttributedString, final: Bool) {
                let new = String(text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                let join = { (a: String, b: String) in a.isEmpty || b.isEmpty ? a + b : a + (Phrase.isChinese(a) ? "" : " ") + b }
                if final {
                    settled = join(settled, new)
                    self.text = settled
                    for run in text.runs { if let c = run.transcriptionConfidence { confidences.append(c) } }
                } else { self.text = join(settled, new) }
            }
        }
        private var main = Written(), named = Written()
        private var reading: [Task<Void, Never>] = [], left = 0, ended: CheckedContinuation<Void, Never>?

        static func make(_ language: SpokenLanguage, hints: [String]) async -> Fresh? {
            guard SpeechTranscriber.isAvailable, let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language.rawValue)) else { return nil }
            // Only with what is on this Mac already: nothing is downloaded for a question.
            let installed = await SpeechTranscriber.installedLocales.map { $0.identifier(.bcp47) }
            guard installed.contains(locale.identifier(.bcp47)) else { return nil }
            let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [.transcriptionConfidence])
            var dictation: DictationTranscriber?
            if !hints.isEmpty, let near = await DictationTranscriber.supportedLocale(equivalentTo: locale),
               await DictationTranscriber.installedLocales.contains(where: { $0.identifier(.bcp47) == near.identifier(.bcp47) }) {
                dictation = DictationTranscriber(locale: near, contentHints: [.shortForm], transcriptionOptions: [.punctuation], reportingOptions: [], attributeOptions: [])
            }
            let modules: [any SpeechModule] = [transcriber] + (dictation.map { [$0] } ?? [])
            guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else { return nil }
            // Kept ready after a question, so that the next one starts at once.
            let analyzer = SpeechAnalyzer(modules: modules, options: .init(priority: .userInitiated, modelRetention: .lingering))
            if dictation != nil {
                let context = AnalysisContext()
                context.contextualStrings[.general] = hints
                try? await analyzer.setContext(context)
            }
            let (stream, input) = AsyncStream.makeStream(of: AnalyzerInput.self)
            do { try await analyzer.start(inputSequence: stream) } catch { input.finish(); return nil }
            return Fresh(language, analyzer, transcriber, dictation, hints: hints, Sink(format: format, input: input))
        }
        private init(_ language: SpokenLanguage, _ analyzer: SpeechAnalyzer, _ transcriber: SpeechTranscriber, _ dictation: DictationTranscriber?, hints: [String], _ sink: Sink) {
            (self.language, self.analyzer, self.request, self.hints) = (language, analyzer, sink, hints)
            left = dictation == nil ? 1 : 2
            reading.append(Task { [weak self] in
                do { for try await result in transcriber.results { self?.take(result.text, final: result.isFinal, main: true) } } catch {}
                self?.readOne()
            })
            if let dictation {
                reading.append(Task { [weak self] in
                    do { for try await result in dictation.results { self?.take(result.text, final: result.isFinal, main: false) } } catch {}
                    self?.readOne()
                })
            }
        }
        private func take(_ text: AttributedString, final: Bool, main isMain: Bool) {
            guard !isDone else { return }
            if isMain { main.take(text, final: final); onText(main.text) } else { named.take(text, final: final) }
        }
        private func readOne() {
            left -= 1
            if left <= 0 { finished() }
        }
        private func finished() {
            isDone = true
            ended?.resume()
            ended = nil
        }
        /// The names that a text has, as words of their own.
        static func names(_ hints: [String], in text: String) -> Set<String> {
            let lower = text.lowercased()
            return Set(hints.map { $0.lowercased() }.filter { name in
                // Simple word ends, so that "the Kuiper belt's edge" has the name too.
                guard let r = try? Regex("\\b" + NSRegularExpression.escapedPattern(for: name) + "\\b").wordBoundaryKind(.simple) else { return false }
                return lower.contains(r)
            })
        }
        /// The newer recogniser's words, unless the dictation that listened for the names heard one of them that it missed.
        static func better(_ main: String, _ named: String, hints: [String]) -> String {
            guard !named.isEmpty, !hints.isEmpty else { return main }
            return names(hints, in: named).subtracting(names(hints, in: main)).isEmpty ? main : named
        }
        func end(within seconds: Double) async -> Heard {
            if !isDone {
                let analyzer = analyzer
                // It writes the last words once the sound has ended.
                Task { try? await analyzer.finalizeAndFinishThroughEndOfInput() }
                let limit = Task { [weak self] in try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled { self?.finished() } }
                if !isDone { await withCheckedContinuation { ended = $0 } }
                limit.cancel()
            }
            let chosen = Self.better(main.text, named.text, hints: hints), used = chosen == main.text || named.confidences.isEmpty ? main : named
            // Without a settled result it is as unsure as the older recogniser is then, so the Chinese one is not outweighed by guesswork.
            let heard = Heard(text: chosen, confidence: used.confidences.isEmpty ? 0 : used.confidences.reduce(0, +) / Double(used.confidences.count))
            #if DEBUG
            if !named.text.isEmpty { Ear.log.append("named: \(named.text)") }
            #endif
            cancel()
            return heard
        }
        func cancel() {
            request.endAudio()
            let analyzer = analyzer
            Task { await analyzer.cancelAndFinishNow() }
            reading.forEach { $0.cancel() }
            reading = []
            finished()
        }
    }

    /// Apple's older recogniser, for a language this Mac has no newer one for.
    private final class Older: Line {
        let language: SpokenLanguage, sfRequest = SFSpeechAudioBufferRecognitionRequest()
        var request: any Hearing { sfRequest }
        var text: String { transcript.text }
        var settled: String { transcript.settled }
        private let recognizer: SFSpeechRecognizer
        private(set) var transcript = Transcript(), isDone = false
        private(set) var confidence = 0.0
        private var task: SFSpeechRecognitionTask?, ended: CheckedContinuation<Void, Never>?
        var onText: (String) -> Void = { _ in }

        init?(_ language: SpokenLanguage, hints: [String] = []) {
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.rawValue)), recognizer.isAvailable else { return nil }
            (self.language, self.recognizer) = (language, recognizer)
            sfRequest.shouldReportPartialResults = true
            sfRequest.taskHint = .dictation
            sfRequest.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
            sfRequest.contextualStrings = hints
            task = recognize(recognizer, sfRequest) { [weak self] in self?.take($0) }
        }
        private func take(_ new: Result) {
            guard !isDone else { return }
            if let text = new.text {
                transcript.take(text, closes: new.closes)
                if new.confidence > 0 { confidence = new.confidence }
                onText(transcript.text)
            }
            if new.isFinal || new.failed { isDone = true; release() }
        }
        /// After the last sound was handed over. The last word is usually there within half a second.
        func end(within seconds: Double) async -> Heard {
            if !isDone {
                let limit = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled { release() } }
                await withCheckedContinuation { ended = $0 }
                limit.cancel()
            }
            cancel()
            return Heard(text: transcript.text, confidence: confidence)
        }
        func cancel() {
            isDone = true
            task?.cancel()
            task = nil
            release()
        }
        private func release() {
            ended?.resume()
            ended = nil
        }
    }

    /// macOS answers these on other threads.
    private nonisolated static func mayRecognize() async -> Bool {
        await withCheckedContinuation { done in SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) } }
    }
    private struct Result: Sendable { var text: String?, closes: Bool, isFinal: Bool, confidence: Double, failed: Bool }
    private nonisolated static func recognize(_ recognizer: SFSpeechRecognizer, _ request: SFSpeechAudioBufferRecognitionRequest, _ take: @escaping @MainActor (Result) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let words = result?.bestTranscription.segments ?? []
            let new = Result(text: result?.bestTranscription.formattedString, closes: result?.speechRecognitionMetadata != nil, isFinal: result?.isFinal == true,
                             confidence: words.isEmpty ? 0 : words.reduce(0) { $0 + Double($1.confidence) } / Double(words.count), failed: error != nil)
            DispatchQueue.main.async { MainActor.assumeIsolated { take(new) } }
        }
    }
}

/// Where the sound of a question goes: a recogniser that listens. It is handed the sound on the thread of the microphone.
nonisolated protocol Hearing: AnyObject {
    func append(_ buffer: AVAudioPCMBuffer)
    func endAudio()
}
extension SFSpeechAudioBufferRecognitionRequest: Hearing {}

/// The sound for the newer recogniser, in the form it takes.
nonisolated final class Sink: Hearing, @unchecked Sendable {
    private let lock = NSLock(), format: AVAudioFormat, input: AsyncStream<AnalyzerInput>.Continuation
    private var converter: AVAudioConverter?, isClosed = false
    init(format: AVAudioFormat, input: AsyncStream<AnalyzerInput>.Continuation) { (self.format, self.input) = (format, input) }
    func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock {
            guard !isClosed, buffer.frameLength > 0 else { return }
            if buffer.format == format { input.yield(AnalyzerInput(buffer: buffer)); return }
            if converter?.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: format) }
            guard let converter else { return }
            let frames = AVAudioFrameCount((Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate).rounded(.up)) + 32
            guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
            var given = false, error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if given { status.pointee = .noDataNow; return nil }
                given = true
                status.pointee = .haveData
                return buffer
            }
            if error == nil, out.frameLength > 0 { input.yield(AnalyzerInput(buffer: out)) }
        }
    }
    func endAudio() {
        lock.withLock {
            guard !isClosed else { return }
            isClosed = true
            input.finish()
        }
    }
}

/// The sound of one question, only in memory. It is written on the thread of the microphone.
nonisolated final class Tape: @unchecked Sendable {
    private let lock = NSLock(), keeps: Bool
    private var now = 0 as Float
    init(keeps: Bool = true) { self.keeps = keeps }
    /// How loud it is at the moment.
    var level: Float { lock.withLock { now } }
    /// Only so much of the last sound stays. Nil: all of it.
    private var most: Double?, kept = 0.0, voiced = 0.0, deaf = false
    var isDeaf: Bool { get { lock.withLock { deaf } } set { lock.withLock { deaf = newValue } } }
    /// Seconds in which somebody spoke.
    var spoken: Double { lock.withLock { voiced } }
    func keep(seconds: Double) { lock.withLock { most = seconds; trim() } }
    func forget() { lock.withLock { (buffers, kept) = ([], 0) } }
    var seconds: Double { lock.withLock { kept } }
    private func trim() { while let most, kept > most, let first = buffers.first { kept -= Double(first.frameLength) / first.format.sampleRate; buffers.removeFirst() } }
    private var buffers: [AVAudioPCMBuffer] = [], floor = 0.02 as Float, sound: Double?
    private var live: (any Hearing)?
    /// Gets all of it as well, for ChatGPT.
    var cutter: SoundCutter?
    /// The microphone was closed: a recogniser attached after that is told the sound has ended.
    private var isEnded = false
    var listener: (any Hearing)? {
        get { lock.withLock { live } }
        set { lock.withLock { live = newValue } }
    }
    var lastSound: Double? { lock.withLock { sound } }

    func append(_ buffer: AVAudioPCMBuffer) {
        var sum: Float = 0
        if let samples = buffer.floatChannelData?[0] { for i in stride(from: 0, to: Int(buffer.frameLength), by: 4) { sum += samples[i] * samples[i] } }
        let level = (sum / Float(max(1, buffer.frameLength / 4))).squareRoot()
        lock.withLock {
            now = level
            guard !deaf else { return }
            let long = Double(buffer.frameLength) / buffer.format.sampleRate
            if keeps { buffers.append(buffer); kept += long; trim() }
            // A voice stands out from the room, however loud that is.
            if level > max(0.004, floor * 3) { sound = ProcessInfo.processInfo.systemUptime; voiced += long }
            // An input that has just been opened can give nothing at all, which says nothing about the room.
            if level > 0.0003 { floor = level < floor ? level : floor * 1.002 }
            live?.append(buffer)
        }
        if !isDeaf { cutter?.append(buffer) }
    }
    /// From now on the sound goes to it, after all that was heard before.
    func attach(_ request: any Hearing) {
        lock.withLock {
            for b in buffers { request.append(b) }
            live = request
            if isEnded { request.endAudio() }
        }
    }
    func end() {
        let listener = lock.withLock { isEnded = true; return live }
        listener?.endAudio()
    }
    func play(to request: any Hearing) {
        for b in lock.withLock({ buffers }) { request.append(b) }
        request.endAudio()
    }
}

/// Opening an input can take a second, for example with headphones, so it never happens on the main thread.
nonisolated final class Microphone: @unchecked Sendable {
    private let queue = DispatchQueue(label: "microphone"), tape: Tape, device: String?
    // Both only on the queue.
    private var engine: AVAudioEngine?, direct: DirectInput?, isClosed = false, watching: (any NSObjectProtocol)?
    /// How often it was opened. What an earlier opening still says is not listened to.
    private var opening = 0

    init(_ tape: Tape, device: String? = nil) { (self.tape, self.device) = (tape, device) }

    #if DEBUG
    /// A recording that is heard instead of the microphone, as fast as it was spoken.
    nonisolated(unsafe) static var recording: URL?
    private func play(_ file: URL) {
        Task.detached { [self] in
            guard let sound = try? AVAudioFile(forReading: file) else { return }
            let start = ContinuousClock.now
            var far = 0.0
            while let buffer = AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: 1024) {
                if queue.sync(execute: { isClosed }) { return }
                if sound.framePosition < sound.length { try? sound.read(into: buffer) } else { buffer.frameLength = 1024 }
                tape.append(buffer)
                far += Double(buffer.frameLength) / sound.processingFormat.sampleRate
                try? await Task.sleep(until: start + .seconds(far))
            }
        }
    }
    #endif
    func open() async throws {
        #if DEBUG
        if let file = Self.recording { return play(file) }
        #endif
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async { done.resume(with: Result { try self.begin() }) }
        }
    }
    private func begin() throws {
        guard !isClosed else { throw CancellationError() }
        opening += 1
        let tape = tape, now = opening
        // One that is not connected at the moment is replaced by the one from System Settings. The engine is only for that one: given another device it says each
        // time that it was changed, and started again for that reason it says so again, without an end, and hears nothing.
        if let device, let number = AudioInput.device(device),
           let direct = DirectInput(number, on: queue, heard: { tape.append($0) }, changed: { [weak self] in self?.again(now) }) { return self.direct = direct }
        let engine = AVAudioEngine(), input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // Without a microphone the format is empty, and a tap on it would end the app.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw Ear.Problem.noInput }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in tape.append(buffer) }
        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        self.engine = engine
        // It stops by itself when headphones come, go or change to their call mode.
        if let watching { NotificationCenter.default.removeObserver(watching) }
        watching = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
            guard let self else { return }
            queue.async { self.again(now) }
        }
    }
    private func again(_ said: Int) {
        guard said == opening, !isClosed, engine != nil || direct != nil else { return }
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        direct?.close()
        (engine, direct) = (nil, nil)
        // Without an input there is nothing more to hear, and the recogniser ends with what it has.
        do { try begin() } catch { tape.end() }
    }
    func close() {
        queue.async { [self] in
            guard !isClosed else { return }
            isClosed = true
            engine?.inputNode.removeTap(onBus: 0)
            engine?.stop()
            direct?.close()
            (engine, direct) = (nil, nil)
            if let watching { NotificationCenter.default.removeObserver(watching) }
            watching = nil
            tape.end()
        }
    }
}

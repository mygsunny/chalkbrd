import AppKit
import Observation
import ProviderKit

/// The board that is open: takes what is said, asks the AI, puts what comes back on the pages, and says when the pen and the voice may go on.
/// The AI writes ahead; the pen draws what is written at its own pace, one page after the other; the voice says a sentence when its step is begun.
@Observable final class BoardCenter {
    enum Work: Equatable { case idle, thinking, writing }
    private(set) var board = Board()
    /// The page that is seen.
    private(set) var pageID: UUID
    private(set) var history = History()
    private(set) var work = Work.idle
    /// What went wrong, until the next request; and a short word that goes by itself.
    private(set) var problem: String?
    private(set) var notice: String?
    /// The plan is used up: what is said is kept, and drawn when it can be.
    private(set) var isLimited = false
    private(set) var isLost = false

    // What of the pages is seen
    /// The steps that may be drawn. What is written for another page waits until the pen is done with this one.
    private(set) var released: Set<Int> = []
    /// Steps that are there at once, without being drawn: opened from a file, or left before the pen was done.
    private(set) var instant: Set<Int> = []
    /// Pages that something was drawn on while another one was looked at.
    private(set) var unseen: Set<UUID> = []
    private(set) var arrivals: [Arrival] = []
    struct Arrival: Equatable { var page: UUID, step: Int }
    /// The board turns to the page that is drawn on. Not after somebody turned away by hand.
    private(set) var follows = true
    /// The page the pen is busy on, and when it began a line last.
    private(set) var drawing: UUID?
    @ObservationIgnored private var drewAt = ContinuousClock.now
    @ObservationIgnored private var begun: Set<Int> = []
    /// The way the page turned last, for the picture of it.
    private(set) var turnsBack = false

    // Listening
    enum Hearing: Equatable { case none, held, open }
    private(set) var hearing = Hearing.none
    private(set) var heard = ""
    @ObservationIgnored private var feed: LiveFeed?
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var ticking: Task<Void, Never>?
    /// When a voice was heard last, as the microphone tells it.
    @ObservationIgnored var lastSound: () -> Double? = { nil }
    /// The app speaks while the microphone is open: what comes in then is not words.
    @ObservationIgnored var onDeaf: (Bool) -> Void = { _ in }

    @ObservationIgnored private let provider: any GenerationProvider
    @ObservationIgnored let narrator: Narrator
    @ObservationIgnored let store: BoardStore?
    @ObservationIgnored var choice: () -> LaneChoice = { LaneChoice() }
    @ObservationIgnored var models: () async throws -> [ProviderModel] = { [] }
    @ObservationIgnored var speaks: () -> Bool = { true }
    @ObservationIgnored var speaksInPauses: () -> Bool = { true }
    @ObservationIgnored var eagerness: () -> LiveFeed.Eagerness = { .normal }
    @ObservationIgnored var onProblem: (ProviderError) -> Void = { _ in }
    @ObservationIgnored var onAnswer: (Answer) -> Void = { _ in }
    @ObservationIgnored var onOpened: (UUID) -> Void = { _ in }
    @ObservationIgnored var newStyle: () -> DrawingStyle = { .finePen }
    @ObservationIgnored var newPaper: () -> PaperTone = { .light }
    /// The two switches of the movement.
    @ObservationIgnored var animates: () -> Bool = { false }
    @ObservationIgnored var livesOn: () -> Bool = { false }
    @ObservationIgnored var movesLively: () -> Bool = { false }
    private func blank() -> BoardPage { var page = BoardPage(); page.base = newPaper() == .night ? .night : nil; return page }
    @ObservationIgnored var standstill = (first: Duration.seconds(75), later: Duration.seconds(25))
    @ObservationIgnored var clock: () -> Double = { ProcessInfo.processInfo.systemUptime }
    @ObservationIgnored private var serial = 0
    @ObservationIgnored private var group = 0

    init(provider: any GenerationProvider, narrator: Narrator, store: BoardStore? = nil) {
        (self.provider, self.narrator, self.store) = (provider, narrator, store)
        let first = Board()
        board = first
        pageID = first.pages[0].id
        narrator.onSaid = { [weak self] _ in self?.said() }
    }
    private func next() -> Int { serial = max(serial, board.highest) + 1; return serial }
    private func newGroup() -> Int { group += 1; return group }

    var page: BoardPage { board[pageID] ?? board.pages[0] }
    var number: Int { (board.index(pageID) ?? 0) + 1 }
    /// What is seen of a page by now.
    func seen(_ page: BoardPage) -> BoardPage {
        var out = page
        // What is to happen is not seen before it does.
        if let film = page.film, film.id == awaited, let before = page.beforeFilm { out = before; for d in film.acts where d.verb.brings { for w in d.who { out.setHidden(.step(w), true) } } }
        out.steps = page.steps.filter { released.contains($0.id) }
        return out
    }
    /// Strokes at the beginning of a page that are there at once.
    func passed(_ page: BoardPage) -> Int { page.steps.prefix { instant.contains($0.id) }.reduce(0) { $0 + $1.sketch.count } }
    var paper: PaperTone { board.style.paper ?? page.paper }
    /// Which page of a whole story is being drawn, and how many it has.
    var tale: (page: Int, of: Int)? { let ask = running?.ask.page ?? 0 > 0 ? running?.ask : pending.first { $0.page > 0 }; return ask.map { ($0.page, $0.plan.count) } }
    var isBusy: Bool { work != .idle || !arrivals.isEmpty || drawing != nil || awaited != nil }
    /// What is written below the page.
    var caption: String {
        if let line = narrator.current { return line.text }
        return captionStep.flatMap { id in page.steps.first { $0.id == id }?.say } ?? ""
    }
    private var captionStep: Int? { didSet { captionEnds?.cancel(); if let id = captionStep { captionEnds = Task { let long = Words.seconds(say(id) ?? "") + 3; try? await Task.sleep(for: .seconds(long)); while narrator.isSpeaking, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(300)) }; if !Task.isCancelled { captionStep = nil } } } } }
    @ObservationIgnored private var captionEnds: Task<Void, Never>?

    // MARK: Asking

    struct Ask: Equatable { var words: String, isLive = false, isLast = false, group: Int, tries = 0
        /// One page of a story that was thought out as a whole: which one, and all of them.
        var page = 0, plan: [String] = []
        /// Somebody was drawn without eyes or a mouth, and gets them.
        var isFace = false
    }
    /// Asked while another answer is being written: its turn comes as soon as that is there, while the pen still draws.
    private(set) var pending: [Ask] = []
    @ObservationIgnored private var running: (ask: Ask, task: Task<Void, Never>)?
    /// What could not be drawn, in order, for Try Again.
    private(set) var failed: [Ask] = []
    /// A moment before it is tried again.
    @ObservationIgnored private var isPausing = false
    /// Photos may go to ChatGPT.
    @ObservationIgnored var mayShare: () -> Bool = { true }
    /// Closes the microphone, for what cannot be done while it is open.
    @ObservationIgnored var closeMicrophone: () -> Void = {}

    /// Something typed, or said with the keys held.
    func ask(_ words: String) {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return }
        stopReading()
        if let command = Words.command(words) { return perform(command) }
        // Drawn on the page that is looked at, unless one is being drawn on.
        if !isBusy { (focus, follows) = (pageID, true) }
        enqueue(Ask(words: words, group: newGroup()))
    }
    private func enqueue(_ ask: Ask) {
        pending.append(ask)
        pump()
    }
    /// The page an answer goes on from: where it was drawn last, or what somebody turned to.
    @ObservationIgnored private var focus: UUID?
    private func pump() {
        guard running == nil, !isLimited, !isPausing, !pending.isEmpty else { return }
        let ask = pending.removeFirst()
        if failed.isEmpty { problem = nil }
        if !ask.isLive { follows = true }
        let from = focus.flatMap { board.index($0) == nil ? nil : $0 } ?? pageID
        // Redo goes only once something is drawn: it may be what is asked for.
        history.note(board, group: ask.group, name: ask.words, clears: false)
        let sent = photos(from, for: ask), input = BoardPrompt.input(board, current: from, words: ask.words, isOpen: ask.isLive && hearing == .open, isLast: ask.isLast, hasPictures: !sent.isEmpty, photoWords: mayShare(), selected: from == pageID ? selected : nil, plan: ask.plan, page: ask.page)
        if !ask.isLast, !ask.isFace { board.said.append(.init(text: ask.words)) }
        work = .thinking
        Log.line("send \(ask.isLast ? "last " : "")| \(ask.words)")
        if speaks(), hearing == .none { narrator.prepare() }
        running = (ask, Task { await answer(ask, input, from, sent) })
    }
    /// The photos that go along: those of the page it goes on from, or, when the photo is spoken of, the last ones there are. None when they may not be sent.
    private func photos(_ from: UUID, for ask: Ask) -> [Photo] {
        guard mayShare() else { return [] }
        let own = board[from]?.photos ?? []
        return Array((own.isEmpty && Self.meansPhoto(ask.words) ? board.pages.last { !$0.photos.isEmpty }?.photos ?? [] : own).suffix(2))
    }
    static func meansPhoto(_ words: String) -> Bool { words.contains(/\b(?:photos?|photograph|image|reference|uploaded?)\b/.ignoresCase()) || words.contains(/照片|相片|图片|圖片/) }

    /// The conversation with the AI goes on for a few requests, instead of beginning anew with each: its first line comes most of a second sooner.
    /// It begins anew when the AI has seen something that is not so any more, or was told how to draw in another way.
    private struct Talk { var id: String, count: Int, style: DrawingStyle, moves: Bool, lives: Bool, plans: Bool, board: UUID, pages: [UUID] = [], steps: Set<Int> = [], photos: Set<UUID> = [] }
    /// All that the AI saw in it is still so.
    private func holds(_ c: Talk, plans: Bool) -> Bool {
        let steps = Set(board.pages.flatMap(\.steps).map(\.id)), photos = Set(board.pages.flatMap(\.photos).map(\.id))
        return c.count < Self.longestTalk && c.style == board.style && c.moves == animates() && c.lives == livesOn() && c.plans == plans && c.board == board.id && Array(board.pages.map(\.id).prefix(c.pages.count)) == c.pages && c.steps.isSubset(of: steps) && c.photos.isSubset(of: photos) && (c.photos.isEmpty || mayShare())
    }
    @ObservationIgnored private var conversation: Talk?
    static let longestTalk = 6
    static let mostBlanks = 200, longestAnswer = Duration.seconds(150)
    private func endTalk() { if let id = conversation?.id { Task { await provider.release(threadID: id) } }; conversation = nil }
    private struct Stalled: LocalizedError { var errorDescription: String? { "ChatGPT stopped answering." } }
    private func answer(_ ask: Ask, _ input: String, _ from: UUID, _ sent: [Photo]) async {
        var record = Answer(isLive: ask.isLive)
        if let c = conversation, !holds(c, plans: !ask.isLive) { endTalk() }
        let start = ContinuousClock.now, before = board, style = board.style
        func ms() -> Int { Int((ContinuousClock.now - start) / .milliseconds(1)) }
        serial = max(serial, before.highest)
        // Not `next()`: the board is being changed while it is asked for a number.
        func count() -> Int { serial += 1; return serial }
        var reply = Reply(before, current: from), commands: [Words.Command] = [], plan: [String] = []
        func use(_ events: [Reply.Event]) {
            isMidStep = reply.isMidStep
            for e in events {
                switch e {
                case .drawn(let page, let step, let isNew):
                    if record.firstStroke == nil { record.firstStroke = ms(); work = .writing }
                    if !ask.isLive { history.clearFuture() }
                    if owners[step] == nil { owners[step] = ask.group }
                    if let now = board[page], let at = board.index(page) { history.absorb(now, at: at, since: ask.group, owners: owners) }
                    if reply.staged.contains(step) { instant.insert(step); begun.insert(step) } else if isNew { arrive(page, step) }
                    focus = page
                case .command(let c): commands.append(c)
                case .plan(let pages): plan += pages
                case .made, .nothing: break
                }
            }
        }
        // Not while somebody tells a story of their own.
        let moves = animates(), lives = livesOn(), plans = !ask.isLive
        do {
            let instructions = BoardPrompt.instructions(style, moves: moves, lives: lives, plans: plans), schema = BoardPrompt.schema(style, live: ask.isLive && hearing == .open ? ask.words : nil, moves: moves, lives: lives, plans: plans), pictures = sent.compactMap { store?.photo($0.file, of: board.id) }
            record.sent = instructions.count + input.count
            let available = try await models()
            var choice = choice().resolved(in: available)
            func run() async throws {
                guard let model = choice.model else { throw ProviderError(.modelUnavailable) }
                (record.model, record.effort) = (model, choice.effort)
                var reader = PartialObject()
                let stream = provider.generate(GenerationRequest(baseInstructions: instructions, input: input, outputSchema: Data(schema.utf8), model: model, effort: choice.effort, tier: choice.tier, threadID: conversation?.id, pictures: pictures))
                // An answer that has nothing more to say but may not end goes on with blanks for minutes.
                var blanks = 0
                reading: for try await event in watched(stream) {
                    try Task.checkCancellation()
                    switch event {
                    case .delta(let text):
                        if record.firstLetter == nil { record.firstLetter = ms() }
                        record.received += text.count
                        blanks = text.allSatisfy(\.isWhitespace) ? blanks + text.count : text.reversed().prefix(while: \.isWhitespace).count
                        if blanks > Self.mostBlanks || ContinuousClock.now - start > Self.longestAnswer { Log.line("answer cut after \(record.received)"); endTalk(); break reading }
                        for piece in reader.push(text) { use(reply.take(piece, &board, next: count)) }
                        if let piece = reader.unfinished() { use(reply.take(unfinished: piece, &board, next: count)) }
                    case .textReset:
                        // Written again from the start, so what was there of it goes.
                        reader = PartialObject()
                        let gone = reply.own
                        reply.takeBack(&board)
                        history.withdraw(gone, now: board, since: ask.group)
                        (reply, commands, plan) = (Reply(before, current: from), [], [])
                        tidy()
                    case .finished(let result):
                        record.usage = result.usage.map(AnswerUsage.init)
                        conversation = Talk(id: result.threadID, count: (conversation?.count ?? 0) + 1, style: style, moves: moves, lives: lives, plans: plans, board: before.id,
                                            pages: board.pages.map(\.id), steps: Set(board.pages.flatMap(\.steps).map(\.id)), photos: (conversation?.photos ?? []).union(sent.map(\.id)))
                    default: break
                    }
                }
            }
            do { try await run() } catch let error as ProviderError where conversation != nil && reply.steps == 0 && !Task.isCancelled && [.threadUnavailable, .invalidRequest, .tooLarge].contains(error.kind) {
                // The conversation may be gone: once more in a new one.
                endTalk()
                try await run()
            } catch let error as ProviderError where error.kind == .modelUnavailable && reply.steps == 0 && !Task.isCancelled {
                let other = choice.resolved(in: available, without: choice.model)
                guard let model = other.model, model != choice.model else { throw error }
                choice = other
                try await run()
            }
            try Task.checkCancellation()
            drop(&reply, ask)
            record.isDone = true
            finish(record)
            roll(reply)
            // No face stays incomplete. Once, and not while somebody is still telling: the next answer would come later.
            if !ask.isFace, !ask.isLive {
                for p in board.pages { for f in p.incomplete(reply.own) { pending.insert(face(f, (board.index(p.id) ?? 0) + 1, ask.group), at: 0) } }
            }
            history.forget(ask.group, ifSame: board)
            // Its pages come before anything that was asked for since.
            if !plan.isEmpty { pending.insert(contentsOf: plan.prefix(BoardPrompt.mostPages).enumerated().map { Ask(words: $1, group: newGroup(), page: $0 + 1, plan: plan) }, at: 0) }
            for c in commands {
                // What was said since belongs to the new board.
                let waiting = pending
                perform(c)
                if c == .newBoard { pending = waiting.filter { !$0.isLast } }
            }
            if reply.isFull { tell("This page is full. Say “new page” to go on.") }
            if reply.steps == 0, commands.isEmpty, !ask.isLive, !ask.isFace, reply.act == .nothing, plan.isEmpty { tell("There was nothing to draw in that.") }
        } catch {
            guard !Task.isCancelled else { return }
            endTalk()
            drop(&reply, ask)
            finish(record)
            history.forget(ask.group, ifSame: board)
            failed(ask, error, hasDrawn: reply.steps > 0)
        }
        changed()
        pump()
        tick()
    }
    private func drop(_ reply: inout Reply, _ ask: Ask) {
        let had = reply.own
        reply.dropOpen(&board)
        history.withdraw(had.subtracting(reply.own), now: board, since: ask.group)
    }
    private func finish(_ record: Answer) {
        var record = record
        record.total = Int(Date.now.timeIntervalSince(record.asked) * 1000)
        (running, work, isLost, isMidStep) = (nil, .idle, false, false)
        tidy()
        onAnswer(record)
    }
    private func failed(_ ask: Ask, _ error: any Error, hasDrawn: Bool) {
        let known = error as? ProviderError
        // Half a picture stays. Only what never began is asked again.
        if hasDrawn, known?.kind != .usageLimit { problem = error.localizedDescription; if let known { onProblem(known) }; return }
        if board.said.last?.text == ask.words, !hasDrawn { board.said.removeLast() }
        var again = ask
        again.tries += 1
        if known?.kind == .usageLimit {
            isLimited = true
            problem = (known?.message ?? "Your ChatGPT limit is reached.") + " What you say is kept, and drawn when it opens again."
            if !hasDrawn { pending.insert(again, at: 0) }
            let wait = max(60, min(3600, known?.resetsAt?.timeIntervalSinceNow ?? 300))
            limit = Task { try? await Task.sleep(for: .seconds(wait)); if !Task.isCancelled { tryAgain() } }
        } else if again.tries < 3, [.network, .busy, .connectionLost, .timedOut, .interrupted].contains(known?.kind) || error is Stalled {
            // A story must not lose a sentence because the network blinked.
            pending.insert(again, at: 0)
            (isLost, isPausing) = (true, true)
            limit = Task { try? await Task.sleep(for: retry * (ask.tries == 0 ? 1 : 4)); if !Task.isCancelled { isPausing = false; pump() } }
            return
        } else { failed.append(again); problem = error.localizedDescription }
        if let known { onProblem(known) }
    }
    @ObservationIgnored private var limit: Task<Void, Never>?
    @ObservationIgnored var retry = Duration.seconds(1)
    var canTryAgain: Bool { !failed.isEmpty || isLimited }
    func tryAgain() {
        limit?.cancel()
        (isLimited, isPausing, problem) = (false, false, nil)
        pending = failed.map { var a = $0; a.tries = 0; return a } + pending
        failed = []
        pump()
        pumpJobs()
    }
    /// The same events, but an answer that stands still ends.
    private func watched(_ stream: AsyncThrowingStream<GenerationEvent, any Error>) -> AsyncThrowingStream<GenerationEvent, any Error> {
        let (first, later) = standstill
        return AsyncThrowingStream { out in
            var last = ContinuousClock.now, began = false
            let reading = Task {
                do {
                    for try await event in stream {
                        if case .waiting(.retrying) = event { isLost = true } else { last = .now; isLost = false; if case .delta = event { began = true } }
                        out.yield(event)
                    }
                    out.finish()
                } catch { out.finish(throwing: error) }
            }
            let watching = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: min(.seconds(1), later / 4))
                    if !Task.isCancelled, ContinuousClock.now - last > (began ? later : first) { out.finish(throwing: Stalled()); return }
                }
            }
            out.onTermination = { _ in reading.cancel(); watching.cancel() }
        }
    }

    // MARK: Listening

    /// The keys are held (`held`), or the microphone stays open for a story.
    func listen(_ how: Hearing) {
        guard hearing != how else { return }
        stopReading()
        if hearing == .none {
            session += 1
            heard = ""
            feed = nil
            // Quiet while somebody talks. The pen goes on.
            later += narrator.queue.map(\.tag).compactMap { $0 == 0 ? nil : ($0, clock()) }
            silence()
        }
        hearing = how
        if how == .open {
            if !isBusy { (focus, follows) = (pageID, true) }
            feed = LiveFeed(eagerness(), at: clock())
            usedHand = false
            part = nil
            ticking?.cancel()
            ticking = Task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)); if Task.isCancelled { break }; tick() } }
        }
    }
    /// The stretch of the story between two pauses, and its number for Undo.
    @ObservationIgnored private var part: (feed: Int, group: Int)?
    private func stretch(_ n: Int) -> Int { if part?.feed != n { part = (n, newGroup()) }; return part!.group }
    func hear(settled: String, tail: String) {
        guard hearing != .none else { return }
        heard = LiveFeed.join(settled, tail)
        feed?.hear(settled: settled, tail: tail, at: clock())
        tick()
    }
    /// What the open microphone heard is drawn as soon as nothing else is being written, and said in its pauses.
    private func tick() {
        guard hearing == .open, feed != nil else { return }
        let now = clock(), sound = lastSound()
        if running != nil || !pending.isEmpty, feed!.stops(at: now, sound: sound) { return stop() }
        // What is pointed at or was drawn by hand is a job of its own, and waits for nobody.
        if running == nil && pending.isEmpty || hasMarks(), !isLimited {
            // The words before a pause belong to what they follow.
            let part = feed!.group
            // Drawn a while ago, and nothing was said to it.
            if isSilent(), now - (sound ?? 0) > 3.5 { _ = handed("") }
            // Words said over a line that is being drawn wait for it.
            if !isDrawing(), let words = feed!.next(at: now, sound: sound) { if !handed(words) { enqueue(Ask(words: words, isLive: true, group: stretch(part))) } }
        }
        speakInPause(now, sound)
    }
    /// The microphone is closed. `whole` is all that was said, as it is written in the end.
    func stopListening(_ whole: String, isDropped: Bool = false) {
        let was = hearing, waits = closing()
        // Whatever becomes of these words, what waited for them does so no longer.
        defer { forget(waits) }
        ticking?.cancel()
        onDeaf(false)
        hearing = .none
        heard = ""
        if was == .open, var f = feed {
            feed = nil
            let whole = whole.isEmpty ? f.text : whole, end = f.end(whole)
            let live = pending.filter { $0.isLive && !$0.isLast }.map(\.words)
            pending.removeAll { $0.isLive && !$0.isLast }
            let rest = (live + [end.rest]).filter { !$0.isEmpty }.joined(separator: Phrase.isChinese(whole) ? "" : " ")
            let last = stretch(f.group)
            // Also when the microphone is closed by something else: what was said is not lost.
            if LiveFeed.words(rest).isEmpty { if !isDropped { _ = handed("") } } else if !handed(rest) { enqueue(Ask(words: rest, isLive: true, group: last)) }
            // What was drawn from words that turned out otherwise is looked at once more.
            if end.differs, !isDropped, !usedHand { enqueue(Ask(words: end.whole, isLive: true, isLast: true, group: last)) }
        } else if was == .held, !isDropped, !handed(whole) { ask(whole) }
        sayLater()
    }

    // MARK: The voice

    /// Cuts the voice off. The microphone hears again: nobody tells of the end of a sentence that was cut.
    func silence() {
        narrator.stop()
        if hearing != .none { onDeaf(false) }
    }

    /// Sentences that could not be said when they were drawn, because somebody was talking.
    @ObservationIgnored private var later: [(step: Int, at: Double)] = []
    private func say(_ id: Int) -> String? { board.pages.lazy.flatMap(\.steps).first { $0.id == id }?.say }
    private func tell(step id: Int) {
        guard let text = say(id), !text.isEmpty else { return }
        captionStep = id
        guard speaks() else { return }
        if hearing != .none { later.append((id, clock())) } else { narrator.add(.init(text, tag: id, cents: cents(id))) }
    }
    /// How the one who says it sounds.
    private func cents(_ id: Int) -> Double { for p in board.pages { if let s = p.steps.first(where: { $0.id == id }) { return p.cents(s) } }; return 0 }
    /// Whose mouth moves now, and how far it is open.
    func speaking() -> (who: Int, level: Double)? {
        guard let line = narrator.current, let who = page.steps.first(where: { $0.id == line.tag })?.by else { return nil }
        // Where only the voice itself knows how loud it is, the mouth goes on by itself.
        return (who, Speaking.level ?? { let t = clock(); return max(0, 0.45 + 0.35 * sin(t * 17) + 0.3 * sin(t * 9.3)) }())
    }
    private func speakInPause(_ now: Double, _ sound: Double?) {
        guard speaks(), speaksInPauses(), narrator.current == nil else { return }
        // A sentence about what was drawn long ago is left out: the story has gone on.
        later.removeAll { now - $0.at > 12 }
        guard let last = later.last, now - (sound ?? 0) > 2, let text = say(last.step) else { return }
        later = []
        onDeaf(true)
        narrator.add(.init(text, tag: last.step, cents: cents(last.step)))
    }
    /// The person is done: what was drawn just now is told, not the whole story again.
    private func sayLater() {
        let now = clock(), fresh = later.filter { now - $0.at < 12 }.suffix(2)
        later = []
        guard speaks() else { return }
        for s in fresh { if let text = say(s.step) { narrator.add(.init(text, tag: s.step, cents: cents(s.step))) } }
    }
    private func said() {
        if hearing != .none { Task { try? await Task.sleep(for: .milliseconds(350)); if narrator.current == nil { onDeaf(false) } } }
        direct()
    }
    /// The pen waits with the next thing that is talked about until the sentence before is over, so that the voice does not fall behind. Not for long, and
    /// not while somebody talks.
    func mayDraw(_ id: Int) -> Bool {
        guard hearing == .none, let now = narrator.current, now.tag != id, now.tag != 0, !begun.contains(id), let text = say(id), !text.isEmpty else { return true }
        return ContinuousClock.now - drewAt > .seconds(9)
    }
    /// How many seconds the voice still needs for the sentence that belongs to this step. The drawing has as long.
    func voiceLeft(_ id: Int) -> Double? {
        guard hearing == .none, let now = narrator.current, now.tag == id else { return nil }
        let all = Words.seconds(now.text) / max(1, narrator.rate())
        return max(0.4, all * (1 - (narrator.heard() ?? 0)))
    }
    var pace: Double { speaks() ? max(1, min(2, narrator.rate())) : 1 }

    // MARK: Reading aloud

    private(set) var isReading = false
    @ObservationIgnored private var readingTask: Task<Void, Never>?
    /// All sentences from this page on, turning the pages.
    func readAloud() {
        guard !isReading else { return stopReading() }
        // The Mac would hear itself read.
        if hearing != .none { closeMicrophone() }
        guard board.pages.contains(where: { $0.steps.contains { !$0.say.isEmpty } }) else { return tell("There is nothing to read yet.") }
        silence()
        isReading = true
        let from = board.pages[(board.index(pageID) ?? 0)...].contains { $0.steps.contains { !$0.say.isEmpty } } ? board.index(pageID) ?? 0 : 0
        readingTask = Task {
            for page in board.pages[from...] {
                if page.id != pageID { turn(to: page.id); try? await Task.sleep(for: .seconds(0.6)) }
                for s in page.steps where !s.say.isEmpty && !Task.isCancelled {
                    captionStep = s.id
                    narrator.add(.init(s.say, tag: s.id, cents: page.cents(s)), isAsked: true)
                    while narrator.isSpeaking, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(60)) }
                }
                if Task.isCancelled { return }
                try? await Task.sleep(for: .seconds(0.7))
            }
            if !Task.isCancelled { isReading = false }
        }
    }
    func stopReading() {
        guard isReading else { return }
        readingTask?.cancel()
        isReading = false
        silence()
    }

    // MARK: What happens on a page

    /// The film that is about to be seen, or is seen: until it is over the page is shown as it was before.
    private(set) var awaited: UUID?
    /// Its pictures may be made now, and it begins as soon as they are.
    private(set) var isPlaying = false
    @ObservationIgnored private var rolling: Task<Void, Never>?
    private func roll(_ reply: Reply) {
        released.formUnion(reply.staged)
        instant.formUnion(reply.staged)
        begun.formUnion(reply.staged)
        // The page that is looked at first; one film at a time.
        let all = reply.acts.filter { board[$0.key] != nil }
        guard let at = all[pageID] != nil ? pageID : all.keys.first else { return }
        let calm = !movesLively()
        for (id, acts) in all { board[id]?.play(acts, calm: calm) }
        begin(at, saying: Array(reply.staged).sorted())
    }
    private func begin(_ at: UUID, saying steps: [Int]) {
        guard let film = board[at]?.film else { return }
        rolling?.cancel()
        (awaited, isPlaying) = (film.id, false)
        rolling = Task {
            // The pen finishes first, and the voice what it says.
            let since = ContinuousClock.now
            while !arrivals.isEmpty || drawing != nil || narrator.isSpeaking && hearing == .none, ContinuousClock.now - since < .seconds(12), !Task.isCancelled { try? await Task.sleep(for: .milliseconds(60)) }
            guard !Task.isCancelled, awaited == film.id else { return }
            if pageID != at { if follows { show(at); try? await Task.sleep(for: Self.turnTime) } else { return filmEnds() } }
            guard !Task.isCancelled, awaited == film.id else { return }
            isPlaying = true
            for s in steps { tell(step: s) }
            // Whatever happens, it is over some time.
            try? await Task.sleep(for: .seconds(film.lasts + 8))
            if !Task.isCancelled, awaited == film.id { filmEnds() }
        }
    }
    #if DEBUG
    func moveAnew(calm: Bool) { for p in board.pages { if let f = p.film, var b = p.beforeFilm { b.film = nil; b.play(f.acts, calm: calm); board[p.id] = b } } }
    #endif
    func filmEnds() { rolling?.cancel(); rolling = nil; if awaited != nil { (awaited, isPlaying) = (nil, false) } }
    func playAgain() {
        guard page.film != nil else { return }
        board[pageID]?.renew()
        begin(pageID, saying: [])
    }

    // MARK: What is seen

    private func arrive(_ page: UUID, _ step: Int) {
        arrivals.append(Arrival(page: page, step: step))
        direct()
    }
    @ObservationIgnored private var directing: Task<Void, Never>?
    @ObservationIgnored private var turnedAt = ContinuousClock.now - .seconds(9)
    static let turnTime = Duration.milliseconds(420)
    /// Gives the pen what it may draw next: one page after the other, in the order in which it was written.
    private func direct() {
        while let first = arrivals.first {
            guard board.index(first.page) != nil else { arrivals.removeFirst(); continue }
            if first.page == pageID {
                guard ContinuousClock.now - turnedAt > Self.turnTime else { return wait() }
                arrivals.removeFirst()
                released.insert(first.step)
                // A step that only says something has no line to begin with.
                if board[first.page]?.steps.first(where: { $0.id == first.step })?.sketch.isEmpty == true { begun.insert(first.step); tell(step: first.step) }
            } else if follows {
                // Not before the pen has begun what it was just given here.
                if ContinuousClock.now - max(drewAt, turnedAt) < .seconds(9), board[pageID]?.steps.contains(where: { released.contains($0.id) && !begun.contains($0.id) && !instant.contains($0.id) }) == true { return wait() }
                // The pen finishes this page, and the voice what it says about it.
                if drawing != nil, ContinuousClock.now - drewAt < .seconds(9) { return wait() }
                if hearing == .none, narrator.isSpeaking, ContinuousClock.now - drewAt < .seconds(7) { return wait() }
                show(first.page)
            } else {
                // Somebody looks at another page: it is finished there quietly.
                arrivals.removeFirst()
                released.insert(first.step)
                instant.insert(first.step)
                unseen.insert(first.page)
            }
        }
        directing?.cancel()
        directing = nil
    }
    private func wait() {
        guard directing == nil else { return }
        directing = Task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(80)); if Task.isCancelled { return }; directing = nil; direct(); return } }
    }
    private func show(_ id: UUID) {
        guard id != pageID, let to = board.index(id) else { return }
        turnsBack = to < (board.index(pageID) ?? 0)
        leave()
        pageID = id
        unseen.remove(id)
        turnedAt = .now
        captionStep = nil
        (selected, dragged) = (nil, nil)
        if awaited != nil, board[id]?.film?.id != awaited { filmEnds() }
    }
    /// What the pen had not finished here is there when somebody comes back.
    private func leave() {
        for s in board[pageID]?.steps ?? [] where released.contains(s.id) { instant.insert(s.id) }
        drawing = nil
    }
    /// By hand, or asked for.
    func turn(to id: UUID) {
        guard id != pageID, board.index(id) != nil else { return }
        show(id)
        // While an answer comes in, whoever turns away wants to stay there.
        follows = running == nil && arrivals.isEmpty || arrivals.first?.page == id || arrivals.isEmpty && focus == id
        if running == nil, arrivals.isEmpty { focus = id }
        direct()
    }
    func turn(by n: Int) {
        guard let i = board.index(pageID), board.pages.indices.contains(i + n) else { return }
        stopReading()
        turn(to: board.pages[i + n].id)
    }

    // The page tells where its pen is.
    func penBegins(_ page: UUID, step: Int) {
        guard page == pageID else { return }
        (drawing, drewAt) = (page, .now)
        guard begun.insert(step).inserted else { return }
        tell(step: step)
    }
    func penWorks(_ page: UUID) { if page == pageID { (drawing, drewAt) = (page, .now) } }
    func penRests(_ page: UUID) { if drawing == page { drawing = nil; drewAt = .now; direct() } }
    /// More strokes of a step are on their way.
    var isStreaming: Bool { work == .writing }

    // MARK: Changes

    func perform(_ c: Words.Command) {
        switch c {
        case .undo: canUndo ? undo() : tell("There is nothing to undo.")
        case .redo: canRedo ? redo() : tell("There is nothing to redo.")
        case .stop: stop()
        case .next: turn(by: 1)
        case .previous: turn(by: -1)
        case .page(let n): board.pages.indices.contains(n - 1) ? turn(to: board.pages[n - 1].id) : tell("There is no page \(n).")
        case .newPage: addPage()
        case .newBoard: newBoard()
        case .readAloud: readAloud()
        }
    }
    func tell(_ text: String) {
        notice = text
        noticing?.cancel()
        noticing = Task { try? await Task.sleep(for: .seconds(4)); if !Task.isCancelled { notice = nil } }
    }
    @ObservationIgnored private var noticing: Task<Void, Never>?

    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo && running == nil && jobs.isEmpty }
    /// All that was drawn since the last pause goes, or the last thing somebody did by hand.
    func undo() {
        stopReading()
        // What is taken back is not worked on any more; what was asked for before goes on.
        let last = history.past.last?.group
        if running == nil || last == nil || running!.ask.group >= last! { cancelWork(); endTalk() }
        if let last { cancelJobs { $0.group >= last }; lifted.removeAll { $0.group >= last } }
        guard let old = history.undo(board) else { return pump() }
        silence()
        filmEnds()
        board = old
        for i in board.pages.indices { board.pages[i].mend() }
        // What comes back was drawn before.
        let waiting = Set(arrivals.map(\.step))
        for s in board.pages.flatMap(\.steps) where !released.contains(s.id) && !waiting.contains(s.id) { released.insert(s.id); instant.insert(s.id); begun.insert(s.id) }
        // Seen by whoever undoes it.
        settle()
        changed()
        pump()
    }
    func redo() {
        endTalk()
        guard canRedo, let new = history.redo(board, group: newGroup()) else { return }
        let before = Set(board.pages.flatMap(\.steps).map(\.id)), pages = Set(board.pages.map(\.id))
        board = new
        for page in new.pages { for s in page.steps where !before.contains(s.id) { released.insert(s.id); begun.insert(s.id); if page.id != pageID { instant.insert(s.id) } else { instant.remove(s.id) } } }
        if let back = new.pages.first(where: { !pages.contains($0.id) }) { show(back.id) }
        settle()
        changed()
    }
    /// The page that is open may be gone, and so may what was still to be drawn.
    private func settle() {
        tidy()
        if board.index(pageID) == nil { let last = board.pages.last!.id; (pageID, turnedAt, turnsBack) = (last, .now, true); drawing = nil }
        focus = pageID
        follows = true
    }
    private func tidy() {
        let there = Set(board.pages.flatMap(\.steps).map(\.id))
        arrivals.removeAll { !there.contains($0.step) }
        released.formIntersection(there)
        instant.formIntersection(there)
        begun.formIntersection(there)
        later.removeAll { !there.contains($0.step) }
        if let s = selected, !page.layers.contains(where: { $0.id == s }) { selected = nil }
        unseen.formIntersection(board.pages.map(\.id))
        if board.index(pageID) == nil { pageID = board.pages.last!.id; drawing = nil }
    }
    private func cancelWork() {
        guard let r = running else { return }
        let before = Set(board.pages.flatMap(\.steps).map(\.id))
        defer { history.withdraw(before.subtracting(board.pages.flatMap(\.steps).map(\.id)), now: board, since: r.ask.group) }
        r.task.cancel()
        running = nil
        endTalk()
        (work, isLost, isMidStep) = (.idle, false, false)
        dropUndrawn(of: r.ask.group)
    }
    /// What nobody has seen begun goes; what the pen is at is finished at once.
    /// `group`: only of this change; what others have drawn meanwhile stays.
    private func dropUndrawn(of group: Int? = nil) {
        func isMeant(_ id: Int) -> Bool { group == nil || owners[id].map { $0 == group } ?? true }
        let waiting = Set(arrivals.map(\.step))
        arrivals.removeAll { isMeant($0.step) }
        let empty = Set(board.pages.filter(\.isEmpty).map(\.id))
        for i in board.pages.indices {
            let gone = Set(board.pages[i].steps.map(\.id).filter { id in isMeant(id) && (waiting.contains(id) || released.contains(id) && !begun.contains(id) && !instant.contains(id)) })
            board.pages[i] = board.pages[i].without(gone)
        }
        // A page that was begun and has nothing on it by now.
        if let first = history.past.last?.before { let known = Set(first.pages.map(\.id)); let kept = board.pages.filter { !$0.isEmpty || known.contains($0.id) || empty.contains($0.id) }; if !kept.isEmpty { board.pages = kept } }
        for s in board.pages.flatMap(\.steps) where released.contains(s.id) { instant.insert(s.id) }
        giveBack()
        tidy()
    }
    func stop() {
        stopReading()
        pending = []
        cancelJobs { _ in true }
        limit?.cancel()
        let group = running?.ask.group
        cancelWork()
        dropUndrawn()
        if let group { history.forget(group, ifSame: board) }
        silence()
        later = []
        (drawing, problem, isLimited, isPausing, failed, isLost) = (nil, nil, false, false, [], false)
        changed()
    }

    private func change(_ name: String, _ how: (inout Board) -> Void) {
        history.note(board, group: newGroup(), name: name)
        how(&board)
        tidy()
        changed()
    }
    func addPage(after id: UUID? = nil) {
        // An empty one at the end is there already.
        if id == nil, let last = board.pages.last, last.isEmpty { return turn(to: last.id) }
        var new = BoardPage()
        new.base = page.base
        let at = id.flatMap(board.index).map { $0 + 1 } ?? board.pages.count
        change("new page") { [new] in $0.pages.insert(new, at: at) }
        turn(to: new.id)
        focus = new.id
    }
    func deletePage(_ id: UUID) {
        guard board.index(id) != nil else { return }
        let wasOpen = pageID == id
        if running != nil, focus == id { stop() }
        // Stopping may have taken it away already.
        guard let i = board.index(id) else { focus = pageID; return }
        change("delete page") { b in
            b.pages.remove(at: i)
            if b.pages.isEmpty { b.pages = [blank()] }
        }
        if wasOpen { (pageID, turnedAt, turnsBack, captionStep) = (board.pages[min(i, board.pages.count - 1)].id, .now, i >= board.pages.count, nil) }
        if focus == id { focus = pageID }
    }
    func duplicatePage(_ id: UUID) {
        guard let i = board.index(id) else { return }
        var new = board.pages[i].copy
        var ids: [Int: Int] = [:]
        for k in new.steps.indices { let old = new.steps[k].id; new.steps[k].id = next(); serial = new.steps[k].id; ids[old] = serial; released.insert(serial); instant.insert(serial); begun.insert(serial) }
        for k in new.steps.indices { new.steps[k].on = new.steps[k].on.flatMap { ids[$0] } }
        // Its layers go by their new numbers.
        let named = { (l: LayerID) in l.step.flatMap { ids[$0] }.map(LayerID.step) ?? l }
        (new.order, new.hidden) = (new.order?.map(named), new.hidden.map { Set($0.map(named)) })
        change("duplicate page") { $0.pages.insert(new, at: i + 1) }
        turn(to: new.id)
    }
    /// `to` is the place it has afterwards.
    func movePage(_ id: UUID, to place: Int) {
        guard let i = board.index(id), place != i, board.pages.indices.contains(place) else { return }
        change("move page") { b in let p = b.pages.remove(at: i); b.pages.insert(p, at: place) }
    }
    func setStyle(_ style: DrawingStyle) { if style != board.style { change("style") { $0.style = style } } }
    fileprivate func begin(_ style: DrawingStyle) { if board.isEmpty, !history.canUndo { board.style = style; board.pages[0].base = newPaper() == .night ? .night : nil } }
    func rename(_ title: String) { let t = Words.clean(title, 60); if !t.isEmpty, t != board.title { board.title = t; changed() } }

    // MARK: Layers

    /// The thing on the open page that was clicked: what is asked for is about it.
    private(set) var selected: LayerID?
    /// It is being dragged, in shares of the page; put down at the end.
    var dragged: (id: LayerID, by: CGPoint, scale: Double, box: CGRect)?
    /// What can be seen of the page by now, also what the pen has not come to is not taken hold of.
    var layers: [Layer] { seen(page).layers }
    func select(_ id: LayerID?) { if selected != id { selected = id } }
    private func onPage(_ name: String, _ how: (inout BoardPage) -> Void) {
        let at = pageID
        guard var page = board[at] else { return }
        how(&page)
        guard page != board[at] else { return }
        change(name) { $0[at] = page }
    }
    func moveLayer(_ id: LayerID, by: CGPoint, scale: Double = 1) { onPage("move") { $0.transform(id, by: by, scale: scale) } }
    /// `place` from the back.
    func arrangeLayer(_ id: LayerID, to place: Int) { onPage("order") { $0.arrange(id, to: place) } }
    func hideLayer(_ id: LayerID, _ on: Bool) { onPage(on ? "hide" : "show") { $0.setHidden(id, on) } }
    func removeLayer(_ id: LayerID) { onPage("remove") { $0.remove(id) }; if selected == id { selected = nil } }

    // MARK: By hand

    /// Something pointed at or drawn by hand, with what was said to it. Several are worked on at the same time, beside what is told.
    struct Job: Identifiable, Equatable {
        let id = UUID()
        var words: String, page: UUID, spot: Spot, group: Int
        var tries = 0
        /// The AI works on it, and what it draws is there in part.
        var isRunning = false, hasDrawn = false
    }
    private(set) var jobs: [Job] = []
    @ObservationIgnored private var working: [UUID: Task<Void, Never>] = [:]
    /// More at once would only make each of them slower.
    static let mostJobs = 4
    /// What was drawn and circled since the last words.
    @ObservationIgnored var marks: (String) -> Spot? = { _ in nil }
    @ObservationIgnored var hasMarks: () -> Bool = { false }
    /// Something was drawn, the hand rests, and nothing was said to it for a while.
    @ObservationIgnored var isSilent: () -> Bool = { false }
    @ObservationIgnored var isDrawing: () -> Bool = { false }
    /// What waits for the words that are being written down, and that it need not wait any longer.
    @ObservationIgnored var closing: () -> UUID? = { nil }
    @ObservationIgnored var forget: (UUID?) -> Void = { _ in }
    /// Which change each step belongs to.
    @ObservationIgnored private var owners: [Int: Int] = [:]
    /// Lines something was begun of, until its first stroke is seen: when that comes to nothing they come back.
    private struct Lifted { var job: UUID, page: UUID, group: Int, lines: [HandLine], steps: Set<Int> }
    @ObservationIgnored private var lifted: [Lifted] = []
    /// What was made of a line, for words that come after it.
    @ObservationIgnored private var became: [UUID: [Int]] = [:]
    /// Something is pointed at now. What was said before that is no word about it.
    func markBegins() { if hearing == .open, feed != nil, let words = feed!.before(at: clock(), sound: lastSound()) { enqueue(Ask(words: words, isLive: true, group: stretch(feed!.group))) } }
    @ObservationIgnored private var usedHand = false
    /// The answer that is written just now is in the middle of a step: another one may not put its lines between.
    @ObservationIgnored private var isMidStep = false
    @ObservationIgnored private var rubbing: Int?

    func draw(_ line: HandLine) { onPage("draw") { $0.ink = ($0.ink ?? []) + [line] } }
    /// One movement of the eraser is one thing to take back.
    func beginRubbing() { rubbing = newGroup() }
    func rub(from a: CGPoint, to b: CGPoint, half: CGSize) {
        guard let group = rubbing, var page = board[pageID], page.rub(from: a, to: b, half: half) else { return }
        history.note(board, group: group, name: "erase")
        board[pageID] = page
    }
    func endRubbing() { rubbing = nil; changed() }

    /// True when these words belong to something that was pointed at or drawn.
    private func handed(_ words: String) -> Bool {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if Words.command(words) != nil { return false }
        guard let spot = marks(words) else { return false }
        usedHand = true
        point(words, spot)
        return true
    }
    /// The keys are let go, and no words belong to what was drawn.
    func drawnInSilence() { _ = handed("") }
    #if DEBUG
    func testHanded(_ words: String) -> Bool { handed(words) }
    #endif
    func point(_ words: String, _ spot: Spot) {
        stopReading()
        let at = spot.page.flatMap { board.index($0) == nil ? nil : $0 } ?? pageID
        guard let page = board[at] else { return }
        // With a chalk in the hand it is the chalk drawing that is to go: of that colour, so that one can start over. Finished things go with the pointer or the eraser.
        if HandShape.asksAway(words), spot.chalk != nil || spot.rubs.isEmpty && spot.rings.isEmpty && spot.ways.isEmpty { return clearInk(words, spot, on: at) }
        if at == pageID, HandShape.meansAway(words) {
            // Nobody has to think about that.
            let things = Array(Set(page.rubbed(spot.rubs) + spot.rings.flatMap { page.ringed($0).whole })), lines = Set(spot.lines.map(\.root))
            if !things.isEmpty || !lines.isEmpty {
                onPage("remove") { p in for t in things { p.remove(t) }; p.lift(lines) }
                tidy()
                return
            }
        }
        if failed.isEmpty { problem = nil }
        jobs.append(Job(words: words, page: at, spot: spot, group: newGroup()))
        pumpJobs()
    }
    private func clearInk(_ words: String, _ spot: Spot, on at: UUID) {
        guard let page = board[at] else { return }
        let ink = page.ink ?? [], named = HandShape.namedInks(words), own = Set(spot.lines.map(\.ink) + [spot.chalk].compactMap { $0 })
        var gone = ink.filter { named.all || (named.inks.isEmpty ? own : named.inks).contains($0.ink) }
        // Only a ring of that colour: what it goes round is meant as well.
        if !named.all, named.inks.isEmpty {
            let rings = spot.rings + gone.map(\.points).filter { $0.count > 5 && HandShape.shape($0).fill > 0.35 }
            if gone.count <= 1 { gone += ink.filter { l in !gone.contains { $0.id == l.id } && rings.contains { r in l.points.count { HandShape.holds(r, $0) } * 2 > l.points.count } } }
        }
        let roots = Set(gone.map(\.root) + spot.lines.filter { (named.inks.isEmpty ? own : named.inks).contains($0.ink) }.map(\.root))
        // What is just being made of them is not wanted any more.
        let stopped = jobs.contains { !$0.hasDrawn && !roots.isDisjoint(with: $0.spot.lines.map(\.root)) }
        cancelJobs { !$0.hasDrawn && !roots.isDisjoint(with: $0.spot.lines.map(\.root)) }
        guard !gone.isEmpty else { return stopped ? () : tell("With a chalk in your hand only its drawing can be deleted. Take the eraser for the rest.") }
        history.note(board, group: newGroup(), name: "erase")
        board[at]?.lift(roots)
        tidy()
        changed()
        pumpJobs()
    }
    /// Those that touch the same place wait for each other: "make it bigger" is said of what is just being drawn there.
    private func pumpJobs() {
        guard !isLimited else { return }
        for i in jobs.indices where !jobs[i].isRunning && working.count < Self.mostJobs {
            let job = jobs[i], before = jobs[..<i]
            if before.contains(where: { $0.page == job.page && $0.spot.box.intersects(job.spot.box) }) { continue }
            jobs[i].isRunning = true
            working[job.id] = Task { await self.attend(to: job) }
        }
    }
    private func cancelJobs(_ which: (Job) -> Bool) {
        for j in jobs where which(j) { working.removeValue(forKey: j.id)?.cancel() }
        jobs.removeAll(where: which)
    }
    /// Drawn on the page that is looked at, the pen draws it. Nobody is turned to another page for it.
    private func appear(_ page: UUID, _ step: Int) {
        if page == pageID { return arrive(page, step) }
        released.insert(step); instant.insert(step); begun.insert(step); unseen.insert(page)
    }
    private func attend(to asked: Job) async {
        let start = ContinuousClock.now, id = board.id, before = board, style = board.style
        guard let page = before[asked.page], let number = before.index(asked.page).map({ $0 + 1 }) else { return finish(asked) }
        // Meanwhile something may have been made of the lines it speaks of, or they were rubbed out.
        var job = asked
        let ink = page.ink ?? [], roots = Set(asked.spot.lines.map(\.root))
        job.spot.lines = ink.filter { roots.contains($0.root) } + asked.spot.lines.filter { $0.ink == .rainbow && $0.points.count == 2 && !ink.map(\.root).contains($0.root) && became[$0.root] == nil }
        job.spot.made = asked.spot.lines.flatMap { became[$0.root] ?? [] }.reduce(into: []) { if !$0.contains($1), page.steps.map(\.id).contains($1) { $0.append($1) } }
        guard !job.spot.isEmpty || !job.spot.made.isEmpty && !job.words.isEmpty else { return finish(asked) }
        var record = Answer(isLive: false), reply = Reply(before, current: job.page), hasChanged = false, made: Set<Int> = []
        func ms() -> Int { Int((ContinuousClock.now - start) / .milliseconds(1)) }
        serial = max(serial, before.highest)
        func count() -> Int { serial += 1; return serial }
        history.note(before, group: job.group, name: job.words.isEmpty ? "drawing" : job.words)
        let targets = job.spot.rings.flatMap { page.ringed($0).whole } + job.spot.made.compactMap { s in page.steps.first { $0.id == s }.map { LayerID.step(page.root($0)) } }, places = page.layers.map(\.id), known = page.steps.map(\.id)
        // What is circled is seen whole, also where it reaches out of the ring.
        let seen = page.layers.filter { targets.contains($0.id) }.reduce(job.spot.box) { $0.isNull ? $1.box : $0.union($1.box) }.insetBy(dx: -0.02, dy: -0.02).intersection(CGRect(x: 0, y: 0, width: 1, height: Pad.height))
        do {
            let picture = Export.marked(page, style, job.spot, seen) { [store] f in self.mayShare() ? store?.photo(f, of: id).flatMap(NSImage.init(data:)) : nil }
            let told = HandPrompt.told(job.spot, on: page, number: number, seen: picture == nil ? nil : seen)
            let input = BoardPrompt.input(before, current: job.page, words: job.words.isEmpty ? HandPrompt.silent : job.words, isOpen: false, photoWords: mayShare(), spot: told)
            if !job.words.isEmpty { board.said.append(.init(text: job.words)) }
            Log.line("job \(job.words) | rings \(job.spot.rings.count) lines \(job.spot.lines.count) \(job.spot.mode.rawValue) beside \(working.count - 1)\n\(told)")
            let instructions = BoardPrompt.instructions(style, moves: animates(), lives: livesOn()), schema = BoardPrompt.schema(style, moves: animates(), lives: livesOn())
            let choice = choice().resolved(in: try await models())
            guard let model = choice.model else { throw ProviderError(.modelUnavailable) }
            (record.model, record.effort, record.sent) = (model, choice.effort, instructions.count + input.count)
            var reader = PartialObject(), blanks = 0
            reading: for try await event in watched(provider.generate(GenerationRequest(baseInstructions: instructions, input: input, outputSchema: Data(schema.utf8), model: model, effort: choice.effort, tier: choice.tier, pictures: [picture].compactMap { $0 }))) {
                try Task.checkCancellation()
                switch event {
                case .delta(let text):
                    if record.firstLetter == nil { record.firstLetter = ms() }
                    record.received += text.count
                    blanks = text.allSatisfy(\.isWhitespace) ? blanks + text.count : text.reversed().prefix(while: \.isWhitespace).count
                    if blanks > Self.mostBlanks || ContinuousClock.now - start > Self.longestAnswer { break reading }
                    // Only whole steps: two answers never write between each other's lines.
                    for piece in reader.push(text) {
                        while running != nil && isMidStep { try await Task.sleep(for: .milliseconds(40)) }
                        try Task.checkCancellation()
                        // The numbers it gives are those it was told.
                        guard board.id == id, let now = board[job.page], Array(now.steps.prefix(known.count).map(\.id)) == known else { throw ProviderError(.interrupted) }
                        let was = now
                        for case .drawn(let at, let step, let isNew) in reply.take(piece, &board, next: count) {
                            if record.firstStroke == nil { record.firstStroke = ms() }
                            history.clearFuture()
                            owners[step] = job.group
                            made.insert(step)
                            if let now = board[at], let i = board.index(at) { history.absorb(now, at: i, since: job.group, owners: owners) }
                            if reply.staged.contains(step) { instant.insert(step); begun.insert(step) } else if isNew { appear(at, step) }
                            consume(job, made)
                        }
                        // Also what draws nothing, as when a thing only grows.
                        if let now = board[job.page], now != was, let i = board.index(job.page) { hasChanged = true; history.clearFuture(); history.absorb(now, at: i, since: job.group, owners: owners, order: now.order != was.order) }
                    }
                case .textReset:
                    reader = PartialObject()
                    let gone = reply.own
                    reply.takeBack(&board)
                    history.withdraw(gone, now: board, since: job.group)
                    (reply, made, hasChanged) = (Reply(before, current: job.page), [], false)
                    giveBack()
                    tidy()
                case .finished(let result):
                    record.usage = result.usage.map(AnswerUsage.init)
                    let t = result.threadID
                    Task { await provider.release(threadID: t) }
                default: break
                }
            }
            // A task that was cancelled leaves the loop as if all had been said.
            try Task.checkCancellation()
            guard board.id == id else { return }
            record.isDone = true
            // What became something else stands where that stood, behind and in front of the same things.
            if var now = board[job.page] {
                let there = now.layers.map(\.id), gone = targets.filter { !there.contains($0) }, new = there.filter { l in l.step.map(reply.own.contains) == true && !places.contains(l) }
                if let first = gone.first, !new.isEmpty {
                    var order = places.flatMap { $0 == first ? new : there.contains($0) ? [$0] : [] }
                    order += there.filter { !order.contains($0) }
                    if order != there { now.order = order; board[job.page] = now; if let i = board.index(job.page) { history.absorb(now, at: i, since: job.group, owners: owners, order: true) } }
                }
            }
            if !reply.acts.isEmpty {
                // One film at a time.
                for _ in 0..<150 where awaited != nil { try await Task.sleep(for: .milliseconds(200)) }
                roll(reply)
            }
            completeFaces(reply.own, job.group)
            if !hasChanged { history.forget(job.group, ifSame: board); tell("There was nothing to change in that.") }
            Log.line("job done \(job.words.prefix(40)) letter \(record.firstLetter ?? -1) stroke \(record.firstStroke ?? -1) total \(ms()) steps \(reply.steps)")
        } catch {
            guard !Task.isCancelled, board.id == id else { return }
            giveBack()
            history.forget(job.group, ifSame: board)
            let known = error as? ProviderError
            if known?.kind == .usageLimit {
                isLimited = true
                problem = (known?.message ?? "Your ChatGPT limit is reached.") + " What you drew is kept."
                working[job.id] = nil
                if let i = jobs.firstIndex(where: { $0.id == job.id }) { jobs[i].isRunning = false }
                let wait = max(60, min(3600, known?.resetsAt?.timeIntervalSinceNow ?? 300))
                limit?.cancel()
                limit = Task { try? await Task.sleep(for: .seconds(wait)); if !Task.isCancelled { tryAgain() } }
                return
            }
            if !hasChanged, job.tries < 2, [.network, .busy, .connectionLost, .timedOut, .interrupted].contains(known?.kind) || error is Stalled {
                try? await Task.sleep(for: retry)
                guard !Task.isCancelled else { return }
                working[job.id] = nil
                if let i = jobs.firstIndex(where: { $0.id == job.id }) { jobs[i].tries += 1; jobs[i].isRunning = false }
                return pumpJobs()
            }
            problem = error.localizedDescription
            if let known { onProblem(known) }
        }
        onAnswer(record)
        finish(job)
    }
    /// The chalk lines go as soon as there is something in their place, also from what Undo brings back later than this.
    private func consume(_ job: Job, _ made: Set<Int>) {
        if let i = jobs.firstIndex(where: { $0.id == job.id }), !jobs[i].hasDrawn { jobs[i].hasDrawn = true }
        let roots = Set(job.spot.lines.map(\.root)), lines = (board[job.page]?.ink ?? []).filter { roots.contains($0.root) }
        for r in roots { became[r] = made.sorted() }
        if let i = lifted.firstIndex(where: { $0.job == job.id }) { lifted[i].steps = made; lifted[i].lines += lines } else if !lines.isEmpty { lifted.append(Lifted(job: job.id, page: job.page, group: job.group, lines: lines, steps: made)) }
        // Those whose picture is seen by now stay away for good.
        lifted.removeAll { l in l.job != job.id && !jobs.contains { $0.id == l.job } && !l.steps.isDisjoint(with: begun) }
        guard !lines.isEmpty else { return }
        board[job.page]?.lift(roots)
        history.lift(roots, from: job.page, since: job.group)
    }
    /// Lines of which nothing is there after all are there again.
    private func giveBack() {
        for l in lifted where board[l.page]?.steps.contains(where: { l.steps.contains($0.id) }) != true {
            board[l.page]?.lay(l.lines)
            history.lay(l.lines, on: l.page, since: l.group)
            for r in l.lines { became[r.root] = nil }
            if let i = jobs.firstIndex(where: { $0.id == l.job }) { jobs[i].hasDrawn = false }
        }
        lifted.removeAll { l in board[l.page]?.steps.contains { l.steps.contains($0.id) } != true }
    }
    private func finish(_ job: Job) {
        working[job.id] = nil
        jobs.removeAll { $0.id == job.id }
        tidy()
        changed()
        pumpJobs()
        pump()
        tick()
    }
    /// No face stays incomplete.
    private func completeFaces(_ own: Set<Int>, _ group: Int) {
        for p in board.pages { for f in p.incomplete(own) { pending.insert(face(f, (board.index(p.id) ?? 0) + 1, group), at: 0) } }
        pump()
    }
    private func face(_ f: (number: Int, name: String, lacks: String), _ n: Int, _ group: Int) -> Ask {
        Log.line("face of \(f.name) lacks \(f.lacks)")
        return Ask(words: "On page \(n), \"\(f.name)\" (step \(f.number)) has no \(f.lacks) named in its joints. If they are missing or covered, add them now in one step on page \(n) with the name \"\(f.name)\", exactly on its face, in the way everything is drawn here, with their joints. If they are there, or it is seen from behind or has no face, the act is \"nothing\". Nothing else is changed.", group: group, isFace: true)
    }

    // MARK: Photos

    @discardableResult func addPhoto(_ image: CGImage, _ jpeg: Data) -> UUID? {
        var photo = Photo(box: Photo.place(width: Double(image.width), height: Double(image.height), on: page))
        photo.box = Photo.fitted(photo.box)
        guard let store else { return nil }
        do { try store.keep(photo: photo.id, jpeg, of: board.id) } catch { problem = "The photo could not be kept. \(error.localizedDescription)"; return nil }
        let at = pageID
        change("photo") { $0[at]?.photos.append(photo) }
        return photo.id
    }
    /// The words on it were read, after it was put there.
    func read(_ words: String, on photo: UUID) {
        for i in board.pages.indices { for k in board.pages[i].photos.indices where board.pages[i].photos[k].id == photo { board.pages[i].photos[k].words = String(words.prefix(600)) } }
        changed()
    }
    func movePhoto(_ id: UUID, to box: CGRect) {
        guard let p = page.photos.first(where: { $0.id == id }) else { return }
        let new = Photo.fitted(box), at = pageID
        guard new != p.box else { return }
        change("photo") { b in if let i = b[at]?.photos.firstIndex(where: { $0.id == id }) { b[at]?.photos[i].box = new } }
    }
    func removePhoto(_ id: UUID) { let at = pageID; change("photo") { $0[at]?.photos.removeAll { $0.id == id } } }

    // MARK: Boards

    @ObservationIgnored private var saving: Task<Void, Never>?
    /// As it is in its file.
    @ObservationIgnored private var saved: Board?
    /// Another board is about to take its place.
    @ObservationIgnored var onClosing: () -> Void = {}
    private func changed() {
        guard store != nil else { return }
        saving?.cancel()
        saving = Task { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { save() } }
    }
    /// An empty board is not worth a file, unless it had one.
    func save() {
        saving?.cancel()
        guard let store, !board.isEmpty || store.has(board.id), board != saved || store.problem != nil else { return }
        saved = board
        store.save(board, history: history.short(), firstPage: board.pages[0])
    }
    private func close() {
        stopReading()
        endTalk()
        cancelJobs { _ in true }
        running?.task.cancel()
        if running != nil { running = nil; work = .idle }
        (isMidStep, lifted, became, owners) = (false, [], [:], [:])
        // All that was written is kept, also what was not drawn yet.
        silence()
        save()
        onClosing()
        (pending, arrivals, later, drawing, problem, notice, failed, isPausing, isLost) = ([], [], [], nil, nil, nil, [], false, false)
        (released, instant, begun, unseen, follows, isLimited) = ([], [], [], [], true, false)
        limit?.cancel()
    }
    func newBoard() {
        guard !board.isEmpty || isBusy || store?.has(board.id) == true else { return }
        close()
        var new = Board()
        new.style = newStyle()
        new.pages = [blank()]
        (board, history, pageID) = (new, History(), new.pages[0].id)
        (serial, focus, captionStep, turnedAt) = (0, pageID, nil, .now)
        // A story that goes on belongs to the new board from here on.
        feed?.beginAnew()
        part = nil
        onOpened(new.id)
    }
    func open(_ id: UUID) {
        guard id != board.id, let store else { return }
        do {
            let (found, past) = try store.load(id)
            close()
            (board, history, saved) = (found, past, found)
            for i in board.pages.indices { board.pages[i].mend() }
            if board.pages.isEmpty { board.pages = [BoardPage()] }
            pageID = board.pages[0].id
            let all = Set(board.pages.flatMap(\.steps).map(\.id))
            (released, instant, begun) = (all, all, all)
            serial = max(board.highest, history.future.compactMap(\.after?.highest).max() ?? 0)
            group = (history.past + history.future).map(\.group).max() ?? 0
            (focus, captionStep, turnedAt, turnsBack) = (pageID, nil, .now - .seconds(9), false)
            feed?.beginAnew()
            part = nil
            onOpened(id)
        } catch { problem = error.localizedDescription }
    }
    /// For quitting.
    func shutDown() { let b = board; close(); board = b }
}

extension BoardCenter {
    /// The style of a board on which nothing is drawn yet, which is no change to go back from.
    func setStyleQuietly(_ style: DrawingStyle) { begin(style) }
}

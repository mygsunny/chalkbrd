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
    /// The title is written on the page that is open.
    @ObservationIgnored var showsTitles: () -> Bool = { true }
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
        if let film = page.film, film.id == awaited, let before = film.fresh != nil && !isAgain ? rolled ?? page.beforeFilm : page.beforeFilm { out = before; for d in film.acts where d.verb.brings { for w in d.who { out.setHidden(.step(w), true) } } }
        out.steps = page.steps.filter { released.contains($0.id) }
        return out
    }
    /// Strokes at the beginning of a page that are there at once.
    func passed(_ page: BoardPage) -> Int { page.steps.prefix { instant.contains($0.id) }.reduce(0) { $0 + $1.sketch.count } }
    var paper: PaperTone { board.style.paper ?? page.paper }
    /// Which page of a whole story is being drawn, and how many it has.
    var tale: (page: Int, of: Int)? { let ask = running?.ask.page ?? 0 > 0 ? running?.ask : pending.first { $0.page > 0 }; return ask.map { ($0.page, $0.plan.count) } }
    var isBusy: Bool { isLayering > 0 || work != .idle || !arrivals.isEmpty || drawing != nil || awaited != nil }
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
        /// The picture of the board is drawn again as parts that can move.
        var isLikeness = false
        /// And looked at once more as a whole, what is missing being added.
        var isCheck = false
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
        dropDemo()
        if takesOver(words) || takesPicked(words) { return }
        // Drawn on the page that is looked at, unless one is being drawn on.
        if !isBusy { (focus, follows) = (pageID, true) }
        enqueue(Ask(words: words, group: newGroup()))
    }
    private func enqueue(_ ask: Ask) {
        dropDemo()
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
        // A plan or a second try comes here without having been asked for again.
        dropDemo()
        let from = focus.flatMap { board.index($0) == nil ? nil : $0 } ?? pageID
        // Redo goes only once something is drawn: it may be what is asked for.
        history.note(board, group: ask.group, name: ask.words, clears: false)
        let sent = photos(from, for: ask), input = BoardPrompt.input(board, current: from, words: ask.words, isOpen: ask.isLive && hearing == .open, isLast: ask.isLast, hasPictures: !sent.isEmpty, photoWords: mayShare(), selected: from == pageID ? selected : nil, others: Array(others), plan: ask.plan, page: ask.page)
        if !ask.isLast, !ask.isFace { board.said.append(.init(text: ask.words)) }
        work = .thinking
        Log.line("send \(ask.isLast ? "last " : "")| \(ask.words)")
        if speaks(), hearing == .none { narrator.prepare() }
        if ask.isLikeness { (reading, showsPicture) = (0, !ask.isCheck) }
        running = (ask, Task { if board.style == .painted { await paint(ask, from) } else { await answer(ask, input, from, sent) } })
    }
    /// The photos that go along: those of the page it goes on from, or, when the photo is spoken of, the last ones there are. None when they may not be sent.
    private func photos(_ from: UUID, for ask: Ask) -> [Photo] {
        guard mayShare() else { return [] }
        if let like = board.likeness { return [Photo(id: like.photo, box: Likeness.place(width: like.width, height: like.height))] }
        let own = board[from]?.photos ?? []
        return Array((own.isEmpty && Self.meansPhoto(ask.words) ? board.pages.last { !$0.photos.isEmpty }?.photos ?? [] : own).suffix(2))
    }
    static func meansPhoto(_ words: String) -> Bool { words.contains(/\b(?:photos?|photograph|image|reference|uploaded?)\b/.ignoresCase()) || words.contains(/照片|相片|图片|圖片/) }

    /// The conversation with the AI goes on for a few requests, instead of beginning anew with each: its first line comes most of a second sooner (docs/live-trial.md).
    /// It begins anew when the AI has seen something that is not so any more, or was told how to draw in another way.
    private struct Talk { var id: String, count: Int, style: DrawingStyle, tiled: Bool, moves: Bool, lives: Bool, plans: Bool, board: UUID, pages: [UUID] = [], steps: Set<Int> = [], photos: Set<UUID> = [] }
    /// All that the AI saw in it is still so.
    private func holds(_ c: Talk, tiled: Bool, plans: Bool) -> Bool {
        let steps = Set(board.pages.flatMap(\.steps).map(\.id)), photos = Set(board.pages.flatMap(\.photos).map(\.id))
        return c.count < Self.longestTalk && c.style == board.style && c.moves == animates() && c.lives == livesOn() && c.plans == plans && c.tiled == tiled && c.board == board.id && Array(board.pages.map(\.id).prefix(c.pages.count)) == c.pages && c.steps.isSubset(of: steps) && c.photos.isSubset(of: photos) && (c.photos.isEmpty || mayShare())
    }
    @ObservationIgnored private var conversation: Talk?
    static let longestTalk = 6
    static let mostBlanks = 200, longestAnswer = Duration.seconds(150)
    private func endTalk() { if let id = conversation?.id { Task { await provider.release(threadID: id) } }; conversation = nil }
    private struct Stalled: LocalizedError { var errorDescription: String? { "ChatGPT stopped answering." } }
    private func answer(_ ask: Ask, _ input: String, _ from: UUID, _ sent: [Photo]) async {
        var record = Answer(isLive: ask.isLive)
        if let c = conversation, !holds(c, tiled: board[from]?.isStoryboard == true, plans: !ask.isLive && board[from]?.isStoryboard != true) { endTalk() }
        let start = ContinuousClock.now, before = board, style = board.style, tiled = board[from]?.isStoryboard == true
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
                    if ask.isLikeness {
                        // Part by part, not line by line: it is a picture that is there already.
                        released.insert(step); instant.insert(step); begun.insert(step)
                    } else if reply.staged.contains(step) { instant.insert(step); begun.insert(step) } else if isNew { arrive(page, step) }
                    focus = page
                case .command(let c): commands.append(c)
                case .plan(let pages): plan += pages
                case .made, .nothing: break
                }
            }
        }
        var holders: [(thing: String, by: String)] = []
        // Not while somebody tells a story of their own.
        let moves = animates(), lives = livesOn(), plans = !ask.isLive && !tiled
        do {
            let instructions = BoardPrompt.instructions(style, storyboard: tiled, moves: moves, lives: lives, plans: plans), schema = BoardPrompt.schema(style, storyboard: tiled, live: ask.isLive && hearing == .open ? ask.words : nil, moves: moves, lives: lives, plans: plans), pictures = sent.compactMap { store?.photo($0.file, of: board.id) }
            record.sent = instructions.count + input.count
            let available = try await models()
            var choice = choice().resolved(in: available)
            func run() async throws {
                guard let model = choice.model else { throw ProviderError(.modelUnavailable) }
                (record.model, record.effort) = (model, choice.effort)
                var reader = PartialObject()
                let stream: AsyncThrowingStream<GenerationEvent, any Error>
                if ask.isLikeness {
                    guard let data = pictures.first, let image = Picture.image(from: data) else { throw PictureReader.failed }
                    let reader = PictureReader(provider: provider, model: model, effort: careful().effort ?? choice.effort, tier: choice.tier, rounds: careful().rounds)
                    reader.onSurvey = { [weak self] s in
                        holders = s.things.filter { !$0.holder.isEmpty }.map { ($0.name, $0.holder) }
                        self?.board.likeness?.look = s.look
                        self?.board.likeness?.cast = s.things.filter(\.isAlive).map { "\"\($0.name)\": \($0.look)" }.joined(separator: " ")
                    }
                    reader.onProgress = { [weak self] in self?.reading = $0 }
                    stream = ask.isCheck ? reader.check(image, before[from] ?? before.pages[0], look: before.likeness?.look ?? "") : reader.read(image)
                } else { stream = provider.generate(GenerationRequest(baseInstructions: instructions, input: input, outputSchema: Data(schema.utf8), model: model, effort: choice.effort, tier: choice.tier, threadID: conversation?.id, pictures: pictures)) }
                // An answer that has nothing more to say but may not end goes on with blanks for minutes.
                var blanks = 0
                reading: for try await event in watched(stream) {
                    try Task.checkCancellation()
                    switch event {
                    case .delta(let text):
                        if record.firstLetter == nil { record.firstLetter = ms() }
                        record.received += text.count
                        blanks = text.allSatisfy(\.isWhitespace) ? blanks + text.count : text.reversed().prefix(while: \.isWhitespace).count
                        if blanks > Self.mostBlanks || !ask.isLikeness && ContinuousClock.now - start > Self.longestAnswer { Log.line("answer cut after \(record.received)"); endTalk(); break reading }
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
                        if !ask.isLikeness { conversation = Talk(id: result.threadID, count: (conversation?.count ?? 0) + 1, style: style, tiled: tiled, moves: moves, lives: lives, plans: plans, board: before.id,
                                            pages: board.pages.map(\.id), steps: Set(board.pages.flatMap(\.steps).map(\.id)), photos: (conversation?.photos ?? []).union(sent.map(\.id))) }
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
            for h in holders { board.pages[0].hold(h.thing, by: h.by) }
            for i in board.pages.indices { board.pages[i].inherit(reply.own) }
            finish(record)
            roll(reply)
            // No face stays incomplete. Once, and not while somebody is still telling: the next answer would come later.
            if !ask.isLikeness, !ask.isFace, !ask.isLive {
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
        (running, work, isLost, reading, isMidStep) = (nil, .idle, false, nil, false)
        showsPicture = false
        tidy()
        onAnswer(record)
    }
    private func failed(_ ask: Ask, _ error: any Error, hasDrawn: Bool) {
        // What waits to be asked again keeps its blank page.
        defer { updateDemo() }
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
        // Speaking always begins on a blank page, also when the demo is open.
        if how != .none { dropDemo() }
        defer { if how == .none { updateDemo() } }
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
        // And when nothing came of it, the demo is there again.
        defer { forget(waits); updateDemo() }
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
    /// The page as it was just before: scenes of a storyboard that have moved already stay where they are now.
    @ObservationIgnored private var rolled: BoardPage?
    private func roll(_ reply: Reply) {
        released.formUnion(reply.staged)
        instant.formUnion(reply.staged)
        begun.formUnion(reply.staged)
        // The page that is looked at first; one film at a time.
        let all = reply.acts.filter { board[$0.key] != nil }
        guard let at = all[pageID] != nil ? pageID : all.keys.first else { return }
        rolled = board[at]
        let turns = board.style.moving.turns, calm = !movesLively()
        for (id, acts) in all { board[id]?.play(acts, turns: turns, calm: calm) }
        begin(at, saying: Array(reply.staged).sorted())
    }
    private func begin(_ at: UUID, saying steps: [Int]) {
        guard let film = board[at]?.film else { return }
        rolling?.cancel()
        (awaited, isPlaying, isAgain) = (film.id, false, false)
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
    func moveAnew(calm: Bool) { for p in board.pages { if let f = p.film, var b = p.beforeFilm { b.film = nil; b.play(f.acts, turns: board.style.moving.turns, calm: calm); board[p.id] = b } } }
    #endif
    func filmEnds() { rolling?.cancel(); rolling = nil; if awaited != nil { (awaited, isPlaying) = (nil, false) } }
    /// All of it is seen once more, not only what came last.
    private(set) var isAgain = false
    func playAgain() {
        guard page.film != nil else { return }
        let turns = board.style.moving.turns
        board[pageID]?.renew(turns: turns)
        begin(pageID, saying: []); isAgain = true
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
                if board.style == .painted { drewAt = .now }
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
        // Whoever looks at the demo is waved at.
        defer { if page.isDemo == true, page.film != nil { playAgain() } }
        // While an answer comes in, whoever turns away wants to stay there.
        follows = running == nil && arrivals.isEmpty || arrivals.first?.page == id || arrivals.isEmpty && focus == id
        if running == nil, arrivals.isEmpty { focus = id }
        updateDemo()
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
        // Taken back is one's own work: the demo that is there again meanwhile is no part of it.
        let hadDemo = history.past.last?.before.hasDemo == true
        guard let old = history.undo(hadDemo ? board : board.withoutDemo) else { return pump() }
        silence()
        filmEnds()
        // What was painted once stays in stock, also when the pages it was made for are taken back: it is used again.
        let stock = board.stock
        board = old
        for i in board.pages.indices { board.pages[i].mend() }
        board.stock = stock
        dressAll()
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
        // What comes back is one's own drawing, unless it was only tried on the demo.
        if let next = history.future.last, let after = next.after, after.withoutDemo.pages != next.before.withoutDemo.pages || after.style != next.before.style { dropDemo() }
        defer { updateDemo() }
        guard canRedo, let new = history.redo(board, group: newGroup()) else { return }
        let before = Set(board.pages.flatMap(\.steps).map(\.id)), pages = Set(board.pages.map(\.id))
        let stock = board.stock
        board = new
        board.stock = stock
        dressAll()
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
        if selected != nil { let there = Set(page.layers.map(\.id)); if isGroup { let left = others.intersection(there); if left != others { others = left } }; if let s = selected, !there.contains(s) { let next = others.first; if let next { others.remove(next) }; selected = next } }
        unseen.formIntersection(board.pages.map(\.id))
        if board.index(pageID) == nil { pageID = board.pages.last!.id; drawing = nil }
        updateDemo()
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

    func change(_ name: String, _ how: (inout Board) -> Void) {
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
        new.tiles = page.isStoryboard ? [] : nil
        let at = id.flatMap(board.index).map { $0 + 1 } ?? board.pages.count
        change("new page") { [new] in $0.pages.insert(new, at: at) }
        turn(to: new.id)
        focus = new.id
    }
    func deletePage(_ id: UUID) {
        guard board.index(id) != nil else { return }
        if board[id]?.isDemo == true { sentAway = board.id; return dropDemo() }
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
        updateDemo()
    }
    func duplicatePage(_ id: UUID) {
        guard let i = board.index(id) else { return }
        var new = board.pages[i].copy
        var ids: [Int: Int] = [:]
        for k in new.steps.indices { let old = new.steps[k].id; new.steps[k].id = next(); serial = new.steps[k].id; ids[old] = serial; released.insert(serial); instant.insert(serial); begun.insert(serial) }
        for k in new.steps.indices { new.steps[k].on = new.steps[k].on.flatMap { ids[$0] } }
        // Its layers go by their new numbers.
        let named = { (l: LayerID) in l.step.flatMap { ids[$0] }.map(LayerID.step) ?? l }
        (new.order, new.hidden, new.gone) = (new.order?.map(named), new.hidden.map { Set($0.map(named)) }, new.gone.map { Set($0.map(named)) })
        new.asDrawn = new.asDrawn.map { Set($0.map(named)) }
        new.tilts = new.tilts.map { Dictionary($0.map { (named($0.key), $0.value) }) { a, _ in a } }
        change("duplicate page") { $0.pages.insert(new, at: i + 1) }
        turn(to: new.id)
    }
    /// `to` is the place it has afterwards.
    func movePage(_ id: UUID, to place: Int) {
        guard let i = board.index(id), place != i, board.pages.indices.contains(place) else { return }
        change("move page") { b in let p = b.pages.remove(at: i); b.pages.insert(p, at: place) }
    }
    /// Pages as one large picture each, or as a grid of scenes. The page that is open changes only while it is empty; otherwise the next one is of the new kind.
    var isStoryboard: Bool { page.isStoryboard }
    func setStoryboard(_ on: Bool) {
        guard on != page.isStoryboard else { return }
        if page.isEmpty { let at = pageID; change(on ? "storyboard" : "picture") { $0[at]?.tiles = on ? [] : nil } } else {
            var new = BoardPage()
            new.base = page.base
            new.tiles = on ? [] : nil
            // An empty page at the end is used instead of a second one.
            if let last = board.pages.last, last.isEmpty { change(on ? "storyboard" : "picture") { $0[last.id]?.tiles = new.tiles }; turn(to: last.id); focus = last.id; return }
            change(on ? "storyboard" : "picture") { [new] in $0.pages.append(new) }
            turn(to: new.id)
            focus = new.id
        }
    }
    /// What is there can be shown with another pen, but not turned into another art: that has to be drawn anew.
    func mayTurn(into style: DrawingStyle) -> Bool { board.style.turns(into: style) || board.isEmpty && !isBusy && jobs.isEmpty }
    func setStyle(_ style: DrawingStyle) { if style != board.style, mayTurn(into: style) { change("style") { $0.style = style; if style != .painted { $0.likeness = nil } } } }
    fileprivate func begin(_ style: DrawingStyle) { defer { updateDemo() }; if board.isEmpty, board.hasDemo, history.canUndo { dropDemo() }; if board.isEmpty, board.likeness == nil, !history.canUndo { board.style = style; board.pages[0].base = newPaper() == .night ? .night : nil } }
    func rename(_ title: String) { let t = Words.clean(title, 60); if !t.isEmpty, t != board.title { board.title = t; changed() } }

    // MARK: Layers

    /// The thing on the open page that was clicked: what is asked for is about it.
    private(set) var selected: LayerID? { didSet { if bent != nil, bent?.id != selected { bent = nil }; if selected == nil, !others.isEmpty { others = [] } } }
    /// Picked besides that one: all of them are treated as one thing.
    private(set) var others: Set<LayerID> = []
    var isGroup: Bool { !others.isEmpty }
    /// All that is picked, from the back to the front.
    var chosen: [LayerID] { isGroup ? page.layers.filter { !$0.isHidden && isChosen($0.id) }.map(\.id) : selected.map { [$0] } ?? [] }
    func isChosen(_ id: LayerID) -> Bool { id == selected || others.contains(id) }
    /// It is being dragged, in shares of the page; put down at the end.
    var dragged: (id: LayerID, by: CGPoint, scale: Double, turn: Double, box: CGRect)?
    /// A limb of it is being moved.
    var bent: Bent?
    /// Something is in the hand: nothing moves by itself meanwhile.
    var isHandling: Bool { dragged != nil || bent != nil }
    /// What can be seen of the page by now, also what the pen has not come to is not taken hold of.
    var layers: [Layer] { seen(page).layers }
    func select(_ id: LayerID?) { if isGroup { others = [] }; if selected != id { selected = id } }
    /// With Shift: one more, or one less.
    func toggle(_ id: LayerID) {
        if others.contains(id) { others.remove(id) } else if selected == nil { selected = id } else if selected == id { let next = others.first; if let next { others.remove(next) }; selected = next } else { others.insert(id); bent = nil }
    }
    func select(_ all: [LayerID], adding: Bool) {
        let all = adding ? chosen + all.filter { !isChosen($0) } : all
        selected = all.first
        others = Set(all.dropFirst())
        if isGroup { bent = nil }
    }
    private func onPage(_ name: String, _ how: (inout BoardPage) -> Void) {
        let at = pageID
        guard var page = board[at] else { return }
        how(&page)
        guard page != board[at] else { return }
        change(name) { $0[at] = page }
    }
    func moveLayer(_ id: LayerID, by: CGPoint, scale: Double = 1) { onPage("move") { $0.transform(id, by: by, scale: scale) } }
    /// What is done to one of several that are picked is done to all of them.
    func meant(_ id: LayerID) -> [LayerID] { let all = chosen; return isGroup && all.contains(id) ? all : [id] }
    func moveChosen(by: CGPoint, scale: Double = 1) { let all = chosen; onPage("move") { $0.transform(all, by: by, scale: scale) } }
    func turnChosen(by a: Double) { let all = chosen; onPage("turn") { $0.turn(all, by: a) } }
    func flip(_ all: [LayerID], isUpsideDown: Bool = false) { onPage("flip") { $0.flip(all, isUpsideDown: isUpsideDown) } }
    func turn(_ all: [LayerID], by a: Double) { onPage("turn") { $0.turn(all, by: a) } }
    func hide(_ all: [LayerID], _ on: Bool) { onPage(on ? "hide" : "show") { p in for id in all { p.setHidden(id, on) } } }
    func arrange(_ all: [LayerID], _ to: (Int, Int) -> Int) { onPage("order") { $0.arrange(all, to) } }
    func remove(_ all: [LayerID]) {
        guard all.count > 1 else { return all.first.map(removeLayer) ?? () }
        let sheets = Set(all.compactMap(\.ink)), roots = Set((page.ink ?? []).filter { sheets.contains($0.onSheet) }.map(\.root))
        cancelJobs { !$0.hasDrawn && !roots.isDisjoint(with: $0.spot.lines.map(\.root)) }
        onPage("remove") { p in for id in all { p.remove(id) } }
        dropPen(pageID)
        if all.contains(where: isChosen) { select(nil) }
        pumpJobs()
    }
    /// Everything on the page that is a thing and is seen.
    func selectAll() { select(seen(page).layers.filter { l in !l.isHidden && l.id.photo.map({ p in page.photos.first { $0.id == p }?.isPage == true }) != true }.map(\.id), adding: false) }
    func clip(_ ids: [LayerID]) -> Clip { var c = page.clip(ids); c.style = board.style; c.isGuide = page.isGuide ? true : nil; for p in c.photos { c.files[p.file] = store?.photo(p.file, of: board.id) }; return c }
    /// Nil when it is done, else why not.
    @discardableResult func paste(_ c: Clip, named name: String = "paste") -> Bool {
        guard !c.isEmpty else { return false }
        guard board.style != .painted else { tell("Things cannot be put on a painted page."); return false }
        guard c.steps.isEmpty || c.style.turns(into: board.style) else { tell("Things in \(c.style.title) can only be put on a board in \(c.style.title)."); return false }
        // Not into the middle of a drawing the AI writes just now.
        guard !isMidStep else { tell("One moment: something is being drawn. Try again when it is there."); return false }
        for (file, data) in c.files where store?.keeps(photo: file, of: board.id) == false { do { try store?.keep(photo: file, data, of: board.id) } catch { tell("The photo could not be copied. \(error.localizedDescription)"); return false } }
        // What is one's own does not go under with the instructions.
        if page.isGuide, c.isGuide != true { dropDemo() }
        var new: [LayerID] = [], fresh: [Int] = []
        onPage(name) { p in new = p.paste(c, by: p.aside(c)) { let n = next(); serial = n; fresh.append(n); released.insert(n); instant.insert(n); begun.insert(n); return n } }
        // It belongs to this change: an answer that goes on being drawn does not put it into what was before.
        if let group = history.past.last?.group { for id in fresh { owners[id] = group } }
        select(new, adding: false)
        return !new.isEmpty
    }
    func turnLayer(_ id: LayerID, by a: Double) { onPage("turn") { $0.turn(id, by: a) } }
    func flipLayer(_ id: LayerID, isUpsideDown: Bool = false) { onPage("flip") { $0.flip(id, isUpsideDown: isUpsideDown) } }
    func bendLayer(_ b: Bent) { onPage("pose") { $0.bend(b.id, b.joint, by: b.by) } }
    /// The chalk it was made of, or what was made of it.
    func showDrawing(_ id: LayerID, _ on: Bool) { onPage(on ? "original" : "picture") { $0.showDrawing(id, on) } }
    /// `place` from the back.
    func arrangeLayer(_ id: LayerID, to place: Int) { onPage("order") { $0.arrange(id, to: place) } }
    func hideLayer(_ id: LayerID, _ on: Bool) { onPage(on ? "hide" : "show") { $0.setHidden(id, on) } }
    func removeLayer(_ id: LayerID) {
        if let s = id.ink {
            // Nothing is made any more of what is gone.
            let roots = Set((page.ink ?? []).filter { $0.onSheet == s }.map(\.root))
            cancelJobs { !$0.hasDrawn && !roots.isDisjoint(with: $0.spot.lines.map(\.root)) }
            defer { pumpJobs() }
            onPage("remove") { $0.remove(id) }
            if selected == id { selected = nil }
            return
        }
        onPage("remove") { $0.remove(id) }; dropPen(pageID); if selected == id { selected = nil }
    }
    /// What was taken away while it was being drawn is not drawn to its end by a pen that nobody sees anything of.
    private func dropPen(_ at: UUID) {
        guard let page = board[at], page.gone != nil else { return }
        let ids = Set(page.steps.filter(page.isGone).map(\.id))
        arrivals.removeAll { ids.contains($0.step) }
        released.formUnion(ids); instant.formUnion(ids); begun.formUnion(ids)
    }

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

    func draw(_ line: HandLine) {
        onPage("draw") { p in
            var line = line
            let there = p.ink ?? []
            if line.sheet != nil { line.number = there.first { $0.sheet == line.sheet }?.number ?? (there.compactMap(\.number).max() ?? 0) + 1 }
            p.ink = there + [line]
        }
    }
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
        let marked = marks(words)
        // The drawing that was clicked comes before a guess at what was drawn last, not before what is drawn or circled now.
        if marked.map({ $0.isEarlier || $0.isEmpty }) ?? true, takesPicked(words) { return true }
        guard let spot = marked else { return false }
        usedHand = true
        point(words, spot)
        return true
    }
    /// What becomes of a drawing by hand, as it is set.
    @ObservationIgnored var handMode: () -> HandMode = { .reference }
    /// A drawing by hand was clicked, and the words mean it: "make this a cat", "delete it". Everything else that is said is a request like any other.
    private func takesPicked(_ words: String) -> Bool {
        if isGroup, HandShape.meansAway(words) { remove(chosen); return true }
        // The AI changes what is drawn; chalk is only made into something, and that is asked for it alone.
        func mixed() -> Bool { tell("Your chalk drawings stay as they are. Pick them alone to say what they should become."); return false }
        if isGroup, selected?.ink == nil, others.contains(where: { $0.ink != nil }), HandShape.meansPickedOnes(words) { return mixed() }
        guard let id = selected, id.ink != nil, isGroup ? HandShape.meansPickedOnes(words) : HandShape.meansPicked(words) else { return false }
        guard others.allSatisfy({ $0.ink != nil }) else { return mixed() }
        let sheets = Set(chosen.compactMap(\.ink)), lines = (page.ink ?? []).filter { sheets.contains($0.onSheet) }
        guard !lines.isEmpty else { return false }
        if HandShape.asksAway(words) {
            guard HandShape.meansAway(words) || HandShape.namesDrawing(words) || !isGroup && words.split(separator: " ").count < 5 else { return false }
            remove(chosen)
        } else { point(words, Spot(lines: lines, mode: handMode(), page: pageID)) }
        return true
    }
    /// The keys are let go, and no words belong to what was drawn.
    func drawnInSilence() { _ = handed("") }
    #if DEBUG
    func testHanded(_ words: String) -> Bool { handed(words) }
    #endif
    func point(_ words: String, _ asked: Spot) {
        stopReading()
        var spot = asked
        let at = spot.page.flatMap { board.index($0) == nil ? nil : $0 } ?? pageID
        guard let page = board[at] else { return }
        // Circled with the eraser, and nothing said: it goes. What was drawn beside it is a drawing of its own.
        if words.isEmpty, !spot.rings.isEmpty {
            guard let left = wipeCircled(spot, on: at) else { return }
            spot = left
        }
        // With a chalk in the hand it is the chalk drawing that is to go: of that colour, so that one can start over. Finished things go with the pointer or the eraser.
        if HandShape.asksAway(words), spot.chalk != nil || spot.rubs.isEmpty && spot.rings.isEmpty && spot.ways.isEmpty { return clearInk(words, spot, on: at) }
        if at == pageID, HandShape.meansAway(words) {
            // Nobody has to think about that.
            let things = Array(Set(page.rubbed(spot.rubs, reach: spot.reach) + spot.rings.flatMap { page.ringed($0, reach: spot.reach).whole })), lines = Set(spot.lines.map(\.root))
            if !things.isEmpty || !lines.isEmpty {
                onPage("remove") { p in for t in things { p.remove(t) }; p.lift(lines) }
                dropPen(at)
                tidy()
                return
            }
        }
        if failed.isEmpty { problem = nil }
        jobs.append(Job(words: words, page: at, spot: spot, group: newGroup()))
        pumpJobs()
    }
    /// Takes away all that lies in the rings of the eraser. Gives back what else was drawn, if there is anything.
    private func wipeCircled(_ spot: Spot, on at: UUID) -> Spot? {
        guard let page = board[at] else { return nil }
        let found = spot.rings.map { page.ringed($0, reach: spot.reach) }, things = Array(Set(found.flatMap(\.whole)))
        let lines = Set((page.ink ?? []).filter { l in spot.rings.contains { r in l.points.count { HandShape.holds(r, $0, within: spot.reach) } * 2 > l.points.count } }.map(\.root))
        var left = spot
        left.rings = []
        left.lines.removeAll { lines.contains($0.root) }
        if !things.isEmpty || !lines.isEmpty {
            cancelJobs { !$0.hasDrawn && !lines.isDisjoint(with: $0.spot.lines.map(\.root)) }
            history.note(board, group: newGroup(), name: "erase")
            for t in things { board[at]?.remove(t) }
            dropPen(at)
            board[at]?.lift(lines)
            tidy()
            changed()
            pumpJobs()
        } else if let k = found.indices.first(where: { i in found[i].part.map { !page.isBackdrop($0) } == true }) {
            // Only a part of something, such as an ear: which lines that are the AI has to see.
            point("remove this", Spot(rings: [spot.rings[k]], page: at, reach: spot.reach))
        } else if left.lines.isEmpty { tell("There is nothing in the circle.") }
        return left.lines.isEmpty ? nil : left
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
        let targets = job.spot.rings.flatMap { page.ringed($0, reach: job.spot.reach).whole } + job.spot.made.compactMap { s in page.steps.first { $0.id == s }.map { LayerID.step(page.root($0)) } } + (page.order == nil ? [] : Array(Set(job.spot.lines.map { LayerID.ink($0.onSheet) }))), places = page.layers.map(\.id), known = page.steps.map(\.id)
        // What is circled is seen whole, also where it reaches out of the ring.
        let seen = page.layers.filter { targets.contains($0.id) }.reduce(job.spot.box) { $0.isNull ? $1.box : $0.union($1.box) }.insetBy(dx: -0.02, dy: -0.02).intersection(CGRect(x: 0, y: 0, width: 1, height: Pad.height))
        do {
            // What only says where is not shown either, as soon as the words say what it is.
            var shown = page
            shown.asDrawn = nil
            if HandShape.saysWhat(job.words) { let places = Set(job.spot.lines.filter { job.spot.isPlace($0.ink) }.map(\.root)); shown.ink = shown.ink?.filter { !places.contains($0.root) } }
            let picture = Export.marked(shown, style, job.spot, seen) { [store] f in self.mayShare() ? store?.photo(f, of: id).flatMap(NSImage.init(data:)) : nil }
            let told = HandPrompt.told(job.spot, on: page, number: number, seen: picture == nil ? nil : seen, isArt: style.isArt, words: job.words)
            let input = BoardPrompt.input(before, current: job.page, words: job.words.isEmpty ? HandPrompt.silent : job.words, isOpen: false, photoWords: mayShare(), spot: told)
            if !job.words.isEmpty { board.said.append(.init(text: job.words)) }
            Log.line("job \(job.words) | rings \(job.spot.rings.count) lines \(job.spot.lines.count) \(job.spot.mode.rawValue) beside \(working.count - 1)\n\(told)")
            let instructions = BoardPrompt.instructions(style, storyboard: page.isStoryboard, moves: animates(), lives: livesOn()), schema = BoardPrompt.schema(style, storyboard: page.isStoryboard, moves: animates(), lives: livesOn())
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
                            // What was drawn before it is whole now, and may be moved while the rest is still written.
                            if isNew, !made.isEmpty { keepChalk(job, made, places, isDone: false) }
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
            keepChalk(job, reply.own, places, isDone: true)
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
            if hasChanged { keepChalk(job, made, places, isDone: true) }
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
    /// The chalk stays with what was made of it, for whoever wants to see it again.
    private func keepChalk(_ job: Job, _ own: Set<Int>, _ places: [LayerID], isDone: Bool) {
        guard var now = board[job.page] else { return }
        now.remember(job.spot.lines, for: now.layers.map(\.id).filter { l in l.step.map(own.contains) == true && !places.contains(l) }, isSure: !isDone)
        if isDone { now.inherit(own) }
        guard now != board[job.page], let i = board.index(job.page) else { return }
        board[job.page] = now
        history.absorb(now, at: i, since: job.group, owners: owners)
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
        if page.isDemo == true || page.isGuide { dropDemo() }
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
        var fitted = p
        fitted.fit(box)
        let new = fitted.box, at = pageID
        guard new != p.box else { return }
        change("photo") { b in if let i = b[at]?.photos.firstIndex(where: { $0.id == id }) { b[at]?.photos[i].box = new } }
    }
    func removePhoto(_ id: UUID) { let at = pageID; change("photo") { $0[at]?.photos.removeAll { $0.id == id } } }

    // MARK: A picture comes to life (alpha)

    /// Paints with ChatGPT's image tool, for boards that are painted.
    @ObservationIgnored var painter: Painter?
    /// What is said is about something else than drawing on this board: a photo that is to come to life.
    @ObservationIgnored var takesOver: (String) -> Bool = { _ in false }
    /// How hard the AI thinks about a picture, and how often it compares what it drew with it.
    @ObservationIgnored var careful: () -> (effort: String?, rounds: Int, looksAgain: Bool) = { (nil, 1, true) }
    /// How far the picture is read that is being drawn again.
    private(set) var reading: Double?
    /// The picture itself is seen until all its parts are there.
    private(set) var showsPicture = false
    /// A new board in the style of a picture: it is drawn again as parts that can move, and then `words` say what happens.
    func bringToLife(_ image: CGImage, _ jpeg: Data, then words: String = "", as look: PaintedLook? = nil) {
        guard let store else { return }
        newBoard(look == nil ? .copied : .painted)
        board.style = look == nil ? .copied : .painted
        let id = UUID()
        do { try store.keep(photo: id, jpeg, of: board.id) } catch { problem = "The picture could not be kept. \(error.localizedDescription)"; return }
        board.likeness = Likeness(photo: id, width: Double(image.width), height: Double(image.height), painted: look)
        (focus, follows) = (pageID, true)
        enqueue(Ask(words: "Bring this picture to life.", group: newGroup(), isLikeness: true))
        if careful().looksAgain, look == nil { lookAgain() }
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if !words.isEmpty { enqueue(Ask(words: words, group: newGroup())) }
    }

    /// A board that is painted, from words alone: the first wish says who it is about.
    func beginPainted(_ look: PaintedLook) {
        newBoard(.painted)
        guard board.isEmpty else { return }
        dropDemo()
        (board.style, board.pages[0].base) = (.painted, nil)
        board.likeness = Likeness(photo: UUID(), width: 1600, height: 1000, painted: look)
        (focus, follows) = (pageID, true)
    }
    /// The look of a painted board that has no picture yet.
    var awaits: PaintedLook? { board.style == .painted && board.isEmpty && !isBusy && pending.isEmpty ? board.likeness?.painted : nil }

    #if DEBUG
    /// A style told in words, to try one out.
    func beginLike(_ look: String) { board.style = .copied; board.likeness = Likeness(photo: UUID(), width: 1600, height: 1000, look: look) }
    #endif
    /// The picture and what was drawn of it are compared as a whole.
    func lookAgain() { if board.likeness != nil { enqueue(Ask(words: "Look once more what is missing.", group: newGroup(), isLikeness: true, isCheck: true)) } }

    // MARK: Painted

    /// Layers that are still being painted, after the picture itself is seen.
    @ObservationIgnored private var layering: [UUID: Task<Void, Never>] = [:]
    /// How many pictures are still being made alive.
    private(set) var isLayering = 0
    private func paint(_ ask: Ask, _ from: UUID) async {
        var record = Answer(isLive: false)
        let start = ContinuousClock.now, id = board.id
        do {
            guard let painter, let store, let like = board.likeness, let look = like.painted else { throw Painter.Unpainted() }
            let available = try await models(), choice = choice().resolved(in: available)
            guard let model = choice.model else { throw ProviderError(.modelUnavailable) }
            (painter.model, record.model, record.effort) = (model, model, choice.effort)
            var isWhole = false
            let isInvented = !ask.isLikeness && board.isEmpty && store.photo(like.photo, of: id) == nil
            if isInvented {
                // Words alone: who it is about is thought out, and painted once so that all other pictures know them.
                reading = 0
                let first = PaintedPrompt.opening(await told(PaintedPrompt.inventor, "THE WISH: \(ask.words)\n\(PaintedPrompt.looks())", PaintedPrompt.inventorSchema, [], choice), wish: ask.words), sample = look.shown
                try Task.checkCancellation()
                Log.line("opening \(first.goesOn ? "of a story" : "alone"): \(first.scene.picture)")
                let data = try await painter.paint(PaintedPrompt.invent(first.scene.picture, look, withSample: sample != nil), [sample].compactMap { $0 })
                try Task.checkCancellation()
                guard board.id == id, let page = put(first.scene, data, on: board.pages[0].isEmpty ? board.pages[0].id : nil) else { throw Painter.Unpainted() }
                record.firstStroke = Int((ContinuousClock.now - start) / .milliseconds(1))
                let model = board[page]?.painted?.full
                board.likeness?.model = model
                if !first.title.isEmpty { board.title = first.title }
                if board.topic.isEmpty { board.topic = first.topic }
                live(page, painter)
                isWhole = !first.goesOn
            }
            if isWhole {} else if ask.isLikeness {
                guard let photo = store.photo(like.photo, of: id) else { throw PictureReader.failed }
                reading = 0.1
                let data = try await painter.paint(PaintedPrompt.fromPhoto(look, withSample: look.sample != nil), [photo] + (look.sample.map { [$0] } ?? []))
                guard board.id == id, let page = put(PaintedPrompt.Scene(), data, on: board.pages[0].isEmpty ? board.pages[0].id : nil) else { throw Painter.Unpainted() }
                let first = board[page]?.painted?.full
                board.likeness?.model = first
                live(page, painter)
            } else {
                guard let known = board.likeness?.model.flatMap({ store.photo($0, of: id) }) ?? store.photo(like.photo, of: id) else { throw PictureReader.failed }
                let told = board.pages.flatMap(\.steps).map(\.say).filter { !$0.isEmpty }
                // Who is on the pages is known a moment after they are painted.
                for _ in 0..<75 where board.pages.contains(where: { layering[$0.id] != nil && $0.painted?.faces == nil }) { try await Task.sleep(for: .milliseconds(200)) }
                // The numbers the AI is told, whatever happens to the pages meanwhile.
                var numbered: [UUID?] = board.pages.map(\.id)
                let request = GenerationRequest(baseInstructions: PaintedPrompt.planner, input: PaintedPrompt.ask(ask.words, told: told, kept: PaintedPrompt.kept(board.stock, pages: board.pages), isBegun: isInvented), outputSchema: Data(PaintedPrompt.schema.utf8), model: model, effort: choice.effort, tier: choice.tier, pictures: [known])
                var text = ""
                for try await e in watched(provider.generate(request)) { try Task.checkCancellation(); switch e { case .delta(let d): text += d; case .textReset: text = ""; case .finished(let r): record.usage = r.usage.map(AnswerUsage.init); let t = r.threadID; Task { await provider.release(threadID: t) }; default: break } }
                guard let read = PaintedPrompt.read(text) else { throw Painter.Unpainted() }
                let plan = PaintedPrompt.onlyOnce(PaintedPrompt.renumbered(read, board.stock), board.stock)
                record.received = text.count
                Log.line("plan \(plan.scenes.map { "\($0.how)" }.joined(separator: " | ")) cast \(plan.cast.map { "\($0.id) \($0.who): \($0.pose)" }) places \(plan.places.map(\.id))")
                if !plan.title.isEmpty, !isInvented, board.title.isEmpty || told.isEmpty { board.title = plan.title }
                if board.topic.isEmpty { board.topic = plan.topic }
                (work, reading) = (.writing, 0)
                // All at the same time, and put into the book in their order: first the stock, which several pages wait for.
                let before = numbered.count, used = plan.scenes.flatMap { s -> [String] in switch s.how { case .set(let p, let f, _): f + [p]; case .paint(_, let f): f; case .again: [] } }
                let sheets = PaintedPrompt.sheets(plan.cast.filter { used.contains($0.id) }).map { all in (ids: all.map(\.id), task: Task { await self.newSheet(all, look, known, painter, choice) }) }
                let places = plan.places.filter { used.contains($0.id) }.map { p in (id: p.id, task: Task { await self.newPlace(p, look, known, painter) }) }
                let tasks = plan.scenes.map { s -> Task<Made?, any Error> in
                    Task {
                        var inPlace: Data?, cast: Data?
                        switch s.how {
                        case .again(let of, _) where of >= 1 && of <= before + plan.scenes.count: return nil
                        case .set(let place, let ids, let behind):
                            for x in sheets where !Set(x.ids).isDisjoint(with: ids) { await x.task.value }
                            for x in places where x.id == place { await x.task.value }
                            if !behind.isEmpty { await self.newFront(behind, of: place, painter) }
                            if let made = await self.join(s, place, ids, behind, choice) { self.faceLate(ids, painter, choice); return made }
                            Log.line("not put together: \(s.title)")
                        case .paint(let place, let ids):
                            for x in sheets where !Set(x.ids).isDisjoint(with: ids) { await x.task.value }
                            inPlace = self.board.stock?.places.first { $0.id == place }.flatMap { store.photo($0.file, of: id) }
                            let who = ids.compactMap { i in self.board.stock?.figures.first { $0.id == i }.flatMap { f in store.photo(f.file, of: id).flatMap(Cutter.image).map { (id: f.who, image: $0) } } }
                            if !who.isEmpty { cast = Cutter.strip(who).flatMap(PictureReader.jpeg) }
                        default: break
                        }
                        return Made(full: try await painter.paint(PaintedPrompt.scene(s.picture, look, inPlace: inPlace != nil, withCast: cast != nil), [known] + [inPlace, cast].compactMap { $0 }))
                    }
                }
                func stop() { for t in tasks { t.cancel() }; for t in sheets { t.task.cancel() }; for t in places { t.task.cancel() } }
                defer { stop() }
                for (n, s) in plan.scenes.enumerated() {
                    let made = try await withTaskCancellationHandler { try await tasks[n].value } onCancel: { for t in tasks { t.cancel() }; for t in sheets { t.task.cancel() }; for t in places { t.task.cancel() } }
                    try Task.checkCancellation()
                    guard board.id == id else { return }
                    reading = Double(n + 1) / Double(plan.scenes.count)
                    if record.firstStroke == nil { record.firstStroke = Int((ContinuousClock.now - start) / .milliseconds(1)) }
                    var shown: UUID?
                    if let made { shown = put(s, made.full, on: nil); if let shown { if let seats = made.seats { seated(shown, made, seats) } else { live(shown, painter) } } }
                    else if case .again(let of, let near) = s.how, numbered.indices.contains(of - 1), let source = numbered[of - 1], board[source]?.painted != nil { shown = again(s, source, near) }
                    else { shown = put(s, try await painter.paint(PaintedPrompt.scene(s.picture, look), [known]), on: nil); if let shown { live(shown, painter) } }
                    numbered.append(shown)
                }
            }
            try Task.checkCancellation()
            record.isDone = true
            finish(record)
        } catch {
            guard !Task.isCancelled else { return }
            finish(record)
            history.forget(ask.group, ifSame: board)
            failed(ask, error, hasDrawn: false)
        }
        changed()
        pump()
    }
    /// A painted picture as a page, with what is said on it.
    private func put(_ s: PaintedPrompt.Scene, _ data: Data, on known: UUID?) -> UUID? {
        guard let store, let image = Cutter.image(data), let small = Cutter.data(image, .jpeg) else { return nil }
        let file = UUID(), box = Painted.place(width: Double(image.width), height: Double(image.height))
        do { try store.keep(photo: file, small, of: board.id) } catch { problem = "The picture could not be kept. \(error.localizedDescription)"; return nil }
        var page = known.flatMap { board[$0] } ?? BoardPage()
        (page.photos, page.painted, page.title) = ([Photo(id: file, box: box, isPage: true)], Painted(full: file, weather: s.weather, words: s.picture.isEmpty ? nil : s.picture, box: box), s.title)
        page.steps += s.says.map { Step(id: next(), name: $0.who, say: $0.text, tone: $0.voice, by: nil) }
        // Who says it is the page itself: the mouth of the one on it moves.
        for i in page.steps.indices where page.steps[i].tone != nil { page.steps[i].by = page.steps[i].id }
        if known == nil { board.pages.append(page) } else { board[page.id] = page }
        history.clearFuture()
        focus = page.id
        if page.steps.isEmpty { if follows { show(page.id) } } else { for st in page.steps { arrive(page.id, st.id) } }
        changed()
        return page.id
    }
    /// The place behind, closed eyes, an open mouth: painted while the picture is looked at already, and cut out on this Mac. What does not fit is left out.
    private func live(_ page: UUID, _ painter: Painter) {
        guard let store, let p = board[page]?.painted, let whole = store.photo(p.full, of: board.id), let full = Cutter.image(whole) else { return }
        let id = board.id, spoken = board[page]?.steps.filter { $0.by != nil } ?? [], choice = choice()
        isLayering += 1
        layering[page] = Task {
            defer { isLayering -= 1; layering[page] = nil }
            async let back = try? painter.paint(PaintedPrompt.back, [whole])
            async let both = try? painter.paint(PaintedPrompt.both, [whole])
            let beings = await faces(whole, full, spoken, choice)
            func on(_ r: CGRect) -> CGRect { CGRect(x: p.box.minX + r.minX * p.box.width, y: p.box.minY + r.minY * p.box.height, width: r.width * p.box.width, height: r.height * p.box.height) }
            @MainActor func keep(_ data: Data?) -> UUID? { guard let data, board.id == id else { return nil }; let f = UUID(); return (try? store.keep(photo: f, data, of: id)) == nil ? nil : f }
            @MainActor func patch(_ part: Cutter.Part, _ who: Being, _ other: CGImage?) async -> Painted.Patch? { guard let other, let c = await Cutter.patch(part, who, full, other), let f = keep(c.png) else { return nil }; return .init(file: f, box: on(c.box)) }
            var all = beings.map { b in Painted.Who(name: b.name, head: on(b.head), says: b.says.compactMap { spoken.indices.contains($0 - 1) ? spoken[$0 - 1].id : nil }) }
            // Who is on it is known at once: the next pages are thought out with it.
            if board.id == id, board[page]?.painted?.full == p.full { board[page]?.painted?.faces = all }
            var new = p
            new.face = beings.first.map { on($0.head) }
            if let place = await back.flatMap(Cutter.image), let front = await Cutter.front(full, back: place), let small = Cutter.data(place, .jpeg) { (new.back, new.front) = (keep(small), keep(front)) }
            if let other = await both.flatMap(Cutter.image) { for (n, b) in beings.enumerated() { all[n].shut = await patch(.eyes, b, other); all[n].talk = await patch(.mouth, b, other) } }
            // Where a head came out in another place, the eyes or the mouth alone are painted once more, which moves it less.
            let blind = beings.indices.filter { !beings[$0].eyes.isEmpty && all[$0].shut == nil }, mute = beings.indices.filter { !beings[$0].says.isEmpty && beings[$0].mouth != nil && all[$0].talk == nil }
            async let shut = blind.count * 3 > beings.count ? try? painter.paint(PaintedPrompt.shut, [whole]) : nil
            async let talk = mute.isEmpty ? nil : try? painter.paint(PaintedPrompt.talk(mute.map { beings[$0].name.lowercased().hasPrefix("the ") ? beings[$0].name : "the " + beings[$0].name }), [whole])
            if let other = await shut.flatMap(Cutter.image) { for n in blind { all[n].shut = await patch(.eyes, beings[n], other) } }
            if let other = await talk.flatMap(Cutter.image) { for n in mute { all[n].talk = await patch(.mouth, beings[n], other) } }
            // Its sentences may have come only after it was painted.
            if spoken.isEmpty, let now = board[page]?.steps { Self.say(now, &all) }
            new.faces = all
            // Only what was made here: the weather may have come meanwhile.
            guard !Task.isCancelled, board.id == id, var now = board[page]?.painted, now.full == p.full else { return }
            (now.back, now.front, now.face, now.faces) = (new.back, new.front, new.face, all)
            Log.line("painted alive back \(new.back != nil) front \(new.front != nil) faces \(all.map { "\($0.name): \($0.shut == nil ? "" : "blinks ")\($0.talk == nil ? "" : "speaks ")\($0.says)" }.joined(separator: " | "))")
            board[page]?.painted = now
            changed()
        }
    }

    // MARK: Used again

    /// A picture for a page. With `seats` it was put together, and what lies behind and before is known already.
    private struct Made: Sendable { var full: Data, back: Data? = nil, front: Data? = nil, cover: Data? = nil, seats: [Stock.Seat]? = nil }
    private func keepFile(_ data: Data, _ id: UUID) -> UUID? { guard let store, board.id == id else { return nil }; let f = UUID(); return (try? store.keep(photo: f, data, of: id)) == nil ? nil : f }
    private func newPlace(_ p: PaintedPrompt.NewPlace, _ look: PaintedLook, _ known: Data, _ painter: Painter) async {
        let id = board.id
        guard let data = try? await painter.paint(PaintedPrompt.place(p.words, look), [known]), !Task.isCancelled, let image = Cutter.image(data), let small = Cutter.data(image, .jpeg), let file = keepFile(small, id) else { return }
        if board.stock == nil { board.stock = Stock() }
        board.stock?.places.removeAll { $0.id == p.id }
        board.stock?.places.append(.init(id: p.id, words: p.words, file: file))
        changed()
    }
    /// Things that are just being cut out, by their place and name: two scenes may want the same one.
    @ObservationIgnored private var cutting: [String: Task<Void, Never>] = [:]
    /// Somebody is to stand behind a thing of a place: it is cut out once, and kept.
    private func newFront(_ what: String, of place: String, _ painter: Painter) async {
        let id = board.id, key = place + "|" + Stock.noun(what)
        guard let store, let p = board.stock?.places.first(where: { $0.id == place }), Self.front(what, p) == nil else { return }
        if let same = cutting[key] { return await same.value }
        let task = Task {
            guard let data = store.photo(p.file, of: id), let image = Cutter.image(data), let only = try? await painter.paint(PaintedPrompt.only(what), [data]), let other = Cutter.image(only) else { return }
            guard let cut = await Cutter.thing(other, of: image), let file = keepFile(cut.png, id) else { return Log.line("not cut out: \(what)") }
            guard board.id == id, var stock = board.stock, let n = stock.places.firstIndex(where: { $0.file == p.file }) else { return }
            stock.places[n].fronts = (stock.places[n].fronts ?? []) + [.init(what: what, file: file, box: cut.box)]
            board.stock = stock
            Log.line("cut out: \(what) \(cut.box)")
            changed()
        }
        cutting[key] = task
        await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        cutting[key] = nil
    }
    private static func front(_ what: String, _ p: Stock.Place) -> Stock.Front? {
        guard !what.isEmpty, let all = p.fronts, !all.isEmpty else { return nil }
        return all.first { $0.what.lowercased() == what.lowercased() } ?? Stock.match(what, all.map(\.what)).map { all[$0] }
    }
    /// A sheet is painted and cut up; closed eyes and open mouths come a little later, and the pages on which its figures stand get them then.
    private func newSheet(_ cast: [PaintedPrompt.NewFigure], _ look: PaintedLook, _ known: Data, _ painter: Painter, _ choice: LaneChoice) async {
        let id = board.id
        for turn in 0..<2 {
            guard !Task.isCancelled, let data = try? await painter.paint(PaintedPrompt.sheet(cast, look), [known]), let sheet = Cutter.image(data) else { return }
            guard let cuts = await Cutter.figures(sheet, count: cast.count) else {
                Log.line("sheet of \(cast.count) not cut, turn \(turn)")
                #if DEBUG
                if let f = ProcessInfo.processInfo.environment["CHALK_DEBUG"] { try? data.write(to: URL(filePath: f).appending(path: "uncut-\(cast.count)-\(turn).png")) }
                #endif
                // Where they stand too close, fewer at a time have more room.
                guard cast.count > 2 else { continue }
                let half = (cast.count + 1) / 2
                async let one: Void = newSheet(Array(cast.prefix(half)), look, known, painter, choice)
                async let two: Void = newSheet(Array(cast.dropFirst(half)), look, known, painter, choice)
                _ = await (one, two)
                return
            }
            // How tall they are is taken from the plan: a painter makes small ones on a sheet too large.
            let isHalf = cast[0].isHalf
            if board.stock == nil { board.stock = Stock() }
            for (c, cut) in zip(cast, cuts) {
                guard let png = Cutter.data(cut.image, .png), let file = keepFile(png, id) else { return }
                board.stock?.figures.removeAll { $0.id == c.id }
                board.stock?.figures.append(.init(id: c.id, who: c.who, pose: c.pose, isHalf: isHalf, cm: c.cm, file: file, size: CGSize(width: cut.image.width, height: cut.image.height), face: nil))
            }
            changed()
            face(zip(cast, cuts).compactMap { c, cut in board.stock?.figures.last { $0.id == c.id }.map { ($0, cut) } }, on: data, sheet, painter, choice)
            return
        }
    }
    /// Figures, by their files, whose faces are just being made.
    @ObservationIgnored private var facing: Set<UUID> = []
    /// Closed eyes and open mouths for figures of the stock, from one more picture of the sheet they lie on. The pages on which they stand get them then.
    private func face(_ all: [(figure: Stock.Figure, cut: Cutter.Cut)], on data: Data, _ sheet: CGImage, _ painter: Painter, _ choice: LaneChoice) {
        let id = board.id, files = Set(all.map(\.figure.file))
        guard !files.isEmpty else { return }
        facing.formUnion(files)
        isLayering += 1
        Task {
            defer { isLayering -= 1; facing.subtract(files) }
            async let both = try? painter.paint(PaintedPrompt.both, [data])
            let beings = await faces(data, sheet, [], choice, names: all.map(\.figure.who))
            guard let other = await both.flatMap(Cutter.image), board.id == id else { return }
            var made: [UUID: Painted.Who] = [:]
            for (figure, cut) in all {
                guard let b = beings.first(where: { cut.box.contains(CGPoint(x: $0.head.midX, y: $0.head.midY)) }) else { continue }
                func own(_ r: CGRect) -> CGRect { CGRect(x: (r.minX - cut.box.minX) / cut.box.width, y: (r.minY - cut.box.minY) / cut.box.height, width: r.width / cut.box.width, height: r.height / cut.box.height) }
                var face = Painted.Who(name: figure.who, head: own(b.head))
                if let e = await Cutter.patch(.eyes, b, sheet, other), let bit = Cutter.trimmed(e.png, box: own(e.box), on: cut.image), let f = keepFile(bit, id) { face.shut = .init(file: f, box: own(e.box)) }
                if let e = await Cutter.patch(.mouth, b, sheet, other), let bit = Cutter.trimmed(e.png, box: own(e.box), on: cut.image), let f = keepFile(bit, id) { face.talk = .init(file: f, box: own(e.box)) }
                made[figure.file] = face
            }
            guard board.id == id, var stock = board.stock else { return }
            // All at once: whoever waits for one of them finds the pages ready too.
            for n in stock.figures.indices where files.contains(stock.figures[n].file) { stock.figures[n].face = made[stock.figures[n].file]; stock.figures[n].isLooked = true }
            board.stock = stock
            Log.line("stock \(stock.figures.map { "\($0.id) \($0.who) \(Int($0.cm)) cm\($0.face?.shut == nil ? "" : " blinks")\($0.face?.talk == nil ? "" : " speaks")" })")
            for p in board.pages where p.painted?.seats?.contains(where: { $0.file.map(files.contains) == true }) == true { dress(p.id) }
            changed()
        }
    }
    /// Those whose faces were never finished, as when the board was closed too early, get them when they are used again.
    private func faceLate(_ ids: [String], _ painter: Painter, _ choice: LaneChoice) {
        guard let store, let all = board.stock?.figures.filter({ ids.contains($0.id) && $0.isLooked != true && !facing.contains($0.file) }), !all.isEmpty else { return }
        let images = all.compactMap { store.photo($0.file, of: board.id).flatMap(Cutter.image) }
        guard images.count == all.count, let (sheet, cuts) = Cutter.onGreen(images), let data = Cutter.data(sheet, .png) else { return }
        face(zip(all, cuts).map { ($0, $1) }, on: data, sheet, painter, choice)
    }
    /// A scene from the stock. The AI says where everybody stands, and looks once at what came of it.
    private func join(_ s: PaintedPrompt.Scene, _ place: String, _ ids: [String], _ behind: String, _ choice: LaneChoice) async -> Made? {
        let id = board.id
        guard let store, let stock = board.stock, let ground = stock.places.first(where: { $0.id == place }), let jpeg = store.photo(ground.file, of: id), let back = Cutter.image(jpeg) else { return nil }
        let figures = ids.compactMap { i in stock.figures.first { $0.id == i } }, images = figures.compactMap { f in store.photo(f.file, of: id).flatMap(Cutter.image) }, high = 1000 * Double(back.height) / Double(back.width)
        guard !figures.isEmpty, figures.count == ids.count, images.count == figures.count, let ruled = PictureReader.ruled(back, CGRect(x: 0, y: 0, width: 1000, height: high)).flatMap(PictureReader.jpeg), let strip = Cutter.strip(zip(ids, images).map { ($0, $1) }).flatMap(PictureReader.jpeg) else { return nil }
        let front = Self.front(behind, ground), thing = front.flatMap { store.photo($0.file, of: id) }.flatMap(Cutter.image)
        // Without the thing cut out they would stand before it.
        guard behind.isEmpty || thing != nil && !figures.contains(where: \.isHalf) else { return nil }
        let input = PaintedPrompt.stage(s, figures, high: high, front: front)
        func build(_ t: Stock.Setting) async -> Made? {
            var t = t; t.light = Cutter.light(t.light, in: back)
            let (view, seats) = Stock.laid(t, figures, high: high), standing = seats.compactMap { seat in figures.firstIndex { $0.id == seat.id }.map { Cutter.Standing(image: Cutter.dressed(images[$0], isTurned: seat.isTurned, seat.light), seat: seat, isHalf: figures[$0].isHalf) } }
            guard let j = await Cutter.join(back, view: CGRect(x: view.minX / 1000, y: view.minY / high, width: view.width / 1000, height: view.height / high), standing, thing: thing) else { return nil }
            let r = Painted.place(width: j.size.width, height: j.size.height)
            return Made(full: j.full, back: j.back, front: j.front, cover: j.cover, seats: seats.map { var n = $0; n.box = CGRect(x: r.minX + $0.box.minX * r.width, y: r.minY + $0.box.minY * r.height, width: $0.box.width * r.width, height: $0.box.height * r.height); return n })
        }
        guard let answer = await told(PaintedPrompt.stager, input, PaintedPrompt.stagerSchema, [ruled, strip], choice), let first = PaintedPrompt.setting(answer, ids, high: high, front: front?.box), let made = await build(first) else { return nil }
        Log.line("set \(s.title) \(answer.prefix(700))")
        guard let small = Cutter.image(made.full).flatMap({ PictureReader.ruled($0, CGRect(x: 0, y: 0, width: 1000, height: high)) }).flatMap(PictureReader.jpeg),
              let better = await told(PaintedPrompt.stager, input + "\n" + PaintedPrompt.second(answer), PaintedPrompt.stagerSchema, [ruled, strip, small], choice), let next = PaintedPrompt.setting(better, ids, high: high, front: front?.box), next != first, let last = await build(next) else { return made }
        Log.line("set better \(s.title) \(better.prefix(700))")
        return last
    }
    /// One short answer of the AI about pictures.
    private func told(_ rules: String, _ input: String, _ schema: String, _ pictures: [Data], _ choice: LaneChoice) async -> String? {
        guard let known = try? await models(), let model = choice.resolved(in: known).model else { return nil }
        let real = choice.resolved(in: known)
        var text = ""
        do {
            for try await e in provider.generate(GenerationRequest(baseInstructions: rules, input: input, outputSchema: Data(schema.utf8), model: model, effort: real.effort, tier: real.tier, pictures: pictures)) {
                switch e { case .delta(let d): text += d; case .textReset: text = ""; case .finished(let r): let t = r.threadID; Task { await provider.release(threadID: t) }; default: break }
            }
        } catch { return nil }
        return text.isEmpty ? nil : text
    }
    private func seated(_ page: UUID, _ made: Made, _ seats: [Stock.Seat]) {
        let id = board.id
        if let b = made.back.flatMap({ keepFile($0, id) }), let f = made.front.flatMap({ keepFile($0, id) }) {
            let cover = made.cover.flatMap { keepFile($0, id) }
            board[page]?.painted?.back = b; board[page]?.painted?.front = f; board[page]?.painted?.cover = cover
        }
        board[page]?.painted?.seats = seats
        dress(page)
        changed()
    }
    /// The faces of those who were put on a page, as far as they are known.
    private func dress(_ page: UUID) {
        guard let store, let p = board[page], let seats = p.painted?.seats, let stock = board.stock else { return }
        let id = board.id
        var all: [Painted.Who] = []
        for s in seats {
            guard let f = stock.figures.first(where: { $0.file == s.file }), var w = f.face else { continue }
            func on(_ r: CGRect) -> CGRect { CGRect(x: s.box.minX + (s.isTurned ? 1 - r.maxX : r.minX) * s.box.width, y: s.box.minY + r.minY * s.box.height, width: r.width * s.box.width, height: r.height * s.box.height) }
            @MainActor func own(_ q: Painted.Patch?) -> Painted.Patch? {
                guard let q else { return nil }
                guard s.isTurned || s.light != .plain else { return .init(file: q.file, box: on(q.box)) }
                return store.photo(q.file, of: id).flatMap(Cutter.image).flatMap { Cutter.data(Cutter.dressed($0, isTurned: s.isTurned, s.light), .png) }.flatMap { keepFile($0, id) }.map { .init(file: $0, box: on(q.box)) }
            }
            (w.head, w.shut, w.talk) = (on(w.head), own(w.shut), own(w.talk))
            all.append(w)
        }
        Self.say(p.steps, &all)
        board[page]?.painted?.faces = all
        board[page]?.painted?.face = all.max { $0.head.height < $1.head.height }?.head
        Log.line("painted alive put together, faces \(all.map { "\($0.name): \($0.shut == nil ? "" : "blinks ")\($0.talk == nil ? "" : "speaks ")\($0.says)" }.joined(separator: " | "))")
    }
    private func dressAll() { for p in board.pages where p.painted?.seats != nil && p.painted?.faces?.contains(where: { $0.shut != nil }) != true { dress(p.id) } }
    /// Whose sentence is whose, by the names. One that fits nobody is said by the largest face.
    static func say(_ steps: [Step], _ all: inout [Painted.Who]) {
        for i in all.indices { all[i].says = [] }
        guard let largest = all.indices.max(by: { all[$0].head.height < all[$1].head.height }) else { return }
        for s in steps where s.by != nil { all[Stock.match(s.name, all.map(\.name)) ?? largest].says.append(s.id) }
    }
    /// An earlier page once more, from nearer. Its files are used again; when its layers are not ready yet, they come later.
    private func again(_ s: PaintedPrompt.Scene, _ of: UUID, _ near: String) -> UUID? {
        guard let source = board[of]?.painted else { return nil }
        let names = near.split(whereSeparator: { ",&".contains($0) }).flatMap { $0.replacing(" and ", with: ",").split(separator: ",") }.map(String.init)
        let id = board.id, steps = s.says.map { Step(id: next(), name: $0.who, say: $0.text, tone: $0.voice, by: nil) }
        // The picture that is seen just now and has no words yet: they are said on it.
        if near.isEmpty, board.pages.last?.id == of, board[of]?.steps.isEmpty == true, !steps.isEmpty {
            var page = board[of]!, faces = page.painted?.faces ?? []
            (page.steps, page.title) = (steps, s.title)
            for i in page.steps.indices where page.steps[i].tone != nil { page.steps[i].by = page.steps[i].id }
            Self.say(page.steps, &faces)
            if page.painted?.faces != nil { page.painted?.faces = faces }
            page.painted?.weather = s.weather
            board[of] = page
            history.clearFuture()
            focus = of
            for st in page.steps { arrive(of, st.id) }
            changed()
            Log.line("said on the picture that is seen")
            return of
        }
        var page = BoardPage()
        page.title = s.title
        page.steps = steps
        for i in page.steps.indices where page.steps[i].tone != nil { page.steps[i].by = page.steps[i].id }
        let said = page.steps
        func shown(_ p: Painted) -> Painted {
            let who = p.everyone, meant = names.compactMap { Stock.match($0, who.map(\.name)) }, heads = meant.map { who[$0].head }, move = near.isEmpty ? .identity : Stock.closer(heads, others: who.indices.filter { !meant.contains($0) }.map { who[$0].head }, box: p.box)
            var n = p, all = who
            for (i, w) in who.enumerated() { all[i].head = w.head.applying(move); all[i].shut = w.shut.map { .init(file: $0.file, box: $0.box.applying(move)) }; all[i].talk = w.talk.map { .init(file: $0.file, box: $0.box.applying(move)) } }
            Self.say(said, &all)
            (n.box, n.faces, n.seats, n.weather, n.words) = (p.box.applying(move), p.faces == nil && who.isEmpty ? nil : all, nil, s.weather, s.picture)
            n.face = heads.first?.applying(move) ?? p.face?.applying(move)
            return n
        }
        let first = shown(source), key = page.id
        page.painted = first
        page.photos = [Photo(id: UUID(), box: first.box, of: source.full, isPage: true)]
        board.pages.append(page)
        history.clearFuture()
        focus = key
        if page.steps.isEmpty { if follows { show(key) } } else { for st in page.steps { arrive(key, st.id) } }
        changed()
        Log.line("again of \(source.words?.prefix(40) ?? "first") near \(near)")
        guard layering[of] != nil || isWaiting(of) else { return key }
        isLayering += 1
        layering[key] = Task {
            defer { isLayering -= 1; layering[key] = nil }
            @MainActor func take() { if board.id == id, let now = board[of]?.painted, board[key] != nil { let n = shown(now); if board[key]?.painted != n { board[key]?.painted = n; board[key]?.photos[0].box = n.box; changed() } } }
            // As soon as it is known who is where, the camera is with the right one.
            while layering[of] != nil, board.id == id, board[of]?.painted?.faces == nil { try? await Task.sleep(for: .milliseconds(200)); if Task.isCancelled { return } }
            take()
            await layering[of]?.value
            // Those from the stock get their faces when their sheet is done.
            for _ in 0..<300 where board.id == id && isWaiting(of) { try? await Task.sleep(for: .milliseconds(500)); if Task.isCancelled { return } }
            if !Task.isCancelled { take() }
        }
        return key
    }
    private func isWaiting(_ page: UUID) -> Bool { board[page]?.painted?.seats?.contains { $0.file.map(facing.contains) == true } == true }

    /// Everyone with a face in a painted picture, and who says which sentence. Asked of the AI, as the Mac knows only the faces of people.
    private func faces(_ jpeg: Data, _ full: CGImage, _ spoken: [Step], _ choice: LaneChoice, names: [String] = []) async -> [Being] {
        let high = 1000 * Double(full.height) / Double(full.width)
        guard let ruled = PictureReader.ruled(full, CGRect(x: 0, y: 0, width: 1000, height: high)).flatMap(PictureReader.jpeg), let known = try? await models(), let model = choice.resolved(in: known).model else { return [] }
        let real = choice.resolved(in: known)
        for _ in 0..<2 {
            var text = ""
            do {
                for try await e in provider.generate(GenerationRequest(baseInstructions: PaintedPrompt.finder, input: PaintedPrompt.find(spoken.map { ($0.name, $0.say) }, high: high, names: names), outputSchema: Data(PaintedPrompt.finderSchema.utf8), model: model, effort: real.effort, tier: real.tier, pictures: [jpeg, ruled])) {
                    switch e { case .delta(let d): text += d; case .textReset: text = ""; case .finished(let r): let t = r.threadID; Task { await provider.release(threadID: t) }; default: break }
                }
            } catch { if Task.isCancelled { return [] }; continue }
            var all = PaintedPrompt.faces(text, high: high)
            Log.line("painted faces \(all.map { "\($0.name) \($0.eyes.count) eyes\($0.mouth == nil ? "" : ", mouth") says \($0.says)" }.joined(separator: " | "))")
            // A sentence nobody was found for is said by the largest one.
            let said = Set(all.flatMap(\.says)), left = spoken.indices.map { $0 + 1 }.filter { !said.contains($0) }
            if !all.isEmpty { all[0].says += left }
            return all
        }
        return []
    }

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
        guard let store, !board.isEmpty || store.has(board.id) else { return }
        let own = board.withoutDemo
        guard own != saved || store.problem != nil else { return }
        saved = own
        var past = history
        past.forgetDemo(now: own)
        store.save(own, history: past.short(), firstPage: own.pages.first ?? BoardPage())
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
    // MARK: The demo page

    /// What a new board has after the instructions. None in tests.
    @ObservationIgnored var demo: () -> BoardPage? = { nil }
    /// Somebody took it away: on this board it does not come back.
    @ObservationIgnored private var sentAway: UUID?
    /// It comes after the instructions while the board has nothing of its own, and goes with the first thing that is said or drawn.
    func updateDemo() {
        let has = board.pages.contains { $0.isDemo == true }
        let isWanted = sentAway != board.id && board.isEmpty && !board.style.isArt && board.likeness == nil && store?.has(board.id) != true && hearing == .none && running == nil && pending.isEmpty && jobs.isEmpty
        if has, !isWanted { dropDemo() } else if !has, isWanted, var demo = demo() {
            demo.id = UUID()
            let ids = demo.steps.map(\.id)
            released.formUnion(ids); instant.formUnion(ids); begun.formUnion(ids)
            board.pages.insert(demo, at: min(1, board.pages.count))
        }
        fillGuide()
    }
    /// How the page that is open is filled while it is empty. None in tests, and while nobody is signed in.
    @ObservationIgnored var guide: (DrawingStyle, Bool) -> GuideLook? = { _, _ in nil }
    /// The chalk is out: it is for a blank page.
    @ObservationIgnored var isDrawnOn: () -> Bool = { false }
    @ObservationIgnored private var guides = 0
    private func fillGuide() {
        guard hearing == .none, running == nil, pending.isEmpty, jobs.isEmpty, arrivals.isEmpty, !isDrawnOn() else {
            // Also one that came back with Undo in the middle of it.
            if board.pages.contains(where: \.isGuide) { for i in board.pages.indices { clearGuide(i) }; history.forgetDemo(now: board) }
            return
        }
        // A sentence without a stroke, or a title, is something of one's own.
        guard page.isGuide || page.isEmpty && page.title.isEmpty && page.steps.allSatisfy({ $0.say.isEmpty }), page.painted == nil, page.isDemo != true else { return }
        let look = guide(board.style, page.isStoryboard)
        guard page.guide != look?.name, let i = board.index(pageID) else { return }
        clearGuide(i)
        guard let look else { return }
        // Each has numbers of its own, also when several pages are empty.
        guides -= 1000
        let new = look.steps(from: guides), ids = new.map(\.id)
        released.formUnion(ids); instant.formUnion(ids); begun.formUnion(ids)
        (board.pages[i].steps, board.pages[i].guide, board.pages[i].guideKeys) = (new, look.name, look.row.caps)
        // The chalk figure is seen as it was drawn.
        if board.style.isArt, let s = new.first(where: { $0.drawn != nil }) { board.pages[i].asDrawn = [.step(s.id)] }
    }
    private func clearGuide(_ i: Int) {
        guard board.pages[i].isGuide else { return }
        let ids = Set(board.pages[i].steps.map(\.id))
        if board.pages[i].id == pageID { select(nil); (dragged, bent) = (nil, nil) }
        board.pages[i] = board.pages[i].bare
        released.subtract(ids); instant.subtract(ids); begun.subtract(ids)
    }
    /// Who was looking at it has a blank page before them now.
    func dropDemo() {
        let isGuided = board.pages.contains(where: \.isGuide)
        for i in board.pages.indices { clearGuide(i) }
        guard let demo = board.pages.first(where: { $0.isDemo == true }) else { if isGuided || history.hasDemo { history.forgetDemo(now: board) }; return }
        let wasOpen = pageID == demo.id, ids = Set(demo.steps.map(\.id))
        if awaited != nil, wasOpen { filmEnds() }
        if wasOpen {
            if !board.pages.contains(where: { $0.isDemo != true && $0.isEmpty }) { board.pages.append(blank()) }
            if let free = board.pages.first(where: { $0.isDemo != true && $0.isEmpty }) { show(free.id); focus = free.id }
        }
        board.pages.removeAll { $0.isDemo == true }
        if board.pages.isEmpty { board.pages = [blank()] }
        history.forgetDemo(now: board)
        if focus == demo.id { focus = pageID }
        let left = Set(board.pages.flatMap(\.steps).map(\.id)), gone = ids.subtracting(left)
        released.subtract(gone); instant.subtract(gone); begun.subtract(gone)
        serial = max(board.highest, history.future.compactMap(\.after?.highest).max() ?? 0)
    }
    func newBoard(_ style: DrawingStyle? = nil) {
        guard !board.isEmpty || isBusy || store?.has(board.id) == true else {
            // It is new already: only what was tried on the demo is put away, and the blank page is shown.
            guard board.hasDemo else { return }
            stopReading()
            dropDemo()
            if board.likeness == nil { (board.style, board.pages[0].base) = (style ?? newStyle(), blank().base) } else if let style { board.style = style }
            return updateDemo()
        }
        close()
        var new = Board()
        new.style = style ?? newStyle()
        new.pages = [blank()]
        (board, history, pageID) = (new, History(), new.pages[0].id)
        (serial, focus, captionStep, turnedAt) = (0, pageID, nil, .now)
        // A story that goes on belongs to the new board from here on.
        feed?.beginAnew()
        part = nil
        updateDemo()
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
            updateDemo()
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

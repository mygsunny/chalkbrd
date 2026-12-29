import Foundation
@testable import ProviderKit
import Testing

/// Waits for something that happens in another task. Fails after three seconds.
func until3(_ what: String, _ location: SourceLocation = #_sourceLocation, _ isTrue: () -> Bool) async {
    let end = ContinuousClock.now + .seconds(3)
    while !isTrue() {
        if ContinuousClock.now > end { Issue.record("never happened: \(what)", sourceLocation: location); return }
        try? await Task.sleep(for: .milliseconds(4))
    }
}
/// Long enough for everything that waits for nothing to be done.
func settle3() async { try? await Task.sleep(for: .milliseconds(60)) }

/// An AI that writes what the test tells it to, when it tells it to.
@MainActor final class FakeProvider3: GenerationProvider {
    struct Call { var request: GenerationRequest, out: AsyncThrowingStream<GenerationEvent, any Error>.Continuation }
    private(set) var calls: [Call] = []
    private(set) var ended: Set<UUID> = []
    nonisolated let displayName = "Fake"
    nonisolated let signOutWarning: String? = nil

    nonisolated func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        AsyncThrowingStream { out in
            out.onTermination = { _ in Task { @MainActor in self.ended.insert(request.id) } }
            MainActor.assumeIsolated { calls.append(Call(request: request, out: out)) }
        }
    }
    var inputs: [String] { calls.map(\.request.input) }
    /// Those that are still being written.
    var open: Int { calls.count { !ended.contains($0.request.id) } }
    func write(_ text: String) { calls.last?.out.yield(.delta(text)) }
    func reset() { calls.last?.out.yield(.textReset) }
    func finish() {
        guard let c = calls.last else { return }
        c.out.yield(.finished(GenerationResult(text: "", threadID: c.request.id.uuidString, model: c.request.model, usage: nil)))
        c.out.finish()
    }
    func fail(_ kind: ProviderError.Kind) { calls.last?.out.finish(throwing: ProviderError(kind)) }

    static func model(_ id: String, isDefault: Bool = false) -> ProviderModel { ProviderModel(id: id, name: id, summary: "", efforts: [], defaultEffort: "medium", tiers: [], isDefault: isDefault) }
    func connect() async throws {}
    func state() async -> ConnectionState { .connected(version: "fake") }
    func updates() async -> AsyncStream<ProviderUpdate> { AsyncStream { $0.finish() } }
    func account() async throws -> AccountState { .signedIn(plan: nil) }
    func models() async throws -> [ProviderModel] { [] }
    func usageLimits() async throws -> UsageLimits { UsageLimits(included: true, limits: []) }
    func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { throw ProviderError(.signInFailed) }
    func waitForSignIn(_ id: String) async throws -> AccountState { .signedOut }
    func cancelSignIn(_ id: String) async {}
    func cancel(_ id: GenerationRequest.ID) async {}
    func release(threadID: String) async {}
    func restart() async throws {}
    func shutdown() async {}
    func diagnostics() async -> String { "" }
}

/// A voice that is done when the test says so.
final class FakeVoice3: Voice {
    var onEnd: () -> Void = {}
    private(set) var said: [String] = [], stops = 0
    func speak(_ phrases: [Phrase], rate: Double) { said.append(phrases.map(\.text).joined(separator: " ")) }
    func stop() { stops += 1 }
}

/// A board with its AI, its voice, a clock that is set by hand, and a pen.
final class Desk3 {
    let ai = FakeProvider3(), voice = FakeVoice3(), narrator: Narrator, center: BoardCenter
    var now = 1000.0, sound: Double?, deaf: [Bool] = []
    init(store: BoardStore? = nil) {
        narrator = Narrator(voice: voice)
        center = BoardCenter(provider: ai, narrator: narrator, store: store)
        center.models = { [FakeProvider3.model("first", isDefault: true), FakeProvider3.model("second")] }
        center.clock = { [unowned self] in now }
        center.lastSound = { [unowned self] in sound }
        center.onDeaf = { [unowned self] in deaf.append($0) }
    }

    // What the AI writes
    static func step(_ name: String, page: Int = 0, say: String = "") -> String {
        // Every thing has a place of its own, so that no two are the same line.
        let x = 100 + name.unicodeScalars.reduce(0) { ($0 * 7 + Int($1.value)) % 600 }
        return #"{"page":\#(page),"title":"","name":"\#(name)","say":"\#(say)","draw":[{"k":"l","p":[\#(x),200,\#(x + 80),260,\#(x + 20),330],"f":"o","c":"ink"}]}"#
    }
    static let head = #"{"act":"draw","to":0,"marks":["#, tail = #"],"title":"","topic":""}"#
    static func act(_ name: String, to: Int = 0) -> String { #"{"act":"\#(name)","to":\#(to),"marks":[],"title":"","topic":""}"# }

    /// Waits for request number `n`, counted from 1.
    func asked(_ n: Int, _ location: SourceLocation = #_sourceLocation) async { await until3("request \(n)", location) { ai.calls.count >= n } }
    func isIdle(_ location: SourceLocation = #_sourceLocation) async { await until3("the answer is over", location) { center.work == .idle } }
    /// The request that is open is answered with these steps.
    func answer(_ steps: String..., at location: SourceLocation = #_sourceLocation) async {
        let n = ai.calls.count
        ai.write(Self.head + steps.joined(separator: ",") + Self.tail)
        ai.finish()
        await until3("the answer is over", location) { center.work == .idle || ai.calls.count > n }
    }
    func answer(act: String, to: Int = 0) async { ai.write(Self.act(act, to: to)); ai.finish(); await isIdle() }
    /// Asked, answered and drawn.
    func draws(_ words: String, _ step: String, _ location: SourceLocation = #_sourceLocation) async {
        let n = ai.calls.count
        center.ask(words)
        await asked(n + 1, location)
        await answer(step, at: location)
        await penAll(location)
    }
    /// A book with a page for each name.
    func book(_ names: String...) async { for (i, n) in names.enumerated() { await draws("Draw a \(n)", Self.step(n, page: i + 1)) } }

    // The pen
    var names: [String] { center.board.pages.flatMap(\.steps).map(\.name) }
    func id(_ name: String) -> Int { center.board.pages.flatMap(\.steps).first { $0.name == name }?.id ?? -1 }
    func isSeen(_ name: String) -> Bool { center.released.contains(id(name)) }
    func begins(_ name: String) { center.penBegins(center.pageID, step: id(name)) }
    func rests() { center.penRests(center.pageID) }
    /// Draws all there is, page after page, as a page does.
    func penAll(_ location: SourceLocation = #_sourceLocation) async {
        await until3("the pen is done", location) {
            for s in center.page.steps where center.released.contains(s.id) { center.penBegins(center.pageID, step: s.id) }
            rests()
            return center.arrivals.isEmpty
        }
        for s in center.page.steps where center.released.contains(s.id) { center.penBegins(center.pageID, step: s.id) }
        rests()
    }

    // The microphone
    private var last = ("", "")
    func hears(_ settled: String, _ tail: String = "", after seconds: Double = 0) { now += seconds; last = (settled, tail); center.hear(settled: settled, tail: tail) }
    /// Nobody says anything for a while.
    func quiet(_ seconds: Double) { now += seconds; center.hear(settled: last.0, tail: last.1) }
}

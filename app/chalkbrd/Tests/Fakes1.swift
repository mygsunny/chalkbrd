import Foundation
@testable import ProviderKit

/// A voice that only writes down what it was given. `finish` is the end of a sentence.
final class FakeVoice1: Voice {
    var onEnd: () -> Void = {}
    private(set) var texts: [String] = [], rates: [Double] = [], speaking = false, prepared = 0, expected = ""
    func prepare() { prepared += 1 }
    func expect(_ lines: [[Phrase]], rate: Double) { expected = (lines.first ?? []).map(\.text).joined(separator: "|") }
    func speak(_ phrases: [Phrase], rate: Double) { texts.append(phrases.map(\.text).joined(separator: "|")); rates.append(rate); speaking = true; VoiceOnset.mark() }
    func stop() { speaking = false }
    func finish() { speaking = false; onEnd() }
}

/// Answers with fixed events; `script` can be changed per model.
@MainActor final class FakeProvider1: GenerationProvider {
    nonisolated static let answer = (0..<400).map { "\($0)," }.joined()
    nonisolated static let models = ["sol", "gpt-6-luna", "gpt-6.1-terra"].map { id in
        ProviderModel(id: id, name: id, summary: "", efforts: ["low", "medium", "high"].map { .init(id: $0, name: $0, summary: "") }, defaultEffort: "high", tiers: [.init(id: "fast", name: "Fast", summary: "")], isDefault: id == "sol")
    }
    var requests: [GenerationRequest] = []
    var limits = UsageLimits(included: true, limits: [])
    var script: (GenerationRequest, AsyncThrowingStream<GenerationEvent, any Error>.Continuation) async -> Void = { request, out in
        out.yield(.started(threadID: "t", model: request.model))
        for i in 0..<400 { out.yield(.delta("\(i),")); if i % 40 == 0 { try? await Task.sleep(for: .milliseconds(5)) } }
        out.yield(.finished(GenerationResult(text: "", threadID: "t", model: request.model, usage: TokenUsage(total: 3, input: 1, cachedInput: 0, output: 2, reasoning: 0))))
        out.finish()
    }
    nonisolated var displayName: String { "Fake" }
    nonisolated var signOutWarning: String? { nil }
    func connect() async throws {}
    func state() async -> ConnectionState { .connected(version: "") }
    func updates() async -> AsyncStream<ProviderUpdate> { AsyncStream { $0.yield(.connection(.connected(version: ""))) } }
    func account() async throws -> AccountState { .signedIn(plan: nil) }
    func models() async throws -> [ProviderModel] { Self.models }
    func usageLimits() async throws -> UsageLimits { limits }
    func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { throw ProviderError(.signInFailed) }
    func waitForSignIn(_ id: String) async throws -> AccountState { .signedOut }
    func cancelSignIn(_ id: String) async {}
    nonisolated func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        AsyncThrowingStream { out in
            let task = Task { @MainActor in requests.append(request); await script(request, out) }
            out.onTermination = { _ in task.cancel() }
        }
    }
    func cancel(_ id: GenerationRequest.ID) async {}
    func release(threadID: String) async {}
    func restart() async throws {}
    func shutdown() async {}
    func diagnostics() async -> String { "" }
}

/// A board that is drawn on by answers, read as they are read in the app.
struct Sketchbook {
    var board = Board()
    private var last = 0
    init(_ steps: [Step] = [], style: DrawingStyle = .finePen) {
        board.pages[0].steps = steps
        board.style = style
        last = board.highest
    }
    /// The steps of a page of a real picture, as they were stored.
    static func saved(_ name: String, _ most: Int = .max) throws -> [Step] {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/\(name).json")
        return Array(try JSONDecoder().decode([Step].self, from: Data(contentsOf: file)).prefix(most))
    }
    static func json(_ v: Any) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: v, options: .withoutEscapingSlashes), as: UTF8.self) }
    /// One whole answer. What a step does not say is empty, and its page is the first one.
    @discardableResult mutating func answer(_ steps: [[String: Any]]) -> [Reply.Event] {
        let marks = steps.map { ["page": 1, "title": "", "name": "", "say": ""].merging($0) { $1 } }
        return read(#"{"act":"draw","to":0,"marks":\#(Self.json(marks)),"title":"","topic":""}"#)
    }
    @discardableResult mutating func read(_ text: String) -> [Reply.Event] {
        var reply = Reply(board, current: board.pages[0].id), reader = PartialObject(), now = board, count = last, events: [Reply.Event] = []
        for piece in reader.push(text) { events += reply.take(piece, &now) { count += 1; return count } }
        (board, last) = (now, count)
        return events
    }
    func page(_ n: Int = 1) -> BoardPage { board.pages[n - 1] }
    func items(_ n: Int = 1) -> [PadItem] { page(n).items }
    /// What the AI is told of a page.
    func told(_ n: Int = 1) -> String { page(n).told(n) }
    /// What can be seen of a page, from the lowest to the topmost.
    func seen(_ n: Int = 1) -> [PadItem] { let all = items(n), gone = Pad.replaced(all); return Pad.order(all).filter { gone[$0] == nil && !all[$0].isEraser }.map { all[$0] } }
}

import Foundation
import os

/// Two ways to the AI behind one: the sign-in with ChatGPT, and a key of the person's own. Only the person chooses between them. It never changes over by itself, as the
/// key costs money for each use: not when the plan is used up, and not when Codex is missing.
public final class SwitchingProvider: GenerationProvider, SpeechProvider {
    private let plan: any GenerationProvider, key: any GenerationProvider
    private struct State { var usesKey: Bool, listeners: [UUID: AsyncStream<ProviderUpdate>.Continuation] = [:], follows: [UUID: Task<Void, Never>] = [:]
        /// Which of the two a request or a conversation belongs to, also after somebody has switched.
        var owners: [String: Bool] = [:] }
    private let held: OSAllocatedUnfairLock<State>

    public init(plan: any GenerationProvider, key: any GenerationProvider, usesKey: Bool) {
        (self.plan, self.key) = (plan, key)
        held = OSAllocatedUnfairLock(initialState: State(usesKey: usesKey))
    }
    public var usesKey: Bool { held.withLock { $0.usesKey } }
    private var now: any GenerationProvider { usesKey ? key : plan }

    /// Everybody who listens hears of the other account from here on.
    public func use(key wanted: Bool) {
        let listeners = held.withLock { s -> [UUID: AsyncStream<ProviderUpdate>.Continuation] in
            guard s.usesKey != wanted else { return [:] }
            s.usesKey = wanted
            return s.listeners
        }
        for (id, out) in listeners { follow(id, out) }
    }
    private func follow(_ id: UUID, _ out: AsyncStream<ProviderUpdate>.Continuation) {
        let from = now
        let task = Task { for await update in await from.updates() { if Task.isCancelled { return }; out.yield(update) } }
        let old = held.withLock { s in let old = s.follows[id]; s.follows[id] = task; return old }
        old?.cancel()
    }

    public var displayName: String { now.displayName }
    public var signOutWarning: String? { now.signOutWarning }
    public func connect() async throws { try await now.connect() }
    public func state() async -> ConnectionState { await now.state() }
    public func updates() async -> AsyncStream<ProviderUpdate> {
        let id = UUID()
        return AsyncStream { out in
            held.withLock { $0.listeners[id] = out }
            out.onTermination = { [weak self] _ in self?.held.withLock { s in s.listeners[id] = nil; s.follows.removeValue(forKey: id)?.cancel() } }
            follow(id, out)
        }
    }
    public func account() async throws -> AccountState { try await now.account() }
    public func models() async throws -> [ProviderModel] { try await now.models() }
    public func usageLimits() async throws -> UsageLimits { try await now.usageLimits() }
    public func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { try await plan.startSignIn(method) }
    public func waitForSignIn(_ id: String) async throws -> AccountState { try await plan.waitForSignIn(id) }
    public func cancelSignIn(_ id: String) async { await plan.cancelSignIn(id) }

    public func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        let isKey = usesKey, id = request.id.uuidString
        var asked = request
        // A conversation cannot go on with the other one.
        if let t = request.threadID, held.withLock({ $0.owners[t] }).map({ $0 != isKey }) == true { asked.threadID = nil }
        held.withLock { $0.owners[id] = isKey }
        let inner = (isKey ? key : plan).generate(asked)
        return AsyncThrowingStream { out in
            let task = Task {
                do {
                    for try await e in inner {
                        switch e { case .started(let t, _): own(t, isKey); case .finished(let r): own(r.threadID, isKey); default: break }
                        out.yield(e)
                    }
                    out.finish()
                } catch { out.finish(throwing: error) }
                held.withLock { $0.owners[id] = nil }
            }
            out.onTermination = { _ in task.cancel() }
        }
    }
    private func own(_ thread: String, _ isKey: Bool) { held.withLock { $0.owners[thread] = isKey } }
    public func cancel(_ id: GenerationRequest.ID) async { await (held.withLock { $0.owners[id.uuidString] } ?? usesKey ? key : plan).cancel(id) }
    public func release(threadID: String) async { await (held.withLock { $0.owners.removeValue(forKey: threadID) } ?? usesKey ? key : plan).release(threadID: threadID) }
    public func restart() async throws { try await now.restart() }
    public func shutdown() async { await plan.shutdown(); await key.shutdown() }
    public func diagnostics() async -> String { await now.diagnostics() }

    /// The natural voice comes with the sign-in only.
    public func speech(instructions: String) -> any SpeechSession { (plan as? any SpeechProvider)?.speech(instructions: instructions) ?? NoSpeech() }
}

/// Says at once that there is no voice, so that the Mac's is used.
private final class NoSpeech: SpeechSession {
    let events = AsyncStream<SpeechEvent> { $0.finish() }
    func open(_ offer: String) async throws -> String { throw ProviderError(.unsupported) }
    func send(_ text: String) async throws { throw ProviderError(.unsupported) }
    func close() async {}
}

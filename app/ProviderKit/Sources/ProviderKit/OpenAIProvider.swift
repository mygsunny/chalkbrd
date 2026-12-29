import CryptoKit
import Foundation
import os

/// The same AI reached with an API key of the person's own, which OpenAI bills for each use. Only used when they have chosen so.
/// Responses API, as documented on developers.openai.com in December 2026.
public final class OpenAIProvider: GenerationProvider {
    private let vault: any KeyVault, base: URL
    private let listeners = OSAllocatedUnfairLock<[UUID: AsyncStream<ProviderUpdate>.Continuation]>(initialState: [:])
    private let last = OSAllocatedUnfairLock<AccountState?>(initialState: nil)
    private let running = OSAllocatedUnfairLock<[UUID: Task<Void, Never>]>(initialState: [:])
    private let session: URLSession

    public init(vault: any KeyVault, configuration: URLSessionConfiguration = .ephemeral, base: URL = URL(string: "https://api.openai.com/v1")!) {
        (self.vault, self.base) = (vault, base)
        configuration.timeoutIntervalForRequest = 120
        configuration.waitsForConnectivity = false
        // Neither the key nor an answer is kept on the disk.
        (configuration.urlCache, configuration.httpCookieStorage) = (nil, nil)
        session = URLSession(configuration: configuration, delegate: Straight(), delegateQueue: nil)
    }
    /// The key goes to this address and to no other.
    private final class Straight: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? { nil }
    }

    public var displayName: String { "OpenAI API key" }
    public var signOutWarning: String? { nil }

    // MARK: The account

    public func connect() async throws { _ = try await account() }
    public func state() async -> ConnectionState { .connected(version: "OpenAI API") }
    public func updates() async -> AsyncStream<ProviderUpdate> {
        let id = UUID(), known = last.withLock { $0 }
        return AsyncStream { out in
            listeners.withLock { $0[id] = out }
            out.onTermination = { [weak self] _ in self?.listeners.withLock { $0[id] = nil } }
            // Without a key nothing has to be asked.
            if let known { out.yield(.account(known)) } else if vault.read() == nil { out.yield(.account(.signedOut)) }
            out.yield(.connection(.connected(version: "OpenAI API")))
        }
    }
    private func tell(_ update: ProviderUpdate) { for out in listeners.withLock({ Array($0.values) }) { out.yield(update) } }
    /// Asks OpenAI whether it takes the key, which costs nothing.
    public func account() async throws -> AccountState {
        guard vault.read() != nil else { return note(.signedOut) }
        do { _ = try await list() } catch let e as ProviderError where e.kind == .signedOut { _ = note(.signedOut); throw e }
        return note(.signedIn(plan: nil))
    }
    private func note(_ new: AccountState) -> AccountState {
        let old = last.withLock { l in let old = l; l = new; return old }
        if old != new { tell(.account(new)) }
        return new
    }
    /// The key was changed or taken away.
    public func keyChanged() { last.withLock { $0 = nil }; tell(.account(.signedOut)); tell(.connection(.connected(version: "OpenAI API"))) }

    /// What can draw, the best first, with how long each may think. The list of the service has no word about that.
    private static let drawing: [(id: String, name: String, hears: Bool)] = [("gpt-6.3-astra", "GPT-6.3 Astra", true), ("gpt-6.2-sol", "GPT-6.2 Sol", false), ("gpt-6.1-terra", "GPT-6.1 Terra", false), ("gpt-6-luna", "GPT-6 Luna", false)]
    private static let efforts = [("low", "Low"), ("medium", "Medium"), ("high", "High"), ("xhigh", "Extra high")]
    /// Nil: the key may be used, but not to see the list.
    private func list() async throws -> Set<String>? {
        let (data, response) = try await fetch(try request("models", method: "GET", body: nil))
        if response.statusCode == 403 { return nil }
        guard response.statusCode == 200 else { throw Self.problem(response, data) }
        struct List: Decodable { struct One: Decodable { var id: String }; var data: [One] }
        return Set(try JSONDecoder().decode(List.self, from: data).data.map(\.id))
    }
    public func models() async throws -> [ProviderModel] {
        guard vault.read() != nil else { return [] }
        let there = try await list(), all = Self.drawing.filter { there?.contains($0.id) != false }
        guard !all.isEmpty else { throw ProviderError(.modelUnavailable, "None of the models that can draw is open to this key.") }
        return all.enumerated().map { n, m in
            ProviderModel(id: m.id, name: m.name, summary: "", efforts: Self.efforts.map { .init(id: $0.0, name: $0.1, summary: "") }, defaultEffort: "medium",
                          tiers: [.init(id: "priority", name: "Fast, costs more", summary: "")], isDefault: n == 0, hears: m.hears)
        }
    }
    public func usageLimits() async throws -> UsageLimits { UsageLimits(included: nil, limits: []) }
    public func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { throw ProviderError(.unsupported) }
    public func waitForSignIn(_ id: String) async throws -> AccountState { throw ProviderError(.unsupported) }
    public func cancelSignIn(_ id: String) async {}

    // MARK: Asking

    private func request(_ path: String, method: String, body: Data?) throws -> URLRequest {
        guard let key = vault.read() else { throw ProviderError(.signedOut, "Enter your OpenAI API key in Settings to draw.") }
        var r = URLRequest(url: base.appending(path: path))
        (r.httpMethod, r.httpBody) = (method, body)
        r.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        if body != nil { r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        return r
    }
    private func fetch(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: r)
            guard let response = response as? HTTPURLResponse else { throw ProviderError(.network) }
            return (data, response)
        } catch let e as URLError { throw Self.problem(e) }
    }
    /// The schema is put in as it is: the order of its fields is the order in which the answer is written.
    static func body(_ r: GenerationRequest) throws -> Data {
        var content: [[String: Any]] = [["type": "input_text", "text": r.input]]
        content += r.pictures.map { ["type": "input_image", "image_url": "data:image/jpeg;base64," + $0.base64EncodedString(), "detail": "auto"] }
        content += r.sounds.map { ["type": "input_audio", "audio_url": "data:audio/wav;base64," + $0.base64EncodedString()] }
        // Nothing is kept at OpenAI. The same rules at the start of each request are cheaper the second time.
        let key = SHA256.hash(data: Data(r.baseInstructions.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        let all: [String: Any] = ["model": r.model, "instructions": r.baseInstructions, "input": [["role": "user", "content": content]], "reasoning": ["effort": r.effort],
                                  "service_tier": r.tier ?? "default", "store": false, "stream": true, "prompt_cache_key": "chalkbrd-" + key]
        var out = try JSONSerialization.data(withJSONObject: all, options: [.withoutEscapingSlashes])
        if let schema = r.outputSchema {
            out.removeLast()
            out += Data(#","text":{"format":{"type":"json_schema","name":"answer","strict":true,"schema":"#.utf8) + schema + Data("}}}".utf8)
        }
        return out
    }

    public func generate(_ r: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        AsyncThrowingStream { out in
            let task = Task {
                do { try await answer(r, out); out.finish() } catch is CancellationError { out.finish(throwing: ProviderError(.cancelled)) } catch let e as URLError { out.finish(throwing: Self.problem(e)) } catch { out.finish(throwing: error) }
                running.withLock { $0[r.id] = nil }
            }
            running.withLock { $0[r.id] = task }
            out.onTermination = { _ in task.cancel() }
        }
    }
    private struct Event: Decodable {
        struct Problem: Decodable { var code: String?, message: String?, type: String? }
        struct Usage: Decodable {
            struct In: Decodable { var cached_tokens: Int? }; struct Out: Decodable { var reasoning_tokens: Int? }
            var input_tokens: Int?, output_tokens: Int?, total_tokens: Int?, input_tokens_details: In?, output_tokens_details: Out?
        }
        struct Response: Decodable { struct Incomplete: Decodable { var reason: String? }; var id: String?, model: String?, usage: Usage?, error: Problem?, incomplete_details: Incomplete? }
        var type: String, delta: String?, response: Response?, error: Problem?, code: String?, message: String?
    }
    private func answer(_ r: GenerationRequest, _ out: AsyncThrowingStream<GenerationEvent, any Error>.Continuation) async throws {
        let (bytes, response) = try await session.bytes(for: try request("responses", method: "POST", body: try Self.body(r)))
        guard let http = response as? HTTPURLResponse else { throw ProviderError(.network) }
        guard http.statusCode == 200 else {
            var data = Data()
            for try await b in bytes { data.append(b); if data.count > 60_000 { break } }
            let e = Self.problem(http, data)
            if e.kind == .signedOut { _ = note(.signedOut) }
            throw e
        }
        var text = "", id = r.id.uuidString, model = r.model
        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard line.hasPrefix("data:"), let e = try? JSONDecoder().decode(Event.self, from: Data(line.dropFirst(5).utf8)) else { continue }
            if let new = e.response?.model { model = new }
            switch e.type {
            case "response.created": if let new = e.response?.id { id = new }; out.yield(.started(threadID: id, model: model)); out.yield(.waiting(.thinking))
            case "response.output_text.delta": if let d = e.delta, !d.isEmpty { text += d; out.yield(.delta(d)) }
            case "response.refusal.delta", "response.refusal.done": throw ProviderError(.declined)
            case "response.completed":
                guard !text.isEmpty else { throw ProviderError(.emptyAnswer) }
                let u = e.response?.usage, usage = u.map { TokenUsage(total: $0.total_tokens ?? 0, input: $0.input_tokens ?? 0, cachedInput: $0.input_tokens_details?.cached_tokens ?? 0, output: $0.output_tokens ?? 0, reasoning: $0.output_tokens_details?.reasoning_tokens ?? 0) }
                out.yield(.finalText(text))
                if let usage { out.yield(.usage(usage)) }
                out.yield(.finished(GenerationResult(text: text, threadID: id, model: model, usage: usage)))
                return
            case "response.incomplete": throw ProviderError(e.response?.incomplete_details?.reason == "content_filter" ? .declined : .interrupted)
            case "response.failed", "error":
                let p = e.response?.error ?? e.error
                throw Self.problem(status: 0, code: p?.code ?? e.code, message: p?.message ?? e.message)
            default: break
            }
        }
        // The line went dead before the end was said.
        throw ProviderError(.connectionLost, "The connection to OpenAI ended before the answer did. Try again.")
    }
    public func cancel(_ id: GenerationRequest.ID) async { running.withLock { $0[id] }?.cancel() }
    public func release(threadID: String) async {}
    public func restart() async throws { keyChanged() }
    public func shutdown() async { for t in running.withLock({ Array($0.values) }) { t.cancel() }; session.invalidateAndCancel() }
    public func diagnostics() async -> String { "" }

    // MARK: What went wrong

    private static func problem(_ e: URLError) -> ProviderError {
        switch e.code { case .cancelled: ProviderError(.cancelled); case .timedOut: ProviderError(.timedOut, "OpenAI did not answer in time. Try again."); default: ProviderError(.network) }
    }
    static func problem(_ response: HTTPURLResponse, _ data: Data) -> ProviderError {
        struct Body: Decodable { struct E: Decodable { var code: String?, message: String?, type: String? }; var error: E? }
        let e = (try? JSONDecoder().decode(Body.self, from: data))?.error
        var out = problem(status: response.statusCode, code: e?.code ?? e?.type, message: e?.message, type: e?.type)
        if out.kind == .busy, let wait = response.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init) { out.resetsAt = .now.addingTimeInterval(wait) }
        return out
    }
    private static let spent: Set<String> = ["credit_balance_exhausted", "insufficient_quota", "organization_spend_limit_exceeded", "project_spend_limit_exceeded", "api_key_spend_limit_exceeded", "organization_usage_limit_exceeded", "billing_not_active"]
    private static func problem(status: Int, code: String?, message: String?, type: String? = nil) -> ProviderError {
        if [code, type].contains(where: { $0.map(spent.contains) == true }) { return ProviderError(.usageLimit, "The credit or the spending limit of your OpenAI API account is used up.", detail: message) }
        switch (status, code) {
        case (401, _): return ProviderError(.signedOut, "OpenAI does not accept this API key. Check it in Settings.", detail: message)
        case (403, _): return ProviderError(.unsupportedAccount, "This API key is not allowed to do that. Give it access to models and responses on OpenAI's page.", detail: message)
        case (404, _), (_, "model_not_found"): return ProviderError(.modelUnavailable, "The chosen model is not open to this API key.", detail: message)
        case (413, _), (_, "context_length_exceeded"): return ProviderError(.tooLarge, detail: message)
        case (429, _), (500..., _), (_, "rate_limit_exceeded"), (_, "slow_down"), (_, "server_is_overloaded"), (_, "server_error"): return ProviderError(.busy, detail: message)
        case (400, _): return ProviderError(.invalidRequest, detail: message)
        default: return ProviderError(.other, detail: message)
        }
    }
}

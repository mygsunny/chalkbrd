import Foundation
@testable import ProviderKit
import Testing

/// Answers in place of OpenAI. Nothing goes to the network.
private final class Stub: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var answer: (URLRequest) -> (Int, [String: String], String) = { _ in (200, [:], "") }
    nonisolated(unsafe) static var asked: [(url: String, auth: String?, body: Data)] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var body = request.httpBody ?? Data()
        if let s = request.httpBodyStream { s.open(); var b = [UInt8](repeating: 0, count: 4096); while case let n = s.read(&b, maxLength: b.count), n > 0 { body.append(contentsOf: b.prefix(n)) } }
        Self.asked.append((request.url!.absoluteString, request.value(forHTTPHeaderField: "Authorization"), body))
        let (status, head, text) = Self.answer(request)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: head)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@Suite(.serialized) struct OpenAITests {
    private func provider(_ key: String? = "sk-test-0000000000") -> OpenAIProvider { let c = URLSessionConfiguration.ephemeral; c.protocolClasses = [Stub.self]; Stub.asked = []; return OpenAIProvider(vault: MemoryVault(key), configuration: c) }
    private func ask(_ p: OpenAIProvider, _ r: GenerationRequest) async throws -> [GenerationEvent] { var out: [GenerationEvent] = []; for try await e in p.generate(r) { out.append(e) }; return out }
    private func sse(_ events: String...) -> String { events.map { "data: \($0)\n\n" }.joined() }

    @Test func anAnswerComesInPieces() async throws {
        let p = provider()
        Stub.answer = { _ in (200, ["Content-Type": "text/event-stream"], sse(#"{"type":"response.created","response":{"id":"r1","model":"gpt-6.3-astra"}}"#, #"{"type":"response.output_text.delta","delta":"{\"a\":"}"#, #"{"type":"response.output_text.delta","delta":"1}"}"#,
            #"{"type":"response.completed","response":{"id":"r1","model":"gpt-6.3-astra","usage":{"input_tokens":75,"input_tokens_details":{"cached_tokens":50},"output_tokens":20,"output_tokens_details":{"reasoning_tokens":4},"total_tokens":95}}}"#)) }
        let all = try await ask(p, GenerationRequest(baseInstructions: "Rules", input: "Draw", outputSchema: Data(#"{"type":"object","z":1,"a":2}"#.utf8), model: "gpt-6.3-astra", effort: "medium", pictures: [Data([1, 2])], sounds: [Data([3])]))
        #expect(all.contains(.delta(#"{"a":"#)) && all.contains(.finalText(#"{"a":1}"#)) && all.contains(.usage(TokenUsage(total: 95, input: 75, cachedInput: 50, output: 20, reasoning: 4))))
        guard case .finished(let r) = all.last else { Issue.record("no end"); return }
        #expect(r.text == #"{"a":1}"# && r.threadID == "r1")
        let sent = try #require(Stub.asked.last), text = String(decoding: sent.body, as: UTF8.self), json = try #require(try JSONSerialization.jsonObject(with: sent.body) as? [String: Any])
        #expect(sent.url == "https://api.openai.com/v1/responses" && sent.auth == "Bearer sk-test-0000000000")
        // Nothing is kept there, and no dearer speed unless it was chosen.
        #expect(json["store"] as? Bool == false && json["service_tier"] as? String == "default" && json["stream"] as? Bool == true)
        #expect(text.contains(#""schema":{"type":"object","z":1,"a":2}"#) && text.contains(#""strict":true"#))
        #expect(text.contains("data:image/jpeg;base64,AQI=") && text.contains("data:audio/wav;base64,Aw=="))
    }
    @Test func whatGoesWrongIsSaidPlainly() async {
        for (status, body, kind) in [(401, #"{"error":{"message":"Incorrect API key provided: sk-test-0000000000","code":"invalid_api_key"}}"#, ProviderError.Kind.signedOut), (429, #"{"error":{"message":"x","code":"credit_balance_exhausted"}}"#, .usageLimit),
                                     (429, #"{"error":{"message":"x","type":"insufficient_quota"}}"#, .usageLimit), (429, #"{"error":{"message":"x","code":"rate_limit_exceeded"}}"#, .busy), (404, #"{"error":{"code":"model_not_found"}}"#, .modelUnavailable), (503, "", .busy), (400, "{}", .invalidRequest)] {
            let p = provider()
            Stub.answer = { _ in (status, [:], body) }
            do { _ = try await ask(p, GenerationRequest(baseInstructions: "", input: "x", model: "m", effort: "low")); Issue.record("no error") } catch let e as ProviderError {
                #expect(e.kind == kind, "\(status)")
                #expect(!(e.message + (e.detail ?? "")).contains("sk-test"))
            } catch { Issue.record(error) }
        }
        let p = provider()
        Stub.answer = { _ in (200, [:], sse(#"{"type":"response.output_text.delta","delta":"half"}"#)) }
        await #expect { _ = try await ask(p, GenerationRequest(baseInstructions: "", input: "x", model: "m", effort: "low")) } throws: { ($0 as? ProviderError)?.kind == .connectionLost }
    }
    @Test func theKeyIsAskedAboutAndTheModelsAreThoseOpenToIt() async throws {
        let p = provider()
        Stub.answer = { _ in (200, [:], #"{"object":"list","data":[{"id":"gpt-6.2-sol"},{"id":"gpt-image-2.6-flare"}]}"#) }
        #expect(try await p.account() == .signedIn(plan: nil))
        #expect(try await p.models().map(\.id) == ["gpt-6.2-sol"])
        // A key that may draw but not see the list.
        Stub.answer = { _ in (403, [:], "{}") }
        let all = try await p.models()
        #expect(all.first?.id == "gpt-6.3-astra" && all.first?.isDefault == true && all.first?.hears == true)
        let none = provider(nil)
        #expect(try await none.account() == .signedOut)
        #expect(Stub.asked.isEmpty)
    }
    /// The plan is used up: the key is not touched.
    @Test func itNeverChangesOverByItself() async throws {
        let plan = Fixed("plan", fails: .usageLimit), key = Fixed("key"), both = SwitchingProvider(plan: plan, key: key, usesKey: false)
        await #expect(throws: ProviderError.self) { for try await _ in both.generate(GenerationRequest(baseInstructions: "", input: "x", model: "m", effort: "low")) {} }
        #expect(key.count == 0 && plan.count == 1)
        both.use(key: true)
        for try await _ in both.generate(GenerationRequest(baseInstructions: "", input: "x", model: "m", effort: "low")) {}
        #expect(key.count == 1 && plan.count == 1)
    }
}
private final class Fixed: GenerationProvider, @unchecked Sendable {
    let displayName: String, fails: ProviderError.Kind?
    var count = 0
    let signOutWarning: String? = nil
    init(_ name: String, fails: ProviderError.Kind? = nil) { (displayName, self.fails) = (name, fails) }
    func connect() async throws {}
    func state() async -> ConnectionState { .connected(version: displayName) }
    func updates() async -> AsyncStream<ProviderUpdate> { AsyncStream { $0.finish() } }
    func account() async throws -> AccountState { .signedIn(plan: nil) }
    func models() async throws -> [ProviderModel] { [] }
    func usageLimits() async throws -> UsageLimits { UsageLimits(included: nil, limits: []) }
    func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge { throw ProviderError(.unsupported) }
    func waitForSignIn(_ id: String) async throws -> AccountState { .signedOut }
    func cancelSignIn(_ id: String) async {}
    func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> { count += 1; return AsyncThrowingStream { if let fails { $0.finish(throwing: ProviderError(fails)) } else { $0.finish() } } }
    func cancel(_ id: GenerationRequest.ID) async {}
    func release(threadID: String) async {}
    func restart() async throws {}
    func shutdown() async {}
    func diagnostics() async -> String { "" }
}

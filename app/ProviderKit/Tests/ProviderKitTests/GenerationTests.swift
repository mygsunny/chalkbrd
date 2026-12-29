import Foundation
import Testing
@testable import ProviderKit

@Suite(.timeLimit(.minutes(1))) struct GenerationTests {
    @Test func sendsALockedDownRequest() async throws {
        let fake = Fake()
        let schema = Data("{\n  \"type\": \"object\",\r\n  \"properties\": {\"zeta\": {}, \"alpha\": {}, \"mid\": {\"const\": 0.1}}\n}".utf8)
        var request = Fake.request("basic\nsecond line \u{1}")
        request.outputSchema = schema
        let events = try await collect(fake.provider.generate(request))
        #expect(events.first == .started(threadID: "t1", model: "m-large"))
        #expect(events.joined == Fake.answer)
        #expect(events.final == Fake.answer)
        #expect(events.count { if case .delta = $0 { true } else { false } } > 3)
        #expect(events.result == GenerationResult(text: Fake.answer, threadID: "t1", model: "m-large", usage: TokenUsage(total: 100, input: 100)))

        let start = try #require(fake.entries("start").first?["value"])
        let args = start["args"]?.array?.compactMap(\.string) ?? []
        #expect(args.last == "app-server")
        #expect(args.indices.filter { args[$0] == "--disable" }.map { args[$0 + 1] } == ["shell_tool", "plugins"])
        let names = Set(start["env"]?.array?.compactMap(\.string) ?? [])
        #expect(names.isDisjoint(with: CodexInstallation.strippedVariables) && names.contains("FAKE"))
        #expect(start["files"] == [])

        #expect(fake.entries("call").allSatisfy { $0["value"]?["jsonrpc"] == nil })
        #expect(fake.entries("call").prefix(2).map { $0["value"]?["method"]?.string } == ["initialize", "initialized"])
        let thread = try #require(fake.calls("thread/start").first?["params"])
        #expect(thread["ephemeral"] == true && thread["approvalPolicy"] == "never" && thread["sandbox"] == "read-only")
        #expect(thread["modelProvider"] == "openai" && thread["serviceTier"] == "default")
        #expect(thread["baseInstructions"]?.string == request.baseInstructions)
        #expect(thread["config"]?["mcp_servers"] == ["node_repl": ["enabled": false], "my.server": ["enabled": false]])
        // Otherwise the model is told to delegate to sub-agents and gets the tools for it, whatever the feature flags say.
        #expect(thread["config"]?["agents"] == ["enabled": false] && thread["config"]?["skills"] == ["include_instructions": false])
        #expect(thread["config"]?["tools"] == ["experimental_request_user_input": ["enabled": false]])
        #expect(thread["developerInstructions"] == "")
        let turn = try #require(fake.calls("turn/start").first?["params"])
        #expect(turn["effort"] == "low" && turn["sandboxPolicy"]?["type"] == "readOnly")
        #expect(turn["input"]?.array?.first?["text"]?.string == request.input)
        // Property order must survive, which only the raw bytes can show.
        let raw = try String(contentsOf: fake.log, encoding: .utf8)
        let order = try ["zeta", "alpha", "mid"].map { try #require(raw.range(of: "\"\($0)\"")).lowerBound }
        #expect(order == order.sorted())
    }

    @Test(arguments: ["early", "retry", "retry-same-id", "no-deltas", "lost-delta", "unknown", "two-messages", "reroute", "ask"])
    func endsWithTheFullAnswer(_ text: String) async throws {
        let events = try await Fake().run(text)
        #expect(events.joined == Fake.answer)
        #expect(events.final == Fake.answer)
        #expect(events.result?.usage?.total == 100)
    }

    @Test func tellsTheCallerToStartOverAfterARetry() async throws {
        let events = try await Fake().run("retry")
        let retry = try #require(events.firstIndex { if case .waiting(.retrying) = $0 { true } else { false } })
        let reset = try #require(events.firstIndex(of: .textReset))
        #expect(events[..<retry].contains(.delta(#"{"par"#)) && reset > retry)
    }

    @Test func reportsTheModelThatAnswered() async throws {
        let events = try await Fake().run("reroute")
        #expect(events.contains(.modelRerouted(from: "m-large", to: "m-safe", reason: "somethingNew")))
        #expect(events.contains(.waiting(.safetyCheck)))
        #expect(events.result?.model == "m-safe")
        #expect(try await Fake("othermodel").run("basic").contains(.modelRerouted(from: "m-large", to: "m-other", reason: nil)))
    }

    @Test func declinesEveryServerRequest() async throws {
        let fake = Fake()
        _ = try await fake.run("ask")
        let replies = Dictionary(uniqueKeysWithValues: fake.entries("reply").compactMap { r in r["value"]?["id"]?.string.map { ($0, r["value"]!) } })
        #expect(replies.count == 5)
        #expect(replies["s0"]?["result"]?["decision"] == "decline" && replies["s1"]?["result"]?["decision"] == "abort")
        #expect(replies["s2"]?["result"]?["action"] == "decline")
        #expect(replies["s3"]?["error"]?["code"] == -32601 && replies["s4"]?["error"]?["code"] == -32601)
    }

    @Test(arguments: ["tool", "tool-done", "sub-agent"]) func stopsWhenAToolRuns(_ text: String) async {
        let fake = Fake()
        #expect(await fake.error(text)?.kind == .toolUse)
        await eventually("interrupted") { fake.calls("turn/interrupt").count == 1 }
    }

    @Test func continuesAThread() async throws {
        let fake = Fake()
        let first = try #require(try await fake.run("basic").result)
        let second = try #require(try await fake.run("basic", thread: first.threadID).result)
        #expect(second.threadID == first.threadID && second.usage?.total == 100)
        #expect(fake.calls("thread/start").count == 1 && fake.calls("turn/start").count == 2)
        await fake.provider.release(threadID: first.threadID)
        #expect(fake.calls("thread/unsubscribe").count == 1)
        await #expect { _ = try await fake.run("basic", thread: first.threadID) } throws: { ($0 as? ProviderError)?.kind == .threadUnavailable }
    }

    /// Such a thread can hold a picture of the screen, and nobody learns its id.
    @Test func letsGoOfANewThreadThatEndedEarly() async throws {
        let fake = Fake()
        #expect(await fake.error("tool")?.kind == .toolUse)
        await eventually("released") { fake.calls("thread/unsubscribe").count == 1 }
    }

    @Test func runsSeveralAtOnce() async throws {
        let fake = Fake()
        let texts = try await withThrowingTaskGroup(of: String?.self) { group in
            for _ in 0..<5 { group.addTask { try await fake.run("basic").final } }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(texts == Array(repeating: Fake.answer, count: 5))
        #expect(fake.starts == 1)
    }

    // MARK: Refusals

    @Test(arguments: [("apikey", ProviderError.Kind.unsupportedAccount), ("signedout", .signedOut)])
    func neverSendsWithoutAChatGPTAccount(_ flag: String, _ kind: ProviderError.Kind) async {
        let fake = Fake(flag)
        #expect(await fake.error("basic")?.kind == kind)
        #expect(fake.calls("thread/start").isEmpty && fake.calls("turn/start").isEmpty)
    }

    @Test(arguments: ["persistent", "writable", "instructions", "otherprovider"])
    func neverSendsToAnUnsafeThread(_ flag: String) async {
        let fake = Fake(flag)
        #expect(await fake.error("basic")?.kind == .unsafeConfiguration)
        #expect(fake.calls("turn/start").isEmpty)
    }

    @Test func explainsAPersonalInstructionsFile() async {
        let error = await Fake("instructions").error("basic")
        #expect(error?.message.contains("instructions file") == true && error?.detail?.contains("AGENTS.md") == true)
        #expect(await Fake("writable").error("basic")?.message.contains("instructions file") == false)
    }

    @Test(arguments: [Data("{\"type\":".utf8), Data("[]".utf8), Data([0xEF, 0xBB, 0xBF]) + Data("{}".utf8), "{}".data(using: .utf16)!, "{}".data(using: .utf16LittleEndian)!])
    func rejectsABrokenSchema(_ schema: Data) async {
        let fake = Fake()
        var request = Fake.request("basic")
        request.outputSchema = schema
        await #expect { _ = try await collect(fake.provider.generate(request)) } throws: { ($0 as? ProviderError)?.kind == .invalidRequest }
        #expect(fake.calls("turn/start").isEmpty)
    }

    @Test func copesWithOlderVersions() async throws {
        let fake = Fake("nofeatures", "noconfig")
        #expect(try await fake.run("basic").final == Fake.answer)
        #expect(fake.entries("start").first?["value"]?["args"]?.array?.contains("--disable") == false)
        #expect(fake.calls("thread/start").first?["params"]?["config"]?["mcp_servers"] == ["from-status": ["enabled": false]])
    }

    // MARK: Failures

    @Test(arguments: [
        (#""usageLimitExceeded""#, ProviderError.Kind.usageLimit), (#""serverOverloaded""#, .busy), (#""modelNotFound""#, .modelUnavailable),
        (#""contextWindowExceeded""#, .tooLarge), (#""cyberPolicy""#, .declined), (#""unauthorized""#, .signedOut),
        (#"{"httpConnectionFailed":{"httpStatusCode":null}}"#, .network), (#"{"responseTooManyFailedAttempts":{"httpStatusCode":429}}"#, .busy),
        (#"{"responseStreamConnectionFailed":{"httpStatusCode":403}}"#, .other), (#"{"somethingNew":{"a":1}}"#, .other), (#""somethingElse""#, .other), ("null", .other),
    ])
    func explainsFailures(_ info: String, _ kind: ProviderError.Kind) async {
        let error = await Fake().error("fail:" + info)
        #expect(error?.kind == kind)
        #expect(error?.detail?.contains("someone@") == false)
    }

    @Test func saysWhenUsageResets() async throws {
        let fake = Fake()
        _ = try await fake.provider.usageLimits()
        let error = await fake.error("half-failed")
        #expect(error?.resetsAt == Date(timeIntervalSince1970: 4_102_444_800))
        #expect(error?.message.components(separatedBy: "resets").count == 2)
    }

    @Test func failsWithoutAFinalEvent() async {
        let fake = Fake { $0.interruptGrace = .milliseconds(200) }
        #expect(await fake.error("error-only")?.kind == .busy)
        // The turn may still be running and using quota.
        await eventually("interrupted") { fake.calls("turn/interrupt").count == 1 }
        #expect(await fake.error("empty")?.kind == .emptyAnswer)
        #expect(await fake.error("rejected")?.kind == .invalidRequest)
        #expect(fake.starts == 1)
    }

    // MARK: Cancelling

    @Test func cancelEndsTheStreamAndInterruptsTheTurn() async throws {
        let fake = Fake()
        let request = Fake.request("wait")
        await #expect {
            for try await event in fake.provider.generate(request) where event == .delta("{") { await fake.provider.cancel(request.id) }
        } throws: { ($0 as? ProviderError)?.kind == .cancelled }
        await eventually("interrupted") { fake.calls("turn/interrupt").first?["params"]?["turnId"] != nil }
        #expect(try await fake.run("basic").final == Fake.answer)
        #expect(fake.starts == 1)
    }

    @Test func continuesAThreadRightAfterACancel() async throws {
        let fake = Fake()
        let thread = try #require(try await fake.run("basic").result).threadID
        let request = Fake.request("wait-usage", thread: thread)
        await #expect(throws: ProviderError.self) {
            for try await event in fake.provider.generate(request) where event == .delta("{") { await fake.provider.cancel(request.id) }
        }
        // The cancelled turn's tokens must not be counted as this one's.
        #expect(try await fake.run("basic", thread: thread).result?.usage?.total == 100)
        #expect(fake.starts == 1)
    }

    @Test func leavingTheLoopCancels() async throws {
        let fake = Fake()
        let task = Task { for try await event in fake.provider.generate(Fake.request("wait")) where event == .delta("{") { return } }
        try await task.value
        await eventually("interrupted") { fake.calls("turn/interrupt").count == 1 }
    }

    @Test func cancelBeforeTheTurnIsKnown() async throws {
        let fake = Fake()
        let request = Fake.request("late-reply"), stream = fake.provider.generate(request)
        let reader = Task { try await collect(stream) }
        await eventually("sent") { fake.calls("turn/start").count == 1 }
        await fake.provider.cancel(request.id)
        await #expect(throws: ProviderError.self) { _ = try await reader.value }
        #expect(fake.calls("turn/interrupt").isEmpty)
        await eventually("interrupted once known") { fake.calls("turn/interrupt").count == 1 }
    }

    @Test func cancelAtOnceSendsNothing() async throws {
        let fake = Fake()
        let request = Fake.request("basic"), stream = fake.provider.generate(request)
        await fake.provider.cancel(request.id)
        await #expect { _ = try await collect(stream) } throws: { ($0 as? ProviderError)?.kind == .cancelled }
        #expect(fake.calls("turn/start").isEmpty)
    }

    @Test func replacesAProcessThatIgnoresTheInterrupt() async throws {
        let fake = Fake { $0.interruptGrace = .milliseconds(200) }
        let request = Fake.request("hang")
        await #expect(throws: ProviderError.self) {
            for try await event in fake.provider.generate(request) where event == .delta("{") { await fake.provider.cancel(request.id) }
        }
        await eventually("second process") { fake.starts == 2 }
        #expect(try await fake.run("basic").final == Fake.answer)
        #expect(fake.starts == 2)
    }

    /// The page drops rival sketches while the answer it keeps is still being written.
    @Test(arguments: ["hang", "no-reply"]) func aStuckTurnDoesNotEndTheOthers(_ text: String) async throws {
        let fake = Fake { $0.interruptGrace = .milliseconds(200) }
        async let healthy = fake.run("slow").final
        await eventually("healthy one runs") { fake.calls("turn/start").count == 1 }
        let request = Fake.request(text), stream = fake.provider.generate(request)
        await eventually("both run") { fake.calls("turn/start").count == 2 }
        await fake.provider.cancel(request.id)
        await #expect(throws: ProviderError.self) { _ = try await collect(stream) }
        try await Task.sleep(for: .milliseconds(500))
        #expect(fake.starts == 1)
        #expect(try await healthy == Fake.answer)
        // Only now, because the stuck turn may still be using quota.
        await eventually("second process") { fake.starts == 2 }
        #expect(try await fake.run("basic").final == Fake.answer)
    }

    @Test func replacesAProcessThatNeverConfirmsTheTurn() async throws {
        let fake = Fake { ($0.requestTimeout, $0.interruptGrace) = (.milliseconds(1500), .milliseconds(200)) }
        #expect(await fake.error("no-reply")?.kind == .timedOut)
        await eventually("second process") { fake.starts == 2 }
    }
}

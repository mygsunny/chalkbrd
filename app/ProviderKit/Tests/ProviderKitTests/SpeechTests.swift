import Foundation
import Testing
@testable import ProviderKit

@Suite(.timeLimit(.minutes(1))) struct SpeechTests {
    private func kind(_ work: () async throws -> Void) async -> ProviderError.Kind? {
        do { try await work(); return nil } catch { return (error as? ProviderError)?.kind }
    }
    private func all(_ session: any SpeechSession) async -> [SpeechEvent] {
        var found: [SpeechEvent] = []
        for await event in session.events { found.append(event) }
        return found
    }

    @Test(arguments: ["", "earlysdp"]) func opensALockedDownCallAndReportsTheWords(_ flag: String) async throws {
        let fake = Fake(flag), session = fake.provider.speech(instructions: "Read \"aloud\".")
        #expect(try await session.open("the offer") == "answer to the offer")
        try await session.send("two words")
        var events = session.events.makeAsyncIterator()
        #expect(await events.next() == .heard(" two"))
        #expect(await events.next() == .heard(" words"))
        #expect(await events.next() == .said("two words"))

        #expect(fake.calls("initialize").first?["params"]?["capabilities"]?["experimentalApi"] == true)
        let thread = try #require(fake.calls("thread/start").first?["params"])
        #expect(thread["ephemeral"] == true && thread["approvalPolicy"] == "never" && thread["sandbox"] == "read-only" && thread["modelProvider"] == "openai")
        #expect(thread["model"] == nil && thread["config"]?["mcp_servers"] == ["node_repl": ["enabled": false], "my.server": ["enabled": false]])
        let start = try #require(fake.calls("thread/realtime/start").first?["params"])
        #expect(start["transport"] == ["type": "webrtc", "sdp": "the offer"] && start["version"] == "v3" && start["outputModality"] == "audio")
        #expect(start["includeStartupContext"] == false && start["clientManagedHandoffs"] == true && start["prompt"] == "Read \"aloud\".")
        #expect(fake.calls("thread/realtime/appendText").first?["params"]?["role"] == "user")

        await session.close()
        #expect(await events.next() == .closed)
        #expect(await events.next() == nil)
        await eventually("stopped") { fake.calls("thread/realtime/stop").count == 1 && fake.calls("thread/unsubscribe").count == 1 }
        #expect(fake.calls("turn/start").isEmpty)
        #expect(await kind { try await session.send("more") } == .connectionLost)
    }

    @Test(arguments: [("oldcodex", ProviderError.Kind.unsupported), ("voicelimit", .usageLimit), ("apikey", .unsupportedAccount), ("signedout", .signedOut), ("writable", .unsafeConfiguration),
                      ("instructions", .unsafeConfiguration)])
    func refuses(_ flag: String, _ expected: ProviderError.Kind) async {
        let fake = Fake(flag), session = fake.provider.speech(instructions: "Read.")
        #expect(await kind { _ = try await session.open("offer") } == expected)
        guard case .failed(let error) = await all(session).last else { Issue.record("no failure"); return }
        #expect(error.kind == expected)
        if ![.unsupported, .usageLimit].contains(expected) { #expect(fake.calls("thread/realtime/start").isEmpty) }
        // Everything else goes on.
        if flag == "oldcodex" { #expect((try? await fake.run("basic").final) == Fake.answer) }
    }

    @Test func doesNotWaitForAnAnswerForEver() async {
        // Short, but long enough to connect.
        let fake = Fake("nosdp") { $0.requestTimeout = .seconds(2) }
        #expect(await kind { _ = try await fake.provider.speech(instructions: "").open("offer") } == .timedOut)
        await eventually("stopped") { fake.calls("thread/realtime/stop").count == 1 }
    }

    /// The voice only reads. If it wants the model behind it to do something, that is stopped.
    @Test(arguments: ["turn", "tool"]) func endsWhenItWantsToDoMoreThanSpeak(_ text: String) async throws {
        let fake = Fake(), session = fake.provider.speech(instructions: "")
        _ = try await session.open("offer")
        try await session.send(text)
        guard case .failed(let error) = await all(session).last else { Issue.record("no failure"); return }
        #expect(error.kind == .toolUse)
        await eventually("stopped") { fake.calls("thread/realtime/stop").count == 1 && fake.calls("turn/interrupt").count == (text == "turn" ? 1 : 0) }
    }

    @Test func declinesWhatCodexAsksFor() async throws {
        let fake = Fake(), session = fake.provider.speech(instructions: "")
        _ = try await session.open("offer")
        try await session.send("ask")
        await eventually("declined") { fake.entries("reply").first?["value"]?["error"]?["code"] == -32601 }
    }

    @Test(arguments: [("crash", ProviderError.Kind.connectionLost), ("hang up", .other)]) func reportsALostCall(_ text: String, _ expected: ProviderError.Kind) async throws {
        let fake = Fake(), session = fake.provider.speech(instructions: "")
        _ = try await session.open("offer")
        try? await session.send(text)
        guard case .failed(let error) = await all(session).last else { Issue.record("no failure"); return }
        #expect(error.kind == expected)
    }

    @Test func speaksWhileAnAnswerIsWritten() async throws {
        let fake = Fake(), session = fake.provider.speech(instructions: "")
        async let answer = fake.run("slow").final
        _ = try await session.open("offer")
        try await session.send("one")
        #expect(try await answer == Fake.answer)
        #expect(fake.starts == 1)
        await session.close()
    }

    @Test func aShutdownEndsTheCallAndNothingStartsAgain() async throws {
        let fake = Fake(), session = fake.provider.speech(instructions: ""), late = fake.provider.speech(instructions: "")
        _ = try await session.open("offer")
        await fake.provider.shutdown()
        #expect(await all(session) == [.closed])
        #expect(fake.calls("thread/realtime/stop").count == 1)
        #expect(await kind { _ = try await late.open("offer") } == .cancelled)
        #expect(fake.starts == 1)
        #expect(await fake.provider.state() == .disconnected)
    }

    @Test func aShutdownDoesNotWaitLongForTheCall() async throws {
        let fake = Fake("stubborn"), session = fake.provider.speech(instructions: "")
        _ = try await session.open("offer")
        let begin = ContinuousClock.now
        await fake.provider.shutdown()
        #expect(ContinuousClock.now - begin < .seconds(5.5))
    }

    @Test func letsGoOfACallNobodyHasAnyMore() async throws {
        let fake = Fake()
        do {
            let session = fake.provider.speech(instructions: "")
            _ = try await session.open("offer")
        }
        await eventually("stopped") { fake.calls("thread/realtime/stop").count == 1 }
    }
}

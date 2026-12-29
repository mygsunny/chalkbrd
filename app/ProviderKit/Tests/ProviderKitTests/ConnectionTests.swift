import Foundation
import Testing
@testable import ProviderKit

@Suite(.timeLimit(.minutes(1))) struct ConnectionTests {
    @Test func restartsAfterACrash() async throws {
        let fake = Fake()
        let updates = await fake.provider.updates()
        #expect(await fake.error("crash")?.kind == .connectionLost)
        await eventually("restarted") { await fake.provider.state() == .connected(version: "9.9.9") }
        #expect(fake.starts == 2)
        #expect(try await fake.run("basic").final == Fake.answer)
        await fake.provider.shutdown()
        var states: [ConnectionState] = []
        for await update in updates {
            if case .connection(let state) = update { states.append(state) }
            if states.count > 1, states.last == .disconnected { break }
        }
        #expect(states == [.disconnected, .connecting, .connected(version: "9.9.9"), .reconnecting(attempt: 1), .connected(version: "9.9.9"), .disconnected])
    }

    @Test func givesUpAfterRepeatedCrashes() async {
        let fake = Fake()
        for _ in 0..<3 { _ = await fake.error("crash") }
        await eventually("failed") { if case .failed = await fake.provider.state() { true } else { false } }
        #expect(fake.starts == 3)
        // The user can always try again.
        #expect((try? await fake.run("basic").final) == Fake.answer)
    }

    @Test func reportsAProcessThatCannotStart() async {
        for flag in ["broken", "lastwords"] {
            let fake = Fake(flag)
            #expect(await fake.error("basic")?.kind == .connectionLost)
            let log = await fake.provider.diagnostics()
            #expect(log.contains("cannot start") && !log.contains("someone@"))
        }
        await #expect { try await Fake { $0.executableOverride = URL(filePath: "/nowhere/codex") }.provider.connect() } throws: {
            ($0 as? ProviderError)?.kind == .notInstalled
        }
    }

    @Test func noticesAProcessThatEndsRightAfterStarting() async {
        for _ in 0..<15 {
            let fake = Fake("shortlived") { $0.restartDelays = [] }
            try? await fake.provider.connect()
            await eventually("failed") { if case .failed = await fake.provider.state() { true } else { false } }
        }
    }

    @Test func staysClosedAfterAShutdownWhileReconnecting() async throws {
        let fake = Fake("slowrestart")
        _ = await fake.error("crash")
        await eventually("restarting") { fake.starts == 2 }
        await fake.provider.shutdown()
        try await Task.sleep(for: .milliseconds(1200))
        #expect(await fake.provider.state() == .disconnected)
        #expect(fake.starts == 2)
    }

    /// Work that was queued before the shutdown must not start Codex again afterwards.
    @Test(arguments: ["", "goodlogin"]) func staysClosedAfterAShutdown(_ flag: String) async throws {
        for _ in 0..<15 {
            let fake = Fake(flag), updates = await fake.provider.updates()
            let work = Task(priority: .background) {
                let id = try await fake.provider.startSignIn(.browser).id
                return flag.isEmpty ? nil : try await fake.provider.waitForSignIn(id)
            }
            await Task(priority: .high) {
                for await update in updates {
                    switch update {
                    case .connection(.connected) where flag.isEmpty, .signInFinished: return await fake.provider.shutdown()
                    default: break
                    }
                }
            }.value
            if !flag.isEmpty { _ = await work.result }
            try await Task.sleep(for: .milliseconds(100))
            #expect(await fake.provider.state() == .disconnected)
            #expect(fake.starts == 1)
            work.cancel()
        }
    }

    @Test func showsThatItTriesAgain() async throws {
        let fake = Fake("slowrestart") { $0.restartDelays = [.milliseconds(10)] }
        for _ in 0..<2 { _ = await fake.error("crash") }
        await eventually("failed") { if case .failed = await fake.provider.state() { true } else { false } }
        let attempt = Task { try await fake.provider.connect() }
        await eventually("connecting") { await fake.provider.state() == .connecting }
        try await attempt.value
        #expect(await fake.provider.state() == .connected(version: "9.9.9"))
    }

    @Test func aRestartWhileConnectingLosesNothing() async throws {
        let fake = Fake("slowstart")
        let run = Task { try await fake.run("basic").final }
        await eventually("starting") { fake.starts == 1 }
        try await fake.provider.restart()
        #expect(try await run.value == Fake.answer)
    }

    @Test func everyWaitingCallerGetsAPlainError() async {
        let fake = Fake("badinit")
        await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<4 {
                group.addTask { do { try await fake.provider.connect(); return false } catch { return (error as? ProviderError)?.kind == .invalidRequest } }
            }
            for await plain in group { #expect(plain) }
        }
    }

    @Test func aHangingFeatureListDoesNotBlock() async {
        let fake = Fake("lingering") { $0.requestTimeout = .seconds(2) }
        let begin = ContinuousClock.now
        #expect(await fake.error("basic") == nil)
        #expect(ContinuousClock.now - begin < .seconds(10))
    }

    @Test func aShortenedLogShowsNoPartOfAToken() async throws {
        let fake = Fake("biglog")
        try await fake.provider.connect()
        await eventually("log") { await fake.provider.diagnostics().contains("after") }
        #expect(await !fake.provider.diagnostics().contains("aaaa"))
    }

    @Test func aPastResetIsNotAnnounced() {
        func limits(_ offset: TimeInterval) -> UsageLimits {
            UsageLimits(included: nil, limits: [.init(["primary": ["usedPercent": 100, "resetsAt": .number((Date.now + offset).timeIntervalSince1970)]], id: "a")])
        }
        #expect(limits(-60).nextReset == nil && limits(60).nextReset != nil)
    }

    @Test func announcesTheResetOfTheLimitThatCounts() {
        func limit(_ id: String, _ primary: Double?, _ secondary: Double? = nil) -> UsageLimits.Limit {
            func window(_ hours: Double?) -> JSON { hours.map { ["usedPercent": 100, "resetsAt": .number(4_102_444_800 + $0 * 3600)] } ?? ["usedPercent": 50, "resetsAt": 4_200_000_000] }
            return .init(["primary": window(primary), "secondary": window(secondary)], id: id)
        }
        func hours(_ limits: UsageLimits.Limit...) -> Double? { UsageLimits(included: nil, limits: limits).nextReset.map { ($0.timeIntervalSince1970 - 4_102_444_800) / 3600 } }
        #expect(hours(limit("other", 144), limit("codex", 1)) == 1)
        #expect(hours(limit("codex", 1, 24)) == 24)
        #expect(hours(limit("codex", nil), limit("other", 144)) == 144)
        #expect(hours(limit("codex", nil), limit("other", 144), limit("third", 2)) == nil)
    }

    @Test func oneSlowRequestFailsAlone() async throws {
        let fake = Fake("slowmodels") { $0.requestTimeout = .milliseconds(400) }
        // Connecting may need more than the short limit on a busy Mac.
        await eventually("connected") { (try? await fake.provider.connect()) != nil }
        await #expect { _ = try await fake.provider.models() } throws: { ($0 as? ProviderError)?.kind == .timedOut }
        let before = fake.starts
        try await Task.sleep(for: .milliseconds(400))
        #expect(try await fake.provider.account() == .signedIn(plan: "plan_from_the_future"))
        #expect(fake.starts == before)
    }

    @Test func endsAStubbornProcessAndRemovesItsFolder() async throws {
        let fake = Fake("stubborn")
        try await fake.provider.connect()
        let entry = try #require(fake.entries("start").first)
        let pid = try #require(entry["pid"]?.int.map(pid_t.init)), folder = try #require(entry["value"]?["cwd"]?.string)
        // The app quits right after this, so nothing may be left to do.
        await fake.provider.shutdown()
        #expect(kill(pid, 0) != 0 && !FileManager.default.fileExists(atPath: folder))
        #expect(await fake.provider.state() == .disconnected)
    }

    @Test(arguments: ["slowstart", "lingering"]) func aShutdownWhileConnectingLeavesNothing(_ flag: String) async throws {
        let fake = Fake(flag), attempt = Task { try await fake.provider.connect() }
        if flag == "slowstart" { await eventually("starting") { fake.starts == 1 } } else { try await Task.sleep(for: .milliseconds(300)) }
        let begin = ContinuousClock.now
        await fake.provider.shutdown()
        #expect(ContinuousClock.now - begin < .seconds(5))
        await #expect { try await attempt.value } throws: { ($0 as? ProviderError)?.kind == .cancelled }
        for entry in fake.entries("start") {
            #expect(try kill(#require(entry["pid"]?.int.map(pid_t.init)), 0) != 0)
            #expect(try !FileManager.default.fileExists(atPath: #require(entry["value"]?["cwd"]?.string)))
        }
        #expect(fake.starts == (flag == "slowstart" ? 1 : 0))
        #expect(await fake.provider.state() == .disconnected)
    }

    @Test func listsModelsAcrossPages() async throws {
        let models = try await Fake().provider.models()
        #expect(models.map(\.id) == ["m-large", "m-small"])
        #expect(models[0].isDefault && models[0].efforts.map(\.id) == ["low", "galactic"] && models[0].tiers.map(\.id) == ["priority"])
    }

    @Test func mergesPartialLimitUpdates() async throws {
        let fake = Fake(), updates = await fake.provider.updates()
        #expect(try await fake.provider.usageLimits().included == false)
        for await case .usageLimits(let limits) in updates where limits.limits.first?.secondary != nil {
            #expect(limits.limits.first?.primary?.usedPercent == 100 && limits.limits.first?.name == "Codex" && limits.included == false)
            break
        }
    }

    // MARK: Sign-in

    @Test(arguments: ["goodlogin", "fastlogin"]) func signsIn(_ flag: String) async throws {
        let fake = Fake(flag)
        let challenge = try await fake.provider.startSignIn(.browser)
        #expect(challenge.url.host() == "auth.openai.com" && challenge.userCode == nil)
        #expect(try await fake.provider.waitForSignIn(challenge.id) == .signedIn(plan: "plan_from_the_future"))
    }

    @Test func signInCanFailOrBeCancelled() async throws {
        let denied = Fake("deniedlogin")
        let first = try await denied.provider.startSignIn(.browser)
        await #expect { _ = try await denied.provider.waitForSignIn(first.id) } throws: { ($0 as? ProviderError)?.kind == .signInFailed }

        let fake = Fake()
        let code = try await fake.provider.startSignIn(.deviceCode)
        #expect(code.userCode == "ABCD-1234")
        #expect(try await fake.provider.startSignIn(.deviceCode) == code)
        #expect(fake.calls("account/login/start").count == 1)
        let waiter = Task { try await fake.provider.waitForSignIn(code.id) }
        try await Task.sleep(for: .milliseconds(50))
        waiter.cancel()
        await #expect { _ = try await waiter.value } throws: { ($0 as? ProviderError)?.kind == .signInCancelled }
        await eventually("cancelled") { fake.calls("account/login/cancel").count == 1 }
    }

    @Test func refusesAForeignSignInPage() async {
        let fake = Fake("badlogin")
        await #expect { _ = try await fake.provider.startSignIn(.browser) } throws: { ($0 as? ProviderError)?.kind == .untrustedSignInPage }
        #expect(fake.calls("account/login/cancel").count == 1)
        for bad in ["http://auth.openai.com/", "https://auth.openai.com@evil.test/", "https://auth.openai.com:8443/", "https://evilchatgpt.com/", "https://evil.test\\@auth.openai.com/",
                    "https://auth.openai.com\\.evil.test/", "https://auth.openai.com%2F.evil.test/", "https://аuth.openai.com/", "file:///etc/passwd", ""] {
            #expect(throws: ProviderError.self) { try CodexInstallation.signInPage(bad) }
        }
    }

    // MARK: Pieces

    @Test func findsTheBinary() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "codex")
        try FileManager.default.copyItem(at: Fake.executable, to: file)
        #expect(try CodexInstallation.locate(override: nil, environment: ["PATH": "relative:\(folder.path)"], candidates: ["/nowhere"]).path == file.path)
        #expect(throws: ProviderError.self) { try CodexInstallation.locate(override: folder, environment: [:]) }
        #expect(throws: ProviderError.self) { try CodexInstallation.locate(override: nil, environment: [:], candidates: []) }
    }

    @Test func writesAndReadsJSON() {
        let value: JSON = ["a": [1, true, nil, "é\n\"\\\u{7}"], "b": .number(0.125), "c": .number(-3e20)]
        #expect(!value.line.contains(0x0A))
        #expect(JSON(parsing: value.line) == value)
        #expect(JSON(parsing: Data("{".utf8)) == nil)
    }

    @Test func hidesPersonalData() {
        let text = redact("a.b+c@mail.example.com used sk-abcdefghijkl and eyJhbGciOiJ9.eyJzdWIi.sig, Bearer abc")
        let begin = ContinuousClock.now
        _ = redact(String(repeating: "a", count: 65_536))
        #expect(ContinuousClock.now - begin < .seconds(5))
        for (secret, line) in [
            ("abcDEF123", "GET /auth/callback?code=ac_abcDEF123456789abcdef&state=xyz"), ("xyz", "GET /auth/callback?code=ac_abcDEF123456789abcdef&state=xyz"),
            ("jane", "login_hint=jane.doe%40example.com"), ("jane", "to=jane%2Bx%40example.com"), ("AbCdEf", "refresh_token: rt.1.AbCdEf0123456789abcdef"),
            ("opaque", #"{"access_token":"opaqueABCDEF0123456789"}"#), ("opaque", #""{\"id_token\": \"opaqueABC\"}""#), ("opaque", #"Tokens { access_token: Some("opaqueABC") }"#),
            ("opaque", "redirect=%2Fcb%3Fcode%3Dopaque"), ("opaque", "OPENAI_API_KEY=opaqueABC"), ("opaque", #""code": "opaqueABCDEF0123456789""#),
        ] { #expect(!redact(line).contains(secret), "\(line)") }
        // What explains a problem stays.
        for line in ["error code: -32001, status code: 404", "state: connected", #""code":"usageLimitExceeded""#, "token usage 120, tokens: 5"] { #expect(redact(line) == line) }
        #expect(!text.contains("@") && !text.contains("abcdefgh") && !text.contains("eyJ") && !text.contains("Bearer abc"))
    }
}

/// Uses the installed Codex. Off by default: set LIVE_CODEX=1, and LIVE_CODEX=generate to spend one small request.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["LIVE_CODEX"] != nil), .serialized) struct LiveTests {
    @Test func reads() async throws {
        let provider = CodexProvider()
        try await provider.connect()
        print("live state", await provider.state(), try await provider.account())
        for m in try await provider.models() { print("live model", m.id, m.isDefault, m.efforts.map(\.id), m.defaultEffort, m.tiers.map(\.id)) }
        print("live limits", try await provider.usageLimits())
        print("live log", await provider.diagnostics().prefix(800))
        await provider.shutdown()
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["LIVE_CODEX"] == "generate")) func generates() async throws {
        let provider = CodexProvider()
        let models = try await provider.models()
        let model = try #require(models.first { $0.isDefault })
        let schema = Data(#"{"type":"object","additionalProperties":false,"required":["zeta","alpha","mid"],"properties":{"zeta":{"type":"string"},"alpha":{"type":"array","items":{"type":"string"}},"mid":{"type":"number"}}}"#.utf8)
        let begin = ContinuousClock.now
        for try await event in provider.generate(GenerationRequest(baseInstructions: "Reply only with JSON that matches the schema.",
            input: "zeta: a colour. alpha: three fruit. mid: 2.", outputSchema: schema, model: model.id, effort: "low")) {
            print("live", ContinuousClock.now - begin, event)
        }
        print("live log", await provider.diagnostics().prefix(800))
        await provider.shutdown()
    }
}

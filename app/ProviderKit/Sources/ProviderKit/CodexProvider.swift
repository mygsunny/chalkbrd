import Foundation
import Synchronization

public struct CodexConfiguration: Sendable {
    public var executableOverride: URL?
    public var clientName = "chalkbrd"
    public var clientTitle = "chalkbrd"
    public var clientVersion = "1.0.0"
    public var environment = ProcessInfo.processInfo.environment
    /// For one short request such as `model/list`. A generation has no total limit, because high effort can be silent for minutes.
    public var requestTimeout: Duration = .seconds(30)
    /// How long a cancelled generation may take to stop before the process is replaced, once nothing else runs on it.
    public var interruptGrace: Duration = .seconds(5)
    /// Waits before each automatic restart after a crash.
    public var restartDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(4), .seconds(8)]
    /// For one that paints: the image tool of Codex may run, and no other.
    public var paints = false
    public init() {}
}

/// Talks to the user's installed Codex through `codex app-server`, using their ChatGPT sign-in. Tokens never pass through this code.
public actor CodexProvider: GenerationProvider, SpeechProvider {
    public nonisolated let displayName = "Codex"
    public nonisolated let signOutWarning: String? =
        "chalkbrd shares its ChatGPT sign-in with Codex. Signing out here would also sign you out of Codex in the ChatGPT app and in Terminal."

    private struct Link {
        let server: AppServer
        let folder: URL
        let opened = ContinuousClock.now
    }

    /// One generation, from request to final event. After a cancel it outlives its stream until Codex confirms the stop.
    private final class Job {
        let request: GenerationRequest
        let output: AsyncThrowingStream<GenerationEvent, any Error>.Continuation
        var server: AppServer?
        var threadID: String?
        var turnID: String?
        var sent = false
        var confirmed = false
        var cancelling = false
        var interrupted = false
        /// Cancelled, but still not confirmed after `interruptGrace`.
        var overdue = false
        var closed = false
        var early: [(method: String, params: JSON)] = []
        var model: String
        var usage: TokenUsage?
        var phases: [String: String] = [:]
        /// The message being written and its text so far, exactly as sent to the caller.
        var itemID: String?
        var text = ""
        var stale = false
        var answer: (rank: Int, text: String)?
        var failure: ProviderError?
        var thinking = false

        init(_ request: GenerationRequest, _ output: AsyncThrowingStream<GenerationEvent, any Error>.Continuation) {
            self.request = request
            self.output = output
            model = request.model
        }
    }

    /// One spoken conversation, from the request to open it until it is closed.
    private final class Speech {
        let output: AsyncStream<SpeechEvent>.Continuation
        var server: AppServer?
        var threadID: String?
        /// Codex accepted the call, so it has to be told when it is over.
        var started = false
        /// The other end's half of the call comes as an event, before or after the reply to the request.
        var answer: Result<String, any Error>?
        var waiter: CheckedContinuation<String, any Error>?
        init(_ output: AsyncStream<SpeechEvent>.Continuation) { self.output = output }
    }

    private struct ThreadInfo { var model: String; var total = TokenUsage() }

    private let configuration: CodexConfiguration
    /// Requests that are not finished, and whether they were cancelled. Filled before `generate` returns, so an immediate cancel is not lost.
    private nonisolated let live = Mutex<[UUID: Bool]>([:])
    private var link: Link?
    private var opening: (id: UUID, task: Task<Link, any Error>)?
    /// Processes that were told to stop and may still be running.
    private var endings: [UUID: Task<Void, Never>] = [:]
    /// The last process that ended without being the current one: it may have died between its first reply and becoming the link.
    private var ended: ObjectIdentifier?
    /// Counts calls of `drop`, so that work begun before one can tell that it was overtaken.
    private var drops = 0
    private var restart: Task<Void, Never>?
    private var attempts = 0
    private var connection = ConnectionState.disconnected
    private var knownAccount: AccountState?
    private var limits: UsageLimits?
    private var limitReads = 0
    private var heldLimits: [JSON] = []
    private var listeners: [UUID: AsyncStream<ProviderUpdate>.Continuation] = [:]
    private var features: (key: String, names: [String])?
    private var threads: [String: ThreadInfo] = [:]
    private var jobs: [UUID: Job] = [:]
    private var speeches: [UUID: Speech] = [:]
    /// Calls that are being ended.
    private var partings: [UUID: Task<Void, Never>] = [:]
    private var signInStart: (method: SignInMethod, task: Task<SignInChallenge, any Error>)?
    private var signInID: String?
    private var signInResults: [String: ProviderError?] = [:]
    private var signInWaiters: [String: [CheckedContinuation<Void, any Error>]] = [:]
    private var lastLog = ""

    public init(_ configuration: CodexConfiguration = .init()) { self.configuration = configuration }

    deinit {
        restart?.cancel()
        if let link { Task { await Self.end(link) } }
    }

    // MARK: Connection

    public func connect() async throws { _ = try await ready() }

    public func state() -> ConnectionState { connection }

    public func updates() -> AsyncStream<ProviderUpdate> {
        let (stream, out) = AsyncStream<ProviderUpdate>.makeStream()
        let id = UUID()
        listeners[id] = out
        out.onTermination = { [weak self] _ in Task { await self?.removeListener(id) } }
        out.yield(.connection(connection))
        if let knownAccount { out.yield(.account(knownAccount)) }
        if let limits { out.yield(.usageLimits(limits)) }
        return stream
    }

    public func restart() async throws {
        attempts = 0
        drop(ProviderError(.connectionLost, "Codex was restarted."))
        _ = try await ready()
    }

    /// Returns when Codex has ended and its folder is gone, because the app may quit right afterwards.
    public func shutdown() async {
        // Also covers requests whose work has not begun: it would start Codex again.
        live.withLock { live in for id in live.keys { live[id] = true } }
        let starting = opening?.task
        await hangUp()
        drop(ProviderError(.cancelled))
        set(.disconnected)
        _ = await starting?.result
        for ending in endings.values { await ending.value }
    }

    public func diagnostics() async -> String {
        let log = await link?.server.recentLog ?? ""
        return log.isEmpty ? lastLog : log
    }

    private func removeListener(_ id: UUID) { listeners[id] = nil }
    private func send(_ update: ProviderUpdate) { for out in listeners.values { out.yield(update) } }
    private func set(_ state: ConnectionState) {
        guard state != connection else { return }
        connection = state
        send(.connection(state))
    }

    private func ready() async throws -> Link {
        if let link { return link }
        let id: UUID, task: Task<Link, any Error>
        if let opening { (id, task) = opening } else {
            restart?.cancel()
            restart = nil
            let new = UUID()
            (id, task) = (new, Task { try await open(new) })
            opening = (id, task)
            if case .reconnecting = connection {} else { set(.connecting) }
        }
        do {
            return try await task.value
        } catch {
            if opening?.id == id {
                opening = nil
                set(.failed(plain(error)))
            } else if opening != nil || link != nil, (error as? ProviderError)?.kind == .cancelled {
                // `restart` replaced the attempt this caller was waiting for.
                return try await ready()
            }
            throw plain(error)
        }
    }

    private func open(_ id: UUID) async throws -> Link {
        let executable = try CodexInstallation.locate(override: configuration.executableOverride, environment: configuration.environment)
        let environment = CodexInstallation.childEnvironment(configuration.environment, executable: executable)
        let folder = FileManager.default.temporaryDirectory.appending(path: "chalkbrd-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var server: AppServer?
        do {
            let disabled = await unwantedFeatures(of: executable, environment)
            try Task.checkCancellation()
            let started = try AppServer(executable: executable, arguments: CodexInstallation.arguments(disabling: disabled),
                                        environment: environment, folder: folder, requestTimeout: configuration.requestTimeout)
            server = started
            // A new object can get the address of an old one.
            ended = nil
            Task { [weak self] in
                for await event in started.incoming { await self?.receive(event, from: started) }
            }
            let hello = try await withTaskCancellationHandler {
                try await started.request("initialize", [
                    "clientInfo": ["name": .string(configuration.clientName), "title": .string(configuration.clientTitle),
                                   "version": .string(configuration.clientVersion)],
                    // Only speech needs it. Everything else is asked for with the same fields as without.
                    "capabilities": ["experimentalApi": true, "requestAttestation": false],
                ])
            } onCancel: { Task { await started.close() } }
            await started.notify("initialized")
            guard opening?.id == id else { throw ProviderError(.cancelled) }
            guard ended != ObjectIdentifier(started) else { throw ProviderError(.connectionLost) }
            let link = Link(server: started, folder: folder)
            self.link = link
            opening = nil
            let agent = hello["userAgent"]?.string ?? ""
            set(.connected(version: agent.firstMatch(of: /\/(\S+)/).map { String($0.1) } ?? agent))
            // The first account check takes over a second, so it starts now rather than with the first request.
            refreshAccount()
            return link
        } catch {
            if let server {
                lastLog = await server.recentLog
                end(Link(server: server, folder: folder))
            } else { try? FileManager.default.removeItem(at: folder) }
            throw Task.isCancelled ? ProviderError(.cancelled) : error
        }
    }

    private func unwantedFeatures(of executable: URL, _ environment: [String: String]) async -> [String] {
        let file = executable.resolvingSymlinksInPath()
        let changed = (try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let key = "\(file.path) \(changed)"
        if let features, features.key == key { return features.names }
        let listing = await CodexInstallation.listFeatures(executable: executable, environment: environment, timeout: configuration.requestTimeout)
        let names = CodexInstallation.featuresToDisable(listing: listing).filter { !configuration.paints || !CodexInstallation.paintingFeatures.contains($0) }
        if !listing.isEmpty { features = (key, names) }
        return names
    }

    /// Ends the current process, and everything that depended on it.
    private func drop(_ error: ProviderError) {
        drops += 1
        restart?.cancel()
        restart = nil
        opening?.task.cancel()
        opening = nil
        if let old = link {
            link = nil
            end(old)
        }
        threads = [:]
        for job in jobs.values where job.server != nil || error.kind == .cancelled { finish(job, throwing: error) }
        for (id, speech) in speeches where speech.server != nil || error.kind == .cancelled { finish(id, error) }
        if let signInID { finishSignIn(signInID, error) }
        signInStart = nil
    }

    private func end(_ link: Link) {
        let id = UUID()
        endings[id] = Task {
            await Self.end(link)
            endings[id] = nil
        }
    }
    private static func end(_ link: Link) async {
        await link.server.ended()
        try? FileManager.default.removeItem(at: link.folder)
    }

    private func reconnectLater() {
        guard attempts < configuration.restartDelays.count else {
            set(.failed(ProviderError(.connectionLost, "Codex keeps stopping. Check that it works in the ChatGPT app, then try again.")))
            return
        }
        let delay = configuration.restartDelays[attempts] * Double.random(in: 1...1.25)
        attempts += 1
        set(.reconnecting(attempt: attempts))
        restart = Task {
            guard (try? await Task.sleep(for: delay)) != nil, !Task.isCancelled else { return }
            // Cleared first: `ready` cancels a waiting restart, which would otherwise be this very task.
            restart = nil
            let before = drops
            do { _ = try await ready() } catch { if drops == before, link == nil, opening == nil, restart == nil { reconnectLater() } }
        }
    }

    // MARK: Account

    /// Reads the account in the background. By the time the task runs the connection may be gone, and it must not bring it back.
    private func refreshAccount() {
        Task { if link != nil { _ = try? await account() } }
    }

    @discardableResult
    public func account() async throws -> AccountState {
        let reply = try await call("account/read", ["refreshToken": false])
        let state: AccountState = switch reply["account"]?["type"]?.string {
        case nil: .signedOut
        case "chatgpt": .signedIn(plan: reply["account"]?["planType"]?.string)
        case let type?: .unsupported(type: type)
        }
        if state != knownAccount {
            knownAccount = state
            send(.account(state))
        }
        // Whoever has signed out does not expect the voice to go on.
        if let error = Self.refusal(state) { for (id, speech) in speeches where speech.server != nil { finish(id, error) } }
        return state
    }

    public func models() async throws -> [ProviderModel] {
        var found: [ProviderModel] = [], cursor: String?
        // The page count is bounded in case a server keeps returning a cursor.
        for _ in 0..<20 {
            let page = try await call("model/list", ["limit": 50, "cursor": cursor.map(JSON.string) ?? nil])
            found += (page["data"]?.array ?? []).compactMap(ProviderModel.init)
            cursor = page["nextCursor"]?.string
            if cursor == nil { break }
        }
        return found
    }

    public func usageLimits() async throws -> UsageLimits {
        // A live update can overtake the reply it followed; it is newer, so it is applied on top of the reply.
        limitReads += 1
        defer {
            limitReads -= 1
            if limitReads == 0 {
                let held = heldLimits
                heldLimits = []
                held.forEach(merge)
            }
        }
        let reply = try await call("account/rateLimits/read")
        let buckets = reply["rateLimitsByLimitId"]?.object.flatMap { $0.isEmpty ? nil : $0 }
        let snapshots = buckets?.sorted { $0.key < $1.key }.map { UsageLimits.Limit($0.value, id: $0.key) }
        let value = UsageLimits(included: reply["ordinaryUsageAllowed"]?.bool,
                                limits: snapshots ?? reply["rateLimits"].map { [UsageLimits.Limit($0, id: nil)] } ?? [])
        limits = value
        send(.usageLimits(value))
        return value
    }

    private func call(_ method: String, _ params: JSON = [:]) async throws -> JSON {
        let server = try await ready().server
        do { return try await server.request(method, params) } catch { throw plain(error) }
    }

    // MARK: Sign-in

    public func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge {
        if let signInStart, signInStart.method == method { return try await signInStart.task.value }
        if let signInID { await cancelSignIn(signInID) }
        let task = Task { try await requestSignIn(method) }
        signInStart = (method, task)
        do { return try await task.value } catch {
            if signInStart?.task == task { signInStart = nil }
            throw error
        }
    }

    private func requestSignIn(_ method: SignInMethod) async throws -> SignInChallenge {
        let reply = try await call("account/login/start", ["type": method == .browser ? "chatgpt" : "chatgptDeviceCode"])
        guard let id = reply["loginId"]?.string else { throw ProviderError(.protocolMismatch, detail: "account/login/start") }
        do {
            let code = reply["userCode"]?.string
            if method == .deviceCode, code == nil { throw ProviderError(.protocolMismatch, detail: "account/login/start") }
            let url = try CodexInstallation.signInPage(reply[method == .browser ? "authUrl" : "verificationUrl"]?.string)
            // The result can arrive before this reply; then there is nothing left to track.
            if signInResults[id] == nil { signInID = id } else { signInStart = nil }
            return SignInChallenge(id: id, url: url, userCode: code)
        } catch {
            _ = try? await call("account/login/cancel", ["loginId": .string(id)])
            throw error
        }
    }

    public func waitForSignIn(_ id: String) async throws -> AccountState {
        try await withTaskCancellationHandler {
            if let result = signInResults[id] {
                if let error = result { throw error }
            } else {
                guard signInID == id, !Task.isCancelled else { throw ProviderError(.signInCancelled) }
                try await withCheckedThrowingContinuation { signInWaiters[id, default: []].append($0) }
            }
        } onCancel: {
            Task { await self.cancelSignIn(id) }
        }
        guard connection != .disconnected else { throw ProviderError(.cancelled) }
        return try await account()
    }

    public func cancelSignIn(_ id: String) async {
        guard signInID == id else { return }
        finishSignIn(id, ProviderError(.signInCancelled))
        if let link { _ = try? await link.server.request("account/login/cancel", ["loginId": .string(id)]) }
    }

    private func finishSignIn(_ id: String, _ error: ProviderError?) {
        guard signInResults[id] == nil else { return }
        signInResults[id] = .some(error)
        if signInID == id {
            signInID = nil
            signInStart = nil
        }
        for waiter in signInWaiters.removeValue(forKey: id) ?? [] {
            if let error { waiter.resume(throwing: error) } else { waiter.resume() }
        }
        send(.signInFinished(id: id, error: error))
        if error == nil { refreshAccount() }
    }

    // MARK: Generating

    public nonisolated func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error> {
        let (stream, output) = AsyncThrowingStream<GenerationEvent, any Error>.makeStream()
        let isNew = live.withLock { live in
            if live[request.id] != nil { return false }
            live[request.id] = false
            return true
        }
        guard isNew else {
            output.finish(throwing: ProviderError(.invalidRequest, detail: "A request with this id is already running."))
            return stream
        }
        output.onTermination = { [weak self] reason in
            if case .cancelled = reason { Task { await self?.cancel(request.id) } }
        }
        Task { await run(Job(request, output)) }
        return stream
    }

    public func cancel(_ id: GenerationRequest.ID) {
        live.withLock { if $0[id] != nil { $0[id] = true } }
        guard let job = jobs[id], !job.cancelling else { return }
        stop(job, ProviderError(.cancelled))
    }

    public func release(threadID: String) async {
        guard threads[threadID] != nil, !jobs.values.contains(where: { $0.threadID == threadID }) else { return }
        threads[threadID] = nil
        _ = try? await link?.server.request("thread/unsubscribe", ["threadId": .string(threadID)])
    }

    private func run(_ job: sending Job) async {
        let request = job.request
        jobs[request.id] = job
        do {
            try check(job)
            if let schema = request.outputSchema, !Self.isObject(schema) {
                throw ProviderError(.invalidRequest, detail: "The output schema is not a JSON object in UTF-8.")
            }
            let link = try await ready()
            try check(job)
            job.server = link.server
            // Asked again every time (2 ms): an account change must never turn into paid API use.
            if let error = Self.refusal(try await account()) { throw error }
            try check(job)
            let threadID = try await thread(for: request, link)
            try check(job)
            job.threadID = threadID
            job.model = request.model
            if let actual = threads[threadID]?.model, actual != request.model, request.threadID == nil {
                job.model = actual
                job.output.yield(.modelRerouted(from: request.model, to: actual, reason: nil))
            }
            job.output.yield(.started(threadID: threadID, model: job.model))
            job.sent = true
            let reply = try await link.server.request("turn/start", turn(request, threadID))
            guard !job.closed else { return }
            guard let turnID = reply["turn"]?["id"]?.string else { throw ProviderError(.protocolMismatch, detail: "turn/start") }
            job.turnID = turnID
            job.confirmed = true
            if job.cancelling { interrupt(job) }
            let early = job.early
            job.early = []
            for event in early { apply(event.method, event.params, to: job) }
        } catch {
            let error = plain(error)
            guard job.sent, !job.closed, error.kind == .timedOut || error.kind == .protocolMismatch else { return finish(job, throwing: error) }
            // A turn may be running unseen and using up quota. Its events, if any come, say which one to stop.
            if !job.cancelling { stop(job, error) }
            let early = job.early
            job.early = []
            for event in early { hold(event.method, event.params, for: job) }
        }
    }

    private static func refusal(_ account: AccountState) -> ProviderError? {
        switch account {
        case .signedIn: nil
        case .signedOut: ProviderError(.signedOut)
        case .unsupported(let type): ProviderError(.unsupportedAccount, detail: type)
        }
    }

    /// The bytes go into a UTF-8 line unchanged, but the parser also accepts UTF-16 and byte order marks, which would ruin that line.
    private static func isObject(_ schema: Data) -> Bool {
        schema.first { ![0x20, 0x09, 0x0A, 0x0D].contains($0) } == 0x7B && !schema.contains(0) && JSON(parsing: schema)?.object != nil
    }

    private func check(_ job: Job) throws {
        if job.closed || job.cancelling || live.withLock({ $0[job.request.id] != false }) { throw ProviderError(.cancelled) }
    }

    private func thread(for request: GenerationRequest, _ link: Link) async throws -> String {
        if let id = request.threadID {
            // A cancelled turn needs a moment to stop, or its process is replaced: at most `interruptGrace`.
            while let old = jobs.values.first(where: { $0.threadID == id }), old.cancelling {
                try await Task.sleep(for: .milliseconds(10))
                if live.withLock({ $0[request.id] != false }) { throw ProviderError(.cancelled) }
            }
            guard threads[id] != nil else { throw ProviderError(.threadUnavailable) }
            guard !jobs.values.contains(where: { $0.threadID == id }) else {
                throw ProviderError(.invalidRequest, "The previous request is still running.")
            }
            return id
        }
        return try await startThread(model: request.model, tier: request.tier, instructions: request.baseInstructions, link)
    }

    /// Without a model Codex takes its own default, which is enough for a thread that never gets a turn.
    private func startThread(model: String?, tier: String?, instructions: String, _ link: Link) async throws -> String {
        let servers = try await serverNames(link)
        let reply = try await link.server.request("thread/start", [
            "model": model.map(JSON.string) ?? nil, "modelProvider": "openai", "serviceTier": .string(tier ?? "default"),
            "cwd": .string(link.folder.path), "ephemeral": true, "approvalPolicy": "never", "sandbox": "read-only",
            "baseInstructions": .string(instructions),
            // Empty, not left out: otherwise `developer_instructions` from the user's own configuration would apply.
            "developerInstructions": "",
            "config": [
                "mcp_servers": .object(Dictionary(uniqueKeysWithValues: servers.map { ($0, ["enabled": false]) })),
                // Some models bring sub-agents and a question tool of their own, which the feature flags do not switch off.
                "agents": ["enabled": false], "tools": ["experimental_request_user_input": ["enabled": false]],
                "skills": ["include_instructions": false],
                "project_doc_max_bytes": 0, "web_search": "disabled", "model_reasoning_summary": "none",
                "include_environment_context": false, "include_permissions_instructions": false, "include_apps_instructions": false,
            ],
        ])
        let problems = Self.problems(in: reply, folder: link.folder)
        guard problems.isEmpty, let id = reply["thread"]?["id"]?.string else {
            // No setting switches off a personal AGENTS.md, so only the user can solve this.
            if problems == ["instruction sources"], let files = reply["instructionSources"]?.array?.compactMap(\.string), !files.isEmpty {
                throw ProviderError(.unsafeConfiguration, "Codex adds your personal instructions file to every request, which would change the models, "
                    + "so nothing was sent. Rename or move that file, then try again.", detail: files.joined(separator: ", "))
            }
            throw ProviderError(.unsafeConfiguration, detail: problems.joined(separator: ", "))
        }
        threads[id] = ThreadInfo(model: reply["model"]?.string ?? model ?? "")
        return id
    }

    /// The user's MCP servers can only be switched off by name. Reading the configuration does not start them.
    private func serverNames(_ link: Link) async throws -> Set<String> {
        do {
            let reply = try await link.server.request("config/read", ["includeLayers": false, "cwd": .string(link.folder.path)])
            if let config = reply["config"]?.object { return Set(config["mcp_servers"]?.object?.keys.map { $0 } ?? []) }
        } catch is RPCError {}
        var names: Set<String> = [], cursor: String?
        for _ in 0..<20 {
            let page = try await link.server.request("mcpServerStatus/list", ["detail": "toolsAndAuthOnly", "cursor": cursor.map(JSON.string) ?? nil])
            names.formUnion((page["data"]?.array ?? []).compactMap { $0["name"]?.string })
            cursor = page["nextCursor"]?.string
            if cursor == nil { break }
        }
        return names
    }

    /// The last gate before anything is sent: what Codex says is in force, not what was asked for.
    private static func problems(in reply: JSON, folder: URL) -> [String] {
        func path(_ url: URL) -> String { url.resolvingSymlinksInPath().standardizedFileURL.path }
        let checks: [(String, Bool)] = [
            ("thread id", reply["thread"]?["id"]?.string?.isEmpty == false),
            ("not ephemeral", reply["thread"]?["ephemeral"]?.bool == true),
            ("saved to disk", reply["thread"]?["path"] == nil),
            ("approval policy", reply["approvalPolicy"]?.string == "never"),
            ("sandbox", reply["sandbox"]?["type"]?.string == "readOnly" && reply["sandbox"]?["networkAccess"]?.bool != true),
            ("instruction sources", reply["instructionSources"]?.array?.isEmpty == true),
            ("model provider", reply["modelProvider"]?.string == "openai"),
            ("working folder", reply["cwd"]?.string.map { path(URL(filePath: $0)) == path(folder) } == true),
        ]
        return checks.filter { !$0.1 }.map(\.0)
    }

    private func turn(_ request: GenerationRequest, _ threadID: String) -> JSON {
        var params: [String: JSON] = [
            "threadId": .string(threadID), "model": .string(request.model), "effort": .string(request.effort), "summary": "none",
            "serviceTier": .string(request.tier ?? "default"), "approvalPolicy": "never",
            "sandboxPolicy": ["type": "readOnly", "networkAccess": false],
            "input": .array([["type": "text", "text": .string(request.input), "text_elements": []]]
                + request.pictures.map { ["type": "image", "url": .string("data:image/jpeg;base64," + $0.base64EncodedString())] }
                + request.sounds.map { ["type": "audio", "url": .string("data:audio/wav;base64," + $0.base64EncodedString())] }),
        ]
        if let schema = request.outputSchema { params["outputSchema"] = .raw(schema) }
        return .object(params)
    }

    // MARK: Events

    private func receive(_ event: AppServer.Incoming, from server: AppServer) async {
        guard case .notification(let method, let params) = event else {
            guard let old = link, old.server === server else {
                ended = ObjectIdentifier(server)
                return
            }
            lastLog = await server.recentLog
            guard link?.server === server else { return }
            if ContinuousClock.now - old.opened > .seconds(30) { attempts = 0 }
            drop(ProviderError(.connectionLost))
            reconnectLater()
            return
        }
        switch method {
        case "account/updated":
            // Sent once after every start, when nothing has changed.
            if params["reason"]?.string != "workspaceRoutingReady" { refreshAccount() }
        case "account/rateLimits/updated":
            guard let snapshot = params["rateLimits"] else { return }
            if limitReads > 0 { heldLimits.append(snapshot) } else { merge(snapshot) }
        case "account/login/completed":
            guard let id = params["loginId"]?.string ?? signInID else { return }
            finishSignIn(id, params["success"]?.bool == true ? nil : ProviderError(.signInFailed, detail: params["error"]?.string))
        default:
            if let threadID = params["threadId"]?.string, let speech = speeches.first(where: { $0.value.threadID == threadID }) {
                return hear(method, params, speech.key, speech.value)
            }
            guard let threadID = params["threadId"]?.string, let job = jobs.values.first(where: { $0.threadID == threadID && $0.sent }) else { return }
            if job.confirmed { apply(method, params, to: job) } else { hold(method, params, for: job) }
        }
    }

    /// Events can overtake the reply to `turn/start`, which carries the turn id they belong to.
    private func hold(_ method: String, _ params: JSON, for job: Job) {
        if job.cancelling, let id = params["turnId"]?.string ?? params["turn"]?["id"]?.string {
            job.turnID = id
            if method == "turn/completed" { finish(job) } else { interrupt(job) }
        } else {
            job.early.append((method, params))
        }
    }

    private func apply(_ method: String, _ params: JSON, to job: Job) {
        let turnID = params["turnId"]?.string ?? params["turn"]?["id"]?.string
        guard !job.closed, turnID == nil || turnID == job.turnID else { return }
        if job.cancelling {
            if method == "turn/completed" { finish(job) }
            if method == "thread/tokenUsage/updated" { _ = count(params, job) }
            return
        }
        let item = params["item"], itemID = params["itemId"]?.string ?? item?["id"]?.string ?? ""
        switch method {
        case "item/started":
            switch item?["type"]?.string {
            case "agentMessage":
                job.phases[itemID] = item?["phase"]?.string
                if itemID == job.itemID { job.stale = true }
            case "reasoning":
                if !job.thinking {
                    job.thinking = true
                    job.output.yield(.waiting(.thinking))
                }
            case "imageGeneration" where configuration.paints: job.output.yield(.waiting(.thinking))
            case let type? where Self.toolItems.contains(type):
                // Every tool is switched off, so this should not happen. If it does, nothing more may run.
                stop(job, ProviderError(.toolUse, detail: type))
            default: break
            }
        case "item/agentMessage/delta":
            if let delta = params["delta"]?.string, Self.rank(job.phases[itemID]) >= job.answer?.rank ?? 0 { write(delta, itemID, job) }
        case "item/completed":
            if configuration.paints, let item, item["type"]?.string == "imageGeneration" { return painted(item, job) }
            // Some tools are only reported once they are done.
            if let type = item?["type"]?.string, Self.toolItems.contains(type) { return stop(job, ProviderError(.toolUse, detail: type)) }
            guard let item, item["type"]?.string == "agentMessage", let text = item["text"]?.string else { return }
            complete(text, itemID, phase: item["phase"]?.string ?? job.phases[itemID], job)
        case "thread/tokenUsage/updated":
            if let usage = count(params, job) { job.output.yield(.usage(usage)) }
        case "model/rerouted":
            guard let to = params["toModel"]?.string else { return }
            job.output.yield(.modelRerouted(from: params["fromModel"]?.string ?? job.model, to: to, reason: params["reason"]?.string))
            job.model = to
        case "model/safetyBuffering/updated":
            if params["showBufferingUi"]?.bool == true { job.output.yield(.waiting(.safetyCheck)) }
        case "error":
            let error = failure(params["error"])
            if params["willRetry"]?.bool == true {
                // The service starts its answer again; what was half written will not be continued.
                if job.answer?.text != job.text { job.stale = true }
                job.output.yield(.waiting(.retrying(error.message)))
            } else {
                job.failure = error
                Task {
                    try? await Task.sleep(for: configuration.interruptGrace)
                    // The turn may still be running.
                    if !job.closed, !job.cancelling { stop(job, error) }
                }
            }
        case "turn/completed": end(params["turn"] ?? [:], job)
        default: break
        }
    }

    /// The picture comes with the event. Codex keeps another copy in its own folder, which is not needed: it may show somebody's face.
    private func painted(_ item: JSON, _ job: Job) {
        let path = item["savedPath"]?.string
        let data = item["result"]?.string.flatMap { $0.isEmpty ? nil : Data(base64Encoded: $0) } ?? path.flatMap { try? Data(contentsOf: URL(filePath: $0)) }
        if let path { Self.forget(path) }
        guard let data, !data.isEmpty else { job.failure = ProviderError(.declined, detail: "imageGeneration \(item["status"]?.string ?? "")"); return }
        job.output.yield(.picture(data))
    }
    /// Only the very file that was made just now, in the folder for such files, and that folder when nothing else is in it.
    static func forget(_ path: String) {
        let file = URL(filePath: path).standardizedFileURL, folder = file.deletingLastPathComponent()
        guard folder.deletingLastPathComponent().lastPathComponent == "generated_images", ["png", "jpg", "jpeg", "webp"].contains(file.pathExtension.lowercased()) else { return }
        try? FileManager.default.removeItem(at: file)
        if (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true { try? FileManager.default.removeItem(at: folder) }
    }

    /// Codex reports totals for the thread; the caller wants this request only.
    private func count(_ params: JSON, _ job: Job) -> TokenUsage? {
        guard let threadID = job.threadID, let total = params["tokenUsage"]?["total"].map(TokenUsage.init) else { return nil }
        job.usage = total - (threads[threadID]?.total ?? TokenUsage())
        return job.usage
    }

    private static let toolItems: Set<String> = [
        "commandExecution", "fileChange", "mcpToolCall", "dynamicToolCall", "collabAgentToolCall", "subAgentActivity", "webSearch", "imageView",
        "imageGeneration",
    ]

    /// Phases are not sent reliably. Commentary never counts; a marked final answer beats an unmarked message.
    private static func rank(_ phase: String?) -> Int {
        switch phase {
        case "commentary": -1
        case "partial_answer": 0
        case "final_answer": 2
        default: 1
        }
    }

    private func write(_ delta: String, _ itemID: String, _ job: Job) {
        if job.itemID != itemID || job.stale {
            if !job.text.isEmpty { job.output.yield(.textReset) }
            job.itemID = itemID
            job.text = ""
            job.stale = false
        }
        guard !delta.isEmpty else { return }
        job.text += delta
        job.output.yield(.delta(delta))
    }

    private func complete(_ text: String, _ itemID: String, phase: String?, _ job: Job) {
        let rank = Self.rank(phase)
        guard rank >= job.answer?.rank ?? 0 else {
            if itemID == job.itemID { job.stale = true }
            return
        }
        // Compared as bytes: a delta may end inside what Swift treats as one character.
        if job.itemID == itemID, !job.stale, text.utf8.starts(with: job.text.utf8) {
            write(String(decoding: text.utf8.dropFirst(job.text.utf8.count), as: UTF8.self), itemID, job)
        } else {
            job.stale = true
            write(text, itemID, job)
        }
        job.answer = (rank, text)
    }

    private func end(_ turn: JSON, _ job: Job) {
        let status = turn["status"]?.string
        if turn["error"] != nil || status == "failed" {
            return finish(job, throwing: turn["error"].map(failure) ?? job.failure ?? ProviderError(.other))
        }
        if status == "interrupted" { return finish(job, throwing: ProviderError(.interrupted)) }
        guard let answer = job.answer, !answer.text.isEmpty, let threadID = job.threadID else { return finish(job, throwing: ProviderError(.emptyAnswer)) }
        if job.text != answer.text {
            job.stale = true
            write(answer.text, "", job)
        }
        job.output.yield(.finalText(answer.text))
        job.output.yield(.finished(GenerationResult(text: answer.text, threadID: threadID, model: job.model, usage: job.usage)))
        finish(job)
    }

    /// Ends the caller's stream at once, then makes sure that Codex really stops.
    private func stop(_ job: Job, _ error: ProviderError) {
        job.cancelling = true
        job.output.finish(throwing: error)
        guard job.sent else { return }
        interrupt(job)
        Task {
            try? await Task.sleep(for: configuration.interruptGrace)
            job.overdue = !job.closed
            replaceIfStuck(job.server)
        }
    }

    /// The only way to stop a turn that ignores the interrupt is a new process. It waits for healthy answers on the same one, which would be lost.
    private func replaceIfStuck(_ server: AppServer?) {
        let same = jobs.values.filter { $0.server === server }
        if same.contains(where: \.overdue), same.allSatisfy(\.cancelling) { replace(server) }
    }

    private func interrupt(_ job: Job) {
        guard !job.interrupted, !job.closed, let threadID = job.threadID, let turnID = job.turnID, let server = job.server else { return }
        job.interrupted = true
        // Not awaited for success: only the final event counts, and the timer in `stop` covers everything else.
        Task { _ = try? await server.request("turn/interrupt", ["threadId": .string(threadID), "turnId": .string(turnID)]) }
    }

    private func replace(_ server: AppServer?) {
        guard let link, link.server === server else { return }
        drop(ProviderError(.connectionLost, "Codex had to be restarted. Try again."))
        let before = drops
        Task { if drops == before { try? await connect() } }
    }

    private func finish(_ job: Job, throwing error: ProviderError? = nil) {
        guard !job.closed else { return }
        job.closed = true
        jobs[job.request.id] = nil
        live.withLock { $0[job.request.id] = nil }
        if let id = job.threadID, let usage = job.usage, let total = threads[id]?.total { threads[id]?.total = total + usage }
        // Nobody learns of a new thread that ended early, so nobody else could let go of it and the pictures in it.
        if error != nil || job.cancelling, job.request.threadID == nil, let id = job.threadID, threads.removeValue(forKey: id) != nil, let server = job.server {
            Task { _ = try? await server.request("thread/unsubscribe", ["threadId": .string(id)]) }
        }
        if let error { job.output.finish(throwing: error) } else { job.output.finish() }
        replaceIfStuck(job.server)
    }

    // MARK: Speaking

    public nonisolated func speech(instructions: String) -> any SpeechSession {
        let (events, output) = AsyncStream<SpeechEvent>.makeStream()
        let id = UUID()
        // Known from here on, so that one opened after the app began to quit cannot start Codex again.
        live.withLock { $0[id] = false }
        return CodexSpeech(provider: self, id: id, instructions: instructions, events: events, output: output)
    }

    fileprivate func openSpeech(_ id: UUID, _ instructions: String, offer: String, _ output: AsyncStream<SpeechEvent>.Continuation) async throws -> String {
        guard speeches[id] == nil else { throw ProviderError(.invalidRequest, detail: "This conversation is already open.") }
        let speech = Speech(output)
        speeches[id] = speech
        do {
            try check(id)
            let link = try await ready()
            try check(id)
            speech.server = link.server
            // As for every generation: never anything but the ChatGPT plan.
            if let error = Self.refusal(try await account()) { throw error }
            try check(id)
            let threadID = try await startThread(model: nil, tier: nil, instructions: "Do nothing.", link)
            speech.threadID = threadID
            // Closed in the meantime, when nobody knew yet that there was a thread to let go of.
            do { try check(id) } catch { release(speech); throw error }
            speech.started = true
            do {
                _ = try await link.server.request("thread/realtime/start", [
                    "threadId": .string(threadID), "outputModality": "audio", "version": "v3", "transport": ["type": "webrtc", "sdp": .string(offer)],
                    // Nothing about the user or their other work goes along, and nothing that is said is handed to a model with tools.
                    "includeStartupContext": false, "clientManagedHandoffs": true, "prompt": .string(instructions),
                ])
            } catch let error as RPCError {
                let text = error.message.lowercased()
                throw error.code == -32601 || text.contains("unknown variant") || text.contains("experimentalapi") ? ProviderError(.unsupported, detail: error.message) : Self.spoken(error.message)
            }
            // Refused just after it was accepted: that reason, not "cancelled".
            if case .failure(let error)? = speech.answer { throw error }
            try check(id)
            let timer = Task {
                try await Task.sleep(for: configuration.requestTimeout)
                settle(speech, .failure(ProviderError(.timedOut, detail: "thread/realtime/sdp")))
            }
            defer { timer.cancel() }
            if let answer = speech.answer { return try answer.get() }
            return try await withCheckedThrowingContinuation { speech.waiter = $0 }
        } catch {
            finish(id, plain(error))
            throw plain(error)
        }
    }

    fileprivate func say(_ text: String, _ id: UUID) async throws {
        guard let speech = speeches[id], speech.answer != nil, let threadID = speech.threadID, let server = speech.server else { throw ProviderError(.connectionLost) }
        do { _ = try await server.request("thread/realtime/appendText", ["threadId": .string(threadID), "role": "user", "text": .string(text)]) } catch { throw plain(error) }
    }

    fileprivate func closeSpeech(_ id: UUID) {
        if speeches[id] == nil { live.withLock { $0[id] = nil } } else { finish(id, ProviderError(.cancelled)) }
    }

    /// Ends every call properly before the process goes, but does not wait long for it.
    private func hangUp() async {
        for id in speeches.keys { finish(id, ProviderError(.cancelled)) }
        guard !partings.isEmpty else { return }
        let (done, finished) = AsyncStream<Void>.makeStream(), all = Array(partings.values)
        Task { for parting in all { await parting.value }; finished.finish() }
        Task { try? await Task.sleep(for: .seconds(1)); finished.finish() }
        for await _ in done {}
    }

    private func check(_ id: UUID) throws {
        if speeches[id] == nil || live.withLock({ $0[id] != false }) { throw ProviderError(.cancelled) }
    }
    private func settle(_ speech: Speech, _ answer: Result<String, any Error>) {
        guard speech.answer == nil else { return }
        speech.answer = answer
        speech.waiter?.resume(with: answer)
        speech.waiter = nil
    }

    private func hear(_ method: String, _ params: JSON, _ id: UUID, _ speech: Speech) {
        switch method {
        case "thread/realtime/sdp": if let sdp = params["sdp"]?.string { settle(speech, .success(sdp)) }
        case "thread/realtime/transcript/delta":
            if params["role"]?.string == "assistant", let text = params["delta"]?.string { speech.output.yield(.heard(text)) }
        case "thread/realtime/transcript/done":
            if params["role"]?.string == "assistant", let text = params["text"]?.string { speech.output.yield(.said(text)) }
        case "thread/realtime/error": finish(id, Self.spoken(params["message"]?.string ?? ""))
        case "thread/realtime/closed":
            speech.started = false
            finish(id, params["reason"]?.string.map(Self.spoken) ?? ProviderError(.connectionLost))
        case "turn/started":
            // The voice wants the model behind it to do something. It only ever reads aloud, so that is stopped like a tool.
            if let turn = params["turn"]?["id"]?.string ?? params["turnId"]?.string, let server = speech.server, let threadID = speech.threadID {
                Task { _ = try? await server.request("turn/interrupt", ["threadId": .string(threadID), "turnId": .string(turn)]) }
            }
            finish(id, ProviderError(.toolUse, detail: "turn"))
        case "item/started", "item/completed":
            if let type = params["item"]?["type"]?.string, Self.toolItems.contains(type) { finish(id, ProviderError(.toolUse, detail: type)) }
        default: break
        }
    }

    /// Ends the conversation for the caller at once; Codex is told in the background.
    private func finish(_ id: UUID, _ error: ProviderError) {
        guard let speech = speeches.removeValue(forKey: id) else { return }
        live.withLock { $0[id] = nil }
        speech.output.yield(error.kind == .cancelled ? .closed : .failed(error))
        speech.output.finish()
        settle(speech, .failure(error))
        release(speech)
    }
    private func release(_ speech: Speech) {
        guard let threadID = speech.threadID, threads.removeValue(forKey: threadID) != nil, let server = speech.server else { return }
        let started = speech.started, parting = UUID()
        partings[parting] = Task {
            if started { _ = try? await server.request("thread/realtime/stop", ["threadId": .string(threadID)]) }
            _ = try? await server.request("thread/unsubscribe", ["threadId": .string(threadID)])
            partings[parting] = nil
        }
    }

    /// These problems come as a sentence without a code.
    private static func spoken(_ message: String) -> ProviderError {
        let text = message.lowercased()
        let isLimit = text.contains("quota") || text.contains("limit") && ["usage", "reached", "exceeded"].contains(where: text.contains) && !text.contains("rate")
        return ProviderError(isLimit ? .usageLimit : .other, detail: message)
    }

    // MARK: Errors and limits

    private func plain(_ error: any Error) -> ProviderError {
        switch error {
        case let error as ProviderError: error
        // Overload code documented for the App Server.
        case let error as RPCError where error.code == -32001: ProviderError(.busy, detail: error.message)
        case let error as RPCError: ProviderError(.invalidRequest, detail: error.message)
        case is CancellationError: ProviderError(.cancelled)
        default: ProviderError(.launchFailed, detail: error.localizedDescription)
        }
    }

    private func failure(_ error: JSON?) -> ProviderError {
        let info = error?["codexErrorInfo"], name = info?.string ?? info?.object?.keys.first
        let detail = [error?["message"]?.string, error?["additionalDetails"]?.string].compactMap { $0 }.joined(separator: " ")
        let status = info?.object?.values.first?["httpStatusCode"]?.int
        switch name {
        case "usageLimitExceeded", "sessionBudgetExceeded":
            let reset = limits?.nextReset
            let when = reset.map { date in
                Calendar.current.isDateInToday(date) ? " It resets at \(date.formatted(date: .omitted, time: .shortened))."
                    : " It resets on \(date.formatted(date: .abbreviated, time: .shortened))."
            }
            return ProviderError(.usageLimit, "You have reached your ChatGPT usage limit." + (when ?? ""), detail: detail, resetsAt: reset)
        case "apiKeySpendLimitExceeded", "projectSpendLimitExceeded", "organizationSpendLimitExceeded", "gatewaySpendLimitExceeded":
            return ProviderError(.usageLimit, "Your workspace has reached its spending limit.", detail: detail)
        case "rateLimitExceeded", "flexUnavailable", "serverOverloaded", "policyCapacityUnavailable", "internalServerError":
            return ProviderError(.busy, detail: detail)
        case "modelNotFound": return ProviderError(.modelUnavailable, detail: detail)
        case "contextWindowExceeded": return ProviderError(.tooLarge, detail: detail)
        case "cyberPolicy", "bioPolicy", "misalignmentPolicyViolation", "inferenceHookDenied": return ProviderError(.declined, detail: detail)
        case "unauthorized": return ProviderError(.signedOut, "Your ChatGPT sign-in has expired. Sign in again.", detail: detail)
        case "badRequest": return ProviderError(.invalidRequest, detail: detail)
        case "httpConnectionFailed", "responseStreamConnectionFailed", "responseStreamDisconnected", "responseTooManyFailedAttempts":
            return switch status {
            case 401: ProviderError(.signedOut, "Your ChatGPT sign-in has expired. Sign in again.", detail: detail)
            case let code? where code == 429 || code >= 500: ProviderError(.busy, detail: detail)
            case let code? where code >= 400: ProviderError(.other, detail: detail)
            default: ProviderError(.network, detail: detail)
            }
        default: return ProviderError(.other, detail: detail)
        }
    }

    /// Live updates are partial: a missing value means "not sent", never "cleared".
    private func merge(_ snapshot: JSON) {
        let new = UsageLimits.Limit(snapshot, id: nil)
        var value = limits ?? UsageLimits(included: nil, limits: [])
        if let i = value.limits.firstIndex(where: { $0.id == new.id }) {
            value.limits[i].name = new.name ?? value.limits[i].name
            value.limits[i].primary = new.primary ?? value.limits[i].primary
            value.limits[i].secondary = new.secondary ?? value.limits[i].secondary
            value.limits[i].reached = new.reached ?? value.limits[i].reached
            value.limits[i].hasCredits = new.hasCredits ?? value.limits[i].hasCredits
        } else {
            value.limits.append(new)
        }
        guard value != limits else { return }
        limits = value
        send(.usageLimits(value))
    }
}

/// Lets go of the conversation when nobody has it any more.
private final class CodexSpeech: SpeechSession {
    let events: AsyncStream<SpeechEvent>
    private let provider: CodexProvider, id: UUID, instructions: String, output: AsyncStream<SpeechEvent>.Continuation

    init(provider: CodexProvider, id: UUID, instructions: String, events: AsyncStream<SpeechEvent>, output: AsyncStream<SpeechEvent>.Continuation) {
        (self.provider, self.id, self.instructions, self.events, self.output) = (provider, id, instructions, events, output)
    }
    deinit { Task { [provider, id] in await provider.closeSpeech(id) } }

    func open(_ offer: String) async throws -> String { try await provider.openSpeech(id, instructions, offer: offer, output) }
    func send(_ text: String) async throws { try await provider.say(text, id) }
    func close() async {
        await provider.closeSpeech(id)
        output.finish()
    }
}

// MARK: Reading server values

extension ProviderModel {
    init?(_ json: JSON) {
        guard let id = json["model"]?.string ?? json["id"]?.string, json["hidden"]?.bool != true else { return nil }
        self.id = id
        name = json["displayName"]?.string ?? id
        summary = json["description"]?.string ?? ""
        efforts = (json["supportedReasoningEfforts"]?.array ?? []).compactMap { option in
            option["reasoningEffort"]?.string.map { Option(id: $0, name: $0.prefix(1).uppercased() + $0.dropFirst(), summary: option["description"]?.string ?? "") }
        }
        defaultEffort = json["defaultReasoningEffort"]?.string ?? efforts.first?.id ?? "medium"
        tiers = (json["serviceTiers"]?.array ?? []).compactMap { tier in
            tier["id"]?.string.map { Option(id: $0, name: tier["name"]?.string ?? $0, summary: tier["description"]?.string ?? "") }
        }
        isDefault = json["isDefault"]?.bool ?? false
        hears = (json["inputModalities"]?.array ?? []).contains { $0.string == "audio" }
    }
}

extension UsageLimits.Limit {
    init(_ json: JSON, id: String?) {
        self.id = json["limitId"]?.string ?? id ?? "codex"
        name = json["limitName"]?.string
        primary = json["primary"].flatMap(UsageLimits.Window.init)
        secondary = json["secondary"].flatMap(UsageLimits.Window.init)
        reached = json["rateLimitReachedType"]?.string
        hasCredits = json["credits"]?["hasCredits"]?.bool
    }
}

extension UsageLimits.Window {
    init?(_ json: JSON) {
        guard let used = json["usedPercent"]?.double else { return nil }
        usedPercent = used
        duration = json["windowDurationMins"]?.double.map { $0 * 60 }
        resetsAt = json["resetsAt"]?.double.map(Date.init(timeIntervalSince1970:))
    }
}

extension TokenUsage {
    init(_ json: JSON) {
        func count(_ key: String) -> Int { json[key]?.int ?? 0 }
        self.init(total: count("totalTokens"), input: count("inputTokens"), cachedInput: count("cachedInputTokens"),
                  output: count("outputTokens"), reasoning: count("reasoningOutputTokens"))
    }

    static func - (a: Self, b: Self) -> Self {
        Self(total: a.total - b.total, input: a.input - b.input, cachedInput: a.cachedInput - b.cachedInput, output: a.output - b.output,
             reasoning: a.reasoning - b.reasoning)
    }
    static func + (a: Self, b: Self) -> Self {
        Self(total: a.total + b.total, input: a.input + b.input, cachedInput: a.cachedInput + b.cachedInput, output: a.output + b.output,
             reasoning: a.reasoning + b.reasoning)
    }
}

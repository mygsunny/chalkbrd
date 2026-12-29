import Foundation
import Synchronization

struct RPCError: Error, Equatable {
    var code: Int
    var message: String
}

/// One `codex app-server` process: one JSON message per line, like JSON-RPC but without the `jsonrpc` field.
actor AppServer {
    enum Incoming: Sendable {
        case notification(method: String, params: JSON)
        /// Last event. The process has ended or is unusable.
        case closed
    }
    private enum Raw: Sendable { case line(Data), log(Data), endOfOutput, endOfLog, exited }

    nonisolated let incoming: AsyncStream<Incoming>
    private let outgoing: AsyncStream<Incoming>.Continuation
    private let rawEvents: AsyncStream<Raw>.Continuation
    private let process = Process()
    private let input: FileHandle
    /// Writing can block when the child is slow to read, so it never runs on the actor.
    private let writer = DispatchQueue(label: "ProviderKit.AppServer.writer")
    private let requestTimeout: Duration
    private var nextID = 0
    private var pending: [Int: CheckedContinuation<JSON, any Error>] = [:]
    private var closed = false
    private var ending: Task<Void, Never>?
    private var log = Data()
    private var outputEnded = false, logEnded = false

    private static let logLimit = 65_536
    private static let lineLimit = 64 << 20

    init(executable: URL, arguments: [String], environment: [String: String], folder: URL, requestTimeout: Duration) throws {
        (incoming, outgoing) = AsyncStream.makeStream()
        self.requestTimeout = requestTimeout
        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        input = stdin.fileHandleForWriting
        // A write to a process that has just died must be an error, not a signal that ends the app.
        _ = fcntl(input.fileDescriptor, F_SETNOSIGPIPE, 1)
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = folder
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr

        let (raw, rawOut) = AsyncStream<Raw>.makeStream()
        rawEvents = rawOut
        let buffer = Mutex(Data())
        stdout.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                rawOut.yield(.endOfOutput)
                return
            }
            buffer.withLock { partial in
                // Only whole lines are decoded, so a character split over two reads survives.
                var rest = chunk[...]
                while let end = rest.firstIndex(of: 0x0A) {
                    rawOut.yield(.line(partial + rest[..<end]))
                    partial = Data()
                    rest = rest[(end + 1)...]
                }
                partial.append(rest)
                if partial.count > Self.lineLimit {
                    handle.readabilityHandler = nil
                    rawOut.yield(.endOfOutput)
                }
            }
        }
        stderr.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                rawOut.yield(.endOfLog)
            } else { rawOut.yield(.log(chunk)) }
        }
        process.terminationHandler = { _ in rawOut.yield(.exited) }
        do { try process.run() } catch {
            stdout.fileHandleForReading.readabilityHandler = nil
            stderr.fileHandleForReading.readabilityHandler = nil
            throw ProviderError(.launchFailed, detail: error.localizedDescription)
        }
        Task { [weak self] in
            for await event in raw { await self?.accept(event) }
        }
    }

    func request(_ method: String, _ params: JSON = [:]) async throws -> JSON {
        guard !closed else { throw ProviderError(.connectionLost) }
        nextID += 1
        let id = nextID
        let timer = Task {
            try await Task.sleep(for: requestTimeout)
            // Only this request fails; a late reply finds no entry and is ignored.
            pending.removeValue(forKey: id)?.resume(throwing: ProviderError(.timedOut, detail: method))
        }
        defer { timer.cancel() }
        return try await withCheckedThrowingContinuation { reply in
            pending[id] = reply
            send(["id": .number(Double(id)), "method": .string(method), "params": params])
        }
    }

    func notify(_ method: String) { send(["method": .string(method)]) }

    var recentLog: String { redact(String(decoding: log, as: UTF8.self)) }

    /// Gives Codex a moment to finish writing its files, then insists. Returns at once; `ended` waits for the process.
    func close() {
        guard ending == nil else { return }
        markClosed()
        let input = input
        writer.async { try? input.close() }
        let process = process
        ending = Task {
            for (wait, signal) in [(Duration.seconds(2), SIGTERM), (.seconds(1), SIGKILL), (.milliseconds(500), nil)] {
                for _ in 0..<20 where process.isRunning { try? await Task.sleep(for: wait / 20) }
                guard process.isRunning else { return }
                if let signal { kill(process.processIdentifier, signal) }
            }
        }
    }

    /// Closes, and returns when the process is gone: after 3.5 seconds at most.
    func ended() async {
        close()
        await ending?.value
    }

    private func send(_ message: JSON) {
        let data = message.line + [0x0A], input = input
        // A failed write means the process is gone, which is reported when its output ends.
        writer.async { try? input.write(contentsOf: data) }
    }

    private func accept(_ event: Raw) {
        switch event {
        case .line(let data): if !closed { receive(data) }
        case .log(let data):
            log.append(data)
            if log.count > Self.logLimit {
                // Cut at a line: the rest of a token without its beginning would not be recognised and removed.
                let rest = log.suffix(Self.logLimit)
                log = rest.firstIndex(of: 0x0A).map { Data(rest[($0 + 1)...]) } ?? Data()
            }
        case .endOfOutput:
            outputEnded = true
            if logEnded, !closed { close() }
            // The log says why it stopped, but it comes through another pipe and can be later. A grandchild may keep that one open.
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                if !closed { close() }
            }
        case .endOfLog:
            logEnded = true
            if outputEnded, !closed { close() }
        case .exited:
            // The last lines may still be in the pipe; a surviving grandchild can also keep it open for ever.
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                if !closed { close() }
                rawEvents.finish()
            }
        }
    }

    private func receive(_ data: Data) {
        guard let message = JSON(parsing: data) else { return }
        if let method = message["method"]?.string {
            if let id = message["id"] { decline(method, id: id) } else {
                outgoing.yield(.notification(method: method, params: message["params"] ?? [:]))
            }
        } else if let id = message["id"]?.int, let reply = pending.removeValue(forKey: id) {
            if let error = message["error"] {
                reply.resume(throwing: RPCError(code: error["code"]?.int ?? 0, message: error["message"]?.string ?? ""))
            } else {
                reply.resume(returning: message["result"] ?? .null)
            }
        }
    }

    /// Codex may ask for approvals, input or tools. The answer is always no, but it must be given or the turn would hang.
    private func decline(_ method: String, id: JSON) {
        let result: JSON? = switch method {
        case "item/commandExecution/requestApproval", "item/fileChange/requestApproval": ["decision": "decline"]
        case "execCommandApproval", "applyPatchApproval": ["decision": "abort"]
        case "mcpServer/elicitation/request": ["action": "decline", "content": nil, "_meta": nil]
        default: nil
        }
        if let result { send(["id": id, "result": result]) } else {
            send(["id": id, "error": ["code": -32601, "message": "Not supported by this client."]])
        }
    }

    private func markClosed() {
        guard !closed else { return }
        closed = true
        for reply in pending.values { reply.resume(throwing: ProviderError(.connectionLost)) }
        pending = [:]
        outgoing.yield(.closed)
        outgoing.finish()
    }
}

import Foundation
import Testing
@testable import ProviderKit

/// A provider connected to the scripted `Fixtures/codex`, and a view of everything that process received.
struct Fake {
    let provider: CodexProvider
    let log: URL

    static let executable = Bundle.module.url(forResource: "codex", withExtension: nil, subdirectory: "Fixtures")!
    static let answer = #"{"parts":["é","two"]}"#

    init(_ flags: String..., configure: (inout CodexConfiguration) -> Void = { _ in }) {
        log = FileManager.default.temporaryDirectory.appending(path: "fake-codex-\(UUID().uuidString).log")
        var c = CodexConfiguration()
        c.executableOverride = Self.executable
        c.environment = ["PATH": "/usr/bin:/bin", "HOME": NSTemporaryDirectory(), "FAKE": flags.joined(separator: ","), "FAKE_LOG": log.path,
                         "OPENAI_API_KEY": "x", "CODEX_API_KEY": "x", "CODEX_ACCESS_TOKEN": "x", "OPENAI_BASE_URL": "x"]
        c.restartDelays = [.milliseconds(50), .milliseconds(50)]
        configure(&c)
        provider = CodexProvider(c)
    }

    func entries(_ kind: String) -> [JSON] {
        let lines = (try? Data(contentsOf: log))?.split(separator: 0x0A) ?? []
        return lines.compactMap { JSON(parsing: Data($0)) }.filter { $0["kind"]?.string == kind }
    }
    func calls(_ method: String) -> [JSON] { entries("call").compactMap { $0["value"] }.filter { $0["method"]?.string == method } }
    var starts: Int { entries("start").count }

    static func request(_ text: String, thread: String? = nil) -> GenerationRequest {
        GenerationRequest(baseInstructions: "Build things.\n\"Quoted\"", input: text, model: "m-large", effort: "low", threadID: thread)
    }
    func run(_ text: String, thread: String? = nil) async throws -> [GenerationEvent] {
        try await collect(provider.generate(Self.request(text, thread: thread)))
    }
    func error(_ text: String) async -> ProviderError? {
        do { _ = try await run(text); return nil } catch { return error as? ProviderError }
    }
}

func collect(_ stream: AsyncThrowingStream<GenerationEvent, any Error>) async throws -> [GenerationEvent] {
    var all: [GenerationEvent] = []
    for try await event in stream { all.append(event) }
    return all
}

extension [GenerationEvent] {
    /// What a caller that follows the rules ends up with.
    var joined: String {
        reduce(into: "") { text, event in
            switch event {
            case .delta(let d): text += d
            case .textReset: text = ""
            default: break
            }
        }
    }
    var final: String? { compactMap { if case .finalText(let t) = $0 { t } else { nil } }.last }
    var result: GenerationResult? { if case .finished(let r)? = last { r } else { nil } }
}

func eventually(_ what: Comment, within limit: Duration = .seconds(8), _ condition: () async -> Bool) async {
    let end = ContinuousClock.now + limit
    while ContinuousClock.now < end {
        if await condition() { return }
        try? await Task.sleep(for: .milliseconds(20))
    }
    Issue.record(what)
}

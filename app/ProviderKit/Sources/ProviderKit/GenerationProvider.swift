import Foundation

/// An AI backend that turns text into schema-constrained JSON. It is transport only: prompts, schemas and the
/// meaning of the answer belong to the caller.
public protocol GenerationProvider: Sendable {
    var displayName: String { get }
    /// What the app must tell the user before it offers signing out. This package never signs out by itself.
    var signOutWarning: String? { get }

    func connect() async throws
    func state() async -> ConnectionState
    /// Connection, account, sign-in and usage changes. Each call returns an independent stream that starts with the current state.
    func updates() async -> AsyncStream<ProviderUpdate>

    func account() async throws -> AccountState
    func models() async throws -> [ProviderModel]
    func usageLimits() async throws -> UsageLimits

    /// Returns the page for the app to open; the host has been checked. Asking again while one is open returns the same page.
    func startSignIn(_ method: SignInMethod) async throws -> SignInChallenge
    /// Returns when the user has finished in the browser; throws if it failed or was cancelled.
    func waitForSignIn(_ id: String) async throws -> AccountState
    func cancelSignIn(_ id: String) async

    /// Ending the iteration, or cancelling the task that iterates, cancels the generation.
    func generate(_ request: GenerationRequest) -> AsyncThrowingStream<GenerationEvent, any Error>
    func cancel(_ id: GenerationRequest.ID) async
    /// Forgets a thread that will not be continued.
    func release(threadID: String) async

    func restart() async throws
    func shutdown() async
    /// Recent backend log lines with email addresses and tokens removed, for a "Details" view.
    func diagnostics() async -> String
}

public struct GenerationRequest: Sendable, Identifiable {
    public let id: UUID
    /// Replaces the backend's own persona. Fixed when a thread starts, so it is ignored when `threadID` is set.
    public var baseInstructions: String
    public var input: String
    /// JPEG pictures the request is about. They travel inside the request, so no file is written.
    public var pictures: [Data] = []
    /// WAV recordings to be listened to, for a model that can (`ProviderModel.hears`).
    public var sounds: [Data] = []
    /// A JSON Schema, sent byte for byte: the order of its properties decides the order in which the answer is written.
    public var outputSchema: Data?
    public var model: String
    public var effort: String
    /// A tier id of the model; nil means standard speed, never the user's own Codex default (which may use quota faster).
    public var tier: String?
    /// A thread from an earlier `GenerationResult`. Threads live only as long as the backend process.
    public var threadID: String?

    public init(id: UUID = UUID(), baseInstructions: String, input: String, outputSchema: Data? = nil, model: String, effort: String,
                tier: String? = nil, threadID: String? = nil, pictures: [Data] = [], sounds: [Data] = []) {
        self.id = id
        self.pictures = pictures
        self.sounds = sounds
        self.baseInstructions = baseInstructions
        self.input = input
        self.outputSchema = outputSchema
        self.model = model
        self.effort = effort
        self.tier = tier
        self.threadID = threadID
    }
}

public enum GenerationEvent: Sendable, Equatable {
    case started(threadID: String, model: String)
    case delta(String)
    /// The answer is being written again from the start (after a reconnect, or as a new message). Text received so far is void:
    /// reset the JSON parser, and match repeated parts by id.
    case textReset
    /// The complete answer. Always equal to the deltas joined since the last `textReset`.
    case finalText(String)
    /// A painted picture, as PNG. Only from a provider that paints.
    case picture(Data)
    case usage(TokenUsage)
    case modelRerouted(from: String, to: String, reason: String?)
    case waiting(WaitReason)
    case finished(GenerationResult)
}

public enum WaitReason: Sendable, Equatable {
    case thinking
    /// The connection to the service broke and the backend is trying again; the generation is still running.
    case retrying(String)
    case safetyCheck
}

public struct TokenUsage: Sendable, Equatable {
    public var total = 0, input = 0, cachedInput = 0, output = 0, reasoning = 0
    public init(total: Int = 0, input: Int = 0, cachedInput: Int = 0, output: Int = 0, reasoning: Int = 0) {
        self.total = total
        self.input = input
        self.cachedInput = cachedInput
        self.output = output
        self.reasoning = reasoning
    }
}

public struct GenerationResult: Sendable, Equatable {
    public var text: String
    public var threadID: String
    /// The model that answered, which can differ from the one requested.
    public var model: String
    /// For this request only, not the whole thread.
    public var usage: TokenUsage?
}

public enum ConnectionState: Sendable, Equatable {
    case disconnected
    case connecting
    case connected(version: String)
    case reconnecting(attempt: Int)
    case failed(ProviderError)
}

public enum AccountState: Sendable, Equatable {
    case signedOut
    case signedIn(plan: String?)
    /// Signed in, but in a way that would bill an API account, so generating is refused.
    case unsupported(type: String)
}

public enum ProviderUpdate: Sendable, Equatable {
    case connection(ConnectionState)
    case account(AccountState)
    case usageLimits(UsageLimits)
    case signInFinished(id: String, error: ProviderError?)
}

public struct ProviderModel: Sendable, Equatable, Identifiable {
    public struct Option: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var summary: String
    }
    /// The value for `GenerationRequest.model`.
    public var id: String
    public var name: String
    public var summary: String
    public var efforts: [Option]
    public var defaultEffort: String
    /// Optional faster tiers; standard speed is nil.
    public var tiers: [Option]
    public var isDefault: Bool
    /// It takes recordings beside words and pictures.
    public var hears = false
}

public struct UsageLimits: Sendable, Equatable {
    public struct Window: Sendable, Equatable {
        public var usedPercent: Double
        public var duration: TimeInterval?
        public var resetsAt: Date?
    }
    public struct Limit: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String?
        public var primary: Window?
        public var secondary: Window?
        public var reached: String?
        /// The account has bought credits, which the service can use once the included usage is spent.
        public var hasCredits: Bool?
    }
    /// nil when the service did not say; do not infer it from percentages.
    public var included: Bool?
    public var limits: [Limit]

    /// When the used-up limit opens again, if known. Other limits can belong to another model, so with several of them used up and the main
    /// one not, nobody can tell which one counts.
    public var nextReset: Date? {
        let used = limits.compactMap { limit in
            let windows = [limit.primary, limit.secondary].compactMap { $0 }.filter { $0.usedPercent >= 100 && $0.resetsAt ?? .distantFuture > .now }
            return windows.isEmpty ? nil : (id: limit.id, resets: windows.compactMap(\.resetsAt).max())
        }
        return (used.first { $0.id == "codex" } ?? (used.count == 1 ? used[0] : nil))?.resets
    }
}

public enum SignInMethod: Sendable { case browser, deviceCode }

public struct SignInChallenge: Sendable, Equatable, Identifiable {
    public var id: String
    public var url: URL
    /// Set for `.deviceCode`: the user types it on the page.
    public var userCode: String?
}

public struct ProviderError: LocalizedError, Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case notInstalled, launchFailed, connectionLost, timedOut, protocolMismatch, unsafeConfiguration
        case signedOut, unsupportedAccount, signInFailed, signInCancelled, untrustedSignInPage
        case usageLimit, busy, network, modelUnavailable, tooLarge, declined, invalidRequest, threadUnavailable
        case cancelled, interrupted, emptyAnswer, toolUse, unsupported, other
    }
    public var kind: Kind
    /// Plain language, ready to show.
    public var message: String
    /// The backend's own words, redacted.
    public var detail: String?
    public var resetsAt: Date?

    public init(_ kind: Kind, _ message: String? = nil, detail: String? = nil, resetsAt: Date? = nil) {
        self.kind = kind
        self.message = message ?? Self.text(kind)
        self.detail = detail.map(redact)
        self.resetsAt = resetsAt
    }

    public var errorDescription: String? { message }

    private static func text(_ kind: Kind) -> String {
        switch kind {
        case .notInstalled: "Codex is not installed, or chalkbrd cannot find it."
        case .launchFailed: "Codex could not be started."
        case .connectionLost: "Codex stopped unexpectedly. Try again."
        case .timedOut: "Codex did not answer in time. Try again."
        case .protocolMismatch: "This version of Codex answered in a way chalkbrd does not understand."
        case .unsafeConfiguration: "Codex did not confirm the safe, read-only mode, so nothing was sent."
        case .signedOut: "Sign in with ChatGPT to draw."
        case .unsupportedAccount: "Codex is signed in with an API key or cloud account, which is billed per use. Sign in with ChatGPT instead."
        case .signInFailed: "Signing in did not finish. Try again."
        case .signInCancelled: "Signing in was cancelled."
        case .untrustedSignInPage: "Codex returned a sign-in page that is not from OpenAI, so it was not opened."
        case .usageLimit: "You have reached your ChatGPT usage limit."
        case .busy: "The AI service is busy. Try again in a moment."
        case .network: "The connection to the AI service was lost. Check your internet connection and try again."
        case .modelUnavailable: "The selected model is not available on your account."
        case .tooLarge: "This request is too large. Start a new page and try again."
        case .declined: "The AI service declined this request."
        case .invalidRequest: "The AI service did not accept this request."
        case .threadUnavailable: "The earlier conversation is no longer available."
        case .cancelled: "Cancelled."
        case .interrupted: "The AI service stopped before it finished."
        case .emptyAnswer: "The AI service returned no answer. Try again."
        case .toolUse: "Codex tried to use a tool, which chalkbrd does not allow, so the request was stopped."
        case .unsupported: "This version of Codex cannot do that yet."
        case .other: "The AI service reported a problem. Try again."
        }
    }
}

func redact(_ text: String) -> String {
    // The lookbehind and the possessive quantifier keep this linear; a plain pattern needs minutes for one long line of a log.
    let patterns = [
        (#"(?i)(?<![\w.+-])(?:[\w.+-]|%2B)++(?:@|%40)[\w-]+(\.[\w-]+)+"#, "<email>"),
        (#"eyJ[\w\-]{8,}(\.[\w\-]+)*"#, "<token>"),
        (#"\b(sk|sess|rt|ac)[-_][\w\-.]{8,}"#, "<token>"),
        (#"\brt\.\d+\.[\w\-.]+"#, "<token>"),
        (#"(?i)bearer\s+[^\s"]+"#, "Bearer <token>"),
        // By name, as `name=value`, `name: value`, JSON or a Rust debug print, also when quoted once more.
        (#"(?i)((?:(?:access|refresh|id|session|auth)[_-]?token|api[_-]?key|client[_-]?secret|code[_-]?verifier)\\*["']?\s*(?:=|:|%3D)\s*(?:Some\()?\\*["']?)[^\s"'&,;)}\\]+"#, "$1<token>"),
        // `code` and `state` are ordinary words too: only in an address, or when the value looks made up by a machine.
        (#"(?i)((?:[?&]|%3F|%26)(?:code|state|login_hint)(?:=|%3D))[^\s"'&]+"#, "$1<token>"),
        (#"(?i)(\b(?:code|state)\\*["']?\s*[=:]\s*\\*["']?)(?=[\w\-.~+/%]*\d)[\w\-.~+/%]{16,}"#, "$1<token>"),
    ]
    return patterns.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1, options: .regularExpression) }
}

import Foundation
import Observation
import ProviderKit

/// What the app knows about the AI connection: never more than the account type, the models and the plan usage.
@Observable final class Account {
    enum Readiness: Equatable { case connecting, ready, notInstalled, signedOut, unsupported, failed(String) }

    @ObservationIgnored let provider: any GenerationProvider
    private(set) var connection = ConnectionState.disconnected
    private(set) var state: AccountState?
    private(set) var models: [ProviderModel] = []
    private(set) var limits: UsageLimits?
    private(set) var challenge: SignInChallenge?
    private(set) var signInProblem: String?
    /// Why the account could not be read although Codex is running.
    private var accountProblem: String?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var stopped = false

    /// The key of their own is used, not the sign-in.
    private(set) var usesKey = false
    /// What OpenAI said to the key last.
    private(set) var keyProblem: String?
    private(set) var isCheckingKey = false
    @ObservationIgnored private let vault: (any KeyVault)?
    private(set) var hasKey: Bool

    init(provider: any GenerationProvider, vault: (any KeyVault)? = nil) {
        (self.provider, self.vault) = (provider, vault)
        usesKey = (provider as? SwitchingProvider)?.usesKey == true
        hasKey = vault?.read() != nil
    }
    /// Whether the app can be used with a key at all.
    var takesKey: Bool { vault != nil && provider is SwitchingProvider }
    func use(key: Bool) {
        guard key != usesKey, let both = provider as? SwitchingProvider else { return }
        usesKey = key
        (state, models, limits, accountProblem, keyProblem, connection) = (nil, [], nil, nil, nil, .connecting)
        both.use(key: key)
        reconnect()
    }
    /// Kept in the Keychain and asked about at OpenAI at once. Nil takes it away.
    func keep(key: String?) {
        let key = key.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        guard vault?.write(key) == true else { keyProblem = "The Keychain of this Mac did not take the key."; return }
        (hasKey, keyProblem) = (key != nil, nil)
        guard usesKey else { return }
        (state, models) = (nil, [])
        reconnect()
    }

    var readiness: Readiness {
        switch connection {
        case .failed(let error): return error.kind == .notInstalled ? .notInstalled : .failed(error.message)
        case .disconnected, .connecting, .reconnecting: return .connecting
        case .connected:
            switch state {
            case nil: return accountProblem.map(Readiness.failed) ?? .connecting
            case .signedIn: return .ready
            case .signedOut: return .signedOut
            case .unsupported: return .unsupported
            }
        }
    }

    var title: String {
        if usesKey {
            return switch readiness { case .connecting: "Asking OpenAI…"; case .ready: "Connected with your OpenAI API key"; case .signedOut, .notInstalled: hasKey ? "This API key does not work" : "No API key yet"; case .unsupported: "This API key may not do that"; case .failed: "OpenAI is not available" }
        }
        return switch readiness {
        case .connecting: "Connecting to Codex…"
        case .ready: if case .signedIn(let plan?) = state { "Connected with ChatGPT \(plan == "prolite" ? "Pro Lite" : plan.capitalized)" } else { "Connected with ChatGPT" }
        case .notInstalled: "Codex is not installed"
        case .signedOut: "Not signed in"
        case .unsupported: "Signed in with an API key"
        case .failed: "Codex is not available"
        }
    }
    var detail: String {
        if usesKey {
            return switch readiness {
            case .connecting: "This takes a moment."
            case .ready: "OpenAI bills what is drawn to your API account, apart from your ChatGPT plan."
            case .failed(let message): message
            default: keyProblem ?? (hasKey ? "OpenAI did not accept it. Check it, or enter another one." : "Enter your OpenAI API key in Settings, or draw with your ChatGPT sign-in.")
            }
        }
        return switch readiness {
        case .connecting: "This takes a moment."
        case .ready: "Pages are drawn with your ChatGPT plan, never with a paid API key."
            + (limits?.limits.contains { $0.hasCredits == true } == true ? " When its usage is spent, ChatGPT may use the credits you have bought." : "")
        case .notInstalled: "chalkbrd uses Codex, which comes with the ChatGPT app for Mac. Install it, then check again."
        case .signedOut: "Sign in with ChatGPT to draw. You sign in on OpenAI's page in your browser."
        case .unsupported: ProviderError(.unsupportedAccount).message
        case .failed(let message): message
        }
    }

    /// ChatGPT says that the plan's included usage is spent, and there are bought credits, which then pay. Never guessed from percentages.
    var isOnCredits: Bool { limits?.included == false && limits?.limits.contains { $0.hasCredits == true } == true }

    /// Connects at launch, so that the first request does not have to wait for it.
    func start() {
        Task {
            for await update in await provider.updates() { apply(update) }
        }
        reconnect()
    }
    func reconnect() {
        Task {
            guard !stopped else { return }
            do { try await provider.restart() } catch let error as ProviderError { connection = .failed(error) } catch {}
        }
    }
    /// Nothing may ask Codex for anything afterwards, because that would start it again.
    func stop() async {
        stopped = true
        loading?.cancel()
        await provider.shutdown()
    }

    private func apply(_ update: ProviderUpdate) {
        switch update {
        case .connection(let new):
            connection = new
            if case .connected = new { load() }
        case .account(let new):
            let changed = new != state
            state = new
            if changed, case .signedIn = new { load() }
        case .usageLimits(let new): limits = new
        case .signInFinished: break
        }
    }
    private func load() {
        loading?.cancel()
        guard !stopped else { return }
        accountProblem = nil
        loading = Task {
            // Ends at the first error: if Codex has just stopped, the next call would start it at once, again and again.
            do {
                state = try await read(provider.account)
                models = try await read(provider.models)
                if case .signedIn = state { limits = try await read(provider.usageLimits) }
            } catch {
                // A lost connection is reported, and tried again, by the provider.
                guard !Task.isCancelled, state == nil, (error as? ProviderError)?.kind != .connectionLost else { return }
                if usesKey, (error as? ProviderError)?.kind == .signedOut { state = .signedOut; keyProblem = error.localizedDescription } else { accountProblem = error.localizedDescription }
            }
        }
    }
    /// For what the app reads by itself. Only a request from the user may bring a lost connection back before the provider does.
    private func read<T: Sendable>(_ call: () async throws -> T) async throws -> T {
        guard case .connected = await provider.state() else { throw ProviderError(.connectionLost) }
        let value = try await call()
        try Task.checkCancellation()
        return value
    }
    /// The models, once they are known: a request right after launch waits for the list instead of guessing.
    func currentModels() async throws -> [ProviderModel] {
        // Learning the account starts loading again and cancels the first attempt, so the newest one counts.
        while models.isEmpty, let current = loading {
            await current.value
            if loading == current { break }
        }
        try Task.checkCancellation()
        if models.isEmpty { models = try await provider.models() }
        return models
    }
    func refreshUsage(then: @escaping () -> Void = {}) { Task { if readiness == .ready, let found = try? await read(provider.usageLimits) { limits = found; then() } } }

    /// The user signs in on OpenAI's page; this app only opens it and waits.
    enum SignInEnd: Equatable { case signedIn, cancelled, failed(String) }
    func signIn(open: @escaping (URL) -> Void, done: @escaping (SignInEnd) -> Void = { _ in }) {
        signInProblem = nil
        Task {
            do {
                let new = try await provider.startSignIn(.browser)
                challenge = new
                open(new.url)
                state = try await provider.waitForSignIn(new.id)
                challenge = nil
                done(.signedIn)
            } catch let error as ProviderError where error.kind == .signInCancelled { challenge = nil; done(.cancelled) } catch {
                (challenge, signInProblem) = (nil, error.localizedDescription)
                done(.failed(error.localizedDescription))
            }
        }
    }
    func cancelSignIn() { if let challenge { Task { await provider.cancelSignIn(challenge.id) } } }
}

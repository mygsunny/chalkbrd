import Foundation

/// Finds the Codex binary and prepares how it is started.
enum CodexInstallation {
    static let bundled = "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"

    /// A user override that does not work is an error: silently using another binary would hide the mistake.
    static func locate(override: URL?, environment: [String: String], candidates: [String]? = nil) throws -> URL {
        let files = FileManager.default
        func runnable(_ path: String) -> Bool {
            var isFolder: ObjCBool = false
            return files.fileExists(atPath: path, isDirectory: &isFolder) && !isFolder.boolValue && files.isExecutableFile(atPath: path)
        }
        if let override {
            guard runnable(override.path) else {
                throw ProviderError(.notInstalled, "The chosen Codex file cannot be run. Choose another one in Settings.", detail: override.path)
            }
            return override
        }
        let home = environment["HOME"] ?? NSHomeDirectory()
        // Apps started from Finder get a minimal PATH, so the usual folders are tried by name as well.
        let folders = ["/opt/homebrew/bin", "/usr/local/bin"] + [".local/bin", ".npm-global/bin", ".bun/bin", ".volta/bin", ".cargo/bin"].map { "\(home)/\($0)" }
        let known = candidates ?? [bundled, home + bundled] + folders.map { $0 + "/codex" }
        let path = (environment["PATH"] ?? "").split(separator: ":").filter { $0.hasPrefix("/") }.map { "\($0)/codex" }
        guard let found = (known + path).first(where: runnable) else { throw ProviderError(.notInstalled) }
        return URL(filePath: found)
    }

    /// Without these, Codex can only use its own sign-in, never an API key or token that happens to be in the environment.
    static let strippedVariables = ["OPENAI_API_KEY", "CODEX_API_KEY", "CODEX_ACCESS_TOKEN", "OPENAI_BASE_URL", "OPENAI_IDENTITY_TOKEN_FILE",
                                    "OPENAI_IDENTITY_TOKEN_SOURCE", "OPENAI_FEDERATION_RULE_ID", "OPENAI_SPIFFE_ID"]

    static func childEnvironment(_ base: [String: String], executable: URL) -> [String: String] {
        var env = base
        for name in strippedVariables { env[name] = nil }
        // An npm-installed codex is a script that needs `node`, normally in the same folder.
        let folders = [executable.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin"]
        let path = (env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin").split(separator: ":").map(String.init)
        env["PATH"] = (path + folders.filter { !path.contains($0) }).joined(separator: ":")
        return env
    }

    /// Features that give the model tools, or load the user's own extensions. Names missing from the installed version are skipped.
    static let unwantedFeatures: Set<String> = [
        "shell_tool", "unified_exec", "shell_snapshot", "js_repl", "code_mode", "code_mode_host", "code_mode_only", "apps", "enable_mcp_apps",
        "plugins", "remote_plugin", "hooks", "plugin_hooks", "browser_use", "browser_use_external", "browser_use_full_cdp_access",
        "in_app_browser", "computer_use", "image_generation", "view_image", "goals", "multi_agent", "multi_agent_v2", "sleep_tool",
        "tool_search", "tool_suggest", "workspace_dependencies", "memories", "chronicle", "skill_mcp_dependency_install",
        "standalone_web_search", "web_search_request", "web_search_cached", "web_search_indexed_default", "request_permissions_tool",
        "default_mode_request_user_input", "send_message_to_user_async", "agent_message_board", "artifact", "auth_elicitation",
        "tool_call_mcp_elicitation", "remote_control",
    ]

    /// What the image tool needs. Tried one by one: without either of them it does not come.
    static let paintingFeatures: Set<String> = ["image_generation", "code_mode_host"]

    /// Reads `codex features list`: a name, a stage that may contain spaces, then true or false.
    static func featuresToDisable(listing: String) -> [String] {
        listing.split(whereSeparator: \.isNewline).compactMap { line in
            let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard words.count >= 3, ["true", "false"].contains(words.last!), words[1] != "removed", unwantedFeatures.contains(words[0]) else { return nil }
            return words[0]
        }
    }

    /// The provider is set for the whole process as well: with a custom one in the user's configuration, `account/read` reports no account.
    static func arguments(disabling features: [String]) -> [String] {
        features.flatMap { ["--disable", $0] } + ["-c", "notify=[]", "-c", "web_search=\"disabled\"", "-c", "model_provider=\"openai\"", "app-server"]
    }

    /// Empty when the listing fails: starting with more features on is still covered by the checks on every thread.
    static func listFeatures(executable: URL, environment: [String: String], timeout: Duration) async -> String {
        let process = Process(), output = Pipe()
        process.executableURL = executable
        process.arguments = ["features", "list"]
        process.environment = environment
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "" }
        let pid = process.processIdentifier, reader = output.fileHandleForReading
        let (results, result) = AsyncStream<String>.makeStream()
        // An npm-installed codex is a wrapper. Its child would survive the kill and keep the pipe open, so the result does not wait for that.
        let limit = Task {
            try await Task.sleep(for: timeout)
            kill(pid, SIGKILL)
            result.finish()
        }
        defer {
            limit.cancel()
            if Task.isCancelled, process.isRunning { kill(pid, SIGKILL) }
        }
        DispatchQueue.global().async {
            let data = (try? reader.readToEnd()) ?? Data()
            result.yield(String(decoding: data, as: UTF8.self))
            result.finish()
        }
        return await results.first { _ in true } ?? ""
    }

    private static let signInHosts: Set<String> = ["auth.openai.com", "auth0.openai.com", "chatgpt.com"]

    /// The address comes from a child process, so only OpenAI's own sign-in hosts are ever handed to the browser.
    static func signInPage(_ text: String?) throws -> URL {
        guard let text, text.count <= 16_384, let parts = URLComponents(string: text), parts.scheme == "https", let host = parts.host?.lowercased(),
              signInHosts.contains(host), parts.user == nil, parts.password == nil, parts.port == nil, let url = parts.url
        else { throw ProviderError(.untrustedSignInPage) }
        return url
    }
}

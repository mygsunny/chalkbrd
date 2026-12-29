import Foundation
import Security

/// Keeps one secret in the Keychain of this Mac, for this app alone. It is read when a request is sent, and never written anywhere else.
public protocol KeyVault: Sendable {
    func read() -> String?
    /// Nil takes it away. False when the Keychain refused.
    @discardableResult func write(_ secret: String?) -> Bool
}
public struct KeychainVault: KeyVault {
    let service: String, account = "OpenAI API key"
    public init(service: String) { self.service = service }
    private var query: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account] }
    public func read() -> String? {
        var out: CFTypeRef?
        guard SecItemCopyMatching(query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 } as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    public func write(_ secret: String?) -> Bool {
        let gone = SecItemDelete(query as CFDictionary)
        guard let secret else { return gone == errSecSuccess || gone == errSecItemNotFound }
        // Not in a backup of another Mac, and only while somebody is logged in.
        return SecItemAdd(query.merging([kSecValueData: Data(secret.utf8), kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly, kSecAttrLabel: "chalkbrd, OpenAI API key"]) { $1 } as CFDictionary, nil) == errSecSuccess
    }
}
/// For tests: nothing leaves the memory.
public final class MemoryVault: KeyVault, @unchecked Sendable {
    private let lock = NSLock()
    private var secret: String?
    public init(_ secret: String? = nil) { self.secret = secret }
    public func read() -> String? { lock.withLock { secret } }
    public func write(_ new: String?) -> Bool { lock.withLock { secret = new }; return true }
}

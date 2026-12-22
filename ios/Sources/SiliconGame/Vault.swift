import CryptoKit
import Foundation
@preconcurrency import Security

/// Everything secret: sign-ins, requests that contain secrets, and the installation ID. It never reaches a save file.
// @spec CLI-SAVE-007, CLI-SAVE-010
struct Vault: Sendable {
    struct Session: Codable, Sendable { var profileId: String, deviceId: String, linked: Bool, accessToken: String, refreshToken: String }
    struct Pending: Codable, Sendable { var path: String, key: String, body: String }
    struct Deletion: Codable, Sendable { var saveId: String, request: Pending, statusSecret: String, deletionId: String? = nil }
    let store: any SecretStore

    func read<T: Decodable>(_ name: String, as: T.Type = T.self) throws -> T? { try store.read(name).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    func write(_ name: String, _ value: (some Encodable)?) throws { if let value { try store.write(name, Data(compact(value).utf8)) } else { try store.delete(name) } }

    /// Sign-ins by save.
    func sessions() throws -> [String: Session] { try read("sessions") ?? [:] }
    func session(_ save: String) throws -> Session? { try sessions()[save] }
    func keep(_ session: Session?, for save: String) throws { var all = try sessions(); all[save] = session; try write("sessions", all) }

    func installation() throws -> String {
        if let id: String = try read("installation") { return id }
        let id = UUID().uuidString.lowercased(); try write("installation", id); return id
    }
    static func secret() -> String { SymmetricKey(size: .bits256).withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() } }
}

/// The real Keychain store. Items stay on this device and are left out of backups.
public enum KeychainItem: Sendable {
    // @spec CLI-SAVE-007, CLI-SAVE-010
    static func query(_ name: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "silicon", kSecAttrAccount: name, kSecUseDataProtectionKeychain: true]
    }
    static var access: [CFString: Any] { [kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] }
    public static func attributes(name: String) throws -> [String: String] {
        query(name).merging(access) { $1 }.reduce(into: [:]) { $0[$1.key as String] = "\($1.value)" }
    }
}
public struct Keychain: SecretStore {
    public struct Failure: Error { public var status: OSStatus }
    public init() {}
    public func read(_ name: String) throws -> Data? {
        var found: CFTypeRef?
        let status = SecItemCopyMatching(KeychainItem.query(name).merging([kSecReturnData: true]) { $1 } as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Failure(status: status) }
        return found as? Data
    }
    public func write(_ name: String, _ value: Data) throws {
        let new = KeychainItem.access.merging([kSecValueData: value]) { $1 }
        var status = SecItemUpdate(KeychainItem.query(name) as CFDictionary, new as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(KeychainItem.query(name).merging(new) { $1 } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }
    public func delete(_ name: String) throws {
        let status = SecItemDelete(KeychainItem.query(name) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
}

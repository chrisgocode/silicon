import CryptoKit
import Foundation
#if canImport(Security)
@preconcurrency import Security
#endif

/// Everything secret: sign-ins, requests that contain secrets, and the installation ID. It never reaches a save file.
// @spec CLI-SAVE-007, CLI-SAVE-010
struct Vault: Sendable {
    struct Session: Codable, Sendable { var profileId: String, deviceId: String, sessionId: String, linked: Bool, accessToken: String, refreshToken: String
        init(_ a: SessionAnswer) { profileId = a.profileId; deviceId = a.deviceId; sessionId = a.sessionId; linked = a.linked; accessToken = a.accessToken; refreshToken = a.refreshToken }
    }
    /// A sign-in that this device gave up. It is kept only until the server has ended it.
    struct Leaving: Codable, Sendable { var session: Session, key: String, refresh: Pending? }
    struct Pending: Codable, Sendable { var path: String, key: String, body: String }
    struct Deletion: Codable, Sendable { var saveId: String, request: Pending, statusSecret: String, deletionId: String? = nil, token: String? = nil, profile: String? = nil }
    let store: any SecretStore

    func read<T: Decodable>(_ name: String, as: T.Type = T.self) throws -> T? { try store.read(name).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    func write(_ name: String, _ value: (some Encodable)?) throws { if let value { try store.write(name, Data(compact(value).utf8)) } else { try store.delete(name) } }

    /// Sign-ins by save.
    func sessions() throws -> [String: Session] { try read("sessions") ?? [:] }
    func session(_ save: String) throws -> Session? { try sessions()[save] }
    func keep(_ session: Session?, for save: String) throws { var all = try sessions(); all[save] = session; try write("sessions", all) }

    /// Saves that were registered before the player did anything. After a reinstall there is nothing in them to come back to.
    // @spec CLI-ACCT-021
    func unplayed() throws -> Set<String> { try read("unplayed") ?? [] }
    func mark(_ save: String, unplayed yes: Bool) throws {
        var all = try unplayed()
        guard all.contains(save) != yes else { return }
        if yes { all.insert(save) } else { all.remove(save) }
        try write("unplayed", all.isEmpty ? nil : all)
    }

    func leaving() throws -> [Leaving] { try read("leaving") ?? [] }
    func keep(leaving l: Leaving?, for sessionId: String) throws {
        let others = try leaving().filter { $0.session.sessionId != sessionId }, all = others + (l.map { [$0] } ?? [])
        try write("leaving", all.isEmpty ? nil : all)
    }
    /// Signs a save out on this device. A refresh whose reply was lost moves along, because only repeating it gives the newest tokens.
    // @spec CLI-ACCT-018
    func leave(_ save: String) throws {
        guard let s = try session(save) else { return }
        try keep(leaving: Leaving(session: s, key: newId(), refresh: read("pending.refresh.\(save)")), for: s.sessionId)
        try keep(nil, for: save); try write("pending.refresh.\(save)", nil as Pending?)
    }

    func installation() throws -> String {
        if let id: String = try read("installation") { return id }
        let id = UUID().uuidString.lowercased(); try write("installation", id); return id
    }
    static func secret() -> String { SymmetricKey(size: .bits256).withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() } }
}

#if canImport(Security)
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
#endif

extension Vault {
    // @spec CLI-DEL-001, CLI-DEL-002, CLI-DEL-003, CLI-DEL-011
    func deletions() throws -> [String: Deletion] {
        // Corruption or a locked Keychain must never look like permission to resume sync.
        var all = try store.read("deletions").map { try JSONDecoder().decode([String:Deletion].self,from:$0) } ?? [:]
        if let legacy = try store.read("deletion") {
            let old = try JSONDecoder().decode(Deletion.self,from:legacy)
            if all[old.saveId] == nil {
                all[old.saveId] = old
                try write("deletions", all)
            }
            try write("deletion", nil as Deletion?)
        }
        return all
    }
    func blocked(_ save: String, _ profile: String?) throws -> Bool {
        try deletions().values.contains { $0.saveId == save || profile != nil && $0.profile == profile }
    }
    func update(_ item: Deletion, remove: Bool = false) throws {
        var all = try deletions()
        if let prior = all[item.saveId] {
            guard prior.request.key == item.request.key,
                  prior.deletionId == nil || prior.deletionId == item.deletionId else { return }
        } else if item.deletionId != nil || remove { return }
        all[item.saveId] = remove ? nil : item
        try write("deletions", all.isEmpty ? nil : all)
    }
}

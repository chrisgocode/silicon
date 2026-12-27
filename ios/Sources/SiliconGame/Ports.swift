import Foundation

/// Everything the game needs from outside. Tests replace each part. The app supplies the real ones.
public struct Environment: Sendable {
    public var engine: any SimulationEngine
    public var transport: any Transport
    public var clock: any DeviceClock
    public var secrets: any SecretStore
    public var appStore: any AppStoreEvidence
    public var apple: any AppleAuthorizer
    public var connection: @Sendable () -> Connection
    public var directory: URL
    public var build: Int
    public var deviceName: String
    /// The catalogs this build ships, oldest first. A new machine starts on the last one.
    public var catalogs: @Sendable () throws -> [Data]
    /// Where the app was installed from.
    public var origin: @Sendable () async -> Origin = { .unknown }
    /// Speaks to VoiceOver.
    public var announce: @Sendable (String) -> Void
    /// Called inside every local transaction, just before it commits. Tests use it to fill the disk or crash.
    public var beforeCommit: @Sendable () throws -> Void
    /// A random number from 0 to 1 for retry delays.
    public var random: @Sendable () -> Double

    public init(engine: any SimulationEngine, transport: any Transport, clock: any DeviceClock, secrets: any SecretStore, appStore: any AppStoreEvidence, apple: any AppleAuthorizer, connection: @escaping @Sendable () -> Connection, directory: URL, build: Int, deviceName: String, catalogs: @escaping @Sendable () throws -> [Data] = Catalog.bundled, announce: @escaping @Sendable (String) -> Void = { _ in }, beforeCommit: @escaping @Sendable () throws -> Void = {}, random: @escaping @Sendable () -> Double = { .random(in: 0...1) }) {
        self.engine = engine; self.transport = transport; self.clock = clock; self.secrets = secrets
        self.appStore = appStore; self.apple = apple; self.connection = connection; self.directory = directory
        self.build = build; self.deviceName = deviceName; self.catalogs = catalogs; self.announce = announce; self.beforeCommit = beforeCommit; self.random = random
    }
}

extension Environment {
    /// TestFlight builds are named by date and time, such as 20261222.1655. The server compares the date.
    // @spec CLI-SYNC-019, CAT-DIST-006
    public static func build(_ version: String?) -> Int { version.flatMap { Int($0.prefix { $0 != "." }) } ?? 1 }
}
/// Simulation 1, exactly as in engine/src/contract.ts. Canonical JSON bytes in and out.
public protocol SimulationEngine: Sendable {
    func describe() throws -> Data
    func evaluate(_ input: Data) throws -> Data
    func quote(_ input: Data) throws -> Data
}
public struct Request: Sendable, Equatable {
    public var method: String, path: String, headers: [String: String], body: Data?
    public init(method: String, path: String, headers: [String: String] = [:], body: Data? = nil) {
        self.method = method; self.path = path; self.headers = headers; self.body = body
    }
}
public struct Response: Sendable {
    public var status: Int, headers: [String: String], body: Data
    public init(status: Int, headers: [String: String] = [:], body: Data = Data()) { self.status = status; self.headers = headers; self.body = body }
}
public protocol Transport: Sendable { func send(_ request: Request) async throws -> Response }
public protocol DeviceClock: Sendable {
    /// Seconds from the system's continuous clock. It runs during sleep and restarts after a reboot.
    var continuous: Double { get }
    var wall: Date { get }
    /// Identifies this boot, or nil when it cannot be verified.
    var bootSession: String? { get }
    func sleep(seconds: Double) async throws
}
public protocol SecretStore: Sendable {
    func read(_ name: String) throws -> Data?
    func write(_ name: String, _ value: Data) throws
    func delete(_ name: String) throws
}
public struct AppEvidence: Sendable {
    public var appTransaction: String, deviceVerificationId: UUID
    public init(appTransaction: String, deviceVerificationId: UUID) { self.appTransaction = appTransaction; self.deviceVerificationId = deviceVerificationId }
}
public protocol AppStoreEvidence: Sendable {
    /// `refresh` may ask the player to sign in to the App Store, so it is true only after they tap to retry.
    func evidence(refresh: Bool) async throws -> AppEvidence
}
public struct AppleCredential: Sendable {
    public var identityToken: String, authorizationCode: String
    public init(identityToken: String, authorizationCode: String) { self.identityToken = identityToken; self.authorizationCode = authorizationCode }
}
public protocol AppleAuthorizer: Sendable { func authorize(nonce: String) async throws -> AppleCredential }
public enum Connection: Sendable { case none, wifi, mobile }

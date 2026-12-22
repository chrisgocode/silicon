import AuthenticationServices
import Foundation
import Network
import StoreKit

/// The real clock. It keeps running while the phone sleeps and starts again after a reboot.
// @spec CLI-TIME-001
struct SystemClock: DeviceClock {
    var continuous: Double { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }
    var wall: Date { Date() }
    var bootSession: String? {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var text = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &text, &size, nil, 0) == 0 else { return nil }
        return String(decoding: text.prefix { $0 != 0 }, as: UTF8.self)
    }
    func sleep(seconds: Double) async throws { try await Task.sleep(for: .seconds(seconds), clock: .continuous) }
}
/// Debug builds print what they do for whoever runs them from Xcode. No secrets or balances.
func trace(_ text: @autoclosure () -> String) {
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-trace") { print("SILICON", Date.now.formatted(.iso8601), text()) }
    #endif
}
struct WebTransport: Transport {
    let server: URL, session: URLSession
    init(server: URL) {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20; c.httpCookieStorage = nil; c.urlCache = nil; c.waitsForConnectivity = false
        self.server = server; session = URLSession(configuration: c)
    }
    func send(_ r: Request) async throws -> Response {
        var request = URLRequest(url: URL(string: r.path, relativeTo: server)!)
        request.httpMethod = r.method; request.httpBody = r.body
        for (name, value) in r.headers { request.setValue(value, forHTTPHeaderField: name) }
        let (body, answer): (Data, URLResponse)
        do { (body, answer) = try await session.data(for: request) } catch { trace("\(r.method) \(r.path) failed: \((error as NSError).domain) \((error as NSError).code)"); throw error }
        trace("\(r.method) \(r.path) \((answer as? HTTPURLResponse)?.statusCode ?? 0)")
        guard let http = answer as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return Response(status: http.statusCode, headers: http.allHeaderFields.reduce(into: [:]) { $0["\($1.key)"] = "\($1.value)" }, body: body)
    }
}
struct StoreKitEvidence: AppStoreEvidence {
    func evidence(refresh: Bool) async throws -> AppEvidence {
        trace("App Store asked, refresh \(refresh)")
        let transaction: VerificationResult<AppTransaction>
        do { transaction = refresh ? try await AppTransaction.refresh() : try await AppTransaction.shared } catch { trace("App Store refused: \(error)"); throw error }
        trace("App Store answered")
        guard let device = StoreKit.AppStore.deviceVerificationID else { throw NotNow(errorDescription: "The App Store is not available.") }
        return AppEvidence(appTransaction: transaction.jwsRepresentation, deviceVerificationId: device)
    }
}
struct AppleIdAuthorizer: AppleAuthorizer {
    func authorize(nonce: String) async throws -> AppleCredential { try await Flow().run(nonce: nonce) }
    @MainActor private final class Flow: NSObject, ASAuthorizationControllerDelegate {
        private var done: CheckedContinuation<AppleCredential, any Error>?, keep: Flow?
        func run(nonce: String) async throws -> AppleCredential {
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.nonce = nonce // No name or email address is requested.
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self; keep = self; trace("Apple sign-in shown")
            defer { keep = nil }
            return try await withCheckedThrowingContinuation { done = $0; controller.performRequests() }
        }
        func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization a: ASAuthorization) {
            guard let c = a.credential as? ASAuthorizationAppleIDCredential, let token = c.identityToken, let code = c.authorizationCode else { return finish(.failure(NotNow.offline)) }
            finish(.success(AppleCredential(identityToken: String(decoding: token, as: UTF8.self), authorizationCode: String(decoding: code, as: UTF8.self))))
        }
        func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) { trace("Apple sign-in failed: \((error as NSError).domain) \((error as NSError).code)"); finish(.failure(error)) }
        private func finish(_ r: Result<AppleCredential, any Error>) { done?.resume(with: r); done = nil }
    }
}
/// Follows the network. `onChange` runs when a permitted connection may have come back.
public final class NetworkWatch: Sendable {
    private let monitor = NWPathMonitor()
    public init() { monitor.start(queue: .global(qos: .utility)) }
    var connection: Connection {
        let path = monitor.currentPath
        return path.status != .satisfied ? .none : path.usesInterfaceType(.cellular) ? .mobile : .wifi
    }
    public var changes: AsyncStream<Void> { AsyncStream { c in monitor.pathUpdateHandler = { _ in c.yield() } } }
}
extension Environment {
    /// Without a server address the app is a complete offline game.
    public static func live(server: URL?, network: NetworkWatch, build: Int, deviceName: String) throws -> Environment {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Silicon", isDirectory: true)
        return Environment(engine: try shippedEngine(), transport: WebTransport(server: server ?? URL(string: "https://localhost")!), clock: SystemClock(), secrets: Keychain(), appStore: StoreKitEvidence(), apple: AppleIdAuthorizer(),
            connection: { server == nil ? .none : network.connection }, directory: folder, build: build, deviceName: String(deviceName.prefix(60)))
    }
}

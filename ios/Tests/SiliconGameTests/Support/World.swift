import Foundation
import Testing
@testable import SiliconGame

/// Time under test control. `truth` is real time. The device's wall clock can be wrong.
final class TestClock: DeviceClock, @unchecked Sendable {
    private let lock = NSLock()
    private var elapsed = 0.0, bootedAt = 0.0, boot = 1, wallError = 0.0, verified = true, slept = 0
    private var sleepers: [(until: Double, wake: CheckedContinuation<Void, any Error>)] = []
    static let start = Date(timeIntervalSince1970: 1_798_000_000)
    private func locked<T>(_ f: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return f() }
    var truth: Date { locked { Self.start.addingTimeInterval(elapsed) } }
    var continuous: Double { locked { elapsed - bootedAt } }
    var wall: Date { locked { Self.start.addingTimeInterval(elapsed + wallError) } }
    var bootSession: String? { locked { verified ? "boot-\(boot)" : nil } }
    /// How often something has asked to sleep.
    var sleeps: Int { locked { slept } }
    /// Whether something that has just asked to sleep is woken after exactly this time.
    func wakes(in seconds: Double) -> Bool { locked { sleepers.contains { $0.until == elapsed + seconds } } }
    func sleep(seconds: Double) async throws {
        try await withCheckedThrowingContinuation { c in
            let now = locked { () -> Bool in slept += 1; if seconds <= 0 { return true }; sleepers.append((elapsed + seconds, c)); return false }
            if now { c.resume() }
        }
    }
    /// Says whether this woke anything.
    @discardableResult func advance(_ seconds: Double) -> Bool {
        let due = locked { () -> [CheckedContinuation<Void, any Error>] in
            elapsed += seconds
            let ready = sleepers.filter { $0.until <= elapsed }.map(\.wake)
            sleepers.removeAll { $0.until <= elapsed }
            return ready
        }
        due.forEach { $0.resume() }
        return !due.isEmpty
    }
    /// Moves the device's wall clock without any time passing.
    func moveWall(_ seconds: Double) { locked { wallError += seconds } }
    /// The phone is off for some time. Pending sleeps die with the app.
    func reboot(after seconds: Double = 0, verified: Bool = true) {
        let old = locked { () -> [CheckedContinuation<Void, any Error>] in elapsed += seconds; bootedAt = elapsed; boot += 1; self.verified = verified; defer { sleepers = [] }; return sleepers.map(\.wake) }
        old.forEach { $0.resume(throwing: CancellationError()) }
    }
    func loseBootIdentity() { locked { verified = false } }
}
final class Secrets: SecretStore, @unchecked Sendable {
    private let lock = NSLock(); private(set) var items: [String: Data] = [:]
    func read(_ n: String) throws -> Data? { lock.lock(); defer { lock.unlock() }; return items[n] }
    func write(_ n: String, _ v: Data) throws { lock.lock(); defer { lock.unlock() }; items[n] = v }
    func delete(_ n: String) throws { lock.lock(); defer { lock.unlock() }; items[n] = nil }
    func eraseAll() { lock.lock(); defer { lock.unlock() }; items = [:] }
}
final class AppStore: AppStoreEvidence, @unchecked Sendable {
    let device = UUID(); private(set) var asked: [Bool] = []; var available = true, availableAfterRefresh = true
    /// StoreKit gives no answer at all until `answer` is called.
    var silent = false; private var waiting: [CheckedContinuation<Void, Never>] = []
    @MainActor func answer() { silent = false; waiting.forEach { $0.resume() }; waiting = [] }
    @MainActor private func wait() async { await withCheckedContinuation { waiting.append($0) } }
    func evidence(refresh: Bool) async throws -> AppEvidence {
        asked.append(refresh)
        if silent { await wait() }
        guard available || (refresh && availableAfterRefresh) else { throw Offline() }
        return AppEvidence(appTransaction: "signed.app.transaction", deviceVerificationId: device)
    }
}
final class Apple: AppleAuthorizer, @unchecked Sendable {
    var person = "ada"; private(set) var nonces: [String] = []
    func authorize(nonce: String) async throws -> AppleCredential { nonces.append(nonce); return .init(identityToken: person, authorizationCode: "code-\(nonces.count)") }
}
/// Passes calls to the test engine and can change its answers, so a test can see that the app shows the engine's values.
final class ScriptedEngine: SimulationEngine, @unchecked Sendable {
    /// Fields of a catalog that the engine shall not see, for rules with something that no engine knows yet.
    var ignores: Set<String> = []
    let inner = TestEngine(); var changeQuote: ((inout JSON) -> Void)?, yields = 0; private(set) var continued = 0
    /// How many questions the app asked, for tests of its speed.
    var asked: Int { get { lock.withLock { count } } set { lock.withLock { count = newValue } } }
    private let lock = NSLock(); private var count = 0
    private func hide(_ v: inout JSON) { guard !ignores.isEmpty, var c = v["catalog"] as? JSON else { return }; for f in ignores { c[f] = nil }; v["catalog"] = c }
    func describe() throws -> Data { try inner.describe() }
    func evaluate(_ input: Data) throws -> Data {
        var v = try JSONSerialization.jsonObject(with: input) as! JSON
        hide(&v)
        // A pause of the engine itself goes back to it as it came.
        if let c = v["continuation"] as? JSON, c["ticket"] != nil || yields > 0 { #expect(c["ticket"] as? String == "keep-me"); v["continuation"] = nil; continued += 1 }
        if yields > 0 { yields -= 1; return Data(#"{"continuation":{"ticket":"keep-me"},"effects":[],"result":"yield"}"#.utf8) }
        return try inner.evaluate(JSONSerialization.data(withJSONObject: v, options: [.sortedKeys, .withoutEscapingSlashes]))
    }
    func quote(_ input: Data) throws -> Data {
        lock.withLock { count += 1 }
        // Nothing to change, so the engine's own answer goes on as it is.
        if ignores.isEmpty, changeQuote == nil { return try inner.quote(input) }
        var asked = input
        if !ignores.isEmpty { var v = try JSONSerialization.jsonObject(with: input) as! JSON; hide(&v); asked = try JSONSerialization.data(withJSONObject: v, options: [.sortedKeys, .withoutEscapingSlashes]) }
        var q = try JSONSerialization.jsonObject(with: inner.quote(asked)) as! JSON
        changeQuote?(&q)
        return try JSONSerialization.data(withJSONObject: q, options: [.sortedKeys])
    }
}
final class Flag: @unchecked Sendable { private let lock = NSLock(); private var on = false; func set() { lock.withLock { on = true } }; var isSet: Bool { lock.withLock { on } } }
final class Voice: @unchecked Sendable { private let lock = NSLock(); private var all: [String] = []; func say(_ s: String) { lock.withLock { all.append(s) } }; var said: [String] { lock.withLock { all } } }
struct DiskFull: Error {}
struct Crash: Error {}
struct Stuck: Error {}

/// One phone with its own storage and Keychain. Several phones can share a cloud.
@MainActor final class Phone {
    let clock: TestClock, cloud: FakeCloud, secrets = Secrets(), store = AppStore(), apple = Apple(), engine = ScriptedEngine()
    private(set) var directory = FileManager.default.temporaryDirectory.appendingPathComponent("silicon-tests-\(UUID().uuidString)")
    private(set) var build = 1
    /// The rules this build ships. Most tests are about an app that knows only the first ones.
    var ships: [any Published] = [foundation]
    let voice = Voice()
    private let box = Box()
    private final class Box: @unchecked Sendable { var connection = Connection.wifi, commit: (@Sendable () throws -> Void)?, random = 0.5 }
    var connection: Connection { get { box.connection } set { box.connection = newValue } }
    var beforeCommit: (@Sendable () throws -> Void)? { get { box.commit } set { box.commit = newValue } }
    /// Where the App Store says the app comes from.
    var origin = Origin.unknown; let originAsked = Flag()
    var random: Double { get { box.random } set { box.random = newValue } }

    init(online: Bool = true, cloud: FakeCloud? = nil) {
        clock = cloud?.clock ?? TestClock(); self.cloud = cloud ?? FakeCloud(clock: clock)
        box.connection = online ? .wifi : .none
        try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    /// Opens the app. Dropping the previous `Game` without going to the background is a crash.
    func launch(build: Int? = nil) async throws -> Game {
        if let build { self.build = build }
        let box = box, voice = voice, shipped = try ships.map { try canonical($0) }
        var outside = Environment(engine: engine, transport: Gate(cloud: cloud, connected: { box.connection != .none }), clock: clock, secrets: secrets, appStore: store, apple: apple,
            connection: { box.connection }, directory: directory, build: self.build, deviceName: "Test iPhone", catalogs: { shipped }, announce: { voice.say($0) }, beforeCommit: { try box.commit?() }, random: { box.random })
        outside.origin = { [origin, originAsked] in originAsked.set(); return origin }
        let game = try await Game.launch(outside)
        return game
    }
    /// Opens the app and lets its first sync finish.
    func launchSynced() async throws -> Game { let g = try await launch(); await sync(g); return g }
    /// Active play with the app open, refreshing like a display would.
    func play(_ g: Game, _ seconds: Int, step: Int = 10) async {
        var left = seconds
        while left > 0 { let n = min(step, left); clock.advance(Double(n)); await g.refresh(); left -= n }
    }
    /// Passes the 250 ms sync window, then waits until sync has nothing left to do.
    func sync(_ g: Game) async { clock.advance(0.5); await g.idle() }
    /// Runs something while the clock moves on in small steps. It must end within that time.
    func passing<T: Sendable>(_ seconds: Double, _ work: @escaping @MainActor () async throws -> T) async throws -> T {
        var sleeps = clock.sleeps, left = seconds, woke = true
        let done = Flag(), task = Task { defer { done.set() }; return try await work() }
        while left > 0, !done.isSet {
            // Time stands still until the app has begun to wait. Otherwise a busy computer uses up the seconds before the app has seen the first one.
            if woke { for _ in 0..<100 where !done.isSet && clock.sleeps == sleeps { try await Task.sleep(for: .milliseconds(5)) } }
            try await Task.sleep(for: .milliseconds(20))
            sleeps = clock.sleeps
            if !done.isSet { woke = clock.advance(0.5); left -= 0.5 }
        }
        try await until { done.isSet }
        guard done.isSet else { task.cancel(); throw Stuck() } // Waiting for it would hold up the whole run.
        return try await task.value
    }
    func connect(_ g: Game, _ c: Connection = .wifi) async { connection = c; await g.connectionChanged(); await sync(g) }
    func reinstall() { directory = directory.deletingLastPathComponent().appendingPathComponent("silicon-tests-\(UUID().uuidString)"); try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
    var files: [URL] { (FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])?.allObjects as? [URL] ?? []).filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true } }
    var stored: Data { files.reduce(into: Data()) { $0 += (try? Data(contentsOf: $1)) ?? Data() } }

    private struct Gate: Transport { let cloud: FakeCloud, connected: @Sendable () -> Bool; func send(_ r: Request) async throws -> Response { guard connected() else { throw Offline() }; return try await cloud.send(r) } }
}
extension Phone {
    /// A phone that has bought one core and synced it. Position 1, 100 Cycles, 2 cores.
    static func synced(apple: Bool = false, forget: Bool = true) async throws -> (Phone, Game) {
        let p = Phone(), g = try await p.launch(); await g.idle()
        await p.play(g, 5)
        #expect(await g.tap(core) == .saved)
        await p.sync(g)
        if apple { try await g.signInWithApple(); await p.sync(g) }
        #expect(p.save.revision == 1)
        #expect(g.screen.status == .synced)
        if forget { p.cloud.forget() }
        return (p, g)
    }
    /// A synced phone with one purchase that waits to be sent, half way through a wait of 30 seconds.
    static func waiting(apple: Bool = false) async throws -> (Phone, Game) {
        let (p, g) = try await synced(apple: apple)
        p.cloud.syncSeconds = 30; await p.connect(g); p.cloud.forget()
        #expect(await g.tap(memory) == .saved); p.clock.advance(15); await g.idle()
        #expect(p.cloud.sent.isEmpty)
        return (p, g)
    }
    /// A phone that played offline for five minutes before it could register, and gets no proof from the App Store.
    static func unproven(_ taps: [Tap] = [core], namesRegistration: Bool = true) async throws -> (Phone, Game) {
        let p = Phone(online: false); p.store.available = false; p.cloud.namesRegistration = namesRegistration
        let g = try await p.launch()
        await p.play(g, 300); for t in taps { #expect(await g.tap(t) == .saved) }
        await p.connect(g)
        #expect(g.screen.offers.contains(.retryAppCheck))
        return (p, g)
    }
    /// A phone whose save disagrees with a purchase made on another device. The server is still checking both.
    static func inConflict() async throws -> (Phone, Game) {
        let (p, g) = try await synced(); p.cloud.undecided = true
        p.connection = .none
        p.cloud.playElsewhere(p.save.id, [event(5, "buy", item: "memory", quoted: "30")])
        await p.play(g, 10)
        #expect(await g.tap(.buy(.core, quoted: "160")) == .saved)
        await p.connect(g)
        #expect(g.screen.status == .review)
        return (p, g)
    }
    /// Whole seconds since this phone was first used, when it was used from the start.
    var lived: Int { Int(clock.truth.timeIntervalSince(TestClock.start)) }
    var contractProblems: [String] { cloud.wrong }
    /// The one save of this test's player in the cloud.
    var save: FakeCloud.Save { cloud.saves.values.sorted { $0.id < $1.id }.last! }
}
let core = Tap.buy(.core, quoted: "40"), memory = Tap.buy(.memory, quoted: "30")
func event(_ seconds: Int, _ kind: String = "wait", item: String? = nil, quoted: String? = nil, levels: Int? = nil, away: Bool = false) -> TestEngine.Event {
    .init(eventId: UUID().uuidString, deltaSeconds: seconds, activity: away ? "away" : "active", action: .init(kind: kind, item: item, quotedCost: quoted, ceiling: nil, levels: levels))
}
/// What the rules say a history leads to.
func expected(_ events: [TestEngine.Event], from: MachineState? = nil) throws -> MachineState { try TestEngine.run(events, from: from, catalog: foundation).0 }
extension Data { func contains(_ text: String) -> Bool { range(of: Data(text.utf8)) != nil } }

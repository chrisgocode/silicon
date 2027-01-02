#if canImport(StoreKit) // It drives the real transport in Live.swift.
import Foundation
import Testing
@testable import SiliconGame

/// The real app code, engine and web requests against the real Worker. `scripts/live-server.mjs` starts it, and `SILICON_SERVER` names it.
private let server = ProcessInfo.processInfo.environment["SILICON_SERVER"].flatMap(URL.init)
private let games = Int(ProcessInfo.processInfo.environment["GAMES"] ?? "") ?? 6, firstSeed = Int(ProcessInfo.processInfo.environment["SEED"] ?? "") ?? 1
/// `RULES=machines` publishes the Machines rules on that server first and plays on them, `RULES=designs` goes on to the rules with designs, `RULES=skills` to the ones with skills, `RULES=networks` to the ones with links, jobs and Challenges, and `RULES=awakening` to the ones with companions. Without it the server stays on the first rules.
private let era = ProcessInfo.processInfo.environment["RULES"] ?? "foundation"

private let trace = ProcessInfo.processInfo.environment["TRACE"] != nil

/// Repeatable random numbers.
private struct Dice { var s: UInt64
    init(_ seed: Int) { s = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 { s &+= 0x9E37_79B9_7F4A_7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9; z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB; return z ^ (z >> 31) }
    mutating func below(_ n: Int) -> Int { Int(next() % UInt64(n)) }
    mutating func pick<T>(_ all: [T]) -> T { all[below(all.count)] }
    mutating func chance(_ percent: Int) -> Bool { below(100) < percent }
}
/// The internet between a phone and the server. It can be cut, or lose requests and replies.
private final class Line: Transport, @unchecked Sendable {
    let web: WebTransport, clock: TestClock, phone = UUID().uuidString; private let lock = NSLock()
    private var dice = Dice(7), on = true, bad = 0, deaf = false, proves = true, problems: [String] = []
    init(_ clock: TestClock) { web = WebTransport(server: server!); self.clock = clock }
    var connected: Bool { get { lock.withLock { on } } set { lock.withLock { on = newValue } } }
    /// How many of 100 requests are lost on the way there, and as many replies on the way back.
    var loss: Int { get { lock.withLock { bad } } set { lock.withLock { bad = newValue } } }
    var loseReplies: Bool { get { lock.withLock { deaf } } set { lock.withLock { deaf = newValue } } }
    /// Answers the app must never cause.
    var wrong: [String] { lock.withLock { problems } }
    func send(_ r: Request) async throws -> Response {
        let (there, back) = lock.withLock { (on && !dice.chance(bad), !dice.chance(bad) && !deaf) }
        guard there else { throw Offline() }
        var r = r; r.headers["X-Test-Time"] = String(Int(clock.truth.timeIntervalSince1970 * 1000)); r.headers["X-Test-Phone"] = phone
        let a = try await web.send(r), text = String(decoding: a.body, as: UTF8.self)
        if a.status >= 500 || a.status == 400 || a.status == 413 || a.status == 415 || a.status == 429 || text.contains("\"keyReuse\"") { lock.withLock { problems.append("\(r.method) \(r.path) \(a.status) \(text)") } }
        if trace { print("TRACE", phone.prefix(4), r.method, r.path, a.status, text.prefix(700)) }
        guard back else { throw Offline() }
        return a
    }
    /// Whether the App Store proves when the app was downloaded.
    var proof: Bool { get { lock.withLock { proves } } set { lock.withLock { proves = newValue } } }
    @discardableResult func test(_ path: String, _ query: [String: String] = [:]) async throws -> Data {
        var c = URLComponents(); c.path = "/test/\(path)"; c.queryItems = query.map { URLQueryItem(name: $0, value: $1) }
        return try await web.send(Request(method: "GET", path: c.string!, headers: ["X-Test-Time": String(Int(clock.truth.timeIntervalSince1970 * 1000))])).body
    }
}
private struct LiveAppStore: AppStoreEvidence { let line: Line, device = UUID()
    func evidence(refresh: Bool) async throws -> AppEvidence {
        guard line.proof else { throw Offline() }
        struct A: Decodable { var appTransaction: String }
        return AppEvidence(appTransaction: try JSONDecoder().decode(A.self, from: await line.test("evidence", ["device": device.uuidString.lowercased(), "downloaded": "2026-12-01T00:00:00Z"])).appTransaction, deviceVerificationId: device)
    }
}
private struct LiveApple: AppleAuthorizer { let line: Line, person: String
    func authorize(nonce: String) async throws -> AppleCredential {
        struct A: Decodable { var identityToken: String, authorizationCode: String }
        let a = try JSONDecoder().decode(A.self, from: await line.test("apple", ["person": person, "nonce": nonce])); return AppleCredential(identityToken: a.identityToken, authorizationCode: a.authorizationCode)
    }
}
@MainActor private final class Handset {
    let clock: TestClock, line: Line, secrets = Secrets(), name: String, person: String, engine = try! shippedEngine()
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("silicon-live-\(UUID().uuidString)")
    var game: Game!
    /// What the installed app ships. An update replaces both.
    var ships: [Data] = [try! canonical(foundation)], build = 1
    /// Installs the app that came with the Machines rules, the one with designs, the one with skills, the one with gentler prices, the one with the Hub, the one with fixed prices, the one with companions, the one with outposts, the one with universes, the one with the big tree, the one with perks, the one with Daily, the one with seasons or the one whose seasons fill with XP.
    func update(_ to: String = "machines") { let n = ["machines": 2, "designs": 3, "skills": 4, "gentle": 5, "networks": 6, "fixed": 7, "awakening": 8, "expansion": 9, "infinite": 10, "infinite.3": 12, "tree": 13, "perks": 15, "perks.2": 16, "daily": 17, "season": 18, "xp": 19][to]!; ships = Array(try! Catalog.bundled().prefix(n)); build = [2: 20_261_223, 3: 20_261_224, 4: 30_000_007, 5: 30_000_020, 6: 30_000_024, 7: 30_000_026, 8: 30_000_031, 9: 30_000_033, 10: 30_000_035, 12: 30_000_041, 13: 30_000_047, 15: 30_000_052, 16: 30_000_053, 17: 30_000_057, 18: 30_000_060, 19: 30_000_066][n]! }
    init(_ name: String, person: String = "person-\(UUID().uuidString)", clock: TestClock = TestClock()) { self.name = name; self.person = person; self.clock = clock; line = Line(clock) }
    /// Opening it again without closing it first is a crash.
    @discardableResult func open() async throws -> Game {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let line = line
        game = try await Game.launch(Environment(engine: engine, transport: line, clock: clock, secrets: secrets, appStore: LiveAppStore(line: line), apple: LiveApple(line: line, person: person), connection: { line.connected ? .wifi : .none }, directory: directory, build: build, deviceName: name, catalogs: { [ships] in ships }))
        return game
    }
    func play(_ seconds: Int) async { var left = seconds; while left > 0 { let n = min(left, 20); clock.advance(Double(n)); await game.refresh(); left -= n } }
    /// Buys at the price on the button.
    @discardableResult func buy(_ item: Item) async -> TapOutcome { await game.tap(.buy(item, quoted: game.rows.first { $0.item == item }!.price?.exact ?? "0")) }
    /// Changes the server's rules the way staff do: a proposal, then its confirmation.
    func staff(_ path: String, _ body: JSON) async throws {
        func post(_ path: String, _ body: JSON) async throws -> JSON {
            // Staff may only send so many commands in a minute, and these tests send more. They wait as staff would, on the test's clock.
            let desk = Line(clock), send = { try await desk.send(Request(method: "POST", path: "/ops/v1/\(path)", headers: ["Content-Type": "application/json", "Idempotency-Key": UUID().uuidString], body: JSONSerialization.data(withJSONObject: body))) }
            var a = try await send()
            for _ in 0..<3 where a.status == 429 { clock.advance(Double(a.headers["Retry-After"] ?? "") ?? 60); a = try await send() }
            try #require(a.status < 300, "\(path) \(String(decoding: a.body, as: UTF8.self))")
            return try JSONSerialization.jsonObject(with: a.body) as! JSON
        }
        let r = try await post(path, body)
        _ = try await post("proposals/\(r["proposalId"]!)/decision", ["digest": r["digest"]!, "confirmTargetId": r["targetId"]!, "decision": "approve", "reason": "Approved in a test"])
    }
    private static var staged: Set<String> = ["foundation.1"]
    static func published(_ id: String) -> Bool { staged.contains(id) }
    /// Makes these rules the active ones. Rules that were live before come back as a rollback, because no save can move to them from newer rules.
    func publish(_ id: String, _ bytes: Data) async throws {
        let now = try JSONSerialization.jsonObject(with: await line.send(Request(method: "GET", path: "/v1/bootstrap?build=99999999")).body) as! JSON
        if (now["active"] as? JSON)?["catalogId"] as? String == id { return }
        let new = Self.staged.insert(id).inserted
        if new { try await staff("catalogs", ["catalog": JSONSerialization.jsonObject(with: bytes), "digest": digest(bytes), "reason": "Staged in a test"]) }
        try await staff("policies", ["catalogId": id, "expectedRevision": now["policyRevision"]!, "operation": new ? "activate" : "rollback", "reason": "Changed in a test"])
    }
    /// Lets a few seconds pass until sync has nothing left to do.
    func settle(_ rounds: Int = 12) async throws {
        await game.connectionChanged()
        for _ in 0..<rounds { clock.advance(1); await game.idle(); try await line.test("work"); try await Task.sleep(for: .milliseconds(15)) }
        await game.refresh()
    }
    var state: MachineState { game.screen.state }
}

@Suite(.enabled(if: server != nil && era == "foundation"), .serialized) @MainActor struct LiveServerTests {
    @Test func aGuestPlaysOfflineThenSyncs() async throws {
        let p = Handset("Phone"); p.line.connected = false
        try await p.open(); await p.play(30)
        #expect(await p.buy(.core) == .saved); #expect(await p.buy(.memory) == .saved)
        await p.play(120); #expect(p.game.screen.status == .onDevice)
        p.line.connected = true; try await p.settle()
        #expect(p.game.screen.status == .synced)
        #expect(p.state.cores == 2 && p.state.memory == 2)
        // The same save opens on a second phone after both sign in.
        try await p.game.signInWithApple(); try await p.settle()
        let q = Handset("iPad", person: p.person, clock: p.clock)
        try await q.open(); try await q.game.signInWithApple(); try await q.settle()
        await p.game.refresh()
        #expect(q.game.screen.status == .synced)
        #expect(q.state.cores == 2 && q.state.memory == 2)
        #expect(same(p, q))
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    // @spec CLI-SYNC-027, MCH-TIME-014
    @Test func withoutTheAppStoreAnOnlinePlayerJustSyncs() async throws {
        let p = Handset("Phone"); p.line.proof = false
        try await p.open(); await p.game.idle(); await p.play(600)
        #expect(await p.buy(.core) == .saved); let before = p.state
        try await p.settle()
        #expect(p.game.screen.status == .synced)
        #expect(p.state.cores == 2 && p.state.tick >= before.tick)
        #expect(p.line.wrong == [])
    }
    // @spec CLI-SYNC-014, CLI-SYNC-028, MCH-TIME-014
    @Test func withoutTheAppStoreAnOfflineStartIsExplainedFirst() async throws {
        let p = Handset("Phone"); p.line.proof = false; p.line.connected = false
        try await p.open(); await p.play(7200); #expect(await p.buy(.core) == .saved)
        p.line.connected = true; try await p.settle()
        #expect(p.game.screen.status == .onDevice)
        #expect(p.game.screen.offers.contains(.syncWithoutAppCheck))
        await p.play(3600)
        guard case .needsConfirmation(let losing) = try await p.game.syncWithoutAppCheck(confirmed: false) else { Issue.record("it did not ask"); return }
        #expect(losing.contains("2 hours"))
        let said = losing.components(separatedBy: "Operations go from ").last!.components(separatedBy: ",").first!
        #expect(try await p.game.syncWithoutAppCheck(confirmed: true) == .done); try await p.settle()
        #expect(p.game.screen.status == .synced)
        #expect((3600...3640).contains(p.state.tick), "\(p.state.tick) seconds, \(said)")
        #expect(p.state.cores == 2)
        #expect(p.line.wrong == [])
    }
    // @spec CLI-SYNC-028, MCH-TIME-014, CLI-REV-003
    @Test func aPurchaseThatNeedsTheMissingTimeIsConfirmedOnceEnoughHasPassed() async throws {
        let p = Handset("Phone"); p.line.proof = false; p.line.connected = false
        try await p.open(); await p.play(600); #expect(await p.buy(.core) == .saved); #expect(await p.buy(.core) == .saved)
        p.line.connected = true; try await p.settle()
        guard case .needsConfirmation(let losing) = try await p.game.syncWithoutAppCheck(confirmed: false) else { Issue.record("it did not ask"); return }
        #expect(losing.contains("compare"))
        #expect(try await p.game.syncWithoutAppCheck(confirmed: true) == .done); try await p.settle()
        #expect(p.game.screen.status == .review)
        #expect(p.state.cores == 3)
        await p.game.enterBackground(); p.clock.advance(700); await p.game.enterForeground(); try await p.settle(20)
        #expect(p.game.screen.status == .synced)
        #expect(p.state.cores == 3)
        #expect(p.line.wrong == [])
    }
    // @spec RANK-ENTRY-002, RANK-NAME-002, RANK-NAME-004, CLI-RANK-004
    @Test func everybodyIsRankedAfterTheFirstSync() async throws {
        let p = Handset("Phone"); try await p.open(); await p.play(60); #expect(await p.buy(.core) == .saved); try await p.settle()
        #expect(p.game.screen.status == .synced)
        await p.game.lookAtRanking()
        let mine = p.game.ranking.rows.first { $0.own }, name = try #require(p.game.ranking.name), own = try #require(mine)
        #expect(p.game.ranking.standing == .shown(own.number) && own.name == name && p.game.ranking.players >= 1 && p.game.ranking.trouble == nil)
        try await p.game.anotherName(); #expect(p.game.ranking.name != name)
        try await p.game.showInRanking(false); #expect(p.game.ranking.hidden && !p.game.ranking.rows.contains(where: \.own))
        try await p.game.showInRanking(true); await p.game.lookAtTop()
        #expect(p.game.ranking.top?.contains { $0.own && $0.name == p.game.ranking.name } == true)
        #expect(p.line.wrong == [])
    }
    @Test func theFurtherOfTwoSavesIsKeptAndTheOtherStaysRecoverable() async throws {
        let (p, q) = try await pair()
        p.line.connected = false; q.line.connected = false
        await p.play(20); await q.game.refresh()
        #expect(await p.buy(.core) == .saved)
        // The same upgrade was bought twice at the same price, so both cannot be kept.
        #expect(await q.buy(.memory) == .saved); #expect(await q.buy(.core) == .saved)
        q.line.connected = true; try await q.settle()
        p.line.connected = true; try await p.settle()
        #expect(q.game.screen.status == .synced)
        try await p.settle(); try await q.settle()
        let kept = p.state
        #expect(p.game.screen.status == .synced)
        #expect(p.state.cores == 3 && q.state.memory == kept.memory)
        let archive = try #require(try await p.game.recoverableSaves().first { !$0.onThisDevice })
        #expect(archive.deviceName == (kept.memory == 1 ? "iPad" : "Phone"))
        guard case .needsConfirmation = try await p.game.restore(archive.id, confirmed: false) else {
            Issue.record("Missing restore preview"); return
        }
        #expect(try await p.game.restore(archive.id, confirmed: true) == .done)
        try await p.settle()
        #expect(p.state.memory == 3 - kept.memory && p.state.cores == 3)
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    @Test func aLongAbsenceAndAnExpiredSignInStillSync() async throws {
        let p = Handset("Phone"); try await p.open(); await p.play(5); await p.buy(.core); try await p.settle()
        await p.game.enterBackground(); p.clock.advance(3 * 86_400); await p.game.enterForeground()
        #expect(p.game.screen.summary?.awaySeconds ?? 0 > 250_000)
        try await p.settle()
        #expect(p.game.screen.status == .synced)
        try await p.game.signInWithApple(); try await p.settle()
        #expect(try await p.game.deleteAccount(confirmed: true) == .done)
        #expect(p.game.screen.offers.contains(.eraseLocalSave))
        #expect(p.line.wrong == [])
    }
    /// Play whose confirmation was lost before signing out must arrive exactly once after signing in again.
    // @spec CLI-ACCT-018
    @Test func signingOutAndInAgainKeepsUnsentPlay() async throws {
        let p = Handset("Phone"); try await p.open(); await p.play(10); #expect(await p.buy(.core) == .saved); try await p.settle()
        try await p.game.signInWithApple(); try await p.settle()
        #expect(p.game.screen.status == .synced)
        await p.play(20); #expect(await p.buy(.memory) == .saved)
        p.line.loseReplies = true; p.clock.advance(1); await p.game.idle(); p.line.loseReplies = false
        #expect(p.game.screen.status == .onDevice)
        let old = try #require(try Vault(store: p.secrets).session(p.game.screen.saveId)).accessToken
        #expect(try await p.game.signOut(confirmed: true) == .done); try await p.settle()
        #expect(try await p.line.send(Request(method: "GET", path: "/v1/sync", headers: ["Authorization": "Bearer \(old)"])).status == 401)
        await p.play(20); #expect(await p.buy(.core) == .saved)
        try await p.game.signInWithApple(); try await p.settle(30)
        #expect(p.game.screen.status == .synced)
        #expect((p.state.cores, p.state.memory) == (3, 2))
        #expect(p.line.wrong == [])
    }
    @Test func aDamagedCloudSaveIsRestoredFromThePhone() async throws {
        let p = Handset("Phone"); try await p.open(); await p.play(10); #expect(await p.buy(.core) == .saved); try await p.settle()
        try await p.line.test("wipe")
        await p.play(20); #expect(await p.buy(.memory) == .saved)
        try await p.settle(90)
        #expect(p.game.screen.status == .synced)
        #expect((p.state.cores, p.state.memory) == (2, 2))
        #expect(p.line.wrong == [])
    }
    @Test func newRulesReachASaveWithoutAQuestion() async throws {
        let p = Handset("Phone"); try await p.open(); await p.play(10); #expect(await p.buy(.core) == .saved); try await p.settle()
        var rules = foundation; rules.catalogId = "live.\(UUID().uuidString.lowercased())"; rules.coreBase = "50"
        try await p.publish(rules.catalogId, canonical(rules))
        try await p.settle()
        #expect(p.game.screen.status == .synced)
        #expect(p.game.screen.panel.upgrades.first { $0.item == .core }?.price?.exact == "200")
        #expect(p.game.screen.notices.contains { if case .rulesChanged = $0 { true } else { false } })
        await p.play(30); #expect(await p.buy(.core) == .saved); try await p.settle()
        #expect(p.game.screen.status == .synced && p.state.cores == 3)
        #expect(p.line.wrong == [])
    }
    /// Two phones share a save while the network loses requests and replies and the app is sometimes killed.
    @Test(arguments: firstSeed..<(firstSeed + games)) func randomPlayOverABadNetwork(seed: Int) async throws {
        var dice = Dice(seed)
        let (p, q) = try await pair(), phones = [p, q]
        for x in phones { x.line.loss = 15 }
        for _ in 0..<16 {
            let x = dice.pick(phones)
            switch dice.below(12) {
            case 0...3: await x.play(dice.pick([3, 40, 200])); await x.buy(dice.pick([.core, .memory]))
            case 4: _ = await x.game.tap(.overclock)
            case 5: if let price = x.game.screen.panel.research?.price { _ = await x.game.tap(.research(quoted: price.exact)) }
            case 6: await x.game.enterBackground(); x.clock.advance(Double(dice.pick([5, 300, 9000]))); await x.game.enterForeground()
            case 7: x.line.connected.toggle()
            case 8: try await x.open() // The app was killed.
            case 9: try await x.settle(4)
            default: try await x.settle(2)
            }
        }
        try await agree(p, q, seed)
    }
}
/// Lets both phones finish syncing over a good network. They must end with the same save.
@MainActor private func agree(_ p: Handset, _ q: Handset, _ seed: Int) async throws {
    let phones = [p, q]
    for x in phones { x.line.connected = true; x.line.loss = 0 }
    for _ in 0..<6 {
        // A sign-in ends when the reply to its renewal is lost and the phone returns too late. The player then signs in again.
        for x in phones where x.game.screen.offers.contains(.signInWithApple) { try await x.game.signInWithApple() }
        for x in phones { try await x.settle(6) }
        if phones.allSatisfy({ $0.game.screen.status == .synced }) { break }
    }
    for x in phones { try await x.settle(3) }
    for x in phones { await x.game.refresh() }
    // One phone can send its last seconds right after the other looked. The other then hears of them the next time.
    for _ in 0..<3 where !same(p, q) { for x in phones { try await x.settle(3) }; for x in phones { await x.game.refresh() } }
    #expect(phones.map(\.game.screen.status) == [.synced, .synced], "seed \(seed)")
    #expect(same(p, q), "seed \(seed): \(p.state) \(q.state)")
    #expect(p.state.tick <= Int(p.clock.truth.timeIntervalSince(TestClock.start)), "time is never invented, seed \(seed)")
    #expect(p.line.wrong == [] && q.line.wrong == [], "seed \(seed)")
}
/// Phones round to whole seconds on their own, so one can be a second ahead. With equal time everything is equal.
@MainActor private func same(_ p: Handset, _ q: Handset) -> Bool {
    let a = p.state, b = q.state
    return a.tick == b.tick ? a == b : abs(a.tick - b.tick) == 1 && Item.fixed.allSatisfy { a.level($0) == b.level($0) } && a.researchLevel == b.researchLevel && a.research == b.research && a.upgrades == b.upgrades && a.designs == b.designs && a.companions == b.companions && a.networks?.pairs == b.networks?.pairs && a.skills == b.skills && a.orders == b.orders && a.rebuild == b.rebuild
}
/// Two signed-in phones with one save on the first rules.
@MainActor private func pair() async throws -> (Handset, Handset) {
    let p = Handset("Phone"); try await p.open(); await p.play(10); #expect(await p.buy(.core) == .saved); try await p.settle(3); try await p.game.signInWithApple(); try await p.settle()
    let q = Handset("iPad", person: p.person, clock: p.clock); try await q.open(); try await q.game.signInWithApple(); try await q.settle()
    try #require([p, q].map(\.game.screen.status) == [.synced, .synced])
    return (p, q)
}

/// The same app and server with the Machines rules published. Needs its own server, because rules never go back.
@Suite(.enabled(if: server != nil && era == "machines"), .serialized) @MainActor struct LiveMachinesTests {
    // @spec CLI-UI-031, CAT-MIG-015
    @Test func anUpdatedAppMovesTheSaveAndTheOtherPhoneFollows() async throws {
        let (p, q) = try await pair()
        await p.play(1500); try await p.settle()
        #expect(p.state.has("logicGate"))
        try await p.publish("machines.1", Catalog.bundled()[1]); try await p.settle()
        // The old app keeps playing and says why it does not sync.
        #expect(p.state.stateVersion == 1)
        #expect(p.game.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        await p.play(30); #expect(await p.buy(.memory) == .saved)
        let before = p.state
        for x in [p, q] { x.update(); try await x.open(); try await x.settle() }
        for x in [p, q] { await x.game.refresh() } // The clock went on while the other phone was syncing.
        for x in [p, q] {
            #expect(x.game.screen.status == .synced)
            #expect(x.state.stateVersion == 2)
            #expect(x.game.screen.card?.kind == .newRules, "\(x.name)")
        }
        #expect((p.state.cores, p.state.memory) == (before.cores, before.memory))
        #expect(same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    @Test func aNewSaveStartsOnTheNewRulesAndReachesItsStages() async throws {
        let p = Handset("Phone"); p.update(); try await p.open(); try await p.publish("machines.1", Catalog.bundled()[1])
        try await p.settle()
        #expect(p.state.stateVersion == 2)
        for _ in 0..<60 where !p.state.has("adder") { await p.play(120); for u in p.game.rows where u.available { await p.buy(u.item) } }
        #expect(p.state.has("adder"))
        try await p.settle()
        #expect(p.game.screen.status == .synced)
        p.game.buy(.max)
        await p.play(60)
        let row = try p.game.row(.memory); #expect(row.levels > 1)
        #expect(await p.game.tap(.buy(.memory, levels: row.levels, quoted: row.price!.exact)) == .saved)
        #expect(await p.game.tap(.plan(order: ["parallelism"])) == .saved)
        try await p.settle()
        #expect(p.game.screen.status == .synced)
        #expect(p.line.wrong == [])
    }
    /// Like the random play on the first rules, with everything the new ones offer. The rules change in the middle and each phone updates when it likes.
    @Test(arguments: firstSeed..<(firstSeed + games)) func randomPlayOverABadNetwork(seed: Int) async throws {
        var dice = Dice(seed)
        let owner = Handset("Owner"); try await owner.publish("foundation.1", canonical(foundation))
        let (p, q) = try await pair(), phones = [p, q]
        for x in phones { x.line.loss = 15 }
        for step in 0..<30 {
            if step == 6 { try await owner.publish("machines.1", Catalog.bundled()[1]) }
            let x = dice.pick(phones), panel = x.game.screen.panel
            switch dice.below(14) {
            case 0...4:
                await x.play(dice.pick([3, 40, 600])); x.game.buy(dice.pick(Batch.allCases))
                let row = dice.pick(x.game.rows); if let price = row.price { _ = await x.game.tap(.buy(row.item, levels: row.levels, quoted: price.exact)) }
            case 5: _ = await x.game.tap(.overclock)
            case 6:
                let project = panel.research ?? (panel.projects.isEmpty ? nil : dice.pick(panel.projects))
                if let project, let price = project.price { _ = await x.game.tap(.research(project.feature, quoted: price.exact)) }
            case 7: if let plan = panel.plan { _ = await x.game.tap(plan.order.isEmpty ? .plan(order: plan.several ? panel.projects.map(\.feature) : ["parallelism"]) : .stopPlan) }
            case 8: await x.game.enterBackground(); x.clock.advance(Double(dice.pick([5, 300, 9000]))); await x.game.enterForeground()
            case 9: x.line.connected.toggle()
            case 10: if step > 6 { x.update() }; try await x.open() // The app was killed, perhaps by its update.
            case 11: try await x.settle(4)
            default: try await x.settle(2)
            }
        }
        for x in phones where x.build == 1 { x.update(); try await x.open() }
        try await agree(p, q, seed)
        #expect(p.state.stateVersion == 2)
    }
}

/// The same with the rules that have designs. Its server starts on the first rules too, and a save can come from either of the older ones.
@Suite(.enabled(if: server != nil && era == "designs"), .serialized) @MainActor struct LiveDesignsTests {
    // @spec CLI-UI-031, CLI-UI-070, CAT-MIG-015
    @Test(arguments: [false, true]) func anUpdatedAppMovesTheSaveAndTheOtherPhoneFollows(_ skipping: Bool) async throws {
        let owner = Handset("Owner"); try await owner.publish("foundation.1", canonical(foundation))
        let (p, q) = try await pair()
        await p.play(1500); try await p.settle()
        try await p.publish("machines.1", Catalog.bundled()[1])
        // One pair keeps the first app the whole time and skips a set of rules.
        if !skipping { for x in [p, q] { x.update(); try await x.open(); try await x.settle() }; await p.play(600); #expect(await p.buy(.core) == .saved); try await p.settle(); try await q.settle(); p.game.closeCard(); q.game.closeCard() }
        try await p.publish("machines.2", Catalog.bundled()[2]); try await p.settle()
        #expect(p.state.stateVersion == (skipping ? 1 : 2))
        #expect(p.game.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        await p.play(30); #expect(await p.buy(.memory) == .saved)
        let before = p.state, rate = p.game.screen.panel.rate
        for x in [p, q] { x.update("designs"); try await x.open(); try await x.settle() }
        for x in [p, q] { await x.game.refresh() }
        for x in [p, q] {
            #expect(x.game.screen.status == .synced)
            #expect(x.state.stateVersion == 3)
            #expect(x.game.screen.card?.kind == .newRules, "\(x.name)")
        }
        #expect((p.state.cores, p.state.memory) == (before.cores, before.memory))
        #expect(Digits.atLeast(p.game.screen.panel.rate.exact, rate.exact))
        #expect(same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    @Test func aNewSaveBuildsDesignsAndSyncsThem() async throws {
        let p = Handset("Phone"); p.update("designs"); try await p.open(); try await p.publish("machines.2", Catalog.bundled()[2]); try await p.settle()
        #expect(p.state.stateVersion == 3)
        for _ in 0..<120 where !p.state.has("adder") || p.state.designs.count < 3 {
            await p.play(120)
            for u in p.game.rows + (p.game.screen.panel.designs?.rows ?? []) where u.available { _ = await p.game.tap(.buy(u.item, quoted: u.price!.exact)) }
        }
        #expect(p.state.has("adder") && p.state.designs.count >= 3)
        p.game.buy(.next); await p.play(600)
        let row = try p.game.row(.memory)
        if row.available { #expect(await p.game.tap(.buy(.memory, levels: row.levels, quoted: row.price!.exact)) == .saved) }
        try await p.settle()
        #expect(p.game.screen.status == .synced)
        #expect(p.line.wrong == [])
    }
    /// Like the random play on the Machines rules, with designs. The rules change in the middle and each phone updates when it likes.
    @Test(arguments: firstSeed..<(firstSeed + games)) func randomPlayOverABadNetwork(seed: Int) async throws {
        var dice = Dice(seed)
        let owner = Handset("Owner")
        if !Handset.published("machines.1") { try await owner.publish("machines.1", Catalog.bundled()[1]) } // The older rules were live first, as on the real server.
        try await owner.publish("foundation.1", canonical(foundation))
        let (p, q) = try await pair(), phones = [p, q]
        if seed % 2 == 0 { try await owner.publish("machines.1", Catalog.bundled()[1]); for x in phones { x.update(); try await x.open(); try await x.settle() } }
        for x in phones { x.line.loss = 15 }
        for step in 0..<34 {
            if step == 6 { try await owner.publish("machines.2", Catalog.bundled()[2]) }
            let x = dice.pick(phones), panel = x.game.screen.panel
            switch dice.below(14) {
            case 0...4:
                await x.play(dice.pick([3, 40, 600, 3000])); x.game.buy(dice.pick(Batch.allCases))
                let row = dice.pick(x.game.rows + (x.game.screen.panel.designs?.rows ?? [])); if let price = row.price { _ = await x.game.tap(.buy(row.item, levels: row.levels, quoted: price.exact)) }
            case 5: _ = await x.game.tap(.overclock)
            case 6:
                let project = panel.research ?? (panel.projects.isEmpty ? nil : dice.pick(panel.projects))
                if let project, let price = project.price { _ = await x.game.tap(.research(project.feature, quoted: price.exact)) }
            case 7: if let plan = panel.plan { _ = await x.game.tap(plan.order.isEmpty ? .plan(order: plan.several ? panel.projects.map(\.feature) : ["parallelism"]) : .stopPlan) }
            case 8: await x.game.enterBackground(); x.clock.advance(Double(dice.pick([5, 300, 9000]))); await x.game.enterForeground()
            case 9: x.line.connected.toggle()
            case 10: if step > 6 { x.update("designs") }; try await x.open() // The app was killed, perhaps by its update.
            case 11: try await x.settle(4)
            default: try await x.settle(2)
            }
        }
        for x in phones where x.build < 20_261_224 { x.update("designs"); try await x.open() }
        try await agree(p, q, seed)
        #expect(p.state.stateVersion == 3)
    }
}
/// The same with the rules that have skills. A save can come from any of the older ones.
@Suite(.enabled(if: server != nil && era == "skills"), .serialized) @MainActor struct LiveSkillsTests {
    /// The older rules were live first, as on the real server.
    private func history(_ owner: Handset) async throws {
        for (i, id) in ["machines.1", "machines.2"].enumerated() where !Handset.published(id) { try await owner.publish(id, Catalog.bundled()[i + 1]) }
        try await owner.publish("foundation.1", canonical(foundation))
    }
    /// Every skill that can be learned now.
    private func open(_ x: Handset) -> [SkillRow] { (x.game.screen.tree?.branches ?? []).flatMap(\.places).flatMap(\.skills).filter { $0.standing == .available } }
    // @spec CLI-UI-031, CAT-MIG-015, CAT-MIG-020
    @Test(arguments: [false, true]) func anUpdatedAppMovesTheSaveAndTheOtherPhoneFollows(_ skipping: Bool) async throws {
        let owner = Handset("Owner"); try await history(owner)
        let (p, q) = try await pair()
        await p.play(1500); try await p.settle()
        // One pair keeps the first app the whole time and skips two sets of rules.
        if !skipping {
            try await p.publish("machines.2", Catalog.bundled()[2])
            for x in [p, q] { x.update("designs"); try await x.open(); try await x.settle() }
            await p.play(600); #expect(await p.buy(.core) == .saved); try await p.settle(); try await q.settle(); p.game.closeCard(); q.game.closeCard()
        }
        try await p.publish("machines.3", Catalog.bundled()[3]); try await p.settle()
        #expect(p.state.stateVersion == (skipping ? 1 : 3))
        #expect(p.game.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        await p.play(30); #expect(await p.buy(.memory) == .saved)
        let before = p.state, rate = p.game.screen.panel.rate
        for x in [p, q] { x.update("skills"); try await x.open(); try await x.settle() }
        for x in [p, q] { await x.game.refresh() }
        for x in [p, q] {
            #expect(x.game.screen.status == .synced)
            #expect(x.state.stateVersion == 4)
            #expect(x.game.screen.card?.kind == .newRules, "\(x.name)")
        }
        #expect((p.state.cores, p.state.memory) == (before.cores, before.memory))
        #expect(Digits.atLeast(p.game.screen.panel.rate.exact, rate.exact))
        #expect(same(p, q), "\(p.state) \(q.state)")
        // The gentler prices reach an app that knows them. The other one plays on and asks for the update.
        try await p.publish("machines.4", Catalog.bundled()[4]); p.update("gentle"); try await p.open()
        for x in [p, q, p, q] { try await x.settle(); await x.game.refresh() }
        #expect(p.state.unlocks.count == q.state.unlocks.count && p.game.rules?.catalog.catalogId == "machines.4")
        q.update("gentle"); try await q.open(); try await q.settle()
        for x in [p, q] { await x.game.refresh() } // The clock went on while the other phone was syncing.
        #expect(q.game.rules?.catalog.catalogId == "machines.4" && q.game.screen.status == .synced && same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    // @spec CLI-TREE-014, CLI-SYNC-030
    @Test func aSkillLearnedOnOnePhoneIsLearnedOnTheOther() async throws {
        let (p, q) = try await learners()
        p.game.openSkills()
        let skill = try #require(open(p).first)
        #expect(await p.game.tap(.learn(skill.item, quoted: skill.cost)) == .saved)
        await p.game.closeSkills(); try await p.settle(); try await q.settle(); await p.game.refresh(); await q.game.refresh()
        #expect(p.game.screen.status == .synced && q.game.screen.status == .synced)
        #expect(q.state.skills.map(\.item) == [skill.item.rawValue])
        #expect(same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    /// Two signed-in phones on the rules with skills that have enough Insights for a first skill.
    private func learners() async throws -> (Handset, Handset) {
        let owner = Handset("Owner"); try await history(owner)
        let (p, q) = try await pair()
        try await owner.publish("machines.3", Catalog.bundled()[3])
        for x in [p, q] { x.update("skills"); try await x.open(); try await x.settle(); x.game.closeCard() }
        p.game.buy(.max)
        for _ in 0..<60 where p.state.insights < 2 {
            await p.play(300)
            for item in (p.game.rows + p.game.screen.panel.sections.flatMap(\.rows) + (p.game.screen.panel.designs?.rows ?? [])).filter(\.available).map(\.item).reversed() {
                let now = p.game.rows + p.game.screen.panel.sections.flatMap(\.rows) + (p.game.screen.panel.designs?.rows ?? [])
                if let u = now.first(where: { $0.item == item && $0.available }) { _ = await p.game.tap(.buy(item, levels: u.levels, quoted: u.price!.exact)) }
            }
        }
        try #require(p.state.insights >= 2)
        try await p.settle(); try await q.settle()
        return (p, q)
    }
    /// Like the random play on the rules with designs, with skills, orders and rebuilding.
    @Test(arguments: firstSeed..<(firstSeed + games)) func randomPlayOverABadNetwork(seed: Int) async throws {
        var dice = Dice(seed)
        let owner = Handset("Owner"); try await history(owner)
        let (p, q) = try await pair(), phones = [p, q]
        if seed % 2 == 0 { try await owner.publish("machines.2", Catalog.bundled()[2]); for x in phones { x.update("designs"); try await x.open(); try await x.settle() } }
        for x in phones { x.line.loss = 15 }
        for step in 0..<44 {
            if step == 6 { try await owner.publish("machines.3", Catalog.bundled()[3]) }
            if step == 24 { try await owner.publish("machines.4", Catalog.bundled()[4]) }
            let x = dice.pick(phones), panel = x.game.screen.panel
            switch dice.below(18) {
            case 0...4:
                await x.play(dice.pick([3, 40, 600, 3000])); x.game.buy(dice.pick(Batch.allCases))
                let row = dice.pick(x.game.rows + (x.game.screen.panel.designs?.rows ?? [])); if let price = row.price { _ = await x.game.tap(.buy(row.item, levels: row.levels, quoted: price.exact)) }
            case 5: _ = await x.game.tap(.overclock)
            case 6:
                let project = panel.research ?? (panel.projects.isEmpty ? nil : dice.pick(panel.projects))
                if let project, let price = project.price { _ = await x.game.tap(.research(project.feature, quoted: price.exact)) }
            case 7: if let plan = panel.plan { _ = await x.game.tap(plan.order.isEmpty ? .plan(order: plan.several ? panel.projects.map(\.feature) : ["parallelism"]) : .stopPlan) }
            case 8: await x.game.enterBackground(); x.clock.advance(Double(dice.pick([5, 300, 9000]))); await x.game.enterForeground()
            case 9: x.line.connected.toggle()
            case 10: if step > 6 { x.update(step > 24 ? "gentle" : "skills") }; try await x.open() // The app was killed, perhaps by its update.
            case 11: try await x.settle(4)
            case 12, 13:
                x.game.openSkills(); let all = open(x)
                if !all.isEmpty { let skill = dice.pick(all); _ = await x.game.tap(.learn(skill.item, quoted: skill.cost)) }
                await x.game.closeSkills()
            case 14:
                // The app only swaps the ends of a branch. The server must take every kind of rebuild, so this drops skills at random, last ones first.
                var kept = x.state.skills
                for skill in x.state.skills.reversed() where dice.chance(60) { if let book = x.game.rules?.catalog, case .skills(let c) = book, let places = c.tree.first(where: { $0.places.joined().contains { $0.item == skill.item } })?.places, let at = places.firstIndex(where: { $0.contains { $0.item == skill.item } }), !places.dropFirst(at + 1).joined().contains(where: { k in kept.contains { $0.item == k.item } }) { kept.removeAll { $0.item == skill.item } } }
                if x.state.rebuild, !kept.isEmpty { _ = await x.game.tap(.swap(kept.map { Item($0.item) }, quoted: kept.reduce(0) { $0 + $1.cost })) }
            case 15: if x.state.skills.contains(where: { $0.item == "orders" }) { _ = await x.game.tap(.orders(dice.pick([.parts(dice.chance(50)), .upgrades(dice.chance(50)), .designs(dice.chance(50)), .reserve(dice.pick(OrdersPanel.reserves))]))) }
            default: try await x.settle(2)
            }
        }
        for x in phones where x.build < 30_000_020 { x.update("gentle"); try await x.open() }
        try await agree(p, q, seed)
        #expect(p.state.stateVersion == 4)
    }
}
/// The same with the rules that have links, jobs, Challenges and Breakthroughs. A save can come from any of the older ones.
@Suite(.enabled(if: server != nil && era == "networks"), .serialized) @MainActor struct LiveNetworksTests {
    /// The older rules were live first, as on the real server.
    private func history(_ owner: Handset) async throws {
        for (i, id) in ["machines.1", "machines.2", "machines.3", "machines.4"].enumerated() where !Handset.published(id) { try await owner.publish(id, Catalog.bundled()[i + 1]) }
        try await owner.publish("machines.4", Catalog.bundled()[4])
    }
    // @spec CLI-UI-031, CAT-MIG-015, CAT-MIG-020, MCH-POS-009
    @Test func anUpdatedAppMovesTheSaveAndTheOtherPhoneFollows() async throws {
        let owner = Handset("Owner"); try await history(owner)
        let (p, q) = try await pair()
        for x in [p, q] { x.update("gentle"); try await x.open(); try await x.settle(); x.game.closeCard() }
        await p.play(1500); #expect(try await p.game.take(.core) == .saved); try await p.settle(); try await q.settle()
        try await p.publish("networks.1", Catalog.bundled()[5]); try await p.settle()
        // The app of before plays on and asks for the update.
        #expect(p.state.stateVersion == 4)
        #expect(p.game.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        await p.play(30); #expect(try await p.game.take(.memory) == .saved); try await p.settle()
        let before = p.state, rate = p.game.screen.panel.rate
        p.update("networks"); try await p.open()
        for x in [p, q, p, q] { try await x.settle(); await x.game.refresh() }
        #expect(p.state.stateVersion == 5 && p.game.screen.status == .synced && p.game.screen.card?.kind == .newRules)
        #expect(q.state.stateVersion == 4)
        #expect([Item.core, .memory].allSatisfy { p.state.level($0) == before.level($0) } && p.state.steps >= before.steps && p.state.insights >= before.insights)
        #expect(Digits.atLeast(p.game.screen.panel.rate.exact, rate.exact))
        q.update("networks"); try await q.open(); try await q.settle()
        for x in [p, q] { await x.game.refresh() }
        #expect(q.state.stateVersion == 5 && q.game.screen.status == .synced && same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    // @spec CLI-UI-135, CAT-MIG-015, CAT-MIG-034
    @Test func fixedPricesReachBothPhones() async throws {
        let owner = Handset("Owner"); try await history(owner); try await owner.publish("networks.1", Catalog.bundled()[5])
        let p = Handset("Phone"); p.update("networks"); try await p.open(); await p.play(5); #expect(try await p.game.take(.core) == .saved); try await p.settle(3); try await p.game.signInWithApple(); try await p.settle()
        let q = Handset("iPad", person: p.person, clock: p.clock); q.update("networks"); try await q.open(); try await q.game.signInWithApple(); try await q.settle()
        await p.play(3000); #expect(try await p.game.take(.core) == .saved); try await p.settle(); try await q.settle()
        try await p.publish("networks.2", Catalog.bundled()[6]); try await p.settle()
        #expect(p.state.stateVersion == 5 && p.game.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        await p.play(30); #expect(try await p.game.take(.memory) == .saved); try await p.settle()
        let before = p.state, rate = p.game.screen.panel.rate
        p.update("fixed"); try await p.open()
        for x in [p, q, p, q] { try await x.settle(); await x.game.refresh() }
        #expect(p.state.stateVersion == 6 && q.state.stateVersion == 5 && p.game.screen.status == .synced)
        #expect(p.game.screen.card.map { $0.kind == .newRules && $0.text.contains("no longer raises prices") } == true)
        #expect(p.state.priceLevel == "1" && Digits.atLeast(p.state.networks!.cores, Digits.times(before.networks!.cores, 20)) && Digits.atLeast(p.game.screen.panel.rate.exact, rate.exact))
        q.update("fixed"); try await q.open(); try await q.settle()
        for x in [p, q] { await x.game.refresh() }
        #expect(q.state.stateVersion == 6 && q.game.screen.status == .synced && same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    /// Buys as many as the key says now.
    private func grab(_ item: Item, _ x: Handset) async {
        let panel = x.game.screen.panel
        if let u = (panel.sections.flatMap(\.rows) + (panel.designs?.rows ?? [])).first(where: { $0.item == item && $0.available }) { _ = await x.game.tap(.take(item, count: u.count ?? String(u.levels), quoted: u.price?.exact ?? "0")) }
    }
    /// Two new players' phones on networks.3: networks.2 with so many Cycles at the start that every stage comes within a few purchases.
    private func rich(_ owner: Handset) async throws -> (Handset, Handset) {
        var object = try JSONSerialization.jsonObject(with: Catalog.bundled()[6]) as! JSON
        object["catalogId"] = "networks.3"; object["startCycles"] = "1" + String(repeating: "0", count: 98)
        let bytes = try canonical(JSONDecoder().decode(NetworksCatalog.self, from: JSONSerialization.data(withJSONObject: object)))
        for (i, id) in ["networks.1", "networks.2"].enumerated() where !Handset.published(id) { try await owner.publish(id, Catalog.bundled()[i + 5]) }
        try await owner.publish("networks.3", bytes)
        let p = Handset("Phone"); p.update("fixed"); p.ships.append(bytes); try await p.open(); await p.play(5); #expect(try await p.game.take(.core) == .saved); try await p.settle(3); try await p.game.signInWithApple(); try await p.settle()
        let q = Handset("iPad", person: p.person, clock: p.clock); q.update("fixed"); q.ships.append(bytes); try await q.open(); try await q.game.signInWithApple(); try await q.settle()
        try #require([p, q].map(\.game.screen.status) == [.synced, .synced])
        try #require(p.game.rules?.catalog.catalogId == "networks.3" && q.game.rules?.catalog.catalogId == "networks.3")
        return (p, q)
    }
    /// Like the random play on the rules with skills, with huge numbers, links, jobs and Breakthroughs.
    @Test(arguments: firstSeed..<(firstSeed + games)) func randomPlayOverABadNetwork(seed: Int) async throws {
        var dice = Dice(seed)
        let owner = Handset("Owner"); try await history(owner)
        let (p, q) = try await rich(owner), phones = [p, q]
        // Every upgrade as far as it goes and then the next doubling of every part leads to the first links and jobs. The second phone then takes over that save.
        for _ in 0..<80 where !p.state.has("dataCenter") {
            await p.play(60); let parts: [Item] = [.core, .memory, .supply, .link]
            for part in [false, true] {
                p.game.buy(part ? .next : .max)
                for row in p.game.screen.panel.sections.flatMap(\.rows).filter({ $0.available && parts.contains($0.item) == part }) { await grab(row.item, p) }
            }
        }
        try #require(p.state.has("dataCenter"), "\(p.state.unlocks.last?.feature ?? "")")
        try await p.settle(); try await q.settle()
        for x in phones { x.line.loss = 15 }
        var jobs = 0
        for _ in 0..<60 {
            let x = dice.pick(phones), panel = x.game.screen.panel
            switch dice.below(20) {
            case 0...6:
                await x.play(dice.pick([3, 40, 600, 3000])); x.game.buy(dice.pick(Batch.allCases))
                for _ in 0..<4 {
                    let rows = (x.game.screen.panel.sections.flatMap(\.rows) + (x.game.screen.panel.designs?.rows ?? [])).filter(\.available)
                    if !rows.isEmpty { await grab(dice.pick(rows).item, x) }
                }
            case 7: _ = await x.game.tap(.overclock)
            case 8: if !panel.projects.isEmpty { let project = dice.pick(panel.projects); if let price = project.price { _ = await x.game.tap(.research(project.feature, quoted: price.exact)) } }
            case 9: if let plan = panel.plan { _ = await x.game.tap(plan.order.isEmpty ? .plan(order: panel.projects.map(\.feature)) : .stopPlan) }
            case 10: await x.game.enterBackground(); x.clock.advance(Double(dice.pick([5, 300, 9000]))); await x.game.enterForeground()
            case 11: x.line.connected.toggle()
            case 12: try await x.open() // The app was killed.
            case 13, 14:
                x.game.openSkills(); let all = (x.game.screen.tree?.branches ?? []).flatMap(\.places).flatMap(\.skills).filter { $0.standing == .available }
                if !all.isEmpty { let skill = dice.pick(all); _ = await x.game.tap(.learn(skill.item, quoted: skill.cost)) }
                await x.game.closeSkills()
            case 15, 16: if let offer = x.game.screen.hub.jobs.offers.first, await x.game.tap(.startJob(offer.item, pay: offer.pay)) == .saved { jobs += 1 }
            case 17: let open = x.game.screen.hub.breakthroughs.open; if !open.isEmpty { _ = await x.game.tap(.breakthrough(dice.pick(open).item, offered: open.map(\.item))) }
            case 18: if x.state.skills.contains(where: { $0.item == "autoJobs" }) { _ = await x.game.tap(.nextJob(dice.chance(50))) }
            default: try await x.settle(2)
            }
        }
        try await agree(p, q, seed)
        #expect(p.state.stateVersion == 6 && p.state.has("dataCenter"), "seed \(seed)")
        if trace { print("seed", seed, "jobs", jobs, "stages", p.state.unlocks.count, "skills", p.state.skills.count) }
    }
}
/// The same with the rules that have companions and pairs, with those that have outposts, with those that have universes, with the big tree, with perks, with Daily, with seasons and with XP.
private let lateEras = ["fixed", "awakening", "expansion", "infinite", "tree", "perks", "daily", "season", "xp"], lateEra = lateEras.firstIndex(of: era) ?? 0
@Suite(.enabled(if: server != nil && lateEra > 0), .serialized) @MainActor struct LiveAwakeningTests {
    private static let far = lateEra > 1, last = lateEra > 2, big = lateEra > 3, perky = lateEra > 4, daily = lateEra > 5, seasonal = lateEra > 6, earns = lateEra > 7, old = earns ? "season" : seasonal ? "daily" : daily ? "perks.2" : perky ? "tree" : big ? "infinite.3" : lateEras[max(lateEra, 1) - 1], new = lateEras[max(lateEra, 1)], version = earns ? 13 : seasonal ? 12 : daily ? 11 : min(10, 6 + max(lateEra, 1)), first = earns ? "season.2" : new + ".1", past = earns ? 12 : seasonal ? 11 : perky ? 10 : version - 1
    private func catalog() throws -> Data { try Catalog.bundled()[Self.earns ? 18 : Self.seasonal ? 17 : Self.daily ? 16 : Self.perky ? 14 : Self.big ? 12 : Self.version] }
    private func history(_ owner: Handset) async throws {
        for (i, id) in ["machines.1", "machines.2", "machines.3", "machines.4", "networks.1", "networks.2"].enumerated() where !Handset.published(id) { try await owner.publish(id, Catalog.bundled()[i + 1]) }
        try await owner.publish("networks.2", Catalog.bundled()[6])
        for (i, name) in lateEras.enumerated().dropFirst().prefix(min(3, max(lateEra, 1) - 1)) { try await owner.publish(name + ".1", Catalog.bundled()[6 + i]) }
        if Self.big { for i in 2...3 { try await owner.publish("infinite.\(i)", Catalog.bundled()[8 + i]) } }
        if Self.perky { for i in 1...2 { try await owner.publish("tree.\(i)", Catalog.bundled()[11 + i]) } }
        if Self.daily { for i in 1...2 { try await owner.publish("perks.\(i)", Catalog.bundled()[13 + i]) } }
        if Self.seasonal { try await owner.publish("daily.1", Catalog.bundled()[16]) }
        if Self.earns { try await owner.publish("season.1", Catalog.bundled()[17]) }
    }
    // @spec CLI-UI-135, CAT-MIG-015, CAT-MIG-035
    @Test func theNewRulesReachBothPhones() async throws {
        let owner = Handset("Owner"); try await history(owner)
        let p = Handset("Phone"); p.update(Self.old); try await p.open(); await p.play(5); #expect(try await p.game.take(.core) == .saved); try await p.settle(3); try await p.game.signInWithApple(); try await p.settle()
        let q = Handset("iPad", person: p.person, clock: p.clock); q.update(Self.old); try await q.open(); try await q.game.signInWithApple(); try await q.settle()
        await p.play(3000); #expect(try await p.game.take(.core) == .saved); try await p.settle(); try await q.settle()
        try await p.publish(Self.first, catalog()); try await p.settle()
        // The app of before plays on and asks for the update.
        #expect(p.state.stateVersion == Self.past && p.game.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        await p.play(30); #expect(try await p.game.take(.memory) == .saved); try await p.settle()
        let before = p.state, rate = p.game.screen.panel.rate
        p.update(Self.new); try await p.open()
        for x in [p, q, p, q] { try await x.settle(); await x.game.refresh() }
        #expect(p.state.stateVersion == Self.version && q.state.stateVersion == Self.past && p.game.screen.status == .synced)
        #expect([Item.core, .memory].allSatisfy { p.state.level($0) == before.level($0) } && p.state.steps >= before.steps && Digits.atLeast(p.game.screen.panel.rate.exact, rate.exact))
        q.update(Self.new); try await q.open(); try await q.settle()
        for x in [p, q] { await x.game.refresh() }
        #expect(q.state.stateVersion == Self.version && q.game.screen.status == .synced && same(p, q), "\(p.state) \(q.state)")
        #expect(p.line.wrong == [] && q.line.wrong == [])
    }
    /// Two new players' phones on a second catalog with so many Cycles at the start that companions, outposts or universes come within a few purchases.
    private func rich(_ owner: Handset) async throws -> (Handset, Handset) {
        var object = try JSONSerialization.jsonObject(with: catalog()) as! JSON
        object["catalogId"] = Self.new + ".2"; object["startCycles"] = "1" + String(repeating: "0", count: Self.last ? 250 : Self.far ? 240 : 170)
        if Self.last {
            // The first rules hold at most 256 digits, so nobody can start richer. The last stages stand closer together instead, ten times apart, and the universes are small enough to fill a star.
            var stages = object["stages"] as! [JSON], zeros = 215, universes = object["universes"] as! JSON
            for i in stages.indices.drop(while: { stages[$0]["feature"] as? String != "matrioshkaBrain" }) {
                if stages[i]["feature"] as? String != "matrioshkaBrain" { stages[i]["operations"] = "1" + String(repeating: "0", count: zeros); zeros += 1 }
                stages[i]["steps"] = (stages[i]["steps"] as! [JSON]).map { step in var s = step; s["operations"] = "1" + String(repeating: "0", count: zeros); zeros += 1; return s }
            }
            universes["first"] = (universes["first"] as! [[Int]]).indices.map { [1, 222 + $0] }; universes["stars"] = (universes["stars"] as! [[Int]]).indices.map { [1, 250 + 10 * $0] }
            object["stages"] = stages; object["universes"] = universes
        }
        if Self.seasonal {
            // A season that no app knows comes first: one week, a level for each goal or 50 XP, rewards of all kinds.
            var pass = object["pass"] as! JSON; let level = { (at: Int) -> JSON in [Self.earns ? "xp" : "goals": Self.earns ? 50 : 1, "free": at == 9 ? ["medal": true] : at % 3 == 0 ? ["steps": 2] : ["seconds": 600]] }
            pass["tracks"] = (pass["tracks"] as! [JSON]) + [["item": "short", "weeks": 1, "levels": (1...10).map(level), "extra": [Self.earns ? "xp" : "goals": Self.earns ? 100 : 2, "free": ["steps": 1]]]]
            pass["seasons"] = [["item": "frost", "name": "Frost", "color": "9fe8ff", "light": "e4f9ff", "track": "short"]] + (pass["seasons"] as! [JSON]); object["pass"] = pass
        }
        let bytes = try canonical(JSONDecoder().decode(NetworksCatalog.self, from: JSONSerialization.data(withJSONObject: object)))
        if !Handset.published(Self.first) { try await owner.publish(Self.first, catalog()) }
        try await owner.publish(Self.new + ".2", bytes)
        let p = Handset("Phone"); p.update(Self.new); p.ships.append(bytes); try await p.open(); await p.play(5); #expect(try await p.game.take(.core) == .saved); try await p.settle(3); try await p.game.signInWithApple(); try await p.settle()
        let q = Handset("iPad", person: p.person, clock: p.clock); q.update(Self.new); q.ships.append(bytes); try await q.open(); try await q.game.signInWithApple(); try await q.settle()
        try #require([p, q].map(\.game.screen.status) == [.synced, .synced])
        try #require(p.game.rules?.catalog.catalogId == Self.new + ".2" && q.game.rules?.catalog.catalogId == Self.new + ".2")
        return (p, q)
    }
    private func shop(_ x: Handset) async {
        for part in [false, true] {
            x.game.buy(part ? .next : .max)
            let all = x.game.screen.panel.sections.flatMap(\.rows) + (x.game.screen.panel.designs?.rows ?? []), parts: [Item] = [.core, .memory, .supply, .link]
            for row in all where row.available && parts.contains(row.item) == part {
                guard let u = (x.game.screen.panel.sections.flatMap(\.rows) + (x.game.screen.panel.designs?.rows ?? [])).first(where: { $0.item == row.item && $0.available }) else { continue }
                _ = await x.game.tap(.take(u.item, count: u.count ?? String(u.levels), quoted: u.price?.exact ?? "0"))
            }
        }
    }
    /// Companions, jobs that train them, the next job, and pairs, from two phones over a line that loses requests.
    @Test(arguments: firstSeed..<(firstSeed + games)) func randomPlayWithCompanions(seed: Int) async throws {
        var dice = Dice(seed)
        let owner = Handset("Owner"); try await history(owner)
        let (p, q) = try await rich(owner), phones = [p, q]
        for _ in 0..<200 where Self.last ? p.game.screen.hub.universes.next == nil : Self.far ? p.game.screen.hub.outposts.ready == nil : p.state.companions.count < 2 { await p.play(Self.last ? 300 : 60); await shop(p) }
        if Self.far {
            let place = try #require(p.game.screen.hub.outposts.ready, "\(p.state.unlocks.last?.feature ?? "")"); #expect(await p.game.tap(.openOutpost(place.item, leader: Item("echo"), quoted: place.cost)) == .saved)
        }
        if Self.last { let next = try #require(p.game.screen.hub.universes.next, "\(p.state.unlocks.last?.feature ?? "")"); #expect(await p.game.tap(.universe(next.laws, number: next.number)) == .saved) }
        try #require(p.state.companions.count >= 2, "\(p.state.unlocks.last?.feature ?? "")")
        try await p.settle(); try await q.settle()
        for x in phones { x.line.loss = 15 }
        var jobs = 0, waiting = 0, joined = 0, led = 0, chosen = 0, given = 0, ordered = 0, perks = 0, swapped = 0, opened = 0, finished = 0, risen = 0, collected = 0, seen: Set<String> = []
        for _ in 0..<60 {
            let x = dice.pick(phones), hub = x.game.screen.hub
            // The first of these that can be led, with whoever the page would send.
            if Self.far, dice.chance(25), let place = hub.outposts.places.first(where: { hub.outposts.leaders(for: $0.item) != nil }), let move = hub.outposts.leaders(for: place.item)?.cards.compactMap(\.tap).first { if await x.game.tap(move) == .saved { led += 1 } }
            // Any free line, and any law for a full star.
            if Self.last, dice.chance(30) {
                let sky = hub.universes, free = sky.lines.filter { $0.look == .open }
                if let full = sky.full { if await x.game.tap(.heart(dice.pick(full.hearts).item, star: full.number)) == .saved { given += 1 } }
                else if let next = sky.next, !free.isEmpty { let line = dice.pick(free); if await x.game.tap(.universe([sky.points[line.from].item, sky.points[line.to].item], number: next.number)) == .saved { chosen += 1 } }
            }
            // The big tree has enough Insights for far skills and crowns. Two phones learn them, get their gifts and order by hand.
            if Self.big, dice.chance(50) {
                x.game.openSkills()
                for _ in 0..<4 {
                    let all = (x.game.screen.tree?.branches ?? []).flatMap(\.places).flatMap(\.skills).filter { $0.standing == .available }
                    if !all.isEmpty { let skill = dice.pick(all); _ = await x.game.tap(.learn(skill.item, quoted: skill.cost)) }
                }
                await x.game.closeSkills(); if await x.game.tap(.order) == .saved { ordered += 1 }
            }
            // One perk after the other at the price on its card, as far as the stages and the Insights go.
            if Self.perky, dice.chance(60) {
                x.game.openSkills(); x.game.show(perks: true)
                for _ in 0..<5 { if let perk = (x.game.screen.tree?.perks ?? []).filter({ $0.standing == .open }).min(by: { $0.price < $1.price }) { if await x.game.tap(.learn(perk.item, quoted: perk.price)) == .saved { perks += 1 } } }
                await x.game.closeSkills()
            }
            // Goals are swapped and prizes opened on both phones, also on the same ones, and days and weeks begin in between.
            if Self.daily {
                let page = hub.daily; finished = max(finished, page.done)
                let unfinished = page.goals.filter { !$0.finished }; if dice.chance(30), !unfinished.isEmpty, await x.game.tap(.swapGoal(dice.pick(unfinished).kind)) == .saved { swapped += 1 }
                for prize in page.prizes where prize.standing == .waits { if dice.chance(40), await x.game.tap(.openPrize(prize.at)) == .saved { opened += 1 } }
                if dice.chance(15) { await x.game.enterBackground(); x.clock.advance(Double(dice.pick([30_000, 90_000, 200_000]))); await x.game.enterForeground() }
            }
            // Levels fill, rewards are collected on both phones, and seasons end in between.
            if Self.seasonal {
                let page = x.game.screen.hub.season; risen = max(risen, page.level); if !page.name.isEmpty { seen.insert(page.name) }
                if !page.waiting.isEmpty, dice.chance(40), await x.game.tap(.collectPass) == .saved { collected += 1 }
            }
            switch dice.below(20) {
            case 0...3: await x.play(dice.pick([3, 40, 600, 3000])); await shop(x)
            case 4: _ = await x.game.tap(.overclock)
            case 5: await x.game.enterBackground(); x.clock.advance(Double(dice.pick([5, 300, 9000]))); await x.game.enterForeground()
            case 6: x.line.connected.toggle()
            case 7: try await x.open() // The app was killed.
            case 8, 9:
                x.game.openSkills(); let all = (x.game.screen.tree?.branches ?? []).flatMap(\.places).flatMap(\.skills).filter { $0.standing == .available }
                if !all.isEmpty { let skill = dice.pick(all); _ = await x.game.tap(.learn(skill.item, quoted: skill.cost)) }
                await x.game.closeSkills()
            case 10...14:
                guard !hub.jobs.offers.isEmpty else { break }
                let offer = dice.pick(hub.jobs.offers), who = dice.chance(50) ? offer.training?.face.item : dice.pick(x.state.companions).item.item
                if offer.busy { if await x.game.tap(.queueJob(offer.item, pay: offer.pay, trains: who)) == .saved { waiting += 1 } } else if await x.game.tap(.startJob(offer.item, pay: offer.pay, trains: who)) == .saved { jobs += 1 }
            case 15...17:
                let results = hub.companions.cards.flatMap(\.results).filter { !$0.chosen && $0.payable }
                if !results.isEmpty { let one = dice.pick(results); if await x.game.tap(.join(one.item, quoted: one.cost ?? 0)) == .saved { joined += 1 } }
            case 18: let open = hub.breakthroughs.open; if !open.isEmpty { _ = await x.game.tap(.breakthrough(dice.pick(open).item, offered: open.map(\.item))) }
            default: try await x.settle(2)
            }
        }
        try await agree(p, q, seed)
        #expect(p.state.stateVersion == Self.version && jobs > 0 && (!Self.perky || perks > 0) && (!Self.daily || finished > 0 && swapped > 0) && (!Self.seasonal || risen > 0 && collected > 0 && seen.contains("Frost")), "seed \(seed)")
        print("seed", seed, "jobs", jobs, "waiting", waiting, "pairs", joined, "companions", p.state.companions.count, "stages", p.state.unlocks.count, "outposts", p.state.outposts.map(\.climbed), "led", led, "universes", p.state.universes.done, "chosen", chosen, "given", given, "skills", p.state.skills.count, "orders", ordered, "perks", perks, "goals", finished, "swapped", swapped, "opened", opened, "level", risen, "collected", collected, "seasons", seen.sorted())
    }
}
private extension String { var item: Item { Item(self) } }
#endif

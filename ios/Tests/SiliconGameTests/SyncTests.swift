import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct Syncing {
    // @spec CLI-SYNC-001
    @Test func syncStartsAtLaunchForegroundReconnectionAndEachDecision() async throws {
        let p = Phone(online: false)
        var g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        p.connection = .wifi
        g = try await p.launch(); await p.sync(g)
        #expect(p.save.state.cores == 2, "at launch")
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(p.save.state.memory == 2, "after a decision")
        p.connection = .none
        #expect(await g.tap(.overclock) == .saved); await p.sync(g)
        await p.connect(g)
        #expect(p.save.state.cooldownUntil > 0, "after reconnecting")
        await p.play(g, 60); await g.enterBackground(); p.cloud.forget()
        p.clock.advance(600); await g.enterForeground(); await p.sync(g)
        #expect(!p.cloud.sent.isEmpty, "in the foreground")
    }
    // Pins: the server says how long the app collects decisions (content, distribution).
    // @spec CLI-SYNC-002, CLI-SYNC-024
    @Test(arguments: [30, nil, 5] as [Int?]) func decisionsMadeWithinTheWaitShareOneUpload(_ stated: Int?) async throws {
        let (p, g) = try await Phone.synced(), wait = Double(stated ?? 30)
        p.cloud.syncSeconds = stated; let g2 = stated == nil ? try await p.launch() : g // A new start has heard nothing yet.
        await p.connect(g2); await p.play(g2, 60); p.cloud.forget()
        for t in [memory, .overclock, .buy(.memory, quoted: "120")] { #expect(await g2.tap(t) == .saved); p.clock.advance(wait / 4); await g2.idle() }
        #expect(p.cloud.uploadsSent.isEmpty)
        #expect(g2.screen.status == .onDevice)
        p.clock.advance(wait / 4 + 0.1); await g2.idle()
        #expect(p.cloud.uploadsSent.count == 1)
        #expect(p.cloud.uploadsSent.first?.actions.count == 3)
        #expect(g2.screen.status == .synced)
    }
    // @spec CLI-SYNC-025
    @Test func leavingTheAppSendsWaitingDecisions() async throws {
        let (p, g) = try await Phone.waiting()
        await g.enterBackground(); await g.idle()
        #expect(p.save.state.memory == 2)
        #expect(p.cloud.uploadsSent.count == 1)
        await g.enterForeground(); await p.sync(g); p.cloud.forget()
        await g.enterBackground(); await g.idle()
        #expect(p.cloud.sent.isEmpty, "nothing is waiting")
    }
    // @spec CLI-SYNC-025
    @Test func leavingTheSaveSendsWaitingDecisions() async throws {
        let (p, g) = try await Phone.waiting(apple: true)
        guard case .done = try await g.signOut(confirmed: false) else { Issue.record("nothing is left to warn about"); return }
        #expect(p.cloud.saves.values.contains { $0.state.memory == 2 })
        let (q, h) = try await Phone.waiting(); try await h.accept(.playSeparately)
        #expect(q.cloud.saves.values.contains { $0.state.memory == 2 })
        let (r, i) = try await Phone.waiting(); _ = try await i.eraseLocalSave(confirmed: false)
        #expect(r.save.state.memory == 2)
    }
    // @spec CLI-SYNC-026
    @Test func aSilentServerDoesNotHoldUpSigningOut() async throws {
        let (p, g) = try await Phone.waiting(apple: true)
        p.cloud.hold("POST /v1/replays")
        #expect(try await p.passing(3.5) { try await g.signOut(confirmed: true) } == .done)
        #expect(p.cloud.uploadsSent.count == 1)
        #expect(g.accountOffers.contains(.signInWithApple))
        p.cloud.release("POST /v1/replays")
        let (q, h) = try await Phone.waiting(apple: true); q.connection = .none
        #expect(try await h.signOut(confirmed: true) == .done, "offline there is nothing to wait for")
    }
    // @spec CLI-SYNC-029
    @Test func theyCanSyncNow() async throws {
        let (p, g) = try await Phone.waiting()
        try await g.syncNow()
        #expect(p.save.state.memory == 2)
        #expect(g.screen.status == .synced)
        p.connection = .none; #expect(await g.tap(.overclock) == .saved)
        await #expect(throws: NotNow.offline) { try await g.syncNow() }
        g.wifiOnly = true; p.connection = .mobile; p.cloud.forget()
        await #expect(throws: NotNow.self) { try await g.syncNow() }
        #expect(p.cloud.sent.isEmpty)
    }
    // @spec CLI-SYNC-003
    @Test func wifiOnlyKeepsMobileDataUntouched() async throws {
        var (p, g) = try await Phone.synced()
        g.wifiOnly = true; await p.connect(g, .mobile); p.cloud.forget()
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(p.cloud.sent.isEmpty)
        g = try await p.launch()
        #expect(g.wifiOnly)
        await p.sync(g); #expect(p.cloud.sent.isEmpty)
        await p.connect(g, .wifi)
        #expect(p.save.state.memory == 2)
    }
    // Pins: repeating an identical chunk returns the existing outcome (machine, replay protocol).
    // @spec CLI-SYNC-004, CLI-SYNC-005
    @Test(arguments: [false, true]) func aLostReplyIsResolvedWithTheSameRequest(_ appDies: Bool) async throws {
        var (p, g) = try await Phone.synced()
        p.cloud.answer("POST /v1/replays", .loseReply)
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        let first = try #require(p.cloud.uploadsSent.first)
        if appDies { g = try await p.launch() }
        #expect(await g.tap(.overclock) == .saved)
        for _ in 0..<3 { p.clock.advance(61); await g.idle() }
        let later = p.cloud.sent.filter { $0.path.hasPrefix("/v1/replays") }.dropFirst()
        let next = try #require(later.first)
        if next.method == "POST" { #expect(next.key == first.key); #expect(next.bytes == first.bytes) }
        else { #expect(next.path == "/v1/replays/\(first.body["uploadId"]!)") }
        #expect(p.save.state.memory == 2)
        #expect(p.save.state.cooldownUntil > 0)
        #expect(g.screen.status == .synced)
    }
    // @spec CLI-SYNC-004
    @Test func theExactRequestIsSavedBeforeItIsSent() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.hold("POST /v1/replays")
        #expect(await g.tap(memory) == .saved); p.clock.advance(0.5)
        try await until { !p.cloud.uploadsSent.isEmpty }
        let sent = p.cloud.uploadsSent[0]
        #expect(p.stored.contains(sent.key!))
        #expect(p.stored.contains(sent.body["uploadId"] as! String))
        p.cloud.release("POST /v1/replays")
    }
    // Pins: a repeated committed upload returns its original position (machine, replay protocol).
    // @spec CLI-SYNC-006, CLI-SYNC-007
    @Test(arguments: [false, true]) func decisionsMadeDuringAnUploadAreKeptAndSentNext(_ crash: Bool) async throws {
        var (p, g) = try await Phone.synced()
        p.cloud.hold("POST /v1/replays")
        #expect(await g.tap(memory) == .saved); p.clock.advance(0.5)
        try await until { !p.cloud.uploadsSent.isEmpty }
        await p.play(g, 5); #expect(await g.tap(.overclock) == .saved)
        let shown = g.screen.state
        if crash { p.beforeCommit = { throw Crash() } }
        p.cloud.release("POST /v1/replays"); await g.idle()
        if crash { p.beforeCommit = nil; g = try await p.launch() }
        #expect((g.screen.state.cores, g.screen.state.memory, g.screen.state.boost?.endTick) == (shown.cores, shown.memory, shown.boost?.endTick))
        await p.sync(g); p.clock.advance(61); await g.idle()
        let sent = p.cloud.uploadsSent
        #expect(sent.first?.actions.count == 1)
        #expect(sent.last?.position == 2)
        #expect(p.save.state.boost != nil)
        #expect(g.screen.status == .synced)
    }
    // @spec CLI-SYNC-008, CLI-SYNC-020
    @Test func aTailThatNoLongerFitsIsReviewedFromItsOwnBase() async throws {
        let (p, g) = try await Phone.synced(); p.cloud.undecided = true
        await p.play(g, 5)
        p.cloud.adjust = { $0.cycles = "0" }; p.cloud.hold("POST /v1/replays")
        #expect(await g.tap(.overclock) == .saved); p.clock.advance(0.5)
        try await until { !p.cloud.uploadsSent.isEmpty }
        #expect(await g.tap(memory) == .saved)
        let mine = g.screen.state
        p.cloud.release("POST /v1/replays"); await g.idle(); await p.sync(g)
        #expect(g.screen.status == .review)
        #expect(g.screen.state.memory == mine.memory)
        let tail = try #require(p.cloud.uploadsSent.last)
        #expect(tail.position == 1)
        #expect(tail.actions.map { $0["kind"] as? String } == ["buy"])
    }
    // @spec CLI-SYNC-009
    @Test func aLateReplyForAnotherSaveIsIgnored() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.cloud.hold("POST /v1/replays")
        #expect(await g.tap(memory) == .saved); p.clock.advance(0.5)
        try await until { !p.cloud.uploadsSent.isEmpty }
        #expect(try await p.passing(4) { try await g.signOut(confirmed: true) } == .done)
        try await p.passing(4) { try await g.accept(.playSeparately) }
        p.cloud.release("POST /v1/replays"); await g.idle()
        #expect((g.screen.state.cores, g.screen.state.memory) == (1, 1))
    }
    // @spec CLI-SYNC-009
    @Test func aReplyFromAnOlderGenerationIsIgnored() async throws {
        let (p, g) = try await Phone.synced(), old = p.cloud.checkpoint(p.save.id)
        p.cloud.saves[p.save.id]!.generation = 2; p.cloud.saves[p.save.id]!.state.cores = 5
        await p.connect(g)
        #expect(g.screen.state.cores == 5)
        p.cloud.answer("GET /v1/sync", .json(200, ["head": old, "serverTime": iso(p.cloud.now), "benefits": [Any](), "conflicts": [String](), "uploads": [String]()] as JSON))
        await p.connect(g)
        #expect(g.screen.state.cores == 5)
    }
    // Pins: a choice starts a new generation (machine, divergence and archives).
    // @spec CLI-SYNC-021
    @Test func idleTimeNeverStartsAReviewAfterAChoiceElsewhere() async throws {
        let (p, g) = try await Phone.synced()
        p.connection = .none; await p.play(g, 60)
        p.cloud.saves[p.save.id]!.generation += 1; p.cloud.saves[p.save.id]!.revision = 0; p.cloud.saves[p.save.id]!.state.memory = 3
        await p.connect(g)
        #expect(p.cloud.uploadsSent.isEmpty)
        #expect(g.screen.status == .synced)
        #expect(g.screen.state.memory == 3)
        #expect(abs(g.screen.state.tick - p.lived) <= 2)
    }
    // @spec CLI-SYNC-010
    @Test func progressFromAnotherDeviceArrivesWithoutAQuestion() async throws {
        let (p, g) = try await Phone.synced()
        await g.enterBackground(); p.clock.advance(600)
        p.cloud.playElsewhere(p.save.id, [event(300, "buy", item: "core", quoted: "160")])
        await g.enterForeground(); await p.sync(g)
        #expect(g.screen.state.cores == 3)
        #expect(g.screen.status == .synced)
        #expect(p.cloud.conflicts.isEmpty)
        #expect(abs(g.screen.state.tick - p.lived) <= 2)
    }
    // @spec CLI-SYNC-010
    @Test func ownDecisionsAreSentBeforeAnotherDevicesProgressIsUsed() async throws {
        let (p, g) = try await Phone.synced()
        p.connection = .none; #expect(await g.tap(memory) == .saved)
        p.clock.advance(60); p.cloud.playElsewhere(p.save.id, [event(30, "buy", item: "core", quoted: "160")])
        await p.connect(g)
        #expect(p.cloud.uploadsSent.contains { $0.actions.contains { $0["item"] as? String == "memory" } })
        #expect(g.screen.state.memory == 2)
    }
    // @spec CLI-SYNC-011
    @Test(arguments: [(429, 90), (500, 0), (503, 20), (0, 0)]) func failuresAreRetriedAfterAWait(_ status: Int, _ retryAfter: Int) async throws {
        let (p, g) = try await Phone.synced()
        p.random = 0.5
        p.cloud.answer("POST /v1/replays", status == 0 ? .offline : FakeCloud.problem(status, status == 429 ? "throttled" : status == 500 ? "internalFault" : "unavailable", retry: retryAfter == 0 ? nil : retryAfter))
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(p.cloud.sent.filter { $0.path.hasPrefix("/v1/replays") }.count == 1)
        p.clock.advance(Double(max(retryAfter, 1)) - 0.6); await g.idle()
        #expect(p.cloud.sent.filter { $0.path.hasPrefix("/v1/replays") }.count == 1)
        p.clock.advance(61); await g.idle()
        #expect(g.screen.status == .synced)
        #expect(p.save.state.memory == 2)
    }
    // @spec CLI-SYNC-011
    @Test func retriesSlowDownAndNeverWaitOverAMinute() async throws {
        let (p, g) = try await Phone.synced()
        p.random = 1
        p.cloud.answer("POST /v1/replays", .offline, .offline, .offline, .offline, .offline, .offline, .offline, .offline)
        p.cloud.answer("GET /v1/replays", .offline, .offline, .offline, .offline, .offline, .offline, .offline, .offline)
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        for _ in 0..<400 { p.clock.advance(1); await g.idle() }
        let times = p.cloud.sent.filter { $0.path.hasPrefix("/v1/replays") }.map(\.at), gaps = zip(times.dropFirst(), times).map { $0 - $1 }
        #expect(gaps.count >= 5)
        #expect(gaps.allSatisfy { $0 >= 1 && $0 <= 61 })
        #expect(gaps.max()! > gaps.min()!)
    }
    // Pins: a refresh replaces both tokens and repeating it returns the same pair (access, identity lifecycle).
    // @spec CLI-SYNC-012, CLI-SYNC-033
    @Test func aRefusedRequestRefreshesTheSessionOnce() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.cloud.answer("POST /v1/replays", FakeCloud.problem(401, "unauthorized"))
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(p.cloud.requests("POST /v1/sessions/refresh").count == 1)
        let attempts = p.cloud.uploadsSent
        try #require(attempts.count == 2)
        #expect(attempts[0].key == attempts[1].key && attempts[0].bytes == attempts[1].bytes)
        #expect(attempts[0].token != attempts[1].token)
        #expect(p.save.state.memory == 2)
        #expect(!g.screen.offers.contains(.signInWithApple))
    }
    // @spec CLI-SYNC-012
    @Test func aLostRefreshReplyIsRepeatedWithTheSameRequest() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.cloud.answer("POST /v1/replays", FakeCloud.problem(401, "unauthorized"))
        p.cloud.answer("POST /v1/sessions/refresh", .offline)
        #expect(await g.tap(memory) == .saved); await p.sync(g); p.clock.advance(61); await g.idle()
        let r = p.cloud.requests("POST /v1/sessions/refresh")
        #expect(r.count >= 2)
        #expect(Set(r.prefix(2).map(\.key)).count == 1)
        #expect(Set(r.prefix(2).map(\.bytes)).count == 1)
    }
    // Pins: the first upload needs Apple's signed download evidence (access, app download evidence).
    // @spec CLI-SYNC-013, CLI-SYNC-016
    @Test func theFirstUploadCarriesEvidenceAndTheStartTime() async throws {
        let p = Phone(online: false); p.clock.moveWall(-50_000)
        let g = try await p.launch()
        await p.play(g, 300); #expect(await g.tap(core) == .saved)
        await p.connect(g)
        let first = try #require(p.cloud.uploadsSent.first)
        #expect(first.body["appTransaction"] as? String == "signed.app.transaction")
        #expect((first.body["deviceVerificationId"] as? String)?.lowercased() == p.store.device.uuidString.lowercased())
        #expect(abs(try #require(date(first.body["startedAt"])).timeIntervalSince(TestClock.start)) <= 2)
        #expect(p.store.asked == [false])
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(p.cloud.uploadsSent.last?.body["appTransaction"] == nil)
        #expect(p.contractProblems == [])
    }
    // @spec CLI-SYNC-014
    @Test func missingEvidenceKeepsPlayOnTheDeviceUntilThePlayerRetries() async throws {
        let (p, g) = try await Phone.unproven()
        #expect(p.save.revision == 0)
        #expect(g.screen.offers.isSuperset(of: [.retryAppCheck, .syncWithoutAppCheck]))
        #expect(g.screen.status == .onDevice)
        #expect(!p.store.asked.contains(true)) // Only a tap may bring up an App Store sign-in.
        try await g.accept(.retryAppCheck); await p.sync(g)
        #expect(p.store.asked.last == true)
        #expect(g.screen.status == .synced)
    }
    // Closing an App Store prompt brings the app to the front again, which must not bring the prompt back.
    // @spec CLI-SYNC-022
    @Test func comingBackDoesNotAskTheAppStoreAgain() async throws {
        let (p, g) = try await Phone.unproven(); p.store.availableAfterRefresh = false
        for _ in 0..<5 { p.clock.advance(5); await g.enterForeground(); await g.idle() }
        #expect(p.store.asked == [false])
        await #expect(throws: NotNow.self) { try await g.accept(.retryAppCheck) }
        #expect(g.screen.offers.contains(.retryAppCheck))
        p.store.available = true; p.clock.advance(3600); await g.enterForeground(); await g.idle()
        #expect(p.store.asked == [false, true, false])
        #expect(g.screen.status == .synced)
    }
    // @spec CLI-SYNC-023
    @Test func aSilentAppStoreHoldsUpNothing() async throws {
        let p = Phone(online: false); p.store.silent = true
        let g = try await p.launch()
        await p.play(g, 300); #expect(await g.tap(core) == .saved)
        p.connection = .wifi; await g.connectionChanged()
        try await until { p.store.asked == [false] }
        try await p.passing(4) { try await g.signInWithApple() }; await g.idle()
        #expect(p.save.linked == "ada")
        #expect(p.save.revision == 0)
        #expect(g.screen.offers.contains(.retryAppCheck))
        p.store.answer(); try await until { p.save.revision == 1 }; await p.sync(g)
        #expect(g.screen.status == .synced)
        #expect(!g.screen.offers.contains(.retryAppCheck))
        #expect(p.store.asked == [false])
    }
    // Pins: without Apple's proof the server counts from registration (machine, long histories and skew).
    // @spec CLI-SYNC-027, CLI-ACCT-019
    @Test(arguments: [false, true]) func missingEvidenceIsNoQuestionForSomeoneWhoStartedOnline(_ refused: Bool) async throws {
        let p = Phone(); p.store.available = refused; p.cloud.acceptsProof = false
        let g = try await p.launch(); await g.idle()
        #expect(p.cloud.saves.count == 1, "registered before any decision")
        await p.play(g, 3600); #expect(await g.tap(core) == .saved); await p.sync(g)
        #expect(g.screen.status == .synced)
        #expect(p.save.state.cores == 2)
        #expect(!p.cloud.limited)
        #expect(!g.screen.offers.contains(.retryAppCheck))
        #expect(!p.store.asked.contains(true))
        #expect(p.contractProblems == [])
    }
    // @spec CLI-SYNC-014, CLI-SYNC-028
    @Test func syncingWithoutTheAppCheckFirstShowsWhatWouldGo() async throws {
        let (p, g) = try await Phone.unproven(); await p.play(g, 3600)
        let before = g.screen.state
        guard case .needsConfirmation(let losing) = try await g.syncWithoutAppCheck(confirmed: false) else { Issue.record("it did not ask"); return }
        await p.sync(g)
        #expect(p.save.revision == 0)
        #expect(losing.contains("5 minutes"))
        #expect(losing.contains(Words.grouped(before.operations)))
        // The clock stands on a half second here, so in whole seconds the missing time is 300 or 301.
        #expect([300, 301].contains { losing.contains(Words.grouped(String(Int(before.operations)! - $0 * 12))) }, "\(losing)")
        #expect(try await g.syncWithoutAppCheck(confirmed: true) == .done); await p.sync(g)
        #expect(p.cloud.limited)
        #expect(p.save.revision == 1)
        #expect(!g.screen.offers.contains(.retryAppCheck) && !g.screen.offers.contains(.syncWithoutAppCheck))
        #expect(p.contractProblems == [])
    }
    // @spec CLI-SYNC-028
    @Test func purchasesThatNeedTheMissingTimeAreNamed() async throws {
        let (_, g) = try await Phone.unproven([core, .buy(.core, quoted: "160")])
        guard case .needsConfirmation(let losing) = try await g.syncWithoutAppCheck(confirmed: false) else { Issue.record("it did not ask"); return }
        #expect(losing.contains("compare"))
        #expect(losing.contains("Nothing is lost"))
    }
    // Pins: an unlock or finished research that the shorter time does not reach is a changed outcome (machine, long histories and skew).
    // @spec CLI-SYNC-028
    @Test func anUnlockThatNeedsTheMissingTimeIsNamedToo() async throws {
        let (_, g) = try await Phone.unproven()
        #expect(!g.screen.state.unlocks.isEmpty)
        guard case .needsConfirmation(let losing) = try await g.syncWithoutAppCheck(confirmed: false) else { Issue.record("it did not ask"); return }
        #expect(losing.contains("compare"))
    }
    // The server confirms such a history by itself a moment later.
    // @spec CLI-SYNC-027, CLI-REV-005
    @Test func aMomentsReviewOfAFirstUploadEndsByItself() async throws {
        let p = Phone(); p.store.available = false
        let g = try await p.launch(); await g.idle(); await p.play(g, 60)
        p.cloud.answer("POST /v1/replays", FakeCloud.problem(409, "downloadProofRequired", ["registeredAt": iso(TestClock.start)]), .json(200, ["uploadId": "any", "nextChunk": 1, "status": "review", "conflictId": "conflict-1"] as JSON))
        p.cloud.answer("GET /v1/conflicts", .json(200, p.cloud.conflict(p.save.id, 1, proposed: g.screen.state, purchases: 1, more: ["reason": "clock", "choices": ["cloud", "bounded", "recheck"], "claimedSeconds": 60, "availableSeconds": 59])))
        #expect(await g.tap(core) == .saved); await p.sync(g)
        #expect(g.screen.status == .review)
        for _ in 0..<3 { p.clock.advance(61); await g.idle() }
        #expect(g.screen.status == .synced)
        #expect(p.save.state.cores == 2)
    }
    // A server that does not name the registration time yet.
    // @spec CLI-SYNC-014
    @Test func anOlderServerLeavesOnlyTheAppCheck() async throws {
        let (_, g) = try await Phone.unproven(namesRegistration: false)
        #expect(g.screen.offers.contains(.retryAppCheck))
        #expect(!g.screen.offers.contains(.syncWithoutAppCheck))
    }
    // @spec CLI-SYNC-015
    @Test func unknownFieldsAreIgnored() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.playElsewhere(p.save.id, [event(0, "buy", item: "memory", quoted: "30")])
        var head = p.cloud.checkpoint(p.save.id); head["newInAFutureVersion"] = ["a": 1]
        p.cloud.answer("GET /v1/sync", .json(200, ["head": head, "serverTime": iso(p.cloud.now), "benefits": [Any](), "conflicts": [String](), "uploads": [String](), "weather": "sunny"] as JSON))
        await p.connect(g)
        #expect(g.screen.state.memory == 2)
    }
    // @spec CLI-SYNC-017
    @Test func historyThatMovesToANewStreamIsRenumbered() async throws {
        let (p, g) = try await Phone.synced()
        await p.play(g, 5)
        p.cloud.answer("POST /v1/replays", .offline)
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        let before = try #require(p.cloud.uploadsSent.first)
        p.cloud.revoke(); p.clock.advance(61); await g.idle(); await p.sync(g) // The guest's credential is gone.
        let after = try #require(p.cloud.uploadsSent.last)
        #expect(after.events.first?["sequence"] as? Int == 1)
        #expect(before.events.first?["sequence"] as? Int == 2)
        let id = { (s: Sent) in s.events.filter { ($0["action"] as? JSON)?["kind"] as? String == "buy" }.compactMap { $0["eventId"] as? String } }
        #expect(id(before) == id(after))
    }
    // @spec CLI-SYNC-018, CLI-SYNC-019, CLI-REV-013
    @Test func aRefusedHistoryWaitsForAnAppUpdateAndPlayGoesOn() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.answer("POST /v1/replays", FakeCloud.problem(422, "illegalAction", ["eventIndex": 0]))
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        let refused = try #require(p.cloud.uploadsSent.first)
        #expect(g.screen.offers.contains(.loadCloudSave))
        await p.play(g, 60); #expect(await g.tap(.overclock) == .saved)
        await p.connect(g); p.clock.advance(120); await g.idle()
        let same = try await p.launchSynced()
        #expect(same.screen.state.memory == 2)
        #expect(p.cloud.uploadsSent.count == 1)
        let updated = try await p.launch(build: 2); await p.sync(updated)
        let again = try #require(p.cloud.uploadsSent.last)
        #expect(again.body["uploadId"] as? String != refused.body["uploadId"] as? String)
        #expect(again.events.first?["eventId"] as? String == refused.events.first?["eventId"] as? String)
        #expect(p.save.state.memory == 2)
    }
    // @spec CLI-REV-013
    @Test func loadingTheCloudSaveKeepsTheLocalOneRecoverable() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.answer("POST /v1/replays", FakeCloud.problem(422, "illegalAction", ["eventIndex": 0]))
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        try await g.accept(.loadCloudSave); await p.sync(g)
        #expect(g.screen.state.memory == 1)
        #expect(try await g.recoverableSaves().contains { $0.onThisDevice })
    }
}

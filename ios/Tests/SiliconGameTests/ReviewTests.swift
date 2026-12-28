import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct Reviewing {
    // @spec CLI-REV-001, CLI-REV-002
    @Test func theStatusFollowsWhatTheServerHasConfirmed() async throws {
        let p = Phone(online: false), g = try await p.launch()
        #expect(g.screen.status == .onDevice)
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        #expect(g.screen.status == .onDevice)
        await p.connect(g)
        #expect(g.screen.status == .synced)
        p.connection = .none; await p.play(g, 60)
        #expect(g.screen.status == .synced)
        #expect(await g.tap(memory) == .saved)
        #expect(g.screen.status == .onDevice)
        #expect([SaveStatus.onDevice, .synced, .review, .recovering].map(\.rawValue) == ["Saved on this device", "Synced", "Review two saves", "Cloud recovery in progress"])
    }
    // @spec CLI-REV-003, CLI-REV-008
    @Test func anUnresolvedReviewNeverBlocksPlay() async throws {
        let (p, g) = try await Phone.inConflict()
        #expect(g.screen.state.cores == 3)
        _ = try await g.openReview(); g.postponeReview()
        await p.play(g, 30)
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.state.cores == 3)
        #expect(g.screen.status == .review)
        #expect(try await p.launch().screen.state.cores == 3)
    }
    // @spec CLI-REV-004, CLI-REV-005
    @Test func theComparisonShowsBothSavesAndRecommendsTheCloud() async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]
        p.cloud.conflicts[id]!["claimedSeconds"] = 900; p.cloud.conflicts[id]!["availableSeconds"] = 600
        let r = try await g.openReview(), c = p.cloud.conflicts[id]!
        #expect(r.versions.map(\.deviceName) == ["Other iPad", "Test iPhone"])
        for (v, name) in zip(r.versions, ["cloud", "proposed"]) {
            let b = c[name] as! JSON, s = decode(MachineState.self, b["state"]!)
            #expect((v.operations, v.cycles, v.purchases) == (s.operations, s.cycles, b["purchaseCount"] as! Int))
            #expect(v.jobs.isEmpty == (s.job == nil))
        }
        #expect(r.lastSharedSync == date(c["lastSyncAt"]))
        #expect(r.timeAdjustment == 300)
        #expect(r.recommended == .cloud)
        #expect(r.why?.isEmpty == false)
    }
    // Pins: only the offered choices exist, and a choice names the comparison on screen (machine, divergence and archives).
    // @spec CLI-REV-006
    @Test(arguments: [Choice.cloud, .proposed]) func aChoiceNamesTheComparisonOnScreen(_ choice: Choice) async throws {
        let (p, g) = try await Phone.inConflict(), r = try await g.openReview()
        #expect(r.choices == [.cloud, .proposed])
        #expect(try await g.choose(choice) == .accepted); await p.sync(g)
        let sent = try #require(p.cloud.sent.last { $0.path.hasSuffix("/resolve") })
        let conflict = try #require(p.cloud.conflicts.values.first)
        let id = try #require(conflict["conflictId"] as? String)
        #expect(sent.path == "/v1/conflicts/\(id)/resolve")
        #expect(odd(try #require(sent.body["expected"])) == odd(try #require(conflict["expected"])))
        #expect(sent.body["comparisonId"] as? String == r.comparisonId)
        #expect(sent.body["choice"] as? String == choice.rawValue)
        #expect((g.screen.state.cores, g.screen.state.memory) == (choice == .cloud ? (2, 2) : (3, 1)))
        #expect(g.screen.status == .synced)
    }
    // Pins: an outdated comparison is refused even when the position matches (machine, divergence and archives).
    // @spec CLI-REV-007
    @Test(arguments: ["staleComparison", "stalePosition"]) func anOutdatedComparisonIsShownAgainAndNotChosenForThePlayer(_ code: String) async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0], first = try await g.openReview()
        p.cloud.answer("POST /v1/conflicts", FakeCloud.problem(409, code))
        var s = p.save.state; s.operations = "123456"
        var next = p.cloud.conflicts[id]!; next["comparisonId"] = "comparison-new"; next["cloud"] = p.cloud.branch("cloud", "Other iPad", s, purchases: 1); p.cloud.conflicts[id] = next
        #expect(try await g.choose(.cloud) == .chooseAgain)
        let second = try await g.openReview()
        #expect(second.comparisonId == "comparison-new")
        #expect(second.comparisonId != first.comparisonId)
        #expect(second.changed.contains("operations"))
        #expect(second.byRole[.cloud]?.contains("operations") == true)
        #expect(second.byRole[.proposed]?.contains("operations") == false)
        #expect(!second.changed.contains("deviceName"))
        await p.connect(g)
        #expect(p.cloud.sent.filter { $0.path.hasSuffix("/resolve") }.count == 1)
        #expect(g.screen.status == .review)
    }
    // @spec CLI-REV-009
    @Test func laterDecisionsAreSentBeforeTheLocalSaveIsReplaced() async throws {
        let (p, g) = try await Phone.inConflict(); _ = try await g.openReview()
        await p.play(g, 5); p.connection = .none; #expect(await g.tap(.overclock) == .saved); p.connection = .wifi
        p.cloud.forget()
        _ = try await g.choose(.cloud); await p.sync(g)
        let routes = p.cloud.sent.filter { $0.method == "POST" }.map(\.path)
        let upload = try #require(routes.firstIndex(of: "/v1/replays"))
        if let choice = routes.firstIndex(where: { $0.hasSuffix("/resolve") }) { #expect(upload < choice) }
        #expect(p.cloud.uploadsSent.contains { $0.actions.contains { $0["kind"] as? String == "overclock" } })
    }
    // @spec CLI-REV-010, CLI-REV-012, CLI-ARCH-001, CLI-ARCH-004
    @Test func restoringAnOlderSaveNeedsConfirmationAndSendsPendingPlayFirst() async throws {
        let (p, g) = try await Phone.synced(), expires = p.cloud.now + 86_400
        p.cloud.saves[p.save.id]!.archives = [["archiveId": "archive-1", "branch": p.cloud.branch("b1", "Old phone", p.save.state, purchases: 4), "expiresAt": iso(expires)]]
        p.connection = .none; #expect(await g.tap(memory) == .saved); p.connection = .wifi
        let item = try #require(try await g.recoverableSaves().first { !$0.onThisDevice })
        #expect(abs(try #require(item.expires).timeIntervalSince(expires)) < 1)
        guard case .needsConfirmation = try await g.restore(item.id, confirmed: false) else { Issue.record("restored without asking"); return }
        #expect(!p.cloud.sent.contains { $0.path.hasSuffix("/restore") })
        #expect(p.save.state.memory == 2, "The loss summary must already include the last local purchase")
        let calls = p.cloud.sent.map(\.route)
        let upload = try #require(calls.lastIndex(of: "POST /v1/replays"))
        #expect(try #require(calls.lastIndex(of: "GET /v1/archives")) > upload)
        #expect(try await g.restore(item.id, confirmed: true) == .done)
        let posts = p.cloud.sent.filter { $0.method == "POST" }.map(\.path)
        #expect(try #require(posts.firstIndex(of: "/v1/replays")) < #require(posts.firstIndex(of: "/v1/archives/archive-1/restore")))
    }
    // @spec CLI-REV-014
    @Test func aChoiceMadeElsewhereIsAdoptedAndUnsentPlayStaysRecoverable() async throws {
        let (p, g) = try await Phone.inConflict()
        p.connection = .none; #expect(await g.tap(.overclock) == .saved)
        p.cloud.saves[p.save.id]!.conflicts = []; p.cloud.saves[p.save.id]!.generation += 1; p.cloud.saves[p.save.id]!.revision = 0
        await p.connect(g)
        #expect((g.screen.state.cores, g.screen.state.memory) == (2, 2))
        #expect(g.screen.status == .synced)
        #expect(try await g.recoverableSaves().contains { $0.onThisDevice })
    }
    // @spec CLI-REV-015
    @Test func aReviewThatIsAlreadySettledJustCloses() async throws {
        let (p, g) = try await Phone.inConflict(); _ = try await g.openReview()
        p.cloud.saves[p.save.id]!.conflicts = []; p.cloud.saves[p.save.id]!.generation += 1; p.cloud.saves[p.save.id]!.revision = 0
        #expect(try await g.choose(.proposed) == .alreadyResolved); await p.sync(g)
        #expect(g.screen.status == .synced)
        #expect(g.screen.state.memory == 2)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct Recovering {
    static func offer(_ p: Phone) -> JSON {
        var s = p.save.state; s.operations = "777"; s.cycles = "55"
        return ["status": "choice", "candidate": ["candidateId": "candidate-1", "savedAt": iso(TestClock.start), "position": p.save.position, "state": json(s), "catalog": p.cloud.reference(foundation)] as JSON]
    }
    // Pins: a held player gets 409 recoveryHold for sync and uploads (machine, checkpoint proof).
    // @spec CLI-REC-001, CLI-REC-002, CLI-REV-011
    @Test func aHeldAccountSendsItsProofThenItsHistoryAndKeepsPlaying() async throws {
        let (p, g) = try await Phone.synced(), known = p.save.checkpointId
        p.cloud.recovery = ["status": "rebuilding"]; p.cloud.onHold = true
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(g.screen.status == .recovering)
        #expect(await g.tap(.overclock) == .saved)
        p.clock.advance(61); await g.idle()
        let posts = p.cloud.sent.filter { $0.method == "POST" }
        let proof = try #require(posts.firstIndex { $0.path == "/v1/recovery/evidence" }), history = try #require(posts.lastIndex { $0.path == "/v1/replays" })
        #expect(proof < history)
        #expect(((posts[proof].body["checkpoint"] as! JSON)["position"] as! JSON)["checkpointId"] as? String == known)
    }
    // Pins: the owner alone accepts the offered save (operations, disaster recovery).
    // @spec CLI-REC-003, CLI-REC-004
    @Test func anOfferedSaveIsExplainedAndRestoredOnlyWhenChosen() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.recovery = Self.offer(p); p.cloud.onHold = true
        await p.connect(g)
        let r = try #require(g.screen.recovery)
        #expect((r.operations, r.cycles, r.upgrades) == ("777", "55", 1))
        #expect(r.date == TestClock.start)
        #expect(r.warning.localizedCaseInsensitiveContains("later") && r.warning.localizedCaseInsensitiveContains("another device"))
        #expect(g.screen.offers.contains(.restoreRecovered))
        p.clock.advance(61); await g.idle()
        #expect(p.cloud.requests("POST /v1/recovery/restore").isEmpty)
        try await g.accept(.restoreRecovered); await p.sync(g)
        #expect(p.cloud.requests("POST /v1/recovery/restore").first?.body["candidateId"] as? String == "candidate-1")
    }
    // Pins: accepting a replaced offer is refused with 409 (operations, disaster recovery).
    // @spec CLI-REC-004
    @Test func aReplacedOfferIsShownAgain() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.recovery = Self.offer(p); p.cloud.onHold = true
        await p.connect(g)
        p.cloud.answer("POST /v1/recovery/restore", FakeCloud.problem(409, "conflict"))
        var next = p.cloud.recovery["candidate"] as! JSON; next["candidateId"] = "candidate-2"; p.cloud.recovery["candidate"] = next
        try? await g.accept(.restoreRecovered); p.clock.advance(61); await g.idle()
        #expect(p.cloud.requests("POST /v1/recovery/restore").count == 1)
        #expect(g.screen.offers.contains(.restoreRecovered))
    }
    // @spec CLI-REC-005
    @Test func aNewPhoneCanChooseTheRecoveredSaveOrANewOne() async throws {
        let (first, _) = try await Phone.synced(apple: true), p = Phone(cloud: first.cloud)
        p.cloud.recovery = Self.offer(first); p.cloud.onHold = true
        let g = try await p.launch(); try await g.signInWithApple(); await p.sync(g)
        #expect(g.screen.offers.isSuperset(of: [.restoreRecovered, .playSeparately]))
        try await g.accept(.playSeparately)
        #expect(await g.tap(core) == .saved)
    }
    // @spec CLI-REC-006
    @Test func aNewerProofIsSentBeforeAnOlderRecoveredSaveIsUsed() async throws {
        let (p, g) = try await Phone.synced()
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        let mine = p.save.checkpointId, id = p.save.id; p.cloud.forget()
        p.cloud.saves[id]!.recoveredFrom = ["generation": 1, "revision": 1, "checkpointId": "cp-old"]
        p.cloud.saves[id]!.generation = 2; p.cloud.saves[id]!.revision = 0; p.cloud.saves[id]!.state = p.save.history[1]!
        p.cloud.hold("POST /v1/recovery/evidence")
        p.connection = .wifi; await g.connectionChanged(); p.clock.advance(0.5)
        try await until { !p.cloud.requests("POST /v1/recovery/evidence").isEmpty }
        #expect(g.screen.state.memory == 2)
        let sent = p.cloud.requests("POST /v1/recovery/evidence")[0].body["checkpoint"] as! JSON
        #expect((sent["position"] as! JSON)["checkpointId"] as? String == mine)
        p.cloud.release("POST /v1/recovery/evidence"); await g.idle()
    }
    // @spec CLI-REC-007
    @Test func anUnknownBaseIsProvedWithItsSignedCheckpoint() async throws {
        let (p, g) = try await Phone.synced(), base = p.save.checkpointId
        p.cloud.saves[p.save.id]!.revision = 0; p.cloud.saves[p.save.id]!.history = [:] // The cloud lost it.
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        let sent = try #require(p.cloud.evidence.first?["checkpoint"] as? JSON)
        #expect((sent["position"] as! JSON)["checkpointId"] as? String == base)
        #expect(g.screen.state.memory == 2)
    }
}

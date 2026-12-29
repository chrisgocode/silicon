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
        #expect([SaveStatus.onDevice, .synced, .review, .recovering].map(\.rawValue) == ["Saved on this device", "Synced", "Comparing two saves", "Cloud recovery in progress"])
    }
    /// Makes one side of the comparison the one with more Operations.
    private func ahead(_ p: Phone, _ side: Choice) {
        let id = p.save.conflicts[0]
        for name in ["cloud", "proposed"] {
            var b = p.cloud.conflicts[id]![name] as! JSON, s = decode(MachineState.self, b["state"]!)
            s.operations = name == side.rawValue ? "2000" : "999"; b["state"] = json(s); p.cloud.conflicts[id]![name] = b
        }
    }
    // @spec CLI-REV-003, CLI-REV-008
    @Test func twoSavesNeverBlockPlayOrAskTheOwner() async throws {
        let (p, g) = try await Phone.inConflict()
        #expect(g.screen.state.cores == 3)
        await p.play(g, 30)
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.state.cores == 3 && g.screen.offers.isEmpty)
        #expect(g.screen.status == .review)
        #expect(try await p.launch().screen.state.cores == 3)
    }
    // @spec CLI-REV-004, CLI-REV-021
    @Test func theLaterStageThenNewerRulesThenMoreOperationsWins() {
        func side(_ stage: String, _ version: Int, _ operations: String) -> MachineState { var s = building(stage); s.stateVersion = version; s.operations = operations; return s }
        let rising = [side("computer", 4, "9000"), side("server", 2, "99999"), side("server", 4, "999"), side("server", 4, "1000"), side("server", 4, "2000")]
        for (i, a) in rising.enumerated() { for (j, b) in rising.enumerated() { #expect(a.isBehind(b) == (i < j)) } }
        func answer(_ choices: [String], cloud: MachineState, proposed: MachineState, bounded: MachineState? = nil) -> Choice? {
            let b = { BranchAnswer(deviceName: "iPhone", state: $0, purchaseCount: 1) }
            return ConflictAnswer(conflictId: "f", comparisonId: "v", expected: Position(generation: 1, revision: 1, checkpointId: "c"), cloud: b(cloud), proposed: b(proposed), bounded: bounded.map(b), choices: choices, claimedSeconds: 0, availableSeconds: nil, lastSyncAt: nil, reason: "divergence").further
        }
        let all = ["cloud", "proposed", "bounded", "recheck"]
        #expect(answer(all, cloud: rising[0], proposed: rising[1]) == .proposed)
        #expect(answer(all, cloud: rising[1], proposed: rising[0]) == .cloud)
        #expect(answer(all, cloud: rising[1], proposed: rising[1]) == .cloud, "Equal saves stay with the shared one")
        #expect(answer(["cloud", "bounded"], cloud: rising[1], proposed: rising[4], bounded: rising[3]) == .bounded, "Only what the server offers")
        #expect(answer(["cloud"], cloud: rising[0], proposed: rising[4]) == .cloud)
        #expect(answer([], cloud: rising[0], proposed: rising[4]) == nil)
    }
    // Pins: the server confirms such time by itself once it has passed (machine, divergence and archives).
    // @spec CLI-REV-005
    @Test(arguments: [86_400, 86_401]) func timeThatOnlyRanAheadIsLeftToTheServer(_ early: Int) async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]; ahead(p, .proposed)
        p.cloud.conflicts[id]!.merge(["reason": "clock", "choices": ["cloud", "recheck"], "claimedSeconds": early + 600, "availableSeconds": 600] as JSON) { $1 }
        p.cloud.undecided = false; await p.connect(g)
        #expect(p.cloud.requests("POST /v1/conflicts").count == (early > 86_400 ? 1 : 0))
        #expect(g.screen.status == (early > 86_400 ? .synced : .review))
        #expect(g.screen.state.cores == (early > 86_400 ? 2 : 3))
    }
    // Pins: a choice names the comparison it was made for (machine, divergence and archives).
    // @spec CLI-REV-006, CLI-REV-004, CLI-REV-025
    @Test(arguments: [Choice.cloud, .proposed]) func theFurtherSaveIsKeptByItself(_ side: Choice) async throws {
        let (p, g) = try await Phone.inConflict(); ahead(p, side)
        p.cloud.undecided = false; await p.connect(g)
        let sent = try #require(p.cloud.requests("POST /v1/conflicts").last), conflict = try #require(p.cloud.conflicts.values.first)
        #expect(sent.path == "/v1/conflicts/\(try #require(conflict["conflictId"] as? String))/resolve")
        #expect(odd(try #require(sent.body["expected"])) == odd(try #require(conflict["expected"])))
        #expect(sent.body["comparisonId"] as? String == conflict["comparisonId"] as? String)
        #expect(sent.body["choice"] as? String == side.rawValue)
        #expect((g.screen.state.cores, g.screen.state.memory) == (side == .cloud ? (2, 2) : (3, 1)))
        #expect(g.screen.status == .synced)
        #expect(g.screen.notices.contains(.otherSaveFurther) == (side == .cloud), "Only told when the machine on screen changes")
    }
    // Pins: an outdated comparison is refused even when the position matches (machine, divergence and archives).
    // @spec CLI-REV-007
    @Test(arguments: ["staleComparison", "stalePosition"]) func anOutdatedComparisonIsMadeAgain(_ code: String) async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]; ahead(p, .proposed)
        p.cloud.undecided = false; p.cloud.hold("POST /v1/conflicts/\(id)/resolve")
        p.cloud.answer("POST /v1/conflicts", FakeCloud.problem(409, code))
        let syncing = Task { await p.connect(g) }
        try await until { !p.cloud.requests("POST /v1/conflicts").isEmpty }
        ahead(p, .cloud); p.cloud.conflicts[id]!["comparisonId"] = "comparison-new"
        p.cloud.release("POST /v1/conflicts/\(id)/resolve"); await syncing.value; await p.sync(g)
        let sent = p.cloud.requests("POST /v1/conflicts")
        #expect(sent.count == 2 && sent[0].body["choice"] as? String == "proposed")
        #expect(sent.last?.body["comparisonId"] as? String == "comparison-new" && sent.last?.body["choice"] as? String == "cloud")
        #expect(g.screen.status == .synced)
    }
    // @spec CLI-REV-009
    @Test func laterDecisionsAreSentBeforeTheSavesAreCompared() async throws {
        let (p, g) = try await Phone.inConflict(); ahead(p, .cloud)
        await p.play(g, 5); p.connection = .none; #expect(await g.tap(.overclock) == .saved)
        p.cloud.forget(); p.cloud.undecided = false; await p.connect(g)
        let routes = p.cloud.sent.map(\.path)
        let upload = try #require(routes.firstIndex(of: "/v1/replays")), choice = try #require(routes.firstIndex { $0.hasSuffix("/resolve") })
        #expect(upload < choice)
        #expect(p.cloud.uploadsSent.contains { $0.actions.contains { $0["kind"] as? String == "overclock" } })
    }
    // @spec CLI-REV-014, CLI-REV-025
    @Test func aDecisionMadeElsewhereIsAdoptedAndUnsentPlayStaysRecoverable() async throws {
        let (p, g) = try await Phone.inConflict()
        p.connection = .none; #expect(await g.tap(.overclock) == .saved)
        p.cloud.saves[p.save.id]!.conflicts = []; p.cloud.saves[p.save.id]!.generation += 1; p.cloud.saves[p.save.id]!.revision = 0
        await p.connect(g)
        #expect((g.screen.state.cores, g.screen.state.memory) == (2, 2))
        #expect(g.screen.status == .synced)
        #expect(g.screen.notices.contains(.otherSaveFurther))
        #expect(try await g.recoverableSaves().contains { $0.onThisDevice })
    }
    // @spec CLI-REV-015
    @Test func twoSavesThatAreAlreadySettledNeedNoChoice() async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]; ahead(p, .proposed)
        p.cloud.undecided = false; p.cloud.answer("POST /v1/conflicts/\(id)/resolve", FakeCloud.problem(409, "staleComparison"))
        p.cloud.hold("POST /v1/conflicts/\(id)/resolve"); let syncing = Task { await p.connect(g) }
        try await until { !p.cloud.requests("POST /v1/conflicts").isEmpty }
        p.cloud.saves[p.save.id]!.conflicts = []; p.cloud.saves[p.save.id]!.generation += 1; p.cloud.saves[p.save.id]!.revision = 0
        p.cloud.release("POST /v1/conflicts/\(id)/resolve"); await syncing.value; await p.sync(g)
        #expect(p.cloud.requests("POST /v1/conflicts").count == 1)
        #expect(g.screen.status == .synced)
        #expect(g.screen.state.memory == 2)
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

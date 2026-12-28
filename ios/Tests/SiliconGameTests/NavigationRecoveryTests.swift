import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct NavigationRecovery {
    // Pins the choices returned by Machine independently of the clock task.
    // @spec CLI-REV-021, CLI-REV-004, CLI-REV-006
    @Test(arguments: [true, false]) func onlyTheCurrentChoicesCanBeSubmitted(_ withdrawn: Bool) async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]
        p.cloud.conflicts[id]!["rechecking"] = true
        p.cloud.conflicts[id]!["lastSyncAt"] = nil
        p.cloud.conflicts[id]!["choices"] = withdrawn ? [] : ["cloud", "recheck"]
        let review = try await g.openReview()
        #expect(review.lastSharedSync == nil)
        #expect(review.choices == (withdrawn ? [] : [.cloud, .recheck]))
        p.cloud.forget()
        _ = try? await g.choose(withdrawn ? .cloud : .proposed)
        #expect(p.cloud.requests("POST /v1/conflicts").isEmpty)
        #expect(g.screen.status == .review)
    }

    // @spec CLI-REV-023, CLI-REV-007
    @Test func aMissingLastSyncIsAChangeEvenWhenDeviceNamesAreIdentical() async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]
        var c = try #require(p.cloud.conflicts[id])
        var proposed = try #require(c["proposed"] as? JSON)
        proposed["deviceName"] = (c["cloud"] as? JSON)?["deviceName"]
        c["proposed"] = proposed
        p.cloud.conflicts[id] = c
        let first = try await g.openReview()
        try #require(first.lastSharedSync != nil)
        c.removeValue(forKey: "lastSyncAt")
        c["comparisonId"] = "replacement"
        p.cloud.conflicts[id] = c
        let second = try await g.openReview()
        #expect(second.changed.contains("lastSyncAt"))
        #expect(second.lastSharedSync == nil && second.versions.count == 2)
        #expect(!second.changed.contains("deviceName"))
    }

    private func archive() async throws -> (Phone, Game, String) {
        let (p, g) = try await Phone.synced()
        let branch = p.cloud.branch("before", "Other iPad", p.save.state, purchases: 1)
        p.cloud.saves[p.save.id]!.archives = [["archiveId": "old", "branch": branch, "expiresAt": iso(p.cloud.now + 86400)]]
        let item = try #require(try await g.recoverableSaves().first { !$0.onThisDevice })
        return (p, g, item.id)
    }

    // @spec CLI-ARCH-006, CLI-ARCH-008, CLI-SET-011
    @Test func aRemovedArchiveInvalidatesItsConfirmation() async throws {
        let (p, g, id) = try await archive()
        guard case .needsConfirmation = try await g.restore(id, confirmed: false) else {
            Issue.record("Expected a preview for the available archive"); return
        }
        p.cloud.saves[p.save.id]!.archives = []
        _ = try? await g.restore(id, confirmed: true)
        #expect(p.cloud.requests("POST /v1/archives").isEmpty)
    }

    // @spec CLI-ARCH-007, CLI-ARCH-008, CLI-SET-011
    @Test func anInterveningPurchaseRequiresAnotherPreview() async throws {
        let (p, g, id) = try await archive()
        guard case .needsConfirmation = try await g.restore(id, confirmed: false) else {
            Issue.record("Missing initial preview"); return
        }
        #expect(await g.tap(memory) == .saved)
        await p.sync(g)
        _ = try? await g.restore(id, confirmed: true)
        #expect(p.cloud.requests("POST /v1/archives").isEmpty)
        #expect(g.screen.state.memory == 2)
    }

    // Pins the restore request to the position and archive described by Machine.
    // @spec CLI-ARCH-009, CLI-ARCH-011, CLI-ARCH-013, CLI-SYNC-004
    @Test func decisionsAfterSubmissionStayOnTheirOwnRecoverableHistory() async throws {
        let (p, g, id) = try await archive(), route = "POST /v1/archives/old/restore"
        _ = try await g.restore(id, confirmed: false)
        let before = p.save.position
        p.cloud.forget()
        p.cloud.hold(route)
        defer { p.cloud.release(route) }
        let result = Task { try await g.restore(id, confirmed: true) }
        try await until { !p.cloud.requests(route).isEmpty }
        let sent = try #require(p.cloud.requests(route).first)
        #expect(odd(try #require(sent.body["expected"])) == odd(before))
        #expect(p.stored.contains(try #require(sent.key)))
        #expect(await g.tap(memory) == .saved)
        #expect(p.cloud.uploadsSent.isEmpty)
        p.cloud.release(route)
        #expect(try await result.value == .done)
        await p.sync(g)
        #expect(g.screen.state.memory == 1)
        #expect(p.cloud.uploadsSent.isEmpty)
        p.connection = .none
        let restarted = try await p.launch()
        let saved = try #require(try await restarted.recoverableSaves().first { $0.onThisDevice })
        _ = try await restarted.restore(saved.id, confirmed: false)
        #expect(try await restarted.restore(saved.id, confirmed: true) == .done)
        #expect(restarted.screen.state.memory == 2)
    }

    // @spec CLI-ARCH-003, CLI-REV-012
    @Test func offlineUnconfirmedPlayCannotProduceCloudApproval() async throws {
        let (p, g, id) = try await archive()
        p.connection = .none
        #expect(await g.tap(memory) == .saved)
        if case .needsConfirmation = try? await g.restore(id, confirmed: false) {
            Issue.record("A disconnected cloud restore offered confirmation")
        }
        await p.connect(g)
        #expect(p.cloud.requests("POST /v1/archives").isEmpty)
        #expect(p.save.state.memory == 2)
    }

    // @spec CLI-REV-033, CLI-REV-034, CLI-REV-035, CLI-REV-014
    @Test func localRestoreOfflineIsReversibleOnTheSameMachine() async throws {
        let (p, g) = try await Phone.inConflict(), original = g.screen.saveId
        p.connection = .none
        #expect(await g.tap(.overclock) == .saved)
        p.cloud.saves[p.save.id]!.conflicts = []
        p.cloud.saves[p.save.id]!.generation += 1
        p.cloud.saves[p.save.id]!.revision = 0
        await p.connect(g)
        p.connection = .none
        p.cloud.forget()
        let copy = try #require(try await g.recoverableSaves().first { $0.onThisDevice })
        #expect(await g.tap(.overclock) == .saved)
        _ = try await g.restore(copy.id, confirmed: false)
        #expect(try await g.restore(copy.id, confirmed: true) == .done)
        #expect(g.screen.saveId == original && g.screen.state.cores == 3)
        let restart = try await p.launch()
        let undo = try #require(try await restart.recoverableSaves().first { $0.onThisDevice && $0.id != copy.id })
        _ = try await restart.restore(undo.id, confirmed: false)
        #expect(try await restart.restore(undo.id, confirmed: true) == .done)
        #expect(restart.screen.saveId == original && restart.screen.state.cores == 2)
        #expect(p.cloud.sent.isEmpty)
    }

    // Pins Access's expired refresh response to the credential that made the request.
    // @spec CLI-SYNC-032, CLI-SYNC-012
    @Test func rejectedRefreshLeavesTheOtherSessionAlone() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        let vault = Vault(store: p.secrets), id = g.screen.saveId
        try #require(try vault.session(id) != nil)
        let (other, game) = try await Phone.synced()
        let separate = try #require(try Vault(store: other.secrets).session(game.screen.saveId))
        try vault.keep(separate, for: "separate-save")
        p.cloud.answer("POST /v1/replays", FakeCloud.problem(401, "unauthorized"))
        p.cloud.answer("POST /v1/sessions/refresh", FakeCloud.problem(401, "unauthorized"))
        #expect(await g.tap(memory) == .saved)
        await p.sync(g)
        #expect(p.cloud.requests("POST /v1/sessions/refresh").count == 1)
        #expect(try vault.session(id) == nil)
        #expect(try vault.session("separate-save")?.sessionId == separate.sessionId)
        #expect(g.screen.state.memory == 2)
    }

    // @spec CLI-ARCH-014, CLI-ARCH-013, CLI-ARCH-010
    @Test func refusedJobReleasesLaterPlayAgainstTheOriginalPosition() async throws {
        let (p, g, id) = try await archive(), get = "GET /v1/jobs/refused"
        _ = try await g.restore(id, confirmed: false)
        let original = p.save.position
        p.cloud.forget()
        p.cloud.answer("POST /v1/archives", .json(202, ["jobId": "refused", "status": "queued"]))
        p.cloud.answer(get, .json(200, ["jobId": "refused", "status": "failed", "problem": ["code": "stalePosition"]]))
        p.cloud.hold(get)
        defer { p.cloud.release(get) }
        let request = Task { try? await g.restore(id, confirmed: true) }
        try await until { !p.cloud.requests(get).isEmpty }
        #expect(await g.tap(memory) == .saved)
        #expect(p.cloud.uploadsSent.isEmpty)
        p.cloud.release(get)
        #expect(await request.value != .done)
        await p.connect(g)
        let sent = try #require(p.cloud.uploadsSent.first)
        #expect(odd(try #require(sent.body["base"])) == odd(original))
        #expect(p.save.state.memory == 2 && g.screen.status == .synced)
        #expect(p.cloud.requests("POST /v1/archives").count == 1)
    }
}

extension NavigationRecovery {
    // @spec CLI-REV-027, CLI-REV-030, CLI-REV-031, CLI-ARCH-006
    @Test func aPartialArchivePageCannotAuthorizeRestore() async throws {
        let (p,g,id) = try await archive()
        let route = "GET /v1/archives"
        let page: JSON = ["items":p.cloud.saves[p.save.id]!.archives,"nextCursor":"more"]
        p.cloud.answer(route, .json(200,page), .offline, .json(200,page), .offline)
        let result = try await g.recoverableSaves()
        #expect(result.contains { $0.id == id })
        #expect(g.archivesUnavailable)
        await #expect(throws: (any Error).self) { try await g.restore(id,confirmed:false) }
        await #expect(throws: (any Error).self) { try await g.restore(id,confirmed:true) }
        #expect(p.cloud.requests("POST /v1/archives").isEmpty)
        p.cloud.answer(route, .json(200,page), .json(200,["items":[]] as JSON))
        let refreshed = try await g.recoverableSaves()
        #expect(refreshed.contains { $0.id == id })
        #expect(!g.archivesUnavailable)
    }

    // @spec CLI-REV-027, CLI-REV-028, CLI-REV-030, CLI-REV-036
    @Test func deviceCopiesRemainInspectableDuringSlowOrBlockedCloudChecks() async throws {
        let (p,g,_) = try await archive()
        let route = "GET /v1/archives"
        p.cloud.forget()
        p.cloud.hold(route)
        defer { p.cloud.release(route) }
        let loading = Task { try await g.cloudCopies() }
        try await until { !p.cloud.requests(route).isEmpty }
        let local = try await g.deviceCopies()
        #expect(local.ready && local.items.isEmpty)
        p.cloud.release(route)
        #expect(try await loading.value.items.count == 1)
        p.connection = .mobile
        g.wifiOnly = true
        p.cloud.forget()
        let blocked = try await g.cloudCopies()
        #expect(blocked.issue?.contains("Wi-Fi") == true && g.archivesUnavailable)
        #expect(p.cloud.requests(route).isEmpty)
        try await g.store.change { $0.reviewing = true }
        let review = try await g.deviceCopies()
        #expect(!review.ready && review.items == local.items)
    }

}

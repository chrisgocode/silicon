import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct NavigationAccounts {
    private let delete = "POST /v1/account/deletion"

    // @spec CLI-DEL-015, CLI-SET-012
    @Test func aCanceledPreviewCannotResumeAfterRestart() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        let before = p.secrets.items
        _ = try await g.deleteAccount(confirmed: false)
        #expect(p.secrets.items == before)
        let again = try await p.launchSynced()
        #expect(again.screen.saveId == g.screen.saveId)
        #expect(p.cloud.requests(delete).isEmpty)
        #expect(p.cloud.requests("POST /v1/apple/reauthenticate").isEmpty)
    }

    // Pins the one permitted retry in Access. A 401 on this operation cannot start an ordinary refresh.
    // @spec CLI-ACCT-005, CLI-ACCT-023, CLI-ACCT-024, CLI-DEL-001, CLI-DEL-010, CLI-DEL-013
    @Test func anUncertainDeletionSurvivesNewPlayAndCannotBeReplaced() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.answer(delete, .offline, .offline, .offline, .offline, .offline, .offline)
        _ = try? await g.deleteAccount(confirmed: true)
        let request = try #require(p.cloud.requests(delete).first)
        p.connection = .none
        #expect(await g.tap(memory) == .saved)
        let resumed = try await p.launch()
        #expect(resumed.screen.state.memory == 2)
        await p.connect(resumed)
        _ = try? await resumed.deleteAccount(confirmed: true)
        await p.sync(resumed)
        let sent = p.cloud.requests(delete)
        #expect(sent.count > 1)
        #expect(sent.allSatisfy { $0.key == request.key && $0.bytes == request.bytes })
        #expect(p.cloud.uploadsSent.isEmpty)
        #expect(p.cloud.requests("POST /v1/guests").isEmpty)
        #expect(p.cloud.requests("POST /v1/saves/import").isEmpty)
        let key = try #require(request.key)
        #expect(p.secrets.items.values.contains { $0.contains(key) })
    }

    // @spec CLI-ACCT-004, CLI-DEL-002, CLI-DEL-005, CLI-DEL-007, CLI-DEL-009, CLI-DEL-012
    @Test func twoAccountsHaveIndependentAcceptedReceipts() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        let route = "GET /v1/deletions/"
        var secrets: [String: String] = [:]
        for (index, name) in ["ada", "bob"].enumerated() {
            if index > 0 {
                _ = try await g.eraseLocalSave(confirmed: true)
                p.apple.person = name
                try await g.signInWithApple()
                await p.sync(g)
            }
            let id = "receipt-" + name
            let save = g.screen.saveId
            p.cloud.answer(delete, .json(202, ["deletionId": id, "acceptedAt": iso(p.cloud.now)]))
            #expect(try await g.deleteAccount(confirmed: true) == .done)
            let sent = try #require(p.cloud.requests(delete).last)
            secrets[id] = try #require(sent.body["statusSecret"] as? String)
            #expect(try Vault(store: p.secrets).session(save) == nil)
        }
        let device = p.secrets.items.values
        for (id, secret) in secrets {
            #expect(device.contains { $0.contains(id) && $0.contains(secret) }, "Lost the pending receipt for \(id)")
            #expect(!p.stored.contains(secret))
        }
        p.cloud.forget()
        let latest = try await p.launchSynced()
        p.clock.advance(120)
        await latest.idle()
        for (id, secret) in secrets {
            let polls = p.cloud.requests(route + id)
            #expect(!polls.isEmpty && polls.allSatisfy { $0.token == secret })
        }
        #expect(latest.screen.saveId == g.screen.saveId)
    }

    // @spec CLI-DEL-006, CLI-DEL-010, CLI-ACCT-006, CLI-ACCT-022
    @Test func expiredStatusIsNotCompletionOrPermissionToImport() async throws {
        let (p, g) = try await Phone.synced()
        _ = try await g.deleteAccount(confirmed: true)
        p.cloud.forget()
        p.cloud.answer("GET /v1/deletions/", FakeCloud.problem(404, "notFound"))
        let again = try await p.launchSynced()
        #expect(!p.cloud.requests("GET /v1/deletions/").isEmpty)
        #expect(p.secrets.items.values.contains { $0.contains("deletion-1") })
        #expect(await again.tap(memory) == .saved)
        await p.connect(again)
        #expect(p.cloud.requests(delete).isEmpty)
        #expect(p.cloud.uploadsSent.isEmpty)
        for path in ["guests", "sessions/refresh", "saves/import"] {
            #expect(p.cloud.requests("POST /v1/" + path).isEmpty)
        }
    }

    // A v1 Keychain entry survives even when the originating machine is gone.
    // @spec CLI-DEL-003, CLI-DEL-005, CLI-DEL-017
    @Test func anOrphanedLegacyReceiptCannotCloseTheActivePlayer() async throws {
        let (p, g) = try await Phone.synced()
        let old = Vault.Deletion(saveId: "erased", request: .init(path: "/v1/account/deletion", key: UUID().uuidString, body: "{}"),
                                 statusSecret: Vault.secret(), deletionId: "prior")
        try Vault(store: p.secrets).write("deletion", old)
        let restart = try await p.launchSynced()
        #expect(restart.screen.saveId == g.screen.saveId)
        #expect(!restart.screen.offers.contains(.eraseLocalSave))
        let checks = p.cloud.requests("GET /v1/deletions/prior")
        #expect(!checks.isEmpty && checks.allSatisfy { $0.token == old.statusSecret })
        #expect(await restart.tap(memory) == .saved)
        await p.sync(restart)
        #expect(p.save.state.memory == 2)
    }

    // Pins the same three-second departure bound as ordinary handover.
    // @spec CLI-SET-017, CLI-SET-006, CLI-SYNC-025, CLI-SYNC-026
    @Test func pendingUploadIsCountedInTheDeparturePreview() async throws {
        let (p, g) = try await Phone.waiting(apple: true)
        let route = "POST /v1/replays"
        p.cloud.hold(route)
        defer { p.cloud.release(route) }
        let original = g.screen.saveId
        let preview = try await p.passing(3.5) { try await g.signOut(confirmed: false) }
        guard case .needsConfirmation(let warning) = preview else {
            Issue.record("No warning for an upload that timed out"); return
        }
        #expect(says(warning, "device"))
        #expect(g.screen.saveId == original)
        #expect(p.cloud.uploadsSent.count == 1)
        #expect(try Vault(store: p.secrets).session(original) != nil)
    }

    // Simulate a legacy Keychain writer crossing the outgoing upload. The
    // transport has processed the request but its answer is still held.
    // @spec CLI-DEL-018, CLI-ACCT-023, CLI-DEL-003
    @Test func anUploadReceiptDuringDeletionIsHeldUntilRefusal() async throws {
        let (p, g) = try await Phone.synced()
        let route = "POST /v1/replays", vault = Vault(store: p.secrets)
        let session = try #require(try vault.session(g.screen.saveId))
        p.cloud.hold(route)
        defer { p.cloud.release(route) }
        #expect(await g.tap(memory) == .saved)
        p.clock.advance(1)
        try await until { !p.cloud.uploadsSent.isEmpty }
        let secret = Vault.secret()
        let body = odd(["confirm": true, "statusSecret": secret, "refreshToken": session.refreshToken])
        let operation = Vault.Pending(path: "/v1/account/deletion", key: UUID().uuidString.lowercased(), body: body)
        try vault.write("deletion", Vault.Deletion(saveId: g.screen.saveId, request: operation, statusSecret: secret))
        p.cloud.answer(delete, .offline)
        p.cloud.release(route)
        await g.idle()
        #expect(await g.store.decisions() == 1, "Do not consume the original prefix until refusal")
        #expect(g.screen.state.memory == 2)
        let upload = try #require(p.cloud.uploadsSent.first?.body["uploadId"] as? String)
        let path = p.directory.appendingPathComponent("saves/" + g.screen.saveId + ".sqlite")
        let db = try Database(path)
        #expect(try db.rows("select * from receipt where upload = ?", upload).count == 1)
        p.cloud.answer(delete, FakeCloud.problem(403, "forbidden"))
        for _ in 0..<2 { p.clock.advance(61); await p.connect(g) }
        #expect(!p.cloud.requests(delete).isEmpty)
        #expect(await g.store.decisions() == 0)
        #expect(p.cloud.uploadsSent.filter { $0.body["uploadId"] as? String == upload }.count == 1)
    }

    // @spec CLI-NAV-018, CLI-NAV-017, CLI-UI-111
    @Test func changingMachinesResetsTheBatchAndRejectsLateSnapshots() async throws {
        let (p, g) = try await Phone.learner(learning("server"))
        g.buy(.ten)
        g.show(.power)
        g.openSkills()
        let old = try await g.look()
        let original = g.screen.saveId
        p.connection = .none
        _ = try await g.eraseLocalSave(confirmed: true)
        try #require(g.screen.saveId != original)
        try g.put(old)
        #expect(g.screen.batch == .one && g.screen.section != .power)
        #expect(g.screen.tree == nil && g.screen.saveId != original)
    }
}

@MainActor struct DeletionStorageFailures {
    // @spec CLI-DEL-010, CLI-DEL-013, CLI-ACCT-023
    @Test func unreadableReceiptsCannotBeTreatedAsAnEmptyQueue() async throws {
        let (phone,game) = try await Phone.synced()
        let invalid = Data("{".utf8)
        try phone.secrets.write("deletions",invalid)
        let vault = Vault(store:phone.secrets)
        #expect(throws:DecodingError.self) { try vault.blocked(game.screen.saveId,nil) }
        #expect(try phone.secrets.read("deletions") == invalid)
    }
}

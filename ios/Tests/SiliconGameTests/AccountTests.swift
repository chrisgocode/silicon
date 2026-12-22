import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct Accounts {
    func losing(_ r: Guarded) -> String? { if case .needsConfirmation(let what) = r { what } else { nil } }

    // @spec CLI-ACCT-001
    @Test func aGuestIsOfferedAppleLinking() async throws {
        let (p, g) = try await Phone.synced()
        #expect(g.accountOffers.contains(.linkApple))
        #expect(losing(try await g.signOut(confirmed: false)) != nil)
        #expect(g.screen.offers.contains(.linkApple))
        try await g.accept(.linkApple); await p.sync(g)
        #expect(p.save.linked == "ada")
        #expect(!g.accountOffers.contains(.linkApple))
    }
    // @spec CLI-ACCT-002, CLI-ACCT-012
    @Test func switchingAccountsKeepsUnsentPlayAndNeverMixesIt() async throws {
        let (p, g) = try await Phone.synced(apple: true), ada = g.screen.saveId, adaCloud = p.save.id
        p.connection = .none; #expect(await g.tap(memory) == .saved)
        #expect(try await g.signOut(confirmed: true) == .done)
        p.connection = .wifi; p.apple.person = "bob"
        try await g.signInWithApple(); await p.sync(g)
        #expect(g.screen.saveId != ada)
        #expect(p.cloud.saves["apple-bob"]?.state.memory == 1)
        #expect(p.cloud.saves[adaCloud]?.state.memory == 1)
        try await g.open(save: ada)
        #expect(g.screen.state.memory == 2)
    }
    // @spec CLI-ACCT-003
    @Test func erasingUnsentPlayStatesWhatIsLostAndAsks() async throws {
        let (p, g) = try await Phone.synced()
        p.connection = .none; #expect(await g.tap(memory) == .saved)
        #expect(losing(try await g.eraseLocalSave(confirmed: false))?.isEmpty == false)
        #expect(g.screen.state.memory == 2)
        #expect(try await g.eraseLocalSave(confirmed: true) == .done)
        #expect(g.screen.state.memory == 1)
    }
    // Pins: a repeated deletion is recognized only by the identical key and body (access, identity lifecycle).
    // @spec CLI-ACCT-004, CLI-ACCT-005
    @Test func deletionIsSavedBeforeItIsSentAndRepeatedExactly() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        #expect(losing(try await g.deleteAccount(confirmed: false)) != nil)
        #expect(p.cloud.requests("POST /v1/account/deletion").isEmpty)
        p.cloud.hold("POST /v1/account/deletion"); p.cloud.answer("POST /v1/account/deletion", .loseReply)
        let job = Task { _ = try? await g.deleteAccount(confirmed: true) }
        try await until { !p.cloud.requests("POST /v1/account/deletion").isEmpty }
        let first = p.cloud.requests("POST /v1/account/deletion")[0], kept = p.secrets.items.values.map { String(decoding: $0, as: UTF8.self) }.joined()
        #expect(kept.contains(first.key!))
        #expect(kept.contains(first.body["statusSecret"] as! String))
        #expect(!p.stored.contains(first.body["statusSecret"] as! String))
        p.cloud.release("POST /v1/account/deletion")
        let again = try await p.launch(); p.clock.advance(61); await again.idle(); await job.value
        let all = p.cloud.requests("POST /v1/account/deletion")
        #expect(all.count >= 2)
        #expect(all.allSatisfy { $0.key == first.key && $0.bytes == first.bytes })
    }
    // @spec CLI-ACCT-006
    @Test func afterDeletionTheLocalSaveIsOnlyOfferedForErasing() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        #expect(try await g.deleteAccount(confirmed: true) == .done); await p.sync(g)
        #expect(g.screen.offers.contains(.eraseLocalSave))
        #expect(g.screen.state.cores == 2)
        p.cloud.forget(); #expect(await g.tap(memory) == .saved); await p.connect(g)
        #expect(p.cloud.uploadsSent.isEmpty)
        #expect(p.cloud.requests("POST /v1/saves/import").isEmpty)
    }
    // @spec CLI-ACCT-014
    @Test func aRefusedDeletionAsksAgain() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.cloud.answer("POST /v1/account/deletion", .offline, FakeCloud.problem(403, "forbidden"))
        _ = try? await g.deleteAccount(confirmed: true); p.clock.advance(61); await g.idle()
        #expect(g.screen.offers.contains(.confirmDeletionAgain))
        let count = p.cloud.requests("POST /v1/account/deletion").count
        p.clock.advance(120); await g.idle()
        #expect(p.cloud.requests("POST /v1/account/deletion").count == count)
    }
    // Pins: a guest's signed checkpoint starts a new profile at that exact state (machine, continuing from a signed save).
    // @spec CLI-ACCT-007, CLI-ACCT-008
    @Test(arguments: [false, true]) func aGuestWhoseCredentialIsGoneContinuesOnANewProfile(_ newPhone: Bool) async throws {
        var (p, g) = try await Phone.synced(); let old = p.save.id
        p.connection = .none; #expect(await g.tap(memory) == .saved)
        if newPhone { p.secrets.eraseAll(); g = try await p.launch() } else { p.cloud.revoke() }
        #expect(g.screen.state.memory == 2)
        await p.connect(g); p.clock.advance(61); await g.idle()
        #expect(p.cloud.saves.count == 2)
        let new = try #require(p.cloud.saves.keys.first { $0 != old })
        #expect((p.cloud.saves[new]!.state.cores, p.cloud.saves[new]!.state.memory) == (2, 2))
        #expect(p.cloud.requests("POST /v1/saves/import").count == 1)
        #expect(p.cloud.uploadsSent.last?.position == 1)
        #expect(g.screen.status == .synced)
    }
    // @spec CLI-ACCT-017
    @Test func aSlowSignInStillLoadsTheCloudSave() async throws {
        let p = Phone(); p.cloud.create("apple-ada", linked: "ada"); p.cloud.playElsewhere("apple-ada", [event(5, "buy", item: "core", quoted: "40")])
        let g = try await p.launch(); await g.idle()
        p.cloud.hold("GET /v1/bootstrap"); try await g.signInWithApple()
        p.clock.advance(8); await g.refresh(); p.cloud.release("GET /v1/bootstrap"); await p.sync(g)
        #expect(g.screen.status == .synced)
        #expect(g.screen.state.cores == 2)
    }
    // Pins: a checkpoint of an Apple-linked profile is refused with 409 accountExists (machine, continuing from a signed save).
    // @spec CLI-ACCT-009
    @Test func aLinkedCheckpointLeadsToAppleSignIn() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.answer("POST /v1/saves/import", FakeCloud.problem(409, "accountExists"))
        p.cloud.revoke(); #expect(await g.tap(memory) == .saved); await p.sync(g); p.clock.advance(61); await g.idle()
        #expect(g.screen.offers.contains(.signInWithApple))
        #expect(g.screen.state.memory == 2)
        #expect(p.cloud.requests("POST /v1/saves/import").count == 1)
    }
    // @spec CLI-ACCT-010
    @Test func aGuestThatNeverSyncedStartsOver() async throws {
        let p = Phone(); p.cloud.answer("POST /v1/replays", .offline)
        let g = try await p.launch(); await g.idle(); await p.play(g, 5); #expect(await g.tap(core) == .saved); await p.sync(g)
        p.cloud.revoke(); p.clock.advance(61); await g.idle(); await p.sync(g)
        let last = try #require(p.cloud.uploadsSent.last)
        #expect(last.position == 0)
        #expect(last.body["startedAt"] != nil)
        #expect(last.events.first?["sequence"] as? Int == 1)
        #expect(p.cloud.requests("POST /v1/saves/import").isEmpty)
        #expect(p.save.state.cores == 2)
    }
    // @spec CLI-ACCT-011
    @Test func signingInAsAGuestLinksFirst() async throws {
        let (p, g) = try await Phone.synced()
        try await g.signInWithApple(); await p.sync(g)
        #expect(p.cloud.requests("POST /v1/apple/link").count == 1)
        #expect(p.cloud.requests("POST /v1/apple/sign-in").isEmpty)
        #expect(g.screen.state.cores == 2)
    }
    // @spec CLI-ACCT-019, CLI-ACCT-021
    @Test(arguments: [false, true]) func onlyAPlayedSaveIsOfferedAfterAReinstall(_ played: Bool) async throws {
        let p = Phone(); var g = try await p.launch(); await g.idle()
        if played { await p.play(g, 5); #expect(await g.tap(core) == .saved); await p.sync(g) }
        p.reinstall(); g = try await p.launch(); await g.idle()
        #expect(g.screen.offers.contains(.loadCloudSave) == played)
    }
    // @spec CLI-ACCT-011, CLI-ACCT-012
    @Test func whenTheAppleIdHasAProfileTheGuestIsKeptApart() async throws {
        let (p, g) = try await Phone.synced(), guest = g.screen.saveId, guestCloud = p.save.id
        p.cloud.create("apple-ada", linked: "ada")
        try? await g.signInWithApple(); await p.sync(g)
        #expect(g.screen.saveId == guest)
        #expect(g.screen.offers.contains(.signInWithApple))
        try await g.accept(.signInWithApple); await p.sync(g)
        #expect(g.screen.saveId != guest)
        #expect(try g.savesOnDevice().contains(guest))
        #expect(p.cloud.saves["apple-ada"]!.revision == 0)
        #expect(p.cloud.saves[guestCloud]!.state.cores == 2)
    }
    // @spec CLI-ACCT-013
    @Test func anInterruptedImportIsFinishedBeforeAnyUpload() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.revoke(); p.cloud.answer("POST /v1/saves/import", .offline)
        #expect(await g.tap(memory) == .saved); await p.sync(g); p.cloud.forget()
        let again = try await p.launch(); await p.sync(again); p.clock.advance(61); await again.idle()
        let posts = p.cloud.sent.filter { $0.method == "POST" }.map(\.path)
        #expect(try #require(posts.firstIndex(of: "/v1/saves/import")) < #require(posts.firstIndex(of: "/v1/replays")))
        #expect(!posts.contains("/v1/guests"))
        #expect(p.save.state.memory == 2)
    }
    // @spec CLI-ACCT-015
    @Test(arguments: [false, true]) func aLinkedPlayerWithoutACredentialIsOfferedAppleSignIn(_ missing: Bool) async throws {
        var (p, g) = try await Phone.synced(apple: true)
        if missing { p.secrets.eraseAll(); g = try await p.launch() } else { p.cloud.revoke() }
        #expect(await g.tap(memory) == .saved); await p.sync(g); p.clock.advance(61); await g.idle()
        #expect(g.screen.offers.contains(.signInWithApple))
        #expect(p.cloud.saves.count == 1)
        try await g.accept(.signInWithApple); await p.sync(g)
        #expect(p.save.state.memory == 2)
    }
    // Pins: a deleted profile's checkpoint is refused with 403 (machine, continuing from a signed save).
    // @spec CLI-ACCT-016
    @Test(arguments: [(403, "forbidden"), (422, "illegalAction")]) func aRefusedImportStopsAndSaysSo(_ status: Int, _ code: String) async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.answer("POST /v1/saves/import", FakeCloud.problem(status, code))
        p.cloud.revoke(); #expect(await g.tap(memory) == .saved); await p.sync(g)
        for _ in 0..<3 { p.clock.advance(61); await g.idle() }
        #expect(p.cloud.requests("POST /v1/saves/import").count == 1)
        #expect(g.screen.notices.contains(.cannotSync))
        #expect(await g.tap(.overclock) == .saved)
    }
    // Pins: a revoked session is refused from then on (access, identity lifecycle).
    // @spec CLI-ACCT-018
    @Test func signingOutEndsTheSessionOnTheServerEvenLater() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.connection = .none
        #expect(try await g.signOut(confirmed: true) == .done)
        #expect(await g.tap(memory) == .saved)
        #expect(p.cloud.requests("POST /v1/sessions/").isEmpty)
        let again = try await p.launch(); p.cloud.answer("POST /v1/sessions/session", .loseReply)
        await p.connect(again); p.clock.advance(61); await again.idle()
        let sent = p.cloud.requests("POST /v1/sessions/session"), token = try #require(sent.first?.token)
        #expect(sent.allSatisfy { $0.key == sent[0].key })
        #expect(try await p.cloud.send(Request(method: "GET", path: "/v1/sync", headers: ["Authorization": "Bearer \(token)"])).status == 401)
        p.cloud.forget(); p.clock.advance(61); await p.connect(again)
        #expect(p.cloud.requests("POST /v1/sessions/").isEmpty)
        #expect(again.screen.state.memory == 2)
        #expect(again.accountOffers.contains(.signInWithApple))
        #expect(!again.screen.offers.contains(.loadCloudSave))
    }
    // @spec CLI-ACCT-018
    @Test func anExpiredSignInIsRenewedOnceToEndIt() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.cloud.answer("POST /v1/sessions/session", FakeCloud.problem(401, "unauthorized"))
        #expect(try await g.signOut(confirmed: true) == .done); await p.sync(g)
        #expect(p.cloud.requests("POST /v1/sessions/").map { $0.path.hasSuffix("refresh") } == [false, true, false])
        #expect(!p.secrets.items.values.contains { String(decoding: $0, as: UTF8.self).contains("access-") })
    }
    // @spec CLI-ACCT-020
    @Test(arguments: ["GET /v1/sync", "POST /v1/apple/challenges"]) func aSilentServerEndsAnAppleSignInWithinTenSeconds(_ silent: String) async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.hold(silent); await g.connectionChanged()
        if silent.hasSuffix("sync") { try await until { !p.cloud.requests(silent).isEmpty }; p.cloud.hold("POST /v1/apple/challenges") } else { await g.idle() }
        await #expect(throws: NotNow.offline) { try await p.passing(10.5) { try await g.signInWithApple() } }
        #expect(p.apple.nonces.isEmpty)
        for route in ["GET /v1/sync", "POST /v1/apple/challenges"] { p.cloud.release(route) }
        p.clock.advance(61); await g.idle()
        try await g.signInWithApple(); await p.sync(g)
        #expect(p.save.linked == "ada")
        #expect(g.screen.status == .synced)
    }
    // @spec CLI-ACCT-020
    @Test func aStuckSyncMakesWayForAppleSignIn() async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.hold("GET /v1/sync"); await g.connectionChanged()
        try await until { !p.cloud.requests("GET /v1/sync").isEmpty }
        try await p.passing(6) { try await g.signInWithApple() }
        #expect(p.save.linked == "ada")
        p.cloud.release("GET /v1/sync")
    }
    // @spec CLI-ACCT-018
    @Test func erasingASaveEndsItsSessionToo() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        #expect(try await g.eraseLocalSave(confirmed: true) == .done); await p.sync(g)
        #expect(p.cloud.requests("POST /v1/sessions/session").count == 1)
    }
}

import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct Play {
    // @spec CLI-PLAY-001, CLI-PLAY-004
    @Test func aNewPhoneCanPlayWithoutAConnectionOrAccount() async throws {
        let p = Phone(online: false), g = try await p.launch()
        #expect(g.screen.state == (try expected([])))
        await p.play(g, 5)
        #expect(await g.tap(core) == .saved)
        #expect(g.screen.state.cores == 2)
        #expect(g.screen.status == .onDevice)
        #expect(p.cloud.sent.isEmpty)
    }
    // @spec CLI-PLAY-002
    @Test func theSavedMachineIsShownBeforeAnyServerAnswers() async throws {
        let (p, _) = try await Phone.synced()
        for route in ["GET", "POST"] { p.cloud.hold(route) }
        let g = try await p.launch()
        #expect(g.screen.state.cores == 2)
        #expect(await g.tap(memory) == .saved)
        for route in ["GET", "POST"] { p.cloud.release(route) }
    }
    // @spec CLI-PLAY-003
    @Test func everythingWorksOfflineForAsLongAsThePlayerLikes() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        #expect(await g.tap(.overclock) == .saved)
        await p.play(g, 200)
        #expect(await g.tap(.research(quoted: "200")) == .saved)
        #expect(await g.tap(.repeatOn(ceiling: "2000")) == .saved)
        await p.play(g, 40 * 86_400, step: 3600)
        #expect(g.screen.state.researchLevel == 10)
        #expect(g.screen.state.tick == 205 + 40 * 86_400)
        #expect(await g.tap(.repeatOff) == .saved)
        #expect(p.cloud.sent.isEmpty)
    }
    // @spec CLI-PLAY-005
    @Test func aRevokedSessionDoesNotStopPlay() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        p.cloud.revoke()
        #expect(await g.tap(memory) == .saved)
        await p.sync(g)
        await p.play(g, 10)
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.state.memory == 2)
        #expect(try await p.launch().screen.state.memory == 2)
    }
    // Pins: a quote returns the price, the resulting rates and the limiting resource (economy, engine contract).
    // @spec CLI-PLAY-006
    @Test func numbersOnScreenComeFromTheEngine() async throws {
        let p = Phone(online: false)
        p.engine.changeQuote = { q in guard q["allowed"] as? Bool == true else { return }; q["price"] = "77"; q["rates"] = ["operationsMilli": "55000", "cyclesMilli": "55000"]; q["limiting"] = ["core"] }
        let g = try await p.launch()
        #expect(g.screen.panel.upgrades.map(\.price?.exact) == ["77", "77"])
        #expect(g.screen.panel.upgrades.allSatisfy { $0.rateAfter.exact == "55" })
    }
    // Pins: evaluate returns exactly one of complete, yield, reject or fault (economy, engine contract).
    // @spec CLI-PLAY-006
    @Test func aLongCalculationIsContinuedUntilItIsComplete() async throws {
        let p = Phone(online: false), g = try await p.launch()
        p.engine.yields = 3
        await p.play(g, 50, step: 50)
        #expect(p.engine.continued == 3)
        #expect(g.screen.state == (try expected([event(50)])))
    }
    // @spec CLI-PLAY-007
    @Test func droppedFramesDoNotChangeProduction() async throws {
        let smooth = Phone(online: false), rough = Phone(online: false), a = try await smooth.launch(), b = try await rough.launch()
        await smooth.play(a, 300, step: 1)
        await rough.play(b, 300, step: 300)
        #expect(a.screen.state.cycles == b.screen.state.cycles)
        #expect(a.screen.state.operations == b.screen.state.operations)
        #expect(a.screen.state.tick == 300)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct Saving {
    // @spec CLI-SAVE-001, CLI-SAVE-004
    @Test func aCrashLosesNothingThatWasShownAsSaved() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        await p.play(g, 5); #expect(await g.tap(memory) == .saved)
        let shown = g.screen.state
        #expect(try await p.launch().screen.state == shown)
    }
    // @spec CLI-SAVE-001
    @Test func aDecisionItsResultAndItsTimeAreSavedTogetherOrNotAtAll() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5)
        let before = g.screen.state
        p.beforeCommit = { throw Crash() }
        #expect(await g.tap(core) == .notSaved)
        #expect(g.screen.state.cores == 1)
        p.beforeCommit = nil
        let again = try await p.launch()
        #expect(again.screen.state == before)
        #expect(await again.tap(core) == .saved)
    }
    // @spec CLI-SAVE-002
    @Test func aChangedPriceIsShownBeforeItIsCharged() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 100)
        #expect(await g.tap(core) == .saved)
        let before = g.screen.state
        #expect(await g.tap(core) == .priceChanged(to: "160"))
        #expect(g.screen.state == before)
        #expect(await g.tap(.buy(.core, quoted: "160")) == .saved)
    }
    // @spec CLI-SAVE-003
    @Test func aFullDiskKeepsTheLastSaveAndOffersToRetry() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        p.beforeCommit = { throw DiskFull() }
        #expect(await g.tap(memory) == .notSaved)
        #expect(g.screen.offers.contains(.retrySaving))
        #expect((g.screen.state.cores, g.screen.state.memory) == (2, 1))
        p.beforeCommit = nil
        try await g.accept(.retrySaving)
        #expect(g.screen.state.memory == 2)
        #expect(!g.screen.offers.contains(.retrySaving))
        #expect(try await p.launch().screen.state.memory == 2)
    }
    // @spec CLI-SAVE-005
    @Test func aDamagedSaveIsSetAsideAndNotReplacedWithoutAsking() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        await g.enterBackground()
        let junk = Data("damaged-by-test-".utf8)
        #expect(!p.files.isEmpty)
        for f in p.files { try Data(repeating: 0, count: 64).appending(junk).write(to: f) }
        let after = try await p.launch()
        #expect(after.screen.offers.contains(.replaceDamagedSave))
        #expect(p.stored.contains("damaged-by-test-"))
        #expect(try await p.launch().screen.offers.contains(.replaceDamagedSave))
        try await after.accept(.replaceDamagedSave)
        #expect(after.screen.state.cores == 1)
        #expect(!after.screen.offers.contains(.replaceDamagedSave))
        #expect(p.stored.contains("damaged-by-test-"))
    }
    // @spec CLI-SAVE-006
    @Test func eachPlayerHasASeparateSave() async throws {
        let (p, g) = try await Phone.synced(apple: true)
        let ada = g.screen.saveId
        #expect(try await g.signOut(confirmed: true) == .done)
        try await g.accept(.playSeparately)
        let guest = g.screen.saveId
        #expect(guest != ada)
        #expect(g.screen.state.cores == 1)
        #expect(Set(try g.savesOnDevice()) == [ada, guest])
        try await g.open(save: ada)
        #expect(g.screen.state.cores == 2)
        #expect(p.contractProblems == [])
    }
    // @spec CLI-SAVE-007, CLI-SAVE-010
    @Test func secretsAndTheInstallationIdAreOnlyInTheKeychain() async throws {
        let (p, g) = try await Phone.synced(apple: true, forget: false)
        await g.enterBackground()
        let installation = p.cloud.requests("POST /v1/apple").compactMap { $0.body["installationId"] as? String }
        let secrets = p.secrets.items.values.compactMap { String(data: $0, encoding: .utf8) }
        #expect(!secrets.isEmpty)
        let tokens = p.cloud.sent.compactMap(\.token)
        for t in tokens { #expect(!p.stored.contains(t)) }
        #expect(secrets.contains { $0.contains(tokens.last ?? "none") })
        for id in installation { #expect(!p.stored.contains(id)); #expect(secrets.contains { $0.contains(id) }) }
        #expect(!installation.isEmpty)
    }
    #if canImport(Security)
    // @spec CLI-SAVE-007, CLI-SAVE-010
    @Test func keychainItemsStayOnThisDevice() throws {
        let a = try KeychainItem.attributes(name: "installation")
        #expect(a["pdmn"] == "cku") // kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        #expect(a["sync"] != "1")
    }
    #endif
    // @spec CLI-SAVE-008
    @Test func changingTheSaveFormatKeepsACopyUntilItWorks() throws {
        let save = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), copy = SaveStore.recoverableCopy(of: save)
        try Data("old".utf8).write(to: save)
        #expect(throws: Crash.self) { try SaveStore.upgrade(save) { try Data("half".utf8).write(to: $0); #expect(try! Data(contentsOf: copy) == Data("old".utf8)); throw Crash() } }
        #expect(try Data(contentsOf: save) == Data("old".utf8))
        try SaveStore.upgrade(save) { try Data("new".utf8).write(to: $0) }
        #expect(try Data(contentsOf: save) == Data("new".utf8))
        #expect(!FileManager.default.fileExists(atPath: copy.path))
    }
    // Pins: the confirmed checkpoint and its signature are returned to the server unchanged (machine, checkpoint proof).
    // @spec CLI-SAVE-009
    @Test func theSignedCheckpointIsKeptByteForByte() async throws {
        let (p, _) = try await Phone.synced(), head = odd(p.cloud.checkpoint(p.save.id, device: p.save.next.keys.first!)) // As sent.
        p.cloud.onHold = true; p.cloud.recovery = ["status": "rebuilding"]
        _ = try await p.launchSynced()
        let sent = try #require(p.cloud.requests("POST /v1/recovery/evidence").first?.bytes)
        #expect(sent.contains(head))
    }
    // @spec CLI-SAVE-011
    @Test func afterAReinstallThePlayerChoosesBetweenTheCloudSaveAndANewOne() async throws {
        let (p, _) = try await Phone.synced(apple: true)
        p.reinstall()
        let g = try await p.launchSynced()
        #expect(g.screen.offers.isSuperset(of: [.loadCloudSave, .playSeparately]))
        #expect(p.cloud.uploadsSent.isEmpty)
        try await g.accept(.loadCloudSave)
        await p.sync(g)
        #expect(g.screen.state.cores == 2)
    }
}
extension Data { func appending(_ d: Data) -> Data { self + d } }

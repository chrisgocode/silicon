import CryptoKit
import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct MainScreen {
    // @spec CLI-UI-001, CLI-UI-004
    @Test func theMachineExplainsItsRateItsLimitAndTheNextGoal() async throws {
        let p = Phone(online: false), g = try await p.launch(), start = g.screen.panel
        #expect(start.rate.exact == "8")
        #expect(start.limiting == .core)
        #expect((start.limitingText as String?)?.localizedCaseInsensitiveContains("core") == true)
        #expect(start.nextMilestone != nil)
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        #expect(g.screen.panel.rate.exact == "12")
        #expect(g.screen.panel.limiting == .memory)
        #expect(g.screen.panel.limitingShape != start.limitingShape)
    }
    // @spec CLI-UI-002
    @Test func anUpgradeShowsItsPriceAndWhatItReallyAdds() async throws {
        let p = Phone(online: false), g = try await p.launch(), all = g.screen.panel.upgrades
        let c = try #require(all.first { $0.item == .core }), m = try #require(all.first { $0.item == .memory })
        #expect((c.price?.exact, c.change.exact, c.rateAfter.exact) == (foundation.coreBase, "4", "12"))
        #expect((m.price?.exact, m.change.exact, m.rateAfter.exact) == (foundation.memoryBase, "0", "8")) // Cores are the limit.
    }
    // Several updates of the screen can overlap, and a busy phone finishes them in any order.
    // @spec CLI-UI-111
    @Test func anOlderStateNeverReplacesANewerOne() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5); let early = try await g.look()
        #expect(await g.tap(core) == .saved)
        try g.put(early)
        #expect(g.screen.state.cores == 2)
        #expect(g.screen.panel.cycles.exact == "100")
        await p.play(g, 5)
        #expect(g.screen.state.tick == 10)
    }
    // @spec CLI-UI-111
    @Test func aLateUpdateNeverBringsBackAnotherSave() async throws {
        let p = Phone(online: false), g = try await p.launch(), before = g.screen.saveId
        await p.play(g, 5); let early = try await g.look()
        #expect(try await g.eraseLocalSave(confirmed: true) == .done)
        try g.put(early)
        #expect(g.screen.saveId != before)
        #expect(g.screen.state.tick == 0)
    }
    // @spec CLI-UI-012
    @Test func aSlowSignInSaysSoAndRunsOnce() async throws {
        let attempt = Attempt(), (tapped, tap) = AsyncStream.makeStream(of: Void.self), (answered, answer) = AsyncStream.makeStream(of: Void.self)
        var runs = 0
        let work: @MainActor @Sendable () async throws -> Void = { runs += 1; tap.yield(); for await _ in answered { break }; throw NotNow.offline }
        #expect(!attempt.working)
        let first = attempt.start(work)
        #expect(attempt.working)
        for await _ in tapped { break }
        #expect(attempt.start(work) == nil)
        answer.finish(); await first?.value
        #expect(runs == 1)
        #expect(!attempt.working)
        #expect(attempt.problem == NotNow.offline.errorDescription)
        await attempt.start {}?.value
        #expect(attempt.problem == nil)
    }
    // @spec CLI-UI-003
    @Test func shortAmountsKeepTheExactOne() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 7000, step: 100)
        #expect(g.screen.panel.cycles.exact == g.screen.state.cycles)
        #expect(g.screen.panel.cycles.exact == "56100")
        #expect(g.screen.panel.cycles.short.count < 6)
        #expect(g.screen.panel.cycles.short != g.screen.panel.cycles.exact)
    }
    // The accessibility audit of the finished screen is in UITests/MainScreenUITests.swift.
    // @spec CLI-UI-005
    @Test func everythingOnScreenHasASpokenDescription() async throws {
        let p = Phone(online: false), g = try await p.launch(), spoken = g.screen.panel.spoken
        #expect(Set(spoken.keys).isSuperset(of: ["cycles", "operations", "rate", "limiting", "nextMilestone", "overclock", "status"]))
        #expect(spoken.values.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        #expect(spoken["cycles"]!.contains("100"))
        #expect(spoken["status"]!.contains(SaveStatus.onDevice.rawValue))
        for u in g.screen.panel.upgrades { #expect(u.spoken.contains(try #require(u.price).exact)) }
    }
    // @spec CLI-UI-006, CLI-UI-011
    @Test func theCircuitCalmsDownWhenAsked() throws {
        let normal = try CircuitMotion(reduceMotion: false, lowPower: false), calm = try CircuitMotion(reduceMotion: true, lowPower: false), low = try CircuitMotion(reduceMotion: false, lowPower: true)
        #expect(normal.movesSignals)
        #expect(!calm.movesSignals)
        #expect(normal.showsStatus && calm.showsStatus && low.showsStatus)
        #expect(low.framesPerSecond < normal.framesPerSecond)
    }
    // @spec CLI-UI-007
    @Test func aKeptUnlockSaysWhereItCameFrom() async throws {
        let (p, g) = try await Phone.synced()
        var s = p.save.state; s.unlocks = [.init(feature: "logicGate", source: "season.first", catalogId: "foundation.1", tick: 1)] // Operations are far below its threshold.
        p.cloud.saves[p.save.id]!.state = s; p.cloud.saves[p.save.id]!.revision += 1
        await p.connect(g)
        let row = try #require(g.screen.panel.unlocks.first { $0.feature == "logicGate" })
        #expect(row.source.isEmpty == false)
        #expect(Int(g.screen.state.operations)! < Int(foundation.milestones[0].operations)!)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct GameRules {
    static func newer(_ change: (inout Catalog) -> Void = { _ in }) -> Catalog { var c = foundation; c.catalogId = "foundation.2"; c.coreBase = "50"; change(&c); return c }
    static func offer(_ p: Phone, _ c: Catalog, from: [String] = ["foundation.1"], more: JSON = [:]) {
        p.cloud.catalogs[c.catalogId] = c
        p.cloud.bootstrap = (["active": p.cloud.reference(c), "migratesFrom": from] as JSON).merging(more) { $1 }
    }
    // Pins: every build returns the pinned bytes (economy, engine contract).
    // @spec CLI-PLAY-006
    @Test(arguments: corpus + machineCorpus + designCorpus + skillCorpus) func theShippedEngineMatchesTheSharedCorpus(_ c: CorpusCase) throws {
        let e = try shippedEngine(), out = try c.call == "quote" ? e.quote(Data(c.input.utf8)) : e.evaluate(Data(c.input.utf8))
        #expect(String(decoding: out, as: UTF8.self) == c.output)
    }
    // Pins: the bundled rules are the stored foundation.1 rules (content, distribution).
    // @spec CAT-DIST-007
    @Test func theAppShipsTheFoundationRules() throws { #expect(digest(try Catalog.bundled()[0]) == digest(try canonical(foundation))) }
    // Pins: a catalog that fails its digest check is discarded (content, distribution).
    // @spec CAT-DIST-005
    @Test func aDamagedDownloadIsThrownAway() async throws {
        let (p, g) = try await Phone.synced(), good = Self.newer()
        Self.offer(p, good); p.cloud.catalogs["foundation.2"] = Self.newer { $0.coreBase = "1" }
        await p.connect(g)
        #expect(p.cloud.requests("POST /v1/migrations").isEmpty)
        #expect(g.screen.panel.upgrades.first { $0.item == .core }?.price?.exact == "160")
        #expect(await g.tap(memory) == .saved)
    }
    // @spec CLI-SYNC-019, CAT-DIST-006
    @Test func eachDaysBuildHasItsOwnNumber() {
        let numbers: [Int] = ["20261222.1655", "20261223.0900", "7", nil].map { Environment.build($0) }
        #expect(numbers == [20_261_222, 20_261_223, 7, 1])
    }
    // @spec CAT-DIST-006
    @Test func anOldAppKeepsPlayingAndNamesTheBuildItNeeds() async throws {
        let (p, g) = try await Phone.synced()
        Self.offer(p, Self.newer { $0.minimumBuild = 7 }, more: ["minimumBuild": 7])
        p.cloud.answer("GET /v1/sync", FakeCloud.problem(409, "unsupportedVersion", ["requiredBuild": 7]))
        await p.connect(g)
        #expect(g.screen.notices.contains(.updateRequired(build: 7)))
        #expect(await g.tap(memory) == .saved)
        #expect(p.cloud.requests("POST /v1/migrations").isEmpty)
    }
    // @spec CAT-MIG-002, CAT-MIG-010
    @Test func newRulesWaitUntilOwnPlayIsConfirmedAndNeedNoQuestion() async throws {
        let (p, g) = try await Phone.synced()
        Self.offer(p, Self.newer()); p.cloud.answer("POST /v1/replays", FakeCloud.problem(503, "unavailable", retry: 30))
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(p.cloud.requests("POST /v1/migrations").isEmpty)
        p.clock.advance(61); await g.idle(); await p.connect(g)
        #expect(p.save.state.memory == 2)
        #expect(p.save.catalog.catalogId == "foundation.2")
        #expect(p.cloud.requests("POST /v1/migrations").count == 1)
        #expect(g.screen.status == .synced)
    }
    // @spec CAT-MIG-010
    @Test func aRollbackNeverMovesASaveBackward() async throws {
        let (p, g) = try await Phone.synced(); Self.offer(p, Self.newer(), from: [])
        await p.connect(g)
        #expect(p.cloud.requests("POST /v1/migrations").isEmpty)
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(g.screen.status == .synced)
    }
    // @spec CAT-MIG-011
    @Test func changedPricesAndLimitsAreAnnouncedOnce() async throws {
        let (p, g) = try await Phone.synced(); Self.offer(p, Self.newer { $0.maxLevel = 900 })
        await p.connect(g)
        let notes = g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what } else { nil } }
        #expect(notes.count == 1)
        #expect(notes.first?.count == 2)
        #expect(notes.first?.contains { $0.localizedCaseInsensitiveContains("core") } == true)
        #expect(g.screen.panel.upgrades.first { $0.item == .core }?.price?.exact == "200")
    }
}

import Foundation
import Testing
@testable import SiliconGame

extension Phone {
    /// A phone with an app that knows both rule versions, and a synced machine on machines.1 in this state.
    static func machine(_ state: MachineState) async throws -> (Phone, Game) {
        let p = Phone(); p.offerMachines()
        let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = machines; p.become(state)
        await p.connect(g)
        try #require(g.screen.state.stateVersion == 2, "the app reads a save on the new rules")
        try #require(g.screen.status == .synced)
        p.cloud.forget()
        return (p, g)
    }
    /// The server's active rules are the new ones, and older saves can move to them.
    func offerMachines() {
        ships = [foundation, machines]; cloud.catalogs["machines.1"] = machines
        cloud.bootstrap = ["active": cloud.reference(machines), "migratesFrom": ["foundation.1"]]
    }
    /// The confirmed save is now in this state, as if another device had played.
    func become(_ state: MachineState) { let id = save.id; cloud.saves[id]!.state = state; cloud.saves[id]!.revision += 1; cloud.saves[id]!.anchor = cloud.now }
}
extension Game {
    var rows: [Upgrade] { screen.panel.sections.isEmpty ? screen.panel.upgrades : screen.panel.sections.flatMap(\.rows) }
    func row(_ item: Item) throws -> Upgrade { try #require(rows.first { $0.item == item }, "\(item) is on screen") }
}
/// What the rules say about a purchase, whatever the balance.
private func offer(_ s: MachineState, _ item: Item, _ levels: Int = 1) throws -> (price: String, operations: String, cycles: String, change: String) {
    var rich = s; rich.cycles = String(repeating: "9", count: 30)
    let q = try MachinesEngine.quote(rich, machines, .init(kind: "buy", item: item.rawValue, quotedCost: nil, ceiling: nil, levels: levels)), now = MachinesEngine.output(s, machines).rates
    return (q.price!, q.rates!.operationsMilli, q.rates!.cyclesMilli, Digits.subtract(q.rates!.operationsMilli, now.operationsMilli))
}
func says(_ text: String?, _ words: String...) -> Bool { words.allSatisfy { text?.localizedCaseInsensitiveContains($0) == true } }
private let rich = String(repeating: "9", count: 20)

@MainActor @Suite(.timeLimit(.minutes(1))) struct NewRules {
    // @spec CLI-PLAY-001
    @Test func aFirstLaunchWithoutAConnectionStartsOnTheNewestRules() async throws {
        let p = Phone(online: false); p.offerMachines()
        let g = try await p.launch()
        #expect(g.screen.state == at(nil) { $0.cycles = "100" })
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        #expect(try await p.launch().screen.state.cores == 2)
    }
    // Pins: both catalogs in the app are the published ones (content, distribution).
    // @spec CAT-DIST-007
    @Test func theAppShipsBothCatalogsAsPublished() throws {
        let shipped = try Catalog.bundled(), published = try Data(contentsOf: repository.appendingPathComponent("engine/catalogs/machines.1.json"))
        #expect(shipped.prefix(2).map(digest) == [digest(try canonical(foundation)), digest(published)])
        // The shared cases use the same rules, open to every build.
        var rules = try JSONDecoder().decode(MachinesCatalog.self, from: published); rules.minimumBuild = machines.minimumBuild
        #expect(rules == machines)
    }
    // @spec CAT-MIG-015
    @Test func aSaveThatNeverSyncedKeepsItsRulesUntilTheServerConfirmsIt() async throws {
        let p = Phone(online: false); var g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved); await g.enterBackground()
        p.offerMachines()
        g = try await p.launch(build: 2)
        #expect(g.screen.state.stateVersion == 1)
        #expect(try g.row(.core).price?.exact == "160")
        await p.connect(g); await p.connect(g)
        #expect(p.cloud.requests("POST /v1/guests").first?.body["catalogId"] as? String == "foundation.1")
        #expect(p.cloud.uploadsSent.first?.body["catalogId"] as? String == "foundation.1")
        #expect(p.cloud.requests("POST /v1/migrations").count == 1)
        #expect(g.screen.state.stateVersion == 2)
        #expect(g.screen.state.cores == 2)
    }
    /// A synced phone on the first rules, with a server that offers the new ones.
    private func older(_ change: (inout MachineState) -> Void = { _ in }) async throws -> (Phone, Game) {
        let (p, g) = try await Phone.synced()
        var s = p.save.state
        s.operations = "12000"; s.cycles = "700"; s.unlocks = ["parallelism", "logicGate", "register"].map { .init(feature: $0, source: $0, catalogId: "foundation.1", tick: 5) }
        change(&s); p.become(s); await p.connect(g)
        #expect(g.screen.panel.rate.exact == "12")
        return (p, g)
    }
    // Pins: stages reached before the move give their factors, and no machine is slower after it (economy, entering from foundation.1).
    // @spec CLI-UI-031
    @Test(arguments: [false, true]) func movingToNewRulesIsExplainedOnce(_ elsewhere: Bool) async throws {
        let (p, g) = try await older()
        let earlier = p.voice.said.count
        p.offerMachines()
        if elsewhere { // The other device asked for the move. This one only adopts the result.
            p.cloud.saves[p.save.id]!.catalog = machines; p.become(try TestEngine.run([], from: p.save.state, catalog: machines).0)
        }
        await p.connect(g)
        #expect(p.cloud.requests("POST /v1/migrations").count == (elsewhere ? 0 : 1))
        let card = try #require(g.screen.card)
        #expect(card.kind == .newRules)
        #expect(card.stages.map(\.feature) == ["logicGate", "register"])
        #expect((card.before?.exact, card.after?.exact) == ("12", "150"))
        #expect(says(card.text, "nothing was taken"))
        #expect(!says(card.text, "automatic research"))
        #expect(!g.screen.notices.contains { if case .rulesChanged = $0 { true } else { false } })
        #expect(Array(p.voice.said.dropFirst(earlier)) == [card.spoken]) // CLI-UI-030 holds for this card too.
        g.closeCard(); await p.connect(g)
        #expect(g.screen.card == nil)
    }
    // Without this, two phones that are open together would end in a review over a few seconds.
    // @spec CLI-SYNC-021
    @Test func timeSpentWhileAnotherDeviceMovesTheSaveNeedsNoReview() async throws {
        let (p, g) = try await older(); p.connection = .none
        await p.play(g, 40)
        p.offerMachines(); p.cloud.saves[p.save.id]!.catalog = machines; p.become(try TestEngine.run([], from: p.save.state, catalog: machines).0)
        p.cloud.saves[p.save.id]!.anchor = p.cloud.now.addingTimeInterval(-40)
        p.cloud.forget(); await p.connect(g)
        #expect(g.screen.status == .synced)
        #expect(g.screen.state.stateVersion == 2)
        #expect(p.cloud.uploadsSent.isEmpty)
        #expect(g.screen.state.operations == String(Int(p.save.state.operations)! + 150 * (g.screen.state.tick - p.save.state.tick)))
        #expect(g.screen.state.tick - p.save.state.tick >= 40)
    }
    // @spec CLI-UI-032
    @Test func aMoveSaysThatAutomaticResearchHasToBeSetAgain() async throws {
        let (p, g) = try await older { $0.repeatCeiling = "400"; $0.cycles = "0"; $0.researchLevel = 9 }
        p.offerMachines(); await p.connect(g)
        #expect(says(g.screen.card?.text, "automatic research", "again"))
        #expect(says(g.screen.card?.spoken, "automatic research", "again"))
    }
    // Pins: the comparison names the rules of each side (machine, replay protocol).
    // @spec CLI-REV-016
    @Test(arguments: [Choice.cloud, .proposed]) func aReviewSaysWhichSaveIsOnOlderRules(_ older: Choice) async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0], old = p.save.state
        let new = try TestEngine.run([], from: old, catalog: machines).0
        for (name, side) in [("cloud", Choice.cloud), ("proposed", .proposed)] {
            p.cloud.conflicts[id]![name] = p.cloud.branch(name, name, side == older ? old : new, purchases: 1, rules: side == older ? foundation : machines)
        }
        for v in try await g.openReview().versions {
            #expect((v.olderRules != nil) == (v.choice == older))
            if v.choice == older { #expect(says(v.olderRules, "older", "production", "Cycles")) }
        }
    }
    // @spec CLI-REV-016
    @Test func aReviewUnderOneSetOfRulesSaysNothingAboutThem() async throws {
        let (_, g) = try await Phone.inConflict()
        #expect(try await g.openReview().versions.allSatisfy { $0.olderRules == nil })
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct StagesOnScreen {
    // @spec CLI-UI-013
    @Test func theNextStageShowsItsThresholdAndHowFarItIs() async throws {
        let (_, g) = try await Phone.machine(at("register") { $0.operations = "505000" })
        let next = try #require(g.screen.panel.progress)
        #expect((next.stage, next.threshold.exact) == ("adder", "1000000"))
        #expect(abs(next.share - 0.505) < 0.001)
        #expect(says(next.text, "Adder", "1,000,000", "50"))
        #expect(says(g.screen.panel.spoken["nextMilestone"], "Adder"))
    }
    // The first rules have goals too.
    // @spec CLI-UI-013
    @Test func aMachineOnTheFirstRulesShowsItsProgressToo() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 25)
        #expect(g.screen.panel.progress?.threshold.exact == "1000")
        #expect(g.screen.panel.progress?.share == 0.2)
    }
    // @spec CLI-UI-047
    @Test func afterTheLastStageThereIsNoBar() async throws {
        let (_, g) = try await Phone.machine(at("supercomputer"))
        #expect(g.screen.panel.progress == nil)
        #expect(says(g.screen.panel.spoken["nextMilestone"], "every stage"))
    }
    // @spec CLI-UI-014
    @Test(arguments: [(2, 2, ["core"]), (3, 2, ["core", "memory"]), (3, 1, ["memory"])]) func theFirstRulesNameEveryPartThatLimits(_ cores: Int, _ memory: Int, _ names: [String]) async throws {
        let (p, g) = try await Phone.synced()
        var s = p.save.state; s.cores = cores; s.memory = memory
        p.become(s); await p.connect(g)
        for name in ["core", "memory"] { #expect(says(g.screen.panel.limitingText, name) == names.contains(name)) }
    }
    // Pins: production is the sum of all parts, so none holds the others back (economy, Machines rules).
    // @spec CLI-UI-050
    @Test(arguments: [(nil, 1, 9), ("register", 9, 1), ("adder", 1, 9), ("supercomputer", 9, 9)] as [(String?, Int, Int)]) func noPartIsALimitUnderTheNewRules(_ stage: String?, _ cores: Int, _ memory: Int) async throws {
        let (_, g) = try await Phone.machine(at(stage) { $0.cores = cores; $0.memory = memory }), panel = g.screen.panel
        #expect(panel.limiting == nil)
        #expect(panel.limitingText == nil)
        #expect(!panel.spoken.values.contains { says($0, "limit") })
        #expect(g.rows.allSatisfy { $0.blockedBy == nil && !says($0.spoken, "limit") && !says($0.spoken, "nothing") })
        #expect(panel.sections.allSatisfy { !says($0.spoken, "limit") })
    }
    // Pins: a stage raises speed, prices and Cycles together and opens parts (economy, Machines rules).
    // @spec CLI-UI-028, CLI-UI-029, CLI-UI-030
    @Test func reachingAStageShowsACardBesideTheControls() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.operations = "999900"; $0.cycles = "2000" })
        #expect(g.screen.card == nil)
        await p.play(g, 10)
        let card = try #require(g.screen.card), stage = try #require(card.stages.first)
        #expect(card.kind == .stages)
        #expect((card.stages.count, stage.feature, stage.speed) == (1, "adder", 100))
        #expect(says(stage.name, "Adder"))
        #expect(says(stage.opens.joined(separator: ", "), "power suppl", "regulator"))
        for text in [card.text, card.spoken] { #expect(says(text, "prices", "saved Cycles")) }
        #expect(says(card.spoken, "Adder", "100", "power suppl"))
        #expect(p.voice.said == [card.spoken])
        // It stays open while the player goes on.
        #expect(await g.tap(.buy(.memory, quoted: try offer(g.screen.state, .memory).price)) == .saved)
        #expect(await g.tap(.overclock) == .saved)
        await p.play(g, 10)
        #expect(g.screen.card == card)
        #expect(p.voice.said.count == 2 && p.voice.said.first == card.spoken && says(p.voice.said.last, "Memory", "1"))
        g.closeCard()
        #expect(g.screen.card == nil)
        await p.play(g, 10)
        #expect(g.screen.card == nil)
    }
    // @spec CLI-UI-028
    @Test func stagesReachedWhileAwayShareOneCard() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.operations = "999000"; $0.cores = 300; $0.memory = 200 })
        await g.enterBackground(); p.clock.advance(1000); await g.enterForeground()
        #expect(g.screen.card?.stages.map(\.feature) == ["adder", "processor"])
    }
    // @spec CLI-UI-045
    @Test func aFurtherStageJoinsTheOpenCard() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.operations = "999900"; $0.cores = 300; $0.memory = 200 })
        await p.play(g, 5)
        #expect(g.screen.card?.stages.map(\.feature) == ["adder"])
        await p.play(g, 500)
        #expect(g.screen.card?.stages.map(\.feature) == ["adder", "processor"])
        #expect(says(p.voice.said.last, "Processor"))
    }
    // @spec CLI-UI-046
    @Test func stagesFromAnotherDeviceAreNotAnnouncedAgain() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.operations = "999900" })
        p.connection = .none; await g.enterBackground(); p.clock.advance(30)
        p.cloud.playElsewhere(p.save.id, [event(30)])
        #expect(p.save.state.unlocks.last?.feature == "adder")
        p.connection = .wifi; let again = try await p.launch(); await p.connect(again)
        #expect(again.screen.state.speed == "1000")
        #expect(again.screen.card == nil)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct Sections {
    // Pins: a part or upgrade can be bought once its stage is reached (economy, Machines rules).
    // @spec CLI-UI-015, CLI-UI-033, CLI-UI-034, CLI-UI-035
    @Test(arguments: [
        ("logicGate", [:]), ("register", [.compute: [.core, .clock], .memory: [.memory, .bandwidth]]), ("adder", [.compute: [.core, .clock], .memory: [.memory, .bandwidth], .power: [.supply, .regulator]]),
        ("processor", [.compute: [.core, .clock], .memory: [.memory, .bandwidth], .power: [.supply, .regulator, .cooler, .capacitor]]),
        ("computer", [.compute: [.core, .clock], .memory: [.memory, .bandwidth, .cache], .power: [.supply, .regulator, .cooler, .capacitor]]),
        ("workstation", [.compute: [.core, .clock, .vector], .memory: [.memory, .bandwidth, .cache], .power: [.supply, .regulator, .cooler, .capacitor]])
    ] as [(String, [PartGroup: [Item]])]) func eachStageOpensItsRows(_ stage: String, _ rows: [PartGroup: [Item]]) async throws {
        let (_, g) = try await Phone.machine(at(stage)), shown = g.screen.panel.sections
        #expect(shown.map(\.section) == [.compute, .memory, .power].filter { rows[$0] != nil })
        for s in shown { #expect(s.rows.map(\.item) == rows[s.section]) }
        #expect(g.screen.panel.upgrades.map(\.item) == (rows.isEmpty ? [.core, .memory] : []))
        #expect((g.screen.section == nil) == rows.isEmpty)
    }
    // @spec CLI-UI-036, CLI-UI-037
    @Test func sectionsSayWhatTheyContributeAndWhatIsAffordable() async throws {
        // One memory bank costs 19,200 Cycles here. Everything else costs more.
        let (p, g) = try await Phone.machine(at("adder") { $0.cycles = "20000" }), all = g.screen.panel.sections
        #expect(all.map(\.share) == [33, 33, 33])
        #expect(all.map(\.affordable) == [false, true, false])
        #expect(all.allSatisfy { says($0.spoken, "33%") })
        #expect(all.map { says($0.spoken, "afford") } == [false, true, false])
        g.buy(.hundred)
        #expect(g.screen.panel.sections.map(\.affordable) == [false, true, false]) // Still about one level.
        p.become(at("adder") { $0.cores = 3; $0.memory = 2; $0.supplies = 3 }); await p.connect(g)
        #expect(g.screen.panel.sections.map(\.share) == [37, 25, 37])
    }
    // @spec CLI-UI-038, CLI-UI-039
    @Test func theGameOpensWhereSomethingIsAffordableAndThenOnlyThePlayerSwitches() async throws {
        let (_, poor) = try await Phone.machine(at("adder"))
        #expect(poor.screen.section == .compute)
        let (p, first) = try await Phone.machine(at("adder") { $0.cycles = "20000" })
        await first.enterBackground()
        let g = try await p.launch()
        #expect(g.screen.section == .memory)
        #expect(await g.tap(.buy(.memory, quoted: try offer(g.screen.state, .memory).price)) == .saved)
        #expect(g.screen.panel.sections.first { $0.section == .memory }?.affordable == false)
        await p.play(g, 30)
        #expect(g.screen.section == .memory)
        g.show(.power)
        #expect(g.screen.section == .power)
        await p.play(g, 30)
        #expect(g.screen.section == .power)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct UpgradeRows {
    // Pins: every part and its upgrade raise production, cache only Cycles and vector units only Operations (economy, Machines rules).
    // @spec CLI-UI-002
    @Test func everyRowShowsItsPriceAndWhatItReallyAdds() async throws {
        let s = at("workstation") { $0.cores = 2; $0.memory = 4; $0.supplies = 4 }, (_, g) = try await Phone.machine(s), now = MachinesEngine.output(s, machines).rates
        for item in [Item.core, .clock, .memory, .bandwidth, .supply, .regulator, .vector, .cache] {
            let row = try g.row(item), want = try offer(s, item)
            #expect(row.price?.exact == want.price, "\(item)")
            if item == .cache { #expect(row.gain == .cycles(Amount(milli: Digits.subtract(want.cycles, now.cyclesMilli)))) } else { #expect(row.gain == .operations(Amount(milli: want.change)), "\(item)") }
            #expect((want.change == "0") == (item == .cache))
            #expect(says(row.spoken, want.price, "adds") && !says(row.spoken, "nothing"), "\(row.spoken)")
        }
    }
    // One more core is worth 50 a second here, which the abbreviated rate cannot show.
    // @spec CLI-UI-049
    @Test func aSmallGainIsStillShown() async throws {
        let (_, g) = try await Phone.machine(at("register") { $0.cores = 9_000; $0.memory = 9_000; $0.cycles = rich }), row = try g.row(.core)
        #expect(row.gain == .operations(Amount("50")))
        #expect(says(row.spoken, "Adds 50 Operations"))
        let before = g.screen.panel.rate
        #expect(await g.tap(.buy(.core, quoted: try offer(g.screen.state, .core).price)) == .saved)
        #expect(g.screen.panel.rate.short == before.short && g.screen.panel.rate.exact != before.exact)
        // Less than one a second is an amount too.
        let (_, slow) = try await Phone.machine(at("register") { $0.speed = "1"; $0.cycles = rich }), clock = try slow.row(.clock)
        #expect(clock.gain == .operations(Amount(milli: "250")))
        #expect(clock.spoken.contains("0.25"))
    }
    // @spec CLI-UI-040
    @Test func theFirstRulesNameTheLimitToo() async throws {
        let p = Phone(online: false), g = try await p.launch()
        #expect(says(try g.row(.memory).blockedBy, "core"))
        #expect(try g.row(.core).blockedBy == nil)
    }
    // @spec CLI-UI-016, CLI-UI-041
    @Test func coolersAndCapacitorsShowTheTimeTheyAdd() async throws {
        let s = at("processor") { $0.coolers = 2; $0.upgrades = [.init(item: "capacitor", level: 3, bonus: 180)] }, (_, g) = try await Phone.machine(s)
        for (item, gain) in [(Item.cooler, Gain.away(added: 900, total: 9900)), (.capacitor, .overclock(added: 60, total: 250))] {
            #expect(try g.row(item).gain == gain)
            #expect(try g.row(item).price?.exact == offer(s, item).price)
        }
        g.buy(.ten)
        for (item, gain) in [(Item.cooler, Gain.away(added: 9000, total: 18_000)), (.capacitor, .overclock(added: 600, total: 790))] {
            #expect(try g.row(item).gain == gain)
            #expect(try g.row(item).price?.exact == offer(s, item, 10).price)
        }
    }
    // Pins: a purchase of several levels is one decision with one price (economy, Machines rules).
    // @spec CLI-UI-017, CLI-UI-020
    @Test func oneTapBuysAsManyLevelsAsChosen() async throws {
        let (p, g) = try await Phone.machine(at("register") { $0.cycles = rich })
        #expect(g.screen.panel.batches.isEmpty)
        p.become(at("adder") { $0.cycles = rich }); await p.connect(g)
        #expect(g.screen.panel.batches == [.one, .ten, .hundred, .max])
        #expect(g.screen.batch == .one)
        g.buy(.ten)
        let row = try g.row(.core), price = try offer(g.screen.state, .core, 10).price
        #expect((row.levels, row.price?.exact, row.available) == (10, price, true))
        p.cloud.forget()
        #expect(await g.tap(.buy(.core, levels: 10, quoted: price)) == .saved); await p.sync(g)
        #expect(g.screen.state.cores == 11)
        let sent = p.cloud.uploadsSent.flatMap(\.actions)
        #expect(sent.count == 1)
        #expect(sent.first?["levels"] as? Int == 10 && sent.first?["quotedCost"] as? String == price)
        #expect(p.contractProblems == [])
        #expect(try await p.launch().screen.batch == .one)
    }
    // Pins: a quote says how many levels the balance pays for (economy, Machines rules).
    // @spec CLI-UI-018
    @Test func maxNamesHowManyLevelsATapBuys() async throws {
        let s = at("processor") { $0.cycles = "1200000000" }, (_, g) = try await Phone.machine(s)
        g.buy(.max)
        for item in [Item.core, .clock, .memory, .bandwidth, .supply, .regulator, .cooler, .capacitor] {
            let most = try #require(try MachinesEngine.quote(s, machines, .init(kind: "buy", item: item.rawValue, quotedCost: nil, ceiling: nil, levels: 1)).most ?? 0), row = try g.row(item)
            #expect(row.levels == max(1, most), "\(item)")
            #expect(row.price?.exact == (try offer(s, item, max(1, most)).price), "\(item)")
            #expect(row.available == (most > 0), "\(item)")
            #expect(says(row.spoken, "\(max(1, most)) level"), "\(row.spoken)")
        }
    }
    // @spec CLI-UI-018
    @Test func maxShowsTheNextPriceWhenNothingIsAffordable() async throws {
        let s = at("processor"), (_, g) = try await Phone.machine(s)
        g.buy(.max)
        for row in g.rows { #expect((row.levels, row.price?.exact, row.available) == (1, try offer(s, row.item).price, false)) }
        #expect(g.rows.count == 8)
    }
    // @spec CLI-UI-019
    @Test func nearTheLastLevelOnlyTheRestIsOffered() async throws {
        let s = at("processor") { $0.cycles = rich; $0.coolers = 21; $0.upgrades = [.init(item: "capacitor", level: 55, bonus: 3300)] }, (_, g) = try await Phone.machine(s)
        for batch in [Batch.ten, .hundred, .max] {
            g.buy(batch)
            #expect(try g.row(.cooler).levels == 3)
            #expect(try g.row(.capacitor).levels == 5)
            #expect(try g.row(.cooler).price?.exact == offer(s, .cooler, 3).price)
        }
    }
    // @spec CLI-UI-042
    @Test func theLastLevelHasNoPrice() async throws {
        let (_, g) = try await Phone.machine(at("processor") { $0.cycles = rich; $0.cores = 10_000; $0.coolers = 24; $0.upgrades = [.init(item: "clock", level: 50, bonus: 25_000)] })
        for batch in Batch.fixed {
            g.buy(batch)
            for item in [Item.core, .cooler, .clock] {
                let row = try g.row(item)
                #expect(row.price == nil && !row.available)
                #expect(says(row.spoken, "highest level") && !says(row.spoken, "costs"))
            }
        }
    }
    // Pins: a restart while Overclock runs moves its end (economy, Machines rules).
    // @spec CLI-UI-043
    @Test func overclockCanBeStartedAgainWhileItRuns() async throws {
        let (p, g) = try await Phone.machine(at("processor") { $0.upgrades = [.init(item: "capacitor", level: 5, bonus: 300)] })
        p.connection = .none // Ten seconds that pass during one reply only count with the next one.
        #expect(await g.tap(.overclock) == .saved)
        await p.play(g, 60)
        #expect((g.screen.panel.overclock.active, g.screen.panel.overclock.ready, g.screen.panel.overclock.seconds) == (true, false, 250))
        #expect(!says(g.screen.panel.spoken["overclock"], "again"))
        await p.play(g, 70)
        #expect((g.screen.panel.overclock.active, g.screen.panel.overclock.ready, g.screen.panel.overclock.seconds) == (true, true, 180))
        #expect(says(g.screen.panel.spoken["overclock"], "180", "again"))
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.panel.overclock.seconds == 310)
    }
    // Pins: capacitors bought while Overclock runs move its end (economy, Upgrades).
    // @spec CLI-UI-041, CLI-UI-043
    @Test func aCapacitorLengthensTheOverclockThatRuns() async throws {
        let (p, g) = try await Phone.machine(at("processor") { $0.cycles = rich })
        #expect(await g.tap(.overclock) == .saved); await p.play(g, 4)
        #expect(g.screen.panel.overclock.seconds == 6)
        #expect(await g.tap(.buy(.capacitor, quoted: try offer(g.screen.state, .capacitor).price)) == .saved)
        #expect((g.screen.panel.overclock.active, g.screen.panel.overclock.seconds) == (true, 66))
    }
    // @spec CLI-TIME-018
    @Test func aHotMachineSaysHowLongItRanAndWhatHelps() async throws {
        let (p, g) = try await Phone.machine(at("processor") { $0.coolers = 1 })
        await g.enterBackground(); p.clock.advance(9000); await g.enterForeground()
        let s = try #require(g.screen.summary)
        #expect((s.awaySeconds, s.cappedSeconds) == (9000, 900))
        #expect(says(s.limit, "hot", Words.span(8100), "cooler"))
    }
    // @spec CLI-TIME-018, CLI-TIME-020
    @Test(arguments: [23, 24]) func theLastCoolerEndsTheAdvice(_ coolers: Int) async throws {
        let (p, g) = try await Phone.machine(at("processor") { $0.coolers = coolers }), paid = 7200 + coolers * 900
        await g.enterBackground(); p.clock.advance(Double(paid + 600)); await g.enterForeground()
        #expect(g.screen.summary?.cappedSeconds == 600)
        #expect(says(g.screen.summary?.limit, "hot", Words.span(paid)))
        #expect(says(g.screen.summary?.limit, "cooler") == (coolers == 23))
    }
    // @spec CLI-TIME-019
    @Test(arguments: [false, true]) func beforeCoolersOnlyTheLimitIsNamed(_ new: Bool) async throws {
        let (p, g) = try await new ? Phone.machine(at("register")) : Phone.synced()
        await g.enterBackground(); p.clock.advance(9000); await g.enterForeground()
        #expect(g.screen.summary?.cappedSeconds == 1800)
        #expect(says(g.screen.summary?.limit, "limit"))
        #expect(!says(g.screen.summary?.limit, "cooler"))
        await g.idle() // The sync on opening ends before the player goes on.
        p.clock.advance(60); await g.refresh(); await g.enterBackground(); p.clock.advance(60); await g.enterForeground()
        #expect(g.screen.summary?.limit == nil)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ResearchOnScreen {
    // @spec CLI-UI-015, CLI-UI-022
    @Test func everyOpenProjectShowsItsLevelPriceTimeAndEffect() async throws {
        let (p, g) = try await Phone.machine(at("computer") { $0.cycles = rich; $0.research = [.init(feature: "parallelism", level: 3, bonusBps: 1500)] })
        let all = g.screen.panel.projects
        #expect(all.map(\.feature) == ["parallelism", "lowPower"])
        #expect(all.map(\.level) == [3, 0])
        #expect(all.map(\.price?.exact) == ["3276800000", "81920000000"])
        #expect(all.map(\.seconds) == [720, 600])
        #expect(says(all.first?.bonus, "5%", "production") && says(all.last?.bonus, "5%", "power"))
        #expect(all.allSatisfy { !$0.busy && $0.running == nil && $0.available })
        p.connection = .none
        #expect(await g.tap(.research("lowPower", quoted: "81920000000")) == .saved); await p.play(g, 100)
        let later = g.screen.panel.projects
        #expect(later.map(\.running) == [nil, 500])
        #expect(later.map(\.busy) == [true, false])
        #expect(later.allSatisfy { !$0.available })
    }
    // Pins: plans with several projects open with Computer (economy, Machines rules).
    // @spec CLI-UI-044
    @Test func beforeComputerOneProjectCanRunByItself() async throws {
        let (_, none) = try await Phone.machine(at(nil))
        #expect(none.screen.panel.plan == nil)
        let (_, g) = try await Phone.machine(at("register") { $0.cycles = "2000" })
        #expect(g.screen.panel.plan?.several == false)
        #expect(await g.tap(.plan(order: ["parallelism"], ceiling: "3200")) == .saved)
        #expect(g.screen.state.plan == .init(order: ["parallelism"], ceiling: "3200"))
        #expect(g.screen.panel.plan?.ceiling?.exact == "3200")
        #expect(await g.tap(.stopPlan) == .saved)
        #expect(g.screen.state.plan == nil)
    }
    // @spec CLI-EDIT-013
    @Test func aReplacementPlanMustBeReviewedBeforeSaving() async throws {
        let (_, game) = try await Phone.machine(at("computer"))
        let shown = game.screen.state.plan
        let changed = MachineState.Plan(order:["parallelism"],ceiling:"2000")
        let proposed = PlanDraft(order:["lowPower"],ceiling:"3000")
        try await game.store.change { $0.state.plan = changed }
        guard case .refused = await game.tap(proposed.tap,checking:.plan(shown)) else {
            Issue.record("The stale editor overwrote the new plan"); return
        }
        #expect(game.screen.state.plan == changed)
        #expect(await game.tap(proposed.tap,checking:.plan(changed)) == .saved)
        #expect(game.screen.state.plan?.order == proposed.order)
    }

    // @spec CLI-UI-023, CLI-UI-025
    @Test func aPlanWithSeveralProjectsIsOneDecision() async throws {
        let (p, g) = try await Phone.machine(at("computer"))
        #expect(g.screen.panel.plan?.several == true)
        var draft = PlanDraft(order: ["parallelism"], ceiling: "819200000")
        draft.add("lowPower"); draft.moveUp("lowPower"); draft.ceiling = "90000000000"
        #expect(await g.tap(draft.tap) == .saved); await p.sync(g)
        #expect(g.screen.state.plan == .init(order: ["lowPower", "parallelism"], ceiling: "90000000000"))
        #expect(g.screen.panel.plan?.order == ["lowPower", "parallelism"])
        let sent = p.cloud.uploadsSent.flatMap(\.actions)
        #expect(sent.count == 1)
        #expect(sent.first?["kind"] as? String == "planOn" && sent.first?["order"] as? [String] == ["lowPower", "parallelism"])
        #expect(p.contractProblems == [])
    }
    // @spec CLI-UI-023, CLI-UI-024
    @Test func theOrderChangesWithoutDragging() {
        var d = PlanDraft(order: ["parallelism", "lowPower"], ceiling: "5")
        d.add("pipelining"); d.add("lowPower")
        #expect(d.order == ["parallelism", "lowPower", "pipelining"])
        d.moveUp("pipelining"); #expect(d.order == ["parallelism", "pipelining", "lowPower"])
        d.moveDown("parallelism"); #expect(d.order == ["pipelining", "parallelism", "lowPower"])
        d.moveUp("pipelining"); d.moveDown("lowPower"); #expect(d.order == ["pipelining", "parallelism", "lowPower"])
        d.remove("parallelism"); #expect(d.order == ["pipelining", "lowPower"])
        #expect(d.tap == .plan(order: ["pipelining", "lowPower"], ceiling: "5"))
        d.remove("pipelining"); d.remove("lowPower"); #expect(d.tap == .stopPlan)
    }
    // Pins: the plan starts the first project that is open, not finished and not above the ceiling, and waits for it (economy, Machines rules).
    // @spec CLI-UI-026
    @Test func thePlanSaysWhatStartsNextOrWhyNothingWill() async throws {
        let plan = { (order: [String], ceiling: String) in MachineState.Plan(order: order, ceiling: ceiling) }
        for (change, next) in [
            ({ $0.plan = plan(["lowPower", "parallelism"], "81920000000") }, "lowPower"),
            ({ $0.plan = plan(["lowPower", "parallelism"], "81919999999") }, "parallelism"), // The first one costs one Cycle too much.
            ({ $0.plan = plan(["pipelining", "parallelism"], "81920000000") }, "parallelism"), // The first one is not open yet.
            ({ $0.plan = plan(["parallelism", "lowPower"], "81920000000"); $0.research = [.init(feature: "parallelism", level: 10, bonusBps: 5000)] }, "lowPower"),
            ({ $0.plan = plan(["lowPower"], "5") }, nil), ({ _ in }, nil)
        ] as [((inout MachineState) -> Void, String?)] {
            let (_, g) = try await Phone.machine(at("computer", change)), shown = try #require(g.screen.panel.plan)
            #expect(shown.next == next)
            #expect(!shown.text.isEmpty)
            if let next { #expect(says(shown.text, next == "lowPower" ? "low-power" : "parallelism")) }
        }
    }
    // @spec CLI-UI-026
    @Test func thePlanTellsAMissingPlanFromALowCeiling() async throws {
        let (p, g) = try await Phone.machine(at("computer")), off = try #require(g.screen.panel.plan?.text)
        p.become(at("computer") { $0.plan = .init(order: ["lowPower"], ceiling: "5") }); await p.connect(g)
        let low = try #require(g.screen.panel.plan?.text)
        #expect(says(low, "price"))
        #expect(low != off)
    }
    // @spec CLI-UI-027
    @Test func anOpenProjectOutsideThePlanIsOffered() async throws {
        let (p, g) = try await Phone.machine(at("computer") { $0.plan = .init(order: ["parallelism"], ceiling: "5") })
        #expect(g.screen.panel.plan?.missing == ["lowPower"])
        p.become(at("workstation") { $0.plan = .init(order: ["parallelism"], ceiling: "5") }); await p.connect(g)
        #expect(g.screen.panel.plan?.missing == ["lowPower", "pipelining"])
        p.become(at("workstation")); await p.connect(g) // Without a plan there is nothing to add to.
        #expect(g.screen.panel.plan?.missing == [])
    }
}

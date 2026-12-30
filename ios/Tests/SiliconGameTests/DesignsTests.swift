import Foundation
import Testing
@testable import SiliconGame

private let rich = String(repeating: "9", count: 60)
private let every = designs.designs.map(\.item)

extension Phone {
    /// A phone with an app that knows all three rule versions, and a synced machine with designs in this state.
    static func builder(_ state: MachineState, _ catalog: DesignsCatalog = designs) async throws -> (Phone, Game) {
        let p = Phone(); p.offerDesigns(catalog)
        let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = catalog; p.become(state)
        await p.connect(g)
        try #require(g.screen.state.stateVersion == 3, "the app reads a save on the rules with designs")
        try #require(g.screen.status == .synced)
        p.cloud.forget()
        return (p, g)
    }
    /// The server's active rules are those with designs, and older saves can move to them.
    func offerDesigns(_ catalog: DesignsCatalog = designs, from: [String] = ["foundation.1", "machines.1"]) {
        ships = [foundation, machines, catalog]; cloud.catalogs["machines.1"] = machines; cloud.catalogs[catalog.catalogId] = catalog
        cloud.bootstrap = ["active": cloud.reference(catalog), "migratesFrom": from]
    }
}
extension Game {
    /// Designs can appear beside the starting pair or in the list of sections.
    var designs: SectionPanel? { screen.panel.sections.first { $0.section == .designs } ?? screen.panel.designs }
    func section(_ name: PartGroup) throws -> SectionPanel { try #require(screen.panel.sections.first { $0.section == name }, "\(name) is on screen") }
    /// Buys what the row offers, as a tap on it does.
    func take(_ item: Item) async throws -> TapOutcome { let r = try line(item); return await tap(.buy(item, levels: r.levels, quoted: r.price?.exact ?? "0")) }
    func line(_ item: Item) throws -> Upgrade { try #require((rows + (screen.panel.designs?.rows ?? [])).first { $0.item == item }, "\(item) is on screen") }
}
/// What the rules say about a purchase, whatever the balance.
private func offer(_ s: MachineState, _ item: Item, _ levels: Int = 1, _ c: DesignsCatalog = designs) throws -> DesignsRules.Quote {
    var able = s; able.cycles = rich
    return try DesignsRules.quote(able, .init(kind: "buy", item: item.rawValue, quotedCost: nil, ceiling: nil, levels: levels), c)
}
private func milli(_ a: String, minus b: String) -> Amount { Amount(milli: Digits.subtract(a, b)) }

@MainActor @Suite(.timeLimit(.minutes(1))) struct RulesWithDesigns {
    // Pins: a catalog in the app is the published one (content, distribution).
    // @spec CAT-DIST-007
    @Test func theAppShipsTheRulesWithDesignsAsPublished() throws {
        let shipped = try Catalog.bundled(), published = try Data(contentsOf: repository.appendingPathComponent("engine/catalogs/machines.2.json"))
        #expect(digest(shipped[2]) == digest(published))
        // The shared cases use the same rules, open to every build.
        var rules = try JSONDecoder().decode(DesignsCatalog.self, from: published); rules.minimumBuild = designs.minimumBuild
        #expect(rules == designs)
    }
    // @spec CLI-PLAY-001, CLI-UI-051
    @Test func aFirstLaunchStartsOnTheRulesWithDesigns() async throws {
        let p = Phone(online: false); p.offerDesigns()
        let g = try await p.launch()
        #expect(g.screen.state == building(nil) { $0.cycles = "100" })
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        #expect(try await p.launch().screen.state.cores == 2)
    }
    /// A synced phone on older rules, with a server that offers those with designs once `offerDesigns` is called.
    private func older(_ rules: any Published, _ state: MachineState) async throws -> (Phone, Game) {
        let p = Phone(); p.offerMachines(); if rules is Catalog { p.ships = [foundation]; p.cloud.bootstrap = [:] }
        let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = rules; p.become(state); await p.connect(g)
        try #require(g.screen.state.stateVersion == state.stateVersion && g.screen.status == .synced)
        p.cloud.forget()
        return (p, g)
    }
    private static let first: MachineState = { var s = MachineState(); s.operations = "12000"; s.cycles = "700"; s.unlocks = ["parallelism", "logicGate", "register"].map { .init(feature: $0, source: $0, catalogId: "foundation.1", tick: 5) }; return s }()
    // Pins: no machine is slower after a move, and rule 3 starts where the older rules stopped (economy, Entering from earlier rules).
    // @spec CLI-UI-031, CLI-UI-070
    @Test(arguments: [1, 2], [false, true]) func movingToDesignsIsExplainedOnce(_ version: Int, _ elsewhere: Bool) async throws {
        let rules: any Published = version == 1 ? foundation : machines
        let (p, g) = try await older(rules, version == 1 ? Self.first : at("register") { $0.cores = 4; $0.cycles = "700" }), before = g.screen.panel.rate
        p.offerDesigns()
        if elsewhere { p.cloud.saves[p.save.id]!.catalog = designs; p.become(try DesignsRules.run([], from: p.save.state).0) }
        await p.connect(g)
        #expect(p.cloud.requests("POST /v1/migrations").count == (elsewhere ? 0 : 1))
        #expect(g.screen.state.stateVersion == 3)
        let card = try #require(g.screen.card)
        #expect(card.kind == .newRules)
        #expect(card.before == before)
        #expect(card.after == g.screen.panel.rate)
        for text in [card.text, card.spoken] { #expect(says(text, "double", "design", "nothing was taken")) }
        #expect(!g.screen.notices.contains { if case .rulesChanged = $0 { true } else { false } })
        #expect(p.voice.said == [card.spoken])
        g.closeCard(); await p.connect(g)
        #expect(g.screen.card == nil)
    }
    // Pins: from rule 2 on the factor of a stage is already in production, so only a stage that the move itself reaches is news (client, The machine on screen).
    // @spec CLI-UI-031
    @Test func theCardOfAMoveListsNoStageThatWasReachedBefore() async throws {
        let (p, g) = try await older(machines, at("adder")); p.offerDesigns(); await p.connect(g)
        #expect(try #require(g.screen.card).stages.isEmpty && !says(g.screen.card?.spoken, "times faster"))
        let (q, h) = try await older(foundation, Self.first); q.offerDesigns(); await q.connect(h)
        #expect(h.screen.card?.stages.map(\.feature) == ["logicGate", "register"])
    }
    // Pins: Adder and Processor are further away in machines.2 than in machines.1, Register is not (economy, stages).
    // @spec CLI-UI-069
    @Test(arguments: [("logicGate", nil), ("register", "adder"), ("adder", "processor")] as [(String, String?)]) func aStageThatMovedAwayIsNamed(_ stage: String, _ next: String?) async throws {
        let (p, g) = try await older(machines, at(stage)); p.offerDesigns(); await p.connect(g)
        let card = try #require(g.screen.card)
        #expect(g.screen.panel.progress?.stage == next ?? "register")
        for name in ["adder", "processor", "register"] where name != stage { #expect(says(card.text, "\(Words.name(name))") == (name == next), "\(name)") }
        if let next { #expect(says(card.text, Amount(designs.stages.first { $0.feature == next }!.operations).short)) }
    }
    // @spec CLI-UI-032
    @Test func aMoveToDesignsSaysThatThePlanHasToBeSetAgain() async throws {
        let (p, g) = try await older(machines, at("computer") { $0.plan = .init(order: ["parallelism"], ceiling: "5") }); p.offerDesigns(); await p.connect(g)
        #expect(g.screen.state.plan == nil)
        #expect(says(g.screen.card?.text, "automatic research", "again"))
    }
    // Pins: a later list may add entries, strengthen what a save owns and move a goal (content, Catalog lifecycle).
    // @spec CAT-MIG-016
    @Test(arguments: [false, true]) func aNewListIsSummedUpOnEveryDevice(_ elsewhere: Bool) async throws {
        let (p, g) = try await Phone.builder(building("register") { $0.cores = 5; $0.designs = built("copper"); $0.upgrades = [bought("clock", 2)] })
        let next = edited { c in
            c.catalogId = "machines.3"
            var turbine = c.upgrades[0]; turbine.item = "turbine"; turbine.name = "Turbine"; c.upgrades.append(turbine)
            c.designs[0].bonus = 30_000; c.designs[1].bonus = 30_000 // Copper wiring is owned, Refresh circuit is not.
            c.upgrades[0].bonus = 500 // The owned levels of Clock speed keep more than this.
            c.stages[2].operations = "7000000"
        }
        p.offerDesigns(next, from: ["machines.2"])
        if elsewhere { p.cloud.saves[p.save.id]!.catalog = next; p.become(try DesignsRules.run([], from: p.save.state, catalog: next).0) }
        await p.connect(g)
        let told = g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } }, text = try #require(told.first)
        #expect(told.count == 1)
        #expect(says(text, "Turbine", "Copper wiring", "Adder", "nothing was taken"))
        #expect(says(text, "7\u{A0}M") || says(text, "7,000,000"))
        for quiet in ["Refresh circuit", "Clock speed", "Bandwidth", "Processor"] { #expect(!says(text, quiet), "\(quiet)") }
        #expect(g.screen.card == nil)
        #expect(g.screen.state.designs == [.init(item: "copper", bonus: 30_000)])
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct RowsWithDesigns {
    // Pins: which stage opens which upgrade (economy, Upgrades).
    // @spec CLI-UI-051, CLI-UI-052, CLI-UI-067
    @Test(arguments: [
        ("logicGate", []), ("register", [["core", "clock"], ["memory", "bandwidth"], []]), ("adder", [["core", "clock"], ["memory", "bandwidth"], ["supply", "regulator"]]),
        ("processor", [["core", "clock", "branch"], ["memory", "bandwidth", "prefetch"], ["supply", "regulator", "cooler", "capacitor"]]),
        ("computer", [["core", "clock", "branch"], ["memory", "bandwidth", "prefetch", "cache"], ["supply", "regulator", "cooler", "capacitor", "voltage"]]),
        ("workstation", [["core", "clock", "branch", "vector"], ["memory", "bandwidth", "prefetch", "cache"], ["supply", "regulator", "cooler", "capacitor", "voltage", "standby"]]),
        ("server", [["core", "clock", "branch", "vector", "balancing"], ["memory", "bandwidth", "prefetch", "cache", "correction"], ["supply", "regulator", "cooler", "capacitor", "voltage", "standby", "hotswap"]])
    ] as [(String, [[String]])]) func eachStageOpensItsRows(_ stage: String, _ rows: [[String]]) async throws {
        let (_, g) = try await Phone.builder(building(stage)), shown = g.screen.panel.sections
        guard !rows.isEmpty else { #expect(shown.isEmpty); #expect(g.screen.panel.upgrades.map(\.item) == [.core, .memory]); return }
        #expect(shown.map(\.section) == (rows[2].isEmpty ? [.compute, .memory, .designs] : [.compute, .memory, .power, .designs]))
        #expect(shown.dropLast().map { $0.rows.map(\.item.rawValue) } == rows.filter { !$0.isEmpty })
        #expect(g.screen.panel.designs == nil)
        // One Cycle more than the cheapest level costs marks its section and no other.
        guard stage == "register" else { return }
        let (_, h) = try await Phone.builder(building(stage) { $0.cores = 5; $0.memory = 1; $0.cycles = "300" })
        #expect(h.screen.panel.sections.map(\.affordable) == [false, true, false])
    }
    // Pins the before and after rates from Economy, including a running Overclock.
    // @spec CLI-BUY-003, CLI-BUY-004, CLI-BUY-022, CLI-BUY-017
    @Test func theWholeBatchUsesTheActiveMultiplierAndExactCost() async throws {
        let (p, g) = try await Phone.builder(building("workstation") { $0.cores = 50; $0.cycles = rich })
        g.show(.compute)
        g.buy(.ten)
        let ordinary = try g.line(.core)
        #expect(await g.tap(.overclock) == .saved)
        let before = g.screen.state
        let row = try g.line(.core)
        let quote = try offer(before, .core, 10)
        let after = try #require(quote.after)
        let now = try #require(quote.present)
        let gain = milli(after.rates.operationsMilli, minus: now.rates.operationsMilli)
        #expect(row.levels == 10 && row.price?.exact == quote.price)
        #expect(row.gain == .operations(gain) && row.gain != ordinary.gain)
        #expect(try await g.take(.core) == .saved)
        #expect(g.screen.state.cores == before.cores + 10)
        #expect(g.screen.panel.cycles.exact == Digits.subtract(before.cycles, try #require(quote.price)))
        await p.sync(g)
        #expect(p.contractProblems.isEmpty)
    }

    // @spec CLI-BUY-010, CLI-BUY-011
    @Test func identicalQueuedPurchaseCannotSpendAtTheNextPrice() async throws {
        let (p, g) = try await Phone.builder(building("workstation") { $0.cores = 50; $0.cycles = rich })
        let old = try #require(try g.line(.core).price)
        let tap = Tap.buy(.core, levels: 1, quoted: old.exact)
        #expect(await g.tap(tap) == .saved)
        let next = try #require(try g.line(.core).price)
        try #require(next != old)
        #expect(await g.tap(tap) == .priceChanged(to: next.exact))
        #expect(g.screen.state.cores == 51)
        await p.sync(g)
        #expect(p.cloud.uploadsSent.flatMap { $0.actions }.count == 1)
    }

    // @spec CLI-UI-051, CLI-UI-066
    @Test func everyRowShowsItsNamePriceAndGain() async throws {
        let s = building("server") { $0.cores = 2000; $0.memory = 5000; $0.supplies = 700; $0.upgrades = [bought("clock", 3)]; $0.designs = built("copper"); $0.job = nil }, (_, g) = try await Phone.builder(s)
        #expect(g.screen.panel.rate.exact == Amount(milli: try DesignsRules.quote(s, .init(kind: "overclock", item: nil, quotedCost: nil, ceiling: nil)).present!.rates.operationsMilli).exact)
        let names = Dictionary(uniqueKeysWithValues: designs.upgrades.map { ($0.item, $0.name) } + designs.designs.map { ($0.item, $0.name) })
        for row in g.rows {
            let want = try offer(s, row.item)
            #expect(row.price?.exact == want.price, "\(row.item)")
            #expect(says(row.spoken, want.price!) && !says(row.spoken, "nothing") && !says(row.spoken, "limit"), "\(row.spoken)")
            if let name = names[row.item.rawValue] { #expect(row.name == name && row.spoken.hasPrefix(name)) } else { #expect(!row.name.isEmpty) }
            let more = milli(want.after!.rates.operationsMilli, minus: want.present!.rates.operationsMilli), cycles = milli(want.after!.rates.cyclesMilli, minus: want.present!.rates.cyclesMilli)
            if more.exact != "0" { #expect(row.gain == .operations(more), "\(row.item)") } else if cycles.exact != "0" { #expect(row.gain == .cycles(cycles), "\(row.item)") }
        }
        #expect(g.rows.count == 3 + 14 + (try g.section(.designs)).rows.count)
        #expect(g.screen.panel.projects.map(\.name) == designs.research.map(\.name))
    }
    // The catalog can bring an upgrade, a design and a project that this app has never heard of.
    // @spec CLI-UI-066, CLI-UI-067
    @Test func anUnknownEntryIsShownByItsNameAndEffect() async throws {
        let c = edited { c in
            var turbine = c.upgrades[0]; turbine.item = "turbine"; turbine.name = "Turbine hall"; turbine.raises = "researchTime"; turbine.bonus = 50; turbine.limit = 10; c.upgrades.append(turbine)
            var reactor = c.upgrades[0]; reactor.item = "reactor"; reactor.name = "Reactor"; reactor.raises = "cycles"; c.upgrades.append(reactor)
            var lattice = c.designs[0]; lattice.item = "lattice"; lattice.name = "Lattice"; lattice.raises = "production"; c.designs.append(lattice)
            var optics = c.research[0]; optics.feature = "optics"; optics.name = "Optics"; optics.raises = "memory"; c.research.append(optics)
            c.upgrades[0].name = "Clock rate"
        }
        let s = building("adder") { $0.cores = 4; $0.cycles = rich }, (p, g) = try await Phone.builder(s, c)
        #expect(try g.line(.clock).name == "Clock rate" && g.line(.clock).spoken.hasPrefix("Clock rate"))
        #expect(try g.section(.power).rows.map(\.name).contains("Turbine hall"))
        #expect(try g.section(.memory).rows.map(\.name).contains("Reactor"))
        let quoted = try offer(s, Item("turbine"), 1, c)
        #expect(try g.line(Item("turbine")).effect == .researchTime(before: quoted.present!.researchTime, after: quoted.after!.researchTime))
        #expect(try says(g.line(Item("lattice")).about, "production"))
        #expect(g.screen.panel.projects.last?.name == "Optics" && says(g.screen.panel.projects.last?.bonus, "5%", "memory"))
        #expect(try await g.take(Item("turbine")) == .saved); #expect(try await g.take(Item("lattice")) == .saved); await p.sync(g)
        #expect(g.screen.state.level(Item("turbine")) == 1 && g.screen.state.designs.map(\.item) == ["lattice"])
        #expect(p.contractProblems == [])
    }
    // Pins: a part doubles at every milestone (economy, Milestones).
    // @spec CLI-UI-058
    @Test func aPartSaysWhenItDoubles() async throws {
        let (_, g) = try await Phone.builder(building("adder") { $0.cores = 312; $0.memory = 500; $0.supplies = 5_000_000 })
        let core = try #require(try g.line(.core).doubles)
        #expect((core.at, core.missing) == (500, 188))
        #expect(core.share > 0 && core.share < 1)
        #expect(says(core.text, "500", "188"))
        #expect(try says(g.line(.core).spoken, "500", "188"))
        #expect(try g.line(.memory).doubles.map { [$0.at, $0.missing] } == [2500, 2000])
        #expect(try g.line(.supply).doubles == nil && g.line(.clock).doubles == nil)
        // A milestone beyond the last level is never reached, so Next buys what the balance pays for.
        let (_, h) = try await Phone.builder(building("adder") { $0.cores = 30; $0.cycles = rich }, edited { $0.parts[0].limit = 90 })
        h.buy(.next)
        #expect(try h.line(.core).doubles == nil && h.line(.core).levels == 60)
    }
    // @spec CLI-UI-058
    @Test func theBarOfADoublingGrows() async throws {
        let (_, few) = try await Phone.builder(building("logicGate") { $0.cores = 2; $0.memory = 24 })
        let start = try #require(try few.line(.core).doubles), end = try #require(try few.line(.memory).doubles)
        #expect((start.at, end.at, end.missing) == (25, 25, 1))
        #expect(start.share < end.share && end.share < 1)
    }
    // @spec CLI-UI-059
    @Test func nextBuysWhatIsMissingUntilThePartDoubles() async throws {
        let (_, early) = try await Phone.builder(building("register"))
        #expect(early.screen.panel.batches.isEmpty)
        let s = building("adder") { $0.cores = 90; $0.cycles = rich }, (p, g) = try await Phone.builder(s)
        #expect(g.screen.panel.batches == [.one, .ten, .hundred, .next, .max])
        g.buy(.next)
        let row = try g.line(.core)
        #expect((row.levels, row.price?.exact, row.available) == (10, "2288256000", true))
        #expect(row.gain == .operations(Amount("1100000"))) // From 90 cores at 1,000 × 5 × 2 to 100 at 1,000 × 5 × 4.
        #expect(try g.line(.memory).levels == 24)
        #expect(try await g.take(.core) == .saved); await p.sync(g)
        #expect(g.screen.state.cores == 100)
        #expect(p.cloud.uploadsSent.flatMap(\.actions).map { $0["levels"] as? Int } == [10])
        #expect(try g.line(.core).levels == 400)
    }
    // @spec CLI-UI-060, CLI-UI-061
    @Test func nextFallsBackWhereNothingDoubles() async throws {
        let s = building("adder") { $0.cores = 5_000_000; $0.cycles = String(repeating: "9", count: 21) }, (_, g) = try await Phone.builder(s)
        g.buy(.next)
        let most = try #require(try DesignsRules.quote(s, .init(kind: "buy", item: "core", quotedCost: nil, ceiling: nil, levels: 1)).most)
        #expect(most > 1)
        #expect(try g.line(.core).levels == most)
        #expect(try g.line(.clock).levels == 1 && g.line(.regulator).levels == 1)
        for row in try g.section(.designs).rows { #expect(row.levels == 1) }
    }
    // @spec CLI-UI-074
    @Test func nextShowsThePriceEvenWhenItIsTooHigh() async throws {
        let s = building("adder") { $0.cores = 90; $0.cycles = "2288255999" }, (p, g) = try await Phone.builder(s)
        g.buy(.next)
        let row = try g.line(.core)
        #expect((row.levels, row.price?.exact, row.available) == (10, "2288256000", false))
        #expect(says(row.spoken, "10 levels", "2288256000", "more Cycles") || says(row.spoken, "10 levels", "2,288,256,000", "more Cycles"))
        if case .refused = try await g.take(.core) {} else { Issue.record("Nothing may be bought") }
        await p.sync(g)
        #expect(g.screen.state.cores == 90 && p.cloud.uploadsSent.flatMap(\.actions).isEmpty)
    }
    // @spec CLI-UI-051
    @Test func maxCountsInMillions() async throws {
        let s = building("adder") { $0.cycles = "1\(String(repeating: "0", count: 24))" }, (_, g) = try await Phone.builder(s)
        g.buy(.max)
        for item in [Item.core, .memory, .supply, .clock, .regulator] {
            let most = try #require(try DesignsRules.quote(s, .init(kind: "buy", item: item.rawValue, quotedCost: nil, ceiling: nil, levels: 1)).most), row = try g.line(item)
            #expect(row.levels == most && row.available, "\(item)")
            #expect(row.price?.exact == (try offer(s, item, most).price), "\(item)")
        }
        #expect(try g.line(.core).levels > 100_000)
    }
    // Pins: a later catalog may lower a limit without taking levels away (content, Migration and rollback).
    // @spec CLI-UI-075, CLI-UI-051
    @Test func moreLevelsThanALaterCatalogAllowsIsTheLastLevel() async throws {
        let c = edited { $0.upgrades[0].limit = 5; $0.parts[1].limit = 100; $0.parts[0].limit = 110; $0.milestones = [25, 100] }
        let (_, g) = try await Phone.builder(building("adder") { $0.upgrades = [bought("clock", 8)]; $0.memory = 120; $0.cores = 95; $0.cycles = rich }, c)
        for batch in [Batch.one, .ten, .hundred, .next, .max] {
            g.buy(batch)
            for item in [Item.clock, .memory] {
                let row = try g.line(item)
                #expect(row.price == nil && !row.available)
                #expect(says(row.spoken, "highest level") && !says(row.spoken, "costs"))
            }
            #expect(try g.line(.core).levels == [.one: 1, .ten: 10, .hundred: 15, .next: 5, .max: 15][batch])
        }
        #expect(try g.line(.clock).level == 8)
    }
    // Pins: designs that grow with a part strengthen another one, in steps and up to a highest value (economy, Designs).
    // @spec CLI-UI-064
    @Test(arguments: [
        ("bus", Item.memory, 40, 1, "Core"), ("bus", .memory, 199, 1, "Core"), ("bus", .memory, 200, 1, nil), ("ground", .supply, 40, 1, "Memory"),
        ("grid", .core, 100_000, 1, nil), ("grid", .core, 100_000, 10, nil), ("grid", .core, 109_999, 1, "Power"), ("copper", .core, 40, 1, nil)
    ] as [(String, Item, Int, Int, String?)]) func aRowNamesWhatElseItStrengthens(_ design: String, _ item: Item, _ owned: Int, _ levels: Int, _ what: String?) async throws {
        let s = building("workstation") { switch item { case .core: $0.cores = owned; case .memory: $0.memory = owned; default: $0.supplies = owned }; $0.designs = built(design) }, (p, g) = try await Phone.builder(s)
        if levels == 10 { g.buy(.ten) }
        let row = try g.line(item)
        if let what { #expect(says(row.strengthens, what)); #expect(says(row.spoken, what)) } else { #expect(row.strengthens == nil) }
        var without = s; without.designs = []; p.become(without); await p.connect(g)
        #expect(try g.line(item).strengthens == nil)
    }

    private static let running = building("server") {
        $0.cores = 2000; $0.memory = 200; $0.supplies = 700; $0.designs = built("trench")
        $0.upgrades = [bought("cooler", 2), bought("capacitor", 2), bought("voltage", 4), bought("standby", 3)]
    }
    // Pins: every factor in force counts, so 15 seconds from a capacitor are 30 with Trench capacitor (economy, Overclock).
    // @spec CLI-UI-062, CLI-UI-051
    @Test func otherEffectsShowTheValueBeforeAndAfter() async throws {
        let s = Self.running, (_, g) = try await Phone.builder(s), rate = { (e: DesignsRules.Quote.Output) in Amount(milli: e.away.rates.operationsMilli) }
        #expect(try g.line(.capacitor).gain == .overclock(added: 30, total: 110))
        #expect(try g.line(.cooler).gain == .away(added: 900, total: 9900))
        #expect(try g.line(Item("voltage")).effect == .strength(before: 32_400, after: 33_000))
        #expect(try g.line(Item("heatsink")).effect == .strength(before: 32_400, after: 51_840))
        #expect(try g.line(Item("batch")).effect == .partPrices(before: 1_000_000, after: 400_000))
        #expect(try g.line(Item("scheduler")).effect == .researchTime(before: 1_000_000, after: 700_000))
        for item in [Item("standby"), Item("sleep")] {
            let q = try offer(s, item), row = try g.line(item)
            #expect(row.effect == .awayRate(before: rate(q.present!), after: rate(q.after!)))
            #expect(says(row.spoken, "away"))
        }
        #expect(try g.line(.core).effect == nil && g.line(.clock).effect == nil)
        // A design that lengthens Overclock.
        var plain = s; plain.designs = []
        let (_, h) = try await Phone.builder(plain)
        #expect(try h.line(Item("trench")).gain == .overclock(added: 40, total: 80))
        g.buy(.ten)
        #expect(try g.line(.capacitor).gain == .overclock(added: 300, total: 380))
    }
    // @spec CLI-UI-062, CLI-UI-051
    @Test func projectsShowTheirEffectToo() async throws {
        var s = Self.running; s.designs = built("trench", "scheduler"); s.cycles = rich
        let (_, g) = try await Phone.builder(s), all = Dictionary(uniqueKeysWithValues: g.screen.panel.projects.map { ($0.feature, $0) })
        #expect(all["lithography"]?.effect == .partPrices(before: 1_000_000, after: 950_000))
        let q = try DesignsRules.quote(s, .init(kind: "startResearch", item: "cooling", quotedCost: nil, ceiling: nil))
        #expect(all["cooling"]?.effect == .awayRate(before: Amount(milli: q.present!.away.rates.operationsMilli), after: Amount(milli: q.after!.away.rates.operationsMilli)))
        #expect(all["parallelism"]?.effect == nil && says(all["parallelism"]?.bonus, "5%", "production"))
        #expect(says(all["lowPower"]?.bonus, "20%", "power"))
        #expect(all["parallelism"]?.seconds == 126) // 180 seconds less 30%.
        #expect(all["cooling"]?.seconds == q.seconds && all["cooling"]?.price?.exact == q.price)
        #expect(all.values.allSatisfy { $0.available })
    }
    // Pins: the rate away leaves out Overclock, which ends soon after the app is closed (economy, Time away).
    // @spec CLI-UI-065
    @Test(arguments: ["standby", "sleep", "cooling"]) func aSecondLineShowsTheIncomeWhileAway(_ source: String) async throws {
        var s = building("workstation") { $0.cores = 50; $0.upgrades = [bought("cooler", 2)] }
        let (p, g) = try await Phone.builder(s)
        #expect(g.screen.panel.away == nil)
        switch source { case "standby": s.upgrades.append(bought("standby", 1)); case "sleep": s.designs = built("sleep"); default: s.research = [studied("cooling", 1)] }
        p.become(s); await p.connect(g)
        let want = try DesignsRules.quote(s, .init(kind: "overclock", item: nil, quotedCost: nil, ceiling: nil)).present!.away, line = try #require(g.screen.panel.away)
        #expect(line.rate == Amount(milli: want.rates.operationsMilli) && line.rate != g.screen.panel.rate)
        #expect(line.seconds == 9000)
        #expect(says(line.text, "away", line.rate.short, Words.span(9000)))
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.panel.overclock.active && g.screen.panel.away?.rate == line.rate)
    }
    // Pins: the strength of Overclock is a factor in basis points under rule 3 (economy, Overclock).
    // @spec CLI-UI-051
    @Test func overclockSaysHowStrongAndLongItIsNow() async throws {
        let (p, g) = try await Phone.builder(Self.running)
        #expect(says(g.screen.panel.overclock.text, "3.24×", "2.16×", "80 s"))
        #expect(await g.tap(.overclock) == .saved); await p.play(g, 10)
        #expect((g.screen.panel.overclock.active, g.screen.panel.overclock.seconds) == (true, 70))
        #expect(g.screen.panel.rate.exact == "90720000000000000") // 28 × 10^15 × 3.24
    }
    // Pins: stronger upgrades add to what the bought levels give, and touch those for away and Overclock too (economy, One vocabulary for every bonus).
    // @spec CLI-UI-051, CLI-UI-062
    @Test func strongerUpgradesShowInTheRows() async throws {
        let s = building("workstation") { $0.memory = 60_000; $0.upgrades = [bought("clock", 5)] }, (p, g) = try await Phone.builder(s), process = Item("process")
        #expect(try g.line(.clock).now == "+50% now" && g.line(process).gain != nil)
        var refined = s; refined.designs = built("process"); p.become(refined); await p.connect(g)
        #expect(try g.line(.clock).now == "+55% now")
        // Only an upgrade for time away is owned, so that is what grows.
        var away = s; away.upgrades = [bought("standby", 5)]; p.become(away); await p.connect(g)
        let q = try offer(away, process)
        #expect(try g.line(process).effect == .awayRate(before: Amount(milli: q.present!.away.rates.operationsMilli), after: Amount(milli: q.after!.away.rates.operationsMilli)))
        // Nothing is owned yet, and the row still says what the design is for.
        var bare = s; bare.upgrades = []; p.become(bare); await p.connect(g)
        #expect(try says(g.line(process).spoken, "Upgrades give 10% more") && !says(g.line(process).spoken, "nothing"))
    }
    // Pins: a project that runs has its next level priced as if this one were finished (economy, Research and stages).
    // @spec CLI-UI-022, CLI-UI-051
    @Test func aRunningProjectShowsTheTimeLeftAndTheOthersWait() async throws {
        let s = building("computer") { $0.cycles = rich; $0.job = .init(startId: "job", feature: "lowPower", level: 1, dueTick: 200, paid: "1", bonusBps: 2000) }, (_, g) = try await Phone.builder(s), all = Dictionary(uniqueKeysWithValues: g.screen.panel.projects.map { ($0.feature, $0) })
        #expect(all["lowPower"]?.running == 200 && all["lowPower"]?.effect == nil && all["lowPower"]?.available == false)
        #expect(all["lowPower"]?.seconds == 600)
        #expect(all["parallelism"]?.busy == true && all["parallelism"]?.available == false)
        // The effect of the next level would only confuse while this one is not finished.
        let (_, h) = try await Phone.builder(building("computer") { $0.job = .init(startId: "job", feature: "lithography", level: 1, dueTick: 200, paid: "1", bonusBps: 500) })
        #expect(h.screen.panel.projects.first { $0.feature == "lithography" }?.effect == nil)
    }
    // @spec CLI-UI-068, CLI-UI-138
    @Test func largeAmountsHaveAUnitForEveryStep() {
        let short = { (zeros: Int) in Amount("1" + String(repeating: "0", count: zeros)).short }
        let units = stride(from: 3, to: 303, by: 3).map(short)
        for (i, u) in units.enumerated() { #expect(u.hasPrefix("1\u{A0}") && u.dropFirst(2).allSatisfy(\.isLetter) && u.count > 2 && u.count < 6 && !u.contains("e"), "10^\(i * 3 + 3) is \(u)") }
        #expect(Set(units).count == units.count)
        #expect(Amount("123" + String(repeating: "0", count: 300)).short.hasPrefix("123")) // Just below 10^303.
        #expect(short(303).contains("e303") && short(1023).contains("e1023"))
    }
    // Pins: an amount has at most 1,024 digits (economy, Expansion rules).
    // @spec CLI-UI-139
    @Test func amountsBeyondWhatADoubleHoldsStayExact() {
        let huge = { (lead: String, zeros: Int) in lead + String(repeating: "0", count: zeros) }
        #expect(Digits.share(huge("25", 900), of: huge("1", 902)) == 0.25 && Digits.share(huge("1", 1023), of: huge("1", 400)) == 1 && Digits.share("0", of: huge("1", 1000)) == 0 && Digits.share("1", of: huge("1", 1000)) == 0)
        #expect(Digits.over(huge("90", 700), huge("3", 700)) == 30 && Digits.over(huge("91", 700), huge("3", 700)) == 31 && Digits.over(huge("1", 1000), huge("1", 300)) == nil)
        #expect(abs(Digits.log(huge("1", 1000)) - 1000 * log(10)) < 1e-6 && Digits.log("1") == 0)
        let way = Progress(.init(feature: "interstellarNetwork", operations: huge("4", 1000)), huge("1", 1000)); #expect(way.share == 0.25 && says(way.text, "25%"))
    }
    // Pins: coolers are an upgrade with 24 levels (economy, Upgrades).
    // @spec CLI-TIME-018, CLI-TIME-020
    @Test(arguments: [2, 24]) func aHotMachineAdvisesCoolersWhileThereAreMore(_ coolers: Int) async throws {
        let (p, g) = try await Phone.builder(building("processor") { $0.upgrades = [bought("cooler", coolers)] }), paid = 7200 + coolers * 900
        await g.enterBackground(); p.clock.advance(Double(paid + 600)); await g.enterForeground()
        #expect(g.screen.summary?.cappedSeconds == 600)
        #expect(says(g.screen.summary?.limit, "hot", Words.span(paid)))
        #expect(says(g.screen.summary?.limit, "cooler") == (coolers == 2))
    }
    // @spec CLI-TIME-011, CLI-UI-051
    @Test func theReturnSummaryNamesProjectsByTheirCatalogName() async throws {
        let (p, g) = try await Phone.builder(building("computer") { $0.cycles = rich })
        let row = try #require(g.screen.panel.projects.first { $0.feature == "lowPower" })
        #expect(await g.tap(.research("lowPower", quoted: row.price!.exact)) == .saved)
        await g.enterBackground(); p.clock.advance(400); await g.enterForeground()
        #expect(says(g.screen.summary?.completed.joined(), "Low-power design", "1"))
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct DesignsOnScreen {
    // Pins: Copper wiring needs 4 cores and Refresh circuit 5 memory banks (economy, Designs).
    // @spec CLI-UI-053
    @Test func beforeSectionsDesignsShareBuildWithTheStartingPair() async throws {
        let (p, g) = try await Phone.builder(building("logicGate"))
        #expect(g.screen.panel.sections.isEmpty)
        #expect(g.designs?.rows == [])
        #expect(g.designs?.closed.map(\.item.rawValue) == ["copper"])
        #expect(g.designs?.closed.first?.needs == [Need(item: .core, count: 4, owned: 1)])
        p.become(building("logicGate") { $0.cores = 4; $0.memory = 2; $0.cycles = "1200" }); await p.connect(g)
        #expect(g.designs?.rows.map(\.item.rawValue) == ["copper"])
        #expect(g.designs?.closed.map(\.item.rawValue) == ["refresh"])
        #expect(try await g.take(Item("copper")) == .saved)
        #expect(g.screen.state.designs == [.init(item: "copper", bonus: 20_000)])
        #expect(g.designs?.rows == [])
    }
    // @spec CLI-UI-054, CLI-UI-055, CLI-UI-051
    @Test func theSectionListsOpenDesignsAndTheNextThree() async throws {
        let s = building("processor") { $0.cores = 30; $0.supplies = 3; $0.designs = built("copper") }, (_, g) = try await Phone.builder(s), all = try g.section(.designs)
        #expect(all.rows.map(\.item.rawValue) == ["trench", "carry"])
        #expect(all.open == 2)
        #expect(says(all.spoken, "2") && !says(all.spoken, "%"))
        for row in all.rows { #expect(row.price?.exact == (try offer(s, row.item).price)); #expect(row.needs.isEmpty) }
        #expect(all.closed.map(\.item.rawValue) == ["refresh", "bus", "ground"])
        #expect(all.closed.map(\.needs) == [[Need(item: .memory, count: 5, owned: 1)], [Need(item: .memory, count: 20, owned: 1)], [Need(item: .supply, count: 25, owned: 3)]])
        for row in all.closed { #expect(!row.available && row.price == nil && row.about?.isEmpty == false && says(row.spoken, row.name, "\(row.needs[0].count)", "\(row.needs[0].owned)")) }
        // Batch production, Heat sink and Dual rail are closed too, and nothing gives that away.
        let text = ([all.spoken, all.more ?? ""] + all.rows.map(\.spoken) + all.closed.map(\.spoken)).joined(separator: " ")
        for hidden in ["Batch", "Heat sink", "Dual rail", "3 more", "6 closed"] { #expect(!says(text, hidden), "\(hidden)") }
    }
    // @spec CLI-UI-054
    @Test func aDesignWithSeveralNeedsNamesThemAll() async throws {
        let last = every.filter { !["mesh", "fabric"].contains($0) }
        let (_, g) = try await Phone.builder(building("server") { s in s.cores = 50_000_000; s.memory = 1000; s.supplies = 7; s.designs = designs.designs.filter { last.contains($0.item) }.map { .init(item: $0.item, bonus: $0.bonus) } })
        let mesh = try #require(try g.section(.designs).closed.first)
        #expect(mesh.name == "Mesh")
        #expect(Set(mesh.needs.map(\.item)) == [.core, .memory, .supply] && mesh.needs.map(\.owned).sorted() == [7, 1000, 50_000_000])
    }
    // Pins: what each design raises (economy, Designs).
    // @spec CLI-UI-066, CLI-UI-054
    @Test func everyDesignSaysWhatItDoes() async throws {
        let (_, g) = try await Phone.builder(building("server") { s in s.cores = 100_000_000; s.memory = 100_000_000; s.supplies = 100_000_000 }), rows = try g.section(.designs).rows
        #expect(rows.map(\.name) == designs.designs.map(\.name))
        let words = ["core": "core", "memory": "memory", "supply": "power", "production": "production", "operations": "Operations", "away": "away", "overclock": "Overclock", "overclockLength": "Overclock", "partPrices": "price", "researchTime": "research", "levels": "upgrade"]
        for (row, d) in zip(rows, designs.designs) { #expect(says(row.about, words[d.raises]!), "\(d.name): \(row.about ?? "nothing")") }
        for (row, d) in zip(rows, designs.designs) where d.grows == nil && ["core", "memory", "supply", "production", "operations"].contains(d.raises) { #expect(says(row.about, "\(d.bonus / 10_000 + 1)"), "\(row.about ?? "nothing")") } // Such as 3 times as much.
    }
    // @spec CLI-UI-056
    @Test func theDesignsAlreadyBuiltAreListed() async throws {
        let (p, g) = try await Phone.builder(building("adder"))
        #expect(try g.section(.designs).built.isEmpty)
        p.become(building("adder") { $0.cores = 40; $0.designs = built("copper", "bus") }); await p.connect(g)
        let mine = try g.section(.designs).built
        #expect(mine.map(\.name) == ["Copper wiring", "Shared bus"])
        #expect(mine.allSatisfy { $0.about?.isEmpty == false && $0.price == nil })
        #expect(try !g.section(.designs).rows.contains { ["copper", "bus"].contains($0.item.rawValue) })
    }
    // Pins: Shared bus gives 1% for each memory bank up to 200%, and Shared knowledge has no highest value (economy, Designs).
    // @spec CLI-UI-063
    @Test func aGrowingDesignShowsItsEffectNowAndAtMost() async throws {
        let s = building("workstation") { $0.memory = 90_000; $0.cores = 105_000; $0.research = [studied("parallelism", 4)] }, (p, g) = try await Phone.builder(s)
        let bus = try g.line(Item("bus")), grid = try g.line(Item("grid")), shared = try g.line(Item("knowledge"))
        #expect((bus.growing?.now, bus.growing?.most) == (20_000, 20_000)); #expect(says(bus.growing?.with, "memory"))
        #expect((grid.growing?.now, grid.growing?.most) == (1500, 20_000)); #expect(says(grid.growing?.with, "core"))
        #expect((shared.growing?.now, shared.growing?.most) == (500, nil)); #expect(says(shared.growing?.with, "research"))
        #expect(says(grid.spoken, "15%", "200%", "core") && says(bus.growing?.text, "200%", "the most") && says(shared.spoken, "5%", "research"))
        #expect(try g.line(Item("paging")).growing == nil)
        p.become(building("workstation") { $0.memory = 40; $0.designs = built("bus") }); await p.connect(g)
        #expect(try g.section(.designs).built.first?.growing?.now == 4000)
        p.become(building("register") { $0.memory = 3 }); await p.connect(g) // A closed one says what it would give.
        #expect(try g.section(.designs).closed.first { $0.item == Item("bus") }?.growing?.most == 20_000)
    }
    // @spec CLI-UI-038, CLI-UI-052
    @Test func buildOpensOnComputeWhenOnlyADesignIsAffordable() async throws {
        // Copper wiring costs 9,600 Cycles here and everything else more.
        let s = building("register") { $0.cores = 100; $0.memory = 100; $0.upgrades = [bought("clock", 5), bought("bandwidth", 5)]; $0.cycles = "10000" }
        let (p, first) = try await Phone.builder(s)
        await first.enterBackground()
        let g = try await p.launch()
        #expect(g.screen.panel.sections.map(\.affordable) == [false, false, true])
        #expect(try says(g.section(.designs).spoken, "afford"))
        #expect(g.screen.section == .compute)
        g.show(.designs)
        #expect(try await g.take(Item("copper")) == .saved)
        await p.play(g, 5)
        #expect(g.screen.section == .designs)
    }
    // @spec CLI-UI-061
    @Test func aDesignIsBoughtOnceWhateverTheAmount() async throws {
        let (p, g) = try await Phone.builder(building("adder") { $0.cores = 4; $0.cycles = rich })
        for batch in [Batch.ten, .hundred, .next, .max] { g.buy(batch); #expect(try g.line(Item("copper")).levels == 1) }
        #expect(try await g.take(Item("copper")) == .saved); await p.sync(g)
        #expect(p.cloud.uploadsSent.flatMap(\.actions).map { $0["levels"] as? Int } == [1])
        #expect(g.screen.state.designs.map(\.item) == ["copper"] && p.contractProblems == [])
    }
    // Pins: Copper wiring opens at 4 cores and Trench capacitor at 15 (economy, Designs).
    // @spec CLI-UI-057
    @Test func aDesignIsNewUntilThePlayerHasSeenIt() async throws {
        let (p, g) = try await Phone.builder(building("register") { $0.cores = 3; $0.cycles = rich })
        g.show(.compute)
        #expect(try !g.section(.designs).isNew)
        #expect(try await g.take(.core) == .saved)
        #expect(try g.section(.designs).isNew && g.line(Item("copper")).isNew)
        #expect(try says(g.section(.designs).spoken, "new") && says(g.line(Item("copper")).spoken, "new"))
        await p.play(g, 20)
        #expect(try g.section(.designs).isNew) // Nobody has looked yet.
        g.show(.designs); await p.play(g, 20)
        #expect(try g.section(.designs).isNew) // Still there while the player looks.
        g.show(.compute); await g.refresh()
        #expect(try !g.section(.designs).isNew && !g.line(Item("copper")).isNew)
        // The next one is marked alone, and the mark survives a restart that comes before the look.
        for _ in 4..<15 { #expect(try await g.take(.core) == .saved) }
        #expect(try g.line(Item("trench")).isNew && !g.line(Item("copper")).isNew)
        await g.enterBackground()
        let later = try await p.launch(); await later.idle()
        #expect(try later.line(Item("trench")).isNew)
        later.show(.designs); await later.refresh(); await later.enterBackground()
        #expect(try await p.launch().section(.designs).isNew == false)
    }
    // @spec CLI-UI-057, CLI-UI-053
    @Test func aDesignNeverViewedInBuildStaysNewWhenSectionsOpen() async throws {
        let (p, g) = try await Phone.builder(building("logicGate") { $0.cores = 4; $0.operations = "9000" })
        #expect(try #require(g.screen.panel.designs).rows.map(\.isNew) == [true])
        g.buy(.one)
        #expect(try #require(g.screen.panel.designs).rows.map(\.isNew) == [true]) // Another amount changes nothing about it.
        await p.play(g, 100)
        #expect(try g.section(.designs).rows.map(\.item.rawValue) == ["copper"] && g.section(.designs).isNew)
    }
    // Pins: which stages bring designs (economy, Designs).
    // @spec CLI-UI-071
    @Test(arguments: [("register", "Adder"), ("adder", "Processor"), ("workstation", "Server"), ("server", nil)] as [(String, String?)]) func theSectionNamesTheNextStageWithDesigns(_ stage: String, _ next: String?) async throws {
        let (_, g) = try await Phone.builder(building(stage)), more = try g.section(.designs).more
        for name in designs.stages.map({ Words.name($0.feature) }) { #expect(says(more, name) == (name == next), "\(name) in \(more ?? "nothing")") }
    }
    // @spec CLI-UI-071
    @Test func aStageWithoutDesignsIsPassedOver() async throws {
        let c = edited { $0.designs.removeAll { $0.from == "processor" } }, (_, g) = try await Phone.builder(building("adder"), c), more = try g.section(.designs).more
        #expect(says(more, "Computer") && !says(more, "Processor"))
    }
    // @spec CLI-UI-072
    @Test func theSectionSaysWhenEveryDesignIsBuilt() async throws {
        let all = designs.designs.map { MachineState.Built(item: $0.item, bonus: $0.bonus) }, early = designs.designs.filter { $0.from != "server" }.map { MachineState.Built(item: $0.item, bonus: $0.bonus) }
        let (p, g) = try await Phone.builder(building("server") { $0.designs = all })
        #expect(try says(g.section(.designs).more, "every design"))
        #expect(try g.section(.designs).open == 0 && g.section(.designs).built.count == 23)
        p.become(building("workstation") { $0.designs = early }); await p.connect(g)
        #expect(try !says(g.section(.designs).more, "every design") && says(g.section(.designs).more, "Server"))
        p.become(building("server") { $0.designs = all.dropLast() }); await p.connect(g)
        #expect(try !says(g.section(.designs).more, "every design"))
    }
    // @spec CLI-UI-073, CLI-UI-051
    @Test(arguments: [("register", "adder", true), ("workstation", "server", true), ("server", "supercomputer", false)]) func theCardOfAStageOnlySaysThatThereAreNewDesigns(_ from: String, _ to: String, _ brings: Bool) async throws {
        let goal = designs.stages.first { $0.feature == to }!
        let (p, g) = try await Phone.builder(building(from) { $0.operations = Digits.subtract(goal.operations, "1") })
        await p.play(g, 5)
        let card = try #require(g.screen.card)
        #expect(card.stages.map(\.feature) == [to])
        let opens = card.stages[0].opens.joined(separator: ", ")
        for text in [opens, card.spoken] {
            #expect(says(text, "new designs") == brings)
            for d in designs.designs { #expect(!says(text, d.name)) }
            #expect(!says(text, "\(designs.designs.filter { $0.from == to }.count) new"))
        }
        if to == "adder" { #expect(says(opens, "power suppl", "regulator")) }
        if to == "server" { #expect(says(opens, "Load balancing", "Error correction", "Hot-swap power", "Distributed computing")) }
    }
}

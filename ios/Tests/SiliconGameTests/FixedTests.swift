import Foundation
import Testing
@testable import SiliconGame

private let rich = String(repeating: "9", count: 60)
@MainActor private func told(_ g: Game) -> [String] { g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } } }

@MainActor @Suite(.timeLimit(.minutes(1))) struct FixedPrices {
    // Pins: every catalog with fixed prices in the app is the published one (content, distribution).
    // @spec CAT-DIST-007
    @Test func theAppShipsTheRulesWithFixedPricesAsPublished() throws {
        for (id, shipped) in zip(["networks.2", "awakening.1", "expansion.1", "infinite.1", "infinite.2", "infinite.3", "tree.1", "tree.2", "perks.1", "perks.2", "daily.1", "season.1", "season.2"], try Catalog.bundled().suffix(13)) {
            let published = try Data(contentsOf: repository.appendingPathComponent("engine/catalogs/\(id).json"))
            #expect(try digest(shipped) == digest(published), "\(id)")
            #expect(try digest(canonical(JSONDecoder().decode(NetworksCatalog.self, from: published))) == digest(published), "reading and writing \(id) changes nothing")
        }
        var newest = try JSONDecoder().decode(NetworksCatalog.self, from: #require(try Catalog.bundled().dropLast(7).last)); newest.minimumBuild = closer.minimumBuild
        #expect(newest == closer)
    }
    // Pins: a first Core costs 40 and a player starts with 100 Cycles (economy, Fixed prices).
    // @spec CLI-UI-137, CLI-UI-136
    @Test func aNewPlayerCanBuySeveralAtOnceFromTheStart() async throws {
        let p = Phone(online: false); p.offerNetworks(steady)
        let g = try await p.launch()
        #expect(g.screen.state.stateVersion == 6 && g.screen.state.cycles == "100" && g.screen.state.unlocks.isEmpty)
        #expect(g.screen.panel.batches == Batch.allCases)
        await p.play(g, 60); g.buy(.max)
        let row = try g.line(.core), most = try #require(try NetworksRules.quote(g.screen.state, { var m = TestEngine.Move(kind: "buy", item: "core", quotedCost: nil, ceiling: nil); m.count = "1"; return m }(), steady).most)
        #expect(row.count == most && Digits.atLeast(most, "2") && row.available)
        #expect(await g.tap(.take(.core, count: most, quoted: try #require(row.price).exact)) == .saved)
        #expect(g.screen.state.networks?.cores == Digits.sum("1", most))
        g.buy(.ten); #expect(try g.line(.core).count == "10")
    }
    // Pins: a stage multiplies speed and nothing else (economy, Fixed prices).
    // @spec CLI-UI-134, CLI-UI-136
    @Test(arguments: [("adder", "register"), ("supercomputer", "server"), ("computeGrid", "edgeNetwork"), ("neuralNetwork", "quantumComputer")]) func aStageLeavesEveryPriceAsItWas(_ stage: String, _ from: String) async throws {
        let goal = rungs(steady).first { $0.stage == stage && $0.number == 1 }!.operations, last = steady.stages.first { $0.feature == from }!.steps.count + 1
        let (p, g) = try await Phone.networker(networked(from, last, steady) { $0.operations = Digits.subtract(goal, "1"); $0.cycles = rich }, steady)
        let prices = { Dictionary(g.rows.map { ($0.item, $0.price?.exact) }, uniquingKeysWith: { a, _ in a }) }, before = prices(), rate = g.screen.panel.rate
        await p.play(g, 3, step: 1); try #require(g.screen.state.has(stage))
        #expect(before.count > 1); for (item, price) in before { #expect(prices()[item] == price, "\(item)") }
        #expect(Digits.atLeast(g.screen.panel.rate.exact, Digits.times(rate.exact, 9)), "ten times as fast: \(rate.exact) \(g.screen.panel.rate.exact)")
        let card = try #require(g.screen.card)
        #expect(card.kind == .stages && card.prices == "Prices stay the same.")
        for text in [card.text, card.spoken] { #expect(says(text, "Prices stay the same") && !says(text, "grew together"), "\(text)") }
    }
    // @spec CLI-UI-134
    @Test func underRuleFiveTheCardStillSaysThatPricesGrew() async throws {
        let goal = rungs(rising).first { $0.stage == "computeGrid" && $0.number == 1 }!.operations
        let (p, g) = try await Phone.networker(networked("edgeNetwork", rising.stages.first { $0.feature == "edgeNetwork" }!.steps.count + 1, rising) { $0.operations = Digits.subtract(goal, "1") }, rising)
        await p.play(g, 3, step: 1); let card = try #require(g.screen.card)
        #expect(says(card.prices, "grew together") && says(card.text, "grew together"))
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct MovingToFixedPrices {
    // Pins: parts grow more than twentyfold and Operations per second never fall (economy, What state 6 keeps).
    // @spec CLI-UI-135, CLI-UI-136
    @Test(arguments: [("server", 2), ("edgeNetwork", 1), ("neuralNetwork", 1)]) func theCardSaysWhatTheMoveBrought(_ stage: String, _ step: Int) async throws {
        let (p, g) = try await Phone.networker(networked(stage, step, rising) { $0.cycles = rich }, rising), before = g.screen.state, rate = g.screen.panel.rate
        p.offerNetworks(steady, from: ["networks.1"]); p.cloud.catalogs["networks.1"] = rising
        await p.connect(g)
        let s = g.screen.state; try #require(s.stateVersion == 6 && g.screen.status == .synced)
        #expect(s.priceLevel == "1" && Digits.atLeast(s.networks!.cores, Digits.times(before.networks!.cores, 20)) && Digits.atLeast(g.screen.panel.rate.exact, rate.exact))
        let card = try #require(g.screen.card)
        #expect(card.kind == .newRules)
        for text in [card.text, card.spoken] {
            #expect(says(text, "no longer raises prices", "more parts", "Nothing was taken away"), "\(text)")
            #expect(!says(text, "grew together") && !says(text, "Data Center comes next") && !says(text, "further") && !says(text, "Cycles"), "\(text)")
        }
        #expect(card.text.count < 260, "\(card.text.count): \(card.text)")
        #expect(told(g).isEmpty && p.contractProblems.isEmpty)
        g.closeCard(); await p.connect(g); #expect(g.screen.card == nil)
    }
    // @spec CLI-UI-135, CLI-UI-125
    @Test func aSaveOfRuleFourMovesInOneStep() async throws {
        let (p, g) = try await Phone.learner(learning("computer", 1) { $0.plan = .init(order: ["parallelism"], ceiling: "1000000") })
        p.offerNetworks(steady, from: ["machines.3"]); p.ships.insert(skills, at: 3); p.cloud.catalogs[skills.catalogId] = skills
        let now = try await p.launch(); await now.idle(); await p.connect(now); _ = g
        try #require(now.screen.state.stateVersion == 6)
        let card = try #require(now.screen.card)
        #expect(says(card.text, "no longer raises prices", "more parts") && !says(card.text, "plan"), "\(card.text)")
        #expect(now.screen.state.plan?.order == ["parallelism"])
    }
    // Pins: play on earlier rules is confirmed with them and moves afterwards (machine, long histories and skew).
    // @spec CLI-UI-136
    @Test func aPurchaseMadeOfflineSurvivesTheMoveOnAnotherDevice() async throws {
        let (p, g) = try await Phone.networker(networked("edgeNetwork", 1, rising) { $0.cycles = rich }, rising)
        p.offerNetworks(steady, from: ["networks.1"]); p.cloud.catalogs["networks.1"] = rising
        p.connection = .none; await p.play(g, 20); g.buy(.ten); #expect(try await g.take(.core) == .saved); await p.play(g, 10)
        let own = p.save.state.networks!.cores
        try p.cloud.moveElsewhere(p.save.id, to: steady); let factor = Int((Double(p.save.state.networks!.cores)! / Double(own)!).rounded())
        await p.connect(g)
        #expect(g.screen.state.stateVersion == 6 && g.screen.status == .synced && p.save.conflicts.isEmpty)
        #expect(g.screen.state.networks?.cores == Digits.times(Digits.sum(own, "10"), factor), "the ten grew with the others")
    }
}

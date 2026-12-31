import Foundation
import Testing
@testable import SiliconGame

/// The rules that are live before those with links.
private let live: SkillsCatalog = { var c = try! JSONDecoder().decode(SkillsCatalog.self, from: Data(contentsOf: repository.appendingPathComponent("engine/catalogs/machines.4.json"))); c.minimumBuild = skills.minimumBuild; return c }()
/// The same machine under rule 5, before anything of the new stages.
private func fifth(_ s: MachineState) -> MachineState {
    var n = MachineState.Networks(), to = s; n.cores = String(s.cores); n.memory = String(s.memory); n.supplies = String(s.supplies); n.tasks.auto = true
    n.designs = s.designs.map { .init(item: $0.item, bonuses: [$0.bonus]) }; to.stateVersion = 5; to.networks = n; to.designs = []
    return to
}
@MainActor private func told(_ g: Game) -> [String] { g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } } }
@MainActor private func mustUpdate(_ g: Game) -> Bool { g.screen.notices.contains { if case .updateRequired = $0 { true } else { false } } }

// The move to rule 5. FixedTests has the one to rule 6.
@MainActor @Suite(.enabled(if: !playsFixed), .timeLimit(.minutes(1))) struct RulesWithNetworks {
    // @spec CAT-DIST-007
    @Test func theAppShipsTheRulesWithNetworksAsPublished() throws {
        let published = try Data(contentsOf: repository.appendingPathComponent("engine/catalogs/networks.1.json"))
        #expect(try digest(Catalog.bundled()[5]) == digest(published))
        #expect(try digest(canonical(JSONDecoder().decode(NetworksCatalog.self, from: published))) == digest(published), "reading and writing it changes nothing")
    }
    // @spec CLI-PLAY-001, CLI-UI-124
    @Test func aFirstLaunchStartsOnTheRulesWithNetworks() async throws {
        let p = Phone(online: false); p.offerNetworks()
        let g = try await p.launch()
        #expect(g.screen.state.stateVersion == 5 && g.screen.state.cycles == "100" && g.screen.state.networks?.cores == "1")
        await p.play(g, 5); #expect(await g.tap(.take(.core, count: "1", quoted: "40")) == .saved)
        #expect(try await p.launch().screen.state.networks?.cores == "2")
    }
    /// A synced phone on the live rules, with a server that offers those with networks.
    private func older(_ state: MachineState, _ rules: SkillsCatalog = live, to c: NetworksCatalog = networks) async throws -> (Phone, Game) {
        let (p, g) = try await Phone.learner(state, rules)
        p.offerNetworks(c, from: [rules.catalogId]); p.ships = [foundation, machines, designs, rules, c]; p.cloud.catalogs[rules.catalogId] = rules
        return (p, try await p.launch())
    }
    // Pins: a state of rule 4 at its last step may have made more Operations than Data Center needs (economy, What state 5 keeps).
    // @spec CLI-UI-125, CLI-UI-131, CLI-UI-132
    @Test(arguments: [("dataCenter", 1, 1), ("computeGrid", 1, 3)]) func theCardOfTheMoveNamesTheStagesItReached(_ stage: String, _ step: Int, _ count: Int) async throws {
        let goal = rungs().first { $0.stage == stage && $0.number == step }!.operations, last = steps(live).last!
        let (p, g) = try await older(learning(last.stage, last.number, live) { $0.operations = goal; $0.plan = .init(order: ["parallelism"], ceiling: "1000000") }); await p.connect(g)
        try #require(g.screen.state.stateVersion == 5)
        let card = try #require(g.screen.card), names = ["dataCenter", "edgeNetwork", "computeGrid"].prefix(count), links: [HubSystem] = count > 1 ? [.jobs] : [], branches = count > 1 ? ["networking"] : []
        #expect(card.kind == .newRules); #expect(card.stages.map(\.feature) == Array(names))
        #expect((card.insights ?? 0) > 0 && says(card.text, "\(card.insights!) Insights"))
        for text in [card.text, card.spoken] { for name in names { #expect(says(text, Words.name(name))) }; #expect(!says(text, "plan")) }
        #expect(card.links == links && card.branches == branches && (card.away != nil) == (count > 2))
        #expect(says(card.text, "link")); if count > 2 { #expect(says(card.text, "6 hours")) }
        #expect(g.screen.state.plan?.order == ["parallelism"])
    }
    // @spec CLI-UI-125
    @Test func withoutANewStageTheCardSaysThatDataCenterComesNext() async throws {
        let (p, g) = try await older(learning("computer", 1, live)); await p.connect(g)
        try #require(g.screen.state.stateVersion == 5)
        let card = try #require(g.screen.card)
        #expect(card.kind == .newRules && card.stages.isEmpty && card.links.isEmpty && card.branches.isEmpty && card.away == nil)
        #expect(says(card.text, "Data Center") && !says(card.text, "plan") && !says(card.text, "0 Insights"))
        g.closeCard(); await p.connect(g); #expect(g.screen.card == nil)
    }
    // Pins: Twin machine, Quick studies and Autopilot give more under networks.1 (economy, Skills).
    // @spec CAT-MIG-031
    @Test func theCardOfTheMoveNamesTheSkillsThatBecameStronger() async throws {
        let own = { (s: inout MachineState) in s.insights = 60; s.skills = live.tree.flatMap { $0.places.flatMap { $0 } }.filter { ["dense", "twin"].contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }
        let (p, g) = try await older(learning("server", 1, live, own)); await p.connect(g)
        try #require(g.screen.state.stateVersion == 5)
        let card = try #require(g.screen.card)
        #expect(says(card.text, "Twin machine") && !says(card.text, "Dense layout") && !says(card.text, "Quick studies"), "\(card.text)")
        #expect(g.screen.state.skills.first { $0.item == "twin" }?.bonuses == [25_000])
    }
    // @spec CAT-MIG-029, CAT-MIG-031
    @Test(arguments: [false, true]) func aNewListWithNetworksIsSummedUp(_ elsewhere: Bool) async throws {
        let (p, g) = try await Phone.networker(networked("edgeNetwork") { $0.insights = 100; $0.skills = masters("lanes") })
        let next = reworked { c in
            c.catalogId = "networks.2"
            c.tasks.kinds.append(.init(item: "dreams", name: "Dream research", length: "short", pays: "cycles", insights: 1))
            c.challenges.append(.init(item: "secondThought", name: "The Second Thought", from: "neuralNetwork", operations: "9" + String(repeating: "0", count: 82), taskBps: 50))
            c.breakthroughs.append(.init(item: "dreaming", name: "Dreaming", from: "secondThought", effects: [.init(raises: "production", bonus: 10_000, grows: nil)]))
            let i = c.tree.firstIndex { $0.branch == "networking" }!; c.tree[i].places[0][0].effects[0].bonus = 40_000
        }
        p.offerNetworks(next, from: ["networks.1"]); p.cloud.catalogs["networks.1"] = networks
        if elsewhere { try p.cloud.moveElsewhere(p.save.id, to: next) }
        await p.connect(g)
        let text = try #require(told(g).first)
        #expect(told(g).count == 1 && g.screen.card == nil)
        #expect(says(text, "Dream research", "The Second Thought", "Dreaming", "More lanes", "nothing was taken"), "\(text)")
        #expect(!says(text, "Second job") && !says(text, "Weather"))
        #expect(g.screen.state.skills.first?.bonuses == [40_000, 3000])
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct NetworksOnScreen {
    /// The same row without what only rule 5 adds to it.
    private func plain(_ u: Upgrade) -> Upgrade { var u = u; u.owned = nil; u.count = nil; for i in u.needs.indices { u.needs[i].wanted = nil; u.needs[i].has = nil }; return u }
    private func plain(_ s: SectionPanel) -> SectionPanel { var s = s; s.rows = s.rows.map(plain); s.closed = s.closed.map(plain); s.built = s.built.map(plain); return s }
    // Pins: up to Supercomputer networks.1 keeps every price, rate and design (economy, What state 5 keeps).
    // @spec CLI-UI-124
    @Test(.enabled(if: !playsFixed), arguments: ["logicGate", "register", "adder", "processor", "computer", "workstation"]) func theMainScreenIsTheSameAsUnderTheEarlierRules(_ stage: String) async throws {
        let own = { (s: inout MachineState) in
            s.cores = 120; s.memory = 60; s.cycles = "123456789012" + (["computer", "workstation"].contains(stage) ? "000000000000" : ""); s.designs = built("copper")
            if stage != "logicGate" { s.upgrades = [bought("clock", 3)] }
            if stage == "workstation" { s.supplies = 40; s.upgrades += [bought("cooler", 2), bought("standby", 2)]; s.research = [studied("parallelism", 4)] }
        }
        let state = learning(stage, 1, live, own), (_, old) = try await Phone.learner(state, live), (p, new) = try await Phone.networker(fifth(state))
        for batch in ["logicGate", "register"].contains(stage) ? [Batch.one] : Batch.allCases {
            old.buy(batch); new.buy(batch)
            let a = old.screen.panel, b = new.screen.panel
            #expect(a.sections == b.sections.map(plain) && a.upgrades == b.upgrades.map(plain) && a.designs == b.designs.map(plain) && a.batches == b.batches, "\(batch)")
            #expect(a.rate == b.rate && a.circuit == b.circuit && a.overclock == b.overclock && a.away == b.away && a.projects == b.projects && a.plan == b.plan && a.skills == b.skills)
            #expect(a.progress == b.progress && a.stage == b.stage && a.nextStage == b.nextStage)
        }
        #expect(new.screen.panel.waiting == nil && new.screen.panel.labTime == nil && p.contractProblems == [])
    }
    // Pins: links open with Data Center (economy, Links).
    // @spec CLI-UI-127
    @Test func theSectionNetworkOpensWithDataCenter() async throws {
        let network = PartGroup(rawValue: "network"), (p, g) = try await Phone.networker(networked("supercomputer", 5))
        #expect(network != nil && g.screen.panel.sections.map(\.section) == [.compute, .memory, .power, .designs])
        #expect(!g.rows.contains { $0.item == .link } && !g.screen.panel.spoken.values.contains { says($0, "link") })
        await p.show(networked("dataCenter") { $0.cycles = String(repeating: "9", count: 60) }, g)
        #expect(g.screen.panel.sections.map(\.section) == [.compute, .memory, .power] + [network].compactMap { $0 } + [.designs])
        let row = try #require(g.screen.panel.sections.first { $0.section == network }?.rows.first), q = try NetworksRules.quote(g.screen.state, move("link", "1"))
        #expect(row.item == .link && row.price?.exact == q.price && row.owned?.exact == g.screen.state.networks?.links)
        let shares = try #require(q.present).shares
        #expect(g.screen.panel.sections.first { $0.section == network }?.share == shares.filter { ["link"].contains($0.item) }.reduce(0) { $0 + $1.bps } / 100)
    }
    // Pins: counts that no Int holds (client, Numbers).
    // @spec CLI-UI-126
    @Test(arguments: [Batch.one, .ten, .hundred, .max]) func countsAndPricesAreExact(_ batch: Batch) async throws {
        let many = "123456789012345678901234567", state = networked("neuralNetwork") { $0.networks!.cores = many; $0.networks!.links = "98765432109876543210987"; $0.cycles = String(repeating: "7", count: 85) }
        let (p, g) = try await Phone.networker(state); g.buy(batch)
        let row = try g.line(.core), most = try NetworksRules.quote(g.screen.state, move("core", "1")).most
        let count = batch == .max ? try #require(most) : batch.rawValue
        #expect(row.owned?.exact == many && row.count == count)
        #expect(row.price?.exact == (try NetworksRules.quote(g.screen.state, move("core", count))).price)
        #expect(await g.tap(.take(.core, count: count, quoted: try #require(row.price).exact)) == .saved)
        #expect(g.screen.state.networks?.cores == Digits.sum(many, count))
        await p.sync(g); let sent = try #require(p.decided.first)
        #expect(sent["levels"] as? String == count && sent["quotedCost"] as? String == row.price?.exact && p.contractProblems.isEmpty)
    }
    private func move(_ item: String, _ count: String) -> TestEngine.Move { var m = TestEngine.Move(kind: "buy", item: item, quotedCost: nil, ceiling: nil); m.count = count; return m }
    // @spec CLI-UI-126
    @Test func theNeedsOfADesignAreExact() async throws {
        let wanted = try #require(networks.designs.first { $0.item == "backbone" }?.needs.first).count
        let (_, g) = try await Phone.networker(networked("dataCenter") { $0.networks!.links = Digits.subtract(wanted, "1"); $0.networks!.designs = networks.designs.filter { $0.from != "dataCenter" }.prefix { $0.from != "edgeNetwork" }.map { d in .init(item: d.item, bonuses: d.effects.map(\.bonus)) } })
        let row = try #require(((g.designs?.rows ?? []) + (g.designs?.closed ?? [])).first { $0.item == Item("backbone") }), need = try #require(row.needs.first)
        #expect(need.item == .link && need.wanted?.exact == wanted && need.has?.exact == Digits.subtract(wanted, "1") && need.wanted?.short != need.has?.short, "one link is missing and the row shows it")
    }
    // Pins: Blade servers make cores and memory 4 times as strong, and 5 times under fixed prices (economy, Designs).
    // @spec CLI-UI-129
    @Test func aDesignWithTwoEffectsNamesBothInOneLine() async throws {
        let (_, g) = try await Phone.networker(networked("dataCenter") { $0.cycles = String(repeating: "9", count: 60) })
        let row = try #require(g.designs?.rows.first { $0.item == Item("blades") }), q = try NetworksRules.quote(g.screen.state, move("blades", "1"))
        for text in [row.about, row.brief] { #expect(says(text, "core", "memory", playsFixed ? "5" : "4") && text?.contains("\n") == false, "\(text ?? "nothing")") }
        let gain = Digits.subtract(try #require(q.after).rates.operationsMilli, try #require(q.present).rates.operationsMilli)
        #expect(row.change == Amount(milli: gain) && row.effect == nil)
    }
    // @spec CLI-UI-130
    @Test func skillsAndBreakthroughsForJobsAreSaidInWords() async throws {
        let (_, g) = try await Phone.networker(networked("quantumComputer", 2) { $0.networks!.challengesDone = ["firstThought"]; $0.networks!.challenge = nil; $0.insights = 200 }); g.openSkills(); await g.refresh()
        let words = ["secondJob": ["2 jobs", "at once"], "reputation": ["jobs", "pay"], "autoJobs": ["next job", "by itself"], "priority": ["jobs", "faster"]]
        for (item, want) in words { let about = try g.skill(item).about; for w in want { #expect(says(about, w), "\(item): \(about)") }; #expect(!says(about, "task") && !says(about, "slot")) }
        let row = try #require(g.screen.hub.breakthroughs.open.last)
        #expect(says(row.about, "jobs", "pay", "faster") && !says(row.about, "task"))
    }
    /// Plays into this step from just before it.
    private func reach(_ stage: String, from: String, _ step: Int) async throws -> (Phone, Game, Card) {
        let goal = rungs().first { $0.stage == stage && $0.number == 1 }!.operations, (p, g) = try await Phone.networker(networked(from, step) {
            // Steps in between are passed in the same second only by a very fast machine.
            if step == 1, stage == "edgeNetwork" { $0.networks!.links = "2" + String(repeating: "0", count: playsFixed ? 42 : 32) } else { $0.operations = Digits.subtract(goal, "1") }
        })
        await p.play(g, 3, step: 1)
        try #require(g.screen.state.has(stage))
        return (p, g, try #require(g.screen.card))
    }
    // Pins: Data Center opens links, its second step Networking, Edge Network jobs, Compute Grid 4 more hours and Quantum Computer the Challenge (economy, Stages).
    // @spec CLI-UI-132, CLI-UI-131
    @Test(arguments: [
        ("dataCenter", "supercomputer", 5, [], [], "link"), ("edgeNetwork", "dataCenter", 5, [.jobs], [], "jobs"), ("edgeNetwork", "dataCenter", 1, [.jobs], ["networking"], "Networking"),
        ("computeGrid", "edgeNetwork", 5, [], [], "6 hours"), ("quantumComputer", "computeGrid", 5, [.challenge], [], "The First Thought"), ("neuralNetwork", "quantumComputer", 5, [], [], "Neural Network")
    ] as [(String, String, Int, [HubSystem], [String], String)]) func theCardOfAStageNamesWhatOpened(_ stage: String, _ from: String, _ step: Int, _ links: [HubSystem], _ branches: [String], _ word: String) async throws {
        let (_, _, card) = try await reach(stage, from: from, min(step, networks.stages.first { $0.feature == from }!.steps.count + 1))
        #expect(card.kind == .stages && card.stages.map(\.feature) == [stage])
        #expect(card.links == links && card.branches == branches && (card.away != nil) == (stage == "computeGrid"))
        #expect(says(card.text, word) && says(card.spoken, word), "\(card.text)")
        if stage == "computeGrid" { #expect(says(card.away, "6 hours")) } else { #expect(!says(card.text, "hours")) }
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ReturningToJobs {
    private func leave(_ s: MachineState, _ seconds: Int) async throws -> (ReturnSummary, [NetworksRules.Effect]) {
        let (p, g) = try await Phone.networker(s)
        await g.enterBackground(); p.clock.advance(Double(seconds)); await g.enterForeground()
        return (try #require(g.screen.summary), try NetworksRules.run([event(seconds, away: true)], from: s).1)
    }
    // Pins: Weather pays Cycles and an Insight the first time, Proteins lab time (economy, Jobs).
    // @spec CLI-TIME-024
    @Test func theSummarySaysWhatJobsPaidTogether() async throws {
        var s = try after(networked("edgeNetwork", 1) { $0.insights = 100; $0.skills = masters("lanes", "secondJob"); $0.networks!.tasks.finished = [.init(item: "traffic", count: 1)] }, (0, job("proteins")), (0, job("weather")))
        for i in s.networks!.tasks.running.indices { s.networks!.tasks.running[i].done = Digits.subtract(s.networks!.tasks.running[i].size, "1") }
        let (summary, effects) = try await leave(s, 600), paid = effects.filter { $0.cyclesMilli != nil || $0.labSeconds != nil }
        let cycles = paid.reduce("0") { Digits.sum($0, $1.cyclesMilli ?? "0") }, lab = paid.reduce(0) { $0 + ($1.labSeconds ?? 0) }
        try #require(cycles != "0" && lab > 0)
        #expect(says(summary.jobs, "2 jobs", Amount(milli: cycles).short, span(lab), "lab time") && summary.jobs?.contains("\n") == false, "\(summary.jobs ?? "nothing")")
        #expect(says(summary.steps, "2 Insights") && !says(summary.jobs, "Insight"))
        #expect(summary.challenge == nil)
        #expect(try await leave(networked("edgeNetwork"), 600).0.jobs == nil)
    }
    // @spec CLI-TIME-025
    @Test func theSummaryNamesAFinishedChallenge() async throws {
        var s = networked("quantumComputer", 1); let goal = try #require(s.networks?.challenge?.goal); s.networks!.challenge!.done = Digits.subtract(goal, "1")
        let summary = try await leave(s, 600).0
        #expect(says(summary.challenge, "The First Thought", "Breakthrough", "choose"), "\(summary.challenge ?? "nothing")")
        #expect(try await leave(networked("quantumComputer", 1), 60).0.challenge == nil)
    }
}

@MainActor @Suite(.enabled(if: !playsFixed), .timeLimit(.minutes(1))) struct NetworksOnTwoDevices {
    // @spec CLI-SYNC-034
    @Test func everySyncNamesTheBuild() async throws {
        let p = Phone(); let g = try await p.launch(build: 77); await g.idle(); await p.play(g, 5)
        #expect(await g.tap(core) == .saved); await p.sync(g); await p.connect(g)
        let asked = p.cloud.requests("GET /v1/sync")
        #expect(!asked.isEmpty && asked.allSatisfy { $0.build == "77" }, "\(asked.map(\.build))")
    }
    /// A phone on the live rules with one decision that waits, while another device has moved the save.
    /// Where the first decision is when another device moves the save: still on this phone, sent into a dead connection, or on its way and confirmed afterwards.
    enum Way: CaseIterable { case waits, tried, arrives }
    private func behind(to c: NetworksCatalog = networks, known: Bool = true, way: Way = .waits, tap: @MainActor (Game) async throws -> TapOutcome) async throws -> (Phone, Game) {
        let (p, g) = try await Phone.learner(learning("computer", 1, live) { $0.cycles = String(repeating: "9", count: 24); $0.cores = 5000; $0.memory = 5000; $0.supplies = 5000 }, live)
        if known { p.offerNetworks(c, from: []); p.ships = [foundation, machines, designs, live, c]; p.cloud.catalogs[live.catalogId] = live }
        p.cloud.syncSeconds = way == .tried ? 0 : 15
        let now = known ? try await p.launch() : g; await now.idle(); await p.connect(now)
        p.connection = .none; await p.play(now, 20)
        #expect(try await tap(now) == .saved); if way == .tried { await p.sync(now) }; await p.play(now, 10)
        try p.cloud.moveElsewhere(p.save.id, to: c); p.cloud.forget()
        if way == .arrives { p.connection = .wifi; p.clock.advance(6); await now.idle(); try #require(p.cloud.uploadsSent.count == 1) }
        return (p, now)
    }
    private func ten(_ g: Game) async throws -> TapOutcome { g.buy(.ten); return try await g.take(.core) }
    /// A decision that was sent may be asked about once more, because the server could have it.
    // @spec CLI-SYNC-035
    @Test(arguments: Way.allCases) func aSaveThatNeedsANewerBuildKeepsItsPlay(_ way: Way) async throws {
        let (p, g) = try await behind(to: reworked { $0.minimumBuild = 900 }, known: false, way: way, tap: ten), kept = g.screen.state
        await p.connect(g)
        #expect(mustUpdate(g) && g.screen.state.stateVersion == 4 && g.screen.state.cores == kept.cores && Digits.atLeast(g.screen.state.operations, kept.operations))
        let sent = Set(p.cloud.uploadsSent.compactMap(\.key)).count; #expect(sent <= 1, "at most the one that was under way"); p.cloud.forget()
        await p.play(g, 30); #expect(try await ten(g) == .saved); await p.connect(g); await p.sync(g)
        #expect(p.cloud.uploadsSent.isEmpty && g.screen.state.cores == 5020, "play goes on, and nothing is sent")
        p.ships = [foundation, machines, designs, live, p.save.catalog]
        let updated = try await p.launch(build: 900); await updated.idle(); await p.sync(updated)
        #expect(updated.screen.state.networks?.cores == "5020" && updated.screen.status == .synced && !mustUpdate(updated), "\(updated.screen.state.networks?.cores ?? "-") \(updated.screen.status) \(updated.screen.notices) \(updated.screen.state.stateVersion) \(p.save.conflicts)")
        #expect(p.save.state.networks?.cores == "5020" && p.contractProblems.isEmpty)
    }
    // Pins: a rule 5 decision names its levels in text (server API, Decisions).
    // @spec CLI-SYNC-036
    @Test func aWaitingDecisionIsWrittenInTheFormOfTheNewRules() async throws {
        let (p, g) = try await behind(tap: ten); await p.connect(g)
        #expect(g.screen.state.networks?.cores == "5010" && g.screen.status == .synced && p.save.conflicts.isEmpty)
        let sent = try #require(p.cloud.uploadsSent.last)
        #expect(sent.body["catalogId"] as? String == networks.catalogId && sent.position == p.save.revision - 1)
        #expect(p.decided.count == 1 && p.decided[0]["levels"] as? String == "10" && p.contractProblems.isEmpty)
    }
    /// The first decision is confirmed on the moved save, and one made before that answer still waits.
    // @spec CLI-SYNC-036
    @Test func aDecisionMadeWhileAnotherIsConfirmedIsRewrittenToo() async throws {
        let (p, g) = try await behind(tap: ten)
        p.cloud.hold("POST /v1/replays"); p.connection = .wifi; p.clock.advance(6)
        try await until { p.cloud.uploadsSent.count == 1 }
        #expect(try await ten(g) == .saved && g.screen.state.stateVersion == 4)
        p.cloud.release("POST /v1/replays"); await g.idle(); await p.connect(g)
        #expect(g.screen.state.networks?.cores == "5020" && g.screen.status == .synced && p.save.conflicts.isEmpty)
        #expect(p.save.state.networks?.cores == "5020" && p.decided.map { "\($0["levels"]!)" } == ["10", "10"] && p.decided[1]["levels"] is String && p.contractProblems.isEmpty)
    }
    // Pins: a design that was built meanwhile cannot be built again (economy, Designs).
    // @spec CLI-SYNC-036
    @Test func aDecisionThatNoLongerFitsGoesUpInItsFirstForm() async throws {
        let (p, g) = try await behind(tap: { g in _ = try await ten(g); return try await g.take(Item("copper")) }), base = p.save.revision - 1
        p.cloud.saves[p.save.id]!.state.networks!.designs = [.init(item: "copper", bonuses: [20_000])]; p.cloud.saves[p.save.id]!.revision += 1
        await p.connect(g)
        let sent = try #require(p.cloud.uploadsSent.last)
        #expect(sent.body["catalogId"] as? String == live.catalogId && sent.position == base)
        #expect(p.decided.count == 2 && p.decided[0]["levels"] as? Int == 10 && p.decided[1]["item"] as? String == "copper" && p.contractProblems.isEmpty)
    }
    /// The first decision was confirmed on the moved save. The design that comes after it was built elsewhere, so the further save stays.
    // @spec CLI-SYNC-036, CLI-REV-019
    @Test func aLaterDecisionThatNoLongerFitsDoesNotStopTheSync() async throws {
        let (p, g) = try await behind(tap: ten)
        p.cloud.adjust = { $0.networks!.designs = [.init(item: "copper", bonuses: [20_000])] }
        p.cloud.hold("POST /v1/replays"); p.connection = .wifi; p.clock.advance(6)
        try await until { p.cloud.uploadsSent.count == 1 }
        #expect(try await g.take(Item("copper")) == .saved)
        p.cloud.release("POST /v1/replays"); await g.idle(); await p.connect(g); await p.sync(g)
        #expect(g.screen.state.networks?.cores == "5010" && g.screen.status == .synced && p.save.conflicts.isEmpty && p.contractProblems.isEmpty)
        #expect(try await ten(g) == .saved); await p.connect(g)
        #expect(p.save.state.networks?.cores == "5020" && g.screen.status == .synced)
    }
    // @spec CLI-SYNC-037
    @Test func aDecisionThatIsSentAgainKeepsItsBytes() async throws {
        let (p, g) = try await Phone.learner(learning("computer", 1, live) { $0.cycles = String(repeating: "9", count: 24) }, live)
        p.offerNetworks(from: []); p.ships = [foundation, machines, designs, live, networks]; p.cloud.catalogs[live.catalogId] = live
        let now = try await p.launch(); await now.idle(); _ = g; p.cloud.forget()
        p.cloud.answer("POST /v1/replays", .loseReply); #expect(try await ten(now) == .saved); await p.sync(now)
        try #require(p.cloud.uploadsSent.count == 1)
        try p.cloud.moveElsewhere(p.save.id, to: networks); await p.connect(now)
        let sent = p.cloud.uploadsSent
        #expect(sent.count >= 2 && sent[1].bytes == sent[0].bytes && sent[1].key == sent[0].key && sent[0].body["catalogId"] as? String == live.catalogId)
        #expect(now.screen.state.networks?.cores == p.save.state.networks?.cores && now.screen.status == .synced && p.contractProblems.isEmpty)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct PlansBeforeComputer {
    // Pins: before the stage for plans with several projects a plan holds one open project (ECO-PLAN-008).
    // @spec CLI-UI-044, CLI-LAB-013
    @Test(arguments: [("register", ["parallelism"]), ("processor", ["parallelism", "lithography"])]) func whatTheEditorProposesCanBeSaved(stage: String, open: [String]) async throws {
        let (_, g) = try await Phone.networker(networked(stage, 1, endless) { $0.skills = masters("labs"); $0.networks!.tasks.auto = false }, endless)
        let plan = try #require(g.screen.panel.plan), projects = g.screen.panel.projects
        #expect(projects.map(\.feature) == open && !plan.several && !plan.locked && plan.order.isEmpty)
        var draft = PlanDraft(plan, projects)
        #expect(draft.order == ["parallelism"], "the cheapest one")
        if open.count > 1 {
            // This is what the editor proposed before.
            #expect(await g.tap(.plan(order: open)) == .refused("This is not unlocked yet."))
            draft.choose(open[1])
        }
        #expect(await g.tap(draft.tap) == .saved && g.screen.state.plan?.order == [open.last!])
        #expect(try PlanDraft(#require(g.screen.panel.plan), projects) == draft, "it opens again as it was saved")
    }
    // @spec CLI-UI-023
    @Test func fromComputerOnItProposesEverythingOpen() async throws {
        let (_, g) = try await Phone.networker(networked("computer", 1, endless) { $0.skills = masters("labs") }, endless), draft = PlanDraft(g.screen.panel.plan, g.screen.panel.projects)
        #expect(draft.order == ["parallelism", "lithography", "lowPower"]); #expect(await g.tap(draft.tap) == .saved)
    }
}

// Pins: under infinite.2 only the skill opens research plans, and they can hold every project (economy, Research plans from the first stage).
@MainActor @Suite(.timeLimit(.minutes(1))) struct PlansFromTheFirstStage {
    // @spec CLI-UI-023, CLI-LAB-014, ECO-VER-053
    @Test(arguments: [("register", ["parallelism"]), ("processor", ["parallelism", "lithography"])]) func whoeverHasTheSkillPlansEverythingThatIsOpen(stage: String, open: [String]) async throws {
        let (_, g) = try await Phone.networker(networked(stage, 1, planning) { $0.skills = masters("labs"); $0.networks!.tasks.auto = false }, planning)
        let plan = try #require(g.screen.panel.plan), draft = PlanDraft(plan, g.screen.panel.projects)
        #expect(plan.several && !plan.locked && draft.order == open)
        #expect(await g.tap(draft.tap) == .saved && g.screen.state.plan == .init(order: open, ceiling: Move.unlimited(9)))
    }
    // @spec CLI-UI-119, ECO-PLAN-015
    @Test func withoutTheSkillThePlanStaysClosed() async throws {
        let (_, g) = try await Phone.networker(networked("processor", 1, planning), planning)
        #expect(g.screen.panel.plan?.locked == true && g.screen.panel.plan?.needs?.name == "Faster labs")
        #expect(await g.tap(.plan(order: ["parallelism", "lithography"])) == .refused("This is not unlocked yet."))
    }
    // @spec CLI-LAB-016, CLI-UI-028
    @Test func noStageSaysThatItOpensSuchPlans() {
        let told = { (c: NetworksCatalog) in c.stages.filter { Rulebook.networks(c).opens($0.feature).contains("Research plans with several projects") }.map(\.feature) }
        #expect(told(endless) == ["computer"] && told(planning) == [])
    }
    // @spec CAT-MIG-043
    @Test(arguments: [("processor", true, true), ("processor", false, false), ("computer", true, false)]) func theNoticeSaysWhatAPlanCanHoldNow(_ stage: String, _ learned: Bool, _ says: Bool) {
        let s = networked(stage, 1, endless) { if learned { $0.skills = masters("labs") } }, lines = Words.changes(from: .networks(endless), s, to: .networks(planning), s, factor: nil)
        #expect(lines == (says ? ["A research plan can hold several projects now."] : []) + ["Nothing was taken away."])
    }
    // @spec CAT-MIG-044
    @Test(arguments: [("processor", 1, "Server and Supercomputer need fewer Operations now."), ("server", 5, "Supercomputer needs fewer Operations now."), ("supercomputer", 5, nil)] as [(String, Int, String?)]) func theNoticeNamesStagesThatCameCloser(_ stage: String, _ step: Int, _ says: String?) {
        let s = networked(stage, step, planning), lines = Words.changes(from: .networks(planning), s, to: .networks(closer), s, factor: nil)
        #expect(lines == (says.map { [$0] } ?? []) + ["Nothing was taken away."])
    }
}

import Foundation
import Testing
@testable import SiliconGame

private let rich = String(repeating: "9", count: 60)
/// networks.1 with a second Challenge after the first and a fourth Breakthrough that it brings.
private let longer = reworked { c in
    c.challenges.append(.init(item: "secondThought", name: "The Second Thought", from: "neuralNetwork", operations: "9" + String(repeating: "0", count: 82), taskBps: 50))
    c.breakthroughs.append(.init(item: "dreaming", name: "Dreaming", from: "secondThought", effects: [.init(raises: "production", bonus: 10_000, grows: nil)]))
}
/// A machine whose first Challenge is done, with nothing chosen yet.
private func thinking(_ c: NetworksCatalog = networks, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked("quantumComputer", 2, c) { $0.networks!.challengesDone = ["firstThought"]; $0.networks!.challenge = nil; change(&$0) }
}
/// A machine whose Challenge is done to this share.
private func halfway(_ share: Double = 0.5, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    let goal = networks.challenges[0].operations + "000"
    // Links that finish it within a day, as a player's would.
    return networked("quantumComputer", 1) { $0.networks!.links = "1" + String(repeating: "0", count: playsFixed ? 54 : 40); $0.networks!.challenge = .init(item: "firstThought", goal: goal, done: Digits.times(String(goal.dropLast(3)), Int(share * 1000))); change(&$0) }
}
private func seconds(_ work: String, at rate: String) -> Int { Int((Double(work)! / Double(rate)!).rounded(.up)) }
/// Seconds that the last thing on offer takes, as the page of jobs would show it.
private func normally(_ s: MachineState) throws -> String { var calm = s; calm.boost = nil; calm.cooldownUntil = 0; return try #require(NetworksRules.quote(calm, .init(kind: "overclock", item: nil, quotedCost: nil, ceiling: nil)).present).rates.operationsMilli }

@MainActor @Suite(.timeLimit(.minutes(1))) struct TheTilesOfTheHub {
    // @spec CLI-HUB-002, CLI-HUB-003
    @Test(arguments: [("dataCenter", [true, true, true]), ("edgeNetwork", [false, true, true]), ("computeGrid", [false, true, true]), ("quantumComputer", [false, false, true])]) func everySystemKeepsItsPlaceAndSaysWhatOpensIt(_ stage: String, _ closed: [Bool]) async throws {
        let (_, g) = try await Phone.networker(networked(stage)), tiles = g.screen.hub.tiles
        #expect(tiles.map(\.system) == HubSystem.allCases)
        #expect(tiles.map(\.name) == ["Jobs", "Challenge", "Breakthroughs", "Automation", "Companions", "Outposts", "Universes", "Daily", "Season"])
        #expect(tiles.map(\.closed) == closed + [true, true, true, true, true, true], "no skill of automation is learned yet, and these rules have no companions, no outposts, no universes, no goals and no season")
        for (tile, opens) in zip(tiles, ["Edge Network", "Quantum Computer", "First Challenge", "Skills", "sync", "sync", "sync", "sync"]) where tile.closed {
            #expect(says(tile.line, opens) && tile.share == nil && !tile.ready, "\(tile)")
            #expect(says(tile.spoken, tile.name, opens))
        }
    }
    // Pins: the bar and with it the Hub belong to the app and are there for every save (client, The machine on screen).
    // @spec CLI-HUB-004, CLI-HUB-007
    @Test func olderRulesSayThatTheRestComesWithTheNextSync() async throws {
        let (p, g) = try await Phone.learner(learning("server") { $0.skills = knows("orders") }), tiles = g.screen.hub.tiles
        #expect(tiles.map(\.system) == HubSystem.allCases)
        for tile in tiles.prefix(3) { #expect(tile.closed && says(tile.line, "next sync"), "\(tile)") }
        #expect(tiles[3].line == "On" && !tiles[3].closed && tiles[4].closed && says(tiles[4].line, "next sync"))
        // The active rules need a newer app.
        p.cloud.catalogs[networks.catalogId] = reworked { $0.minimumBuild = 900 }
        p.cloud.bootstrap = ["active": p.cloud.reference(p.cloud.catalogs[networks.catalogId]!), "migratesFrom": ["machines.3"], "minimumBuild": 1]
        await p.connect(g)
        try #require(g.screen.notices.contains { if case .updateRequired = $0 { true } else { false } })
        for tile in g.screen.hub.tiles.prefix(3) { #expect(says(tile.line, "update") && !says(tile.line, "sync"), "\(tile)") }
        #expect(g.screen.hub.tiles.count == 9)
    }
    // Pins: without skills a second adds exactly what a job needs for its length (economy, Jobs).
    // @spec CLI-HUB-005
    @Test func theTileOfJobsShowsTheOneThatEndsFirst() async throws {
        let state = try after(networked("edgeNetwork", 1) { $0.skills = masters("lanes", "secondJob"); $0.insights = 100 }, (0, job("proteins")), (600, job("weather")), (900, waiting)), (p, g) = try await Phone.networker(state)
        var tile = try g.tile(.jobs)
        #expect(!tile.closed && !tile.ready && tile.line.contains(span(2700)))
        #expect(abs((tile.share ?? 0) - 0.25) < 0.01)
        await p.play(g, 60); tile = try g.tile(.jobs)
        #expect(tile.line.contains(span(2640)) && abs((tile.share ?? 0) - 960.0 / 3600) < 0.01)
    }
    // @spec CLI-HUB-006, CLI-JOB-010
    @Test(arguments: [false, true]) func theTileOfAChallengeCountsWithoutOverclock(_ boosted: Bool) async throws {
        let state = halfway { if boosted { $0.boost = .init(startId: "b", endTick: 9, cyclesBps: 20_000, opsBps: 30_000) } }, (_, g) = try await Phone.networker(state), tile = try g.tile(.challenge), now = g.screen.state
        let run = try #require(now.networks?.challenge), left = try seconds(Digits.subtract(run.goal, run.done), at: normally(now))
        #expect(!tile.closed && !tile.ready && abs((tile.share ?? 0) - 0.5) < 0.01 && tile.line.contains(span(left)))
        #expect(g.screen.hub.challenge.seconds == left && abs(g.screen.hub.challenge.share - 0.5) < 0.01)
        let (_, over) = try await Phone.networker(thinking()), done = try over.tile(.challenge)
        #expect(done.line == "Done" && done.share == nil && !done.closed)
    }
    // @spec CLI-HUB-006
    @Test func anotherChallengeKeepsTheTileFromSayingDone() async throws {
        let (_, g) = try await Phone.networker(thinking(longer), longer), tile = try g.tile(.challenge)
        #expect(tile.line != "Done" && says(tile.line, "Neural Network"), "the next one waits for its stage")
    }
    // @spec CLI-HUB-007
    @Test(arguments: [
        (["orders"], true, true, "On"), (["orders"], false, true, "Off"), (["orders", "autoclock"], false, true, "On"),
        (["lanes", "autoJobs"], true, true, "On"), (["lanes", "autoJobs"], false, false, "Off"), (["lanes"], true, true, nil)
    ] as [([String], Bool, Bool, String?)]) func theTileOfAutomationSaysOnOrOff(_ skills: [String], _ orders: Bool, _ auto: Bool, _ line: String?) async throws {
        let state = networked("edgeNetwork") { s in
            s.insights = 100; s.skills = everyNetworkSkill.filter { skills.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) }
            s.orders = .init(parts: false, upgrades: false, designs: orders); s.networks!.tasks.auto = auto
        }
        let (_, g) = try await Phone.networker(state), tile = try g.tile(.automation)
        #expect(tile.closed == (line == nil) && !tile.ready)
        if let line { #expect(tile.line == line) }
        #expect((g.screen.hub.automation.idle == nil) == (line != "Off"), "the page agrees with the tile")
        if line == "Off" { #expect(says(g.screen.hub.automation.idle, "nothing by itself")) }
        #expect((g.screen.hub.automation.closed == nil) == (line != nil), "a closed page says it once")
    }
    // @spec CLI-HUB-007, CLI-HUB-008
    @Test func theTileOfBreakthroughsCountsTheChosenOnes() async throws {
        let (p, g) = try await Phone.networker(thinking())
        var tile = try g.tile(.breakthroughs)
        #expect(tile.ready && !tile.closed && says(tile.line, "Choose one") && says(tile.spoken, "ready"))
        await p.show(try after(thinking(), (1, thought("stacked"))), g); tile = try g.tile(.breakthroughs)
        #expect(!tile.ready && tile.line == "1 of 3")
    }
    // @spec CLI-HUB-008
    @Test func onlyWhatWaitsForThePlayerIsReady() async throws {
        let (p, g) = try await Phone.networker(networked("edgeNetwork"))
        #expect(g.screen.hub.tiles.filter(\.ready).map(\.system) == [.jobs] && g.screen.hub.waiting == 1)
        #expect(try await g.startJob("weather") == .saved)
        #expect(g.screen.hub.waiting == 0, "the only slot works"); await p.sync(g)
        await p.show(networked("dataCenter"), g); #expect(g.screen.hub.waiting == 0)
        await p.show(thinking(), g); #expect(g.screen.hub.tiles.filter(\.ready).map(\.system) == [.jobs, .breakthroughs] && g.screen.hub.waiting == 2)
    }
    // @spec CLI-HUB-010
    @Test func thePageOfAClosedSystemSaysInOneSentenceWhatItDoes() async throws {
        let (p, g) = try await Phone.networker(networked("dataCenter"))
        let hub = g.screen.hub, texts = [(hub.jobs.closed, "Edge Network"), (hub.challenge.closed, "Quantum Computer"), (hub.breakthroughs.closed, "Challenge"), (hub.automation.closed, "skill")]
        for (text, opens) in texts { #expect(says(text, opens) && text?.filter { ".!?".contains($0) }.count == 1, "\(text ?? "nothing")") }
        await p.show(thinking { $0.insights = 200; $0.skills = masters("orders") }, g)
        let open = g.screen.hub
        #expect([open.jobs.closed, open.challenge.closed, open.breakthroughs.closed, open.automation.closed] == [nil, nil, nil, nil])
    }
    // @spec CLI-HUB-011
    @Test(arguments: [
        ("supercomputer", 5, "Data Center", "links", 5), ("dataCenter", 1, "Data Center II", "Networking", 4), ("dataCenter", 2, "Edge Network", "Jobs", 4),
        ("edgeNetwork", 5, "Compute Grid", nil, 3), ("computeGrid", 1, "Quantum Computer", "Challenge", 2), ("quantumComputer", 3, "Neural Network", nil, 1)
    ] as [(String, Int, String, String?, Int)]) func theCardNamesTheNextGoalAndWhatItBrings(_ stage: String, _ step: Int, _ name: String, _ brings: String?, _ left: Int) async throws {
        let (_, g) = try await Phone.networker(networked(stage, step)), goal = try #require(g.screen.hub.goal)
        #expect(goal.name == name)
        if let brings { #expect(says(goal.brings, brings)) } else {
            let speed = try #require(networks.stages.first { Words.name($0.feature) == name }).speed
            #expect(says(goal.brings, "\(speed)") && says(goal.brings, "production"), "\(goal.brings)")
        }
        #expect(goal.marks.filter { !$0 }.count == left && goal.marks.count >= networks.stages.count)
        #expect(goal.marks == goal.marks.sorted { $0 && !$1 }, "reached stages come first")
        #expect(goal.threshold?.exact == rungs().first { r in (r.number > 1 ? "\(Words.name(r.stage)) \(Words.roman(r.number))" : Words.name(r.stage)) == name }?.operations)
        #expect(says(goal.spoken, Words.aloud(name)))
    }
    // @spec CLI-HUB-011
    @Test func afterTheLastStageTheCardSaysThatEveryStageIsReached() async throws {
        let (_, g) = try await Phone.networker(networked("neuralNetwork", 2)), goal = try #require(g.screen.hub.goal)
        #expect(says(goal.name + goal.brings, "Every stage is reached") && goal.marks.allSatisfy { $0 } && goal.threshold == nil)
    }
    // Pins: a system of later rules, here called markets, that this app has never heard of (client, The Hub).
    // @spec CLI-HUB-013
    @Test func aSystemThatTheAppDoesNotKnowIsLeftOut() async throws {
        struct Later: Published {
            var base: NetworksCatalog, markets = ["energy"]
            var catalogId: String { base.catalogId }
            var minimumBuild: Int { base.minimumBuild }
            enum Key: String, CodingKey { case markets }
            init(_ base: NetworksCatalog) { self.base = base }
            init(from d: any Decoder) throws { base = try .init(from: d) }
            func encode(to e: any Encoder) throws { try base.encode(to: e); var c = e.container(keyedBy: Key.self); try c.encode(markets, forKey: .markets) }
        }
        let p = Phone(online: false); p.engine.ignores = ["markets"]; p.ships = [Later(networks)]
        let g = try await p.launch(), tiles = g.screen.hub.tiles
        try #require(g.screen.state.stateVersion == networks.ruleVersion)
        #expect(tiles.map(\.system) == HubSystem.allCases && tiles.allSatisfy { !$0.name.isEmpty && !$0.line.isEmpty })
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct TheKeyBesideLab {
    // @spec CLI-HUB-014
    @Test func itLeadsToWhatWaits() async throws {
        let (p, g) = try await Phone.networker(networked("dataCenter"))
        #expect(g.screen.panel.waiting == nil)
        await p.show(networked("edgeNetwork"), g)
        var key = try #require(g.screen.panel.waiting)
        #expect(key.system == .jobs && key.text == "Choose a job" && key.seconds == nil)
        #expect(try await g.startJob("weather") == .saved); await p.sync(g); await p.play(g, 60)
        key = try #require(g.screen.panel.waiting); let left = try #require(key.seconds)
        #expect(key.system == .jobs && (3538...3540).contains(left) && key.text.contains(span(left)))
    }
    // @spec CLI-HUB-014
    @Test func aBreakthroughComesFirstUntilItWasSeen() async throws {
        let (p, g) = try await Phone.networker(thinking())
        #expect(g.screen.panel.waiting.map { $0.text == "Breakthrough" && $0.system == .breakthroughs } == true)
        g.opened(.jobs); await g.refresh(); #expect(g.screen.panel.waiting?.system == .breakthroughs, "another page does not count")
        g.opened(.breakthroughs); await g.refresh()
        #expect(g.screen.panel.waiting?.text == "Choose a job", "a free slot costs no detour")
        #expect(try await g.startJob("weather") == .saved)
        #expect(g.screen.panel.waiting?.text == "Breakthrough", "nothing else waits")
        #expect(await g.tap(.breakthrough(Item("photonic"), offered: g.screen.hub.breakthroughs.open.map(\.item))) == .saved)
        #expect(g.screen.panel.waiting?.seconds != nil); await p.sync(g)
        // The choice stays seen when the app starts again.
        await p.show(thinking(), g); await g.enterBackground()
        #expect(try await p.launch().screen.panel.waiting?.text == "Choose a job")
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ThePageOfJobs {
    private func busy() throws -> MachineState { try after(networked("edgeNetwork") { $0.skills = masters("lanes", "secondJob", "reputation"); $0.insights = 100 }, (0, job("proteins")), (60, job("weather")), (30, waiting)) }
    // @spec CLI-JOB-001
    @Test func eachSlotShowsItsJobOrThatItIsFree() async throws {
        let (p, g) = try await Phone.networker(try after(networked("edgeNetwork") { $0.skills = masters("lanes", "secondJob"); $0.insights = 100 }, (0, job("proteins")), (90, waiting)))
        var slots = g.screen.hub.jobs.slots; try #require(slots.count == 2)
        #expect(slots.map(\.name) == ["Proteins", nil] && slots[0].seconds == 3 * 3600 - 90 && says(slots[0].pays, "of lab time"))
        #expect(slots[1].seconds == nil && slots[1].pays == nil && says(slots[1].spoken, "free"))
        await p.show(try busy(), g); slots = g.screen.hub.jobs.slots; try #require(slots.count == 2)
        #expect(slots.map(\.name) == ["Proteins", "Weather"], "in the order of their start")
        let pay = try #require(g.screen.state.networks?.tasks.running.last?.pay)
        #expect(slots[1].pays.map { !$0.isEmpty } == true && slots[1].pays?.contains(Amount(milli: String(Digits.times(pay, 10_000 + everyNetworkSkill.first { $0.item == "reputation" }!.effects[0].bonus).dropLast(4))).short) == true, "the pay with the skill that raises it")
        await p.show(networked("dataCenter"), g); #expect(g.screen.hub.jobs.slots.isEmpty && g.screen.hub.jobs.offers.isEmpty)
    }
    // Pins: the offers of a machine that has done nothing yet are the first kinds of each length (economy, Jobs).
    // @spec CLI-JOB-002, CLI-JOB-004
    @Test(arguments: [false, true]) func theThreeOffersComeFromTheEngine(_ full: Bool) async throws {
        let state = full ? try busy() : networked("edgeNetwork") { $0.skills = masters("lanes", "secondJob", "reputation"); $0.insights = 100 }, (_, g) = try await Phone.networker(state), offers = g.screen.hub.jobs.offers
        try #require(offers.count == 3)
        #expect(offers.map(\.item.rawValue) == (full ? ["traffic", "crash", "primes"] : ["weather", "proteins", "primes"]))
        for o in offers {
            let kind = try #require(networks.tasks.kinds.first { $0.item == o.item.rawValue }), q = try NetworksRules.quote(g.screen.state, job(kind.item))
            #expect(o.name == kind.name && o.seconds == q.seconds && o.pay == q.pay && o.insights == 1 && o.busy == full && q.reason == (full ? "slotBusy" : nil))
            #expect(says(o.pays, "of lab time") == (kind.pays == "labTime") && !o.pays.contains("-") && !o.pays.contains("−"))
            if kind.pays == "cycles" { #expect(o.pays.contains(Amount(milli: o.pay).short)) } else { #expect(o.pays.contains(span(Int(o.pay)! / 1000))) }
            #expect(says(o.spoken, kind.name, "1 Insight"))
        }
        if full { #expect(await g.tap(.startJob(Item("traffic"), pay: offers[0].pay)) != .saved && g.screen.state.networks?.tasks.running.count == 2) }
    }
    // @spec CLI-JOB-002, CLI-JOB-007
    @Test func aKindThatWasDoneBringsNoFurtherInsight() async throws {
        let (_, g) = try await Phone.networker(networked("edgeNetwork") { s in s.networks!.tasks.finished = ["weather", "traffic", "search"].map { .init(item: $0, count: $0 == "weather" ? 2 : 3) }; s.insights += 3 })
        #expect(try g.offer("weather").insights == nil && !says(g.offer("weather").spoken, "Insight"))
        let kinds = g.screen.hub.jobs.kinds
        #expect(kinds.map(\.item.rawValue) == networks.tasks.kinds.map(\.item) && kinds.map(\.name) == networks.tasks.kinds.map(\.name))
        #expect(kinds.map(\.done) == [2, 3, 3, 0, 0, 0, 0, 0, 0] && says(kinds[1].spoken, "Traffic", "3"))
    }
    // Pins: a job costs nothing (economy, Jobs).
    // @spec CLI-JOB-003
    @Test func oneTapStartsTheJobThatIsShown() async throws {
        let (p, g) = try await Phone.networker(networked("edgeNetwork")), offer = try g.offer("proteins"), cycles = g.screen.state.cycles
        #expect(try await g.startJob("proteins") == .saved)
        #expect(g.screen.state.cycles == cycles && g.screen.state.networks?.tasks.running.map(\.item) == ["proteins"] && g.screen.state.networks?.tasks.running.first?.pay == offer.pay)
        await p.sync(g)
        #expect(p.decided.count == 1 && p.decided.first?["kind"] as? String == "startTask" && p.decided.first?["item"] as? String == "proteins")
        #expect(p.contractProblems.isEmpty)
    }
    // @spec CLI-JOB-005
    @Test func anOfferThatGotWorseStartsNothing() async throws {
        let (p, g) = try await Phone.networker(networked("edgeNetwork")), pay = try g.offer("weather").pay
        #expect(await g.tap(.startJob(Item("weather"), pay: Digits.times(pay, 2))) != .saved, "the pay fell")
        #expect(await g.tap(.startJob(Item("traffic"), pay: pay)) != .saved, "not on offer")
        #expect(g.screen.state.networks?.tasks.running.isEmpty == true && g.screen.hub.jobs.offers.first?.item == Item("weather"))
        await p.sync(g); #expect(p.decided.isEmpty)
        #expect(await g.tap(.startJob(Item("weather"), pay: Digits.subtract(pay, "1"))) == .saved, "it only rose")
        let running = try #require(g.screen.state.networks?.tasks.running)
        #expect(running.map(\.item) == ["weather"] && Digits.atLeast(running[0].pay, pay))
        #expect(await g.tap(.startJob(Item("proteins"), pay: "1")) != .saved, "no slot is free")
    }
    // Pins: a second adds what the machine makes now without Overclock, and at least the size divided by the seconds (economy, Jobs).
    // @spec CLI-JOB-006
    @Test func theTimeLeftLeavesOutOverclock() async throws {
        // Bought after the start, a hundred times the parts make the job faster.
        var state = try after(networked("edgeNetwork"), (0, job("primes")), (100, waiting))
        state.networks!.cores += "00"; state.networks!.memory += "00"; state.networks!.supplies += "00"; state.networks!.links += "00"
        let run = state.networks!.tasks.running[0], calm = try after(state, (1, waiting)), work = Digits.subtract(calm.networks!.tasks.running[0].done, run.done)
        let left = seconds(Digits.subtract(run.size, run.done), at: work); try #require(left < 28_700 / 2 && left > 1)
        let (p, g) = try await Phone.networker(state)
        #expect(g.screen.hub.jobs.slots.first?.seconds == left)
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.hub.jobs.slots.first?.seconds == left, "Overclock ends soon")
        await p.play(g, 9, step: 9)
        #expect(try #require(g.screen.hub.jobs.slots.first?.seconds) < left - 9)
    }
    // @spec CLI-JOB-008
    @Test func aFinishedJobIsNamedOnce() async throws {
        let (p, g) = try await Phone.networker(try after(networked("edgeNetwork"), (0, job("weather")), (3590, waiting))), pay = try #require(g.screen.state.networks?.tasks.running.first?.pay)
        #expect(g.jobsTold.isEmpty)
        await p.play(g, 20)
        #expect(g.jobsTold.count == 1 && says(g.jobsTold.first, "Weather", Amount(milli: pay).short))
        await p.play(g, 30)
        #expect(p.voice.said.filter { says($0, "Weather") }.count == 1 && g.screen.card == nil)
    }
    // @spec CLI-JOB-009
    @Test func aFurtherSlotMovesNoOffer() async throws {
        let (p, g) = try await Phone.networker(networked("edgeNetwork") { $0.insights = 100; $0.skills = masters("lanes") }), offers = g.screen.hub.jobs.offers
        #expect(g.screen.hub.jobs.slots.count == 1)
        await p.show(networked("edgeNetwork") { $0.insights = 100; $0.skills = masters("lanes", "secondJob", "autoJobs") }, g)
        #expect(g.screen.hub.jobs.slots.count == 2 && g.screen.hub.jobs.offers.map(\.item) == offers.map(\.item) && g.screen.hub.jobs.offers.count == 3)
        #expect(g.screen.hub.automation.nextJob == true)
    }
    // @spec CLI-JOB-017
    @Test func severalJobsShareOneMessage() async throws {
        let ends = try after(networked("edgeNetwork") { $0.skills = masters("lanes", "secondJob"); $0.insights = 100; $0.networks!.tasks.finished = [.init(item: "proteins", count: 1)] }, (0, job("weather")), (0, job("crash"))), slow = ends.networks!.tasks.running.max { $0.seconds < $1.seconds }!
        var state = ends; for i in state.networks!.tasks.running.indices { let r = state.networks!.tasks.running[i]; state.networks!.tasks.running[i].done = Digits.subtract(r.size, "1") }
        let (p, g) = try await Phone.networker(state); try #require(slow.seconds == 10_800)
        let pay = ends.networks!.tasks.running.reduce("0") { Digits.sum($0, $1.pay) }
        await p.play(g, 5)
        #expect(g.jobsTold.count == 1 && says(g.jobsTold.first, "2 jobs", Amount(milli: pay).short), "\(g.jobsTold)")
    }
    // @spec CLI-JOB-017
    @Test func aJobThatEndsUnderACardIsToldAfterIt() async throws {
        let next = rungs().first { $0.stage == "computeGrid" }!, start = try after(networked("edgeNetwork", 5) { $0.operations = Digits.subtract(next.operations, "1") }, (0, job("weather")))
        var state = start; state.networks!.tasks.running[0].done = Digits.subtract(state.networks!.tasks.running[0].size, "1")
        let (p, g) = try await Phone.networker(state)
        await p.play(g, 3, step: 1)
        try #require(g.screen.card?.stages.map(\.feature) == ["computeGrid"])
        #expect(g.jobsTold.isEmpty, "the card and the zoom come first")
        g.closeCard(); if let stage = MachineStage(rawValue: "computeGrid") { await g.pictured(stage) }; await p.play(g, 1)
        #expect(g.jobsTold.count == 1 && says(g.jobsTold.first, "Weather"))
    }
    // @spec CLI-JOB-018
    @Test func freshKeysTakeNoTouchForHalfASecond() {
        let keys = FreshKeys(since: 100)
        #expect(!keys.accepts(touch: 99.9) && !keys.accepts(touch: 100) && !keys.accepts(touch: 100.49))
        #expect(keys.accepts(touch: 100.5) && keys.accepts(touch: 200))
    }
    // @spec CLI-JOB-019
    @Test func labTimeThatWaitsIsShown() async throws {
        var state = try after(networked("edgeNetwork"), (0, job("proteins"))); state.networks!.tasks.running[0].done = Digits.subtract(state.networks!.tasks.running[0].size, "1")
        let (p, g) = try await Phone.networker(state); #expect(g.screen.panel.labTime == nil)
        await p.play(g, 5)
        let seconds = try #require(g.screen.state.networks?.tasks.labSeconds); try #require(seconds == 8640)
        #expect(g.screen.panel.labTime?.contains(span(seconds)) == true && says(g.screen.panel.labTime, "lab time", "next project"))
        #expect(says(g.jobsTold.first, "Proteins", "kept"))
        // With a project at work the time is used at once and nothing is kept.
        await p.show(networked("edgeNetwork") { $0.networks!.tasks.labSeconds = 0 }, g); #expect(g.screen.panel.labTime == nil)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ChallengesAndBreakthroughs {
    // @spec CLI-JOB-010, CLI-JOB-011
    @Test func thePageOfAChallengeSaysHowFarItIsAndWhereItLeads() async throws {
        let (p, g) = try await Phone.networker(halfway(0.25)); var page = g.screen.hub.challenge
        #expect(page.name == "The First Thought" && !page.done && abs(page.share - 0.25) < 0.01)
        #expect(page.faster.count == 2 && page.faster.contains { says($0, "job") } && page.faster.contains { says($0, "Overclock") })
        #expect(page.leads.map(\.rawValue) == ["photonic", "stacked", "errorFree"])
        await p.show(thinking(), g); page = g.screen.hub.challenge
        #expect(page.done && page.name == "The First Thought" && page.seconds == nil && page.closed == nil)
        await p.show(networked("dataCenter"), g); #expect(g.screen.hub.challenge.name == "The First Thought" && g.screen.hub.challenge.closed != nil)
    }
    /// Everything that a proposal changes, from the engine.
    private func differences(_ s: MachineState, _ item: String) throws -> [Change.Value: [String]] {
        let q = try NetworksRules.quote(s, thought(item)), a = try #require(q.present), b = try #require(q.after)
        func raw(_ v: Change.Value, _ o: NetworksRules.Quote.Output) -> String {
            switch v {
            case .operations: o.rates.operationsMilli
            case .cycles: o.rates.cyclesMilli
            case .away: o.away.rates.operationsMilli
            case .awaySeconds: String(o.away.seconds)
            case .overclock: String(o.overclock.opsBps)
            case .overclockSeconds: String(o.overclock.seconds)
            case .partPrices: String(o.partPrices)
            case .researchTime: String(o.researchTime)
            case .taskSlots: String(o.tasks.slots)
            case .taskPay: String(o.tasks.pay)
            case .taskWork: String(o.tasks.work)
            }
        }
        return Dictionary(uniqueKeysWithValues: Change.Value.allCases.map { ($0, [raw($0, a), raw($0, b)]) }.filter { $0.1[0] != $0.1[1] })
    }
    // @spec CLI-JOB-012
    @Test func anOpenChoiceShowsWhatEachOneChanges() async throws {
        let (_, g) = try await Phone.networker(thinking()), page = g.screen.hub.breakthroughs
        #expect(page.open.map(\.item.rawValue) == ["photonic", "stacked", "errorFree"] && page.chosen.isEmpty)
        for row in page.open {
            let want = try differences(g.screen.state, row.item.rawValue); try #require(!want.isEmpty)
            #expect(Dictionary(uniqueKeysWithValues: row.changes.map { ($0.value, [$0.before, $0.after]) }) == want, "\(row.name)")
            #expect(!row.about.isEmpty && row.changes.allSatisfy { !$0.was.isEmpty && !$0.now.isEmpty })
        }
        #expect(page.open.last.map { Set($0.changes.map(\.value)) } == [.taskPay, .taskWork])
    }
    // Pins: the last question of networks.1 and of rules with a further Challenge (client, The Hub).
    // @spec CLI-JOB-013
    @Test(arguments: [false, true]) func chooseAsksOnceAndSaysWhenTheOthersComeBack(_ further: Bool) async throws {
        let c = further ? longer : networks, (p, g) = try await Phone.networker(thinking(c), c), row = try #require(g.screen.hub.breakthroughs.open.first)
        #expect(says(row.question, "for good", further ? "next Challenge" : "later update") && !says(row.question, further ? "later update" : "next Challenge"))
        #expect(await g.tap(.breakthrough(row.item, offered: g.screen.hub.breakthroughs.open.map(\.item))) == .saved)
        #expect(g.screen.state.networks?.breakthroughs == [.init(item: "photonic", bonuses: c.breakthroughs[0].effects.map(\.bonus))])
        await p.sync(g)
        #expect(p.decided.count == 1 && p.decided.first?["kind"] as? String == "chooseBreakthrough" && p.decided.first?["item"] as? String == "photonic")
    }
    // @spec CLI-JOB-014
    @Test func anOfferThatChangedMeanwhileChoosesNothing() async throws {
        let (p, g) = try await Phone.networker(thinking(longer), longer), offered = g.screen.hub.breakthroughs.open.map(\.item)
        await p.show(try after(thinking(longer) { $0.networks!.challengesDone.append("secondThought") }, longer, (1, thought("stacked"))), g)
        try #require(g.screen.hub.breakthroughs.open.map(\.item.rawValue) == ["photonic", "errorFree", "dreaming"])
        #expect(await g.tap(.breakthrough(Item("photonic"), offered: offered)) != .saved)
        #expect(g.screen.state.networks?.breakthroughs.map(\.item) == ["stacked"]); await p.sync(g); #expect(p.decided.isEmpty)
    }
    // @spec CLI-JOB-015
    @Test func withoutAChoiceThePageShowsWhatBringsTheNext() async throws {
        let (p, g) = try await Phone.networker(halfway()); var page = g.screen.hub.breakthroughs
        #expect(page.open.isEmpty && page.chosen.isEmpty && page.others.count == 3 && page.others.allSatisfy { says($0.next, "The First Thought") && $0.question == nil && $0.changes.isEmpty })
        await p.show(try after(thinking(), (1, thought("stacked"))), g); page = g.screen.hub.breakthroughs
        #expect(page.open.isEmpty && page.chosen.map(\.item.rawValue) == ["stacked"] && !page.chosen[0].about.isEmpty)
        #expect(page.others.map(\.item.rawValue) == ["photonic", "errorFree"] && page.others.allSatisfy { says($0.next, "later update") })
        let (_, far) = try await Phone.networker(try after(thinking(longer), longer, (1, thought("stacked"))), longer)
        #expect(far.screen.hub.breakthroughs.others.map(\.item.rawValue) == ["photonic", "errorFree", "dreaming"] && far.screen.hub.breakthroughs.others.allSatisfy { says($0.next, "The Second Thought") })
    }
    // @spec CLI-JOB-016
    @Test func aFinishedChallengeIsNamedOnce() async throws {
        var state = halfway(); state.networks!.challenge!.done = Digits.subtract(state.networks!.challenge!.goal, "1")
        let (p, g) = try await Phone.networker(state); #expect(g.challengesTold.isEmpty)
        await p.play(g, 5)
        #expect(g.challengesTold.count == 1 && says(g.challengesTold.first, "The First Thought", "Breakthrough"))
        await p.play(g, 20)
        #expect(p.voice.said.filter { says($0, "The First Thought") }.count == 1)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ThePageOfAutomation {
    private let all = ["orders", "autoclock", "lanes", "autoJobs"]
    private func own(_ skills: [String], _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
        networked("edgeNetwork") { s in s.insights = 100; s.skills = everyNetworkSkill.filter { skills.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) }; change(&s) }
    }
    // Pins: the page takes the place of the editor in Skills for every save (client, The skill tree).
    // @spec CLI-AUTO-001
    @Test func theSettingsStandOnThisPageAlone() async throws {
        let (_, g) = try await Phone.networker(own(all)); g.openSkills(); await g.refresh()
        for item in ["orders", "autoclock", "autoJobs"] { #expect(try g.skill(item).leads == .automation, "\(item)") }
        for item in ["lanes", "dense", "tuning"] { #expect(try g.skill(item).leads == nil, "\(item)") }
        let (_, old) = try await Phone.learner(learning("server") { $0.skills = knows("orders") }); old.openSkills(); await old.refresh()
        #expect(try old.skill("orders").leads == .automation && old.skill("autoclock").leads == nil)
        #expect(old.screen.hub.automation.orders == OrderSettings())
    }
    // @spec CLI-AUTO-002, CLI-AUTO-003, CLI-AUTO-004
    @Test func everySkillBringsItsSetting() async throws {
        let (p, g) = try await Phone.networker(own(all) { $0.orders = .init(parts: false, upgrades: true, designs: false, reserveBps: 2500); $0.networks!.tasks.auto = false }); var page = g.screen.hub.automation
        #expect(page.orders == .init(parts: false, upgrades: true, designs: false, reserveBps: 2500) && page.nextJob == false && OrdersPanel.reserves == [0, 1000, 2500, 5000, 7500])
        #expect(page.rows.map(\.kind) == [.orders, .nextJob, .overclock] && page.rows.allSatisfy { $0.needs == nil } && page.closed == nil)
        #expect(says(page.rows.last?.line, span(7200)))
        await p.show(own(all + ["rhythm"]), g); page = g.screen.hub.automation
        #expect(says(page.rows.last?.line, "hour") && page.rows.last?.line.contains(span(7200)) == false, "the shortest interval counts")
    }
    // @spec CLI-AUTO-005
    @Test func aRowWithoutItsSkillLeadsToIt() async throws {
        let (p, g) = try await Phone.networker(own([])), rows = g.screen.hub.automation.rows
        #expect(rows.map(\.kind) == [.orders, .nextJob, .overclock])
        #expect(rows.map(\.needs) == [.init(item: Item("orders"), name: "Automatic orders"), .init(item: Item("autoJobs"), name: "Automatic jobs"), .init(item: Item("autoclock"), name: "Automatic Overclock")])
        for row in rows { #expect(says(row.line, row.needs?.name ?? "?")) }
        #expect(g.screen.hub.automation.orders == nil && g.screen.hub.automation.nextJob == nil)
        await p.show(own(["orders"]), g)
        #expect(g.screen.hub.automation.rows.map { $0.needs == nil } == [true, false, false])
    }
    // @spec CLI-AUTO-006
    @Test func everyTapIsOneDecisionWithTheOthersUnchanged() async throws {
        let start = OrderSettings(parts: true, upgrades: false, designs: true, reserveBps: 1000), (p, g) = try await Phone.networker(own(all) { $0.orders = start })
        var want = start
        for change in [OrderChange.parts(false), .upgrades(true), .designs(false), .reserve(7500)] {
            p.cloud.forget()
            switch change { case .parts(let on): want.parts = on; case .upgrades(let on): want.upgrades = on; case .designs(let on): want.designs = on; case .reserve(let bps): want.reserveBps = bps }
            #expect(await g.tap(.orders(change)) == .saved)
            #expect(g.screen.state.orders == want && g.screen.hub.automation.orders == want)
            await p.sync(g)
            #expect(p.decided.count == 1 && p.decided[0]["kind"] as? String == "setOrders" && decode(OrderSettings.self, p.decided[0]["orders"]!) == want)
        }
        p.cloud.forget(); #expect(await g.tap(.nextJob(false)) == .saved); await p.sync(g)
        #expect(p.decided.count == 1 && p.decided[0]["kind"] as? String == "setAutoTasks" && p.decided[0]["on"] as? Bool == false)
        #expect(g.screen.hub.automation.nextJob == false && g.screen.state.networks?.tasks.auto == false && p.contractProblems.isEmpty)
    }
    // @spec CLI-AUTO-006
    @Test func aSettingWithoutItsSkillIsNotRecorded() async throws {
        let (p, g) = try await Phone.networker(own([]))
        #expect(await g.tap(.orders(.parts(false))) != .saved); #expect(await g.tap(.nextJob(false)) != .saved)
        await p.sync(g); #expect(p.decided.isEmpty && g.screen.state.orders == OrderSettings())
    }
    // @spec CLI-AUTO-007
    @Test func aTapThatCannotBeSavedShowsTheSavedValue() async throws {
        let (p, g) = try await Phone.networker(own(all)), before = g.screen.hub.automation; try #require(before.orders != nil)
        p.beforeCommit = { throw DiskFull() }
        #expect(await g.tap(.orders(.parts(false))) == .notSaved); #expect(await g.tap(.nextJob(false)) == .notSaved)
        #expect(g.screen.hub.automation == before)
        p.beforeCommit = nil; #expect(await g.tap(.orders(.parts(false))) == .saved && g.screen.hub.automation.orders?.parts == false)
    }
    // @spec CLI-AUTO-008
    @Test func quickTapsBuildOnEachOther() async throws {
        let (p, g) = try await Phone.networker(own(all)), changes = [OrderChange.parts(false), .upgrades(false), .parts(true), .reserve(0), .designs(false)]
        let taps = changes.map { change in Task { @MainActor in await g.tap(.orders(change)) } }
        for tap in taps { #expect(await tap.value == .saved) }
        #expect(g.screen.state.orders == .init(parts: true, upgrades: false, designs: false, reserveBps: 0))
        await p.sync(g)
        #expect(p.decided.map { decode(OrderSettings.self, $0["orders"]!) } == [.init(parts: false), .init(parts: false, upgrades: false), .init(upgrades: false), .init(upgrades: false, reserveBps: 0), .init(upgrades: false, designs: false, reserveBps: 0)])
    }
    // Pins: orders act once an hour of an absence (economy, Automation while away).
    // @spec CLI-AUTO-009
    @Test(arguments: [false, true]) func anAbsenceUsesTheLastSavedSettings(_ on: Bool) async throws {
        let (p, g) = try await Phone.networker(own(["orders"]) { $0.cycles = rich; $0.orders = .init(parts: !on, upgrades: false, designs: false, reserveBps: 0) })
        #expect(await g.tap(.orders(.parts(on))) == .saved); await p.sync(g)
        let cores = g.screen.state.networks?.cores; try #require(cores != nil)
        await g.enterBackground(); p.clock.advance(3700); await g.enterForeground()
        #expect((g.screen.state.networks?.cores != cores) == on)
    }
    // @spec CLI-AUTO-010
    @Test func aSaveThatChangesBelowThePageShowsItsSettings() async throws {
        let (p, g) = try await Phone.networker(own(all)); try #require(g.screen.hub.automation.nextJob == true)
        let other = OrderSettings(parts: false, upgrades: false, designs: true, reserveBps: 7500)
        await p.show(own(all) { $0.orders = other; $0.networks!.tasks.auto = false }, g)
        #expect(g.screen.hub.automation.orders == other && g.screen.hub.automation.nextJob == false && p.decided.isEmpty)
        await p.show(own([]), g); #expect(g.screen.hub.automation.orders == nil && g.screen.hub.automation.nextJob == nil && p.decided.isEmpty)
    }
}

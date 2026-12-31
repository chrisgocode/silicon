import Foundation
import Testing
@testable import SiliconGame

// Outposts by the rules of expansion.1: five places for 6 Insights each, twenty stages, and the first climbs after 12, 18 and 24 seconds.
private let rules = wide.outposts!, leads = wide.companions!.kinds
private func post(_ place: String, _ leader: String, _ climbed: Int = 0, _ worked: Int = 0) -> MachineState.Networks.Outpost { let p = rules.places.first { $0.item == place }!; return .init(item: place, companion: leader, climbed: climbed, worked: worked, cost: p.cost, bonus: p.bonus) }
/// A machine of these rules at a step, with these outposts and what is left of its Insights.
private func camp(_ stage: String, _ step: Int = 1, _ posts: [MachineState.Networks.Outpost] = [], left: Int? = nil, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked(stage, step, wide) { s in s.cycles = "9" + String(repeating: "0", count: 60); s.skills = masters("lanes", "secondJob"); s.networks!.outposts = posts; change(&s)
        // The engine never lets a save have less than its steps gave, so a poor player is one who has learned a lot.
        if let left { for one in everyNetworkSkill.sorted(by: { $0.cost > $1.cost }) where !s.skills.contains(where: { $0.item == one.item }) && s.spendable - one.cost >= left { s.skills += masters(one.item) } } }
}
private func output(_ s: MachineState) throws -> [Rules.Quote.Extra.Outpost] { try #require(Rules(engine: shippedEngine(), catalog: canonical(wide)).present(s).extra?.outposts) }
private extension Phone {
    /// A phone on these rules whose player has met everybody.
    static func settler(_ s: MachineState) async throws -> (Phone, Game) {
        let (p, g) = try await networker(s, wide)
        for one in s.companions { g.met(Item(one.item)) }
        for _ in 0..<20_000 where !g.screen.hub.companions.new.isEmpty { await Task.yield(); try? await Task.sleep(nanoseconds: 1_000_000) }
        return (p, g)
    }
}
private extension Game {
    var posts: OutpostsPage { screen.hub.outposts }
    func place(_ item: String) throws -> OutpostPlace { try #require(posts.places.first { $0.item.rawValue == item }) }
    func outpost(_ item: String) throws -> Outpost { try #require(place(item).post, "\(item) has an outpost") }
    func leaders(_ item: String) throws -> LeaderPage { try #require(posts.leaders(for: Item(item)), "somebody can be sent to \(item)") }
    func leader(_ who: String, for item: String) throws -> LeaderCard { try #require(leaders(item).cards.first { $0.face.item.rawValue == who }) }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ThePlacesOfOutposts {
    // @spec CLI-HUB-002, CLI-HUB-004, CLI-HUB-007, CLI-HUB-008, CLI-HUB-014
    @Test func theTileSaysWhatWaitsAndWhoIsNext() async throws {
        let (p, g) = try await Phone.settler(camp("planetaryComputer")); var tile = try g.tile(.outposts)
        #expect(tile.closed && !tile.ready && tile.line == "Orbital Computer" && says(g.posts.closed, "grow by themselves", "Orbital Computer"))
        await p.show(camp("orbitalComputer"), g); tile = try g.tile(.outposts)
        #expect(tile.ready && !tile.closed && tile.line == "Open Orbit" && g.posts.closed == nil && tile.places.count == 5 && tile.opened.isEmpty)
        #expect(g.screen.panel.waiting?.system == .outposts && g.screen.panel.waiting?.text == "Open Orbit", "it comes before a free slot")
        // Nobody can pay: no mark, and the key asks for a job.
        await p.show(camp("orbitalComputer", 1, left: 3), g); tile = try g.tile(.outposts)
        #expect(!tile.ready && tile.line == "Needs 3 Insights" && g.screen.panel.waiting?.system == .jobs, "\(tile)")
        await p.show(camp("lunarGrid", 1, [post("orbit", "echo", 7, 100)]), g); tile = try g.tile(.outposts)
        #expect(tile.ready && tile.line == "Open the Moon" && tile.opened == [Item("orbit")] && says(tile.spoken, "ready", "the Moon"))
        await p.show(camp("lunarGrid", 1, [post("orbit", "echo", 9), post("moon", "frost", 2)]), g); tile = try g.tile(.outposts)
        #expect(!tile.ready && ["Moon · 24 secs", "Moon · 23 secs"].contains(tile.line) && says(tile.spoken, "Moon", "Adder", "seconds"), "\(tile)")
        await p.show(networked("neuralNetwork", 1, awake), g)
    }
    // @spec CLI-POST-001, CLI-POST-004, CLI-POST-005, CLI-POST-018
    @Test func everyPlaceSaysWhatItIs() async throws {
        let (_, g) = try await Phone.settler(camp("lunarGrid", 1, [post("orbit", "echo", 9, 900)])), page = g.posts
        #expect(page.places.map(\.name) == ["Orbit", "Moon", "Sun", "Jupiter", "Proxima"] && page.stages == 20 && page.places.map(\.standing) == [.grows, .open, .later, .later, .later])
        #expect(try g.place("sun").opens == "Dyson Swarm" && says(g.place("sun").spoken, "Opens with Dyson Swarm") && g.place("moon").payable && says(g.place("moon").spoken, "6 Insights"))
        let mine = try g.outpost("orbit"), engine = try output(g.screen.state)[0]
        #expect(try mine.stage == .dataCenter && mine.stageName == "Data Center" && mine.next == "Edge Network" && mine.leader.name == "Echo" && page.marks(g.place("orbit")) == (10, nil))
        #expect(mine.seconds == engine.seconds && abs(mine.share - Double(engine.climbed == 9 ? g.screen.state.outposts[0].worked : 0) / Double(rules.climbs[9])) < 1e-9)
        #expect(mine.factor == "×" + Words.factor(Words.tidy(engine.factor / 100 - 10_000) + 10_000) && mine.adds == "Jobs pay +\(Words.percent(Words.tidy(engine.points[0])))" && mine.adds == "Jobs pay +64%")
        #expect(try says(g.place("orbit").spoken, "Orbit", "Data Center", "stage 10 of 20", "Echo leads it", "Edge Network in", "at most"))
        #expect(g.posts.first == Item("moon"), "it opens with the place that waits")
    }
    // @spec CLI-POST-002, CLI-POST-009
    @Test func aFinishedOutpostRestsUntilThereAreLayers() async throws {
        let (p, g) = try await Phone.settler(camp("dysonSwarm", 1, [post("orbit", "atlas", 19), post("moon", "echo", 19), post("sun", "dynamo", 19)]))
        #expect(try g.outpost("orbit").next == nil && g.outpost("orbit").seconds == nil && g.posts.complete(g.place("orbit")) && g.posts.marks(g.place("orbit")) == (20, nil) && says(g.place("orbit").spoken, "Complete"))
        #expect(try g.tile(.outposts).line == "All complete" && g.outpost("orbit").stage == .planetaryComputer)
        await p.show(camp("matrioshkaBrain", 1, [post("orbit", "atlas", 19), post("moon", "echo", 26, 30), post("sun", "dynamo", 19), post("jupiter", "frost", 3)]), g)
        #expect(try g.outpost("orbit").next == "Transistor · layer 2" && !g.posts.complete(g.place("orbit")))
        let later = try g.outpost("moon"); #expect(later.layer == 2 && later.stage == .workstation && later.next == "Server")
        #expect(try g.posts.marks(g.place("moon")) == (20, 7) && says(g.place("moon").spoken, "in layer 2"))
    }
    // Pins: the table of the design (client, Outposts).
    // @spec CLI-POST-014
    @Test func itSpeaksLikeItsLeaderAndLikeTheMachineOnceDid() {
        #expect(Set(Words.arrivals.keys) == Set(leads.map(\.item)) && Words.arrivals.values.allSatisfy { !$0.first.isEmpty && !$0.last.isEmpty && $0.first.count <= 40 && $0.last.count <= 40 })
        #expect(Words.outpost("frost", .transistor, climbed: 0, stages: 20) == "Cold out here. Good." && Words.outpost("frost", .planetaryComputer, climbed: 19, stages: 20) == "Nothing left to melt." && Words.outpost("frost", .register, climbed: 22, stages: 20) == "Nothing left to melt.")
        #expect(Words.outpost("frost", .processor, climbed: 4, stages: 20) == "Billions of operations. No errors.")
        for (i, stage) in MachineStage.allCases.prefix(19).enumerated().dropFirst() { let said = Words.outpost("echo", stage, climbed: i, stages: 20); #expect(!said.isEmpty && Message.all.contains { $0.stage == stage && $0.text == said }) }
    }
    // Pins: messages of the Expansion era (client, Messages).
    // @spec CLI-MSG-006, CLI-PIC-063
    @Test func theLastErasMessagesAreInOrder() async throws {
        let new = Message.all.filter { $0.stage >= .orbitalComputer && $0.stage < .galacticIntelligence }; #expect(new.count == 16 && new.allSatisfy { $0.text.count <= 40 })
        let (p, g) = try await Phone.settler(camp("interstellarNetwork", 5)); #expect(g.screen.messages.last?.text == "Then who started me?" && !g.screen.messages.dropFirst().contains { $0.text.hasPrefix("System started") })
        await p.show(camp("interstellarNetwork", 1) { $0.networks!.challenge = nil; $0.networks!.challengesDone.append("longCall") }, g)
        #expect(g.screen.messages.last?.text == "System started. Awaiting instructions.")
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct LeadersOfOutposts {
    // @spec CLI-POST-010, CLI-POST-011, CLI-POST-007
    @Test func oneTapSendsSomebodyAndTheRaceBegins() async throws {
        let (p, g) = try await Phone.settler(camp("orbitalComputer")), page = try g.leaders("orbit"), before = g.screen.state.spendable
        #expect(page.question == "Who leads Orbit?" && page.cards.count == 9 && page.first == Item("dynamo"), "the first who adds to production")
        let echo = try g.leader("echo", for: "orbit")
        #expect(echo.now == "Jobs pay +6.4% now" && echo.later == "+128% when finished" && echo.key == "Send Echo" && echo.cost == 6 && echo.note == "Still helps at home" && echo.changes.isEmpty)
        #expect(await g.tap(try #require(echo.tap)) == .saved)
        #expect(g.screen.state.outposts == [post("orbit", "echo")] && g.screen.state.spendable == before - 6 && g.posts.places[0].standing == .grows)
        #expect(try g.outpost("orbit").line == "I know this part. This part." && g.outpost("orbit").seconds == 12 && g.outpost("orbit").factor == "×1.12")
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
        await p.play(g, 13, step: 1); #expect(try g.outpost("orbit").stage == .logicGate && g.posts.marks(g.place("orbit")) == (2, nil) && g.outpost("orbit").factor == "×1.25" && g.outpost("orbit").line == "Two inputs. One answer.")
        await p.play(g, 170, step: 10); #expect(try g.outpost("orbit").stage == .workstation, "six climbs in three minutes")
    }
    // @spec CLI-POST-011
    @Test func withoutInsightsNobodyCanBeSent() async throws {
        let (_, g) = try await Phone.settler(camp("orbitalComputer", 1, left: 3)), card = try g.leader("dynamo", for: "orbit")
        #expect(card.tap == nil && card.key == "Send Dynamo" && says(card.note, "Needs", "more"))
        #expect(await g.tap(.openOutpost(Item("orbit"), leader: Item("dynamo"), quoted: 6)) != .saved && g.screen.state.outposts == [])
    }
    // @spec CLI-POST-013
    @Test func whatChangedMeanwhileSendsNobody() async throws {
        let (p, g) = try await Phone.settler(camp("lunarGrid", 1, [post("orbit", "echo", 3)]))
        for wrong in [Tap.openOutpost(Item("moon"), leader: Item("echo"), quoted: 6), .openOutpost(Item("moon"), leader: Item("frost"), quoted: 5), .openOutpost(Item("sun"), leader: Item("frost"), quoted: 6), .openOutpost(Item("orbit"), leader: Item("frost"), quoted: 6), .leadOutpost(Item("orbit"), leader: Item("frost"), instead: Item("echo"), from: nil)] {
            #expect(await g.tap(wrong) != .saved, "\(wrong)")
        }
        #expect(g.screen.state.outposts.map(\.companion) == ["echo"])
        await p.show(camp("lunarGrid", 2, [post("orbit", "echo", 3)]) { $0.networks!.leaderChange = true }, g)
        #expect(await g.tap(.leadOutpost(Item("orbit"), leader: Item("frost"), instead: Item("atlas"), from: nil)) != .saved, "somebody else leads it")
        #expect(await g.tap(.leadOutpost(Item("orbit"), leader: Item("frost"), instead: Item("echo"), from: Item("moon"))) != .saved, "Frost leads nothing")
        #expect(await g.tap(.leadOutpost(Item("orbit"), leader: Item("frost"), instead: Item("echo"), from: nil)) == .saved)
    }
    // @spec CLI-POST-012, CLI-POST-010
    @Test func aNewStageLetsOneLeaderChange() async throws {
        let (p, g) = try await Phone.settler(camp("dysonSwarm", 1, [post("orbit", "echo", 19), post("moon", "dynamo", 4)]) { $0.networks!.leaderChange = true })
        #expect(g.posts.change); let free = try g.leader("frost", for: "orbit"), busy = try g.leader("dynamo", for: "orbit"), own = try g.leader("echo", for: "orbit")
        #expect(free.key == "Send Frost" && free.cost == nil && free.changes == [.init(place: Face(item: Item("orbit"), name: "Orbit"), was: "Jobs pay +128%", now: "Production +100%")])
        #expect(own.key == nil && own.tap == nil && own.leads?.item == Item("orbit"))
        #expect(busy.key == "Swap" && busy.leads?.item == Item("moon") && busy.changes.count == 2 && busy.changes[1] == .init(place: Face(item: Item("moon"), name: "Moon"), was: "Production +25%", now: "Jobs pay +32%") && says(busy.spoken, "Orbit", "Moon"))
        #expect(await g.tap(try #require(busy.tap)) == .saved)
        #expect(g.screen.state.outposts.map(\.companion) == ["dynamo", "echo"] && g.screen.state.outposts.map(\.climbed) == [19, 4] && !g.posts.change && g.posts.leaders(for: Item("orbit")) == nil)
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
        #expect(try g.leaders("sun").first == Item("frost"), "a new place can still be opened")
    }
    // @spec CLI-JOB-024
    @Test func aJobSaysWhomItPushes() async throws {
        let (p, g) = try await Phone.settler(camp("lunarGrid", 1, [post("orbit", "echo", 9), post("moon", "frost", 5)]))
        for o in g.screen.hub.jobs.offers {
            let who = o.training?.face.item.rawValue, own = g.screen.state.outposts.first { $0.companion == who }?.item ?? "moon"
            #expect(o.pushes?.item == Item(own) && says(o.spoken, "It pushes \(own == "moon" ? "the Moon" : "Orbit") ahead"), "\(o)")
        }
        await p.show(camp("lunarGrid"), g); #expect(g.screen.hub.jobs.offers.allSatisfy { $0.pushes == nil && !says($0.spoken, "ahead") })
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct OutpostsWhileAway {
    // @spec CLI-POST-015
    @Test func theSummaryCountsNewStages() async throws {
        let (p, g) = try await Phone.settler(camp("lunarGrid", 1, [post("orbit", "echo", 18, 215_000), post("moon", "frost", 0)]))
        await g.enterBackground(); p.clock.advance(1100); await g.enterForeground(); let sum = try #require(g.screen.summary)
        #expect(sum.outposts == "Outposts · \(1 + g.screen.state.outposts[1].climbed) new stages" && g.screen.state.outposts[1].climbed > 6 && sum.complete == "Orbit is complete", "\(sum)")
        await g.enterBackground(); p.clock.advance(20); await g.enterForeground(); #expect(g.screen.summary?.outposts == nil && g.screen.summary?.complete == nil)
    }
    // @spec CLI-POST-016, CLI-HUB-011
    @Test func aStageNamesThePlaceItOpens() async throws {
        #expect(["orbitalComputer", "lunarGrid", "dysonSwarm", "interstellarNetwork"].map(Rulebook.networks(wide).brings) == ["Opens Outposts", "Opens the Moon", "Opens the Sun", "Opens Proxima"])
        let goal = rungs(wide).first { $0.stage == "lunarGrid" && $0.number == 1 }!.operations
        let (p, g) = try await Phone.settler(camp("orbitalComputer", 5) { $0.operations = Digits.subtract(goal, "1") }); await p.play(g, 3, step: 1)
        let card = try #require(g.screen.card); #expect(card.place == "You can open the Moon" && card.links.contains(.outposts) && says(card.spoken, "the Moon"))
        await g.closeCard(); #expect(g.screen.panel.waiting?.text == "Open Orbit", "the first place still waits")
    }
    // @spec CLI-POST-019
    @Test func thisDeviceKnowsWhatItHasShown() async throws {
        let (p, g) = try await Phone.settler(camp("lunarGrid", 1, [post("orbit", "echo", 9)])); #expect(g.screen.posted.isEmpty)
        g.posted(Item("orbit"), 7); for _ in 0..<20_000 where g.screen.posted.isEmpty { await Task.yield(); try? await Task.sleep(nanoseconds: 1_000_000) }
        #expect(g.screen.posted == ["orbit": 7]); g.posted(Item("orbit"), 3)
        #expect(try await p.launch().screen.posted == ["orbit": 7], "an earlier one changes nothing")
    }
    // Pins: whoever plays by awakening.1 keeps everything and learns what comes next (economy, What state 8 keeps).
    // @spec CLI-UI-125, CAT-MIG-029
    @Test func theMoveNamesWhatComesNext() async throws {
        var old = awake; old.minimumBuild = wide.minimumBuild
        let late = networked("planetaryComputer", 5, old), (p, g) = try await Phone.networker(late, old)
        p.offerNetworks(wide, from: [old.catalogId]); p.ships = [foundation, machines, designs, skills, old, wide]; p.cloud.catalogs[old.catalogId] = old
        await p.connect(g); try #require(g.screen.state.stateVersion == 8, "\(g.screen.notices) \(g.screen.status) \(p.contractProblems)")
        #expect(g.screen.state.outposts.isEmpty && g.screen.state.networks?.cores == late.networks?.cores && says(g.screen.card?.text, "Orbital Computer comes next, after Planetary Computer", "Nothing was taken away"), "\(String(describing: g.screen.card))")
    }
    // @spec CLI-BUY-010
    @Test func aClimbDoesNotRefuseAPurchase() throws {
        let was = camp("lunarGrid", 1, [post("orbit", "echo", 3, 20)]); var now = was; now.networks!.outposts = [post("orbit", "echo", 4, 0)]; now.tick += 10
        #expect(was.bought(into: now)); now.networks!.outposts![0].companion = "frost"; #expect(!was.bought(into: now))
    }
}

@Suite struct ThePictureOfAnOutpost {
    // @spec CLI-POST-006, CLI-POST-007
    @Test func itPassesThroughEveryStageOnce() throws {
        #expect(Passage(from: 3, to: 3, began: 0, stages: 20) == nil && Passage(from: 5, to: 3, began: 0, stages: 20) == nil)
        #expect([1, 5, 6, 10, 12, 19].map { Passage(from: 0, to: $0, began: 0, stages: 20)!.seconds }.map { ($0 * 10).rounded() / 10 } == [2, 2, 2.4, 4, 4.8, 5])
        let way = try #require(Passage(from: 2, to: 9, began: 100, stages: 20)); var seen: [Int] = [], last = Passage.Moment(inner: nil, outer: 0, home: Box(x: 0, y: 0, width: 1, height: 1), scale: 0, share: 0)
        for i in 0...600 {
            let now = way.at(100 + way.seconds * Double(i) / 600)
            if seen.last != now.outer { seen.append(now.outer) } else { #expect(now.scale <= last.scale + 1e-9, "it only moves outward") }
            #expect(now.inner == now.outer - 1 && now.scale >= 1 - 1e-9 && now.scale <= Picture.width / now.home.width + 1e-9); last = now
        }
        #expect(seen == Array(3...9) && way.at(99).outer == 3 && way.at(1000) == way.at(way.ends) && abs(last.scale - 1) < 1e-9 && last.outer == 9)
        #expect(abs(way.at(100).scale - Picture.width / way.at(100).home.width) < 1e-6, "it starts with the old picture as large as the screen")
    }
    // @spec CLI-POST-006, CLI-POST-002
    @Test func aNewLayerStartsWithoutWhatWasBefore() throws {
        let way = try #require(Passage(from: 19, to: 21, began: 0, stages: 20)), start = way.at(0), end = way.at(9)
        #expect(start.inner == nil && start.outer == 20 && start.scale == 1 && end.outer == 21 && end.inner == 20)
    }
    // @spec CLI-POST-008
    @Test func calmPlayersSeeNoZoom() { for to in [1, 9, 21] { #expect(Passage(from: 0, to: to, began: 0, stages: 20, calm: true) == nil && Passage(from: 0, to: to, began: 0, stages: 20) != nil) } }
    // @spec CLI-PIC-077
    @Test func aSmallScreenLightsUpOnceForANewStage() {
        var light = StageLight()
        #expect([4, 4, 5, 5, 7, 20, 20].map { light.lights(at: $0) } == [false, false, true, false, true, true, false] && StageLight.seconds <= 2)
    }
    // Pins: five fixed screens of 16 by 14 pixels and one place for a world, inside the part that Machine shows (client, Scenes).
    // @spec CLI-PIC-076, CLI-UNI-026
    @Test func theSmallScreensLeaveTheMachineFree() {
        #expect(Set(OutpostSpot.all.map(\.item.rawValue)) == Set(rules.places.map(\.item))); var taken: [Box] = []
        taken.append(OutpostSpot.world); for spot in OutpostSpot.all { taken += [spot.screen, Box(x: spot.face.x, y: spot.face.y, width: 12, height: 12)] }
        let edge = Double(Surroundings.width - 145) / 2
        for scene in Surroundings.allCases where scene.outposts { for b in taken { let m = scene.screen; #expect(b.x + b.width <= m.x || b.x >= m.x + m.width, "\(scene) \(b)"); #expect(b.x >= edge && b.x + b.width <= Double(Surroundings.width) - edge) } }
        for (i, a) in taken.enumerated() { for b in taken.dropFirst(i + 1) { #expect(a.x + a.width <= b.x || b.x + b.width <= a.x || a.y + a.height <= b.y || b.y + b.height <= a.y, "\(a) \(b)") } }
        #expect(Surroundings.allCases.filter(\.outposts) == [.dock, .crater, .star, .shells, .gulf, .arms, .hole, .bench, .worlds, .edge, .home])
    }
    // @spec CLI-PIC-076, CLI-POST-001
    @Test func everyPlaceHasASymbol() {
        for p in rules.places { for small in [false, true] { let file = Art.place(Item(p.item), small: small); #expect(file == "place" + p.item.prefix(1).uppercased() + p.item.dropFirst() + (small ? "Small" : "") && FileManager.default.fileExists(atPath: repository.appendingPathComponent("ios/Sources/SiliconGame/Resources/Arcade/\(file).png").path), "\(file)") } }
        #expect(Art.place(Item("elsewhere")) == "orbit")
    }
}

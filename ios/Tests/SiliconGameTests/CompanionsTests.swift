import Foundation
import Testing
@testable import SiliconGame

// Companions by the rules of awakening.1: twenty lessons for the first level, and 10% more of a companion's points with each one.
private let kinds = awake.companions!.kinds, pairs = awake.companions!.pairs
private let everyone = kinds.map(\.item)
private func rich(_ s: inout MachineState) { s.cycles = "9" + String(repeating: "0", count: 110); s.insights = 900 }
/// A machine of these rules at a step, with these lessons and two slots.
private func home(_ stage: String, _ step: Int = 1, _ lessons: [String: Int] = [:], _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked(stage, step, awake) { s in
        s.insights = 900; s.skills = masters("lanes", "secondJob"); s.networks!.companions = s.networks!.companions!.map { .init(item: $0.item, lessons: lessons[$0.item] ?? 0) }
        change(&s)
    }
}
/// All but five Insights are in skills. A machine never holds less than its steps have paid, so there have to be many skills.
private func poor(_ s: inout MachineState) {
    s.skills = awake.tree.flatMap { $0.places.map { $0[0] } }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) }
    s.insights = s.skills.reduce(5) { $0 + $1.cost }
}
private func quote(_ s: MachineState, _ kind: String, _ item: String, companion: String? = nil) throws -> NetworksRules.Quote { try NetworksRules.quote(s, .init(kind: kind, item: item, quotedCost: nil, ceiling: nil, companion: companion), awake) }
private func held(_ item: String) -> MachineState.Learned { let r = pairs.flatMap(\.results).first { $0.item == item }!; return .init(item: r.item, cost: r.cost, bonuses: r.effects.map(\.bonus)) }
private extension Phone {
    /// A phone on these rules whose player has met everybody but these.
    static func friend(_ s: MachineState, unmet: [String] = [], _ c: NetworksCatalog = awake) async throws -> (Phone, Game) {
        let (p, g) = try await networker(s, c)
        for one in s.companions where !unmet.contains(one.item) { await g.meet(one.item) }
        g.lastCompanion = nil
        return (p, g)
    }
}
private extension Game {
    func meet(_ item: String) async { met(Item(item)); for _ in 0..<200 where screen.hub.companions.new.contains(Item(item)) { await Task.yield(); try? await Task.sleep(nanoseconds: 1_000_000) } }
    var page: CompanionsPage { screen.hub.companions }
    func card(_ item: String) throws -> CompanionCard { try #require(page.cards.first { $0.face.item == Item(item) }, "\(item) has a card") }
    func result(_ item: String, on mate: String) throws -> PairResult { try #require(card(mate).results.first { $0.item == Item(item) }, "\(mate) offers \(item)") }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct TheTileOfCompanions {
    // @spec CLI-HUB-002, CLI-HUB-003, CLI-HUB-007
    @Test func itKeepsItsPlaceAndSaysWhoComesNext() async throws {
        let (p, g) = try await Phone.friend(home("neuralNetwork"))
        #expect(g.screen.hub.tiles.map(\.system) == [.jobs, .challenge, .breakthroughs, .automation, .companions])
        var tile = try g.tile(.companions)
        #expect(tile.closed && !tile.ready && says(tile.line, "Artificial Intelligence") && tile.faces.isEmpty)
        #expect(says(g.page.closed, "first one", "Artificial Intelligence"))
        await p.show(home("generalIntelligence", 2) { $0.networks!.pairs = [held("hotStart")] }, g); for one in ["dynamo", "frost", "pulse"] { await g.meet(one) }
        tile = try g.tile(.companions)
        #expect(tile.faces == ["dynamo", "frost", "pulse"].map { Item($0) } && tile.next == Item("hunch") && tile.line == "Next in 1 step" && !tile.closed)
        #expect(says(tile.spoken, "Dynamo", "Frost", "Pulse", "1 step") && !says(tile.spoken, "Hunch"))
        await p.show(home("planetaryComputer"), g); #expect(try g.tile(.companions).faces.count == 9 && g.tile(.companions).next == nil)
    }
    // Pins: a pair's result costs 6 Insights (economy, Pairs).
    // @spec CLI-HUB-008, CLI-HUB-014, CLI-MATE-004
    @Test func somebodyNewComesFirstAndThenAPair() async throws {
        let (p, g) = try await Phone.friend(home("generalIntelligence", 2), unmet: ["frost", "pulse"])
        #expect(try g.tile(.companions).ready && says(g.tile(.companions).line, "Meet Frost") && g.screen.panel.waiting?.system == .companions && g.screen.panel.waiting?.text == "Meet Frost")
        #expect(g.page.new == [Item("frost"), Item("pulse")] && g.page.first(after: Item("dynamo")) == Item("frost"))
        await g.meet("frost"); #expect(g.screen.panel.waiting?.text == "Meet Pulse")
        await g.meet("pulse"); #expect(try g.tile(.companions).ready && says(g.tile(.companions).line, "Pulse", "Frost"))
        #expect(g.screen.panel.waiting?.system == .jobs, "a free slot comes before a pair")
        // Both slots busy: the pair is what waits.
        let busy = try after(home("generalIntelligence", 2), awake, (0, job("weather")), (0, job("proteins"))); await p.show(busy, g)
        #expect(g.screen.panel.waiting?.system == .companions && says(g.screen.panel.waiting?.text, "Pulse", "Frost"))
        await p.show(home("generalIntelligence", 2) { poor(&$0) }, g)
        #expect(try !g.tile(.companions).ready, "a result that cannot be paid does not wait")
        // The same phone has met them, also after a restart.
        #expect(try await p.launch().page.new.isEmpty)
    }
    // Pins: it trains whoever has the fewest lessons (economy, Lessons).
    // @spec CLI-HUB-005, CLI-HUB-014
    @Test func theOwnJobOfChorusFillsNoSlot() async throws {
        let (p, g) = try await Phone.friend(home("superintelligence", 2, ["dynamo": 9, "frost": 3, "pulse": 9, "hunch": 9, "chorus": 9])); await p.play(g, 20)
        let own = try #require(g.screen.hub.jobs.slots.first { $0.own })
        #expect(own.trains?.name == "Frost" && own.item == Item("harmony") && g.screen.hub.jobs.slots.filter { $0.item == nil }.count == 2)
        #expect(try g.tile(.jobs).line == "Choose one" && g.tile(.jobs).ready && g.tile(.jobs).share == nil)
        #expect(!g.screen.hub.jobs.offers.contains { $0.item == Item("harmony") } && !g.screen.hub.jobs.kinds.contains { $0.item == Item("harmony") })
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ThePageOfCompanions {
    // Pins: the pairs of the design and Void alone at the end (economy, Pairs).
    // @spec CLI-MATE-001, CLI-MATE-002
    @Test func nobodyEverChangesPlaces() async throws {
        let (p, g) = try await Phone.friend(home("artificialIntelligence")), order = g.page.columns.map { [$0.top.face.name, $0.bottom?.face.name] }
        #expect(order == [["Pulse", "Frost"], ["Hunch", "Quirk"], ["Dynamo", "Atlas"], ["Echo", "Chorus"], ["Void", nil]])
        for (stage, step, here) in [("artificialIntelligence", 3, 2), ("superintelligence", 3, 6), ("planetaryNetwork", 3, 9)] {
            await p.show(home(stage, step), g); let seats = g.page.columns.flatMap { [$0.top, $0.bottom].compactMap { $0 } }
            #expect(g.page.columns.map { [$0.top.face.name, $0.bottom?.face.name] } == order)
            #expect(seats.count == 9 && seats.filter { $0.level != nil }.count == here)
            let coming = seats.filter { $0.level == nil }, next = coming.filter { $0.steps != nil }
            #expect(next.count == min(1, coming.count)); #expect(coming.filter { $0.steps == nil }.allSatisfy { $0.spoken.isEmpty }, "VoiceOver leaves out who comes later")
            if let one = next.first { #expect(one.face.item.rawValue == kinds[here].item && says(one.spoken, one.face.name, "\(one.steps!) step")) }
        }
    }
    // @spec CLI-MATE-001, CLI-JOB-020
    @Test func aSignShowsWhomAJobTrains() async throws {
        let state = try after(home("generalIntelligence", 2), awake, (0, .init(kind: "startTask", item: "weather", quotedCost: nil, ceiling: nil, companion: "frost"))), (_, g) = try await Phone.friend(state)
        let seats = g.page.columns.flatMap { [$0.top, $0.bottom].compactMap { $0 } }
        #expect(seats.filter(\.busy).map(\.face.name) == ["Frost"] && says(seats.first(where: \.busy)?.spoken, "on a job"))
        #expect(g.screen.hub.jobs.slots.first?.trains?.name == "Frost")
    }
    // Pins: level L is reached at 20 × L × (L − 1) ÷ 2 lessons (economy, Levels).
    // @spec CLI-MATE-003
    @Test(arguments: [(0, 1, 0.0), (19, 1, 0.95), (20, 2, 0.0), (59, 2, 0.975), (60, 3, 0.0), (200, 5, 0.0)]) func theCardShowsLevelNumberAndWay(_ lessons: Int, _ level: Int, _ share: Double) async throws {
        let state = home("artificialIntelligence", 3, ["dynamo": lessons]), (_, g) = try await Phone.friend(state), card = try g.card("dynamo")
        #expect(card.level == level && abs(card.share - share) < 1e-9 && card.partner == nil && card.results.isEmpty)
        #expect(says(card.spoken, "Dynamo", "level \(level)", card.about, card.value))
        let points = kinds[0].effects[0].bonus, factor = 1 + Double(points) / 10_000 * (1 + 0.1 * Double(level - 1)), digits = String(card.value.dropFirst()).replacingOccurrences(of: ",", with: ""), shown = Double(digits) ?? 0
        #expect(card.value.hasPrefix("×") && abs(shown / factor - 1) < 0.01, "\(card.value) is not ×\(factor)")
        #expect(g.screen.state == g.screen.state && g.screen.state.companions.first?.lessons == lessons, "looking changes nothing")
    }
    // @spec CLI-MATE-003
    @Test func everyCardSaysOneThingItDoes() async throws {
        let (_, g) = try await Phone.friend(home("planetaryComputer", 2, ["atlas": 60]) { $0.upgrades = [.init(item: "cooler", level: 20, bonus: 0)] })
        #expect(g.page.cards.map(\.face.item.rawValue) == everyone && Set(g.page.cards.map(\.about)).count == 9)
        for card in g.page.cards { #expect(card.about.count <= 34 && (card.value.hasPrefix("×") || card.value.hasSuffix("%")) && !card.value.contains("e"), "\(card.about) \(card.value)") }
    }
    // Pins: a second line from level 5 on, a third with the result of the pair, and for Void from level 9 on (client, What they say).
    // @spec CLI-MATE-010
    @Test func theLineFollowsFromTheSaveAlone() async throws {
        let lines = Words.lines
        #expect(Set(lines.keys) == Set(everyone) && Set(lines.values.flatMap { $0 }).count == 27 && lines.values.allSatisfy { $0.count == 3 && $0.allSatisfy { $0.count <= 44 } })
        let (p, g) = try await Phone.friend(home("planetaryNetwork", 3, ["dynamo": 200, "pulse": 200, "void": 720]) { $0.networks!.pairs = [held("coldRooms")] })
        #expect(try g.card("dynamo").line == lines["dynamo"]![1] && g.card("pulse").line == lines["pulse"]![2] && g.card("frost").line == lines["frost"]![2])
        #expect(try g.card("atlas").line == lines["atlas"]![0] && g.card("void").line == lines["void"]![2])
        #expect(try await p.launch().card("dynamo").line == lines["dynamo"]![1])
    }
    // @spec CLI-MATE-005
    @Test func itOpensWithWhoWaitsAndOtherwiseWithTheLastOne() async throws {
        let (p, g) = try await Phone.friend(home("generalIntelligence", 4), unmet: ["hunch"])
        #expect(g.page.first(after: Item("frost")) == Item("hunch"))
        await g.meet("hunch"); #expect(g.page.first(after: Item("dynamo")) == Item("pulse"), "the first of the pair that can choose")
        await p.show(home("generalIntelligence", 4) { $0.networks!.pairs = [held("hotStart")] }, g)
        #expect(g.page.first(after: Item("frost")) == Item("frost") && g.page.first(after: nil) == Item("dynamo") && g.lastCompanion == Item("hunch"))
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ResultsOfPairs {
    // @spec CLI-MATE-006, CLI-MATE-007
    @Test func aCompletePairOffersBothToEither() async throws {
        let state = home("generalIntelligence", 2), (p, g) = try await Phone.friend(state)
        for mate in ["pulse", "frost"] {
            let card = try g.card(mate); #expect(card.results.map(\.item.rawValue) == ["hotStart", "coldRooms"] && card.partner != nil)
            for r in card.results {
                #expect(r.cost == 6 && r.payable && !r.chosen && !r.changes.isEmpty && says(r.question, "Pulse", "Frost", "new stage") && says(r.spoken, r.name, "6 Insights"))
                let after = try #require(quote(state, "choosePair", r.item.rawValue).after).rates.operationsMilli, before = try #require(quote(state, "choosePair", r.item.rawValue).present).rates.operationsMilli
                #expect((after != before) == r.changes.contains { says($0.text, "Operations") } || !r.changes.isEmpty)
            }
        }
        #expect(try g.card("dynamo").results.isEmpty, "Atlas is not here yet")
        let poor = home("generalIntelligence", 2) { poor(&$0) }; await p.show(poor, g)
        #expect(try g.card("pulse").results.allSatisfy { $0.cost == 6 && !$0.payable })
        #expect(await g.tap(.join(Item("hotStart"), quoted: 6)) != .saved && g.screen.state.networks?.pairs == [])
    }
    // @spec CLI-MATE-007, CLI-MATE-008
    @Test func aChoiceHoldsItsInsightsAndANewStageLetsItSwap() async throws {
        let (p, g) = try await Phone.friend(home("generalIntelligence", 2)), before = g.screen.state.spendable
        #expect(await g.tap(.join(Item("coldRooms"), quoted: 6)) == .saved)
        #expect(g.screen.state.networks?.pairs == [held("coldRooms")] && g.screen.state.spendable == before - 6)
        #expect(try g.result("coldRooms", on: "pulse").chosen && g.result("coldRooms", on: "frost").cost == nil && g.result("hotStart", on: "frost").cost == nil, "no exchange is free yet")
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
        await p.show(home("superintelligence", 1) { $0.networks!.pairs = [held("coldRooms")]; $0.networks!.exchange = true }, g)
        let other = try g.result("hotStart", on: "pulse"); #expect(other.cost == 0 && other.payable && says(other.question, "replaces", "Cold", "new stage"))
        #expect(await g.tap(.join(Item("hotStart"), quoted: 0)) == .saved)
        #expect(g.screen.state.networks?.pairs == [held("hotStart")] && g.screen.state.networks?.exchange == false)
        #expect(try g.result("coldRooms", on: "pulse").cost == nil)
    }
    // @spec CLI-MATE-009
    @Test func anOfferThatChangedChoosesNothing() async throws {
        let (p, g) = try await Phone.friend(home("generalIntelligence", 2)), later = home("superintelligence", 1) { $0.networks!.pairs = [held("coldRooms")]; $0.networks!.exchange = true }
        #expect(await g.tap(.join(Item("hotStart"), quoted: 5)) != .saved && g.screen.state.networks?.pairs == [])
        await p.show(later, g); let state = g.screen.state.networks?.pairs
        #expect(await g.tap(.join(Item("hotStart"), quoted: 6)) != .saved, "it was priced and is free by now")
        #expect(g.screen.state.networks?.pairs == state && (try? g.result("hotStart", on: "pulse").cost) == 0)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct JobsThatTrain {
    // Pins: a short job brings 1 lesson, a medium one 2 and a long one 4 (economy, Lessons).
    // @spec CLI-JOB-002, CLI-JOB-020
    @Test func everyOfferShowsWhomItTrains() async throws {
        let state = home("generalIntelligence", 2, ["dynamo": 19, "frost": 5]), (p, g) = try await Phone.friend(state), offers = g.screen.hub.jobs.offers
        #expect(offers.count == 3 && offers.allSatisfy { $0.training != nil && !$0.next })
        for o in offers {
            struct Trained: Decodable { var companion: String?, lessons: Int? }
            let asked = try JSONDecoder().decode(Trained.self, from: NetworksRules.engine().quote(canonical(Asked(catalog: awake, state: g.screen.state, action: .init(kind: "startTask", item: o.item.rawValue, quotedCost: nil, ceiling: nil)))))
            let t = try #require(o.training), have = g.screen.state.companions.first { $0.item == asked.companion }!.lessons, now = awake.companions!.level(have), then = awake.companions!.level(have + asked.lessons!)
            #expect(t.face.item.rawValue == asked.companion && t.before == now.share && t.level == (then.level > now.level ? then.level : nil) && t.after == (then.level > now.level ? 1 : then.share))
            #expect(says(o.spoken, t.text) && says(t.text, t.face.name))
        }
        let levels = awake.tasks.lengths.map(\.lessons); #expect(levels.allSatisfy { $0 != nil } && levels.compactMap { $0 } == levels.compactMap { $0 }.sorted())
        // A kind of a stage that is not reached is neither on offer nor in the list.
        #expect(!g.screen.hub.jobs.kinds.contains { $0.item == Item("robotWalk") } && g.screen.hub.jobs.kinds.contains { $0.item == Item("translation") })
        await p.show(networked("edgeNetwork", 1, awake), g); #expect(g.screen.hub.jobs.offers.allSatisfy { $0.training == nil })
    }
    private struct Asked: Encodable { var catalog: NetworksCatalog, state: MachineState, action: TestEngine.Move }
    // @spec CLI-JOB-003, CLI-JOB-022
    @Test func theDecisionNamesTheOneThatWasShown() async throws {
        let (p, g) = try await Phone.friend(home("generalIntelligence", 2)), offer = try g.offer("weather"), shown = try #require(offer.training).face.item
        #expect(await g.tap(.startJob(offer.item, pay: offer.pay, trains: shown)) == .saved)
        #expect(g.screen.state.networks?.tasks.running.first?.companion == shown.rawValue)
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-JOB-021, CLI-JOB-022, CLI-JOB-004
    @Test func whileEverySlotIsBusyOneJobWaits() async throws {
        let busy = try after(home("generalIntelligence", 2), awake, (0, job("weather")), (0, job("proteins"))), (p, g) = try await Phone.friend(busy)
        #expect(g.screen.hub.jobs.offers.allSatisfy { $0.busy && !$0.next && says($0.spoken, "next free slot") })
        let long = try #require(g.screen.hub.jobs.offers.last), who = try #require(long.training).face.item
        #expect(await g.tap(.queueJob(long.item, pay: long.pay, trains: who)) == .saved)
        #expect(g.screen.state.networks?.tasks.next?.item == long.item.rawValue && g.screen.state.networks?.tasks.next?.companion == who.rawValue)
        #expect(try g.offer(long.item.rawValue).next && says(g.offer(long.item.rawValue).spoken, "starts next"))
        let short = try #require(g.screen.hub.jobs.offers.first)
        #expect(await g.tap(.queueJob(short.item, pay: short.pay, trains: short.training?.face.item)) == .saved)
        #expect(try g.offer(short.item.rawValue).next && !g.offer(long.item.rawValue).next, "a later choice takes its place without a question")
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
        // It starts by itself in the first slot that is free.
        await p.play(g, 3700, step: 100); #expect(g.screen.state.networks?.tasks.running.contains { $0.item == short.item.rawValue } == true && g.screen.state.networks?.tasks.next == nil)
        // Under rule 6 nothing can wait.
        await p.show(networked("edgeNetwork", 1, awake) { _ in }, g); #expect(g.screen.hub.jobs.offers.allSatisfy { !$0.next })
    }
    // @spec CLI-JOB-023
    @Test func aNewLevelIsToldWithTheJob() async throws {
        var state = home("generalIntelligence", 2, ["dynamo": 19]); state = try after(state, awake, (0, .init(kind: "startTask", item: "weather", quotedCost: nil, ceiling: nil, companion: "dynamo")), (3590, waiting))
        let (p, g) = try await Phone.friend(state); await p.play(g, 20)
        #expect(try g.card("dynamo").level == 2)
        #expect(g.jobsTold.contains { says($0, "Dynamo", "level 2") }, "\(g.jobsTold)")
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct MeetingACompanion {
    /// One Operation before this step.
    private func before(_ stage: String, _ step: Int) -> MachineState {
        let all = rungs(awake), i = all.firstIndex { $0.stage == stage && $0.number == step }!
        return home(all[i - 1].stage, all[i - 1].number) { $0.operations = Digits.subtract(all[i].operations, "1") }
    }
    // @spec CLI-MATE-011, CLI-MATE-004
    @Test func anArrivalOpensNothing() async throws {
        let (p, g) = try await Phone.friend(before("generalIntelligence", 3)), rows = g.rows.count
        await p.play(g, 3, step: 1); try #require(g.screen.state.companions.contains { $0.item == "hunch" })
        #expect(g.screen.card == nil && g.screen.summary == nil && g.rows.count == rows)
        #expect(g.page.new == [Item("hunch")] && g.screen.panel.waiting?.text == "Meet Hunch")
        await p.play(g, 10); #expect(g.stepsTold.count == 1 && says(g.stepsTold.first, "General Intelligence III"), "\(g.screen.notices)")
    }
    // @spec CLI-MATE-013, CLI-UI-134
    @Test func aStageCardNamesWhoCameWithIt() async throws {
        let (p, g) = try await Phone.friend(before("generalIntelligence", 1)); await p.play(g, 3, step: 1)
        let card = try #require(g.screen.card); #expect(says(card.company, "Pulse") && says(card.spoken, "Pulse") && card.prices == "Prices stay the same.")
        let (q, h) = try await Phone.friend(networked("quantumComputer", 1, awake)); await q.play(h, 1); #expect(h.screen.card?.company == nil)
    }
    // @spec CLI-MATE-012
    @Test func theSummaryNamesArrivalsAndLevels() async throws {
        var state = before("artificialIntelligence", 3); state.networks!.companions = [.init(item: "dynamo", lessons: 19)]
        state = try after(state, awake, (0, .init(kind: "startTask", item: "weather", quotedCost: nil, ceiling: nil, companion: "dynamo")))
        let (p, g) = try await Phone.friend(state)
        await g.enterBackground(); p.clock.advance(7000); await g.enterForeground()
        let sum = try #require(g.screen.summary)
        #expect(says(sum.arrived, "Frost") && !says(sum.arrived, "Dynamo") && says(sum.levels, "Dynamo", "2"), "\(sum)")
        await g.enterBackground(); p.clock.advance(700); await g.enterForeground()
        #expect(g.screen.summary?.arrived == nil && g.screen.summary?.levels == nil)
    }
    // Pins: whoever has reached the step of a companion meets it with the move (economy, What state 7 keeps).
    // @spec CAT-MIG-037, CAT-MIG-029
    @Test func theNoticeOfTheMoveNamesThem() async throws {
        var old = steady; old.minimumBuild = awake.minimumBuild
        let late = networked("neuralNetwork", 5, old) { s in s.operations = rungs(awake).first { $0.stage == "artificialIntelligence" && $0.number == 3 }!.operations }
        let (p, g) = try await Phone.networker(late, old)
        p.offerNetworks(awake, from: [old.catalogId]); p.ships = [foundation, machines, designs, skills, old, awake]; p.cloud.catalogs[old.catalogId] = old
        await p.connect(g); try #require(g.screen.state.stateVersion == 7)
        #expect(g.screen.state.companions.map(\.item) == ["dynamo", "frost"])
        let said = g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: " ") } else { nil } } + [g.screen.card?.company, g.screen.card?.text].compactMap { $0 }
        #expect(says(said.joined(separator: " "), "Dynamo", "Frost"), "\(said)")
        #expect(g.page.new == [Item("dynamo"), Item("frost")] && g.screen.state.networks?.cores == late.networks?.cores)
    }
    // Pins: at most three figures, first who is new and then who learns (client, Companions on the screen).
    // @spec CLI-PIC-074
    @Test func upToThreeSitOnTheScreen() async throws {
        let busy = try after(home("superintelligence", 4), awake, (0, .init(kind: "startTask", item: "weather", quotedCost: nil, ceiling: nil, companion: "frost")), (0, .init(kind: "startTask", item: "proteins", quotedCost: nil, ceiling: nil, companion: "dynamo")))
        let (_, g) = try await Phone.friend(busy, unmet: ["quirk"])
        #expect(g.page.guests.count == 3 && g.page.guests.first == Item("quirk") && Set(g.page.guests.dropFirst()).isSubset(of: [Item("frost"), Item("dynamo"), Item("chorus")]))
        #expect(says(g.screen.panel.spoken["picture"], "Quirk"))
        await g.meet("quirk"); #expect(!g.page.guests.contains(Item("quirk")) && !says(g.screen.panel.spoken["picture"], "Quirk"))
        for scene in Surroundings.allCases {
            // Twelve pixels for a figure and two to breathe.
            if scene.seats { #expect(scene.screen.y - 5 >= 14, "\(scene)") }
        }
    }
}

@Suite struct TheNineFaces {
    private struct Drawn: Decodable { var colors: [String], large: [String], small: [String] }
    private func light(_ hex: String) -> Double {
        let v = UInt32(hex.dropFirst(), radix: 16)!, c = [16, 8, 0].map { Double(v >> $0 & 255) / 255 }.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    }
    // Pins: faces of 24 and 12 pixels on the dark background (client, Companions). What cannot be seen on it does not count as shape.
    // @spec CLI-MATE-015
    @Test func eachIsKnownByItsShape() throws {
        let faces = try JSONDecoder().decode([String: Drawn].self, from: Data(contentsOf: repository.appendingPathComponent("scripts/faces.json")))
        #expect(Set(faces.keys) == Set(everyone))
        let letters = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"), ground = light("#151326")
        func contrast(_ c: Character, _ f: Drawn) -> Double { c == "." ? 1 : (light(f.colors[letters.firstIndex(of: c)!]) + 0.05) / (ground + 0.05) }
        for size in [24, 12] {
            let shapes = faces.mapValues { f in (size == 24 ? f.large : f.small).flatMap { $0.map { contrast($0, f) >= 3 } } }
            #expect(shapes.values.allSatisfy { $0.count == size * size })
            for (a, x) in shapes { for (b, y) in shapes where a < b { let all = zip(x, y).filter { $0 || $1 }.count, apart = zip(x, y).filter { $0 != $1 }.count; #expect(Double(apart) / Double(all) > 0.3, "\(a) and \(b) at \(size): \(apart) of \(all)") } }
        }
        for (name, f) in faces {
            let all = f.large.joined().filter { $0 != "." }
            #expect(Double(all.filter { contrast($0, f) >= 7 }.count) / Double(all.count) > 0.2, "the light tone of \(name)")
        }
        for name in faces.keys { for kind in ["", "Small", "Line"] { #expect(FileManager.default.fileExists(atPath: repository.appendingPathComponent("ios/Sources/SiliconGame/Resources/Arcade/mate\(name.prefix(1).uppercased() + name.dropFirst())\(kind).png").path)) } }
    }
}

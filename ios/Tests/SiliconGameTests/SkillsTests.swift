import Foundation
import Testing
@testable import SiliconGame

private let rich = String(repeating: "9", count: 60)
/// A machine at Server with something for every skill to act on, and 22 Insights.
private func workshop(_ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    learning("server") {
        $0.cores = 2000; $0.memory = 5000; $0.supplies = 700; $0.cycles = rich; $0.designs = built("copper", "trench"); $0.research = [studied("parallelism", 4)]
        $0.upgrades = [bought("clock", 3), bought("cooler", 2), bought("voltage", 4), bought("standby", 3)]
        change(&$0)
    }
}
/// The value of one kind of change in what the engine says about a machine.
private func raw(_ v: Change.Value, _ o: SkillsRules.Quote.Output) -> String {
    switch v {
    case .operations: o.rates.operationsMilli
    case .cycles: o.rates.cyclesMilli
    case .away: o.away.rates.operationsMilli
    case .awaySeconds: String(o.away.seconds)
    case .overclock: String(o.overclock.opsBps)
    case .overclockSeconds: String(o.overclock.seconds)
    case .partPrices: String(o.partPrices)
    case .researchTime: String(o.researchTime)
    }
}
private func values(_ all: [Change]) -> [Change.Value: [String]] { Dictionary(uniqueKeysWithValues: all.map { ($0.value, [$0.before, $0.after]) }) }
/// Everything that a proposal changes, from the engine.
private func differences(_ s: MachineState, _ m: TestEngine.Move, _ c: SkillsCatalog = skills) throws -> [Change.Value: [String]] {
    let q = try SkillsRules.quote(s, m, c), before = try #require(q.present), after = try #require(q.after)
    return Dictionary(uniqueKeysWithValues: Change.Value.allCases.map { ($0, [raw($0, before), raw($0, after)]) }.filter { $0.1[0] != $0.1[1] })
}
/// Rules whose steps pay this much in total. A state holds at least what its steps pay, so fewer Insights need another catalog.
private func paying(_ insights: Int) -> SkillsCatalog {
    adjusted { c in for i in c.stages.indices { c.stages[i].insights = i == 0 ? insights : 0; for j in c.stages[i].steps.indices { c.stages[i].steps[j].insights = 0 } } }
}
private func threshold(_ stage: String, _ step: Int = 1) -> String { steps().first { $0.stage == stage && $0.number == step }!.operations }
private func justBefore(_ stage: String, _ step: Int = 1) -> String { Digits.subtract(threshold(stage, step), "1") }

@MainActor @Suite(.timeLimit(.minutes(1))) struct RulesWithSkills {
    // Pins: the newest catalog in the app is the published one (content, distribution).
    // @spec CAT-DIST-007
    @Test func theAppShipsTheRulesWithSkillsAsPublished() throws {
        let shipped = try Catalog.bundled(), published = try Data(contentsOf: repository.appendingPathComponent("engine/catalogs/machines.3.json"))
        #expect(digest(shipped.last!) == digest(published))
        var rules = try JSONDecoder().decode(SkillsCatalog.self, from: published); rules.minimumBuild = skills.minimumBuild
        #expect(rules == skills)
    }
    // @spec CLI-PLAY-001, CLI-UI-076
    @Test func aFirstLaunchStartsOnTheRulesWithSkills() async throws {
        let p = Phone(online: false); p.offerSkills()
        let g = try await p.launch()
        #expect((g.screen.state.stateVersion, g.screen.state.cycles, g.screen.state.steps, g.screen.state.rebuild) == (4, "100", 0, false))
        #expect(g.screen.state.orders == OrderSettings() && g.screen.state.goal == .init(feature: "logicGate", operations: "1000"))
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        #expect(try await p.launch().screen.state.cores == 2)
    }
    /// A synced phone on older rules, with a server that offers those with skills.
    private func older(_ rules: any Published, _ state: MachineState) async throws -> (Phone, Game) {
        let p = Phone(); p.offerDesigns(from: [])
        if rules is MachinesCatalog { p.offerMachines() }
        let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = rules; p.become(state); await p.connect(g)
        try #require(g.screen.state.stateVersion == state.stateVersion && g.screen.status == .synced)
        p.offerSkills(); p.cloud.forget()
        return (p, g)
    }
    // Pins: a machine that heads for Workstation moves with factor 280 and keeps its share of the way (economy, Goals that move and the last worked example).
    // @spec CLI-UI-104, CLI-UI-105, CLI-UI-031
    @Test(arguments: [false, true]) func theCardOfAMoveExplainsLargerNumbers(_ elsewhere: Bool) async throws {
        let (p, g) = try await older(designs, building("computer") { $0.operations = "30000000000000000000"; $0.cores = 40 }), before = g.screen.panel.progress?.share
        if elsewhere { p.cloud.saves[p.save.id]!.catalog = skills; p.become(try SkillsRules.run([], from: p.save.state).0) }
        await p.connect(g)
        #expect(g.screen.state.stateVersion == 4 && g.screen.state.operations.hasPrefix("84") && g.screen.state.insights == 12)
        #expect(before == 0.2 && g.screen.panel.progress?.insights == 2)
        let card = try #require(g.screen.card)
        #expect(card.kind == .newRules && card.stages.isEmpty)
        for text in [card.text, card.spoken] {
            #expect(says(text, "280 times", "progress", "12 Insights", "skill tree", "nothing was taken"), "\(text)")
            #expect(!says(text, "now needs") && !says(text, "42Sx") && !says(text, "42,000,000,000,000,000,000,000"))
        }
        #expect(p.voice.said == [card.spoken])
        g.closeCard(); await p.connect(g)
        #expect(g.screen.card == nil)
    }
    // Pins: Adder and Processor keep their goals, so nothing grows there (economy, Goals that move).
    // @spec CLI-UI-104
    @Test func aMoveThatChangesNoNumberDoesNotSpeakOfLargerOnes() async throws {
        let (p, g) = try await older(designs, building("register") { $0.operations = "60000" }); await p.connect(g)
        #expect(g.screen.state.stateVersion == 4 && g.screen.state.operations.count == 5 && g.screen.state.insights == 0)
        let text = try #require(g.screen.card).text
        #expect(!says(text, "times") && !says(text, "0 Insights"))
        #expect(says(text, "skill tree", "nothing was taken"))
    }
    // The way to the next stage was another one under rule 2, so only the numbers and Insights are told.
    // @spec CLI-UI-104
    @Test func aMoveFromOlderRulesDoesNotPromiseTheSameProgress() async throws {
        let (p, g) = try await older(machines, at("computer")); await p.connect(g)
        #expect(g.screen.state.stateVersion == 4)
        let text = try #require(g.screen.card).text
        #expect(!says(text, "progress") && says(text, "\(g.screen.state.insights) Insights", "skill tree"))
    }
    // Pins: a later list may add skills, move a goal and pay more, and takes nothing (economy, What state 4 keeps).
    // @spec CAT-MIG-022, CAT-MIG-016
    @Test(arguments: [false, true]) func aNewListWithSkillsIsSummedUp(_ elsewhere: Bool) async throws {
        let (p, g) = try await Phone.learner(learning("adder", 2) { $0.skills = knows("dense"); $0.cores = 5 })
        let next = adjusted { c in
            c.catalogId = "machines.4"
            c.stages[2].steps[0].insights = 5 // Three more than were paid.
            c.stages[3].operations = "18000000000"
            c.tree[0].places[0][0].effects[0].bonus = 30_000; c.tree[1].places[0][0].effects[0].bonus = 9000 // Dense layout is learned, Long burst is not.
            c.tree[3].places.append([.init(item: "swarm", name: "Swarm", cost: 5, effects: [.init(raises: "production", bonus: 5000, grows: nil)])])
        }
        p.offerSkills(next, from: ["machines.3"])
        if elsewhere { p.cloud.saves[p.save.id]!.catalog = next; p.become(try SkillsRules.run([], from: p.save.state, catalog: next).0) }
        await p.connect(g)
        let told = g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } }, text = try #require(told.first)
        #expect(told.count == 1 && g.screen.card == nil)
        #expect(says(text, "Swarm", "Dense layout", "3 times", "3 Insights", "nothing was taken"), "\(text)")
        #expect(!says(text, "Long burst") && !says(text, "Processor now needs"))
        #expect(g.screen.state.insights == 5 && g.screen.state.skills == [.init(item: "dense", cost: 2, bonuses: [30_000])])
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct StepsOnScreen {
    // Pins: skills change no price and no rate before one is learned (economy, Skills rules).
    // @spec CLI-UI-076
    @Test(arguments: ["logicGate", "register", "adder", "processor", "computer", "workstation"]) func theMainScreenIsTheSameAsUnderTheEarlierRules(_ stage: String) async throws {
        let own = { (s: inout MachineState) in
            s.cores = 120; s.memory = 60; s.cycles = "123456789012" + (["computer", "workstation"].contains(stage) ? "000000000000" : ""); s.designs = built("copper")
            if stage != "logicGate" { s.upgrades = [bought("clock", 3)] }
            if stage == "workstation" { s.upgrades += [bought("cooler", 2), bought("standby", 2)]; s.research = [studied("parallelism", 4)] }
        }
        let (_, old) = try await Phone.builder(building(stage, own)), (p, new) = try await Phone.learner(learning(stage, 1, skills, own))
        for batch in stage == "register" || stage == "logicGate" ? [Batch.one] : Batch.allCases {
            old.buy(batch); new.buy(batch)
            let a = old.screen.panel, b = new.screen.panel
            #expect(a.sections == b.sections && a.upgrades == b.upgrades && a.designs == b.designs && a.batches == b.batches, "\(batch)")
            #expect(a.rate == b.rate && a.circuit == b.circuit && a.overclock == b.overclock && a.away == b.away && a.projects == b.projects && a.plan == b.plan)
        }
        new.buy(.one); #expect(try await new.take(.core) == .saved); await p.sync(new)
        #expect(new.screen.state.cores == 121 && p.contractProblems == [])
    }
    // Pins: thresholds and Insights of the steps (economy, Steps and Insights).
    // @spec CLI-UI-077, CLI-UI-078
    @Test(arguments: [
        ("logicGate", 1, "register", 1, nil, nil), ("register", 1, "adder", 1, nil, nil), ("adder", 1, "adder", 2, 2, "Processor"), ("adder", 2, "adder", 3, 1, "Processor"), ("adder", 3, "processor", 1, 1, nil),
        ("server", 2, "server", 3, 4, "Supercomputer"), ("server", 5, "supercomputer", 1, 4, nil), ("supercomputer", 1, "supercomputer", 2, 4, nil)
    ] as [(String, Int, String, Int, Int?, String?)]) func theProgressLineNamesWhateverComesFirst(_ stage: String, _ step: Int, _ next: String, _ number: Int, _ pays: Int?, _ second: String?) async throws {
        let (_, g) = try await Phone.learner(learning(stage, step)), line = try #require(g.screen.panel.progress), spoken = try #require(g.screen.panel.spoken["nextMilestone"])
        #expect((line.stage, line.step, line.threshold.exact, line.insights) == (next, number, threshold(next, number), pays))
        let share = Double(threshold(stage, step))! / Double(threshold(next, number))!
        #expect(abs(line.share - share) < 1e-9 && line.share > 0 && line.share < 1)
        let numeral = ["", "", " II", " III", " IV", " V"][number]
        #expect(says(line.text, "\(Words.name(next))\(numeral) at", "\(Int(share * 100))%"), "\(line.text)")
        #expect(says(line.text, "Insight") == (pays != nil) && says(spoken, "Insight") == (pays != nil))
        if let pays { #expect(says(line.text, pays == 1 ? "1 Insight" : "\(pays) Insights") && !says(line.text, "1 Insights")) }
        #expect(numeral.isEmpty ? !says(spoken, "step") : says(spoken, "step \(number)") && !spoken.contains(numeral))
        if let second { #expect(says(g.screen.panel.nextStage, second)); let goal = Amount(threshold(second.lowercased())); #expect(says(g.screen.panel.nextStage, goal.short) || says(g.screen.panel.nextStage, goal.spoken)) } else { #expect(g.screen.panel.nextStage == nil) }
    }
    // @spec CLI-UI-079
    @Test(arguments: [("register", 1, "Register", nil), ("adder", 1, "Adder I", 1), ("workstation", 3, "Workstation III", 3), ("server", 4, "Server IV", 4), ("supercomputer", 5, "Supercomputer V", 5)] as [(String, Int, String, Int?)]) func theStageCarriesItsStep(_ stage: String, _ step: Int, _ text: String, _ said: Int?) async throws {
        let (_, g) = try await Phone.learner(learning(stage, step)), line = try #require(g.screen.panel.stage)
        #expect(line.text == text)
        #expect(says(line.spoken, Words.name(stage)) && (said == nil || says(line.spoken, "step \(said!)")))
        if said != nil { #expect(!line.spoken.hasSuffix(text.split(separator: " ").last!)) }
    }
    // @spec CLI-UI-080, CLI-UI-078
    @Test func theLastStepOfTheLastStageEndsTheList() async throws {
        let (_, g) = try await Phone.learner(learning("supercomputer", 5))
        #expect(g.screen.panel.progress == nil && g.screen.panel.nextStage == nil && g.screen.panel.nextMilestone == nil)
        #expect(says(g.screen.panel.spoken["nextMilestone"], "every stage is reached"))
        #expect(g.screen.panel.skills?.insights == 58)
    }
    // Pins: Adder pays nothing itself, its second step pays 2 (economy, Steps and Insights).
    // @spec CLI-UI-100, CLI-UI-081, CLI-UI-082
    @Test func aStepIsAnnouncedInOneLineWithoutACard() async throws {
        let (p, g) = try await Phone.learner(learning("adder") { $0.operations = justBefore("adder", 2) })
        #expect(g.screen.panel.skills == nil && g.stepsTold.isEmpty)
        #expect(!g.screen.panel.spoken.contains { $0.key != "nextMilestone" && (says($0.value, "Insight") || says($0.value, "skill")) })
        await p.play(g, 5)
        #expect(g.screen.state.steps == steps().firstIndex { $0.stage == "adder" && $0.number == 2 }! + 1)
        #expect(g.stepsTold.count == 1 && says(g.stepsTold.first, "Adder II", "2 Insights"), "\(g.stepsTold)")
        #expect(g.screen.card == nil)
        #expect(p.voice.said.count == 1 && says(p.voice.said.first, "Adder", "2 Insights"))
        #expect(g.screen.panel.skills?.insights == 2 && says(g.screen.panel.skills?.text, "2 Insights"))
        await p.play(g, 20)
        #expect(p.voice.said.count == 1)
    }
    // @spec CLI-UI-100
    @Test func severalStepsAtOnceNameTheHighestAndAllInsights() async throws {
        let (p, g) = try await Phone.learner(learning("adder") { $0.operations = "49999999"; $0.cores = 3000 }) // 3,000 cores make 240 million a second.
        await p.play(g, 5)
        #expect(g.screen.state.steps == 5)
        #expect(g.stepsTold.count == 1 && says(g.stepsTold.first, "Adder III", "3 Insights"), "\(g.stepsTold)")
    }
    // Pins: a stage passes all steps before it (economy, Steps and Insights).
    // @spec CLI-UI-100
    @Test func theCardOfAStageNamesTheInsightsPaidWithIt() async throws {
        let (p, g) = try await Phone.learner(learning("adder", 2) { $0.operations = "499999999"; $0.cores = 10_000 }) // 10,000 cores make 1.6 billion a second.
        await p.play(g, 4)
        #expect(g.screen.state.has("processor") && g.screen.state.insights == 4)
        let card = try #require(g.screen.card)
        #expect(card.stages.map(\.feature) == ["processor"])
        #expect(card.insights == 2 && says(card.text, "2 Insights") && says(card.spoken, "2 Insights"))
        g.closeCard(); await p.play(g, 5)
        #expect(g.screen.card == nil)
    }
    // @spec CLI-UI-101, CLI-UI-084
    @Test func stepsOfAnotherDeviceAreNotAnnounced() async throws {
        let (p, g) = try await Phone.learner(learning("adder", 2)); g.openSkills(); await g.closeSkills()
        #expect(g.screen.panel.skills?.isNew == false)
        p.become(learning("adder", 3)); await p.connect(g)
        #expect(g.screen.state.insights == 3 && g.stepsTold.isEmpty && p.voice.said.isEmpty)
        #expect(g.screen.panel.skills?.isNew == true) // The Insights are still news here.
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct SkillsInTheTree {
    // Pins: Dense layout costs 2 (economy, Skills).
    // @spec CLI-UI-081, CLI-UI-083
    @Test(arguments: [(["dense"], 1, false), ([], 3, true)] as [([String], Int, Bool)]) func theRowSaysWhatCanBeSpent(_ learned: [String], _ left: Int, _ affordable: Bool) async throws {
        let (_, g) = try await Phone.learner(learning("adder", 3) { $0.skills = everySkill.filter { learned.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }), row = try #require(g.screen.panel.skills)
        #expect(row.insights == left && row.affordable == affordable)
        #expect(says(row.text, left == 1 ? "1 Insight" : "\(left) Insights") && !says(row.text, "1 Insights"))
        #expect(says(row.spoken, "skill", "\(left) Insight") && says(row.spoken, "can learn") == affordable)
    }
    // Enough Insights are not enough if nothing in reach can be learned.
    // @spec CLI-UI-083
    @Test func nothingIsMarkedAffordableThatIsLocked() async throws {
        let c = adjusted { $0.tree = [.init(branch: "architecture", name: "Architecture", places: [[.init(item: "refinement", name: "Refinement", cost: 2, effects: [.init(raises: "levels", bonus: 1000, grows: nil)])]])] }
        let (_, g) = try await Phone.learner(learning("adder", 3), c)
        #expect(g.screen.panel.skills?.insights == 3 && g.screen.panel.skills?.affordable == false)
    }
    // @spec CLI-UI-084
    @Test func theRowIsNewUntilTheTreeWasOpened() async throws {
        let (p, g) = try await Phone.learner(learning("adder", 2) { $0.operations = justBefore("adder", 3) })
        #expect(g.screen.panel.skills?.isNew == true && says(g.screen.panel.skills?.spoken, "new"))
        await g.enterBackground()
        let again = try await p.launch(); await again.idle()
        #expect(again.screen.panel.skills?.isNew == true) // Nobody has looked yet.
        again.openSkills(); await again.closeSkills()
        #expect(again.screen.panel.skills?.isNew == false && !says(again.screen.panel.skills?.spoken, "new"))
        await again.enterBackground()
        let later = try await p.launch(); await later.idle()
        #expect(later.screen.panel.skills?.isNew == false)
        await p.play(later, 10)
        #expect(later.screen.state.insights == 3 && later.screen.panel.skills?.isNew == true)
    }
    // @spec CLI-UI-085, CLI-UI-086, CLI-UI-106
    @Test func theTreeShowsOneBranchAtATime() async throws {
        let (_, g) = try await Phone.learner(learning("adder", 2) { $0.skills = knows("dense") })
        #expect(g.screen.tree == nil)
        g.openSkills()
        var tree = try g.tree()
        #expect(tree.insights == 0 && says(tree.next, "Adder III", "500,000,000", "1 Insight"))
        #expect(tree.branches.map(\.name) == ["Architecture", "Efficiency", "Intelligence", "Automation"])
        #expect(tree.branches.map(\.learned) == [1, 0, 0, 0] && tree.branches.map(\.skills) == [6, 6, 6, 6])
        #expect(says(tree.branches[0].spoken, "Architecture", "1") && says(tree.branches[1].spoken, "Efficiency"))
        #expect(tree.open == "architecture")
        for b in skills.tree {
            g.show(branch: b.branch); tree = try g.tree()
            #expect(tree.open == b.branch)
            #expect(try g.branch(b.branch).places.map { $0.skills.map(\.name) } == b.places.map { $0.map(\.name) })
        }
        await g.refresh()
        #expect(try g.tree().open == "automation") // Time that passes does not switch the branch.
        await g.closeSkills()
        #expect(g.screen.tree == nil)
    }
    // @spec CLI-UI-085, CLI-TREE-018
    @Test func theNextPayingStepPassesOverOneThatPaysNothing() async throws {
        let c = adjusted { $0.stages[3].insights = 0 }, (p, g) = try await Phone.learner(learning("adder", 3, c), c); g.openSkills()
        #expect(try says(g.tree().next, "Processor II", "1 Insight"))
        p.become(learning("supercomputer", 5, c)); await p.connect(g)
        #expect(try g.tree().next == nil)
    }
    // @spec CLI-UI-087
    @Test func twoSkillsOfOnePlaceStandUnderChooseOne() async throws {
        let (_, g) = try await Phone.learner(workshop()); g.openSkills()
        for b in skills.tree { #expect(try g.branch(b.branch).places.map(\.heading) == [nil, nil, nil, nil, "Choose one"]) }
        // Any place can hold a choice.
        let c = adjusted { c in c.tree[1].places[0].append(c.tree[0].places[0][0]); c.tree[1].places[0][1].item = "other" }, (_, h) = try await Phone.learner(workshop(), c); h.openSkills()
        #expect(try h.branch("efficiency").places.map(\.heading) == ["Choose one", nil, nil, nil, "Choose one"])
    }
    nonisolated private static let states: [([String], Int, String, SkillStanding)] = [
        ([], 22, "dense", .available), (["dense"], 22, "dense", .learned), ([], 22, "wide", .needsAbove), (["dense"], 22, "wide", .available), (["dense"], 4, "wide", .missing(insights: 1)), ([], 1, "longBurst", .missing(insights: 1)),
        (["dense", "wide", "planes", "masks", "twin"], 22, "scaling", .notChosen), (["dense", "wide", "planes", "masks"], 22, "twin", .available), (["dense", "wide", "planes", "masks"], 13, "twin", .missing(insights: 3)), (["longBurst"], 22, "nightMode", .needsAbove)
    ]
    /// The names in the first place above a skill where nothing is learned.
    private func missing(before item: String, _ learned: [String]) -> [String]? {
        let places = skills.tree.first { $0.places.joined().contains { $0.item == item } }!.places
        return places.prefix { !$0.contains { $0.item == item } }.first { !$0.contains { learned.contains($0.item) } }?.map(\.name)
    }
    // @spec CLI-UI-088, CLI-TREE-021
    @Test(arguments: states.indices) func eachSkillHasExactlyOneState(_ i: Int) async throws {
        let (learned, insights, item, standing) = Self.states[i]
        let (_, g) = try await Phone.learner(workshop { s in s.insights = insights; s.skills = everySkill.filter { learned.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }, paying(insights))
        g.openSkills()
        let row = try g.skill(item), data = everySkill.first { $0.item == item }!
        #expect(row.standing == standing && row.name == data.name && row.cost == data.cost)
        let words = switch standing { case .learned: "Learned"; case .available: "Can be learned"; case .missing(let n): n == 1 ? "1 Insight missing" : "\(n) Insights missing"; case .needsAbove: "Needs \(Words.either(try #require(missing(before: item, learned))))"; case .notChosen: "Not chosen"; case .needsFirst(let what): what }
        #expect(row.status == words)
        #expect(says(row.spoken, row.name, row.about, row.status) && says(row.spoken, "\(row.cost) Insights"))
        #expect(row.changes.isEmpty == (standing != .available))
    }
    // Pins: a skill is locked while it would give nothing (economy, Skills).
    // @spec CLI-UI-088
    @Test(arguments: [("refinement", ["labs", "notes"], "upgrade"), ("thorough", ["labs", "notes", "refinement", "secondLab"], "project"), ("scaling", ["dense", "wide", "planes", "masks"], "doubl")]) func aSkillWithNothingToActOnSaysWhatIsNeeded(_ item: String, _ above: [String], _ word: String) async throws {
        let (p, g) = try await Phone.learner(learning("server") { s in s.skills = everySkill.filter { above.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }); g.openSkills()
        guard case .needsFirst(let what) = try g.skill(item).standing else { Issue.record("\(try g.skill(item).standing)"); return }
        #expect(says(what, word), "\(what)")
        #expect(try g.skill(item).status == what && g.skill(item).changes.isEmpty)
        if case .refused = try await g.learn(item) {} else { Issue.record("Nothing may be learned") }
        await p.sync(g); #expect(p.decided.isEmpty)
        p.become(workshop { s in s.skills = everySkill.filter { above.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }); await p.connect(g)
        #expect(try g.skill(item).standing == .available)
    }
    // Pins: what each skill raises (economy, Skills).
    // @spec CLI-UI-088, CLI-UI-106
    @Test func everySkillSaysWhatItDoes() async throws {
        let (_, g) = try await Phone.learner(workshop()); g.openSkills()
        let words = ["dense": "3 times", "wide": "Memory", "planes": "3.25 times", "masks": "50%", "twin": "Production", "scaling": "doubl", "longBurst": "75%", "hotBurst": "stronger", "nightMode": "away", "recovery": "Cycles", "deepSleep": "away", "redline": "Overclock",
            "labs": "Research", "notes": "research level", "refinement": "Upgrades", "secondLab": "project", "quick": "Research", "thorough": "project", "orders": "buys", "autoclock": "Overclock", "tuning": "design", "rhythm": "Overclock", "autopilot": "Production", "teamwork": "skill"]
        #expect(words.count == everySkill.count)
        for s in everySkill { let about = try g.skill(s.item).about; #expect(says(about, words[s.item]!), "\(s.name): \(about)") }
    }
    nonisolated private static let kinds: [(String, [String], Set<Change.Value>)] = [
        ("dense", [], [.operations, .cycles, .away]), ("masks", ["dense", "wide", "planes"], [.partPrices]), ("longBurst", [], [.overclockSeconds]), ("hotBurst", ["longBurst"], [.overclock]), ("nightMode", ["longBurst", "hotBurst"], [.away]),
        ("recovery", ["longBurst", "hotBurst", "nightMode"], [.cycles]), ("labs", [], [.researchTime]), ("orders", [], [.away]), ("secondLab", ["labs", "notes", "refinement"], [])
    ]
    // @spec CLI-UI-089
    @Test(arguments: kinds.indices) func aSkillShowsExactlyWhatItChanges(_ i: Int) async throws {
        let (item, above, kinds) = Self.kinds[i], s = workshop { s in s.skills = everySkill.filter { above.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }
        let (_, g) = try await Phone.learner(s); g.openSkills()
        let row = try g.skill(item), want = try differences(s, proposal("learn", item))
        #expect(Set(want.keys) == kinds)
        #expect(values(row.changes) == want)
        // Times are shorter on the screen than in the spoken sentence: "17 sec" and "17 seconds".
        for change in row.changes {
            let short = [change.was, change.now].map { [.awaySeconds, .overclockSeconds].contains(change.value) ? String($0.prefix { $0 != " " }) : change.value == .overclock ? String($0.dropFirst()) : $0 }
            #expect(says(row.spoken, change.text) && says(change.text, short[0], short[1]) && change.was != change.now)
        }
    }
    // Pins: intervals and research slots (economy, Skills).
    // @spec CLI-UI-090
    @Test func automationSaysWhenItActs() async throws {
        let (_, g) = try await Phone.learner(workshop()); g.openSkills()
        #expect(try says(g.skill("orders").note, "once an hour", "away"))
        #expect(try says(g.skill("autoclock").note, "every 2 hours", "away"))
        #expect(try says(g.skill("rhythm").note, "once an hour", "away"))
        #expect(try says(g.skill("secondLab").note, "2 projects", "at once"))
        #expect(try g.skill("dense").note == nil && g.skill("nightMode").note == nil)
        let c = adjusted { $0.tree[3].places[0][0].effects[0].bonus = 5400; $0.tree[2].places[3][0].effects[0].bonus = 2 }, (_, h) = try await Phone.learner(workshop(), c); h.openSkills()
        #expect(try says(h.skill("orders").note, "every", Words.span(5400)) && says(h.skill("secondLab").note, "3 projects"))
    }
    // @spec CLI-TREE-014
    @Test func oneTapLearnsASkill() async throws {
        let (p, g) = try await Phone.learner(workshop()); g.openSkills()
        let before = g.screen.panel.rate
        #expect(try g.skill("dense").question == nil)
        #expect(try await g.learn("dense") == .saved)
        #expect(try g.skill("dense").standing == .learned && g.skill("wide").standing == .available && g.tree().insights == 20)
        #expect(g.screen.state.skills == knows("dense") && g.screen.panel.rate != before && g.screen.panel.skills?.insights == 20)
        await p.sync(g)
        #expect(p.decided.count == 1 && p.decided[0]["kind"] as? String == "learn" && p.decided[0]["item"] as? String == "dense" && p.decided[0]["quotedInsights"] as? Int == 2)
        #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-UI-091, CLI-TREE-014
    @Test func aChoiceBetweenTwoAsksOnceAndNamesBoth() async throws {
        let (p, g) = try await Phone.learner(workshop { $0.skills = knows("dense", "wide", "planes", "masks") }); g.openSkills()
        for item in ["twin", "scaling"] { #expect(try says(g.skill(item).question, "Twin machine", "Perfect scaling")) }
        #expect(try await g.learn("scaling") == .saved)
        #expect(try g.skill("twin").standing == .notChosen && g.skill("twin").question == nil)
        await p.sync(g); #expect(p.decided.count == 1)
    }
    // Pins: a later catalog may lower a cost (economy, What state 4 keeps).
    // @spec CLI-UI-108
    @Test func aCostThatChangedBeforeTheTapLearnsNothing() async throws {
        let cheaper = adjusted { $0.catalogId = "machines.4"; $0.tree[0].places[0][0].cost = 1 }, (p, g) = try await Phone.learner(workshop()); g.openSkills()
        let stale = Tap.learn(Item("dense"), quoted: try g.skill("dense").cost)
        p.offerSkills(cheaper, from: ["machines.3"]); await p.connect(g)
        #expect(await g.tap(stale) == .priceChanged(to: "1"))
        #expect(g.screen.state.skills.isEmpty && g.screen.state.insights == 22)
        #expect(try g.skill("dense").cost == 1 && g.skill("dense").standing == .available)
        await p.sync(g); #expect(p.decided.isEmpty)
    }
    // @spec CLI-UI-108
    @Test func aSkillThatAnotherDeviceMadeImpossibleIsNotLearned() async throws {
        let four = workshop { $0.skills = knows("dense", "wide", "planes", "masks") }, (p, g) = try await Phone.learner(four); g.openSkills()
        let stale = Tap.learn(Item("twin"), quoted: 4)
        p.become(workshop { $0.skills = knows("dense", "wide", "planes", "masks", "scaling") }); await p.connect(g)
        if case .refused(let why) = await g.tap(stale) { #expect(!why.isEmpty) } else { Issue.record("Only one of the two can be learned") }
        #expect(try g.skill("twin").standing == .notChosen && g.skill("scaling").standing == .learned)
        await p.sync(g); #expect(p.decided.isEmpty)
    }
    // @spec CLI-UI-106
    @Test func anUnknownBranchAppearsByItself() async throws {
        let c = adjusted { c in
            c.tree.append(.init(branch: "quantum", name: "Quantum", places: [[.init(item: "entangle", name: "Entanglement", cost: 6, effects: [.init(raises: "production", bonus: 10_000, grows: nil)])]]))
            c.tree[0].name = "Layout"; c.tree[0].places[0][0].name = "Tight layout"
        }
        let s = workshop(), (p, g) = try await Phone.learner(s, c); g.openSkills(); g.show(branch: "quantum")
        #expect(try g.tree().branches.map(\.name) == ["Layout", "Efficiency", "Intelligence", "Automation", "Quantum"] && g.tree().open == "quantum")
        let row = try g.skill("entangle")
        #expect(row.name == "Entanglement" && row.cost == 6 && says(row.about, "Production", "2 times"))
        #expect(try values(row.changes) == (differences(s, proposal("learn", "entangle"), c)))
        #expect(try g.skill("dense").name == "Tight layout")
        #expect(try await g.learn("entangle") == .saved); await p.sync(g)
        #expect(g.screen.state.skills.map(\.item) == ["entangle"] && p.contractProblems == [])
    }
    // The audit and the largest text size are in UITests/MainScreenUITests.swift.
    // @spec CLI-UI-107
    @Test func voiceOverHearsEveryPlaceWithItsState() async throws {
        let (_, g) = try await Phone.learner(workshop { $0.skills = knows("dense", "wide", "labs", "orders") }); g.openSkills()
        for b in try g.tree().branches {
            #expect(b.places.map { $0.skills.map(\.item.rawValue) } == skills.tree.first { $0.branch == b.id }!.places.map { $0.map(\.item) })
            for row in b.places.flatMap(\.skills) { #expect(row.spoken.hasPrefix(row.name) && says(row.spoken, row.status) && !row.status.isEmpty) }
        }
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct Rebuilding {
    private static let known = knows("dense", "wide", "labs")
    /// The workshop with three skills for 7 of its 22 Insights.
    private func open(_ change: (inout MachineState) -> Void = { _ in }, _ c: SkillsCatalog = skills) async throws -> (Phone, Game, MachineState) {
        let s = workshop { $0.skills = Self.known; change(&$0) }, (p, g) = try await Phone.learner(s, c); g.openSkills()
        return (p, g, s)
    }
    private func draft(_ g: Game) throws -> Rearranging { try #require(try g.tree().rearranging, "the player rearranges skills") }
    // @spec CLI-UI-092
    @Test(arguments: [(true, true, true), (false, true, false), (true, false, false)]) func rearrangingIsOfferedWhileItIsPossible(_ rebuild: Bool, _ learned: Bool, _ offered: Bool) async throws {
        let (_, g, _) = try await open { $0.rebuild = rebuild; if !learned { $0.skills = [] } }
        #expect(try g.tree().canRearrange == offered)
        g.rearrange()
        #expect(try (g.tree().rearranging != nil) == offered)
    }
    // @spec CLI-UI-093
    @Test func theWholeChangeIsShownBeforeAndAfter() async throws {
        let (_, g, s) = try await open(); g.rearrange()
        #expect(try draft(g).marked == ["dense", "wide", "labs"].map { Item($0) }.reduce(into: []) { $0.insert($1) } && draft(g).left == 15)
        for item in ["wide", "longBurst", "hotBurst", "nightMode"] { g.mark(Item(item)) }
        let now = try draft(g), wanted = ["dense", "longBurst", "hotBurst", "nightMode", "labs"], q = try SkillsRules.quote(s, proposal("rebuild", skills: wanted))
        #expect(now.marked == Set(wanted.map { Item($0) }) && now.left == 22 - 12)
        let shown = values(now.changes)
        for v in [Change.Value.operations, .away, .awaySeconds, .overclock, .overclockSeconds] { #expect(shown[v] == [raw(v, q.present!), raw(v, q.after!)], "\(v)") }
        #expect(now.changes.allSatisfy { !$0.text.isEmpty } && now.ready && now.why == nil)
        #expect(g.screen.state.skills == Self.known) // Nothing has happened yet.
    }
    // @spec CLI-UI-094
    @Test func theButtonSaysWhyItIsOff() async throws {
        let (_, g, _) = try await open({ $0.insights = 16 }, paying(16)); g.rearrange()
        #expect(try !draft(g).ready && says(draft(g).why, "nothing", "changed"))
        g.mark(Item("dense")) // Wide memory needs it.
        #expect(try !draft(g).ready && says(draft(g).why, "Wide memory", "Dense layout"))
        g.mark(Item("dense")); for item in ["planes", "masks", "twin", "scaling"] { g.mark(Item(item)) }
        g.mark(Item("labs"))
        #expect(try !draft(g).ready && says(draft(g).why, "Twin machine", "Perfect scaling"))
        g.mark(Item("scaling"))
        #expect(try draft(g).ready && draft(g).why == nil && draft(g).left == 0)
        g.mark(Item("longBurst"))
        #expect(try !draft(g).ready && says(draft(g).why, "2 Insights"))
        if case .refused = await g.confirmRebuild() {} else { Issue.record("An impossible rebuild was confirmed") }
        #expect(g.screen.state.skills == Self.known)
    }
    // @spec CLI-UI-095
    @Test(arguments: [false, true]) func leavingChangesNothing(_ closes: Bool) async throws {
        let (p, g, _) = try await open(); g.rearrange(); g.mark(Item("wide"))
        #expect(try draft(g).ready)
        if closes { await g.closeSkills(); g.openSkills() } else { g.stopRearranging() }
        #expect(try g.tree().rearranging == nil && g.tree().canRearrange)
        await p.sync(g)
        #expect(g.screen.state.skills == Self.known && g.screen.state.rebuild && p.decided.isEmpty)
        g.rearrange(); #expect(try draft(g).marked.contains(Item("wide")))
    }
    // Pins: one rebuild for each stage (economy, Skills).
    // Pins the retained opportunity when no learned skill was dropped (Economy, rebuilds).
    // @spec CLI-TREE-015
    @Test func anAdditiveRebuildLeavesRearrangeAvailable() async throws {
        let (p, g, _) = try await open()
        let learned = g.screen.state.skills
        g.rearrange()
        g.mark(Item("longBurst"))
        #expect(try draft(g).ready)
        #expect(await g.confirmRebuild() == .saved)
        await p.sync(g)
        #expect(g.screen.state.skills.count == learned.count + 1)
        #expect(learned.allSatisfy { g.screen.state.skills.contains($0) })
        #expect(try g.tree().canRearrange)
        g.rearrange()
        #expect(try g.tree().rearranging != nil)
    }

    // @spec CLI-UI-096, CLI-UI-092
    @Test(arguments: [false, true]) func aConfirmedRebuildSaysWhenTheNextOneComes(_ last: Bool) async throws {
        let (p, g, _) = try await open { s in if last { let far = learning("supercomputer"); s.operations = far.operations; s.unlocks = far.unlocks; s.steps = far.steps; s.insights = far.insights; s.goal = far.goal; s.speed = far.speed; s.priceLevel = far.priceLevel } }
        g.rearrange(); g.mark(Item("wide")); g.mark(Item("longBurst"))
        #expect(await g.confirmRebuild() == .saved)
        let tree = try g.tree()
        #expect(tree.rearranging == nil && !tree.canRearrange && g.screen.state.skills == knows("dense", "longBurst", "labs"))
        #expect(last ? says(tree.message, "none", "era") : says(tree.message, "next stage"))
        await p.sync(g)
        #expect(p.decided.count == 1 && p.decided[0]["kind"] as? String == "rebuild" && Set(p.decided[0]["skills"] as? [String] ?? []) == ["dense", "longBurst", "labs"] && p.decided[0]["quotedInsights"] as? Int == 6)
        #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-UI-097
    @Test func theValuesFollowTheMachine() async throws {
        let (p, g, _) = try await open(); g.rearrange(); g.mark(Item("wide")); g.mark(Item("longBurst"))
        let before = try draft(g)
        #expect(try g.tree().branches.map(before.chosen) == g.tree().branches.map { b in b.places.flatMap(\.skills).filter { before.marked.contains($0.item) }.count } && g.tree().branches.map(before.chosen).reduce(0, +) == before.marked.count)
        let more = workshop { $0.skills = Self.known; $0.cores = 9000 }
        p.become(more); await p.connect(g)
        let now = try draft(g), q = try SkillsRules.quote(more, proposal("rebuild", skills: ["dense", "longBurst", "labs"]))
        #expect(now.marked == before.marked && now.changes != before.changes && now.ready)
        #expect(values(now.changes)[.operations] == [q.present!.rates.operationsMilli, q.after!.rates.operationsMilli])
    }
    // @spec CLI-UI-097, CLI-TREE-016
    @Test func marksThatAreNoLongerPossibleGoAway() async throws {
        let (p, g, _) = try await open(); g.rearrange(); g.mark(Item("notes")); g.mark(Item("refinement"))
        #expect(try draft(g).ready)
        p.become(workshop { $0.skills = Self.known; $0.upgrades = [] }); await p.connect(g) // Refinement has nothing to act on there.
        #expect(try draft(g).marked == Set(["dense", "wide", "labs", "notes"].map { Item($0) }))
        // Another device used the rebuild.
        p.become(workshop { $0.skills = knows("dense"); $0.rebuild = false }); await p.connect(g)
        #expect(try g.tree().rearranging == nil && !g.tree().canRearrange)
        #expect(try g.tree().message?.isEmpty == false)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct OrdersAndLabs {
    private func open(_ change: (inout MachineState) -> Void = { _ in }, _ c: SkillsCatalog = skills) async throws -> (Phone, Game) {
        let (p, g) = try await Phone.learner(workshop { $0.skills = knows("orders"); change(&$0) }, c); g.openSkills(); g.show(branch: "automation")
        return (p, g)
    }
    private func panel(_ g: Game) throws -> OrdersPanel { try #require(try g.branch("automation").orders, "the settings for orders are in their branch") }
    // @spec CLI-UI-098, CLI-UI-110
    @Test func aSentenceSaysWhatTheMachineWillDo() async throws {
        let (_, g) = try await open()
        #expect(OrdersPanel.reserves == [0, 1000, 2500, 5000, 7500])
        #expect(try panel(g).settings == OrderSettings())
        #expect(try g.tree().branches.map { $0.orders != nil } == [false, false, false, true] && panel(g).place == 0)
        #expect(try says(panel(g).text, "once an hour", "away", "designs", "upgrades", "parts", "50%"))
        g.change(orders: .init(parts: false, upgrades: true, designs: false, reserveBps: 2500))
        #expect(try says(panel(g).text, "upgrades", "25%") && !says(panel(g).text, "parts") && !says(panel(g).text, "designs"))
        g.change(orders: .init(reserveBps: 0))
        #expect(try says(panel(g).text, "parts") && !says(panel(g).text, "0%"))
        g.change(orders: .init(parts: false, upgrades: false, designs: false))
        #expect(try says(panel(g).text, "nothing will be ordered"))
        let c = adjusted { $0.tree[3].places[0][0].effects[0].bonus = 7200 }, (_, h) = try await open({ $0.skills = [.init(item: "orders", cost: 2, bonuses: [7200, 2500])] }, c)
        #expect(try says(panel(h).text, "2 hours"))
    }
    // @spec CLI-UI-098
    @Test func withoutTheSkillThereAreNoSettings() async throws {
        let (_, g) = try await open { $0.skills = [] }
        #expect(try g.branch("automation").orders == nil)
        #expect(try await g.learn("orders") == .saved)
        #expect(try g.branch("automation").orders?.settings == OrderSettings())
    }
    // @spec CLI-UI-099, CLI-EDIT-015, CLI-EDIT-016
    @Test func severalChangesAreOneDecision() async throws {
        let (p, g) = try await open(), final = OrderSettings(parts: false, reserveBps: 1000)
        g.change(orders: .init(parts: false)); g.change(orders: .init(reserveBps: 0)); g.change(orders: final)
        await p.play(g, 20); await p.sync(g)
        #expect(try p.decided.isEmpty && g.screen.state.orders == OrderSettings() && (panel(g).settings) == final) // Kept on screen while time passes.
        await g.closeSkills(); await p.sync(g)
        #expect(p.decided.count == 1 && p.decided[0]["kind"] as? String == "setOrders")
        #expect(g.screen.state.orders == final && p.contractProblems == [])
        g.openSkills(); await g.closeSkills() // Nothing changed.
        g.openSkills(); g.change(orders: .init()); g.change(orders: final); await g.closeSkills() // Changed and back.
        await p.sync(g)
        #expect(p.decided.count == 1)
    }
    // Pins: orders follow the settings in force when they are placed (economy, Automation while away).
    // @spec CLI-UI-099, CLI-SYNC-025, CLI-EDIT-020
    @Test func leavingTheAppSavesTheSettingsBeforeTheAbsence() async throws {
        let (p, g) = try await open(), none = OrderSettings(parts: false, upgrades: false, designs: false), before = g.screen.state
        g.change(orders: none)
        await g.enterBackground(); await p.sync(g)
        #expect(p.save.state.orders == none)
        p.clock.advance(4000); await g.enterForeground(); await g.idle()
        #expect(g.screen.state.orders == none)
        #expect((g.screen.state.cores, g.screen.state.memory, g.screen.state.supplies, g.screen.state.designs, g.screen.state.upgrades) == (before.cores, before.memory, before.supplies, before.designs, before.upgrades))
        #expect(p.decided.map { $0["kind"] as? String } == ["setOrders"])
    }
    // @spec CLI-UI-109, CLI-EDIT-012, CLI-EDIT-014, CLI-EDIT-017
    @Test(arguments: [true, false]) func openSettingsSurviveAnotherSaveIfItHasTheSkill(_ has: Bool) async throws {
        let (p, g) = try await open(), mine = OrderSettings(designs: false, reserveBps: 7500)
        g.change(orders: mine)
        p.cloud.saves[p.save.id]!.generation += 1
        p.become(workshop { $0.skills = has ? knows("orders", "autoclock") : knows("dense"); $0.cores = 3000 }); await p.connect(g)
        #expect(g.screen.state.cores == 3000)
        #expect(try g.branch("automation").orders?.settings == (has ? mine : nil))
        await g.enterBackground()
        await p.sync(g)
        #expect(p.decided.isEmpty)
        #expect(g.screen.state.orders == OrderSettings(), "A different generation needs review even if the skill survives")
    }
    // @spec CLI-EDIT-014, CLI-EDIT-015, CLI-EDIT-017
    @Test func changedCommittedSettingsWithinAGenerationAlsoRequireReview() async throws {
        let (p, g) = try await open()
        let other = OrderSettings(parts: false, reserveBps: 1000)
        g.change(orders: .init(designs: false))
        p.become(workshop { $0.skills = knows("orders"); $0.orders = other })
        await p.connect(g)
        try #require(g.screen.state.orders == other)
        await g.enterBackground()
        await p.sync(g)
        #expect(g.screen.state.orders == other)
        #expect(p.decided.isEmpty)
    }

    // @spec CLI-EDIT-014, CLI-EDIT-015, CLI-UI-099
    @Test func ordinaryRevisionWithoutAnOrderBaseChangeStillCommits() async throws {
        let (p, g) = try await open()
        let desired = OrderSettings(parts: false, reserveBps: 1000)
        g.change(orders: desired)
        p.become(workshop { $0.skills = knows("orders"); $0.cores = 3000 })
        await p.connect(g)
        try #require(g.screen.state.cores == 3000)
        await g.enterBackground()
        await p.sync(g)
        #expect(g.screen.state.orders == desired && p.decided.count == 1)
    }

    // @spec CLI-EDIT-018, CLI-UI-099
    @Test func simultaneousDoneAndBackgroundSendOneOrderDecision() async throws {
        let (p, g) = try await open(), desired = OrderSettings(parts: false, reserveBps: 1000)
        g.change(orders: desired)
        let done = Task { await g.closeSkills() }
        await g.enterBackground()
        await done.value
        await g.enterBackground()
        await p.sync(g)
        #expect(p.decided.compactMap { $0["kind"] as? String } == ["setOrders"])
        #expect(g.screen.state.orders == desired)
    }
    // Pins the economy rule that excess running levels survive a lost Lab slot.
    // @spec CLI-LAB-009, CLI-UI-102, CLI-LAB-006, CLI-PIC-010
    @Test func losingALabKeepsBothJobsAndBlocksNewStartsThroughTheFirstFinish() async throws {
        let state = workshop { $0.jobs = [Self.job("parallelism", 5, 100), Self.job("lithography", 1, 200)] }
        let (p, g) = try await Phone.learner(state)
        for n in [2, 1, 0] {
            #expect(g.screen.panel.running.count == n)
            let labs = try #require(g.screen.panel.picture?.labs)
            #expect(labs.count == max(1, n) && labs.filter { $0 }.count == n)
            let projects = g.screen.panel.projects
            #expect(!projects.isEmpty)
            #expect(projects.contains { $0.available } == (n == 0))
            if n > 0 { await p.play(g, 100) }
        }
    }
    private static func job(_ project: String, _ level: Int, _ due: Int) -> MachineState.Job { .init(startId: "job-\(project)-\(level)", feature: project, level: level, dueTick: due, paid: "1", bonusBps: 500) }
    // Pins: two labs can work on one project at consecutive levels (economy, Two labs).
    // @spec CLI-UI-102, CLI-UI-103
    @Test(arguments: [("parallelism", 5, "lithography", 1), ("parallelism", 5, "parallelism", 6)]) func bothRunningProjectsAreShown(_ a: String, _ m: Int, _ b: String, _ n: Int) async throws {
        let (p, g) = try await Phone.learner(workshop { $0.skills = knows("labs", "notes", "refinement", "secondLab"); $0.jobs = [Self.job(a, m, 300), Self.job(b, n, 900)] })
        let running = g.screen.panel.running
        #expect(running.map(\.feature) == [a, b] && running.map(\.level) == [m, n] && running.map(\.seconds) == [300, 900])
        for (r, seconds) in zip(running, [300, 900]) { #expect(says(r.spoken, r.name, "\(r.level)", Words.span(seconds))) }
        for project in g.screen.panel.projects where ![a, b].contains(project.feature) { #expect(project.busy && !project.available) }
        await p.play(g, 350)
        #expect(g.screen.panel.running.map(\.level) == [n] && g.screen.panel.projects.allSatisfy { !$0.busy })
    }
    // @spec CLI-UI-103, CLI-LAB-004
    @Test func aFreeLabTakesEveryOpenProject() async throws {
        let one = workshop { $0.skills = knows("labs", "notes", "refinement", "secondLab"); $0.jobs = [Self.job("parallelism", 5, 9000)] }, (p, g) = try await Phone.learner(one)
        #expect(g.screen.panel.projects.map(\.feature) == skills.research.map(\.feature))
        #expect(g.screen.panel.projects.allSatisfy { $0.available && !$0.busy })
        let next = try #require(g.screen.panel.projects.first { $0.feature == "parallelism" }), q = try SkillsRules.quote(one, proposal("startResearch", "parallelism"))
        #expect(next.price?.exact == q.price && next.seconds == q.seconds) // Level 6, because 5 is running.
        #expect(await g.tap(.research("parallelism", quoted: next.price!.exact)) == .saved)
        #expect(g.screen.state.jobs.map(\.level) == [5, 6]); await p.sync(g); #expect(p.contractProblems == [])
        // One lab that works is every lab.
        p.become(workshop { $0.jobs = [Self.job("parallelism", 5, 9000)] }); await p.connect(g)
        #expect(g.screen.panel.projects.allSatisfy { !$0.available && ($0.busy || $0.feature == "parallelism") })
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ReturningToAutomation {
    /// Leaves the app for some time and says what the engine did meanwhile.
    private func leave(_ s: MachineState, _ seconds: Int) async throws -> (ReturnSummary, [SkillsRules.Effect]) {
        let (p, g) = try await Phone.learner(s)
        await g.enterBackground(); p.clock.advance(Double(seconds)); await g.enterForeground()
        return (try #require(g.screen.summary), try SkillsRules.run([event(seconds, away: true)], from: s).1)
    }
    // Pins: orders buy designs, then upgrades, then parts (economy, Automation while away).
    // @spec CLI-TIME-021
    @Test(arguments: [3600, 7200 + 60]) func theSummaryListsWhatOrdersBought(_ seconds: Int) async throws {
        let s = workshop { $0.skills = knows("orders"); $0.designs = [] }, (summary, effects) = try await leave(s, seconds)
        let bought = Dictionary(grouping: effects.filter { $0.sourceId.hasPrefix("auto.orders.") }, by: \.targetId).mapValues { $0.reduce(0) { $0 + ($1.levels ?? 0) } }
        let names = skills.designs.filter { bought[$0.item] != nil }.map(\.name), upgrades = skills.upgrades.reduce(0) { $0 + (bought[$1.item] ?? 0) }
        try #require(names.count > 3 && upgrades > 0 && bought["core"] != nil && bought["memory"] != nil && bought["supply"] != nil)
        #expect(summary.orders.count == 5)
        let text = summary.orders.joined(separator: "\n")
        for name in names.prefix(3) { #expect(says(summary.orders.first, name)) }
        for name in names.dropFirst(3) { #expect(!says(text, name)) }
        #expect(says(summary.orders.first, "\(names.count - 3)"))
        for (part, word) in [("core", "core"), ("memory", "memory"), ("supply", "power suppl")] { let n = Amount(String(bought[part]!)); #expect(summary.orders.filter { says($0, word) && (says($0, n.short) || says($0, n.spoken)) }.count == 1, "\(part) \(n) \(summary.orders)") }
        #expect(says(summary.orders.last, Words.grouped(String(upgrades)), "upgrade"))
        #expect(summary.overclocks == nil && summary.steps == nil)
    }
    // @spec CLI-TIME-021
    @Test func whatOrdersDidNotBuyIsLeftOut() async throws {
        let only = workshop { $0.skills = knows("orders"); $0.designs = []; $0.orders = .init(parts: false, upgrades: false) }
        let (some, _) = try await leave(only, 3600)
        #expect(some.orders.count == 1)
        #expect(try await leave(workshop { $0.skills = knows("orders") }, 3599).0.orders.isEmpty)
        #expect(try await leave(workshop(), 3600).0.orders.isEmpty)
    }
    // Pins: with an interval of 2 hours Overclock starts after 1, 3, 5 and 7 hours (economy, Automation while away).
    // @spec CLI-TIME-022
    @Test(arguments: [(3599, nil), (3600, "once"), (3 * 3600 + 5, "2 times")] as [(Int, String?)]) func theSummaryCountsAutomaticOverclocks(_ seconds: Int, _ often: String?) async throws {
        let (summary, _) = try await leave(workshop { $0.skills = knows("orders", "autoclock"); $0.orders = .init(parts: false, upgrades: false, designs: false); $0.upgrades = [bought("cooler", 24)] }, seconds)
        if let often { #expect(says(summary.overclocks, "Overclock", often)) } else { #expect(summary.overclocks == nil) }
        #expect(summary.orders.isEmpty)
    }
    // @spec CLI-TIME-023
    @Test func theSummaryNamesTheHighestStepAndAllInsights() async throws {
        let s = learning("adder") { $0.operations = justBefore("adder", 2); $0.cores = 100 }, (summary, effects) = try await leave(s, 600), reached = effects.filter { $0.kind == "step" }
        try #require(reached.map(\.sourceId) == ["adder.2", "adder.3"])
        #expect(says(summary.steps, "Adder III", "3 Insights") && !says(summary.steps, "Adder II "))
        #expect(try await leave(learning("adder"), 60).0.steps == nil)
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct SkillsOnTwoDevices {
    /// A phone that opens a save which another device has played, before the server has answered. The other device then goes on.
    private func opening(_ state: MachineState, meanwhile: MachineState?) async throws -> (Phone, Game) {
        let (p, first) = try await Phone.learner(state)
        p.cloud.playElsewhere(p.save.id, [event(5)]); await p.connect(first)
        await first.enterBackground(); await first.idle()
        if let meanwhile { p.become(meanwhile) }
        p.cloud.hold("GET /v1/sync"); p.cloud.forget()
        return (p, try await p.launch())
    }
    // @spec CLI-SYNC-030
    @Test func aDecisionWaitsAMomentForTheNewerSave() async throws {
        let (p, g) = try await opening(workshop(), meanwhile: workshop { $0.skills = knows("dense"); $0.cores = 3000 }), tap = Tap.learn(Item("longBurst"), quoted: 2)
        let waiting = Task { await g.tap(tap) }
        try await until { g.screen.held == tap }
        #expect(g.screen.held == tap && g.screen.state.skills.isEmpty)
        p.cloud.release("GET /v1/sync")
        #expect(await waiting.value == .saved)
        #expect(g.screen.held == nil && g.screen.state.skills == knows("dense", "longBurst") && g.screen.state.cores == 3000)
        await p.sync(g)
        #expect(g.screen.status == .synced && p.save.conflicts.isEmpty && p.decided.count == 1)
    }
    // @spec CLI-SYNC-030
    @Test func withoutAnAnswerTheDecisionIsCarriedOutAfterASecond() async throws {
        let (p, g) = try await opening(workshop(), meanwhile: nil), tap = Tap.learn(Item("dense"), quoted: 2), start = p.clock.continuous
        let waiting = Task { await g.tap(tap) }
        try await until { g.screen.held == tap && p.clock.wakes(in: 1) } // The clock may only move once the second is being counted.
        #expect(g.screen.held == tap)
        p.clock.advance(1.01)
        #expect(await waiting.value == .saved)
        #expect(g.screen.held == nil && g.screen.state.skills == knows("dense") && p.clock.continuous - start < 1.5)
        #expect(await g.tap(.overclock) == .saved) // Only the first moment waits.
        p.cloud.release("GET /v1/sync")
    }
    // @spec CLI-SYNC-030
    @Test(arguments: [true, false]) func nothingWaitsWithoutAReason(_ alone: Bool) async throws {
        // Either no other device ever played this save, or there is no connection.
        let p: Phone, g: Game
        if alone { let q = Phone(); q.offerSkills(); let first = try await q.launchSynced(); _ = await first.tap(.overclock); await q.sync(first); await first.enterBackground(); await first.idle(); q.cloud.hold("GET /v1/sync"); p = q; g = try await q.launch() }
        else { let (q, first) = try await Phone.learner(workshop()); q.cloud.playElsewhere(q.save.id, [event(5)]); await q.connect(first); await first.enterBackground(); q.connection = .none; p = q; g = try await q.launch() }
        #expect(await g.tap(.plan(order: ["parallelism"], ceiling: "1")) != .notSaved && g.screen.held == nil)
        if !alone { #expect(await g.tap(.learn(Item("dense"), quoted: 2)) == .saved && g.screen.state.skills == knows("dense")) }
        p.cloud.release("GET /v1/sync")
    }
    // @spec CLI-SYNC-031
    @Test(arguments: [true, false]) func aHeldDecisionThatNoLongerFitsChargesNothing(_ bought: Bool) async throws {
        // The other device learned the same skill, or bought the core that was tapped here.
        let now = workshop { if bought { $0.cores = 2001 } else { $0.skills = knows("dense") } }, (p, g) = try await opening(workshop(), meanwhile: now)
        let row = try g.line(.core), tap = bought ? Tap.buy(.core, quoted: row.price!.exact) : .learn(Item("dense"), quoted: 2)
        let waiting = Task { await g.tap(tap) }
        try await until { g.screen.held == tap }
        #expect(g.screen.held == tap); p.cloud.release("GET /v1/sync")
        let outcome = await waiting.value
        #expect(g.screen.held == nil)
        if bought { #expect(try outcome == .priceChanged(to: g.line(.core).price!.exact) && g.line(.core).price != row.price) } else if case .refused = outcome {} else { Issue.record("\(outcome)") }
        #expect((g.screen.state.cores, g.screen.state.skills) == (now.cores, now.skills))
        await p.sync(g); #expect(p.decided.isEmpty)
    }
    // @spec CLI-REV-017
    @Test func aComparisonShowsInsightsSkillsAndEveryProject() async throws {
        let (p, g) = try await Phone.inConflict(), id = p.save.conflicts[0]; p.offerSkills()
        let jobs = [MachineState.Job(startId: "a", feature: "parallelism", level: 5, dueTick: 900, paid: "1", bonusBps: 500), .init(startId: "b", feature: "cooling", level: 2, dueTick: 900, paid: "1", bonusBps: 500)]
        p.cloud.conflicts[id]!["cloud"] = p.cloud.branch("cloud", "cloud", workshop { $0.skills = knows("labs", "notes", "refinement", "secondLab"); $0.jobs = jobs }, purchases: 1, rules: skills)
        p.cloud.conflicts[id]!["proposed"] = p.cloud.branch("proposed", "proposed", building("workstation"), purchases: 1, rules: designs)
        let r = try await g.openReview(), cloud = try #require(r.versions.first), older = try #require(r.versions.last)
        #expect((cloud.insights, cloud.skills) == (22, 4))
        #expect(cloud.jobs.count == 2 && says(cloud.jobs.first, "Parallelism", "5") && says(cloud.jobs.last, "Cooling", "2"))
        #expect(older.insights == nil && older.skills == nil && older.olderRules != nil)
    }
}

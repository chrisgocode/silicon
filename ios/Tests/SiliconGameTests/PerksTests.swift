import Foundation
import Testing
@testable import SiliconGame

/// The newest list, daily.1, as the app ships it, and the same without perks.
private let list: NetworksCatalog = { var c = try! JSONDecoder().decode(NetworksCatalog.self, from: Catalog.bundled().last!); c.minimumBuild = rising.minimumBuild; return c }()
private let bare: NetworksCatalog = { var c = list; c.perks = nil; c.catalogId = "tree.2"; return c }()
private func edited(_ change: (inout NetworksCatalog) -> Void) -> NetworksCatalog { var c = list; change(&c); return c }
private func rules(_ c: NetworksCatalog = list) throws -> Rules { try Rules(engine: shippedEngine(), catalog: canonical(c)) }
private func tree(_ s: MachineState, _ c: NetworksCatalog = list) throws -> SkillTree { let r = try rules(c); return try Skills(s: s, c: #require(r.catalog.growth), rules: r).tree(TreeView()) }
private func owns(_ item: String, _ level: Int, cost: Int? = nil) -> MachineState.Learned { let k = list.perks!.kinds.first { $0.item == item }!; return .init(item: item, cost: cost ?? (0..<level).reduce(0) { $0 + k.price(after: $1, tens: false) }, bonuses: k.effects.map(\.bonus), level: level) }
/// A machine with so many Insights to spend. What the steps have paid beyond that went into its first skill.
private func machine(_ stage: String = "neuralNetwork", _ step: Int = 1, left: Int = 100, _ perks: [MachineState.Learned] = []) -> MachineState {
    networked(stage, step, list) { s in
        let spent = (perks + (s.networks!.pairs ?? [])).reduce(0) { $0 + $1.cost } + s.outposts.reduce(0) { $0 + $1.cost }
        s.insights = max(s.insights, spent + left + 2); s.skills = masters("dense") + perks; s.skills[0].cost = s.insights - spent - left
        s.research = [studied("parallelism", 9)]
    }
}
private func card(_ t: SkillTree, _ name: String) throws -> PerkCard { try #require(t.perks.first { $0.name == name }) }

@Suite(.timeLimit(.minutes(1))) struct PerkCards {
    // Pins: perks open with Neural Network (economy, Perks).
    // @spec CLI-PERK-001, CLI-PERK-003, CLI-PERK-014
    @Test func thePageNamesItsStageUntilTheFirstPerk() throws {
        let early = try tree(machine("quantumComputer", 5)); #expect(early.perksWait == "Neural Network" && early.payable == 0 && early.perks.count == 10)
        #expect(early.perks.allSatisfy { if case .waits("Opens with", _) = $0.standing { $0.closed } else { false } }, "\(early.perks.map(\.standing))")
        #expect(try tree(machine()).perksWait == nil); let none = try tree(networked("neuralNetwork", 1, bare), bare); #expect(none.perks.isEmpty && none.perksWait == nil)
        #expect(try tree(machine()).perks.map(\.name) == ["Operations", "Cycles", "Parts", "Overclock", "Away", "Research", "Jobs", "Companions", "Outposts", "Universes"])
    }
    // Pins: prices 4, 5, 7 and two levels for each stage (economy, Prices and How far a perk goes).
    // @spec CLI-PERK-003, CLI-PERK-004, CLI-PERK-009
    @Test func eachCardSaysWhatComesNext() throws {
        let fresh = try tree(machine()), first = try card(fresh, "Operations"), later = try card(fresh, "Companions")
        #expect(first.standing == .open && first.price == 4 && first.levels == "Lv 0" && first.now == nil && first.next == "+20%" && !first.closed)
        #expect(first.spoken == "Operations. Level 0. Operations plus 20%. Costs 4 Insights.")
        #expect(later.standing == .waits(title: "Opens with", for: "Artificial Intelligence") && later.closed && later.spoken.hasSuffix("Opens with Artificial Intelligence."))
        #expect(try card(fresh, "Universes").standing == .waits(title: "Opens with", for: "Galactic Intelligence II"))
        let two = try card(tree(machine("neuralNetwork", 5, [owns("perkOperations", 2)])), "Operations")
        #expect(two.standing == .waits(title: "Next level with", for: "Artificial Intelligence") && two.now == "+44%" && two.next == "+73%" && two.price == 7)
        let short = try card(tree(machine(left: 4, [owns("perkOperations", 1)])), "Operations")
        #expect(short.standing == .short && short.price == 5 && short.spoken.hasSuffix("Costs 5 Insights, 1 Insight missing."))
        let end = try tree(machine("digitalSingularity", 5, left: 100_000, [owns("perkJobs", 15), owns("perkOperations", 40)]))
        let full = try card(end, "Jobs"), far = try card(end, "Operations")
        #expect(full.standing == .most && full.levels == "Lv 15/15" && full.next == nil && full.spoken.hasSuffix("Last level."))
        #expect(far.now?.hasPrefix("×1.47") == true && far.standing == .short, "\(far)")
    }
    // @spec CLI-PERK-004
    @Test func theLastStagesWaitForTheEnding() throws {
        let s = machine("digitalSingularity", 1, left: 900_000, [owns("perkCycles", 34)])
        #expect(try card(tree(s), "Cycles").standing == .waits(title: "Next level with", for: "Digital Singularity V"))
    }
    // @spec CLI-PERK-002, CLI-PERK-010
    @Test func theKeyCountsWhatCanBePaidAndSkillsCountWithoutPerks() throws {
        let none = try tree(machine(left: 3)), some = try tree(machine(left: 4)), all = try tree(machine(left: 50)), had = try tree(machine(left: 50, [owns("perkAway", 1)]))
        #expect([none, some, all].map(\.payable) == [0, 2, 7], "\(all.perks.map(\.spoken))"); #expect(had.learned == all.learned)
        // Everything that the tree sells for so little is learned already, so the mark stands for a perk.
        var s = machine(left: 4); s.skills += list.tree.flatMap { $0.places.flatMap { $0 } }.filter { $0.cost < 40 && $0.item != "dense" }.map { .init(item: $0.item, cost: 0, bonuses: $0.effects.map(\.bonus)) }
        let r = try rules(), says = try Skills(s: s, c: #require(r.catalog.growth), rules: r).summary(); #expect(says?.affordable == true && says?.spoken.hasSuffix("You can buy a perk.") == true, "\(says?.spoken ?? "")")
    }
    // @spec CLI-PERK-012
    @Test func aPerkWithoutAPictureSaysWhatItRaises() throws {
        let c = edited { c in var k = c.perks!.kinds[0]; k.item = "perkNew"; k.name = "New"; c.perks!.kinds.append(k) }, new = try card(tree(machine(), c), "New")
        #expect(new.icon == "gem" && new.about == "Operations" && new.standing == .open); #expect(try tree(machine(), c).perks.dropLast().allSatisfy { $0.about == nil && $0.icon != "gem" } )
    }
    // Pins: ten levels of 10% add up for outposts, as the engine counts them (economy, The list).
    // @spec CLI-PERK-003
    @Test func outpostsAddUpAndTheirPageKnowsIt() throws {
        #expect(Words.gain("climbSpeed", 1000, 10) == "+100%" && Words.gain("cycles", 1000, 10) == "+159%" && Words.gain("operations", 2000, 13) == "×10.7")
        let s = machine("lunarGrid", 1, [owns("perkOutposts", 2)]); #expect(Growth(list).points("climbSpeed", s) == 2000)
    }
}
@MainActor @Suite(.timeLimit(.minutes(1))) struct BuyingPerks {
    // @spec CLI-PERK-005, CLI-PERK-011
    @Test func aTapBuysOneLevelAtThePriceOnTheCard() async throws {
        let (p, g) = try await Phone.networker(machine(), list); g.openSkills(); g.show(perks: true)
        let first = try card(#require(g.screen.tree), "Cycles"); #expect(await g.tap(.learn(first.item, quoted: first.price)) == .saved)
        let next = try card(#require(g.screen.tree), "Cycles"); #expect(next.level == 1 && next.price == 5 && g.perksShown)
        #expect(await g.tap(.learn(first.item, quoted: first.price)) == .priceChanged(to: "5"), "the old price buys nothing"); #expect(g.screen.state.skills.last?.level == 1)
        #expect(await g.tap(.learn(next.item, quoted: next.price)) == .saved); #expect(g.screen.state.skills.last == owns("perkCycles", 2))
        await g.closeSkills(); g.openSkills(); #expect(g.perksShown, "Skills returns to the page that was shown last")
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-PERK-013
    @Test func aStageNamesThePerksItOpens() async throws {
        let goal = { (stage: String) in rungs(list).first { $0.stage == stage && $0.number == 1 }!.operations }
        for (stage, before, text) in [("neuralNetwork", "quantumComputer", "Perks are open"), ("artificialIntelligence", "neuralNetwork", "New perk · Companions"), ("generalIntelligence", "artificialIntelligence", nil)] as [(String, String, String?)] {
            let last = rungs(list).last { $0.stage == before }!.number
            let (p, g) = try await Phone.networker(networked(before, last, list) { $0.operations = Digits.subtract(goal(stage), "1") }, list); await p.play(g, 3, step: 1)
            #expect(g.screen.card?.perks == text && g.screen.card != nil, "\(stage)")
        }
    }
    // A crown or a perk costs more in all than its next level, and a swap has to name both.
    // @spec CLI-UI-092, CLI-TREE-047, ECO-PERK-007
    @Test func aSwapKeepsCrownsAndPerks() async throws {
        let c = list, every = c.tree.flatMap(\.places), crown = every.first { $0[0].levelBps != nil }![0]
        let plain = c.tree[0].places.filter { $0[0].levelBps == nil }.map { $0[0] }
        let s = networked("digitalSingularity", 5, c) { s in
            s.skills = plain.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } + [.init(item: crown.item, cost: crown.cost + crown.price(after: 1), bonuses: crown.effects.map(\.bonus), level: 2), owns("perkJobs", 3)]
            s.rebuild = true; s.insights = max(s.insights, s.skills.reduce(0) { $0 + $1.cost } + 50)
        }
        let (_, g) = try await Phone.networker(s, c); g.openSkills()
        let row = try #require(g.screen.tree?.branches.flatMap(\.places).flatMap(\.skills).first { $0.swap?.ready == true }), swap = try #require(row.swap)
        #expect(await g.tap(.swap(swap.skills, quoted: swap.cost), checking: .skill(row)) == .saved)
        #expect(g.screen.state.skills.contains { $0.item == row.item.rawValue } && g.screen.state.skills.suffix(2).map(\.level) == [2, 3])
    }
}

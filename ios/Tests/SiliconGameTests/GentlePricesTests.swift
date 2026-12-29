import Foundation
import Testing
@testable import SiliconGame

/// The published rules with levels that compound.
private let gentle: SkillsCatalog = { var c = try! JSONDecoder().decode(SkillsCatalog.self, from: Catalog.bundled().last!); c.minimumBuild = skills.minimumBuild; return c }()
private let rich = String(repeating: "9", count: 60)

@MainActor @Suite(.timeLimit(.minutes(1))) struct GentlePrices {
    private func shop(_ change: (inout MachineState) -> Void = { _ in }) async throws -> (Phone, Game) {
        try await Phone.learner(learning("server", 1, gentle) { $0.cores = 50; $0.memory = 60; $0.supplies = 40; $0.cycles = rich; change(&$0) }, gentle)
    }
    private func own(_ item: String, _ level: Int) -> MachineState.Installed { .init(item: item, level: level, bonus: gentle.upgrades.first { $0.item == item }!.points(level)) }

    // Pins: the newest catalog in the app is the published one (content, distribution).
    // @spec CAT-DIST-007
    @Test func theAppShipsTheGentlerPricesAsPublished() throws {
        let shipped = try Catalog.bundled(), published = try Data(contentsOf: repository.appendingPathComponent("engine/catalogs/machines.4.json"))
        #expect(digest(shipped.last!) == digest(published))
        #expect(gentle.catalogId == "machines.4" && gentle.upgrades.filter { $0.compounds == true }.count == 10)
        // Reading and writing it changes nothing, or a save could not be checked against it.
        #expect(try digest(canonical(JSONDecoder().decode(SkillsCatalog.self, from: published))) == digest(published))
    }
    // @spec CLI-UI-118
    @Test(arguments: [1, 7, 100, 1000]) func theAppCountsLevelsLikeTheEngine(_ levels: Int) throws {
        var s = learning("server", 1, gentle); s.cycles = "1" + String(repeating: "0", count: 170)
        for u in gentle.upgrades where levels <= u.limit {
            let price = try #require(try SkillsRules.quote(s, .init(kind: "buy", item: u.item, quotedCost: nil, ceiling: nil, levels: levels), gentle).price)
            let after = try SkillsRules.run([.init(eventId: "a", deltaSeconds: 0, activity: "active", action: .init(kind: "buy", item: u.item, quotedCost: price, ceiling: nil, levels: levels))], from: s, catalog: gentle).0
            #expect(after.bonus(Item(u.item)) == u.points(levels), "\(u.item)")
        }
    }
    // Ten levels of 2% give 21.86%, and a hundred give 7.22 times as much. Fractions are dropped.
    // @spec CLI-UI-118
    @Test func aRowSaysWhatItsLevelsGiveTogether() async throws {
        let (_, g) = try await shop()
        #expect(try g.line(Item("clock")).brief == "+2% Cores" && g.line(Item("branch")).brief == "+1% Ops/s")
        g.buy(.ten)
        #expect(try g.line(Item("clock")).brief == "+21% Cores" && g.line(Item("voltage")).brief == "+20% Overclock")
        g.buy(.hundred)
        #expect(try g.line(Item("clock")).brief == "Cores ×7.22")
    }
    // @spec CLI-UI-118
    @Test func aRowSaysWhatIsOwnedAsAFactorOnceItIsMoreThanTwice() async throws {
        let (_, g) = try await shop { $0.upgrades = [self.own("clock", 10), self.own("branch", 300), self.own("bandwidth", 300)] }
        #expect(try g.line(Item("clock")).now == "+21% now")
        #expect(try g.line(Item("branch")).now == "×19.7 now")
        #expect(try g.line(Item("bandwidth")).now == "×379 now")
    }
    // Pins: levels rise to what their points are worth (economy, Levels that compound).
    // @spec CAT-MIG-023, CAT-MIG-016, CAT-MIG-022
    @Test(arguments: [false, true]) func theMoveSaysThatLevelsCostLess(_ elsewhere: Bool) async throws {
        let (p, g) = try await Phone.learner(learning("server") { $0.cores = 50; $0.memory = 60; $0.supplies = 40; $0.upgrades = [bought("clock", 60)] }), rate = g.screen.panel.rate
        p.offerSkills(gentle, from: ["machines.3"])
        if elsewhere { p.cloud.saves[p.save.id]!.catalog = gentle; p.become(try SkillsRules.run([], from: p.save.state, catalog: gentle).0) }
        await p.connect(g)
        let text = try #require(g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } }.first)
        #expect(says(text, "Upgrade levels cost less now", "match their strength", "nothing else was taken") && !says(text, "Clock speed"), "\(text)")
        #expect(g.screen.state.level(Item("clock")) == 99)
        #expect(Digits.atLeast(g.screen.panel.rate.exact, rate.exact))
    }
    // @spec CAT-MIG-025, CAT-MIG-024
    @Test(arguments: [(true, false), (false, false), (true, true)]) func theMoveSaysThatPlansNeedASkill(_ plan: Bool, _ learned: Bool) async throws {
        let (p, g) = try await Phone.learner(learning("server") { $0.cores = 50; if learned { $0.skills = knows("labs") }; if plan { $0.plan = .init(order: ["parallelism"], ceiling: "5") } })
        p.offerSkills(gentle, from: ["machines.3"]); await p.connect(g)
        let text = try #require(g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } }.first)
        #expect(says(text, "needs the skill Faster labs") == !learned && says(text, "Yours keeps running") == (plan && !learned), "\(text)")
        #expect(says(text, plan ? "Nothing was taken away" : "Nothing else was taken away"))
        #expect((g.screen.state.plan != nil) == plan && g.screen.panel.plan?.locked == !plan)
    }
    // @spec CAT-MIG-025, CLI-UI-031
    @Test func aPlanFromOlderRulesNeedsTheSkillNow() async throws {
        let p = Phone(); p.offerSkills(gentle); let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = designs; p.become(building("computer") { $0.plan = .init(order: ["parallelism"], ceiling: "5") }); await p.connect(g)
        let text = g.screen.card?.text ?? ""
        #expect(g.screen.state.stateVersion == 4 && g.screen.state.plan == nil)
        #expect(says(text, "turned off", "needs the skill Faster labs", "Nothing else was taken away"), "\(text)")
    }

    // MARK: Automatic research

    // @spec CLI-UI-119, ECO-PLAN-015
    @Test func theLabNamesTheSkillForPlansUntilItIsLearned() async throws {
        let (_, g) = try await shop(), plan = try #require(g.screen.panel.plan)
        #expect(plan.locked && plan.needs == .init(item: Item("labs"), name: "Faster labs") && says(plan.text, "needs the skill Faster labs"))
        #expect(Brief.plan(plan, g.screen.panel.projects) == "Auto research")
        #expect(await g.tap(.plan(order: ["parallelism"], ceiling: "5")) == .refused("This is not unlocked yet."))
        #expect(await g.tap(.learn(Item("labs"), quoted: 2)) == .saved)
        let open = try #require(g.screen.panel.plan)
        #expect(!open.locked && open.needs == nil && Brief.plan(open, g.screen.panel.projects) == "Auto research · Off")
        #expect(await g.tap(.plan(order: ["parallelism"], ceiling: "5")) == .saved)
    }
    // @spec CLI-UI-119, ECO-PLAN-017
    @Test func aPlanFromBeforeTheSkillCanBeChanged() async throws {
        let (_, g) = try await shop { $0.plan = .init(order: ["parallelism"], ceiling: "5") }, plan = try #require(g.screen.panel.plan)
        #expect(!plan.locked && plan.needs?.name == "Faster labs")
        #expect(await g.tap(.plan(order: ["lowPower"], ceiling: "7")) == .saved)
        #expect(await g.tap(.stopPlan) == .saved && g.screen.panel.plan?.locked == true)
    }
    // @spec CLI-UI-119
    @Test func theSkillIsShownInItsOwnBranch() async throws {
        let (_, g) = try await shop(); g.openSkills(); g.show(skill: Item("labs"))
        #expect(g.screen.tree?.open == "intelligence")
    }
    // @spec CLI-UI-120
    @Test func theSkillSaysThatItBringsAutomaticResearch() async throws {
        let (_, g) = try await shop(); g.openSkills()
        let rows = try #require(g.screen.tree).branches.flatMap(\.places).flatMap(\.skills), row = try #require(rows.first { $0.item == Item("labs") })
        #expect(row.brief.hasSuffix(", Auto research") && says(row.about, "automatic research") && says(row.spoken, "automatic research"))
        #expect(rows.filter { says($0.brief, "Auto research") }.count == 1)
        let (_, old) = try await Phone.learner(learning("server")); old.openSkills()
        #expect(old.screen.tree?.branches.flatMap(\.places).flatMap(\.skills).contains { says($0.brief, "Auto research") } == false && old.screen.panel.plan?.needs == nil)
    }
    // @spec CLI-UI-121, ECO-PLAN-016
    @Test(arguments: [true, false]) func aRebuildSaysThatAutomaticResearchStops(_ plan: Bool) async throws {
        let (_, g) = try await shop { $0.skills = knows("dense", "labs"); $0.rebuild = true; if plan { $0.plan = .init(order: ["parallelism"], ceiling: "5") } }; g.openSkills(); g.rearrange()
        #expect(g.screen.tree?.rearranging?.stopsResearch == false)
        g.mark(Item("labs"))
        #expect(g.screen.tree?.rearranging?.stopsResearch == plan)
        #expect(await g.confirmRebuild() == .saved && g.screen.state.plan == nil && g.screen.panel.plan?.locked == true)
    }
    // @spec CAT-MIG-023
    @Test func theMoveSaysNothingAboutLevelsWithoutAny() async throws {
        let (p, g) = try await Phone.learner(learning("adder", 2) { $0.cores = 5 })
        p.offerSkills(gentle, from: ["machines.3"]); await p.connect(g)
        let text = g.screen.notices.compactMap { if case .rulesChanged(let what) = $0 { what.joined(separator: "\n") } else { nil } }.joined()
        #expect(!text.isEmpty && !says(text, "cost less"), "\(text)")
    }
}

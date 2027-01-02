import Foundation
import Testing
@testable import SiliconGame

private func shipped(_ id: String) -> NetworksCatalog { var c = try! JSONDecoder().decode(NetworksCatalog.self, from: Catalog.bundled().first { String(decoding: $0.prefix(400_000), as: UTF8.self).contains("\"catalogId\":\"\(id)\"") }!); c.minimumBuild = rising.minimumBuild; return c }
private let list = shipped("season.1"), bare = shipped("daily.1")
private typealias Daily = MachineState.Networks.Daily
private typealias Pass = MachineState.Networks.Pass
private func rules(_ c: NetworksCatalog = list) throws -> Rules { try Rules(engine: shippedEngine(), catalog: canonical(c)) }
private func goal(_ item: String, _ need: Int, _ done: Int = 0) -> Daily.Goal { .init(item: item, need: "\(need)000", done: done == 0 ? "0" : "\(done)000") }
/// A machine in its season. A week began two days before its clock did. One Overclock finishes a goal.
private func machine(_ stage: String = "server", goals: Int = 0, _ rewards: [Daily.Prize] = [], weeks: Int? = 4, number: Int = 1, medals: [Int] = [], shift: Int? = 2 * 86_400, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked(stage, 1, list) { s in
        s.cycles = "9" + String(repeating: "0", count: 30)
        var d = Daily(); d.shift = shift; if shift != nil { d.goals = [goal("overclocks", 1), goal("parts", 100)] }; s.networks!.daily = d
        var p = Pass(); (p.goals, p.rewards, p.weeks, p.number, p.medals) = (goals, rewards, shift == nil ? nil : weeks, number, medals); s.networks!.pass = p; change(&s)
    }
}
private func hub(_ s: MachineState, _ c: NetworksCatalog = list) throws -> Hub { try Hub(s, rules(c), update: false) }
private func tile(_ h: Hub) throws -> HubTile { try #require(h.tiles.first { $0.system == .season }) }
@MainActor private func said(_ g: Game) -> [String] { g.screen.notices.compactMap { if case .extras(let text) = $0 { text } else { nil } } }

@Suite(.timeLimit(.minutes(1))) struct SeasonPages {
    // @spec CLI-PASS-001, CLI-PASS-002, CLI-HUB-002, CLI-HUB-004
    @Test func theRowStandsBelowDailyWhateverItsState() throws {
        let now = try hub(machine(goals: 57)), t = try tile(now), early = try tile(hub(machine("processor", shift: nil))), old = try Hub(networked("server", 1, bare), rules(bare), update: false)
        #expect(now.tiles.map(\.system) == [.jobs, .challenge, .breakthroughs, .automation, .companions, .outposts, .universes, .daily, .season])
        #expect(t.line == "Copper, level 22" && t.more == "26 days left" && t.material == "copper" && abs((t.share ?? 0) - 0.44) < 0.001 && !t.ready && !t.closed, "\(t)"); #expect(t.spoken == "Season. Copper, level 22 of 50. 26 days left.")
        #expect(early.closed && early.line == "Computer" && early.spoken == "Season, closed. Opens with Computer."); #expect(try tile(old).closed && tile(old).line == "After next sync" && old.season.closed?.contains("come with the next sync") == true)
    }
    // @spec CLI-HUB-008, CLI-PASS-001
    @Test func onlyARewardMarksTheRow() throws {
        let t = try tile(hub(machine(goals: 2, [.init(at: 1, cycles: "5000")]))); #expect(t.ready && t.spoken.hasPrefix("Season, a reward is ready. Copper, level 1 of 50."))
    }
    // Pins: two goals for each of the first ten levels and three for each of the other forty (economy, Season pass).
    // @spec CLI-PASS-005, CLI-PASS-014
    @Test func theHeadCountsTheGoalsOfTheLevel() throws {
        for (goals, level, have, need, next) in [(0, 0, 0, 2, "2 goals to level 1"), (1, 0, 1, 2, "1 goal to level 1"), (19, 9, 1, 2, "1 goal to level 10"), (20, 10, 0, 3, "3 goals to level 11"), (139, 49, 2, 3, "1 goal to level 50"), (140, 50, 0, 3, "3 goals to more Cycles"), (145, 50, 2, 3, "1 goal to more Cycles")] {
            let p = try hub(machine(goals: goals, medals: goals >= 140 ? [1] : [])).season; #expect(p.level == level && p.have == have && p.need == need && p.next == next, "\(goals): \(p.level) \(p.have) \(p.need) \(p.next)")
        }
        let p = try hub(machine(goals: 57, weeks: 1, number: 2, shift: 6 * 86_400 + 3600)).season; #expect(p.days == "23h left" && p.spoken == "Cobalt season. Level 22 of 50. 3 goals to level 23. 23 hours left.", "\(p.days) \(p.spoken)")
        #expect(try hub(machine(weeks: 1, shift: 5 * 86_400)).season.days == "1 day left" || hub(machine(weeks: 1, shift: 5 * 86_400 - 60)).season.days == "2 days left")
    }
    // @spec CLI-PASS-006, CLI-PASS-007, CLI-PASS-010, CLI-PASS-014
    @Test func everyLevelIsARowWithItsReward() throws {
        let s = machine(goals: 30, [.init(at: 12, cycles: "7000000"), .init(at: 10, insights: 1)].sorted { $0.at < $1.at }), p = try hub(s).season, now = try #require(try rules().present(s).extra?.pass)
        #expect(p.rows.map(\.at) == Array(1...50)); #expect(p.rows.filter { $0.reward == .insights }.map(\.at) == [5, 10, 15, 20, 25, 30, 35, 40, 45]); #expect(p.rows[49].reward == .medal && p.rows[49].spoken == "Level 50. Copper medal.")
        #expect(p.rows[8].standing == .taken && p.rows[8].text.isEmpty && p.rows[8].spoken == "Level 9. Cycles, taken."); #expect(p.rows[9].spoken == "Level 10. 1 Insight, ready." && p.rows[11].text == "7\u{A0}K" && p.rows[11].spoken == "Level 12. 7\u{A0}K Cycles, ready.")
        #expect(p.rows[10].standing == .taken); #expect(p.rows[13].standing == .ahead && p.rows[13].text == Amount(milli: now.cycles).short && p.rows[14].text == String(now.insights) && now.insights == rungs(list).first { $0.stage == "server" }!.insights)
        #expect(p.opens == 10 && p.waiting.map(\.at) == [10, 12]); #expect(try hub(machine(goals: 30)).season.opens == 13 && hub(machine()).season.opens == 1)
    }
    // @spec CLI-PASS-009, CLI-PASS-010
    @Test func afterTheLastLevelTheRewardsGoOn() throws {
        let p = try hub(machine(goals: 150, [.init(at: 52, cycles: "5000"), .init(at: 53, cycles: "6000")], medals: [1])).season
        #expect(p.rows.suffix(4).map(\.at) == [50, 52, 53, 54] && p.rows.suffix(4).map(\.standing) == [.taken, .waits, .waits, .ahead] && p.rows[49].spoken == "Level 50. Copper medal, taken."); #expect(p.opens == 52 && p.rows.last?.spoken.hasPrefix("Reward after level 50. ") == true)
        #expect(try hub(machine(goals: 140, medals: [1])).season.rows.map(\.at) == Array(1...51))
    }
    // @spec CLI-PASS-013
    @Test func aMedalStandsForEveryFullSeason() throws {
        #expect(try hub(machine(number: 14, medals: [1, 3, 13])).season.medals.map(\.spoken) == ["Copper medal, season 1", "Jade medal, season 3", "Copper medal, season 13"]); #expect(try hub(machine()).season.medals.isEmpty)
    }
    // @spec CLI-PASS-015
    @Test func everyMaterialHasItsColorsAndANewOneThoseOfInsights() throws {
        func light(_ hex: Int) -> Double { [(16, 0.2126), (8, 0.7152), (0, 0.0722)].reduce(0) { sum, c in let v = Double(hex >> c.0 & 255) / 255; return sum + c.1 * (v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) } }
        func contrast(_ a: Int, _ b: Int) -> Double { let (x, y) = (light(a), light(b)); return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
        let items = list.pass!.materials.map(\.item); #expect(items.count == 12 && Set(items.map { Material.hue($0).main }).count == 12)
        for item in items + ["quartz"] { let h = Material.hue(item); #expect(contrast(h.light, 0x211d36) >= 7 && contrast(h.main, 0x090818) >= 4.5, "\(item)") }
        #expect(Material.hues["quartz"] == nil && Material.hue("quartz").main == 0xc097ff && Set(items) == Set(Material.hues.keys))
    }
    // @spec CLI-PASS-017
    @Test func theNewRulesNameTheSeason() throws {
        let s = machine(), was = try #require(Growth.some(bare)), now = try #require(Growth.some(list)); #expect(Words.news(was, s, now, s, factor: nil).contains { $0.hasPrefix("The Hub has a season now.") })
        let early = machine("processor", shift: nil); #expect(!Words.news(was, early, now, early, factor: nil).contains { $0.contains("season") }); #expect(!Words.news(now, s, now, s, factor: nil).contains { $0.contains("season") })
    }
}
private extension Growth { static func some(_ c: NetworksCatalog) -> Growth? { Growth(c) } }

@MainActor @Suite(.timeLimit(.minutes(1))) struct PlayingASeason {
    // @spec CLI-PASS-001
    @Test func theSeasonBeginsWithDaily() async throws {
        let (p, g) = try await Phone.networker(machine(shift: nil) { $0.networks!.daily = .init() }, list); await p.play(g, 1, step: 1)
        #expect([5, 6].contains(g.screen.state.networks?.pass?.weeks) && g.screen.hub.season.closed == nil && g.screen.hub.season.rows.count == 50); await p.connect(g); #expect(g.screen.status == .synced && p.contractProblems == [])
    }
    // @spec CLI-PASS-008
    @Test func oneTapCollectsEverythingOnce() async throws {
        let (p, g) = try await Phone.networker(machine(goals: 30, [.init(at: 9, cycles: "7000000"), .init(at: 10, insights: 40), .init(at: 12, cycles: "2000000")]), list), had = g.screen.state.insights
        #expect(SeasonPage.collected(try #require(g.screen.state.networks?.pass)) == "Collected +9\u{A0}K Cycles · +40 Insights")
        #expect(await g.tap(.collectPass) == .saved); #expect(try g.screen.state.insights == had + 40 && g.screen.hub.season.waiting.isEmpty && g.screen.hub.season.rows[11].standing == .taken && !tile(g.screen.hub).ready)
        #expect(await g.tap(.collectPass) == .refused("A new week began. The rewards were paid to you.")); await p.connect(g)
        #expect(p.cloud.saves[p.save.id]!.log.filter { $0.event.action.kind == "collectPass" }.count == 1 && p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-PASS-011
    @Test func aGoalThatCompletesALevelNamesIt() async throws {
        let (p, g) = try await Phone.networker(machine(goals: 1), list); #expect(await g.tap(.overclock) == .saved); await p.play(g, 3, step: 1)
        #expect(said(g).count == 1 && said(g)[0].hasPrefix("Goal done · +") && said(g)[0].hasSuffix(" Cycles · Season level 1"), "\(g.screen.notices)"); await p.play(g, 60); #expect(said(g).isEmpty)
        let (q, h) = try await Phone.networker(machine(goals: 0), list); #expect(await h.tap(.overclock) == .saved); await q.play(h, 3, step: 1); #expect(said(h).count == 1 && !said(h)[0].contains("Season"))
    }
    // @spec CLI-PASS-011
    @Test func theEndOfASeasonIsToldAfterWhatItPaid() async throws {
        let (p, g) = try await Phone.networker(machine(goals: 30, [.init(at: 9, cycles: "9000"), .init(at: 10, insights: 40)], weeks: 1, shift: 604_800 - 10), list); await p.play(g, 12, step: 1)
        #expect(said(g) == ["Season rewards · +9 Cycles · +40 Insights"], "\(g.screen.notices)"); var all: [String] = []; for _ in 0..<12 { await p.play(g, 1, step: 1); all += said(g) }
        #expect(all.contains("Copper season over · Level 13"), "\(all)"); #expect(g.screen.hub.season.material == "cobalt" && g.screen.hub.season.level == 0 && g.screen.state.networks?.pass?.weeks == 5)
    }
    // @spec CLI-PASS-012
    @Test func theReturnNamesLevelRewardsAndTheEnd() async throws {
        let (p, g) = try await Phone.networker(machine(goals: 1, weeks: 1, shift: 604_800 - 9000) { $0.networks!.daily!.goals = [goal("operations", 5)] }, list); await g.enterBackground(); p.clock.advance(8000); await g.enterForeground()
        let first = try #require(g.screen.summary); #expect(first.season == "Season level 1" && first.rewards == nil && first.seasonOver == nil && first.goals?.hasPrefix("Goal done · +") == true, "\(first)")
        await g.enterBackground(); p.clock.advance(4000); await g.enterForeground(); let second = try #require(g.screen.summary)
        #expect(second.season == nil && second.rewards?.hasPrefix("Season rewards · +") == true && second.seasonOver == "Copper season over · Level 1", "\(second)")
    }
    // @spec CLI-PASS-012
    @Test func insightsOfASeasonStandOnlyWithItsRewards() async throws {
        let (p, g) = try await Phone.networker(machine(goals: 21, [.init(at: 10, insights: 40)], shift: 604_800 - 1000), list); await g.enterBackground(); p.clock.advance(4000); await g.enterForeground()
        let all = try #require(g.screen.summary); #expect(all.rewards == "Season rewards · +40 Insights" && all.steps?.contains("40") != true, "\(all)")
    }
}

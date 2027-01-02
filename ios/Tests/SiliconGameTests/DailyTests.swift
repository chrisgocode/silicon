import Foundation
import Testing
@testable import SiliconGame

private let list: NetworksCatalog = { var c = try! JSONDecoder().decode(NetworksCatalog.self, from: Catalog.bundled().first { String(decoding: $0.prefix(400_000), as: UTF8.self).contains("\"catalogId\":\"daily.1\"") }!); c.minimumBuild = rising.minimumBuild; return c }()
private let bare: NetworksCatalog = { var c = list; c.daily = nil; c.catalogId = "perks.2"; c.ruleVersion = 10; c.stateVersion = 10; return c }()
private typealias Daily = MachineState.Networks.Daily
private func goal(_ item: String, _ need: Int, _ done: Int = 0) -> Daily.Goal { .init(item: item, need: "\(need)000", done: done == 0 ? "0" : "\(done)000") }
private func rules(_ c: NetworksCatalog = list) throws -> Rules { try Rules(engine: shippedEngine(), catalog: canonical(c)) }
/// A machine in the middle of a week. Its day began when it did.
private func machine(_ stage: String = "server", _ step: Int = 1, _ c: NetworksCatalog = list, goals: [Daily.Goal] = [goal("parts", 100, 62), goal("overclocks", 5, 5), goal("steps", 1)], done: Int = 1, _ prizes: [Daily.Prize] = [], shift: Int? = 2 * 86_400, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked(stage, step, c) { s in
        s.cycles = "9" + String(repeating: "0", count: 30); var d = Daily(); d.goals = goals; d.done = done; d.prizes = prizes; d.shift = shift; s.networks!.daily = d; change(&s)
    }
}
private func hub(_ s: MachineState, _ c: NetworksCatalog = list) throws -> Hub { try Hub(s, rules(c), update: false) }
private func tile(_ h: Hub) throws -> HubTile { try #require(h.tiles.first { $0.system == .daily }) }
@MainActor private func decisions(_ p: Phone, _ kind: String) -> Int { p.cloud.saves[p.save.id]!.log.filter { $0.event.action.kind == kind }.count }

@Suite(.timeLimit(.minutes(1))) struct DailyPages {
    // Pins: Daily opens with Computer (economy, Daily).
    // @spec CLI-DAILY-002, CLI-DAILY-003, CLI-HUB-002, CLI-HUB-004
    @Test func theRowStandsLastWhateverItsState() throws {
        let early = try tile(hub(machine("processor", 1, goals: [], done: 0, shift: nil))), now = try hub(machine()), old = try tile(hub(networked("server", 1, bare), bare)), none = try tile(hub(machine(goals: [], done: 0, shift: nil)))
        #expect(early.closed && early.line == "Computer" && early.spoken == "Daily, closed. Opens with Computer." && early.goals.isEmpty)
        #expect(now.tiles.map(\.system) == [.jobs, .challenge, .breakthroughs, .automation, .companions, .outposts, .universes, .daily, .season])
        #expect(try tile(now).line == "1 of 3 today" && tile(now).goals == [false, true, false] && !tile(now).ready && !tile(now).closed)
        #expect(old.closed && old.line == "After next sync"); #expect(none.line == "0 of 5 today" && none.goals == Array(repeating: false, count: 5))
    }
    // @spec CLI-HUB-008, CLI-DAILY-002
    @Test func onlyAPrizeMarksTheRow() throws {
        let t = try tile(hub(machine(done: 12, [.init(at: 10, cycles: "5000000")]))); #expect(t.ready && t.spoken == "Daily, a prize is ready. 1 of 3 today.")
    }
    // @spec CLI-DAILY-004, CLI-DAILY-005, CLI-DAILY-011, CLI-DAILY-016
    @Test func everyGoalSaysWhatToDoAndHowFarItIs() throws {
        let page = try hub(machine { $0.tick = 3600 }).daily, pays = page.pays
        #expect(page.closed == nil && page.goals.map(\.text) == ["Buy 100 parts", "Overclock 5 times", "Reach a new step"]); #expect(page.goals.map(\.finished) == [false, true, false] && page.finished == 1)
        #expect(page.goals[0].have == "62" && page.goals[0].need == "100" && abs(page.goals[0].share - 0.62) < 0.001 && page.goals[1].share == 1 && page.goals[2].share == 0)
        #expect(page.goals[0].spoken == "Buy 100 parts. 62 of 100. Pays \(pays) Cycles." && page.goals[1].spoken == "Overclock 5 times. Done.")
        #expect(page.day == 82_800 && page.week == 5 * 86_400 - 3600 && page.swaps); #expect(Set(page.goals.map(\.icon)).count == 3)
    }
    // @spec CLI-DAILY-004, CLI-DAILY-017
    @Test func allKindsHaveWordsAndANewOneHasItsName() throws {
        let kinds = list.daily!.kinds; #expect(kinds.allSatisfy { Art.goal($0.item) != "target" })
        let all = try hub(machine("lunarGrid", 2, goals: kinds.prefix(10).map { goal($0.item, ["spend", "operations"].contains($0.item) ? 4_100_000 : 10) })).daily.goals
        #expect(all.map(\.text) == ["Buy 10 parts", "Overclock 10 times", "Finish 10 projects", "Reach 10 new steps", "Spend 4.1\u{A0}M Cycles", "Finish 10 jobs", "Buy 10 upgrades", "Make 4.1\u{A0}M Operations", "Gain 10 companion levels", "Climb 10 outpost stages"], "\(all.map(\.text))")
        #expect(Words.goal("naps", "Naps", "3") == "Naps · 3" && Art.goal("naps") == "target" && Words.goal("overclocks", "", "1") == "Overclock once" && Words.goal("projects", "", "1") == "Finish 1 project")
    }
    // Pins: prizes at 1, 5, 10 … 30 goals of 1 to 4 hours and 1 to 3 steps (economy, Daily).
    // @spec CLI-DAILY-008, CLI-DAILY-009, CLI-DAILY-016
    @Test func theWeekShowsWhatEveryPrizeIsWorth() throws {
        let page = try hub(machine(done: 11, [.init(at: 5, cycles: "7000000")])).daily, p = page.prizes
        #expect(p.map(\.at) == [1, 5, 10, 15, 20, 25, 30] && p.map(\.insights) == [false, false, false, false, true, true, true]); #expect(p.map(\.standing) == [.taken, .waits, .taken, .ahead, .ahead, .ahead, .ahead])
        #expect(p[1].text == "7\u{A0}K" && p[1].spoken == "Prize for 5 goals. 7\u{A0}K Cycles, ready." && p[0].spoken == "Prize for the first goal. Taken.", "\(p[1])")
        let step = rungs(list).first { $0.stage == "server" }!.insights; #expect(p.suffix(3).map(\.text) == [1, 2, 3].map { String($0 * step) })
        #expect(page.squares.hasPrefix("11 of 30 goals done this week. A new week begins in 5 days")); #expect(try hub(machine(done: 34)).daily.squares.hasPrefix("30 of 30"))
    }
    // @spec CLI-DAILY-007
    @Test func withoutAnotherKindTheKeysAreGone() throws {
        var few = list; few.daily!.kinds = few.daily!.kinds.filter { ["parts", "overclocks", "steps"].contains($0.item) }
        #expect(try !hub(machine(), few).daily.swaps && hub(machine()).daily.swaps)
    }
    // @spec CLI-DAILY-001
    @Test func theWeekBeginsOnMondayWhereThePhoneIs() throws {
        let at = { (s: String) in ISO8601DateFormatter().date(from: s)! }, utc = TimeZone(identifier: "UTC")!, york = TimeZone(identifier: "America/New_York")!
        #expect(untilMonday(at("2027-01-02T12:00:00Z"), utc) == 36 * 3600 && untilMonday(at("2027-01-02T12:00:00Z"), york) == 41 * 3600)
        #expect(untilMonday(at("2027-01-03T23:59:59Z"), utc) == 1 && untilMonday(at("2027-01-04T00:00:00Z"), utc) == 604_800)
        // The clocks go back on 7 November, so that week has an hour more than the engine takes.
        #expect(untilMonday(at("2027-11-01T04:00:00Z"), york) == 604_800 && untilMonday(at("2027-03-08T05:00:01Z"), york) == 7 * 86_400 - 3601)
    }
    // Pins: the app asks for no notifications at all, so neither Daily nor a season can send one.
    // @spec CLI-DAILY-018, CLI-PASS-016
    @Test func nothingInTheAppCanNotify() throws {
        for folder in ["ios/Sources", "ios/App"] {
            let files = try #require(FileManager.default.enumerator(at: repository.appendingPathComponent(folder), includingPropertiesForKeys: nil)).compactMap { $0 as? URL }.filter { ["swift", "plist", "entitlements", "pbxproj"].contains($0.pathExtension) }
            #expect(!files.isEmpty); for file in files { let text = try String(contentsOf: file, encoding: .utf8); #expect(!text.contains("UserNotifications") && !text.contains("aps-environment"), "\(file.lastPathComponent)") }
        }
    }
}
@MainActor @Suite(.timeLimit(.minutes(1))) struct PlayingDaily {
    // @spec CLI-DAILY-001
    @Test func dailyStartsByItselfOnce() async throws {
        let (p, g) = try await Phone.networker(machine(goals: [], done: 0, shift: nil), list); let wait = untilMonday(p.clock.wall); await p.play(g, 1, step: 1)
        let d = try #require(g.screen.state.daily), shift = try #require(d.shift); #expect(d.goals.count == 5 && g.screen.hub.daily.goals.count == 5); #expect((g.screen.state.tick + shift) % 604_800 == (604_800 - wait + 1) % 604_800 || (g.screen.state.tick + shift + wait - 1) % 604_800 == 0)
        await p.play(g, 60); await p.connect(g); #expect(decisions(p, "startDaily") == 1 && g.screen.state.daily?.shift == shift && g.screen.status == .synced && p.contractProblems == [])
    }
    // @spec CLI-DAILY-001
    @Test func beforeItsStepNothingStarts() async throws {
        let (p, g) = try await Phone.networker(machine("processor", 2, goals: [], done: 0, shift: nil) { $0.networks!.cores = "1"; $0.networks!.memory = "1" }, list); await p.play(g, 30); try #require(!g.screen.state.has("computer")); #expect(g.screen.state.daily?.shift == nil && g.screen.state.daily?.goals == [])
    }
    // @spec CLI-DAILY-006, CLI-DAILY-013
    @Test func aSwapBringsAnotherGoalToTheSamePlace() async throws {
        let (p, g) = try await Phone.networker(machine(), list), before = g.screen.hub.daily.goals
        #expect(await g.tap(.swapGoal(Item("parts"))) == .saved); let after = g.screen.hub.daily.goals
        #expect(after.count == 3 && after[0].kind.rawValue != "parts" && after[1].kind == before[1].kind && after[2].kind == before[2].kind); #expect(await g.tap(.swapGoal(Item("parts"))) == .refused("The goals have changed."))
        await p.connect(g); #expect(decisions(p, "swapGoal") == 1 && p.contractProblems == [])
    }
    // @spec CLI-DAILY-010
    @Test func aPrizePaysOnceAndIsThenTaken() async throws {
        let (p, g) = try await Phone.networker(machine(done: 21, [.init(at: 20, insights: 40)]), list), had = g.screen.state.insights
        #expect(await g.tap(.openPrize(20)) == .saved); #expect(try g.screen.state.insights == had + 40 && g.screen.hub.daily.prizes.first { $0.at == 20 }?.standing == .taken && !tile(g.screen.hub).ready)
        #expect(await g.tap(.openPrize(20)) == .refused("A new week began. The prize was paid to you.")); #expect(g.screen.state.insights == had + 40); await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-DAILY-014
    @Test func aFinishedGoalIsToldOnce() async throws {
        let (p, g) = try await Phone.networker(machine(goals: [goal("overclocks", 1), goal("parts", 100)]), list); #expect(await g.tap(.overclock) == .saved); await p.play(g, 3, step: 1)
        let said = { g.screen.notices.compactMap { if case .extras(let text) = $0 { text } else { nil } } }; #expect(said().count == 1 && said()[0].hasPrefix("Goal done · +") && said()[0].hasSuffix(" Cycles"), "\(g.screen.notices)")
        await p.play(g, 60); #expect(said().isEmpty && g.screen.hub.daily.goals[0].finished)
    }
    // @spec CLI-DAILY-014
    @Test func aNewWeekSaysWhatItPaid() async throws {
        let (p, g) = try await Phone.networker(machine(done: 21, [.init(at: 1, cycles: "9000"), .init(at: 20, insights: 40)], shift: 604_800 - 10), list); await p.play(g, 12, step: 1)
        #expect(g.screen.notices.contains(.extras("Prizes of the week · +9 Cycles · +40 Insights")), "\(g.screen.notices)"); #expect(g.screen.hub.daily.done == 0 && g.screen.hub.daily.goals.count == 5)
    }
    // @spec CLI-DAILY-015
    @Test func theReturnNamesGoalsAndPrizes() async throws {
        let (p, g) = try await Phone.networker(machine(goals: [goal("operations", 5)], done: 21, [.init(at: 20, insights: 40)], shift: 604_800 - 9000), list); await g.enterBackground(); p.clock.advance(8000); await g.enterForeground()
        let first = try #require(g.screen.summary); #expect(first.goals?.hasPrefix("Goal done · +") == true && first.prizes == nil && first.steps?.contains("Insight") != true, "\(first)")
        await g.enterBackground(); p.clock.advance(4000); await g.enterForeground(); let second = try #require(g.screen.summary)
        #expect(second.prizes == "Prizes of the week · +40 Insights" && second.goals == nil && second.steps == nil, "\(second)")
    }
    // @spec CLI-UI-029, CLI-DAILY-003
    @Test func theStageSaysThatDailyIsOpen() async throws {
        let s = networked("processor", rungs(list).last { $0.stage == "processor" }!.number, list) { $0.operations = Digits.subtract(rungs(list).first { $0.stage == "computer" }!.operations, "1") }
        let (p, g) = try await Phone.networker(s, list); await p.play(g, 3, step: 1); let card = try #require(g.screen.card); #expect(card.links.contains(.daily) && card.spoken.contains("Daily is open in the Hub."), "\(card.spoken)"); #expect(list.daily!.from == "computer.1")
    }
}

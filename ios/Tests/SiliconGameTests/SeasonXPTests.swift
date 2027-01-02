import Foundation
import Testing
@testable import SiliconGame

private func shipped(_ id: String) -> NetworksCatalog { var c = try! JSONDecoder().decode(NetworksCatalog.self, from: Catalog.bundled().first { String(decoding: $0.prefix(400_000), as: UTF8.self).contains("\"catalogId\":\"\(id)\"") }!); c.minimumBuild = rising.minimumBuild; return c }
private let list = shipped("season.2"), goals = shipped("season.1"), bare = shipped("daily.1")
private typealias Daily = MachineState.Networks.Daily
private typealias Pass = MachineState.Networks.Pass
private func rules(_ c: NetworksCatalog = list) throws -> Rules { try Rules(engine: shippedEngine(), catalog: canonical(c)) }
private func goal(_ item: String, _ need: Int) -> Daily.Goal { .init(item: item, need: "\(need)000", done: "0") }
/// A machine in its first season. Without a shift Daily has not started, so the season has no calendar yet.
private func machine(_ stage: String = "server", xp: Int = 0, _ rewards: [Daily.Prize] = [], weeks: Int? = 4, medals: [Int] = [], shift: Int? = 2 * 86_400, goals: [Daily.Goal] = [], _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked(stage, 1, list) { s in
        s.cycles = "9" + String(repeating: "0", count: 30)
        var d = Daily(); d.shift = shift; d.goals = goals; s.networks!.daily = d
        var p = Pass(list.pass!.seasons[0].item, earns: true); (p.xp, p.rewards, p.weeks) = (xp, rewards, shift == nil ? nil : weeks); p.medals = medals.map { .init(item: list.pass!.seasons[$0 - 1].item, number: $0) }; s.networks!.pass = p; change(&s)
    }
}
private func hub(_ s: MachineState, _ c: NetworksCatalog = list) throws -> Hub { try Hub(s, rules(c), update: false) }
private func tile(_ h: Hub) throws -> HubTile { try #require(h.tiles.first { $0.system == .season }) }
@MainActor private func said(_ g: Game) -> [String] { g.screen.notices.compactMap { if case .extras(let text) = $0 { text } else { nil } } }

@Suite(.timeLimit(.minutes(1))) struct SeasonXP {
    // Pins: 200 XP for each of fifty levels and for each reward after them (economy, XP from everything).
    // @spec CLI-XP-001, CLI-XP-006, CLI-PASS-001, CLI-PASS-014
    @Test func theBarCountsTheXPOfTheLevel() throws {
        for (xp, level, have, next) in [(0, 0, 0, "200 XP to level 1"), (199, 0, 199, "1 XP to level 1"), (200, 1, 0, "200 XP to level 2"), (4520, 22, 120, "80 XP to level 23"), (9999, 49, 199, "1 XP to level 50"), (10_000, 50, 0, "200 XP to more Cycles"), (10_320, 50, 120, "80 XP to more Cycles")] {
            let p = try hub(machine(xp: xp, medals: xp >= 10_000 ? [1] : [])).season; #expect(p.earns && p.level == level && p.have == have && p.need == 200 && p.next == next && p.share == Double(have) / 200, "\(xp): \(p.level) \(p.have) \(p.next)")
        }
        let now = try hub(machine(xp: 4520)), t = try tile(now); #expect(now.season.spoken == "Copper season. Level 22 of 50. 80 XP to level 23. 26 days left."); #expect(t.line == "Copper, level 22" && t.share == 0.6 && t.spoken == "Season. Copper, level 22 of 50. 26 days left.")
    }
    // @spec CLI-XP-010, CLI-XP-011, CLI-PASS-002
    @Test func theSeasonOpensAtProcessorAndDailyLater() throws {
        let early = try hub(machine("adder", xp: 130, shift: nil)), closed = try tile(early); #expect(closed.closed && closed.line == "Processor" && closed.spoken == "Season, closed. Opens with Processor." && early.season.closed == "Playing earns XP. XP fills the levels of a season, and levels bring rewards.")
        let now = try hub(machine("processor", xp: 330, shift: nil)), t = try tile(now); #expect(now.season.closed == nil && now.daily.closed != nil && now.season.level == 1 && now.season.rows.count == 50); #expect(t.line == "Copper, level 1" && t.more == "5 weeks left" && now.season.spoken.hasSuffix("70 XP to level 2. 5 weeks left."))
        #expect(try hub(machine("computer", xp: 330)).season.days == "26 days left")
    }
    // @spec CLI-XP-008
    @Test func theListNamesOnlyWhatAPlayerCanDo() throws {
        let ways = { (stage: String, shift: Int?) in try hub(machine(stage, shift: shift)).season.ways }, first = try ways("processor", nil), late = try ways("orbitalComputer", 2 * 86_400)
        #expect(first.contains(.init(name: "New stage", xp: 100)) && first.contains(.init(name: "New step", xp: 40)) && first.contains(.init(name: "Overclock", xp: 3))); #expect(!first.contains { ["Daily goal", "Challenge", "New outpost", "Universe", "Full star"].contains($0.name) }, "\(first)")
        #expect(late.contains(.init(name: "50 lab projects", xp: 10)) && late.contains(.init(name: "New companion", xp: 30)) && late.contains(.init(name: "Daily goal", xp: 30)) && !late.contains { $0.name == "10 lab projects" }); #expect(late[0].spoken == "New stage, 100 XP"); #expect(late.count > first.count)
        let end = try hub(machine("digitalSingularity") { $0.networks!.challenge = nil; $0.networks!.challengesDone = list.challenges.map(\.item) }).season.ways.map(\.name); #expect(!end.contains("New stage") && !end.contains("Challenge") && end.contains("Universe") && end.contains("Full star"), "\(end)")
    }
    // @spec CLI-PASS-009
    @Test func rewardsAfterTheLastLevelStandInOneRow() throws {
        let p = try hub(machine(xp: 10_720, [.init(at: 53, cycles: "9000")], medals: [1])).season; #expect(p.rows.suffix(3).map(\.at) == [50, 53, 54] && p.rows.suffix(3).map(\.standing) == [.taken, .waits, .ahead] && p.opens == 53)
    }
    // @spec CLI-XP-012
    @Test func theNewRulesSayWhatFillsTheSeason() throws {
        let s = machine(), new = Growth(list), text = "Everything you do fills the season now, not only Daily. Your level and your rewards stayed the same."; #expect(Words.news(Growth(goals), s, new, s, factor: nil).contains(text)); #expect(!Words.news(new, s, new, s, factor: nil).contains(text))
        #expect(Words.news(Growth(bare), s, new, s, factor: nil).contains("The Hub has a season now. Playing fills its levels, and levels bring rewards.")); let early = machine("adder", shift: nil); #expect(!Words.news(Growth(goals), early, new, early, factor: nil).contains(text))
    }
}
@MainActor @Suite(.timeLimit(.minutes(1))) struct EarningXP {
    // @spec CLI-XP-002, CLI-XP-003
    @Test func whatComesWhilePlayingIsCounted() async throws {
        let (p, g) = try await Phone.networker(machine(xp: 190, goals: [goal("overclocks", 1)]), list); #expect(g.screen.xp == 0); #expect(await g.tap(.overclock) == .saved); await p.play(g, 3, step: 1)
        #expect(g.screen.xp == 33 && g.screen.state.networks?.pass?.xp == 223 && g.screen.hub.season.level == 1 && g.screen.hub.season.have == 23); #expect(said(g).contains { $0.hasSuffix("Season level 1") }, "\(g.screen.notices)")
        let had = g.screen.xp; #expect(await g.tap(.collectPass) == .saved); #expect(g.screen.xp == had); await p.connect(g); #expect(g.screen.status == .synced && p.contractProblems == [])
    }
    // @spec CLI-XP-002, CLI-XP-004
    @Test func timeAwayIsToldInOneLineAndNotByTheTag() async throws {
        let (p, g) = try await Phone.networker(machine(xp: 180, goals: [goal("operations", 5)]), list); await g.enterBackground(); p.clock.advance(8000); await g.enterForeground()
        let all = try #require(g.screen.summary), xp = try #require(g.screen.state.networks?.pass?.xp) - 180; #expect(xp >= 30 && all.season == "+\(xp) XP · Season level \((180 + xp) / 200)" && g.screen.xp == 0, "\(all)")
        let (q, h) = try await Phone.networker(machine(xp: 10, goals: [goal("operations", 5)]) { $0.operations = "1"; $0.steps = $0.steps }, list); await h.enterBackground(); q.clock.advance(61); await h.enterForeground(); #expect(h.screen.summary?.season?.hasSuffix(" XP") == true, "\(String(describing: h.screen.summary))")
    }
    // @spec CLI-XP-004
    @Test func aSummaryWithoutDailyNamesTheXPToo() async throws {
        let step = rungs(list).first { $0.stage == "processor" && $0.number == 2 }!.operations
        let (p, g) = try await Phone.networker(machine("processor", xp: 20, shift: nil) { $0.operations = Digits.subtract(step, "1") }, list); await g.enterBackground(); p.clock.advance(120); await g.enterForeground()
        #expect(try #require(g.screen.summary).season?.hasPrefix("+") == true, "\(String(describing: g.screen.summary))")
    }
}

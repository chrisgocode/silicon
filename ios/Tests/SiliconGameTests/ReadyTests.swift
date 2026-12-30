import Foundation
import Testing
@testable import SiliconGame

/// What can be had now, and how long the rest takes.
@MainActor @Suite(.timeLimit(.minutes(1))) struct Ready {
    // @spec CLI-UI-115
    @Test func theTimeUntilAPriceIsPaidFollowsTheIncome() async throws {
        let (_, g) = try await Phone.builder(building("register") { $0.cores = 5; $0.cycles = "0" })
        var p = g.screen.panel
        #expect(p.income != "0")
        p.cycles = Amount("0"); p.income = "100000"
        #expect(p.wait(for: Amount("0")) == nil && p.wait(for: nil) == nil)
        #expect(p.wait(for: Amount("1")) == 1 && p.wait(for: Amount("6000")) == 60 && p.wait(for: Amount("6001")) == 61)
        #expect(p.wait(for: Amount("1" + String(repeating: "0", count: 40))) == nil) // Nobody waits for years.
        p.income = "0"
        #expect(p.wait(for: Amount("6000")) == nil)
    }
    // @spec CLI-UI-115
    @Test func overclockDoesNotShortenTheWait() async throws {
        let calm = building("register") { $0.cores = 5 }
        let (_, g) = try await Phone.builder(calm), before = g.screen.panel
        #expect(await g.tap(.overclock) == .saved)
        #expect(g.screen.panel.overclock.active && g.screen.panel.rate != before.rate)
        #expect(abs(Digits.ratio(g.screen.panel.income, before.income) - 1) < 0.01)
    }
    // @spec CLI-UI-115
    @Test func aWaitCountsDownInOneUnit() {
        #expect([1, 5, 6, 55].map(Brief.wait) == [span(5), span(5), span(10), span(55)])
        #expect([56, 60, 61, 3540].map(Brief.wait) == [span(60), span(60), span(120), span(3540)])
        #expect([3541, 3601, 82_801, 86_401].map(Brief.wait) == [span(3600), span(7200), span(86_400), span(2 * 86_400)])
    }
    // @spec CLI-UI-114
    @Test func aMarkAppearsOnlyWhereSomethingCanBeHad() async throws {
        let (_, poor) = try await Phone.builder(building("adder") { $0.cores = 30; $0.memory = 30; $0.cycles = "0" })
        #expect(!poor.screen.panel.designReady && !poor.screen.panel.labReady)
        let (_, rich) = try await Phone.builder(building("adder") { $0.cores = 30; $0.memory = 30; $0.cycles = "999999999999" })
        #expect(rich.screen.panel.designReady && rich.screen.panel.labReady)
    }
    // @spec CLI-UI-082
    @Test func theLockedSkillsNameTheGoalThatOpensThem() async throws {
        let p = Phone(online: false); p.offerSkills()
        let g = try await p.launch(), goal = try #require(g.screen.panel.firstAward)
        #expect(g.screen.tree == nil && g.screen.panel.skills == nil)
        let next = try #require(g.screen.panel.progress)
        #expect(goal.insights ?? 0 > 0 && Brief.goal(goal) != Brief.goal(next))
        let first = try #require(skills.ladder.first { $0.insights > 0 })
        #expect(goal.stage == first.stage && goal.step == first.number && goal.threshold.exact == first.operations)
    }
}

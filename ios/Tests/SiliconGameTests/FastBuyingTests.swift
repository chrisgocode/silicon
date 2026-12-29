import Foundation
import Testing
@testable import SiliconGame

private let rich = String(repeating: "9", count: 40)

/// Several taps that all come before the screen shows the result of the first one.
@MainActor @Suite(.timeLimit(.minutes(1))) struct FastBuying {
    private func shop(_ change: (inout MachineState) -> Void = { _ in }) async throws -> (Phone, Game) {
        try await Phone.learner(learning("server") { $0.cores = 50; $0.memory = 60; $0.supplies = 40; $0.cycles = rich; change(&$0) })
    }
    private func price(_ s: MachineState, _ item: Item, _ levels: Int = 1) throws -> String {
        try #require(try SkillsRules.quote(s, .init(kind: "buy", item: item.rawValue, quotedCost: nil, ceiling: nil, levels: levels)).price)
    }
    private func taps(_ g: Game, _ offers: [Upgrade]) async -> [TapOutcome?] {
        let all = offers.map { u in Task { await g.purchase(u) } }
        var out: [TapOutcome?] = []
        for tap in all { out.append(await tap.value) }
        return out
    }

    // @spec CLI-BUY-012, CLI-BUY-026
    @Test func everyQuickTapBuysTheNextLevelAtItsPrice() async throws {
        let (p, g) = try await shop(), row = try g.line(Item("clock"))
        var s = g.screen.state, paid: [String] = []
        for level in 0..<5 {
            paid.append(try price(s, Item("clock"))); s.upgrades.removeAll { $0.item == "clock" }
            s.upgrades.append(.init(item: "clock", level: row.level + level + 1, bonus: 0)); s.upgrades.sort { $0.item < $1.item }
        }
        #expect(await taps(g, Array(repeating: row, count: 5)) == Array(repeating: .saved, count: 5))
        #expect(try g.line(Item("clock")).level == row.level + 5)
        await p.sync(g)
        #expect(p.cloud.uploadsSent.flatMap(\.actions).compactMap { $0["quotedCost"] as? String } == paid)
        #expect(p.contractProblems.isEmpty)
    }
    // The first purchase changes what the others gain, and that is no reason to refuse them.
    // @spec CLI-BUY-011, CLI-BUY-026
    @Test func quickTapsOnDifferentRowsAllCount() async throws {
        let (_, g) = try await shop(), rows = [try g.line(.core), try g.line(Item("clock")), try g.line(.memory), try g.line(Item("bandwidth"))]
        #expect(await taps(g, rows) == Array(repeating: .saved, count: 4))
        for row in rows { #expect(try g.line(row.item).level == row.level + 1) }
    }
    // @spec CLI-BUY-026
    @Test func aQuickTapKeepsTheChosenNumberOfLevels() async throws {
        let (_, g) = try await shop(); g.buy(.ten)
        let row = try g.line(.core)
        #expect(row.levels == 10)
        #expect(await taps(g, [row, row, row]) == Array(repeating: .saved, count: 3))
        #expect(g.screen.state.cores == 80)
    }
    // @spec CLI-BUY-012, CLI-BUY-026
    @Test func tapsBeyondTheBalanceEndQuietly() async throws {
        let (_, probe) = try await shop(), one = try price(probe.screen.state, .core)
        let (_, g) = try await shop { $0.cycles = one }, row = try g.line(.core)
        #expect(await taps(g, [row, row, row]) == [.saved, nil, nil])
        #expect(g.screen.state.cores == 51)
        // The count that Max showed is not bought a second time.
        let (_, h) = try await shop { $0.cycles = Digits.times(one, 20) }; h.buy(.max)
        let most = try h.line(.core)
        #expect(await taps(h, [most, most]) == [.saved, nil])
        #expect(h.screen.state.cores == 50 + most.levels)
    }
    // @spec CLI-BUY-013, CLI-BUY-026
    @Test func aDesignIsBuiltOnlyOnce() async throws {
        let (p, g) = try await shop(), row = try #require(g.designs?.rows.first { $0.available })
        #expect(await taps(g, [row, row]) == [.saved, nil])
        await p.sync(g)
        #expect(p.cloud.uploadsSent.flatMap(\.actions).count == 1)
    }
    // @spec CLI-BUY-011, CLI-BUY-026
    @Test func anythingElseThatChangedTheOfferStillRefusesTheTap() async throws {
        let changes: [@Sendable (inout Record) -> Void] = [
            { $0.state.priceLevel = Digits.times($0.state.priceLevel, 2) }, { $0.state.boost = nil }, { $0.state.skills = [] },
            { $0.state.research = [studied("parallelism", 9)] }
        ]
        for change in changes {
            let (_, g) = try await shop { $0.skills = knows("refinement"); $0.boost = .init(startId: "boost", endTick: 60, cyclesBps: 30_000, opsBps: 30_000) }, row = try g.line(Item("clock"))
            #expect(await g.purchase(row) == .saved)
            try await g.store.change(change)
            #expect(await g.purchase(row) == .refused(Brief.changed))
            #expect(try g.line(Item("clock")).level == row.level + 1)
        }
    }
    // A purchase asks the engine about its own row. The screen asks about every row, once after the last tap.
    // @spec CLI-BUY-027
    @Test func fiveQuickTapsDrawTheScreenOnce() async throws {
        let (p, g) = try await shop(), row = try g.line(Item("clock"))
        p.engine.asked = 0; await g.show(); let screen = p.engine.asked
        p.engine.asked = 0
        #expect(await taps(g, Array(repeating: row, count: 5)) == Array(repeating: .saved, count: 5))
        #expect(screen > 30)
        #expect(p.engine.asked < 2 * screen + 60, "\(p.engine.asked) questions for five taps, and \(screen) for one screen")
    }
}

import Testing
import Foundation
import SiliconCore

private func issue(_ action: Action, _ machine: Machine) -> Reply {
    machine.applying(Command(expectedRevision: machine.revision, action: action))
}

@Test func bottleneckAndCosts() {
    let m = Machine(now: 0)
    let c = issue(.addCore, m).machine
    #expect(c.cycles == 60 && c.baseRate == 12)
    #expect(issue(.addCore, c).outcome == .insufficientCycles)
    let next = issue(.addMemory, c).machine
    #expect(next.cycles == 30 && next.baseRate == 16)
    #expect(next.operations == 0 && next.revision == 2)
}

@Test func boostBoundaryAndCooldown() {
    let boosted = issue(.overclock, Machine(now: 100)).machine
    let m = boosted.advanced(to: 115)
    #expect(m.operations == 280 && m.cycles == 300)
    #expect(m.opsPerSecond == 8)
    #expect(issue(.overclock, m.advanced(to: 219)).outcome == .cooling)
    #expect(issue(.overclock, m.advanced(to: 220)).outcome == .applied)
}

@Test func splitWithinCapMatchesSingleAdvance() {
    let m = issue(.overclock, Machine(now: 1)).machine
    let end = m.advanced(to: 7_201)
    for split in 1...7201 {
        #expect(m.advanced(to: Int64(split)).advanced(to: 7_201) == end)
    }
}

@Test func noTimeTravelOrDoublePayment() {
    let m = Machine(now: 1_000)
    #expect(m.advanced(to: 20) == m)
    let day = m.advanced(to: 87_400)
    #expect(day.operations == 57_600)
    #expect(day.advanced(to: 87_400) == day)
    #expect(day.advanced(to: 87_401).operations == 57_608)
}

@Test func noRetroactiveUpgrade() {
    let m = Machine(now: 0).advanced(to: 15)
    let c = issue(.addCore, m).machine.advanced(to: 20)
    #expect(c.operations == 180)
    #expect(c.applying(Command(expectedRevision: 0, action: .addMemory)).outcome == .stale)
}

@Test func wireRoundTrip() throws {
    let m = issue(.overclock, Machine(now: 192)).machine
    let body = try JSONEncoder().encode(Reply(.applied, m))
    #expect(try JSONDecoder().decode(Reply.self, from: body).machine == m)
}

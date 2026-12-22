import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct DeviceTime {
    // @spec CLI-TIME-001
    @Test func timeAwayIsMeasuredByTheContinuousClock() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 10); await g.enterBackground()
        p.clock.advance(1000); p.clock.moveWall(86_400)
        #expect(try await p.launch().screen.state.tick == 1010)
    }
    // @spec CLI-TIME-002
    @Test func activeTimeIsSavedAtLeastEveryThirtySeconds() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 95, step: 1)
        let again = try await p.launch() // The app was killed.
        #expect(again.screen.state.tick == 95)
        #expect((again.screen.summary?.awaySeconds ?? 0) <= 30)
    }
    // @spec CLI-TIME-003
    @Test func goingToTheBackgroundEndsActiveTime() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 7); await g.enterBackground()
        p.clock.advance(50); await g.enterForeground()
        let s = try #require(g.screen.summary)
        #expect((s.activeSeconds, s.awaySeconds) == (7, 50))
        #expect(g.screen.state == (try expected([event(7), event(50, away: true)])))
    }
    // @spec CLI-TIME-004
    @Test func timeAfterACrashCountsAsAway() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 5); #expect(await g.tap(core) == .saved)
        p.clock.advance(20)
        let again = try await p.launch()
        #expect(again.screen.summary?.awaySeconds == 20)
        #expect(again.screen.state.away?.used == 20)
    }
    // @spec CLI-TIME-005
    @Test(arguments: [false, true]) func aCrashWhileSettlingNeverPaysTwice(_ reboots: Bool) async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 10); await g.enterBackground()
        if reboots { p.clock.reboot(after: 600) } else { p.clock.advance(600) }
        p.beforeCommit = { throw Crash() }
        _ = try? await p.launch()
        p.beforeCommit = nil
        #expect(try await p.launch().screen.state.tick == 610)
        #expect(try await p.launch().screen.state.tick == 610)
        if reboots { p.clock.reboot() }
        #expect(try await p.launch().screen.state.tick == 610)
    }
    // @spec CLI-TIME-006
    @Test(arguments: [true, false]) func afterARebootTheWallClockMeasuresTheGap(_ verified: Bool) async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 10); await g.enterBackground()
        p.clock.advance(100); p.clock.reboot(after: 5400, verified: verified); p.clock.advance(30)
        #expect(try await p.launch().screen.state.tick == 5540)
    }
    // @spec CLI-TIME-006
    @Test func anUnverifiedBootUsesTheWallClockToo() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 10); await g.enterBackground()
        p.clock.loseBootIdentity(); p.clock.advance(500)
        #expect(try await p.launch().screen.state.tick == 510)
    }
    // The worked example in the client design, with hours as written there.
    // @spec CLI-TIME-006, CLI-TIME-007
    @Test func settingTheClockBackAndForwardEarnsNothingExtra() async throws {
        let p = Phone(online: false), hour = 3600
        var g = try await p.launch()
        await g.enterBackground() // 12:00
        p.clock.moveWall(-7200); p.clock.reboot()
        g = try await p.launch()
        #expect(g.screen.state.tick == 0)
        await p.play(g, hour, step: 30); await g.enterBackground() // The mark is now 13:00.
        #expect(g.screen.state.tick == hour)
        p.clock.moveWall(7200); p.clock.reboot()
        g = try await p.launch()
        #expect(g.screen.state.tick == hour)
        await g.enterBackground(); p.clock.reboot(after: 5400) // 14:30
        #expect(try await p.launch().screen.state.tick == hour + 5400)
    }
    // @spec CLI-TIME-008
    @Test func changingTheClockWhileRunningDoesNotMoveTheMark() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 10); p.clock.moveWall(18_000)
        await p.play(g, 10); await g.enterBackground()
        #expect(g.screen.state.tick == 20)
        p.clock.moveWall(-18_000); p.clock.reboot(after: 40)
        #expect(try await p.launch().screen.state.tick == 60)
    }
    // @spec CLI-TIME-009, CLI-TIME-012, CLI-TIME-015
    @Test func aSyncReturnsTimeThatASlowClockLost() async throws {
        let (p, g) = try await Phone.synced()
        await g.enterBackground(); p.connection = .none
        p.clock.moveWall(-7200); p.clock.reboot(after: 3600)
        let again = try await p.launch(), stuck = again.screen.state.tick
        #expect(stuck <= p.lived - 3595)
        #expect(await again.tap(memory) == .saved)
        await p.connect(again)
        #expect(abs(again.screen.state.tick - p.lived) <= 2)
        await p.play(again, 60)
        #expect(abs(again.screen.state.tick - p.lived) <= 2) // Nothing is counted twice afterwards.
    }
    // @spec CLI-TIME-010
    @Test func aMarkInTheFutureIsExplainedAndActivePlayStillEarns() async throws {
        let p = Phone(online: false)
        var g = try await p.launch(); await g.enterBackground()
        p.clock.moveWall(86_400); p.clock.reboot()
        g = try await p.launch(); await g.enterBackground()
        p.clock.moveWall(-86_400); p.clock.reboot(after: 600)
        g = try await p.launch()
        let before = g.screen.state.tick
        #expect(g.screen.notices.contains(.connectToRestoreAwayTime))
        await p.play(g, 30)
        #expect(g.screen.state.tick == before + 30)
        #expect(await g.tap(core) == .saved)
    }
    // @spec CLI-TIME-011
    @Test func theReturnSummarySeparatesEachKindOfIncome() async throws {
        let p = Phone(online: false), g = try await p.launch()
        await p.play(g, 130); #expect(await g.tap(.research(quoted: "200")) == .saved)
        await p.play(g, 20); await g.enterBackground()
        let left = g.screen.state
        p.clock.advance(8000); await g.enterForeground()
        let s = try #require(g.screen.summary), back = try expected([event(8000, away: true)], from: left)
        #expect((s.activeSeconds, s.awaySeconds, s.cappedSeconds) == (20, 8000, 8000 - foundation.awaySeconds))
        #expect(Int(s.awayOperations) == Int(back.operations)! - Int(left.operations)!)
        #expect(Int(s.activeOperations) == 20 * 8)
        #expect(s.completed.count == 1)
        #expect(s.completed.first?.localizedCaseInsensitiveContains("Parallelism") == true)
    }
    // Pins: every response carries the server's time (access, X-Server-Time).
    // @spec CLI-TIME-013
    @Test func aClockThatIsAlwaysWrongIsCorrected() async throws {
        let p = Phone(); p.clock.moveWall(7200)
        let g = try await p.launchSynced()
        await p.play(g, 5); #expect(await g.tap(core) == .saved); await p.sync(g)
        await g.enterBackground(); p.connection = .none
        p.clock.moveWall(-3600); p.clock.reboot(after: 7000) // One hour fast now, two hours fast before.
        #expect(abs(try await p.launch().screen.state.tick - (p.lived - 3600)) <= 2)
    }
    // @spec CLI-TIME-014, CLI-TIME-015
    @Test func theFirstContactSetsTheMarkToTheServersTime() async throws {
        let p = Phone(online: false); p.clock.moveWall(86_400)
        let g = try await p.launch()
        await p.play(g, 100)
        await p.connect(g)
        await g.enterBackground(); p.connection = .none
        p.clock.reboot(after: 50)
        // The clock is still a day fast. Without the server's time the mark would stay a day ahead and these 50 seconds would be lost.
        #expect(abs(try await p.launch().screen.state.tick - p.lived) <= 2)
    }
    // @spec CLI-TIME-016
    @Test func aTailCannotClaimMoreTimeThanTheServerSaw() async throws {
        let (p, g) = try await Phone.synced()
        await p.play(g, 10)
        p.cloud.hold("POST /v1/replays")
        #expect(await g.tap(memory) == .saved)
        p.clock.advance(0.5)
        try await until { !p.cloud.uploadsSent.isEmpty }
        let sent = g.screen.state.tick
        p.clock.advance(990); await g.refresh()
        #expect(g.screen.state.tick >= sent + 990)
        p.cloud.offset -= 700 // The server saw only 290 of those seconds.
        p.cloud.release("POST /v1/replays"); await g.idle()
        #expect(abs(g.screen.state.tick - (sent + 290)) <= 2)
    }
    // Pins: a confirmation reports the seconds it removed (machine, long histories and skew).
    // @spec CLI-TIME-017
    @Test(arguments: [(500, true), (121, true), (120, false), (0, false)]) func removedTimeIsReported(_ seconds: Int, _ shown: Bool) async throws {
        let (p, g) = try await Phone.synced()
        p.cloud.removed = seconds
        #expect(await g.tap(memory) == .saved); await p.sync(g)
        #expect(g.screen.notices.contains(.timeRemoved(seconds: seconds)) == shown)
        #expect(g.screen.status == .synced)
    }
}
/// Waits in real time for work already running, without moving test time.
@MainActor func until(_ done: () -> Bool) async throws {
    for _ in 0..<400 { if done() { return }; try await Task.sleep(for: .milliseconds(5)) }
    Issue.record("The app never got there")
}

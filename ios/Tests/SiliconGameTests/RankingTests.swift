import Foundation
import Testing
@testable import SiliconGame

@MainActor @Suite(.timeLimit(.minutes(1))) struct RankingTests {
    private let look = "GET /v1/ranking"
    private func far(_ ahead: Int = 1203, behind: Int = 8666) async throws -> (Phone, Game) {
        let (p, g) = try await Phone.synced(); p.cloud.ahead = ahead; p.cloud.behind = behind; p.cloud.forget(); return (p, g)
    }

    // @spec CLI-RANK-001, CLI-RANK-004, CLI-RANK-005
    @Test func thePageShowsWhatTheServerSays() async throws {
        let (p, g) = try await far()
        #expect(g.ranking.line == "All players")
        await g.lookAtRanking()
        #expect(g.ranking.rows.map(\.number) == [1, 2, 3, 1202, 1203, 1204, 1205] && g.ranking.rows.map(\.gap) == [false, false, false, true, false, false, false])
        #expect(g.ranking.rows.map(\.own) == [false, false, false, false, false, true, false])
        let first = g.ranking.rows[0], mine = g.ranking.rows[5]
        #expect(first.place == "1" && first.name == "Lunar Byte 1" && first.portrait == 1 && first.stage == "Server II" && first.operations.short == Amount("123456789012345" + String(repeating: "0", count: 44)).short)
        #expect(mine.place == "1,204" && mine.name == "Quiet Relay 41" && mine.spoken.contains("you") && !first.spoken.contains("you"))
        #expect(g.ranking.line == "#1204" && g.ranking.spoken == "Place 1,204 of 9,870")
        #expect(g.ranking.card.title == "1,204" && g.ranking.card.lines == ["of 9,870 players", "Ahead of 87%", "Next: Lunar Byte 1203"])
        #expect(p.contractProblems == [])
    }
    // @spec CLI-RANK-005
    @Test func theFirstAndTheLastPlaceAreSaidPlainly() async throws {
        let (p, g) = try await far(0, behind: 0)
        await g.lookAtRanking()
        #expect(g.ranking.card.title == "1" && g.ranking.card.lines == ["of 1 player", "Nobody is ahead of you"])
        p.cloud.ahead = 9; p.clock.advance(11)
        await g.lookAtRanking()
        #expect(g.ranking.card.lines == ["of 10 players", "Next: Lunar Byte 9"], "a share of nothing is left out")
        #expect(g.ranking.rows.last?.own == true)
    }
    // @spec CLI-RANK-001, CLI-RANK-006
    @Test func withoutAPlaceTheCardSaysWhatBringsIt() async throws {
        let (p, g) = try await far()
        for (own, line, title) in [(["status": "none"], "9,869 players", "Your place comes with the next sync"), (["status": "waiting", "name": "Quiet Relay 41", "portrait": 0, "from": "2030-01-12T12:00:00Z"], "9,869 players", "Your place comes on Jan 12"),
                                   (["status": "hidden", "name": "Quiet Relay 41", "portrait": 0], "You are hidden", "You are hidden")] as [(JSON, String, String)] {
            p.cloud.own = own; p.clock.advance(11); await g.lookAtRanking()
            #expect(g.ranking.line == line && g.ranking.spoken == line && g.ranking.card.title == title && g.ranking.card.lines == ["9,869 players"])
            #expect(g.ranking.rows.map(\.number) == Array(1...7) && !g.ranking.rows.contains(where: \.own))
        }
        #expect(p.contractProblems == [])
    }
    // @spec CLI-RANK-002, CLI-RANK-003
    @Test func itAsksOnlyWhenTheAnswerIsOld() async throws {
        let (p, g) = try await far()
        await g.lookAtRanking(after: 300, quietly: true); #expect(p.cloud.requests(look).count == 1)
        p.clock.advance(299); await g.lookAtRanking(after: 300, quietly: true); #expect(p.cloud.requests(look).count == 1)
        await g.lookAtRanking(); #expect(p.cloud.requests(look).count == 2, "the page itself wants a newer one")
        p.clock.advance(9); await g.lookAtRanking(); #expect(p.cloud.requests(look).count == 2)
        p.clock.advance(2); p.cloud.ahead = 4; p.cloud.hold(look)
        let asking = Task { await g.lookAtRanking() }
        try await until { p.cloud.requests(look).count == 3 }
        #expect(g.ranking.line == "#1204" && g.ranking.rows.count == 7, "the rows stay until the new ones are there")
        p.cloud.release(look); await asking.value
        #expect(g.ranking.line == "#5")
    }
    // @spec CLI-RANK-002, CLI-RANK-007, CLI-RANK-008
    @Test func aFailureStaysWithTheRanking() async throws {
        let (p, g) = try await far()
        p.cloud.answer(look, .offline, .offline)
        await g.lookAtRanking(after: 300, quietly: true); #expect(g.ranking.trouble == nil && g.ranking.line == "All players")
        await g.lookAtRanking(); #expect(g.ranking.trouble?.contains("Can’t reach the server") == true && g.ranking.rows.isEmpty)
        await g.lookAtRanking(); #expect(g.ranking.trouble == nil && g.ranking.rows.count == 7)
        p.clock.advance(11); p.cloud.answer(look, FakeCloud.problem(429, "rateLimited", retry: 900))
        await g.lookAtRanking(); #expect(g.ranking.trouble == "The server is busy. Try again later." && g.ranking.rows.count == 7, "the last rows stay")
        #expect(await g.tap(memory) == .saved); p.cloud.forget()
        await p.sync(g); #expect(p.cloud.uploadsSent.count == 1, "a decision does not wait for the ranking's 15 minutes")
        #expect(p.contractProblems == [])
    }
    // @spec CLI-RANK-009
    @Test func topShowsTheFirstHundred() async throws {
        let (p, g) = try await far()
        await g.lookAtTop()
        #expect(g.ranking.top?.map(\.number) == Array(1...100) && g.ranking.top?.contains(where: \.gap) == false)
        await g.lookAtTop(); #expect(p.cloud.requests("GET /v1/ranking/top").count == 1)
        #expect(p.contractProblems == [])
    }
    // @spec CLI-RANK-010, CLI-RANK-013
    @Test func anotherNameReplacesTheOneShown() async throws {
        let (p, g) = try await far(); await g.lookAtRanking()
        try await g.anotherName()
        let sent = try #require(p.cloud.requests("POST /v1/ranking/entry").last)
        #expect(sent.body["anotherThan"] as? String == "Quiet Relay 41" && sent.body.count == 1)
        let name = try #require(g.ranking.name)
        #expect(name.hasPrefix("Copper Comet") && g.ranking.rows[5].name == name && g.ranking.rows[5].spoken.contains(name))
        p.cloud.answer("POST /v1/ranking/entry", .offline)
        await #expect(throws: NotNow.offline) { try await g.anotherName() }
        #expect(g.ranking.name == name)
        for word in ["name", "portrait", "stage", "Operations"] { #expect(Ranking.seen.contains(word)) }
        #expect(p.contractProblems == [])
    }
    // @spec CLI-RANK-011
    @Test func hidingTakesEffectAtOnce() async throws {
        let (p, g) = try await far(); await g.lookAtRanking()
        try await g.showInRanking(false)
        #expect(g.ranking.hidden && g.ranking.line == "You are hidden" && !g.ranking.rows.contains(where: \.own))
        p.cloud.answer("POST /v1/ranking/entry", .offline)
        await #expect(throws: NotNow.offline) { try await g.showInRanking(true) }
        #expect(g.ranking.hidden, "nothing changed")
        try await g.showInRanking(true)
        #expect(!g.ranking.hidden && g.ranking.line == "#1204" && g.ranking.rows[5].own)
        #expect(p.contractProblems == [])
    }
    // @spec CLI-RANK-012, CLI-OWN-004
    @Test func onlyTheNumberOfThePortraitIsSent() async throws {
        let (p, g) = try await far()
        let card = try #require(g.profile); try g.saveProfile(Appearance(name: "Secret Ada", portrait: 2, title: 1, showStage: false), original: card)
        await g.lookAtRanking(after: 300, quietly: true); #expect(p.cloud.requests("POST /v1/ranking/entry").isEmpty, "only the page sends it")
        p.clock.advance(11); await g.lookAtRanking()
        #expect(p.cloud.requests("POST /v1/ranking/entry").map { $0.body as NSDictionary } == [["portrait": 2]])
        #expect(g.ranking.portrait == 2 && g.ranking.rows[5].portrait == 2)
        p.clock.advance(11); await g.lookAtRanking(); #expect(p.cloud.requests("POST /v1/ranking/entry").count == 1)
        #expect(!p.cloud.sent.contains { $0.bytes?.contains("Secret Ada") == true })
    }
    // @spec CLI-RANK-014
    @Test func anotherSaveKnowsNothingOfTheFormerOne() async throws {
        let (p, g) = try await Phone.synced(apple: true); p.cloud.ahead = 3; await g.lookAtRanking(); #expect(g.ranking.standing == .shown(4))
        p.clock.advance(11); p.cloud.hold(look); p.cloud.forget()
        let asking = Task { await g.lookAtRanking() }
        try await until { !p.cloud.requests(look).isEmpty }
        let leaving = Task { try await g.signOut(confirmed: true) }
        for _ in 0..<20 { await Task.yield() }
        p.cloud.release(look); await asking.value; _ = try? await leaving.value
        #expect(g.ranking.rows.isEmpty && g.ranking.standing == nil)
    }
    // @spec CLI-RANK-007, CLI-RANK-016
    @Test func itSaysWhyThereIsNoRanking() async throws {
        let (p, g) = try await far()
        p.connection = .mobile; g.wifiOnly = true
        await g.lookAtRanking(); #expect(g.ranking.trouble?.contains("Wi-Fi only") == true && p.cloud.requests(look).isEmpty)
        g.wifiOnly = false; p.connection = .none
        await g.lookAtRanking(); #expect(g.ranking.trouble?.contains("Can’t reach the server") == true)
        p.connection = .wifi; try await g.store.change { $0.linked = true; $0.signedOut = true }
        await g.lookAtRanking(); #expect(g.ranking.trouble == "Sign in to see the ranking" && p.cloud.requests(look).isEmpty)
    }
}

import Foundation
import Testing
@testable import SiliconGame

// Universes by the rules of infinite.1: six laws, fifteen pairs to a star, ×15 for each of the first star, ×2 for each later one and ×10 for a full star.
private let rules = endless.universes!, laws = rules.laws.map(\.item), amount = "1" + String(repeating: "0", count: 60)
private typealias Sky = MachineState.Networks.Universes
private let pairs = laws.indices.flatMap { a in laws.indices.filter { $0 > a }.map { [laws[a], laws[$0]] } }
/// A machine of these rules at a step with these universes. It earns nothing by itself unless a test wants it to.
private func realm(_ stage: String = "galacticIntelligence", _ step: Int = 1, _ change: (inout Sky) -> Void = { _ in }) -> MachineState {
    networked(stage, step, endless) { s in s.cycles = "9" + String(repeating: "0", count: 60); s.networks!.tasks.auto = false
        // Every place has its outpost by then, so none waits to be opened.
        s.networks!.outposts = zip(endless.outposts!.places, ["echo", "dynamo", "atlas", "frost", "hunch"]).map { .init(item: $0.item, companion: $1, climbed: 5, worked: 0, cost: $0.cost, bonus: $0.bonus) }
        change(&s.networks!.universes!)
    }
}
/// One star with these lines, and a universe for each of `runs` with the share of its amount as a number of zeros that are missing.
private func star(_ u: inout Sky, _ n: Int = 1, lit: [[String]] = [], runs: [([String], Int)] = [], size: String = amount + String(repeating: "0", count: 400)) {
    let old = u.begun
    u.stars.append(.init(star: n, begun: lit.count + runs.count, lit: lit)); u.begun += lit.count + runs.count; u.done += lit.count
    for (i, run) in runs.enumerated() {
        let number = old + lit.count + i + 1, done: String = run.1 >= 460 ? "0" : String(size.dropLast(run.1))
        u.running.append(MachineState.Networks.World(laws: run.0, number: number, star: n, size: size, done: done))
    }
}
private func full(_ u: inout Sky, _ n: Int, hearts: [String: Int] = [:]) { u.full = n; u.done = n * 15; u.begun = n * 15; u.laws = laws.map { .init(item: $0, marks: n * 5, hearts: hearts[$0] ?? 0) } }
private extension Phone {
    static func maker(_ s: MachineState) async throws -> (Phone, Game) { let (p, g) = try await networker(s, endless); for one in s.companions { g.met(Item(one.item)) }; for _ in 0..<20_000 where !g.screen.hub.companions.new.isEmpty { await Task.yield(); try? await Task.sleep(nanoseconds: 1_000_000) }; return (p, g) }
}
private extension Game {
    var sky: UniversesPage { screen.hub.universes }
    func point(_ law: String) throws -> LawPoint { try #require(sky.points.first { $0.item.rawValue == law }) }
    func look(_ a: String, _ b: String) -> StarLine.Look? { sky.lines.first { sky.points[$0.from].item.rawValue == a && sky.points[$0.to].item.rawValue == b }?.look }
}
private func item(_ all: String...) -> [Item] { all.map { Item($0) } }

@MainActor @Suite(.timeLimit(.minutes(1))) struct TheStarOfUniverses {
    // @spec CLI-HUB-002, CLI-HUB-004, CLI-HUB-008, CLI-HUB-014, CLI-UNI-001, CLI-UNI-010
    @Test func theFirstOneIsStartedWithOneKey() async throws {
        let (p, g) = try await Phone.maker(networked("interstellarNetwork", 5, endless)); var tile = try g.tile(.universes)
        #expect(tile.closed && tile.line == "Galactic Intelligence" && says(g.sky.closed, "grow with your Operations", "Galactic Intelligence"))
        await p.show(realm(), g); tile = try g.tile(.universes); let next = try #require(g.sky.next)
        #expect(tile.ready && !tile.closed && tile.line == "Start one" && g.sky.ready && !g.sky.begun && g.sky.rows.isEmpty && g.sky.title == "0 of 15" && g.sky.more == "Universe Engine")
        #expect(g.screen.panel.waiting?.system == .universes && g.screen.panel.waiting?.text == "Start a universe")
        #expect(next == NextUniverse(laws: item("lowGravity", "twoSuns"), number: 1, factor: "Production ×15", star: false), "\(next)")
        #expect(g.sky.points.map(\.name) == ["Low gravity", "Two suns", "Many moons", "Giant animals", "Long nights", "Rich ground"] && g.sky.points.map(\.gift) == ["Cheaper parts", "Overclock", "Operations", "Production", "Time away", "Cycles"])
        #expect(g.sky.points.map(\.opens) == [nil, nil, nil, "Black Hole Computer", "Reality Simulator", "Universe Engine"] && g.sky.lines.count == 3 && g.sky.lines.allSatisfy { $0.look == .open })
        #expect(try says(g.point("twoSuns").spoken, "Two suns", "Overclock", "0 of 5 done", "Comes next") && says(g.point("giantAnimals").spoken, "Opens with Black Hole Computer"))
        #expect(await g.tap(.universe(item("twoSuns", "manyMoons"), number: 1)) == .saved)
        #expect(g.sky.begun && !g.sky.ready, "nothing asks for it any more"); await p.play(g, 1, step: 1)
        #expect(g.sky.begun && g.sky.rows.map(\.name) == ["Two suns + Many moons"] && !g.sky.ready && g.look("twoSuns", "manyMoons") != .open && g.look("lowGravity", "twoSuns") == .open)
        #expect(g.sky.next?.number == 2 && g.sky.next?.star == false && g.screen.panel.waiting?.system != .universes)
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced, "\(g.screen.status) \(g.screen.notices) \(g.screen.offers)")
    }
    // @spec CLI-UNI-002, CLI-UNI-003, CLI-UNI-004, CLI-UNI-005, CLI-UNI-011, CLI-UNI-021, CLI-UNI-022, CLI-HUB-007
    @Test func everyLineAndRowSaysHowFarItIs() async throws {
        let own = pairs.filter { $0.contains("lowGravity") }, state = realm("universeEngine", 2) { u in
            full(&u, 2, hearts: ["richGround": 2]); u.heart = "richGround"; star(&u, 3, lit: own, runs: [(["twoSuns", "manyMoons"], 7), (["giantAnimals", "longNights"], 3)]); u.next = ["twoSuns", "richGround"]
        }
        let (_, g) = try await Phone.maker(state), page = g.sky
        #expect(page.title == "Star 3 · 5 of 15" && page.lit == 5 && page.done == 35 && page.land == Item("richGround") && page.full == nil && page.lines.count == 15 && page.more == nil)
        #expect(try g.point("lowGravity").full && says(g.point("lowGravity").spoken, "5 of 5 done", "Counts twice") && g.point("twoSuns").done == 1 && g.point("richGround").hearts == 2 && says(g.point("richGround").spoken, "2 full stars given"))
        #expect(try says(g.point("twoSuns").spoken, "Runs now with Many moons") && g.point("twoSuns").runs && !g.point("lowGravity").runs)
        #expect(pairs.filter { g.look($0[0], $0[1]) == .complete } == own && g.look("twoSuns", "richGround") == .open)
        let a = try #require(page.rows.first), b = try #require(page.rows.last)
        #expect(a.age == .fire && b.age == .electricity && a.factor == "Production ×2" && page.rows.map(\.number) == [36, 37] && a.name == "Two suns + Many moons" && a.words == "They are not afraid of the fire." && b.words == "Now the night has streets.")
        #expect(a.text == "Cities" && b.text == "Computers" && says(a.spoken, "Two suns and Many moons", "Cities later"), "both are more than a day away")
        #expect(abs(a.share - 2.0 / 3) < 0.01 && abs(b.share - 0.5) < 0.01)
        guard case .runs(let way)? = g.look("twoSuns", "manyMoons") else { Issue.record("it runs"); return }; #expect(abs(way - (2 + a.share) / 6) < 0.01)
        #expect(page.next == NextUniverse(laws: item("twoSuns", "richGround"), number: 38, factor: "Production ×2", star: false) && page.late.count == 5)
        #expect(try g.tile(.universes).line == page.nearest?.text)
    }
    // @spec CLI-UNI-007, CLI-UNI-005
    @Test func theTimesComeFromNormalProduction() async throws {
        let calm = realm("galacticIntelligence", 2), rate = try #require(try NetworksRules.quote(calm, .init(kind: "overclock", item: nil, quotedCost: nil, ceiling: nil), endless).present).rates.operationsMilli
        // Cities need a millionth, which takes this machine two hours.
        let size = Digits.times(rate, 7200) + "000000"
        for boosted in [false, true] {
            let state = realm("galacticIntelligence", 2) { star(&$0, runs: [(["lowGravity", "twoSuns"], 8)], size: size) }, mine = { var s = state; if boosted { s.boost = .init(startId: "b", endTick: 9, cyclesBps: 20_000, opsBps: 30_000) }; return s }()
            let (_, g) = try await Phone.maker(mine), row = try #require(g.sky.rows.first)
            #expect(row.age == .fire && row.text.hasPrefix("Cities in 2 hr") && abs((row.seconds ?? 0) - 7128) < 80 && says(row.spoken, "Cities in 2 hours"), "\(row)")
            #expect(try g.tile(.universes).line == row.text.replacing(" in ", with: " · "))
        }
    }
    // @spec CLI-UNI-008, CLI-UNI-009
    @Test func theLastTwoTouchedAreTheNextPair() async throws {
        let (_, g) = try await Phone.maker(realm("realitySimulator", 1) { star(&$0, lit: [["lowGravity", "twoSuns"]], runs: [(["lowGravity", "manyMoons"], 5)]); $0.next = ["lowGravity", "giantAnimals"] }), page = g.sky, now = item("lowGravity", "giantAnimals")
        #expect(page.touch(Item("longNights"), after: nil, pair: now) == .init(pair: item("lowGravity", "longNights"), text: "Long nights · More made while away"))
        #expect(page.touch(Item("giantAnimals"), after: nil, pair: now) == .init(pair: nil, text: "Giant animals · More production"), "it stays as it is")
        #expect(page.touch(Item("twoSuns"), after: Item("manyMoons"), pair: now).pair == item("twoSuns", "manyMoons"))
        #expect(page.touch(Item("lowGravity"), after: Item("twoSuns"), pair: item("twoSuns", "manyMoons")).pair == now, "that line is complete, so its first free partner comes")
        #expect(page.touch(Item("richGround"), after: Item("twoSuns"), pair: now) == .init(pair: nil, text: "Rich ground opens with Universe Engine"))
        #expect(page.touch(Item("lowGravity"), after: Item("lowGravity"), pair: now).pair == nil)
        #expect(await g.tap(.universe(item("lowGravity", "longNights"), number: 3)) == .saved); #expect(g.screen.state.universes.next == ["lowGravity", "longNights"] && g.sky.next?.laws == item("lowGravity", "longNights"))
        let own = pairs.filter { $0.contains("lowGravity") && !$0.contains("richGround") } + [["lowGravity", "richGround"]]
        let (_, h) = try await Phone.maker(realm("universeEngine", 1) { star(&$0, lit: own, runs: [(["twoSuns", "manyMoons"], 5)]) })
        #expect(h.sky.touch(Item("lowGravity"), after: nil, pair: []).text == "Low gravity · All five are done" && h.sky.touch(Item("lowGravity"), after: nil, pair: []).pair == nil)
    }
    // @spec CLI-UNI-016
    @Test func whatChangedMeanwhileChoosesNothing() async throws {
        let (_, g) = try await Phone.maker(realm("galacticIntelligence", 3) { star(&$0, runs: [(["lowGravity", "twoSuns"], 5)]) }), was = g.screen.state.universes
        for wrong in [Tap.universe(item("lowGravity", "manyMoons"), number: 1), .universe(item("lowGravity", "manyMoons"), number: 3), .universe(item("lowGravity", "twoSuns"), number: 2), .universe(item("lowGravity", "richGround"), number: 2), .heart(Item("twoSuns"), star: 1)] {
            #expect(await g.tap(wrong) != .saved, "\(wrong)")
        }
        #expect(g.screen.state.universes.next == was.next && g.screen.state.universes.begun == was.begun)
        let (_, h) = try await Phone.maker(realm("digitalSingularity", 2) { full(&$0, 1); star(&$0, 2, runs: [(["lowGravity", "twoSuns"], 5)]) })
        #expect(await h.tap(.heart(Item("twoSuns"), star: 2)) != .saved); #expect(h.screen.state.universes.heart == nil && h.sky.full?.number == 1)
    }
    // Pins: ×4 for most laws, ×2.3 for Operations and ×1.8 for production with each full star (economy, Universes).
    // @spec CLI-UNI-014, CLI-UNI-015, CLI-HUB-008
    @Test func aFullStarWaitsForAChoice() async throws {
        let (p, g) = try await Phone.maker(realm("digitalSingularity", 2) { full(&$0, 1); star(&$0, 2, runs: [(["lowGravity", "twoSuns"], 5)]) }), page = g.sky, wait = try #require(page.full)
        #expect(wait.number == 1 && wait.factor == "Production ×10" && page.title == "15 of 15" && page.lit == 15 && page.lines.allSatisfy { $0.look == .complete } && page.rows.count == 1 && page.ready)
        #expect(try g.tile(.universes).ready && g.tile(.universes).line == "Choose one" && wait.hearts.map(\.item.rawValue) == laws)
        for (one, law) in zip(wait.hearts, rules.laws) {
            let sign = law.raises == "partPrices" ? "÷" : "×", number = { (s: String) in Double(s.dropFirst()) ?? 0 }
            #expect(one.was.hasPrefix(sign) && one.now.hasPrefix(sign) && abs(number(one.now) / number(one.was) - Double(law.heart) / 10_000) < 0.06 && says(one.spoken, law.name, one.was, one.now), "\(one)")
        }
        #expect(page.touch(Item("twoSuns"), after: nil, pair: []).pair == nil)
        #expect(await g.tap(.heart(Item("richGround"), star: 1)) == .saved)
        #expect(g.screen.state.universes.heart == "richGround" && g.sky.full == nil && g.sky.star == 2 && g.sky.title == "Star 2 · 0 of 15" && g.sky.land == Item("richGround"))
        #expect(try g.point("richGround").hearts == 1); await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-UNI-023, CLI-UNI-024, CLI-UNI-029
    @Test func theEndIsToldOnce() async throws {
        let state = realm("galacticIntelligence", 2) { star(&$0, runs: [(["lowGravity", "twoSuns"], 460)], size: "1000") }
        let (p, g) = try await Phone.maker(state); await g.pictured(.galacticIntelligence); await p.play(g, 6, step: 1)
        #expect(g.sky.done >= 1 && g.look("lowGravity", "twoSuns") == .complete && g.sky.rows.first?.number == 2)
        #expect(g.screen.notices.contains { if case .universesFinished(let what) = $0 { what == "Low gravity + Two suns complete · Production ×15" } else { false } }, "\(g.screen.notices) \(String(describing: g.screen.card)) \(String(describing: g.screen.zoomFrom))")
        #expect(g.screen.lighted == nil && g.sky.news(since: nil) == 0 && g.sky.news(since: 0) == 1); g.lighted(1)
        for _ in 0..<20_000 where g.screen.lighted == nil { await Task.yield(); try? await Task.sleep(nanoseconds: 1_000_000) }
        #expect(g.screen.lighted == 1 && g.sky.news(since: 1) == 0); #expect(try await p.launch().screen.lighted == 1)
        let (q, h) = try await Phone.maker(state); await h.enterBackground(); q.clock.advance(1000); await h.enterForeground()
        #expect(h.screen.summary?.universes == "1 universe is complete", "\(String(describing: h.screen.summary))")
    }
    // @spec CLI-UNI-023
    @Test func theSummaryCountsOrSaysThatAStarIsFull() {
        let was = realm { star(&$0, lit: Array(pairs.prefix(3))) }
        var now = was; now.networks!.universes!.done += 3; #expect(Words.universes(was, now) == "3 universes are complete" && Words.universes(was, was) == nil)
        now.networks!.universes!.full = 1; #expect(Words.universes(was, now) == "Star 1 is full"); now.networks!.universes!.full = 2; #expect(Words.universes(was, now) == "2 stars are full")
    }
    // @spec CLI-UNI-025, CLI-HUB-011
    @Test func aStageNamesWhatItAdds() {
        #expect(["galacticIntelligence", "blackHoleComputer", "realitySimulator", "universeEngine", "digitalSingularity"].map { Words.universes(from: $0, endless) } == [["You can start a universe"], ["New: Giant animals"], ["New: Long nights"], ["2 universes at once", "New: Rich ground"], []])
        #expect(Rulebook.networks(endless).brings("galacticIntelligence") == "Opens Universes" && Words.universes(from: "dysonSwarm", endless) == [])
    }
    // Pins: whoever plays by expansion.1 keeps everything (economy, What state 9 keeps).
    // @spec CLI-UI-125, CAT-MIG-040
    @Test func theMoveNamesWhatComesNext() async throws {
        var old = wide; old.minimumBuild = endless.minimumBuild
        let late = networked("interstellarNetwork", 5, old), (p, g) = try await Phone.networker(late, old)
        p.offerNetworks(endless, from: [old.catalogId]); p.ships = [foundation, machines, designs, skills, old, endless]; p.cloud.catalogs[old.catalogId] = old
        await p.connect(g); try #require(g.screen.state.stateVersion == 9, "\(g.screen.notices) \(g.screen.status) \(p.contractProblems)")
        #expect(g.screen.state.universes == .init() && g.screen.state.networks?.cores == late.networks?.cores && says(g.screen.card?.text, "Galactic Intelligence comes next", "Nothing was taken away"), "\(String(describing: g.screen.card))")
    }
    // @spec CLI-BUY-010
    @Test func aGrowingUniverseDoesNotRefuseAPurchase() {
        let was = realm { star(&$0, runs: [(["lowGravity", "twoSuns"], 5)]) }; var now = was; now.tick += 10; now.networks!.universes!.running[0].done += "0"; #expect(was.bought(into: now))
        now.networks!.universes!.done += 1; #expect(!was.bought(into: now))
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct AfterTheLastStage {
    // @spec CLI-HUB-011, CLI-UNI-026, CLI-UNI-030
    @Test func theStarGoesOn() async throws {
        let (p, g) = try await Phone.maker(realm("digitalSingularity", 5) { star(&$0, lit: Array(pairs.prefix(3)), runs: [(["twoSuns", "manyMoons"], 5)]) }), goal = try #require(g.screen.hub.goal)
        #expect(goal.name == "Star 1" && goal.brings == g.sky.nearest?.text && goal.marks.count == 15 && goal.marks.filter { $0 }.count == 3 && goal.threshold == nil && says(goal.spoken, "Star 1", "3 of 15 done"))
        #expect(g.screen.panel.progress == nil && g.screen.scene == .home && g.screen.ended && says(g.screen.panel.spoken["picture"], "Two suns and Many moons"))
        await p.show(realm("digitalSingularity", 4), g); #expect(g.screen.scene == .edge && !g.screen.ended)
    }
    // @spec CLI-UNI-027, CLI-UNI-028, CLI-UNI-029
    @Test func theEndingWaitsOnlyWhereTheStepWasReached() async throws {
        let last = rungs(endless).last!.operations, (p, g) = try await Phone.maker({ var s = realm("digitalSingularity", 4); s.operations = Digits.subtract(last, "1"); return s }())
        #expect(!g.screen.ending); await p.play(g, 3, step: 1); #expect(g.screen.ending && g.screen.ended)
        #expect(try await p.launch().screen.ending, "it still waits after a new start"); g.ended(); #expect(!g.screen.ending)
        await g.idle(); #expect(try await !p.launch().screen.ending)
        let (_, h) = try await Phone.maker(realm("digitalSingularity", 5)); #expect(!h.screen.ending && h.screen.ended, "another device reached it")
    }
}

@Suite struct ThePictureOfAWorld {
    // Pins: 10^-12, 10^-9, 10^-6, 10^-4, 10^-2 and 1 (client, Universes).
    // @spec CLI-UNI-006
    @Test func theAgeFollowsFromTheShare() {
        let size = "7" + String(repeating: "0", count: 40)
        for (missing, age) in [(12, Age.life), (9, .fire), (6, .cities), (4, .electricity), (2, .computers)] {
            let at = String(size.dropLast(missing)); #expect(Age.of(at, size) == (age, 0) || Age.of(at, size).age == age && Age.of(at, size).share < 1e-9)
            let before = Age.of(Digits.subtract(at, "1"), size); #expect(before.age.rawValue == age.rawValue - 1 && before.share > 0.999)
        }
        #expect(Age.of("0", size) == (.dust, 0) && Age.of("1", size) == (.dust, 0) && abs(Age.of(String(size.dropLast(13)) , size).share - 2.0 / 3) < 1e-6 && Age.allCases.map(\.next) == ["Life", "Fire", "Cities", "Electricity", "Computers", "Complete"])
        #expect(Age.of("999", "1000").age == .computers)
    }
    private func different(_ a: Globe, _ b: Globe) -> Double { let x = a.pixels(), y = b.pixels(); return Double(zip(x, y).filter { $0 != $1 }.count) / Double(x.count) }
    // @spec CLI-UNI-012
    @Test func everyAgeAndLawChangesIt() {
        for pair in pairs {
            for age in Age.allCases.dropFirst() { let d = different(Globe(laws: pair, age: age, land: nil), Globe(laws: pair, age: Age(rawValue: age.rawValue - 1)!, land: nil)); #expect(d >= 0.01, "\(pair) \(age) \(d)") }
        }
        for law in laws { let d = different(Globe(laws: [law], age: .cities, land: nil), Globe(laws: [], age: .cities, land: nil)); #expect(d >= 0.01, "\(law) \(d)"); #expect(different(Globe(laws: [], age: .cities, land: law), Globe(laws: [], age: .cities, land: nil)) >= 0.01, "\(law) as land") }
        let one = Globe(laws: pairs[3], age: .electricity, land: "longNights"); #expect(one.pixels(turn: 5) == one.pixels(turn: 5 + Globe.turns) && one.pixels().count == 48 * 48 && one.small().count == 144 && one.pixels() != one.pixels(turn: 24))
    }
    // @spec CLI-UNI-013
    @Test func itsWordsComeFromItsTwoLaws() {
        #expect(Set(Words.worlds.keys) == Set(laws) && Words.worlds.values.allSatisfy { $0.count == 5 && $0.allSatisfy { $0.count <= 40 } } && Set(Words.worlds.values.flatMap { $0 }).count == 30)
        #expect(Words.world(["twoSuns", "longNights"], .cities) == Words.worlds["twoSuns"]![3] && Words.world(["twoSuns", "longNights"], .electricity) == Words.worlds["longNights"]![4] && Words.world(["twoSuns", "longNights"], .computers) == "System started. Awaiting instructions.")
    }
    private func row(_ n: Int, _ seconds: Int? = nil) -> UniverseRow { UniverseRow(number: n, star: 1, laws: [], age: .life, share: 0, seconds: seconds, text: "", factor: "", words: "", globe: Globe(laws: [], age: .life, land: nil), spoken: "") }
    // Pins: three seconds (client, Universes).
    // @spec CLI-UNI-018
    @Test func anEndedOneKeepsItsRowForAMoment() {
        var p = Places(); #expect(p.update([row(1), row(2)], at: 0).isEmpty && p.spots.map(\.row.number) == [1, 2] && p.ends == nil)
        #expect(p.update([row(2), row(3)], at: 10) == [1] && p.spots.map(\.row.number) == [1, 2] && p.ends == 13)
        p.update([row(2), row(3)], at: 12.9); #expect(p.spots.map(\.row.number) == [1, 2]); p.update([row(2), row(3)], at: 13); #expect(p.spots.map(\.row.number) == [3, 2] && p.ends == nil)
        p.update([row(3)], at: 20); p.update([row(3)], at: 23); #expect(p.spots.map(\.row.number) == [3])
    }
    // Pins: at most five seconds (client, Universes).
    // @spec CLI-UNI-017, CLI-UNI-019
    @Test func newLinesLightUpOneAfterTheOther() throws {
        #expect(Lighting(lines: 0, began: 0) == nil && Lighting(lines: 4, began: 0, calm: true) == nil)
        for n in [1, 4, 14] { let l = try #require(Lighting(lines: n, began: 100)); #expect(l.seconds <= 5 && l.dark(at: 100) == n && l.dark(at: 100 + l.seconds) == 0 && l.dark(at: 99) == n); #expect(zip(0...50, 1...50).allSatisfy { l.dark(at: 100 + Double($0) / 10) >= l.dark(at: 100 + Double($1) / 10) }) }
    }
    // Every supported phone at default text size: the room below the bar and above the card.
    // @spec CLI-UNI-020
    @Test(arguments: [(304.0, 230.0), (304, 350), (359, 330), (374, 356), (374, 420), (424, 500)]) func theStarFitsWithRoomForEveryFinger(_ width: Double, _ height: Double) {
        let label = 35.0, plan = StarPlan(width: width, height: height, label: label), side = Double(StarPlan.point * 2) * plan.cell; #expect(side >= 44 && plan.cell == plan.cell.rounded())
        // With less than 250 points of height the words stand beside the points.
        let wide = height < 250 ? side : max(side, plan.words); #expect(height < 250 || wide >= 84, "room for the longest words, 81 points")
        let boxes = (0..<6).map { i in let at = plan.at(i), up = [0, 1, 5].contains(i); return Box(x: Double(at.x) * plan.cell - wide / 2, y: Double(at.y) * plan.cell - side / 2 - (up ? label : 0), width: wide, height: side + label) }
        for (i, a) in boxes.enumerated() {
            #expect(a.x >= 0 && a.x + a.width <= width && a.y >= -1 && a.y + a.height <= height + 1, "\(i) \(a)")
            for b in boxes.dropFirst(i + 1) { #expect(a.x + a.width <= b.x || b.x + b.width <= a.x || a.y + a.height <= b.y || b.y + b.height <= a.y, "\(a) \(b)") }
        }
        #expect(plan.radius >= 24 && Double(plan.radius - StarPlan.point) >= 13, "the world has room in the middle")
    }
    // @spec CLI-UNI-031
    @Test func noTextUsesTheWordsOfTheRules() async throws {
        let (_, g) = try await Phone.maker(realm("digitalSingularity", 2) { full(&$0, 1); star(&$0, 2, runs: [(["lowGravity", "twoSuns"], 5)]) }), page = await g.screen.hub.universes
        let texts = page.points.flatMap { [$0.name, $0.gift, $0.spoken] } + page.rows.flatMap { [$0.text, $0.words, $0.spoken] } + page.full!.hearts.map(\.spoken) + laws.map { page.touch(Item($0), after: nil, pair: []).text } + Words.worlds.values.flatMap { $0 }
        for t in texts { for word in ["law", "line", "age", "heart"] { #expect(!t.lowercased().split { !$0.isLetter }.contains(Substring(word)), "\(t)") } }
        #expect(texts.count > 40)
    }
    // @spec CLI-UNI-001
    @Test func everyLawHasASymbol() { for l in laws { #expect(Art.law(Item(l)) == l && FileManager.default.fileExists(atPath: repository.appendingPathComponent("ios/Sources/SiliconGame/Resources/Arcade/\(l).png").path)) }; #expect(Art.law(Item("later")) == "universe") }
}

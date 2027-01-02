import Foundation
import Testing
@testable import SiliconGame

// What the skills of tree.1 show on the other pages.
private let big: NetworksCatalog = { var c = try! JSONDecoder().decode(NetworksCatalog.self, from: Catalog.bundled().last!); c.minimumBuild = rising.minimumBuild; return c }()
private let engineRules = try! Rules(engine: shippedEngine(), catalog: canonical(big))
private let every = big.tree.flatMap { $0.places.joined() }
/// The top of each branch up to the crowns, so that whatever is added can stand.
private let plain = big.tree.flatMap { $0.places.filter { $0[0].levelBps == nil }.map { $0[0].item } }
/// Everything that one of the tests looks at.
private let special = ["fullCrates", "headStart", "openingParty", "slowBurn", "shoppingList", "thirdLab", "stampCard", "thirdJob", "yourPick", "sharedLunch", "duet", "bothWays", "carePackages", "homeTeam", "tailwind", "threeWorlds"]
private func machine(_ stage: String = "digitalSingularity", without: [String] = [], _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    networked(stage, 3, big) { s in
        let all = every.filter { (plain + special).contains($0.item) && !without.contains($0.item) }
        s.skills = all.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) }; s.insights = max(s.insights, all.reduce(0) { $0 + $1.cost } + 500)
        change(&s)
    }
}
private func panel(_ s: MachineState, _ batch: Batch = .ten) throws -> Panel { try Panel(s, engineRules, .onDevice, batch: batch) }
private func hub(_ s: MachineState) throws -> Hub { try Hub(s, engineRules, update: false, met: Set(s.companions.map(\.item))) }
private func row(_ p: Panel, _ item: String) throws -> Upgrade { try #require(p.sections.flatMap(\.rows).first { $0.item.rawValue == item }) }
@MainActor private func extras(_ g: Game) -> String? { g.screen.notices.lazy.compactMap { if case .extras(let what) = $0 { what } else { nil } }.first }

@MainActor @Suite(.timeLimit(.minutes(1))) struct FarSkills {
    // Pins: Full crates brings 100% more, Head start one level (economy, Big tree rules).
    // @spec CLI-NEW-001, CLI-NEW-014
    @Test func aKeySaysWhatItBringsInAll() throws {
        let core = try row(panel(machine { $0.cycles = "9" + String(repeating: "0", count: 90) }), "core")
        #expect(core.count == "10" && core.brings == "20")
        let without = try row(panel(machine(without: ["fullCrates"]) { $0.cycles = "9" + String(repeating: "0", count: 90) }), "core")
        #expect(without.brings == nil && without.price == core.price, "the free ones cost nothing")
        for (wanted, bps) in [("1", 10_000), ("7", 10_000), ("50", 2500), ("1000003", 3333), ("90", 0)] {
            let n = Int(Digits.paid(for: wanted, free: bps))!, all = { $0 + $0 * bps / 10_000 }
            #expect(all(n) >= Int(wanted)! && all(n - 1) < Int(wanted)!, "\(wanted) at \(bps)")
        }
        let s = machine { $0.networks!.cores = "40"; $0.cycles = "9" + String(repeating: "0", count: 90) }, next = try row(panel(s, .next), "core"), goal = try #require(next.doubles)
        #expect(Int(next.brings!)! - goal.missing < 2 && Int(next.brings!)! >= goal.missing, "\(next)")
    }
    // @spec CLI-NEW-002, CLI-NEW-014
    @Test func freeLevelsStandBesideTheLevel() throws {
        let open = try panel(machine()).sections.filter { $0.section != .designs }.flatMap(\.rows), parts = Set(big.parts.map(\.item))
        #expect(open.contains { !parts.contains($0.item.rawValue) })
        for u in open { #expect(u.more == (parts.contains(u.item.rawValue) ? 0 : 1)); if u.more > 0 { #expect(u.spoken.contains("and 1 free")) } }
        #expect(try panel(machine(without: ["headStart"])).sections.flatMap(\.rows).allSatisfy { $0.more == 0 })
    }
    // @spec CLI-NEW-003, CLI-NEW-014
    @Test func giftsShareOneMessage() async throws {
        let s = machine { $0.networks!.cores = "99"; $0.cycles = "9" + String(repeating: "0", count: 90) }, (p, g) = try await Phone.networker(s, big)
        await g.pictured(.digitalSingularity); let u = try row(g.screen.panel, "core")
        #expect(await g.tap(.take(u.item, count: u.count!, quoted: u.price!.exact)) == .saved); await p.play(g, 2, step: 1)
        let told = try #require(extras(g), "\(g.screen.notices)"); #expect(told.hasPrefix("Core") && told.contains(" doubled · +") && told.hasSuffix(" Cycles"), "\(told)")
        var all = Gifts(), e = try JSONDecoder().decode(Rules.Effect.self, from: Data(#"{"kind":"gift","sourceId":"a","targetId":"carePackages","cyclesMilli":"5000000","level":1,"cyclesDelta":"5000"}"#.utf8))
        all.add(e, among: [], engineRules); #expect(all.message == "An outpost climbed · +5,000 Cycles" || all.message.hasPrefix("An outpost climbed · +5"), "\(all.message)")
        e.targetId = "openingParty"; e.level = 3; all.add(e, among: [], engineRules)
        #expect(all.message.hasPrefix("4 gifts · +") && all.text.hasPrefix("4 gifts · "))
    }
    // @spec CLI-NEW-003, CLI-NEW-015
    @Test func theSummaryHasOneLineForGifts() async throws {
        let (p, g) = try await Phone.networker(machine { $0.networks!.outposts = [.init(item: "orbit", companion: "echo", cost: 5, bonus: 600)] }, big)
        await g.enterBackground(); p.clock.advance(40_000); await g.enterForeground()
        let sum = try #require(g.screen.summary), gifts = try #require(sum.gifts, "\(sum)")
        #expect(gifts.contains(" gift") && gifts.hasSuffix(" Cycles"))
        let (q, h) = try await Phone.networker(machine(without: ["carePackages", "openingParty"]), big)
        await h.enterBackground(); q.clock.advance(4000); await h.enterForeground(); #expect(h.screen.summary != nil && h.screen.summary?.gifts == nil)
    }
    // Pins: 600, 1,200 and 1,800 seconds (ECO-BURN-002).
    // @spec CLI-NEW-004, CLI-NEW-014
    @Test func flamesLightUpOneByOne() throws {
        func lit(_ seconds: Int, without: [String] = []) throws -> Int? {
            try panel(machine(without: without) { $0.tick = 9000; $0.boost = .init(startId: "b", endTick: 9100, cyclesBps: 30_000, opsBps: 30_000, since: 9000 - seconds); $0.cooldownUntil = 9100 }).overclock.flames
        }
        #expect(try [0, 599, 600, 1200, 1799, 1800, 5000].map { try lit($0) } == [0, 0, 1, 2, 2, 3, 3] && lit(1800, without: ["slowBurn"]) == nil)
    }
    // @spec CLI-NEW-014
    @Test func theKeyShowsNoDigitsThatNobodyReads() throws {
        let brief = try panel(machine()).overclock.brief; #expect(brief.hasPrefix("×") && (brief.split(separator: ".").dropFirst().first?.count ?? 0) <= 2, "\(brief)")
    }
    // @spec CLI-NEW-005, CLI-NEW-014
    @Test func oneKeyPlacesAnOrder() async throws {
        #expect(try panel(machine(without: ["shoppingList"])).order == nil && panel(machine { $0.cycles = "0" }).order?.ready == false)
        let (p, g) = try await Phone.networker(machine { $0.networks!.cores = "49"; $0.cycles = "9" + String(repeating: "0", count: 90) }, big); await g.pictured(.digitalSingularity)
        #expect(g.screen.panel.order?.ready == true); let had = g.screen.state.networks!.cores
        #expect(await g.tap(.order) == .saved); #expect(g.screen.state.networks!.cores != had)
        let told = try #require(extras(g), "\(g.screen.notices)"); #expect(told.hasPrefix("Bought ") && told.contains(" parts"), "\(told)")
        await p.connect(g); #expect(p.contractProblems == [] && g.screen.status == .synced)
    }
    // @spec CLI-NEW-006, CLI-NEW-014
    @Test func threeSlotsStandInLabAndJobs() throws {
        let s = machine(); #expect(try panel(s).labs == 3 && hub(s).jobs.slots.filter { !$0.own }.count == 3)
        let less = machine(without: ["thirdLab", "thirdJob"]); #expect(try panel(less).labs == 2 && hub(less).jobs.slots.filter { !$0.own }.count == 2)
    }
    // Pins: a round of 5 jobs (economy, Big tree rules).
    // @spec CLI-NEW-007, CLI-NEW-014
    @Test func marksCountARoundOfJobs() throws {
        let own = try #require(big.tasks.kinds.first { $0.by != nil }).item, plain = big.tasks.kinds.filter { $0.by == nil }
        func stamps(_ a: Int, _ b: Int) throws -> Stamps? { try hub(machine { $0.networks!.tasks.finished = [.init(item: plain[0].item, count: a), .init(item: plain[1].item, count: b), .init(item: own, count: 3)] }).jobs.stamps }
        #expect(try stamps(5, 2) == Stamps(of: 5, filled: 2) && stamps(5, 2)?.next == false && stamps(7, 2)?.next == true && stamps(5, 5)?.filled == 0)
        #expect(try hub(machine(without: ["stampCard"])).jobs.stamps == nil)
    }
    // @spec CLI-NEW-008, CLI-NEW-014
    @Test func anyCompanionTakesAnOffer() async throws {
        let s = machine { $0.skills.removeAll { $0.item == "autoJobs" }; $0.networks!.tasks.auto = false }, (p, g) = try await Phone.networker(s, big), offer = try #require(g.screen.hub.jobs.offers.first)
        #expect(offer.others.count == s.companions.count && offer.with(nil) == offer)
        let who = try #require(offer.others.last { $0.training.face != offer.training?.face }).training.face, mine = offer.with(who.item)
        #expect(mine.training?.face == who && mine.pays == offer.pays && mine.spoken.contains(who.name))
        #expect(await g.tap(.startJob(mine.item, pay: mine.pay, trains: who.item)) == .saved)
        #expect(g.screen.state.tasks.running.contains { $0.item == mine.item.rawValue && $0.companion == who.item.rawValue })
        await p.connect(g); #expect(p.contractProblems == [])
        #expect(try hub(machine(without: ["yourPick"])).jobs.offers.allSatisfy { $0.others.isEmpty })
    }
    // @spec CLI-NEW-009, CLI-NEW-014
    @Test func theSecondCompanionIsTheOneThatLearns() throws {
        let s = machine { $0.networks!.companions = $0.networks!.companions!.enumerated().map { i, k in .init(item: k.item, lessons: i == 4 ? 2 : 50 + i) } }, mates = s.companions
        let offer = try #require(hub(s).jobs.offers.first), also = try #require(offer.also)
        #expect(also.item.rawValue == mates[offer.training!.face.item.rawValue == mates[4].item ? 0 : 4].item || offer.training!.face.item.rawValue == mates[4].item)
        // What the engine gives at the end of the job is what the offer said.
        let started = try NetworksRules.run([.init(eventId: "a", deltaSeconds: 0, activity: "active", action: .init(kind: "startTask", item: offer.item.rawValue, quotedCost: nil, ceiling: nil, companion: offer.training!.face.item.rawValue))], from: s, catalog: big).0
        let slot = try #require(hub(started).jobs.slots.first { $0.item == offer.item }); #expect(slot.also == offer.also && slot.trains == offer.training?.face)
        struct Lesson: Decodable { var kind: String, sourceId: String, targetId: String }
        let ends = try NetworksRules.run([.init(eventId: "b", deltaSeconds: offer.seconds, activity: "active", action: .init(kind: "wait", item: nil, quotedCost: nil, ceiling: nil))], from: started, catalog: big, effects: Lesson.self).1
        #expect(ends.first { $0.kind == "lessons" && $0.sourceId == "a" }?.targetId == also.item.rawValue)
        #expect(try hub(machine(without: ["sharedLunch"])).jobs.offers.allSatisfy { $0.also == nil })
    }
    // @spec CLI-NEW-010, CLI-NEW-014
    @Test func everyJobOfACompanionIsShown() throws {
        let (s, _) = try NetworksRules.run([.init(eventId: "a", deltaSeconds: 5, activity: "active", action: .init(kind: "wait", item: nil, quotedCost: nil, ceiling: nil))], from: machine(), catalog: big)
        let own = s.tasks.running.filter { r in big.tasks.kinds.contains { $0.item == r.item && $0.by != nil } }
        #expect(try own.count == min(2, big.tasks.kinds.filter { $0.by != nil }.count) && hub(s).jobs.slots.filter(\.own).count == own.count)
    }
    // Pins: half of the result that was not chosen (economy, Big tree rules).
    // @spec CLI-NEW-011, CLI-NEW-014
    @Test func theOtherResultSaysWhatItGives() throws {
        let pair = big.companions!.pairs[0], one = pair.results[0], other = pair.results[1], with = { (without: [String]) in machine(without: without) { $0.networks!.pairs = [.init(item: one.item, cost: one.cost, bonuses: one.effects.map(\.bonus))] } }
        let card = try #require(hub(with([])).companions.cards.first { $0.face.item.rawValue == pair.companions[0] }), half = try #require(card.results.first { $0.item.rawValue == other.item })
        #expect(half.half && !half.chosen && half.about == "Half · " + Brief.about(other.effects.map { var e = $0; e.bonus /= 2; return e }) && card.results.first { $0.chosen }?.half == false)
        #expect(try hub(with(["bothWays"])).companions.cards.flatMap(\.results).allSatisfy { !$0.half })
    }
    // Pins: a fifth of what a leader gives (economy, Big tree rules).
    // @spec CLI-NEW-012, CLI-NEW-014
    @Test func whoStaysAtHomeIsNamed() throws {
        let away: (inout MachineState) -> Void = { s in s.networks!.outposts = [.init(item: "orbit", companion: "echo", climbed: 3, cost: 5, bonus: 600)] }, page = try hub(machine("digitalSingularity", without: [], away)).outposts
        #expect(page.share == "20%" && page.home.count == page.leads.count - 1 && !page.home.contains { $0.item.rawValue == "echo" })
        #expect(try hub(machine("digitalSingularity", without: ["homeTeam"], away)).outposts.home.isEmpty && hub(machine { $0.networks!.outposts = [] }).outposts.home.isEmpty)
        // Faster climbs shorten the way, so the share of it that is done is larger.
        let share = { (without: [String]) in try hub(machine(without: without) { $0.networks!.outposts = [.init(item: "orbit", companion: "echo", climbed: 3, worked: big.outposts!.climbs[3] / 2, cost: 5, bonus: 600)] }).outposts.places[0].post!.share }
        #expect(try abs(share(["tailwind"]) - 0.5) < 0.01 && abs(share([]) - 0.625) < 0.01)
    }
    // @spec CLI-NEW-013, CLI-NEW-014
    @Test func threeUniversesRunAtOnce() throws { #expect(try hub(machine()).universes.places == 3 && hub(machine(without: ["threeWorlds"])).universes.places == 2) }
    // The numbers are only for the words.
    // @spec CLI-NEW-015
    @Test func universesSayTheirInsights() throws {
        func effect(_ text: String) throws -> Rules.Effect { try JSONDecoder().decode(Rules.Effect.self, from: Data(text.utf8)) }
        var done = Finished(); done.add(try effect(#"{"kind":"universeFinished","sourceId":"u","targetId":"u","laws":["lowGravity","twoSuns"]}"#), big, star: 0); #expect(done.message?.contains("Insight") == false)
        done.insights = 5; #expect(done.message?.hasSuffix(" complete · Production ×15 · 5 Insights") == true, "\(done.message ?? "")")
    }
    // A thousand jobs that each pay the most would not fit into a whole number of the phone.
    // @spec CLI-JOB-025
    @Test func labTimeStopsAtItsLimit() throws {
        let most = (1 << 53) - 1, job = try JSONDecoder().decode(Rules.Effect.self, from: Data(#"{"kind":"taskFinished","sourceId":"x","targetId":"search","labSeconds":\#(most)}"#.utf8))
        var paid = Paid(); for _ in 0..<1100 { paid.add(job, engineRules) }
        #expect(paid.count == 1100 && paid.lab == most && paid.text.hasSuffix(" of lab time"), "\(paid.text)")
    }
    // @spec CAT-MIG-047
    @Test func theMoveSaysWhatItPaid() throws {
        let told = { (insights: Int) in Card(.init(stages: [], before: "1000", after: "1000", insights: insights, from: 9), engineRules.catalog, away: nil) }
        #expect(told(1240).spend && told(1240).text.contains("1,240 Insights") && told(1240).spoken.contains("1,240 Insights") && !told(0).spend, "\(told(1240).text)")
    }
}

#if DEBUG && os(iOS)
import Foundation

/// Used only by the isolated UI-test launcher. Each scenario is confined to a temporary save and an in-process transport.
private struct StillClock: DeviceClock {
    let wall = Date(timeIntervalSince1970: 1_800_000_000)
    let continuous = 100.0
    let bootSession: String? = "frozen"
    func sleep(seconds: Double) async throws { try await Task.sleep(for:.seconds(seconds)) }
}
extension Environment {
    public mutating func prepareJourney(_ name: String) throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        if ["powerCatalogRevisions","cappedReturnWithNewCopper","removeCopperOnReportLink","oneOpenSlowCommit","tiedJobs","planEligibilityChanges","planWriteFails","planForOneProject","ordersOffHourAway","duplicateNameFrozenClock","frozenOverclock","frozenServer","boardFits","threeInsights","adaServer","recoveredServerNewDevice","longBuild","twoEditedMatchesThenThirdAndDuplicate"].contains(name) { clock = StillClock() }
        if name.hasPrefix("changeDuringPress.") || name == "returnBoundary" { clock = StillClock() }
        if JourneyService.handles(name) {
            clock = StillClock()
            transport = JourneyService(name)
            connection = { .wifi }
        }
        if name == "hub.ranking" { transport = JourneyRanking(); connection = { .wifi } }
        // The scenarios of the Hub play by the newest rules, and the others by those they were written for.
        if !name.hasPrefix("hub.") { catalogs = { Array(try Catalog.bundled().prefix(5)) } }
        if name.hasPrefix("oldRules.") || name == "incompatibleBuild" {
            let version = Int(name.suffix(1)) ?? 3
            catalogs = { Array(try Catalog.bundled().prefix(version)) }
        }
    }
}

extension Game {
    public func seedJourney(_ name: String) async throws {
        if name == "incompatibleBuild" { try await store.require(build:environment.build+1) }
        if let rules, let book = rules.catalog.growth {
            let server = ["powerCatalogRevisions","cappedReturnWithNewCopper","removeCopperOnReportLink","replaceSiblingDuringConfirmation","swapEnds","swapTakenOnConfirm","oneOpenSlowCommit","slowUploadThenSlowRestore","firstSwitchFailsThenSucceeds","signedInUnsentAccountWarning","longBuild","frozenOverclock","frozenServer","adaServer","recoveredServerNewDevice","boardFits","threeInsights","durationChangesOnPress","planEligibilityChanges","tiedJobs","ordersOffHourAway","orderWriteFails","planWriteFails","planForOneProject"]
            if server.contains(name) || name.hasPrefix("changeDuringPress.") {
                try await seedMachine(store,book:book,name:name)
            }
        }
        if name.hasPrefix("hub."), let c = rules?.catalog.networks { try await seedHub(c, name) }
        let source = store
        switch name {
        case "changeDuringPress.target":
            await source.replaceNextOffer { $0.item = .memory }
        case "changeDuringPress.gainBelowDisplayPrecision":
            // An exact gain changes by a thousandth while the compact label stays the same.
            await source.replaceNextOffer { row in
                guard case .operations(var gain) = row.gain else { assertionFailure("Expected an Operations gain"); return }
                gain.exact += ".001"
                row.gain = .operations(gain)
            }
        case "changeDuringPress.count":
            beforePurchase = { [weak self] in self?.buy(.ten); self?.beforePurchase = nil }
        case "changeDuringPress.price","changeDuringPress.eligibility","changeDuringPress.expiry":
            if name.hasSuffix("expiry") {
                try await source.change { $0.state.boost = .init(startId:"boost",endTick:1,cyclesBps:30000,opsBps:30000) }
            }
            beforePurchase = { [weak self] in
                self?.beforePurchase = nil
                do {
                    try await source.change { r in
                        if name.hasSuffix("price") { r.state.priceLevel = Digits.times(r.state.priceLevel,2) }
                        if name.hasSuffix("eligibility") { r.state.cycles = "0" }
                        if name.hasSuffix("expiry") { r.state.boost = nil }
                    }
                } catch { assertionFailure("Could not update the offer") }
            }
        case "powerCatalogRevisions":
            let fresh = screen.state
            try await source.change { $0.state.unlocks.removeAll { $0.feature == "server" } }
            afterBackground = { [weak self] in
                guard let self, let book = self.rules?.catalog.growth else { throw NotNow.gone }
                try await self.seedMachine(source,book:book,name:"frozenServer")
                self.afterBackground = { [weak self] in
                    try await source.removeJourneyRegulator()
                    self?.afterBackground = { try await source.change { $0.state = fresh } }
                }
            }
        case "returnBoundary":
            await source.enterForeground()
            await source.enterBackground()
            try await source.change { $0.mark -= 59; $0.continuous -= 59 }
            await source.enterForeground()
            afterBackground = {
                try await source.change { $0.mark -= 60; $0.continuous -= 60 }
            }
        case "cappedReturnWithNewCopper","removeCopperOnReportLink":
            guard let book = rules?.catalog.growth, let order = book.tree.flatMap(\.places).joined().first(where:{ $0.item == "orders" }) else { throw NotNow.gone }
            let initial = screen.state
            try await source.change { r in
                r.state.cores = 4
                r.state.skills = [.init(item:"orders",cost:order.cost,bonuses:order.effects.map(\.bonus))]
                r.state.orders = .init(parts:false,upgrades:false,designs:true,reserveBps:0)
            }
            await source.enterForeground()
            await source.enterBackground()
            try await source.change { $0.mark -= 86400; $0.continuous -= 86400 }
            await source.enterForeground()
            if name == "removeCopperOnReportLink" { try await source.change { $0.state = initial } }
        case "otherSaveFurther":
            await source.showOtherSave()
        case "replaceSiblingDuringConfirmation":
            beforeDecision = { try await source.replaceJourneySibling() }
        case "swapTakenOnConfirm":
            beforeDecision = { try await source.change { $0.state.rebuild = false } }
        case "durationChangesOnPress":
            guard let book = rules?.catalog.growth, let lab = book.tree.flatMap(\.places).joined().first(where:{ $0.item == "labs" }) else { throw NotNow.gone }
            beforeDecision = {
                try await source.change { $0.state.skills.append(.init(item:lab.item,cost:lab.cost,bonuses:lab.effects.map(\.bonus))) }
            }
        case "ordersOffHourAway":
            afterBackground = {
                try await source.change { $0.continuous -= 3600; $0.mark -= 3600 }
            }
        case "oneOpenSlowCommit":
            beforePurchase = { try? await Task.sleep(for:.seconds(2)) }
            afterBackground = { try await source.change { $0.state.cores = 15 } }
        case "planEligibilityChanges":
            afterBackground = {
                try await source.change { $0.state.research.append(.init(feature:"lowPower",level:10,bonusBps:20000)) }
            }
        case "tiedJobs":
            afterBackground = { [weak self] in
                // Hold both slots at the completion boundary until the next engine step.
                try await source.change { $0.state.tick = 5 }
                Task { [weak self] in
                    do {
                        try await Task.sleep(for:.seconds(4))
                        try await source.change { $0.continuous -= 1; $0.mark -= 1 }
                        await self?.show()
                    } catch { assertionFailure("Could not advance the lab") }
                }
            }
        default: break
        }
        if name == "adaServer", let profile {
            try saveProfile(.init(name:"Ada",portrait:1,title:1),original:profile)
        }
        if name == "duplicateNameFrozenClock", let profiles {
            let other = try profiles.open(newId(),verified:nil)
            _ = try profiles.write(.init(name:"**Ada**"),for:other)
        }
        if name == "failFirstBuyCommit" {
            try await store.change { $0.state.cycles = "500" }
            await store.failNextEntry("buy")
        }
        if name == "planWriteFails" {
            beforeDecision = { try? await Task.sleep(for: .seconds(2)) }
            await store.failNextEntry("planOn")
        }
        if name == "orderWriteFails" { await store.failNextEntry("setOrders") }
        if environment.transport is JourneyRanking {
            try Vault(store: environment.secrets).keep(.init(.init(profileId: "journey", deviceId: "device", sessionId: "session", linked: false, accessToken: "fake", refreshToken: "fake")), for: screen.saveId)
        }
        if let service = environment.transport as? JourneyService {
            let session = Vault.Session(.init(profileId:"journey",deviceId:"device",sessionId:"session",linked:true,accessToken:"fake",refreshToken:"fake"))
            try Vault(store:environment.secrets).keep(session,for:screen.saveId)
            try await store.signedIn(session)
            let data = try Catalog.bundled()[4]
            let latest = try Rules(engine:environment.engine,catalog:data)
            var state = await store.record.state
            if name.hasPrefix("oldRules."), let book = latest.catalog.growth {
                var env = environment
                env.catalogs = { try Array(Catalog.bundled().prefix(5)) }
                let other = try Store(creating:env.directory.appendingPathComponent("remote.sqlite"),saveId:newId(),session:nil,offset:nil,environment:env)
                try await seedMachine(other,book:book,name:"threeInsights")
                state = await other.record.state
            }
            var earlier = state
            if name == "slowUploadThenSlowRestore", let book = latest.catalog.growth {
                let other = try Store(creating:environment.directory.appendingPathComponent("archive.sqlite"),saveId:newId(),session:nil,offset:nil,environment:environment)
                try await seedMachine(other,book:book,name:"threeInsights")
                earlier = await other.record.state
            }
            try await service.configure(state,earlier:earlier,catalog:data,id:latest.catalog.catalogId)
            if name == "slowUploadThenSlowRestore" {
                let now = environment.clock.wall
                _ = try await store.adopt(service.checkpoint(),heard:.init(server:now,continuous:environment.clock.continuous,wall:now),through:nil)
                await show()
                if let profile { try saveProfile(.init(name:"Ada"),original:profile) }
                guard await tap(.overclock) == .saved else { throw NotNow.gone }
                await service.setUploaded(store.record.state)
            }
        }
        try await seedProfiles(name)
        await show()
        if name == "frozenOverclock" { _ = await tap(.overclock) }
    }

    /// A machine on the rules with jobs. `hub.jobs` has two job slots and no job, `hub.closed` stands one step after Data Center, `hub.choice` can choose its first Breakthrough, `hub.stage` reaches Compute Grid at once, and `hub.skills` has every branch open and nothing learned.
    /// `hub.tree.mid` stands in Planetary Network with the first new skills, and `hub.tree.late` at the ending with two crowns.
    /// `hub.perks` has just reached Neural Network, where perks open, and `hub.perks.late` stands at the ending with every perk, two of them at their last level.
    /// `hub.daily` is in the middle of a week of Daily with a prize to open, and `hub.daily.late` near the end of one after the last step.
    /// `hub.early` stands before Processor, where the season opens.
    /// `hub.at.<stage>` has just reached the stage and met everybody, `hub.mates` stands in General Intelligence with somebody to meet.
    /// `hub.outposts` stands in Lunar Grid with an outpost in Orbit and the Moon still to open, and `hub.leaders` in Dyson Swarm with two outposts and a free change. `hub.at.<stage>` has an outpost in every place that is open by then.
    /// `hub.universes` can start its first universe, `hub.worlds` has six complete lines and two universes under way, `hub.star` has to choose a law for its first full star, and `hub.ending` reaches the last step at once. From Galactic Intelligence on `hub.at.<stage>` has two complete lines and one universe under way.
    private func seedHub(_ c: NetworksCatalog, _ name: String) async throws {
        guard let book = rules else { return }
        let g = Growth(c), stage = name.hasPrefix("hub.at.") ? String(name.dropFirst(7)) : ["hub.daily": "computeGrid", "hub.daily.late": "digitalSingularity", "hub.plan": "processor", "hub.early": "adder", "hub.closed": "dataCenter", "hub.choice": "quantumComputer", "hub.mates": "generalIntelligence", "hub.outposts": "lunarGrid", "hub.leaders": "dysonSwarm", "hub.universes": "galacticIntelligence", "hub.worlds": "universeEngine", "hub.star": "digitalSingularity", "hub.ending": "digitalSingularity", "hub.tree.mid": "planetaryNetwork", "hub.tree.late": "digitalSingularity", "hub.perks": "neuralNetwork", "hub.perks.late": "digitalSingularity"][name] ?? "edgeNetwork"
        let rungs = g.ladder, i = c.stages.firstIndex { $0.feature == stage }!, passed = c.stages[...i], next = c.stages[min(i + 1, c.stages.count - 1)], late = i > c.stages.firstIndex { $0.feature == "neuralNetwork" }!
        let count = ["hub.tree.late", "hub.perks.late", "hub.daily.late"].contains(name) ? rungs.count : name == "hub.ending" ? rungs.count - 1 : name == "hub.stage" ? rungs.lastIndex { $0.stage == stage }! + 1 : rungs.firstIndex { $0.stage == stage && $0.number == (late ? 2 : 1) }! + 1
        // About half of what the picture of the stage has places for.
        let zeros = ["adder": 2, "processor": 3, "dataCenter": 20, "edgeNetwork": 22, "computeGrid": 24, "quantumComputer": 27, "neuralNetwork": 32, "artificialIntelligence": 36, "generalIntelligence": 40, "superintelligence": 43, "autonomousFactory": 46, "planetaryNetwork": 50, "planetaryComputer": 53, "orbitalComputer": 57, "lunarGrid": 62, "dysonSwarm": 67, "matrioshkaBrain": 72, "interstellarNetwork": 78, "galacticIntelligence": 84, "blackHoleComputer": 92, "realitySimulator": 97, "universeEngine": 102, "digitalSingularity": 112][stage] ?? 12
        let parts = "3" + String(repeating: "0", count: zeros)
        try await store.change { r in
            var s = r.state
            s.operations = rungs[count - 1].operations; s.steps = count; s.insights = name == "hub.skills" ? 200 : rungs.prefix(count).reduce(0) { $0 + $1.insights }
            s.speed = passed.reduce("1") { Digits.times($0, $1.speed) }; s.priceLevel = passed.reduce("1") { Digits.times($0, $1.prices) }
            s.unlocks = passed.map { .init(feature: $0.feature, source: $0.feature, catalogId: c.catalogId, tick: 0) }
            s.rebuild = true; s.goal = .init(feature: next.feature, operations: next.operations); s.cycles = String(repeating: "9", count: s.has("galacticIntelligence") ? 300 : s.has("orbitalComputer") ? 119 : late ? 110 : 60)
            var n = s.networks ?? .init(); n.cores = parts; n.memory = parts; n.supplies = parts; n.links = s.has("dataCenter") ? parts : "0"; n.tasks.auto = true
            if name == "hub.choice" { n.challengesDone = [c.challenges[0].item] }
            else if let one = c.challenges.first(where: { s.has($0.from) }) {
                if late { n.challengesDone = [one.item]; n.breakthroughs = c.breakthroughs.prefix(1).map { .init(item: $0.item, bonuses: $0.effects.map(\.bonus)) } } else { n.challenge = .init(item: one.item, goal: one.operations + "000", done: "0") }
            }
            if let mates = c.companions, late {
                let here = mates.kinds.filter { k in rungs.prefix(count).contains { "\($0.stage).\($0.number)" == k.from } }
                n.companions = here.enumerated().map { .init(item: $1.item, lessons: [130, 45, 25, 70, 30, 12, 65, 20, 5][$0]) }
                r.met = Set((name == "hub.mates" ? here.dropLast() : here[...]).map(\.item))
            }
            if let posts = c.outposts {
                n.outposts = []; n.spareSeconds = 0; n.leaderChange = name == "hub.leaders"
                if s.has("orbitalComputer") {
                    let past = s.has("galacticIntelligence") ? 3 : 2; n.challengesDone = c.challenges.prefix(past).map(\.item); n.breakthroughs = c.breakthroughs.prefix(past).map { .init(item: $0.item, bonuses: $0.effects.map(\.bonus)) }
                    n.challenge = c.challenges.dropFirst(past).first { s.has($0.from) }.map { .init(item: $0.item, goal: $0.operations + "000", done: "0") }
                }
                let open = posts.places.filter { p in rungs.prefix(count).contains { "\($0.stage).\($0.number)" == p.from } }, here = name == "hub.at.orbitalComputer" ? [] : name == "hub.outposts" || name == "hub.leaders" ? Array(open.dropLast()) : open
                n.outposts = zip(here, zip(["echo", "dynamo", "atlas", "frost", "hunch"], [9, 4, 7, 2, 0])).map { p, who in .init(item: p.item, companion: who.0, climbed: name == "hub.leaders" && who.0 == "echo" ? 19 : who.1, worked: 0, cost: p.cost, bonus: p.bonus) }
            }
            if c.ruleVersion > 9 { n.paidInsights = .init(steps: rungs.prefix(count).reduce(0) { $0 + $1.insights }, universes: 0) }
            if c.daily != nil { n.daily = .init() }
            if let first = c.pass?.seasons.first { n.pass = .init(first.item, earns: c.ruleVersion > 12) }
            s.networks = n
            if c.universes != nil { try! Self.seedUniverses(&s, c, name, book) }
            if name == "hub.ending" { s.operations = Digits.subtract(rungs.last!.operations, "1") }
            if name == "hub.stage" { s.operations = Digits.subtract(next.operations, "1") }
            let learned = name == "hub.plan" ? ["labs"] : name == "hub.jobs" || late ? ["lanes", "secondJob"] : []
            s.skills = g.skills.filter { learned.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) }
            if name.hasPrefix("hub.tree.") {
                // Everything before the crowns in the middle of the game up to the first new places, and at the ending all but the dead ends with two crowns.
                let end = name == "hub.tree.late", some = c.tree.prefix(end ? 8 : 5).flatMap { b in b.places.enumerated().filter { i, p in end ? p[0].levelBps == nil && b.needs?.contains { $0.contains(i + 1) } == true : i < 6 }.map { $1[0].item } } + (end ? ["perfectChip", "deepThought", "threeWorlds"] : ["goodCompany", "sharedLunch"])
                s.skills = g.skills.filter { some.contains($0.item) }.map { k in .init(item: k.item, cost: k.cost, bonuses: k.effects.map(\.bonus), level: k.levelBps == nil ? nil : k.item == "deepThought" ? 3 : 1) }
                s.insights = max(s.insights, s.skills.reduce(0) { $0 + $1.cost } + s.outposts.reduce(0) { $0 + $1.cost } + (end ? 1600 : 130))
            }
            if name.hasPrefix("hub.daily"), c.daily != nil { try! Self.seedDaily(&s, late: name == "hub.daily.late", book) }
            if name.hasPrefix("hub.perks") { s.research = [.init(feature: "parallelism", level: 9, bonusBps: 4500)] }
            if name == "hub.perks.late", let perks = c.perks?.kinds {
                let levels = ["perkOperations": 14, "perkCycles": 13, "perkParts": 10, "perkOverclock": 6, "perkAway": 9, "perkResearch": 7, "perkJobs": 15, "perkCompanions": 5, "perkOutposts": 3]
                s.skills += perks.compactMap { k in levels[k.item].map { level in .init(item: k.item, cost: (0..<level).reduce(0) { $0 + k.price(after: $1, tens: false) }, bonuses: k.effects.map(\.bonus), level: level) } }
                s.insights = max(s.insights, s.skills.reduce(0) { $0 + $1.cost } + s.outposts.reduce(0) { $0 + $1.cost } + 90)
            }
            r.state = s; r.pictured = stage; r.since = .init(tick: 0, operations: s.operations)
        }
    }

    /// Two goals of today are finished, and the last prize that they brought waits. New ones come in nineteen hours.
    private nonisolated static func seedDaily(_ s: inout MachineState, late: Bool, _ book: Rules) throws {
        let now = try book.present(s), rates = now.output.rates, made = { (rate: String, seconds: Int) in Digits.times(rate, seconds) }
        var d = MachineState.Networks.Daily(); d.shift = (late ? 5 : 2) * 86_400 + 18_000
        func goal(_ item: String, _ need: Int, _ done: Int) -> MachineState.Networks.Daily.Goal { .init(item: item, need: "\(need)000", done: done == 0 ? "0" : "\(done)000") }
        let spend = MachineState.Networks.Daily.Goal(item: "spend", need: made(rates.cyclesMilli, 14_400), done: made(rates.cyclesMilli, 6300)), operations = MachineState.Networks.Daily.Goal(item: "operations", need: made(rates.operationsMilli, 14_400), done: made(rates.operationsMilli, 3600))
        d.goals = late ? [goal("climbs", 10, 7), goal("overclocks", 5, 5), goal("tasks", 10, 10), goal("projects", 50, 38), operations] : [goal("parts", 100, 62), goal("overclocks", 5, 5), goal("projects", 10, 10), goal("steps", 1, 0), spend]
        d.done = late ? 27 : 11; d.next = late ? 0 : 5
        d.prizes = late ? [.init(at: 20, insights: 100), .init(at: 25, insights: 200)] : [.init(at: 10, cycles: made(rates.cyclesMilli, 10_800))]
        s.networks!.daily = d
        // The same goals have brought the first season to level 22, with three rewards waiting, or past the last level of the second.
        if let pass = book.catalog.networks?.pass, let worth = now.extra?.pass {
            let met = pass.seasons.prefix(late ? 2 : 1).map(\.item); var p = MachineState.Networks.Pass(met.last!); (p.number, p.weeks) = late ? (2, 2) : (1, 4)
            if pass.gains == nil { p.goals = late ? 145 : 57 } else { (p.goals, p.xp, p.counts) = (nil, late ? 10_320 : 4520, [.init(item: "projects", done: 4)]) }
            if late { p.medals = met.enumerated().map { .init(item: $1, number: $0 + 1) }; p.played = [met[0]] }
            p.rewards = (late ? [49, 51] : [20, 21, 22]).map { let pay = worth.now(pass.track(p.item)!.reward($0)); return .init(at: $0, cycles: pay?.cycles, insights: pay?.insights) }
            s.networks!.pass = p
        }
    }
    /// The amounts follow from what this machine makes in a second, so that a page shows ages that come within the hour.
    private nonisolated static func seedUniverses(_ s: inout MachineState, _ c: NetworksCatalog, _ name: String, _ book: Rules) throws {
        var u = MachineState.Networks.Universes(); defer { s.networks!.universes = u }
        guard s.has("galacticIntelligence"), name != "hub.universes" else { return }
        s.networks!.universes = u
        let rate = try book.quote(s, .init(kind: "overclock", item: nil, quotedCost: nil, ceiling: nil)).present?.rates.operationsMilli ?? "1000", laws = c.universes!.laws.map(\.item)
        func world(_ a: Int, _ b: Int, _ number: Int, _ star: Int, missing: Int) -> MachineState.Networks.World {
            // Three quarters of an hour are left to the age that needs one part in ten to the power of `missing`.
            let part = Digits.times(rate, 2700); return .init(laws: [laws[a], laws[b]], number: number, star: star, size: part + String(repeating: "0", count: missing), done: Digits.times(rate, 90))
        }
        func own(_ lit: [[Int]], _ hearts: Int = 0) { u.laws = laws.indices.map { i in .init(item: laws[i], marks: lit.filter { $0.contains(i) }.count, hearts: hearts) }.filter { $0.marks > 0 } }
        let pairs = laws.indices.flatMap { a in laws.indices.dropFirst(a + 1).map { [a, $0] } }
        if name == "hub.star" {
            u.begun = 16; u.done = 15; u.full = 1; own(pairs); u.running = [world(0, 1, 16, 2, missing: 6)]; u.stars = [.init(star: 2, begun: 1, lit: [])]
        } else {
            let lit = name == "hub.worlds" ? [[0, 1], [1, 2], [0, 2], [2, 3], [0, 4], [3, 4]] : [[0, 1], [1, 2]]
            u.done = lit.count; own(lit); u.running = [world(0, name == "hub.worlds" ? 3 : 2, lit.count + 1, 1, missing: 6)]
            if name == "hub.worlds" { u.running.append(world(1, 5, lit.count + 2, 1, missing: 2)) }
            u.begun = u.done + u.running.count; u.stars = [.init(star: 1, begun: u.begun, lit: lit.map { $0.map { laws[$0] } })]
        }
    }

    private func seedMachine(_ store:Store, book:Growth, name:String) async throws {
        // The stage that is still to come.
        let ahead = ["threeInsights": "processor", "planForOneProject": "computer"][name]
        let stages = Array(book.stages.prefix { $0.feature != ahead ?? "supercomputer" })
        let ladder = book.ladder.prefix { $0.stage != ahead ?? "server" || (ahead == nil && $0.number == 1 && $0.stage == "server") }
        try await store.change { r in
            var s = r.state
            s.steps = ladder.count
            s.insights = ladder.reduce(0) { $0 + $1.insights }
            s.operations = ladder.last!.operations
            s.unlocks = stages.map { .init(feature:$0.feature,source:$0.feature,catalogId:book.catalogId,tick:0) }
            s.speed = stages.reduce("1") { Digits.times($0,$1.speed) }
            s.priceLevel = stages.reduce("1") { Digits.times($0,$1.prices) }
            let goal = book.stages[stages.count]
            s.goal = .init(feature:goal.feature,operations:goal.operations)
            s.rebuild = true; s.supplies = 4; s.cycles = String(repeating:"9",count:54)
            if ["replaceSiblingDuringConfirmation","swapEnds","swapTakenOnConfirm"].contains(name) {
                let learned = ["dense","wide","planes","masks"] + (name.hasPrefix("swap") ? ["twin"] : [])
                s.cores = 100
                s.upgrades = [.init(item:"clock",level:1,bonus:500)]
                s.research = [.init(feature:"parallelism",level:4,bonusBps:2000)]
                s.skills = book.tree.flatMap(\.places).joined().filter { learned.contains($0.item) }.map { .init(item:$0.item,cost:$0.cost,bonuses:$0.effects.map(\.bonus)) }
            }
            if name == "oneOpenSlowCommit" { s.cores = 4 }
            if name == "durationChangesOnPress" || name == "tiedJobs" {
                s.research = [.init(feature:"parallelism",level:4,bonusBps:2000)]
            }
            if name == "tiedJobs" {
                s.skills = book.tree.flatMap(\.places).joined().filter { ["labs","notes","refinement","secondLab"].contains($0.item) }.map { .init(item:$0.item,cost:$0.cost,bonuses:$0.effects.map(\.bonus)) }
                s.jobs = [.init(startId:"first",feature:"parallelism",level:5,dueTick:5,paid:"1",bonusBps:500),
                          .init(startId:"second",feature:"lithography",level:1,dueTick:5,paid:"1",bonusBps:500)]
            }
            if ["planEligibilityChanges","planWriteFails","planForOneProject"].contains(name) { s.skills = book.tree.flatMap(\.places).joined().filter { $0.item == book.planSkill }.map { .init(item:$0.item,cost:$0.cost,bonuses:$0.effects.map(\.bonus)) } }
            if name == "longBuild" {
                s.cores = 100; s.memory = 100
                s.designs = book.goods.designs.filter { ["copper","bus","trench"].contains($0.item) }.map { .init(item:$0.item,bonus:$0.effects[0].bonus) }
            }
            if name.lowercased().contains("order") {
                s.skills = book.tree.flatMap(\.places).joined().filter { $0.item == "orders" }.map { .init(item:$0.item,cost:$0.cost,bonuses:$0.effects.map(\.bonus)) }
                s.orders = .init(parts:false,upgrades:false,designs:false)
            }
            r.state = s; r.pictured = stages.last!.feature; r.since = .init(tick:0,operations:s.operations)
        }
    }

    private func seedProfiles(_ name: String) async throws {
        guard let profiles, let profile else { return }
        let ada = Appearance(name:"Ada",portrait:1,title:1)
        let grace = Appearance(name:"Grace",portrait:2,title:2,showStage:true)
        let player = "journey-player"
        @discardableResult func bind(_ appearance: Appearance, proven: Bool = true) throws -> String {
            let save = newId()
            _ = try profiles.write(appearance,for:profiles.open(save,verified:nil))
            if proven { _ = try profiles.open(save,verified:player) }
            return save
        }
        switch name {
        case "receiptForOtherPlayerOnForeground":
            let original = store
            let id = profile.save
            try saveProfile(ada,original:profile)
            try await original.change { $0.profileId = player; $0.linked = true }
            await show()
            let other = try bind(grace,proven:false)
            let file = environment.directory.appendingPathComponent("saves/"+other+".sqlite")
            let second = try Store(creating:file,saveId:other,session:nil,offset:nil,environment:environment)
            guard let book = rules?.catalog.growth else { throw NotNow.gone }
            try await seedMachine(second,book:book,name:"frozenServer")
            try await open(save:other)
            let vault = Vault(store:environment.secrets)
            afterBackground = { [weak self] in
                self?.afterBackground = nil
                var receipt = Vault.Deletion(saveId:id,request:.init(path:"/v1/account/deletion",key:newId(),body:""),statusSecret:"fixture-status-secret",profile:player)
                try vault.update(receipt)
                receipt.deletionId = "receipt"
                try vault.update(receipt)
                try await original.change { $0.closed = true }
            }
        case "firstSwitchFailsThenSucceeds":
            try saveProfile(ada,original:profile)
            let other = try bind(grace,proven:false)
            let file = environment.directory.appendingPathComponent("saves/"+other+".sqlite")
            let second = try Store(creating:file,saveId:other,session:nil,offset:nil,environment:environment)
            guard let book = rules?.catalog.growth else { throw NotNow.gone }
            try await seedMachine(second,book:book,name:"frozenServer")
            beforeSwitch = { [weak self] in
                self?.beforeSwitch = { try await Task.sleep(for:.seconds(2)) }
                throw NotNow.gone
            }
        case "signedInUnsentAccountWarning":
            try await store.change { $0.linked = true; $0.profileId = player; $0.askDeletion = true }
            _ = await tap(.overclock)
        case "serverRecoveryHold":
            try await store.seedRecovery()
        case "twoEditedMatchesThenThirdAndDuplicate","choice.diskFull","choice.thirdMatch","choice.erasedMachine":
            try saveProfile(ada,original:profile)
            try await store.change { $0.profileId = player; $0.state.cycles = "500" }
            await show()
            let second = try bind(grace)
            reloadProfile()
            switch name {
            case "twoEditedMatchesThenThirdAndDuplicate":
                guard let book = rules?.catalog.growth else { throw NotNow.gone }
                let file = environment.directory.appendingPathComponent("saves/"+second+".sqlite")
                let other = try Store(creating:file,saveId:second,session:nil,offset:nil,environment:environment)
                try await seedMachine(other,book:book,name:"frozenServer")
                try await other.change { $0.profileId = player }
                // The active window still holds the first two candidates. Two more
                // verified arrivals will be visible when the database is reopened.
                try bind(Appearance(name:"Lin",portrait:3))
                try bind(grace)
            case "choice.diskFull":
                try profiles.db.rows("""
                    create temp trigger reject_choice before update on appearance
                    begin select raise(abort,'Storage full'); end
                    """)
            case "choice.thirdMatch": try bind(Appearance(name:"Lin",portrait:3))
            default: try profiles.remove(second,entire:false)
            }
        case _ where name.hasPrefix("deletion."):
            try saveProfile(ada,original:profile)
            try await store.change { $0.profileId = player }
            await show()
            let duplicate = name == "deletion.duplicateReceiptAfterConsolidation"
            let retiring = duplicate ? try bind(ada) : profile.save
            reloadProfile()
            let source = store
            let retire = { [weak self, weak profiles] () throws -> Void in
                guard let profiles else { throw NotNow.gone }
                if name == "deletion.interruptedCleanup" {
                    // The machine closes durably. The first removal rolls back, and
                    // a new process must retry before reading the appearance.
                    try profiles.db.rows("""
                        create temp trigger interrupt_cleanup before delete on appearance
                        begin select raise(abort,'Interrupted cleanup'); end
                        """)
                } else {
                    try profiles.remove(retiring,entire:true)
                    if duplicate { try profiles.remove(retiring,entire:true) }
                }
                Task { [weak self] in
                    do { try await source.change { $0.closed = true } }
                    catch { assertionFailure("Could not persist test account closure"); return }
                    await self?.show()
                }
            }
            if name == "deletion.beforeSave" { profiles.beforeWrite = retire }
            else { profiles.afterWrite = retire }
        case "concurrentProfileSave":
            // Leave the first window on its original revision. A separate writer commits.
            _ = try Profiles(environment.directory).write(grace,for:profile)
        case "unreadableAppearanceStaleReset":
            try await store.change { $0.state.cycles = "500" }
            try profiles.db.rows("update appearance set value=? where owner=?",Data("invalid".utf8),profile.owner)
            reloadProfile()
            try profiles.db.rows("update appearance set revision=revision+1 where owner=?",profile.owner)
        case "missingArtUntilRestart":
            try saveProfile(grace,original:profile)
        case "equalThenDifferent","oneEdited","explicitResetVersusEdit","onlyPreviewEdited","partlyVerified":
            if ["equalThenDifferent","partlyVerified"].contains(name) { try saveProfile(ada,original:profile) }
            if name == "explicitResetVersusEdit" { try saveProfile(Appearance(),original:profile) }
            try await store.change { $0.profileId = player }
            await show()
            if name == "equalThenDifferent" { try bind(ada) }
            try bind(name == "onlyPreviewEdited" ? Appearance(showStage:true) : grace,proven:name != "partlyVerified")
            reloadProfile()
        default: break
        }
    }
}

/// An isolated wire peer. It never forwards requests or receives real credentials.
actor JourneyService: Transport {
    static func handles(_ name:String) -> Bool {
        name.hasPrefix("oldRules.") || ["archivesOfflineThenPageTwoFails","slowUploadThenSlowRestore"].contains(name)
    }
    let name: String
    private var catalog = Data(), reference = [String:String]()
    private var current: MachineState?, earlier: MachineState?, uploaded: MachineState?
    private var listings = 0
    private var restored = false, manual = false, committed = false
    init(_ name: String) { self.name = name }
    func configure(_ state:MachineState, earlier: MachineState, catalog: Data, id:String) throws {
        self.current = state
        self.earlier = earlier
        self.catalog = catalog
        reference = ["catalogId":id,"digest":sha256(catalog)]
    }
    func setUploaded(_ state: MachineState) { uploaded = state }
    func manualSync() { manual = true }
    private func json(_ state: MachineState) throws -> Any { try JSONSerialization.jsonObject(with:JSONEncoder().encode(state)) }
    private func branch(_ state:MachineState) throws -> [String:Any] {
        ["deviceName":"iPhone","purchaseCount":1,"state":try json(state)]
    }
    private var position: [String:Any] { ["generation":restored ? 2 : 1,"revision":committed ? 1 : 0,"checkpointId":restored ? "restored" : committed ? "committed" : "start"] }
    private func head() throws -> [String:Any] {
        guard let current else { throw NotNow.offline }
        return ["position":position,"state":try json(current),"catalog":reference,"anchor":stamp(StillClock().wall),"streamId":"journey","nextSequence":committed ? 2 : 1]
    }
    func checkpoint() throws -> Data { try JSONSerialization.data(withJSONObject:head()) }
    func send(_ request:Request) async throws -> Response {
        guard let current, let earlier else { throw NotNow.offline }
        func reply(_ body:[String:Any]) throws -> Response {
            .init(status:200,body:try JSONSerialization.data(withJSONObject:body))
        }
        let path = request.path
        switch path {
        case _ where path.hasPrefix("/v1/bootstrap?"):
            guard manual || (name == "slowUploadThenSlowRestore" && listings > 0) else { throw NotNow.offline }
            return try reply(["active":reference,"migratesFrom":[],"minimumBuild":1])
        case _ where path.hasPrefix("/v1/catalogs/"):
            return Response(status:200,body:catalog)
        case "/v1/sync":
            return try reply(["head":head(),"conflicts":[String]()])
        case "/v1/archives", "/v1/archives?cursor=more":
            if path == "/v1/archives" { listings += 1 }
            let more = path.hasSuffix("=more")
            if name == "archivesOfflineThenPageTwoFails" {
                if listings == 1 || (listings == 2 && more) { throw NotNow.offline }
                if listings == 2 { try await Task.sleep(for:.seconds(2)) }
            }
            let item:[String:Any] = ["archiveId":more ? "second" : "first","branch":try branch(earlier),"expiresAt":"2030-01-01T00:00:00Z"]
            var body:[String:Any] = ["items":[item]]
            if !more && name == "archivesOfflineThenPageTwoFails" { body["nextCursor"] = "more" }
            return try reply(body)
        case "/v1/replays":
            guard let uploaded else { throw NotNow.offline }
            try await Task.sleep(for:.seconds(2))
            self.current = uploaded
            committed = true
            return try reply(["uploadId":"upload","status":"committed","nextChunk":1,"head":head()])
        case "/v1/archives/first/restore":
            guard committed else { throw NotNow.gone }
            try await Task.sleep(for:.seconds(2))
            restored = true
            self.current = earlier
            return try reply([:])
        default: throw NotNow.offline
        }
    }
}
/// Answers only about the ranking, with the player in place 1,204 of 9,870. Everything else is offline.
actor JourneyRanking: Transport {
    private var name = "Quiet Relay 41", portrait = 0, hidden = false, names = 0
    private func entry(_ place: Int) -> [String: Any] {
        let own = place == 1204 && !hidden, words = ["Lunar Byte", "Copper Comet", "Velvet Signal", "Hidden Harbor", "Patient Circuit", "Silver Orbit", "Little Engine"]
        return ["place": place, "name": own ? name : "\(words[place % 7]) \(1 + place * 7 % 99)", "portrait": own ? portrait : place % 4, "stage": place < 4 ? "digitalSingularity" : place < 100 ? "universeEngine" : "quantumComputer", "step": place < 4 ? 5 - place : 2, "digits": "\(987 - place % 800)", "length": place < 100 ? 140 - place / 2 : 27, "own": own]
    }
    private var own: [String: Any] { ["status": hidden ? "hidden" : "shown", "name": name, "portrait": portrait].merging(hidden ? [:] : ["place": 1204]) { $1 } }
    func send(_ request: Request) async throws -> Response {
        func reply(_ body: [String: Any]) throws -> Response { .init(status: 200, body: try JSONSerialization.data(withJSONObject: body)) }
        switch request.path {
        case "/v1/ranking": return try reply(["players": hidden ? 9869 : 9870, "entries": (hidden ? Array(1...7) : [1, 2, 3, 1202, 1203, 1204, 1205]).map(entry), "own": own])
        case "/v1/ranking/top": return try reply(["entries": (1...100).map(entry)])
        case "/v1/ranking/entry":
            let change = try request.body.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            if change["anotherThan"] as? String == name { names += 1; name = ["Copper Comet 7", "Patient Circuit 88"][names % 2] }
            if let p = change["portrait"] as? Int { portrait = p }
            if let h = change["hidden"] as? Bool { hidden = h }
            return try reply(own)
        default: throw NotNow.offline
        }
    }
}
#endif

import Foundation

public struct Unlock: Codable, Sendable, Equatable {
    public var feature: String, source: String, catalogId: String, tick: Int
    public init(feature: String, source: String, catalogId: String, tick: Int) { self.feature = feature; self.source = source; self.catalogId = catalogId; self.tick = tick }
}
/// One machine. `stateVersion` says which rules it follows, and with that which fields it has.
public struct MachineState: Codable, Sendable, Equatable {
    public struct Absence: Codable, Sendable, Equatable { public var used: Int, allowance: Int; public init(used: Int, allowance: Int) { self.used = used; self.allowance = allowance } }
    public struct Boost: Codable, Sendable, Equatable {
        public var startId: String, endTick: Int
        /// Whole factors up to version 2, and basis points from version 3 on.
        public var cyclesFactor: Int?, opsFactor: Int?, cyclesBps: Int?, opsBps: Int?
        /// The tick from which it has run without a break, from version 10 on.
        public var since: Int?
        public init(startId: String, endTick: Int, cyclesFactor: Int, opsFactor: Int) { self.startId = startId; self.endTick = endTick; self.cyclesFactor = cyclesFactor; self.opsFactor = opsFactor }
        public init(startId: String, endTick: Int, cyclesBps: Int, opsBps: Int, since: Int? = nil) { self.startId = startId; self.endTick = endTick; self.cyclesBps = cyclesBps; self.opsBps = opsBps; self.since = since }
    }
    public struct Job: Codable, Sendable, Equatable {
        public var startId: String, feature: String?, level: Int, dueTick: Int, paid: String, bonusBps: Int
        public init(startId: String, feature: String? = nil, level: Int, dueTick: Int, paid: String, bonusBps: Int) { self.startId = startId; self.feature = feature; self.level = level; self.dueTick = dueTick; self.paid = paid; self.bonusBps = bonusBps }
    }
    public struct Installed: Codable, Sendable, Equatable { public var item: String, level: Int, bonus: Int; public init(item: String, level: Int, bonus: Int) { self.item = item; self.level = level; self.bonus = bonus } }
    public struct Built: Codable, Sendable, Equatable { public var item: String, bonus: Int; public init(item: String, bonus: Int) { self.item = item; self.bonus = bonus } }
    public struct Studied: Codable, Sendable, Equatable { public var feature: String, level: Int, bonusBps: Int; public init(feature: String, level: Int, bonusBps: Int) { self.feature = feature; self.level = level; self.bonusBps = bonusBps } }
    public struct Plan: Codable, Sendable, Equatable { public var order: [String], ceiling: String; public init(order: [String], ceiling: String) { self.order = order; self.ceiling = ceiling } }
    /// A learned skill with what it cost and what it gives. Only a skill without an end has a `level`, from version 10 on, and its cost is everything that was paid for it.
    public struct Learned: Codable, Sendable, Equatable { public var item: String, cost: Int, bonuses: [Int], level: Int?; public init(item: String, cost: Int, bonuses: [Int], level: Int? = nil) { self.item = item; self.cost = cost; self.bonuses = bonuses; self.level = level } }
    /// The stage a machine is heading for, or the last one once every stage is reached.
    public struct Goal: Codable, Sendable, Equatable { public var feature: String, operations: String; public init(feature: String, operations: String) { self.feature = feature; self.operations = operations } }
    public var stateVersion = 1, tick = 0, cycles = "100", operations = "0", cyclesRemainder = 0, opsRemainder = 0
    public var cores = 1, memory = 1, away: Absence?, cooldownUntil = 0, boost: Boost?, job: Job?, unlocks: [Unlock] = []
    /// Only in version 1.
    public var researchLevel = 0, researchBonusBps = 0, repeatCeiling: String?
    /// From version 2 on. Coolers are an upgrade from version 3 on.
    public var speed = "1", priceLevel = "1", supplies = 0, coolers = 0, upgrades: [Installed] = [], research: [Studied] = [], plan: Plan?
    /// From version 3 on.
    public var designs: [Built] = []
    /// From version 4 on. `jobs` takes the place of `job`, and `insights` counts all that were ever earned.
    public var jobs: [Job] = [], steps = 0, insights = 0, skills: [Learned] = [], rebuild = false, orders = OrderSettings(), goal: Goal?
    /// From version 5 on.
    public var networks: Networks?
    public init() {}

    private enum CodingKeys: String, CodingKey { case pass, daily, paidInsights, stateVersion, tick, cycles, operations, cyclesRemainder, opsRemainder, cores, memory, away, cooldownUntil, boost, job, unlocks, researchLevel, researchBonusBps, repeatCeiling, speed, priceLevel, supplies, coolers, upgrades, research, plan, designs, jobs, steps, insights, skills, rebuild, orders, goal, links, tasks, challenge, universes, challengesDone, breakthroughs, companions, pairs, exchange, outposts, spareSeconds, leaderChange }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        stateVersion = try c.decode(Int.self, forKey: .stateVersion); tick = try c.decode(Int.self, forKey: .tick)
        cycles = try c.decode(String.self, forKey: .cycles); operations = try c.decode(String.self, forKey: .operations)
        cyclesRemainder = try c.decode(Int.self, forKey: .cyclesRemainder); opsRemainder = try c.decode(Int.self, forKey: .opsRemainder)
        if stateVersion < 5 { cores = try c.decode(Int.self, forKey: .cores); memory = try c.decode(Int.self, forKey: .memory) } else {
            var n = Networks()
            n.cores = try c.decode(String.self, forKey: .cores); n.memory = try c.decode(String.self, forKey: .memory); n.supplies = try c.decode(String.self, forKey: .supplies); n.links = try c.decode(String.self, forKey: .links)
            n.designs = try c.decode([Networks.Given].self, forKey: .designs); n.tasks = try c.decode(Networks.Tasks.self, forKey: .tasks); n.challenge = try c.decodeIfPresent(Networks.Challenge.self, forKey: .challenge)
            n.challengesDone = try c.decode([String].self, forKey: .challengesDone); n.breakthroughs = try c.decode([Networks.Given].self, forKey: .breakthroughs)
            if stateVersion > 6 { n.companions = try c.decode([Networks.Companion].self, forKey: .companions); n.pairs = try c.decode([Learned].self, forKey: .pairs); n.exchange = try c.decode(Bool.self, forKey: .exchange) }
            if stateVersion > 7 { n.outposts = try c.decode([Networks.Outpost].self, forKey: .outposts); n.spareSeconds = try c.decode(Int.self, forKey: .spareSeconds); n.leaderChange = try c.decode(Bool.self, forKey: .leaderChange) }
            if stateVersion > 8 { n.universes = try c.decode(Networks.Universes.self, forKey: .universes) }
            if stateVersion > 9 { n.paidInsights = try c.decode(Networks.PaidInsights.self, forKey: .paidInsights) }
            if stateVersion > 10 { n.daily = try c.decode(Networks.Daily.self, forKey: .daily) }
            if stateVersion > 11 { n.pass = try c.decode(Networks.Pass.self, forKey: .pass) }
            networks = n
        }
        away = try c.decodeIfPresent(Absence.self, forKey: .away); cooldownUntil = try c.decode(Int.self, forKey: .cooldownUntil)
        boost = try c.decodeIfPresent(Boost.self, forKey: .boost); job = try c.decodeIfPresent(Job.self, forKey: .job); unlocks = try c.decode([Unlock].self, forKey: .unlocks)
        if stateVersion < 2 {
            researchLevel = try c.decode(Int.self, forKey: .researchLevel); researchBonusBps = try c.decode(Int.self, forKey: .researchBonusBps); repeatCeiling = try c.decodeIfPresent(String.self, forKey: .repeatCeiling)
        } else {
            speed = try c.decode(String.self, forKey: .speed); priceLevel = try c.decode(String.self, forKey: .priceLevel)
            if stateVersion < 5 { supplies = try c.decode(Int.self, forKey: .supplies) }
            if stateVersion < 3 { coolers = try c.decode(Int.self, forKey: .coolers) } else if stateVersion < 5 { designs = try c.decode([Built].self, forKey: .designs) }
            upgrades = try c.decode([Installed].self, forKey: .upgrades); research = try c.decode([Studied].self, forKey: .research); plan = try c.decodeIfPresent(Plan.self, forKey: .plan)
            guard stateVersion > 3 else { return }
            jobs = try c.decode([Job].self, forKey: .jobs); steps = try c.decode(Int.self, forKey: .steps); insights = try c.decode(Int.self, forKey: .insights); skills = try c.decode([Learned].self, forKey: .skills)
            rebuild = try c.decode(Bool.self, forKey: .rebuild); orders = try c.decode(OrderSettings.self, forKey: .orders); goal = try c.decode(Goal.self, forKey: .goal)
        }
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(stateVersion, forKey: .stateVersion); try c.encode(tick, forKey: .tick); try c.encode(cycles, forKey: .cycles); try c.encode(operations, forKey: .operations)
        try c.encode(cyclesRemainder, forKey: .cyclesRemainder); try c.encode(opsRemainder, forKey: .opsRemainder)
        if let n = networks {
            try c.encode(n.cores, forKey: .cores); try c.encode(n.memory, forKey: .memory); try c.encode(n.supplies, forKey: .supplies); try c.encode(n.links, forKey: .links)
            try c.encode(n.designs, forKey: .designs); try c.encode(n.tasks, forKey: .tasks); try c.encodeIfPresent(n.challenge, forKey: .challenge)
            try c.encode(n.challengesDone, forKey: .challengesDone); try c.encode(n.breakthroughs, forKey: .breakthroughs)
            try c.encodeIfPresent(n.companions, forKey: .companions); try c.encodeIfPresent(n.pairs, forKey: .pairs); try c.encodeIfPresent(n.exchange, forKey: .exchange)
            try c.encodeIfPresent(n.outposts, forKey: .outposts); try c.encodeIfPresent(n.spareSeconds, forKey: .spareSeconds); try c.encodeIfPresent(n.leaderChange, forKey: .leaderChange)
            try c.encodeIfPresent(n.universes, forKey: .universes); try c.encodeIfPresent(n.paidInsights, forKey: .paidInsights); try c.encodeIfPresent(n.daily, forKey: .daily); try c.encodeIfPresent(n.pass, forKey: .pass)
        } else { try c.encode(cores, forKey: .cores); try c.encode(memory, forKey: .memory) }
        try c.encodeIfPresent(away, forKey: .away); try c.encode(cooldownUntil, forKey: .cooldownUntil); try c.encodeIfPresent(boost, forKey: .boost); try c.encodeIfPresent(job, forKey: .job); try c.encode(unlocks, forKey: .unlocks)
        if stateVersion < 2 {
            try c.encode(researchLevel, forKey: .researchLevel); try c.encode(researchBonusBps, forKey: .researchBonusBps); try c.encodeIfPresent(repeatCeiling, forKey: .repeatCeiling)
        } else {
            try c.encode(speed, forKey: .speed); try c.encode(priceLevel, forKey: .priceLevel); if networks == nil { try c.encode(supplies, forKey: .supplies) }
            if stateVersion < 3 { try c.encode(coolers, forKey: .coolers) } else if networks == nil { try c.encode(designs, forKey: .designs) }
            try c.encode(upgrades, forKey: .upgrades); try c.encode(research, forKey: .research); try c.encodeIfPresent(plan, forKey: .plan)
            guard stateVersion > 3 else { return }
            try c.encode(jobs, forKey: .jobs); try c.encode(steps, forKey: .steps); try c.encode(insights, forKey: .insights); try c.encode(skills, forKey: .skills)
            try c.encode(rebuild, forKey: .rebuild); try c.encode(orders, forKey: .orders); try c.encodeIfPresent(goal, forKey: .goal)
        }
    }
}
public struct Catalog: Codable, Sendable, Equatable {
    public struct Boost: Codable, Sendable, Equatable { public var duration: Int, cooldown: Int, cyclesFactor: Int, opsFactor: Int }
    public struct Research: Codable, Sendable, Equatable { public var feature: String, unlock: String, baseCost: String, seconds: Int, limit: Int, bonusBps: Int }
    public struct Milestone: Codable, Sendable, Equatable { public var feature: String, operations: String }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, coreRate: Int, memoryRate: Int
    public var coreBase: String, memoryBase: String, maxLevel: Int, awaySeconds: Int, boost: Boost, research: Research, milestones: [Milestone]
    /// The catalog files shipped inside the app, byte for byte. The newest is last.
    // @spec CAT-DIST-007
    public static func bundled() throws -> [Data] { try ["foundation.1", "machines.1", "machines.2", "machines.3", "machines.4", "networks.1", "networks.2", "awakening.1", "expansion.1", "infinite.1", "infinite.2", "infinite.3", "tree.1", "tree.2", "perks.1", "perks.2", "daily.1", "season.1", "season.2"].map { try Data(contentsOf: Bundle.module.url(forResource: $0, withExtension: "json")!) } }
}
/// The rules of the Machines era, rule version 2.
public struct MachinesCatalog: Codable, Sendable, Equatable {
    public struct Part: Codable, Sendable, Equatable { public var item: String, baseCost: String, rate: Int, limit: Int, from: String? }
    public struct Cooler: Codable, Sendable, Equatable { public var baseCost: String, seconds: Int, limit: Int, from: String }
    public struct Upgrade: Codable, Sendable, Equatable { public var item: String, raises: String, from: String, baseCost: String, costPower: Int, bonus: Int, limit: Int }
    public struct Project: Codable, Sendable, Equatable { public var feature: String, raises: String, from: String, baseCost: String, costPower: Int, seconds: Int, bonusBps: Int, limit: Int }
    public struct Stage: Codable, Sendable, Equatable { public var feature: String, operations: String, speed: Int, prices: Int }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, awaySeconds: Int, boost: Catalog.Boost
    public var parts: [Part], cooler: Cooler, upgrades: [Upgrade], research: [Project], planFrom: String, stages: [Stage]
}

/// The rules with designs, rule version 3.
public struct DesignsCatalog: Codable, Sendable, Equatable {
    public struct Upgrade: Codable, Sendable, Equatable { public var item: String, name: String, raises: String, from: String, baseCost: String, growth: Int, bonus: Int, limit: Int
        /// Whether every level multiplies what the levels before it gave, instead of adding to it. Left out when it adds.
        public var compounds: Bool?
        /// The points that a new machine has after so many levels.
        // @spec CLI-UI-066
        func points(_ levels: Int) -> Int { compounds == true ? (0..<levels).reduce(0) { all, _ in (10_000 + all) * (10_000 + bonus) / 10_000 - 10_000 } : bonus * levels }
    }
    public struct Need: Codable, Sendable, Equatable { public var item: String, count: Int }
    public struct Growth: Codable, Sendable, Equatable { public var with: String, every: Int, most: Int? }
    public struct Design: Codable, Sendable, Equatable { public var item: String, name: String, raises: String, from: String?, needs: [Need], baseCost: String, bonus: Int, grows: Growth? }
    public struct Project: Codable, Sendable, Equatable { public var feature: String, name: String, raises: String, from: String, baseCost: String, costPower: Int, seconds: Int, bonusBps: Int, limit: Int }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, awaySeconds: Int, boost: Catalog.Boost, milestones: [Int]
    public var parts: [MachinesCatalog.Part], upgrades: [Upgrade], designs: [Design], research: [Project], planFrom: String, stages: [MachinesCatalog.Stage]
}

/// What automatic orders may buy, and the share of the balance they leave, in basis points.
public struct OrderSettings: Codable, Sendable, Equatable { public var parts = true, upgrades = true, designs = true, reserveBps = 5000
    public init(parts: Bool = true, upgrades: Bool = true, designs: Bool = true, reserveBps: Int = 5000) { self.parts = parts; self.upgrades = upgrades; self.designs = designs; self.reserveBps = reserveBps }
}
/// The rules with skills, rule version 4.
public struct SkillsCatalog: Codable, Sendable, Equatable {
    public struct Step: Codable, Sendable, Equatable { public var operations: String, insights: Int }
    public struct Stage: Codable, Sendable, Equatable { public var feature: String, operations: String, speed: Int, prices: Int, insights: Int, steps: [Step] }
    public struct Effect: Codable, Sendable, Equatable { public var raises: String, bonus: Int, grows: DesignsCatalog.Growth? }
    public struct Skill: Codable, Sendable, Equatable { public var item: String, name: String, cost: Int, effects: [Effect]
            /// Both only from rule 10 on: the step that opens the skill, and what each level costs more than the one before, in basis points of it. A skill with them has levels without an end.
            public var from: String?, levelBps: Int?
            /// The last level of a perk, if it has one.
            public var most: Int?
            /// What the next level costs after so many, as the engine reckons it: rounded down to tens, or to whole Insights for a perk.
            // @spec CLI-TREE-047, CLI-PERK-004
            func price(after levels: Int, tens: Bool = true) -> Int {
                guard let levelBps, levels > 0 else { return cost }
                let all = (0..<levels).reduce(String(cost)) { n, _ in Digits.times(n, levelBps) }
                return (Int(all.dropLast(4 * levels + (tens ? 1 : 0))) ?? 0) * (tens ? 10 : 1)
            }
        }
    public struct Branch: Codable, Sendable, Equatable { public var branch: String, name: String, places: [[Skill]]
        /// Only from rule 5 on: the step that opens the branch, and for each place the number of the place that opens it, counted from 1, and 0 for the first.
        public var from: String? = nil, after: [Int]? = nil
        /// From rule 10 on in place of `after`: for each place the numbers of all places that it needs.
        public var needs: [[Int]]? = nil
        /// The places that this one needs, one up to rule 9.
        // @spec CLI-TREE-045
        func openers(of place: Int) -> [Int] { needs.map { $0[place].map { $0 - 1 } } ?? after.map { $0[place] == 0 ? [] : [$0[place] - 1] } ?? (place == 0 ? [] : [place - 1]) }
        /// The place that opens this one. Nil for the first.
        func opener(of place: Int) -> Int? { openers(of: place).first }
        /// The places that lead to this one, from the first one down to its own.
        func way(to place: Int) -> [Int] { needs == nil ? (opener(of: place).map { way(to: $0) } ?? []) + [place] : Set(openers(of: place).flatMap { way(to: $0) }).sorted() + [place] }
        /// Whether two places grow out of the same one.
        var splits: Bool { let openers = places.indices.compactMap(opener); return Set(openers).count < openers.count }
    }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, awaySeconds: Int, boost: Catalog.Boost, milestones: [Int]
    public var parts: [MachinesCatalog.Part], upgrades: [DesignsCatalog.Upgrade], designs: [DesignsCatalog.Design], research: [DesignsCatalog.Project], planFrom: String, stages: [Stage]
    /// The skill that opens research plans. Without it every machine has them.
    public var planSkill: String?
    /// The skills, and the goals of rule 3 for saves that enter from there.
    public var tree: [Branch], earlierGoals: [Catalog.Milestone]
}

/// One published catalog under any rule version. The rest of the app asks it what a machine has open and what comes next.
enum Rulebook: Decodable, Sendable, Equatable {
    case foundation(Catalog), machines(MachinesCatalog), designs(DesignsCatalog), skills(SkillsCatalog), networks(NetworksCatalog)
    private enum Key: String, CodingKey { case ruleVersion }
    init(from decoder: any Decoder) throws {
        self = switch try decoder.container(keyedBy: Key.self).decode(Int.self, forKey: .ruleVersion) {
        case ..<2: .foundation(try Catalog(from: decoder))
        case 2: .machines(try MachinesCatalog(from: decoder))
        case 3: .designs(try DesignsCatalog(from: decoder))
        case 4: .skills(try SkillsCatalog(from: decoder))
        default: .networks(try NetworksCatalog(from: decoder))
        }
    }
    var catalogId: String { switch self { case .foundation(let c): c.catalogId; case .machines(let c): c.catalogId; case .designs(let c): c.catalogId; case .skills(let c): c.catalogId; case .networks(let c): c.catalogId } }
    var minimumBuild: Int { switch self { case .foundation(let c): c.minimumBuild; case .machines(let c): c.minimumBuild; case .designs(let c): c.minimumBuild; case .skills(let c): c.minimumBuild; case .networks(let c): c.minimumBuild } }
    var ruleVersion: Int { switch self { case .foundation(let c): c.ruleVersion; case .machines(let c): c.ruleVersion; case .designs(let c): c.ruleVersion; case .skills(let c): c.ruleVersion; case .networks(let c): c.ruleVersion } }
    /// Whether prices and saved Cycles rise with a stage, as under rules 2 to 5.
    // @spec CLI-UI-134, CLI-UI-135
    var risingPrices: Bool { ruleVersion < 6 }
    /// Parts, upgrades, designs and projects, which all rules from 3 on list in the same way.
    var goods: Goods? { switch self { case .foundation, .machines: nil; case .designs(let c): Goods(c); case .skills(let c): Goods(c); case .networks(let c): Goods(c) } }
    /// Steps and skills, which rules 4 and 5 share.
    var growth: Growth? { switch self { case .foundation, .machines, .designs: nil; case .skills(let c): Growth(c); case .networks(let c): Growth(c) } }
    var networks: NetworksCatalog? { if case .networks(let c) = self { c } else { nil } }
    /// Whether a machine has reached the last step of rules with universes.
    func ended(_ s: MachineState) -> Bool { networks?.universes != nil && s.steps >= growth?.ladder.count ?? .max }
    /// The stages of these rules that a machine has reached, in their order.
    func stages(_ s: MachineState) -> [String] { stages.map(\.feature).filter { s.has($0) } }
    /// Rule 1 has goals but no stages.
    var stages: [MachinesCatalog.Stage] { switch self { case .foundation: []; case .machines(let c): c.stages; case .designs, .skills, .networks: goods!.stages } }
    var projects: [String] { switch self { case .foundation(let c): [c.research.feature]; case .machines(let c): c.research.map(\.feature); case .designs, .skills, .networks: goods!.research.map(\.feature) } }
    /// From rule 3 on a catalog names what it sells. Everything else has its name in the app.
    // @spec CLI-UI-066
    func name(_ id: String) -> String {
        guard let c = goods else { return Words.name(id) }
        if let extra = networks?.listed.first(where: { $0.item == id }) { return extra.name }
        if let perk = networks?.perks?.kinds.first(where: { $0.item == id }) { return "\(perk.name) perk" }
        return c.upgrades.first { $0.item == id }?.name ?? c.designs.first { $0.item == id }?.name ?? c.research.first { $0.feature == id }?.name ?? Words.name(id)
    }
    /// The first goal this machine has not reached.
    func next(_ s: MachineState) -> Catalog.Milestone? { goals.filter { !s.has($0.feature) }.min { !Digits.atLeast($0.operations, $1.operations) } }
    /// The same goal, if it needs more Operations here than under other rules.
    // @spec CLI-UI-069, CAT-MIG-016
    func further(_ s: MachineState, than old: Rulebook) -> Catalog.Milestone? {
        guard let goal = next(s), let before = old.goals.first(where: { $0.feature == goal.feature }), !Digits.atLeast(before.operations, goal.operations) else { return nil }
        return goal
    }
    /// The coolers of these rules that the machine can buy by now: what they are called and whether one is left.
    // @spec CLI-TIME-018, CLI-TIME-019, CLI-TIME-020
    func coolers(_ s: MachineState) -> (name: String, left: Bool)? {
        switch self {
        case .foundation: return nil
        case .machines(let c): return s.has(c.cooler.from) ? ("Coolers", s.coolers < c.cooler.limit) : nil
        case .designs, .skills, .networks:
            let open = goods!.upgrades.filter { $0.raises == "awaySeconds" && s.has($0.from) }, left = open.first { s.level(Item($0.item)) < $0.limit }
            return (left ?? open.first).map { ($0.name, left != nil) }
        }
    }
    /// What the player works toward, in the order of the rules.
    var goals: [Catalog.Milestone] {
        switch self {
        case .foundation(let c): [.init(feature: c.research.feature, operations: c.research.unlock)] + c.milestones
        case .machines, .designs, .skills, .networks: stages.map { .init(feature: $0.feature, operations: $0.operations) }
        }
    }
}
extension MachinesCatalog {
    /// What each part, cooler and upgrade needs before it can be bought. Nil means from the start.
    func opening(_ item: Item) -> String? {
        if item == .cooler { return cooler.from }
        return parts.first { $0.item == item.rawValue }?.from ?? upgrades.first { $0.item == item.rawValue }?.from
    }
}
/// What rules 3 to 5 sell. Counts are whole numbers in text, because those of rule 5 pass what an Int holds.
struct Goods: Sendable, Equatable {
    struct Part: Sendable, Equatable { var item: String, rate: Int, limit: String, from: String? }
    struct Design: Sendable, Equatable { var item: String, name: String, from: String?, needs: [NetworksCatalog.Need], effects: [SkillsCatalog.Effect] }
    var ruleVersion: Int, milestones: [String], parts: [Part], upgrades: [DesignsCatalog.Upgrade], designs: [Design], research: [DesignsCatalog.Project], planFrom: String, stages: [MachinesCatalog.Stage]

    private init(_ version: Int, _ milestones: [Int], _ parts: [MachinesCatalog.Part], _ upgrades: [DesignsCatalog.Upgrade], _ designs: [DesignsCatalog.Design], _ research: [DesignsCatalog.Project], _ planFrom: String, _ stages: [MachinesCatalog.Stage]) {
        self.init(ruleVersion: version, milestones: milestones.map(String.init), parts: parts.map { Part(item: $0.item, rate: $0.rate, limit: String($0.limit), from: $0.from) }, upgrades: upgrades,
            designs: designs.map { d in Design(item: d.item, name: d.name, from: d.from, needs: d.needs.map { .init(item: $0.item, count: String($0.count)) }, effects: [.init(raises: d.raises, bonus: d.bonus, grows: d.grows)]) }, research: research, planFrom: planFrom, stages: stages)
    }
    private init(ruleVersion: Int, milestones: [String], parts: [Part], upgrades: [DesignsCatalog.Upgrade], designs: [Design], research: [DesignsCatalog.Project], planFrom: String, stages: [MachinesCatalog.Stage]) {
        self.ruleVersion = ruleVersion; self.milestones = milestones; self.parts = parts; self.upgrades = upgrades; self.designs = designs; self.research = research; self.planFrom = planFrom; self.stages = stages
    }
    init(_ c: DesignsCatalog) { self.init(c.ruleVersion, c.milestones, c.parts, c.upgrades, c.designs, c.research, c.planFrom, c.stages) }
    init(_ c: SkillsCatalog) { self.init(c.ruleVersion, c.milestones, c.parts, c.upgrades, c.designs, c.research, c.planFrom, c.stages.map { .init(feature: $0.feature, operations: $0.operations, speed: $0.speed, prices: $0.prices) }) }
    init(_ c: NetworksCatalog) {
        self.init(ruleVersion: c.ruleVersion, milestones: c.milestones + c.further, parts: c.parts.map { Part(item: $0.item, rate: $0.rate, limit: $0.limit, from: $0.from) }, upgrades: c.upgrades,
            designs: c.designs.map { Design(item: $0.item, name: $0.name, from: $0.from, needs: $0.needs, effects: $0.effects) }, research: c.research, planFrom: c.planFrom, stages: c.stages.map { .init(feature: $0.feature, operations: $0.operations, speed: $0.speed, prices: $0.prices) })
    }
}
extension NetworksCatalog {
    /// The numbers after the last listed one at which a part doubles again, as far as a part can grow.
    // @spec CLI-UI-058
    var further: [String] {
        guard let every = milestonesEvery, every > 0, let last = milestones.last, let most = parts.map(\.limit.count).max() else { return [] }
        return Zeros.kept.list(from: last.count + every, through: most, by: every)
    }
    /// These numbers are long, and every screen reads the goods many times, so each list is written only once.
    private final class Zeros: @unchecked Sendable {
        static let kept = Zeros()
        private let lock = NSLock(); private var lists: [[Int]: [String]] = [:]
        func list(from: Int, through: Int, by: Int) -> [String] {
            lock.withLock {
                if let known = lists[[from, through, by]] { return known }
                let new = stride(from: from, through: through, by: by).map { "1" + String(repeating: "0", count: $0 - 1) }; lists[[from, through, by]] = new; return new
            }
        }
    }
}
/// Steps, Insights and skills, which rules 4 and 5 list in the same way.
struct Growth: Sendable, Equatable {
    var catalogId: String, goods: Goods, stages: [SkillsCatalog.Stage], planSkill: String?, tree: [SkillsCatalog.Branch], networks: NetworksCatalog?
    init(_ c: SkillsCatalog) { catalogId = c.catalogId; goods = Goods(c); stages = c.stages; planSkill = c.planSkill; tree = c.tree }
    init(_ c: NetworksCatalog) {
        catalogId = c.catalogId; goods = Goods(c); stages = c.stages.map { .init(feature: $0.feature, operations: $0.operations, speed: $0.speed, prices: $0.prices, insights: $0.insights, steps: $0.steps) }; planSkill = c.planSkill; networks = c
        tree = c.tree.map { .init(branch: $0.branch, name: $0.name, places: $0.places, from: $0.from, after: $0.after, needs: $0.needs) }
    }
    var skills: [SkillsCatalog.Skill] { tree.flatMap { $0.places.joined() } }
    /// The skills with levels beside the tree.
    var perks: [SkillsCatalog.Skill] { networks?.perks?.kinds ?? [] }
    /// The skill that opens research plans, if they need one.
    var plans: SkillsCatalog.Skill? { planSkill.flatMap { id in skills.first { $0.item == id } } }
    var ladder: [SkillsCatalog.Rung] { SkillsCatalog.ladder(stages) }
    /// How the step that opens a branch is called, such as dataCenter.2, and whether the machine has not reached it.
    func gate(_ b: SkillsCatalog.Branch, _ s: MachineState) -> (name: String, closed: Bool)? { b.from.flatMap { gate($0, s) } }
    func gate(_ from: String, _ s: MachineState) -> (name: String, closed: Bool)? {
        let part = from.split(separator: "."), number = part.count > 1 ? Int(part[1]) ?? 1 : 1, all = ladder
        guard let i = all.firstIndex(where: { $0.stage == part[0] && $0.number == number }) else { return nil }
        return (all[i].number > 1 || networks?.ruleVersion ?? 0 > 9 ? all[i].name : Words.name(all[i].stage), s.steps <= i)
    }
}
extension Goods {
    /// What each part, upgrade and design needs before it can be bought. Nil means from the start.
    func opening(_ item: Item) -> String? {
        parts.first { $0.item == item.rawValue }?.from ?? upgrades.first { $0.item == item.rawValue }?.from ?? designs.first { $0.item == item.rawValue }?.from
    }
    func limit(_ item: Item) -> String { parts.first { $0.item == item.rawValue }?.limit ?? upgrades.first { $0.item == item.rawValue }.map { String($0.limit) } ?? "1" }
    func effects(_ design: String) -> [SkillsCatalog.Effect] { designs.first { $0.item == design }?.effects ?? [] }
}
extension SkillsCatalog {
    /// One step of the list that runs through all stages. A stage is the first of its own steps, and `of` counts them.
    struct Rung: Equatable {
        var stage: String, number: Int, of: Int, operations: String, insights: Int
        /// How it is called once it is reached, such as Adder II.
        var name: String { Words.name(stage) + (of > 1 ? " " + Words.roman(number) : "") }
    }
    var ladder: [Rung] { Self.ladder(stages) }
    static func ladder(_ stages: [Stage]) -> [Rung] {
        stages.flatMap { s in ([.init(operations: s.operations, insights: s.insights)] + s.steps).enumerated().map { Rung(stage: s.feature, number: $0 + 1, of: s.steps.count + 1, operations: $1.operations, insights: $1.insights) } }
    }
}
extension MachineState {
    /// Every level of a project that runs now.
    var running: [Job] { stateVersion > 3 ? jobs : job.map { [$0] } ?? [] }
    func knows(_ skill: String) -> Bool { skills.contains { $0.item == skill } }
    /// Insights that no learned skill, no result of a pair and no outpost holds.
    var spendable: Int { max(0, insights - (skills + (networks?.pairs ?? [])).reduce(0) { $0 + $1.cost } - outposts.reduce(0) { $0 + $1.cost }) }
    /// A stage once reached stays reached, whatever its threshold becomes.
    func has(_ stage: String?) -> Bool { stage == nil || unlocks.contains { $0.feature == stage } }
    /// The level of an upgrade, 1 for a built design, or the number of a part as far as an Int holds it.
    func level(_ item: Item) -> Int {
        switch item {
        case .core, .memory, .supply, .link: Digits.whole(owned(item))
        case .cooler where stateVersion < 3: coolers
        default: upgrades.first { $0.item == item.rawValue }?.level ?? (built.contains { $0.item == item.rawValue } ? 1 : 0)
        }
    }
    /// The same without a limit.
    // @spec CLI-UI-126
    func owned(_ item: Item) -> String {
        switch item {
        case .core: networks?.cores ?? String(cores)
        case .memory: networks?.memory ?? String(memory)
        case .supply: networks?.supplies ?? String(supplies)
        case .link: networks?.links ?? "0"
        default: String(level(item))
        }
    }
    /// The designs with the bonus of each effect, under any rule version that has them.
    var built: [Networks.Given] { networks?.designs ?? designs.map { .init(item: $0.item, bonuses: [$0.bonus]) } }
    var tasks: Networks.Tasks { networks?.tasks ?? .init() }
    /// Those who are here, in the order of the rules.
    var companions: [Networks.Companion] { networks?.companions ?? [] }
    /// Those that are open, in the order of the rules.
    var outposts: [Networks.Outpost] { networks?.outposts ?? [] }
    var universes: Networks.Universes { networks?.universes ?? .init() }
    /// How many Breakthroughs this machine may have chosen: one for every finished Challenge and every full star.
    var choices: Int { (networks?.challengesDone.count ?? 0) + universes.full }
    /// Everything bought, without the two parts that every machine starts with.
    var purchases: Int { level(.core) + level(.memory) - 2 + level(.supply) + level(.link) + coolers + upgrades.reduce(0) { $0 + $1.level } + built.count }
    /// Points or seconds that the bought levels of an upgrade add up to.
    func bonus(_ item: Item) -> Int { upgrades.first { $0.item == item.rawValue }?.bonus ?? 0 }
    /// Finished levels of a project under any rule version.
    func studied(_ project: String) -> Int { stateVersion < 2 ? researchLevel : research.first { $0.feature == project }?.level ?? 0 }
}

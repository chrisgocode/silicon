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
        public init(startId: String, endTick: Int, cyclesFactor: Int, opsFactor: Int) { self.startId = startId; self.endTick = endTick; self.cyclesFactor = cyclesFactor; self.opsFactor = opsFactor }
        public init(startId: String, endTick: Int, cyclesBps: Int, opsBps: Int) { self.startId = startId; self.endTick = endTick; self.cyclesBps = cyclesBps; self.opsBps = opsBps }
    }
    public struct Job: Codable, Sendable, Equatable {
        public var startId: String, feature: String?, level: Int, dueTick: Int, paid: String, bonusBps: Int
        public init(startId: String, feature: String? = nil, level: Int, dueTick: Int, paid: String, bonusBps: Int) { self.startId = startId; self.feature = feature; self.level = level; self.dueTick = dueTick; self.paid = paid; self.bonusBps = bonusBps }
    }
    public struct Installed: Codable, Sendable, Equatable { public var item: String, level: Int, bonus: Int; public init(item: String, level: Int, bonus: Int) { self.item = item; self.level = level; self.bonus = bonus } }
    public struct Built: Codable, Sendable, Equatable { public var item: String, bonus: Int; public init(item: String, bonus: Int) { self.item = item; self.bonus = bonus } }
    public struct Studied: Codable, Sendable, Equatable { public var feature: String, level: Int, bonusBps: Int; public init(feature: String, level: Int, bonusBps: Int) { self.feature = feature; self.level = level; self.bonusBps = bonusBps } }
    public struct Plan: Codable, Sendable, Equatable { public var order: [String], ceiling: String; public init(order: [String], ceiling: String) { self.order = order; self.ceiling = ceiling } }
    /// A learned skill with what it cost and what it gives.
    public struct Learned: Codable, Sendable, Equatable { public var item: String, cost: Int, bonuses: [Int]; public init(item: String, cost: Int, bonuses: [Int]) { self.item = item; self.cost = cost; self.bonuses = bonuses } }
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

    private enum CodingKeys: String, CodingKey { case stateVersion, tick, cycles, operations, cyclesRemainder, opsRemainder, cores, memory, away, cooldownUntil, boost, job, unlocks, researchLevel, researchBonusBps, repeatCeiling, speed, priceLevel, supplies, coolers, upgrades, research, plan, designs, jobs, steps, insights, skills, rebuild, orders, goal }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        stateVersion = try c.decode(Int.self, forKey: .stateVersion); tick = try c.decode(Int.self, forKey: .tick)
        cycles = try c.decode(String.self, forKey: .cycles); operations = try c.decode(String.self, forKey: .operations)
        cyclesRemainder = try c.decode(Int.self, forKey: .cyclesRemainder); opsRemainder = try c.decode(Int.self, forKey: .opsRemainder)
        cores = try c.decode(Int.self, forKey: .cores); memory = try c.decode(Int.self, forKey: .memory)
        away = try c.decodeIfPresent(Absence.self, forKey: .away); cooldownUntil = try c.decode(Int.self, forKey: .cooldownUntil)
        boost = try c.decodeIfPresent(Boost.self, forKey: .boost); job = try c.decodeIfPresent(Job.self, forKey: .job); unlocks = try c.decode([Unlock].self, forKey: .unlocks)
        if stateVersion < 2 {
            researchLevel = try c.decode(Int.self, forKey: .researchLevel); researchBonusBps = try c.decode(Int.self, forKey: .researchBonusBps); repeatCeiling = try c.decodeIfPresent(String.self, forKey: .repeatCeiling)
        } else {
            speed = try c.decode(String.self, forKey: .speed); priceLevel = try c.decode(String.self, forKey: .priceLevel)
            supplies = try c.decode(Int.self, forKey: .supplies)
            if stateVersion < 3 { coolers = try c.decode(Int.self, forKey: .coolers) } else { designs = try c.decode([Built].self, forKey: .designs) }
            upgrades = try c.decode([Installed].self, forKey: .upgrades); research = try c.decode([Studied].self, forKey: .research); plan = try c.decodeIfPresent(Plan.self, forKey: .plan)
            guard stateVersion > 3 else { return }
            jobs = try c.decode([Job].self, forKey: .jobs); steps = try c.decode(Int.self, forKey: .steps); insights = try c.decode(Int.self, forKey: .insights); skills = try c.decode([Learned].self, forKey: .skills)
            rebuild = try c.decode(Bool.self, forKey: .rebuild); orders = try c.decode(OrderSettings.self, forKey: .orders); goal = try c.decode(Goal.self, forKey: .goal)
        }
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(stateVersion, forKey: .stateVersion); try c.encode(tick, forKey: .tick); try c.encode(cycles, forKey: .cycles); try c.encode(operations, forKey: .operations)
        try c.encode(cyclesRemainder, forKey: .cyclesRemainder); try c.encode(opsRemainder, forKey: .opsRemainder); try c.encode(cores, forKey: .cores); try c.encode(memory, forKey: .memory)
        try c.encodeIfPresent(away, forKey: .away); try c.encode(cooldownUntil, forKey: .cooldownUntil); try c.encodeIfPresent(boost, forKey: .boost); try c.encodeIfPresent(job, forKey: .job); try c.encode(unlocks, forKey: .unlocks)
        if stateVersion < 2 {
            try c.encode(researchLevel, forKey: .researchLevel); try c.encode(researchBonusBps, forKey: .researchBonusBps); try c.encodeIfPresent(repeatCeiling, forKey: .repeatCeiling)
        } else {
            try c.encode(speed, forKey: .speed); try c.encode(priceLevel, forKey: .priceLevel); try c.encode(supplies, forKey: .supplies)
            if stateVersion < 3 { try c.encode(coolers, forKey: .coolers) } else { try c.encode(designs, forKey: .designs) }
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
    public static func bundled() throws -> [Data] { try ["foundation.1", "machines.1", "machines.2", "machines.3", "machines.4"].map { try Data(contentsOf: Bundle.module.url(forResource: $0, withExtension: "json")!) } }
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
    public struct Skill: Codable, Sendable, Equatable { public var item: String, name: String, cost: Int, effects: [Effect] }
    public struct Branch: Codable, Sendable, Equatable { public var branch: String, name: String, places: [[Skill]] }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, awaySeconds: Int, boost: Catalog.Boost, milestones: [Int]
    public var parts: [MachinesCatalog.Part], upgrades: [DesignsCatalog.Upgrade], designs: [DesignsCatalog.Design], research: [DesignsCatalog.Project], planFrom: String, stages: [Stage]
    /// The skill that opens research plans. Without it every machine has them.
    public var planSkill: String?
    /// The skills, and the goals of rule 3 for saves that enter from there.
    public var tree: [Branch], earlierGoals: [Catalog.Milestone]
}

/// One published catalog under any rule version. The rest of the app asks it what a machine has open and what comes next.
enum Rulebook: Decodable, Sendable, Equatable {
    case foundation(Catalog), machines(MachinesCatalog), designs(DesignsCatalog), skills(SkillsCatalog)
    private enum Key: String, CodingKey { case ruleVersion }
    init(from decoder: any Decoder) throws {
        self = switch try decoder.container(keyedBy: Key.self).decode(Int.self, forKey: .ruleVersion) {
        case ..<2: .foundation(try Catalog(from: decoder))
        case 2: .machines(try MachinesCatalog(from: decoder))
        case 3: .designs(try DesignsCatalog(from: decoder))
        default: .skills(try SkillsCatalog(from: decoder))
        }
    }
    var catalogId: String { switch self { case .foundation(let c): c.catalogId; case .machines(let c): c.catalogId; case .designs(let c): c.catalogId; case .skills(let c): c.catalogId } }
    var minimumBuild: Int { switch self { case .foundation(let c): c.minimumBuild; case .machines(let c): c.minimumBuild; case .designs(let c): c.minimumBuild; case .skills(let c): c.minimumBuild } }
    var ruleVersion: Int { switch self { case .foundation(let c): c.ruleVersion; case .machines(let c): c.ruleVersion; case .designs(let c): c.ruleVersion; case .skills(let c): c.ruleVersion } }
    /// Parts, upgrades, designs and projects, which rules 3 and 4 list in the same way.
    var shop: DesignsCatalog? { switch self { case .foundation, .machines: nil; case .designs(let c): c; case .skills(let c): c.shop } }
    /// The stages of these rules that a machine has reached, in their order.
    func stages(_ s: MachineState) -> [String] { stages.map(\.feature).filter { s.has($0) } }
    /// Rule 1 has goals but no stages.
    var stages: [MachinesCatalog.Stage] { switch self { case .foundation: []; case .machines(let c): c.stages; case .designs, .skills: shop!.stages } }
    var projects: [String] { switch self { case .foundation(let c): [c.research.feature]; case .machines(let c): c.research.map(\.feature); case .designs, .skills: shop!.research.map(\.feature) } }
    /// From rule 3 on a catalog names what it sells. Everything else has its name in the app.
    // @spec CLI-UI-066
    func name(_ id: String) -> String {
        guard let c = shop else { return Words.name(id) }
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
        case .designs, .skills:
            let open = shop!.upgrades.filter { $0.raises == "awaySeconds" && s.has($0.from) }, left = open.first { s.level(Item($0.item)) < $0.limit }
            return (left ?? open.first).map { ($0.name, left != nil) }
        }
    }
    /// What the player works toward, in the order of the rules.
    var goals: [Catalog.Milestone] {
        switch self {
        case .foundation(let c): [.init(feature: c.research.feature, operations: c.research.unlock)] + c.milestones
        case .machines, .designs, .skills: stages.map { .init(feature: $0.feature, operations: $0.operations) }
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
extension DesignsCatalog {
    /// What each part, upgrade and design needs before it can be bought. Nil means from the start.
    func opening(_ item: Item) -> String? {
        parts.first { $0.item == item.rawValue }?.from ?? upgrades.first { $0.item == item.rawValue }?.from ?? designs.first { $0.item == item.rawValue }?.from
    }
    func limit(_ item: Item) -> Int { parts.first { $0.item == item.rawValue }?.limit ?? upgrades.first { $0.item == item.rawValue }?.limit ?? 1 }
}
extension SkillsCatalog {
    /// The skill that opens research plans, if they need one.
    var plans: Skill? { planSkill.flatMap { id in tree.flatMap(\.places).joined().first { $0.item == id } } }
    /// The same list without steps and skills. The whole part of the screen that sells things is the one of rule 3.
    var shop: DesignsCatalog {
        .init(catalogId: catalogId, ruleVersion: ruleVersion, stateVersion: stateVersion, minimumBuild: minimumBuild, startCycles: startCycles, awaySeconds: awaySeconds, boost: boost, milestones: milestones,
            parts: parts, upgrades: upgrades, designs: designs, research: research, planFrom: planFrom, stages: stages.map { .init(feature: $0.feature, operations: $0.operations, speed: $0.speed, prices: $0.prices) })
    }
    /// One step of the list that runs through all stages. A stage is the first of its own steps, and `of` counts them.
    struct Rung: Equatable {
        var stage: String, number: Int, of: Int, operations: String, insights: Int
        /// How it is called once it is reached, such as Adder II.
        var name: String { Words.name(stage) + (of > 1 ? " " + Words.roman(number) : "") }
    }
    var ladder: [Rung] {
        stages.flatMap { s in ([.init(operations: s.operations, insights: s.insights)] + s.steps).enumerated().map { Rung(stage: s.feature, number: $0 + 1, of: s.steps.count + 1, operations: $1.operations, insights: $1.insights) } }
    }
}
extension MachineState {
    /// Every level of a project that runs now.
    var running: [Job] { stateVersion > 3 ? jobs : job.map { [$0] } ?? [] }
    func knows(_ skill: String) -> Bool { skills.contains { $0.item == skill } }
    /// Insights that no learned skill holds.
    var spendable: Int { max(0, insights - skills.reduce(0) { $0 + $1.cost }) }
    /// A stage once reached stays reached, whatever its threshold becomes.
    func has(_ stage: String?) -> Bool { stage == nil || unlocks.contains { $0.feature == stage } }
    func level(_ item: Item) -> Int {
        switch item {
        case .core: cores
        case .memory: memory
        case .supply: supplies
        case .cooler where stateVersion < 3: coolers
        default: upgrades.first { $0.item == item.rawValue }?.level ?? (designs.contains { $0.item == item.rawValue } ? 1 : 0)
        }
    }
    /// Everything bought, without the two parts that every machine starts with.
    var purchases: Int { cores + memory - 2 + supplies + coolers + upgrades.reduce(0) { $0 + $1.level } + designs.count }
    /// Points or seconds that the bought levels of an upgrade add up to.
    func bonus(_ item: Item) -> Int { upgrades.first { $0.item == item.rawValue }?.bonus ?? 0 }
    /// Finished levels of a project under any rule version.
    func studied(_ project: String) -> Int { stateVersion < 2 ? researchLevel : research.first { $0.feature == project }?.level ?? 0 }
}

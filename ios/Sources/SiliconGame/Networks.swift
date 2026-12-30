import Foundation

/// The rules with links, jobs and Challenges, rule version 5. Counts of parts are whole numbers in text, because they pass what an Int holds.
public struct NetworksCatalog: Codable, Sendable, Equatable {
    public struct Part: Codable, Sendable, Equatable { public var item: String, baseCost: String, rate: Int, limit: String, from: String? }
    public struct Need: Codable, Sendable, Equatable { public var item: String, count: String }
    public struct Design: Codable, Sendable, Equatable { public var item: String, name: String, from: String?, needs: [Need], baseCost: String, effects: [SkillsCatalog.Effect] }
    public struct Stage: Codable, Sendable, Equatable { public var feature: String, operations: String, speed: Int, prices: Int, insights: Int, steps: [SkillsCatalog.Step]
        /// Added to the time away once the stage is reached.
        public var awaySeconds: Int?
    }
    public struct Branch: Codable, Sendable, Equatable { public var branch: String, name: String
        /// The step that opens the branch, such as dataCenter.2.
        public var from: String?
        /// For each place the number of the place that opens it, counted from 1, and 0 for the first. Left out if each place opens the next.
        public var after: [Int]?
        public var places: [[SkillsCatalog.Skill]]
    }
    public struct Length: Codable, Sendable, Equatable { public var length: String, seconds: Int, cyclesBps: Int, labBps: Int }
    public struct Kind: Codable, Sendable, Equatable { public var item: String, name: String, length: String, pays: String, insights: Int }
    public struct Tasks: Codable, Sendable, Equatable { public var from: String, overclock: Int, lengths: [Length], kinds: [Kind] }
    /// They run in this order, one at a time.
    public struct Challenge: Codable, Sendable, Equatable { public var item: String, name: String, from: String, operations: String, taskBps: Int }
    /// `from` names the Challenge that first offers it.
    public struct Breakthrough: Codable, Sendable, Equatable { public var item: String, name: String, from: String, effects: [SkillsCatalog.Effect] }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, awaySeconds: Int, boost: Catalog.Boost, milestones: [String]
    public var parts: [Part], upgrades: [DesignsCatalog.Upgrade], designs: [Design], research: [DesignsCatalog.Project], planFrom: String, stages: [Stage]
    public var planSkill: String?, tree: [Branch], earlierGoals: [Catalog.Milestone]
    public var tasks: Tasks, challenges: [Challenge], breakthroughs: [Breakthrough]
}
extension MachineState {
    /// What a state of version 5 holds besides one of version 4. Parts and links are whole numbers in text here, and the fields for them are not used.
    public struct Networks: Sendable, Equatable {
        /// Size, work done and pay are in thousandths.
        public struct Running: Codable, Sendable, Equatable { public var item: String, startId: String, seconds: Int, size: String, done: String, pay: String
            public init(item: String, startId: String, seconds: Int, size: String, done: String, pay: String) { self.item = item; self.startId = startId; self.seconds = seconds; self.size = size; self.done = done; self.pay = pay }
        }
        public struct Finished: Codable, Sendable, Equatable { public var item: String, count: Int; public init(item: String, count: Int) { self.item = item; self.count = count } }
        public struct Tasks: Codable, Sendable, Equatable { public var running: [Running] = [], finished: [Finished] = [], labSeconds = 0, auto = false; public init() {} }
        /// Goal and work done are in thousandths of an Operation.
        public struct Challenge: Codable, Sendable, Equatable { public var item: String, goal: String, done: String; public init(item: String, goal: String, done: String) { self.item = item; self.goal = goal; self.done = done } }
        /// A design or Breakthrough with the bonus of each effect.
        public struct Given: Codable, Sendable, Equatable { public var item: String, bonuses: [Int]; public init(item: String, bonuses: [Int]) { self.item = item; self.bonuses = bonuses } }
        public var cores = "1", memory = "1", supplies = "0", links = "0", designs: [Given] = []
        public var tasks = Tasks(), challenge: Challenge?, challengesDone: [String] = [], breakthroughs: [Given] = []
        public init() {}
    }
}

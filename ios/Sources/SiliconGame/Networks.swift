import Foundation

/// The rules with links, jobs and Challenges, from rule version 5 on. Counts of parts are whole numbers in text, because they pass what an Int holds.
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
        /// From rule 10 on in place of `after`: for each place the numbers of all places that it needs.
        public var needs: [[Int]]?
        public var places: [[SkillsCatalog.Skill]]
    }
    public struct Length: Codable, Sendable, Equatable { public var length: String, seconds: Int, cyclesBps: Int, labBps: Int
        /// What a companion learns from it, from rule 7 on.
        public var lessons: Int?
    }
    public struct Kind: Codable, Sendable, Equatable { public var item: String, name: String, length: String, pays: String, insights: Int
        /// Only from rule 7 on: the companion whose own job this is, and the stage that brings the kind.
        public var by: String?, from: String?
    }
    public struct Tasks: Codable, Sendable, Equatable { public var from: String, overclock: Int, lengths: [Length], kinds: [Kind] }
    /// They run in this order, one at a time.
    public struct Challenge: Codable, Sendable, Equatable { public var item: String, name: String, from: String, operations: String, taskBps: Int }
    /// `from` names the Challenge that first offers it.
    public struct Breakthrough: Codable, Sendable, Equatable { public var item: String, name: String, from: String, effects: [SkillsCatalog.Effect] }
    /// `from` names the step that brings a companion, such as artificialIntelligence.3.
    /// `leads` is what it raises for each stage of the outpost that it leads, from rule 8 on.
    public struct Companion: Codable, Sendable, Equatable { public var item: String, name: String, from: String, effects: [SkillsCatalog.Effect], leads: [SkillsCatalog.Effect]? }
    /// `from` names the step that opens a place, such as lunarGrid.1, and `cost` is in Insights.
    public struct Place: Codable, Sendable, Equatable { public var item: String, name: String, from: String, cost: Int, bonus: Int
        /// The stage of the step that opens it.
        var stage: String { String(from.split(separator: ".")[0]) }
    }
    /// Copies of the machine that pass through every stage by themselves, from rule 8 on. `climbs` and `layer` hold the seconds of every climb of the first layer and of a later one.
    public struct Outposts: Codable, Sendable, Equatable { public var climbs: [Int], layer: [Int], layersFrom: String, overclockFrom: String, pushBps: Int, places: [Place]
        /// How many stages a layer has.
        var stages: Int { climbs.count + 1 }
        /// The layer that an outpost is in, from 1 on, and the stage in it, from 0 on.
        func at(_ climbed: Int) -> (layer: Int, stage: Int) { (climbed / stages + 1, climbed % stages) }
    }
    public struct Pair: Codable, Sendable, Equatable { public var item: String, companions: [String], results: [SkillsCatalog.Skill] }
    public struct Companions: Codable, Sendable, Equatable { public var every: Int, levelBps: Int, kinds: [Companion], pairs: [Pair]
        /// Level L is reached at `every` × L × (L − 1) ÷ 2 lessons. The share is that of the way to the next one.
        // @spec CLI-MATE-003
        func level(_ lessons: Int) -> (level: Int, share: Double) {
            var level = 1
            while every * (level + 1) * level / 2 <= lessons { level += 1 }
            let start = every * level * (level - 1) / 2
            return (level, Double(lessons - start) / Double(every * level))
        }
        func pair(of companion: String) -> Pair? { pairs.first { $0.companions.contains(companion) } }
    }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, awaySeconds: Int, boost: Catalog.Boost, milestones: [String]
    public var parts: [Part], upgrades: [DesignsCatalog.Upgrade], designs: [Design], research: [DesignsCatalog.Project], planFrom: String, stages: [Stage]
    public var planSkill: String?, tree: [Branch], earlierGoals: [Catalog.Milestone]
    public var tasks: Tasks, challenges: [Challenge], breakthroughs: [Breakthrough]
    /// From rule 7 on.
    public var companions: Companions?
    /// From rule 8 on.
    public var outposts: Outposts?
    /// From rule 9 on. After the last milestone a part doubles again at every further so many zeros.
    public var universes: Universes?, milestonesEvery: Int?
    /// What each step paid under rule 9, in order. From rule 10 on.
    public var earlierInsights: [Int]?
    /// Skills with levels beside the tree. Each stage opens `each` levels more, until the step `free` opens them all.
    public struct Perks: Codable, Sendable, Equatable { public var each: Int, free: String, kinds: [SkillsCatalog.Skill] }
    public var perks: Perks?
    /// Goals for each day and prizes for each week, from rule 11 on. An amount is a count, or the seconds of what the machine makes.
    public struct Daily: Codable, Sendable, Equatable {
        public struct Amount: Codable, Sendable, Equatable { public var from: String, count: Int?, seconds: Int? }
        public struct Kind: Codable, Sendable, Equatable { public var item: String, name: String, until: String?, amounts: [Amount] }
        public struct Prize: Codable, Sendable, Equatable { public var at: Int, seconds: Int?, steps: Int? }
        public var from: String, goals: Int, pays: Int, kinds: [Kind], prizes: [Prize]
    }
    public var daily: Daily?
    /// The seasons in the order in which a player meets them, from rule 12 on. Everything that their page shows comes from here.
    public struct Pass: Codable, Sendable, Equatable {
        /// So many seconds of income, so many times the Insights of a step, or the medal.
        public struct Reward: Codable, Sendable, Equatable { public var seconds: Int?, steps: Int?, medal: Bool? }
        /// Under rule 12 a level takes goals, and from rule 13 on XP.
        public struct Level: Codable, Sendable, Equatable { public var goals: Int?, xp: Int?; public var free: Reward; var takes: Int { xp ?? goals ?? 1 } }
        /// The length and the levels that several seasons can share. `extra` comes again and again after the last level.
        public struct Track: Codable, Sendable, Equatable { public var item: String, weeks: Int, levels: [Level], extra: Level }
        /// The colors are six hexadecimal digits: one for surfaces and a lighter one for text.
        public struct Season: Codable, Sendable, Equatable { public var item: String, name: String, color: String, light: String, track: String }
        /// Something that gives XP, from rule 13 on. The last amount whose step is reached counts. From `until` on it cannot happen any more.
        public struct Gain: Codable, Sendable, Equatable {
            public struct Batch: Codable, Sendable, Equatable { public var count: Int, from: String }
            public var item: String, name: String, xp: Int, amounts: [Batch], until: String?
        }
        /// The step from which on XP fills levels.
        public var from: String?, gains: [Gain]?
        public var seasons: [Season], tracks: [Track]
    }
    public var pass: Pass?
    /// One of the six laws. `from` names the step that opens it, unless it is there from the first universe on, and `heart` is in basis points.
    public struct Law: Codable, Sendable, Equatable { public var item: String, name: String, raises: String, bonus: Int, heart: Int, from: String? }
    /// What a finished universe pays, and what a full star adds, from rule 10 on.
    public struct Pays: Codable, Sendable, Equatable { public var each: Int, full: Int }
    /// The factors for production of a universe in the first star, of one in a later star and of a full star.
    public struct Gains: Codable, Sendable, Equatable { public var first: Int, later: Int, full: Int }
    /// Small worlds that grow with Operations. An amount is a number and its zeros, and `places` names the steps that let one more run.
    public struct Universes: Codable, Sendable, Equatable { public var laws: [Law], places: [String], gains: Gains, first: [[Int]], shares: [Int], stars: [[Int]], after: [Int], insights: Pays?
        /// How many lines a star has, and how many of them belong to one law.
        static let lines = 15, own = 5
        /// The stage that opens a law.
        func stage(_ law: Law) -> String { String((law.from ?? places[0]).split(separator: ".")[0]) }
    }
}
extension MachineState {
    /// What a state of version 5 holds besides one of version 4. Parts and links are whole numbers in text here, and the fields for them are not used.
    public struct Networks: Sendable, Equatable {
        /// Size, work done and pay are in thousandths.
        public struct Running: Codable, Sendable, Equatable { public var item: String, startId: String, seconds: Int, size: String, done: String, pay: String, companion: String?, push: Int?
            /// The player started or queued it, from version 10 on.
            public var chosen: Bool?
            public init(item: String, startId: String, seconds: Int, size: String, done: String, pay: String, companion: String? = nil, push: Int? = nil, chosen: Bool? = nil) { self.chosen = chosen; self.push = push; self.item = item; self.startId = startId; self.seconds = seconds; self.size = size; self.done = done; self.pay = pay; self.companion = companion }
        }
        public struct Finished: Codable, Sendable, Equatable { public var item: String, count: Int; public init(item: String, count: Int) { self.item = item; self.count = count } }
        /// The job that starts in the next free slot.
        public struct Next: Codable, Sendable, Equatable { public var item: String, companion: String?, startId: String; public init(item: String, companion: String?, startId: String) { self.item = item; self.companion = companion; self.startId = startId } }
        /// `favorite` is the companion that the player chose last.
        public struct Tasks: Codable, Sendable, Equatable { public var running: [Running] = [], finished: [Finished] = [], labSeconds = 0, auto = false, next: Next?, favorite: String?; public init() {} }
        public struct Companion: Codable, Sendable, Equatable { public var item: String, lessons: Int; public init(item: String, lessons: Int) { self.item = item; self.lessons = lessons } }
        /// Goal and work done are in thousandths of an Operation.
        public struct Challenge: Codable, Sendable, Equatable { public var item: String, goal: String, done: String; public init(item: String, goal: String, done: String) { self.item = item; self.goal = goal; self.done = done } }
        /// A design or Breakthrough with the bonus of each effect.
        public struct Given: Codable, Sendable, Equatable { public var item: String, bonuses: [Int]; public init(item: String, bonuses: [Int]) { self.item = item; self.bonuses = bonuses } }
        public var cores = "1", memory = "1", supplies = "0", links = "0", designs: [Given] = []
        public var tasks = Tasks(), challenge: Challenge?, challengesDone: [String] = [], breakthroughs: [Given] = []
        /// From version 7 on. The results of pairs keep their cost like a learned skill.
        public var companions: [Companion]?, pairs: [Learned]?, exchange: Bool?
        /// An outpost with the climbs it has made, the seconds it has grown since the last one, and what it cost and gives.
        public struct Outpost: Codable, Sendable, Equatable { public var item: String, companion: String, climbed: Int, worked: Int, cost: Int, bonus: Int
            public init(item: String, companion: String, climbed: Int = 0, worked: Int = 0, cost: Int, bonus: Int) { self.item = item; self.companion = companion; self.climbed = climbed; self.worked = worked; self.cost = cost; self.bonus = bonus }
        }
        /// From version 8 on: the outposts, growth that none of them could use, and whether one leader can be changed.
        public var outposts: [Outpost]?, spareSeconds: Int?, leaderChange: Bool?
        /// A universe that runs. Amount and progress are in thousandths of an Operation.
        public struct World: Codable, Sendable, Equatable { public var laws: [String], number: Int, star: Int, size: String, done: String
            public init(laws: [String], number: Int, star: Int, size: String, done: String) { self.laws = laws; self.number = number; self.star = star; self.size = size; self.done = done }
        }
        /// A star that is not full, with its lit lines in the order in which they were lit.
        public struct Star: Codable, Sendable, Equatable { public var star: Int, begun: Int, lit: [[String]]; public init(star: Int, begun: Int, lit: [[String]]) { self.star = star; self.begun = begun; self.lit = lit } }
        public struct OwnLaw: Codable, Sendable, Equatable { public var item: String, marks: Int, hearts: Int; public init(item: String, marks: Int, hearts: Int) { self.item = item; self.marks = marks; self.hearts = hearts } }
        /// All universes of a machine. `heart` is the law that was chosen last for a full star, and `next` the pair chosen for the next universe.
        public struct Universes: Codable, Sendable, Equatable { public var begun = 0, done = 0, full = 0, heart: String?, laws: [OwnLaw] = [], next: [String]?, running: [World] = [], stars: [Star] = []; public init() {} }
        /// From version 9 on.
        public var universes: Universes?
        /// What steps, and what universes and stars, have paid so far. From version 10 on.
        public struct PaidInsights: Codable, Sendable, Equatable { public var steps: Int, universes: Int; public init(steps: Int, universes: Int) { self.steps = steps; self.universes = universes } }
        public var paidInsights: PaidInsights?
        /// The goals of today and the prizes of the week that wait, from version 11 on. Amounts are in thousandths. `shift` is there once Daily has started and moves the weeks to their Monday.
        public struct Daily: Codable, Sendable, Equatable {
            public struct Goal: Codable, Sendable, Equatable { public var item: String, need: String, done: String; public init(item: String, need: String, done: String) { self.item = item; self.need = need; self.done = done } }
            public struct Prize: Codable, Sendable, Equatable { public var at: Int, cycles: String?, insights: Int?; public init(at: Int, cycles: String? = nil, insights: Int? = nil) { self.at = at; self.cycles = cycles; self.insights = insights } }
            public var done = 0, goals: [Goal] = [], next = 0, prizes: [Prize] = [], shift: Int?
            public init() {}
        }
        public var daily: Daily?
        /// The season that runs and the medals of those before, from version 12 on. `weeks` is there once Daily has started and counts the Mondays until the season ends.
        public struct Pass: Codable, Sendable, Equatable {
            public struct Medal: Codable, Sendable, Equatable { public var item: String, number: Int; public init(item: String, number: Int) { self.item = item; self.number = number } }
            /// `played` names the other seasons that this player had, the one longest ago first.
            /// What was done toward the next XP of something that counts several at once.
            public struct Count: Codable, Sendable, Equatable { public var item: String, done: Int; public init(item: String, done: Int) { self.item = item; self.done = done } }
            /// Version 12 counts goals, and version 13 XP.
            public var item: String, goals: Int?, xp: Int?, counts: [Count]?, medals: [Medal] = [], number = 1, played: [String] = [], rewards: [Daily.Prize] = [], weeks: Int?
            public init(_ item: String, earns: Bool = false) { self.item = item; if earns { xp = 0; counts = [] } else { goals = 0 } }
        }
        public var pass: Pass?
        public init() {}
    }
}

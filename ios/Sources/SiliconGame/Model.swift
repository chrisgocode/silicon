import Foundation

public struct Unlock: Codable, Sendable, Equatable {
    public var feature: String, source: String, catalogId: String, tick: Int
    public init(feature: String, source: String, catalogId: String, tick: Int) { self.feature = feature; self.source = source; self.catalogId = catalogId; self.tick = tick }
}
public struct MachineState: Codable, Sendable, Equatable {
    public struct Absence: Codable, Sendable, Equatable { public var used: Int, allowance: Int; public init(used: Int, allowance: Int) { self.used = used; self.allowance = allowance } }
    public struct Boost: Codable, Sendable, Equatable {
        public var startId: String, endTick: Int, cyclesFactor: Int, opsFactor: Int
        public init(startId: String, endTick: Int, cyclesFactor: Int, opsFactor: Int) { self.startId = startId; self.endTick = endTick; self.cyclesFactor = cyclesFactor; self.opsFactor = opsFactor }
    }
    public struct Job: Codable, Sendable, Equatable {
        public var startId: String, level: Int, dueTick: Int, paid: String, bonusBps: Int
        public init(startId: String, level: Int, dueTick: Int, paid: String, bonusBps: Int) { self.startId = startId; self.level = level; self.dueTick = dueTick; self.paid = paid; self.bonusBps = bonusBps }
    }
    public var stateVersion = 1, tick = 0, cycles = "100", operations = "0", cyclesRemainder = 0, opsRemainder = 0
    public var cores = 1, memory = 1, away: Absence?, cooldownUntil = 0, boost: Boost?, researchLevel = 0, researchBonusBps = 0
    public var job: Job?, repeatCeiling: String?, unlocks: [Unlock] = []
    public init() {}
}
public struct Catalog: Codable, Sendable, Equatable {
    public struct Boost: Codable, Sendable, Equatable { public var duration: Int, cooldown: Int, cyclesFactor: Int, opsFactor: Int }
    public struct Research: Codable, Sendable, Equatable { public var feature: String, unlock: String, baseCost: String, seconds: Int, limit: Int, bonusBps: Int }
    public struct Milestone: Codable, Sendable, Equatable { public var feature: String, operations: String }
    public var catalogId: String, ruleVersion: Int, stateVersion: Int, minimumBuild: Int, startCycles: String, coreRate: Int, memoryRate: Int
    public var coreBase: String, memoryBase: String, maxLevel: Int, awaySeconds: Int, boost: Boost, research: Research, milestones: [Milestone]
    /// The catalog file shipped inside the app, byte for byte.
    public static func bundled() throws -> Data { throw NotBuilt() }
}
public struct NotBuilt: Error, CustomStringConvertible { public init() {}; public var description: String { "Not built. Phase 6 starts after these tests are approved." } }
/// The engine built for this device. It must return the same bytes as the Worker's.
public func shippedEngine() throws -> any SimulationEngine { throw NotBuilt() }

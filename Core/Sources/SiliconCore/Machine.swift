import Foundation

public enum Action: String, Codable, Sendable, CaseIterable {
    case addCore, addMemory, overclock
}

public struct Command: Codable, Sendable, Equatable {
    public let id: UUID
    public let expectedRevision: Int64
    public let action: Action

    public init(id: UUID = UUID(), expectedRevision: Int64, action: Action) {
        self.id = id
        self.expectedRevision = expectedRevision
        self.action = action
    }
}

public enum Outcome: String, Codable, Sendable {
    case synced, applied, duplicate, stale, reusedID, insufficientCycles, cooling, maxLevel
}

public struct Reply: Codable, Sendable {
    public let outcome: Outcome
    public let machine: Machine
    public init(_ outcome: Outcome, _ machine: Machine) {
        self.outcome = outcome
        self.machine = machine
    }
}

/// Ruleset 1. All time values are whole Unix seconds. Only the server commits transitions.
public struct Machine: Equatable, Codable, Sendable {
    public static let accrualLimit: Int64 = 7_200
    public private(set) var ruleset: Int = 1
    public private(set) var asOf: Int64
    public private(set) var revision: Int64 = 0
    public private(set) var operations: Int64 = 0
    public private(set) var cycles: Int64 = 100
    public private(set) var cores: Int64 = 1
    public private(set) var memory: Int64 = 1
    public private(set) var boostEnds: Int64 = 0
    public private(set) var readyAt: Int64 = 0

    public init(now: Int64) { asOf = now }

    public var computeCapacity: Int64 { cores * 8 }
    public var memoryCapacity: Int64 { memory * 12 }
    public var baseRate: Int64 { min(computeCapacity, memoryCapacity) }
    public var opsPerSecond: Int64 { baseRate * (asOf < boostEnds ? 3 : 1) }

    public func price(_ action: Action) -> Int64 {
        switch action {
        case .addCore: 40 * cores * cores
        case .addMemory: 30 * memory * memory
        case .overclock: 0
        }
    }

    // Integrate the overlap of [asOf, end) with an active boost. Jump over capped time.
    public func advanced(to now: Int64) -> Machine {
        guard now > asOf else { return self }
        var next = self
        let elapsed = min(now - asOf, Self.accrualLimit)
        let boosted = max(0, min(boostEnds - asOf, elapsed))
        next.operations += baseRate * (elapsed + 2 * boosted)
        next.cycles += baseRate * (elapsed + boosted)
        next.asOf = now
        return next
    }

    /// The store resolves duplicate IDs before entering this function.
    public func applying(_ command: Command) -> Reply {
        guard command.expectedRevision == revision else { return Reply(.stale, self) }
        var next = self
        let cost = price(command.action)
        switch command.action {
        case .addCore, .addMemory:
            let level = command.action == .addCore ? cores : memory
            guard level < 1_000 else { return Reply(.maxLevel, self) }
            guard cycles >= cost else { return Reply(.insufficientCycles, self) }
            next.cycles -= cost
            if command.action == .addCore { next.cores += 1 } else { next.memory += 1 }
        case .overclock:
            guard asOf >= readyAt else { return Reply(.cooling, self) }
            next.boostEnds = asOf + 10
            next.readyAt = asOf + 120
        }
        next.revision += 1
        return Reply(.applied, next)
    }
}

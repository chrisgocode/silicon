import Foundation

// What the screen needs to know about steps and skills, rule version 4. The shapes stand; phase 6 of the skill tree fills them.

/// The row below Designs that opens the skill tree.
public struct SkillsRow: Sendable, Equatable { public var insights: Int, affordable: Bool, isNew: Bool, text: String, spoken: String }
/// One value that learning or rebuilding changes. `before` and `after` are exactly what the engine's quote says.
public struct Change: Sendable, Equatable {
    /// Rates are in thousandths, times in seconds, strength in basis points, and prices and research time in millionths of what is left.
    public enum Value: String, Sendable, CaseIterable { case operations, cycles, away, awaySeconds, overclock, overclockSeconds, partPrices, researchTime }
    public var value: Value, before: String, after: String, text: String
}
public enum SkillStanding: Sendable, Equatable {
    case learned, available, missing(insights: Int), needsAbove, notChosen
    /// What the machine needs first, such as a finished project.
    case needsFirst(String)
}
public struct SkillRow: Sendable, Equatable {
    public var item: Item, name: String, about: String, cost: Int, standing: SkillStanding, status: String
    /// Only for a skill that can be learned now.
    public var changes: [Change]
    /// When the machine will act, or how many projects run at once.
    public var note: String?
    /// The question before learning one of two. Missing where one tap is enough.
    public var question: String?
    public var spoken: String
}
/// One place of a branch. `heading` is there when it holds a choice.
public struct SkillPlace: Sendable, Equatable { public var skills: [SkillRow], heading: String? }
/// The switches for automatic orders. `text` says what the machine will do with them.
public struct OrdersPanel: Sendable, Equatable {
    public static let reserves = [0, 1000, 2500, 5000, 7500]
    public var settings: OrderSettings, text: String
}
public struct SkillBranch: Sendable, Equatable { public var id: String, name: String, learned: Int, skills: Int, spoken: String, places: [SkillPlace], orders: OrdersPanel? }
/// A rebuild while the player marks skills. `why` says what keeps it from being confirmed.
public struct Rearranging: Sendable, Equatable { public var marked: Set<Item>, left: Int, changes: [Change], ready: Bool, why: String? }
public struct SkillTree: Sendable, Equatable {
    /// `next` is the next step that pays, or missing if none does.
    public var insights: Int, next: String?, branches: [SkillBranch], open: String
    /// Whether the sheet offers "Rearrange skills".
    public var canRearrange: Bool, rearranging: Rearranging?
    /// Said after a rebuild: when the next one comes.
    public var message: String?
}
/// The stage a machine is in, with its step where it has several.
public struct StageLine: Sendable, Equatable { public var text: String, spoken: String }
/// One level that runs now.
public struct RunningProject: Sendable, Equatable { public var feature: String, name: String, level: Int, seconds: Int, spoken: String }

// Not built yet: phase 6 of the skill tree.
extension Game {
    public func openSkills() {}
    public func closeSkills() async {}
    public func show(branch: String) {}
    public func change(orders: OrderSettings) {}
    public func rearrange() {}
    public func mark(_ skill: Item) {}
    public func stopRearranging() {}
    public func confirmRebuild() async -> TapOutcome { .refused("") }
}

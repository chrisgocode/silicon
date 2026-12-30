import Foundation

// What the Hub shows, as plain data. The engine gives every number, and the catalog the names.

public enum HubSystem: String, Sendable, CaseIterable { case jobs, challenge, breakthroughs, automation }
/// One tile. `share` is there while something runs. A closed tile says in `line` what opens it.
public struct HubTile: Sendable, Equatable { public var system: HubSystem, name: String, line: String, share: Double? = nil, ready = false, closed = false, spoken: String }
/// The card above the tiles. `marks` has one entry for each stage of the rules and says whether it is reached.
public struct HubGoal: Sendable, Equatable { public var name: String, threshold: Amount?, share: Double, brings: String, marks: [Bool], spoken: String }
/// One slot for a job. Everything is missing while it is free.
public struct JobSlot: Sendable, Equatable { public var spoken: String, item: Item? = nil, name: String? = nil, seconds: Int? = nil, pays: String? = nil }
/// `pay` is what the engine's quote says, in thousandths of a Cycle or of a second. `insights` is missing once the kind is done.
public struct JobOffer: Sendable, Equatable { public var item: Item, name: String, seconds: Int, pay: String, pays: String, insights: Int?, busy: Bool, spoken: String }
public struct JobKind: Sendable, Equatable { public var item: Item, name: String, done: Int, spoken: String }
/// `closed` says on every page in one sentence what the system does and what opens it, while it is closed.
public struct JobsPage: Sendable, Equatable { public var closed: String? = nil, slots: [JobSlot] = [], offers: [JobOffer] = [], kinds: [JobKind] = [] }
public struct ChallengePage: Sendable, Equatable { public var closed: String? = nil, name = "", share = 0.0, seconds: Int? = nil, done = false
    /// What speeds it up, and the Breakthroughs it leads to.
    public var faster: [String] = [], leads: [Item] = []
}
/// `changes` and `question` are only there while it can be chosen. `next` says what brings the next choice.
public struct BreakthroughRow: Sendable, Equatable { public var item: Item, name: String, about: String, changes: [Change] = [], question: String? = nil, next: String? = nil, spoken: String }
public struct BreakthroughsPage: Sendable, Equatable { public var closed: String? = nil, open: [BreakthroughRow] = [], chosen: [BreakthroughRow] = [], others: [BreakthroughRow] = [] }
/// What a learned skill lets the machine do by itself. A closed row names the skill that brings it.
public struct AutomationRow: Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable { case orders, nextJob, overclock }
    public struct Needs: Sendable, Equatable { public var item: Item, name: String }
    public var kind: Kind, name: String, line: String, needs: Needs? = nil
}
public struct AutomationPage: Sendable, Equatable {
    public var closed: String? = nil, rows: [AutomationRow] = [], orders: OrderSettings? = nil, nextJob: Bool? = nil
    /// Says that the machine does nothing by itself, while that is so.
    public var idle: String? = nil
}
public struct Hub: Sendable, Equatable {
    public var goal: HubGoal?, tiles: [HubTile] = [], jobs = JobsPage(), challenge = ChallengePage(), breakthroughs = BreakthroughsPage(), automation = AutomationPage()
    /// How many tiles wait for the player.
    public var waiting: Int { tiles.filter(\.ready).count }
}
/// The second key in the row of the Lab shortcut. `seconds` is there while it shows the time of a job.
public struct WaitingKey: Sendable, Equatable { public var system: HubSystem, text: String, seconds: Int?, spoken: String }
/// One tap on the page Automation. Every other setting stays as it was last saved.
public enum OrderChange: Sendable, Equatable { case parts(Bool), upgrades(Bool), designs(Bool), reserve(Int) }

/// The place around the picture of the machine. The stages up to Supercomputer share the lab room.
public enum Surroundings: String, Sendable, CaseIterable { case room, hall, road, orbit, cold, mind
    /// Every scene has this many whole pixels, and this part of them is seen in Build and Designs as well as on Machine.
    public static let width = 192, height = 154
}
extension Surroundings {
    /// The scene of the highest stage of this machine that the app knows.
    init(of s: MachineState) { self = .room }
    /// Where the screen with the machine's picture hangs, in pixels of the scene.
    var screen: Box { Box(x: 0, y: 0, width: 0, height: 0) }
    /// The files of the loop, in order.
    func frames(overclock: Bool) -> [String] { [] }
}
/// How a scene gives way to the next one during a zoom.
struct SceneChange: Equatable {
    var from: Surroundings, to: Surroundings, fades = false
    /// `covered` holds the blocks that hide the scene, counted by rows of 24. `shown` is the scene below them, with its screen, and `opacity` that of the next scene in a fade.
    struct Moment: Equatable { var covered: Set<Int>, shown: Surroundings, opacity: Double }
    /// Each block has 8 by 8 pixels. The lowest row is cut off.
    static let columns = 24, rows = 20
    var seconds: Double { 0 }
    func at(_ share: Double) -> Moment { Moment(covered: [], shown: from, opacity: 0) }
}
/// The skill tree as the board draws it, in points. Missing where a list takes over.
struct TreeBoard: Equatable {
    struct Spot: Equatable { var item: Item, box: Box, framed: Bool }
    /// The line to the skill that it opens. It starts at that skill's opener, or at the processor.
    struct Line: Equatable { var item: Item, from: Item?, points: [Point] }
    struct Name: Equatable { var branch: String, text: String, locked: Bool, box: Box }
    var width: Double, height: Double, processor: Box, spots: [Spot] = [], lines: [Line] = [], names: [Name] = [], ors: [Point] = [], stubs: Int = 0
}
extension SkillTree {
    /// `largeText` is on at accessibility sizes.
    func board(width: Double, height: Double, largeText: Bool = false) -> TreeBoard? { nil }
}
/// Keys that were just drawn anew. A touch counts only if it began half a second after that, so a double tap starts no second job.
struct FreshKeys: Equatable {
    var since: Double
    func accepts(touch began: Double) -> Bool { false }
}

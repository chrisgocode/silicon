import Foundation

/// A part, an upgrade or a design. Rule 3 catalogs can bring items that this app has never heard of, so any ID is allowed.
public struct Item: RawRepresentable, Hashable, Codable, Sendable, CustomStringConvertible {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ id: String) { rawValue = id }
    public var description: String { rawValue }
    public static let link = Item("link"), core = Item("core"), clock = Item("clock"), vector = Item("vector"), memory = Item("memory"), bandwidth = Item("bandwidth"), cache = Item("cache"), supply = Item("supply"), regulator = Item("regulator"), cooler = Item("cooler"), capacitor = Item("capacitor")
    /// Everything that rules 1 and 2 sell.
    static let fixed: [Item] = [.core, .clock, .vector, .memory, .bandwidth, .cache, .supply, .regulator, .cooler, .capacitor]
}
/// What the player taps, with the price shown on the button at that moment.
public enum Tap: Sendable, Equatable {
    case buy(Item, levels: Int = 1, quoted: String), overclock, research(_ project: String = "parallelism", quoted: String), repeatOn, repeatOff
    /// Automatic research from rule 2 on.
    case plan(order: [String]), stopPlan
    /// From rule 4 on. The cost is in Insights.
    case learn(Item, quoted: Int)
    /// Every skill to have after exchanging one of a choice, and what they cost together.
    case swap([Item], quoted: Int)
    /// From rule 5 on. `pay` is what the offer on screen promised, and `offered` are the Breakthroughs the player chose from.
    case take(Item, count: String, quoted: String), startJob(Item, pay: String, trains: Item? = nil), nextJob(Bool), breakthrough(Item, offered: [Item]), orders(OrderChange)
    /// From rule 7 on: the job for the next free slot with the companion shown, and a result for a pair with the price shown, which is 0 for an exchange.
    case queueJob(Item, pay: String, trains: Item?), join(Item, quoted: Int)
    /// From rule 8 on: a place with its first leader and the price shown, and another leader for an outpost with the one it replaces and the place it comes from.
    case openOutpost(Item, leader: Item, quoted: Int), leadOutpost(Item, leader: Item, instead: Item, from: Item?)
    /// From rule 9 on: the pair for the universe with this number, and the law that a full star goes to.
    case universe([Item], number: Int), heart(Item, star: Int)
    /// From rule 10 on: an order at once.
    case order
    /// From rule 11 on: another goal instead of this one, and the prize that so many goals brought.
    case swapGoal(Item), openPrize(Int)
    /// From rule 12 on: every reward of the season that waits.
    case collectPass
}
public enum TapOutcome: Sendable, Equatable { case saved, priceChanged(to: String), refused(String), notSaved }
public enum SaveStatus: String, Sendable { case onDevice = "Saved on this device", synced = "Synced", review = "Comparing two saves", recovering = "Cloud recovery in progress" }
/// Something the player can choose. Nothing here happens until `accept` is called.
public enum Offer: String, Sendable, CaseIterable {
    case linkApple, signInWithApple, loadCloudSave, playSeparately, restoreRecovered, retrySaving, retryAppCheck, syncWithoutAppCheck, replaceDamagedSave, eraseLocalSave, confirmDeletionAgain
}
public enum Notice: Sendable, Equatable { case otherSaveFurther, timeRemoved(seconds: Int), rulesChanged([String]), connectToRestoreAwayTime, cannotSync, updateRequired(build: Int)
    /// The highest step that was just reached and the Insights of all of them.
    case stepReached(String)
    /// Jobs with what they paid, and a Challenge.
    case jobsFinished(String), challengeFinished(String)
    /// Universes that were completed, or a star that is full.
    case universesFinished(String)
    /// From rule 10 on: gifts of skills, and what an order bought.
    case extras(String)
}
public struct ReturnSummary: Sendable, Equatable {
    public var activeSeconds: Int, activeOperations: String, awaySeconds: Int, awayOperations: String, cappedSeconds: Int, completed: [String]
    /// Why the machine stopped earning, when it did.
    public var limit: String?
    /// Whether heat stopped it, and not the limit on time away.
    public var overheated = false
    public var effectiveOrders: OrderSettings? = nil
    public var netCycles = "0", designs: [String] = []
    /// From rule 4 on: what orders bought, how often Overclock started by itself, and the steps reached.
    public var orders: [String] = [], overclocks: String? = nil, steps: String? = nil
    /// From rule 5 on.
    public var jobs: String? = nil, challenge: String? = nil
    /// From rule 7 on: who came, and who reached a new level.
    public var arrived: String? = nil, levels: String? = nil
    /// From rule 8 on: the new stages of outposts, and which of them finished.
    public var outposts: String? = nil, complete: String? = nil
    /// From rule 9 on: how many universes were completed, or that a star is full.
    public var universes: String? = nil
    /// From rule 10 on: the gifts of skills.
    public var gifts: String? = nil
    /// From rule 11 on: the goals that were finished, and what a new week paid.
    public var goals: String? = nil, prizes: String? = nil
    /// From rule 12 on: the level of the season, what a new week paid for it, and that it ended.
    public var season: String? = nil, rewards: String? = nil, seasonOver: String? = nil
}
public struct Amount: Sendable, Equatable { public var short: String, exact: String }
/// What one tap on an upgrade changes.
public enum Gain: Sendable, Equatable {
    case operations(Amount), cycles(Amount)
    /// Seconds added, and the total afterwards.
    case away(added: Int, total: Int), overclock(added: Int, total: Int)
}
/// What an entry of rule 3 changes besides production, with every factor included. Strength is that of Operations in basis points, and the last two are what is left of the price or time in millionths.
public enum Effect: Sendable, Equatable {
    case awayRate(before: Amount, after: Amount), strength(before: Int, after: Int), partPrices(before: Int, after: Int), researchTime(before: Int, after: Int)
}
/// The next number at which a part doubles.
public struct Doubling: Sendable, Equatable { public var at: Int, missing: Int, share: Double, text: String
    /// The same two numbers for the screen, also where an Int no longer holds them.
    public var goal = "", left = ""
}
/// A part that a design needs.
public struct Need: Sendable, Equatable { public var item: Item, count: Int, owned: Int
    /// The same without a limit, from rule 5 on.
    public var wanted: Amount? = nil, has: Amount? = nil
}
/// A design that grows: its bonus now and its highest one in basis points, and what it grows with.
public struct Growing: Sendable, Equatable { public var now: Int, most: Int?, with: String }
/// One row. `price` pays for `levels` and is missing at the last level. `now` is the share that the bought levels of an upgrade add.
public struct Upgrade: Sendable, Equatable {
    public var item: Item, level: Int, levels = 1, now: String? = nil, price: Amount?, rateAfter: Amount, change: Amount, gain: Gain? = nil, available: Bool
    /// The limit that keeps this purchase from adding production. Only rule 1 has limits.
    public var blockedBy: String?
    public var spoken: String
    /// Only under rule 3. `strengthens` names the part that an owned design makes stronger with this purchase. `about` says what a design does. A closed design has `needs` and no price.
    public var name = "", effect: Effect? = nil, doubles: Doubling? = nil, strengthens: String? = nil, about: String? = nil, needs: [Need] = [], growing: Growing? = nil, isNew = false
    /// What it does, for the screen, and what it raises, for its symbol.
    public var brief: String? = nil, raises = ""
    /// From rule 5 on, where a count passes what an Int holds: how many the machine has and how many one tap buys.
    public var owned: Amount? = nil, count: String? = nil
    /// From rule 10 on: how many parts come in all where some are free, and the free levels beside its own.
    public var brings: String? = nil, more = 0
}
public enum PartGroup: String, Sendable, CaseIterable { case compute, memory, power, network, designs }
/// One group of rows. `share` is what its parts make of production, in whole percent rounded down.
public struct SectionPanel: Sendable, Equatable { public var section: PartGroup, share: Int, affordable: Bool, rows: [Upgrade]
    /// Only for designs. `open` counts the rows, `closed` holds the next ones, `built` those already owned, and `more` says what is still to come.
    public var open: Int? = nil, closed: [Upgrade] = [], built: [Upgrade] = [], more: String? = nil, isNew = false
}
/// How many levels one tap buys.
public enum Batch: String, Sendable, CaseIterable { case one = "1", ten = "10", hundred = "100", next = "Next", max = "Max"
    /// `next` needs the milestones of rule 3.
    static let fixed: [Batch] = [.one, .ten, .hundred, .max]
}
/// The way to the next stage. `share` goes from 0 to 1.
public struct Progress: Sendable, Equatable { public var stage: String, threshold: Amount, share: Double, text: String
    /// Under rule 4 the goal can be a further step of a stage, and it can pay Insights.
    public var step = 1, insights: Int? = nil
}
/// One line of the circuit. Under rule 1 the widest one is 1 and the narrowest one is the limit. Under rule 2 the width is the share of production. Only for drawing.
public struct CircuitLine: Sendable, Equatable { public var item: Item, width: Double }
/// `seconds` counts down the boost while it is active and the cooldown afterwards.
public struct Overclock: Sendable, Equatable { public var active: Bool, ready: Bool, seconds: Int
    /// Its strength and length, for the screen.
    public var brief = "", lasts = 0
    public var text: String
    /// From rule 10 on, with the skill for it: how many of the three steps a running Overclock has reached.
    public var flames: Int? = nil
}
/// `running` is the time left on the current level. `price` is missing at the highest level.
public struct Research: Sendable, Equatable { public var name: String, level: Int, price: Amount?, running: Int?, bonus: String, available: Bool, repeating: String?
    public var feature = "parallelism", seconds: Int? = nil, busy = false, effect: Effect? = nil, brief = ""
    /// Levels of this project that run now, and whether another one can start beside them.
    public var ahead = 0, free = false
}
/// Automatic research under rule 2. `several` says whether the plan can hold more than one project.
public struct PlanPanel: Sendable, Equatable {
    public var order: [String], several: Bool
    /// What starts next, or why nothing will.
    public var text: String
    public var next: String?
    /// Open projects that are not in the plan.
    public var missing: [String]
    /// The skill that opens plans, while the machine lacks it. A plan that is already set goes on without it.
    public var needs: Needs? = nil
    public struct Needs: Sendable, Equatable { public var item: Item, name: String }
    /// No plan can be set.
    public var locked: Bool { needs != nil && order.isEmpty }
}
/// A plan while the player edits it. Nothing is saved until the tap it makes is sent.
public struct PlanDraft: Sendable, Equatable {
    public var order: [String]
    public init(order: [String]) { self.order = order }
}
/// Stages that were reached, or a move to new rules. It stays beside the controls until the player closes it.
public struct Card: Sendable, Equatable {
    public struct Stage: Sendable, Equatable { public var feature: String, name: String, speed: Int, opens: [String] }
    public enum Kind: Sendable { case stages, newRules }
    public var kind: Kind, stages: [Stage], before: Amount?, after: Amount?, text: String, spoken: String
    /// Paid by steps that were reached together with a stage.
    public var insights: Int? = nil
    /// From rule 5 on: the pages that something new leads to, and the new longest time away.
    public var links: [HubSystem] = [], branches: [String] = [], away: String? = nil
    /// Such as "Dynamo is here".
    public var company: String? = nil
    /// Such as "You can open the Moon".
    public var place: String? = nil
    /// Such as "2 universes at once" and "New: Rich ground".
    public var universes: [String] = []
    /// Such as "Perks are open" and "New perk · Companions".
    public var perks: String? = nil
    /// What the stages did to prices.
    public var prices = ""
    /// Whether a move paid Insights, so that the card leads to Skills.
    public var spend = false
}
public struct UnlockRow: Sendable, Equatable {
    public var feature: String, source: String
    static let here = "Reached in this machine"
    /// Whether this machine reached the stage itself.
    var here: Bool { source == Self.here }
}
/// What a machine of rule 3 makes during paid time away, without Overclock.
public struct AwayLine: Sendable, Equatable { public var rate: Amount, seconds: Int, text: String }
/// The main screen as data. SwiftUI draws it and VoiceOver reads the spoken text.
public struct Panel: Sendable, Equatable {
    public var cycles: Amount, operations: Amount, rate: Amount
    /// What holds production back. Missing under rule 2, where every part adds to it.
    public var limiting: Item?, limitingText: String?, limitingShape: String?
    public var nextMilestone: String?, upgrades: [Upgrade], unlocks: [UnlockRow], overclock: Overclock, research: Research?
    public var progress: Progress? = nil, circuit: [CircuitLine] = []
    /// The longest time away that is paid, in seconds, from rule 3 on.
    var longest: Int? = nil
    /// Empty until a stage divides the machine into sections. The rows are then in `sections` and not in `upgrades`.
    public var sections: [SectionPanel] = []
    /// Thousandths of a Cycle per second without Overclock, for the time until something can be paid.
    public var income = "0"
    /// Empty until several levels can be bought with one tap.
    public var batches: [Batch] = []
    /// Open projects under rule 2.
    public var projects: [Research] = [], plan: PlanPanel? = nil
    /// How many projects can run at once.
    public var labs = 1
    /// Only under rule 3. `designs` is here until the machine has sections.
    public var away: AwayLine? = nil, designs: SectionPanel? = nil
    /// Only under rule 4. `nextStage` is there while a step comes before it.
    public var stage: StageLine? = nil, nextStage: String? = nil, skills: SkillsRow? = nil, firstAward: Progress? = nil, running: [RunningProject] = []
    /// What the picture of the machine shows.
    public var picture: Picture? = nil
    /// Only under rule 5: what waits in the Hub, and lab time that no project has used yet.
    public var waiting: WaitingKey? = nil, labTime: String? = nil
    /// Only with the skill for it: the key that places an order.
    public var order: OrderKey? = nil
    /// One spoken description for every control and status on the main screen.
    public var spoken: [String: String]
}
public struct Screen: Sendable, Equatable {
    /// Names the local store on screen. Each cloud profile and unlinked guest has its own.
    public var saveId: String, state: MachineState, panel: Panel, status: SaveStatus, summary: ReturnSummary?
    public var notices: [Notice], offers: Set<Offer>, recovery: RecoveredSave?
    public var card: Card? = nil, section: PartGroup? = nil, batch = Batch.one
    /// The skill tree while it is open, and a decision that waits for the first answer of the server.
    public var hub = Hub(), tree: SkillTree? = nil, held: Tap? = nil
    /// The stage whose picture was last shown here, if the present one has still to zoom out of it. The messages reached stand in the order of the game.
    public var zoomFrom: MachineStage? = nil, messages: [Message] = []
    /// How far each outpost had climbed when this device last showed its picture.
    public var posted: [String: Int] = [:]
    /// The place around the machine, how many completed universes this device has shown, whether the ending waits to be played here, and whether it can be played again.
    public var scene = Surroundings.room, lighted: Int? = nil, ending = false, ended = false
    /// All XP of the season since the app was opened, so that the header can say what just came.
    public var xp = 0
}
extension Screen {
    /// Before the first save is read. The app never draws it.
    init(saveId: String) {
        self.init(saveId: saveId, state: MachineState(), panel: Panel(cycles: Amount("0"), operations: Amount("0"), rate: Amount("0"), limiting: nil, limitingText: nil, limitingShape: nil, nextMilestone: nil, upgrades: [], unlocks: [], overclock: Overclock(active: false, ready: false, seconds: 0, text: ""), research: nil, spoken: [:]), status: .onDevice, summary: nil, notices: [], offers: [], recovery: nil)
    }
}
enum Choice: String, Sendable { case cloud, proposed, bounded }
public struct RecoveredSave: Sendable, Equatable { public var date: Date, operations: String, cycles: String, upgrades: Int, warning: String }
public struct RecoverableSave: Sendable, Equatable { public var id: String, deviceName: String, operations: String, cycles: String, expires: Date?, onThisDevice: Bool }
public enum Guarded: Sendable, Equatable { case done, needsConfirmation(losing: String) }

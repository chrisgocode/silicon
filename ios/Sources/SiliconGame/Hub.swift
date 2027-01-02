import Foundation

// What the Hub shows, as plain data. The engine gives every number, and the catalog the names.

public enum HubSystem: String, Sendable, CaseIterable { case jobs, challenge, breakthroughs, automation, companions, outposts, universes, daily, season }
/// One tile. `share` is there while something runs. A closed tile says in `line` what opens it.
public struct HubTile: Sendable, Equatable { public var system: HubSystem, name: String, line: String, share: Double? = nil, ready = false, closed = false, spoken: String
    /// Only for companions: who is here, and the next one to come.
    public var faces: [Item] = [], next: Item? = nil
    /// Only for outposts: the five places, and those with an outpost.
    public var places: [Item] = [], opened: [Item] = []
    /// Only for Daily: the goals of today, and which of them are finished.
    public var goals: [Bool] = []
    /// Only for the season: how long it still runs, and its colors.
    public var more = "", look: SeasonLook?
}
/// The card above the tiles. `marks` has one entry for each stage of the rules and says whether it is reached.
public struct HubGoal: Sendable, Equatable { public var name: String, threshold: Amount?, share: Double, brings: String, marks: [Bool], spoken: String }
/// One slot for a job. Everything is missing while it is free.
public struct JobSlot: Sendable, Equatable { public var spoken: String, item: Item? = nil, name: String? = nil, seconds: Int? = nil, pays: String? = nil, share = 0.0
    /// Whom it trains. `own` is on for the job that a companion does beside the slots.
    public var trains: Face? = nil, own = false
    /// Who learns along, from rule 10 on.
    public var also: Face? = nil
}
/// A companion by its ID and name.
public struct Face: Sendable, Equatable { public var item: Item, name: String }
/// What a job adds to the way of its companion. `level` is there if the job brings a new one, and both shares are those of the present level.
public struct Training: Sendable, Equatable { public var face: Face, before: Double, after: Double, level: Int?, text: String }
/// `pay` is what the engine's quote says, in thousandths of a Cycle or of a second. `insights` is missing once the kind is done.
public struct JobOffer: Sendable, Equatable { public var item: Item, name: String, seconds: Int, pay: String, pays: String, insights: Int?, busy: Bool, spoken: String
    /// From rule 7 on. `next` is on for the offer that starts in the next free slot.
    public var training: Training? = nil, next = false
    /// The place whose outpost it would push ahead, from rule 8 on.
    public var pushes: Face? = nil
    /// From rule 10 on: who learns along, and with the skill for it every companion that could take the job.
    public var also: Face? = nil, others: [Taker] = []
}
/// One companion that could take a job, with what the offer would show then.
public struct Taker: Sendable, Equatable { public var training: Training, pushes: Face?, also: Face? }
public struct JobKind: Sendable, Equatable { public var item: Item, name: String, done: Int, spoken: String }
/// `closed` says on every page in one sentence what the system does and what opens it, while it is closed.
public struct JobsPage: Sendable, Equatable { public var closed: String? = nil, slots: [JobSlot] = [], offers: [JobOffer] = [], kinds: [JobKind] = []
    /// From rule 10 on, with the skill for it.
    public var stamps: Stamps? = nil
}
public struct ChallengePage: Sendable, Equatable { public var closed: String? = nil, name = "", share = 0.0, seconds: Int? = nil, done = false
    /// What speeds it up, and the Breakthroughs it leads to.
    public var faster: [String] = [], leads: [Item] = []
    /// What starts it, while an earlier one is done.
    public var opens: String? = nil
}
/// `changes` and `question` are only there while it can be chosen. `next` says what brings the next choice.
public struct BreakthroughRow: Sendable, Equatable { public var item: Item, name: String, about: String, changes: [Change] = [], question: String? = nil, next: String? = nil, spoken: String }
public struct BreakthroughsPage: Sendable, Equatable { public var closed: String? = nil, open: [BreakthroughRow] = [], chosen: [BreakthroughRow] = [], others: [BreakthroughRow] = [] }
/// One of the nine places on the page of companions. `level` is missing while the companion is still to come, and `steps` is there for the next one.
public struct Seat: Sendable, Equatable { public var face: Face, level: Int? = nil, steps: Int? = nil, busy = false, spoken: String }
/// The two of a pair, or one without a partner. `joined` is on once a result is chosen, and `open` while both are here and none is.
public struct Column: Sendable, Equatable { public var top: Seat, bottom: Seat? = nil, joined = false, open = false }
/// One result of a pair. `cost` is there while it can be chosen, and 0 for a free exchange.
public struct PairResult: Sendable, Equatable { public var item: Item, name: String, about: String, cost: Int? = nil, payable = false, chosen = false, changes: [Change] = [], question = "", spoken: String
    /// Whether it helps although it was not chosen.
    public var half = false
}
/// The card of one companion that is here.
public struct CompanionCard: Sendable, Equatable { public var face: Face, level: Int, share: Double, about: String, value: String, line: String, partner: Face? = nil, results: [PairResult] = [], spoken: String }
public struct CompanionsPage: Sendable, Equatable { public var closed: String? = nil, columns: [Column] = [], cards: [CompanionCard] = []
    /// Those whose card was never open on this device, and the pairs with a result to choose and pay for, by their first companion.
    public var new: [Item] = [], choices: [Item] = []
    /// Up to three who sit on the screen in the scene: those not met yet, then those on a job.
    public var guests: [Item] = []
    /// The card to show first.
    // @spec CLI-MATE-005
    public func first(after last: Item?) -> Item? { new.first ?? choices.first ?? cards.first { $0.face.item == last }?.face.item ?? cards.first?.face.item }
}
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
    public var goal: HubGoal?, tiles: [HubTile] = [], jobs = JobsPage(), challenge = ChallengePage(), breakthroughs = BreakthroughsPage(), automation = AutomationPage(), companions = CompanionsPage(), outposts = OutpostsPage(), universes = UniversesPage(), daily = DailyPage(), season = SeasonPage()
    /// The companion to meet, such as "Meet Frost", and the pair with a result to choose.
    var meet: String? = nil, join: String? = nil
    /// How many tiles wait for the player.
    public var waiting: Int { tiles.filter(\.ready).count }
}
/// The second key in the row of the Lab shortcut. `seconds` is there while it shows the time of a job.
public struct WaitingKey: Sendable, Equatable { public var system: HubSystem, text: String, seconds: Int?, spoken: String }
/// One tap on the page Automation. Every other setting stays as it was last saved.
public enum OrderChange: Sendable, Equatable { case parts(Bool), upgrades(Bool), designs(Bool), reserve(Int) }

/// The place around the picture of the machine. The stages up to Supercomputer share the lab room.
public enum Surroundings: String, Sendable, CaseIterable { case room, hall, road, orbit, cold, mind, books, garden, tower, works, sea, globe, dock, crater, star, shells, gulf, arms, hole, bench, worlds, edge, home
    /// Every scene has this many whole pixels, and this part of them is seen in Build and Designs as well as on Machine.
    public static let width = 192, height = 154
}
extension Surroundings {
    /// The scene of the highest stage of this machine that the app knows.
    // @spec CLI-PIC-065, CLI-PIC-071
    /// `ended` says that the last step of rules with universes is reached. The scene is then the room in which everything began.
    // @spec CLI-UNI-030
    init(of s: MachineState, ended: Bool = false) { self = ended ? .home : Self(MachineStage(of: s)) }
    init(_ stage: MachineStage) { self = switch stage { case .dataCenter: .hall; case .edgeNetwork: .road; case .computeGrid: .orbit; case .quantumComputer: .cold; case .neuralNetwork: .mind; case .artificialIntelligence: .books; case .generalIntelligence: .garden; case .superintelligence: .tower; case .autonomousFactory: .works; case .planetaryNetwork: .sea; case .planetaryComputer: .globe; case .orbitalComputer: .dock; case .lunarGrid: .crater; case .dysonSwarm: .star; case .matrioshkaBrain: .shells; case .interstellarNetwork: .gulf; case .galacticIntelligence: .arms; case .blackHoleComputer: .hole; case .realitySimulator: .bench; case .universeEngine: .worlds; case .digitalSingularity: .edge; default: .room } }
    /// Whether small companions fit above the screen.
    var seats: Bool { switch self { case .books, .garden, .tower, .works, .sea, .globe: true; default: outposts } }
    /// Where the screen with the machine's picture hangs, in pixels of the scene.
    // @spec CLI-PIC-065, CLI-PIC-067
    var screen: Box {
        let (x, y, width) = switch self { case .room: (59.0, 38.0, 44.0); case .hall: (69, 27, 54); case .road: (69, 30, 54); case .orbit: (69, 28, 54); case .cold: (46, 22, 54); case .mind: (69, 29, 54); case .books: (69, 30, 54); case .garden: (69, 30, 54); case .tower: (69, 29, 54); case .works: (69, 30, 54); case .sea: (69, 30, 54); case .globe, .crater, .dock, .star, .shells, .gulf, .arms, .hole, .bench, .worlds, .edge, .home: (69, 30, 54) }
        return Box(x: x, y: y, width: width, height: (width * Picture.height / Picture.width).rounded())
    }
    /// The files of the loop, in order.
    // @spec CLI-PIC-068
    func frames(overclock: Bool) -> [String] { (0..<8).map { loop(overclock: overclock) + String($0) } }
    func loop(overclock: Bool) -> String { self == .room ? overclock ? "hot" : "room" : rawValue + (overclock ? "Hot" : "") }
}
/// How a scene gives way to the next one during a zoom.
struct SceneChange: Equatable {
    var from: Surroundings, to: Surroundings, fades = false
    /// `covered` holds the blocks that hide the scene, counted by rows of 24. `shown` is the scene below them, with its screen, and `opacity` that of the next scene in a fade.
    struct Moment: Equatable { var covered: Set<Int>, shown: Surroundings, opacity: Double }
    /// Each block has 8 by 8 pixels. The lowest row is cut off.
    static let columns = 24, rows = 20
    /// The order in which the blocks close, scattered over the scene. They open in the same order.
    private static let order: [Int] = (0..<columns * rows).map { ($0, ($0 &* 7919 &+ $0 / columns &* 3571) % 9973) }.sorted { ($0.1, $0.0) < ($1.1, $1.0) }.map(\.0)
    var seconds: Double { fades ? 0.4 : 2 }
    // @spec CLI-PIC-066
    func at(_ share: Double) -> Moment {
        let share = min(1, max(0, share))
        if fades { return Moment(covered: [], shown: from, opacity: share) }
        let n = Double(Self.order.count), late = share >= 0.5
        return Moment(covered: Set(late ? Self.order.dropFirst(Int((share * 2 - 1) * n)) : Self.order.prefix(Int(share * 2 * n))), shown: late ? to : from, opacity: 0)
    }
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
    // @spec CLI-TREE-022, CLI-TREE-023, CLI-TREE-028, CLI-TREE-029, CLI-TREE-032
    func board(width: Double, height: Double, largeText: Bool = false) -> TreeBoard? {
        guard !largeText, splits, branches.count <= Limb.all.count else { return nil }
        let sx = min(1.2, width / Limb.width), sy = min(1.2, height / Limb.height), w = Limb.width * sx, h = Limb.height * sy
        func put(_ p: Point) -> Point { Point(x: p.x * sx, y: p.y * sy) }
        func box(_ p: Point, _ side: Double) -> Box { let c = put(p); return Box(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side) }
        // All six directions count, so a later branch never turns the board into a list.
        let middles = Limb.all.flatMap(\.places).map(put)
        for (i, a) in middles.enumerated() { for b in middles.dropFirst(i + 1) where hypot(a.x - b.x, a.y - b.y) < 44 { return nil } }
        var board = TreeBoard(width: w, height: h, processor: box(Limb.middle, 42), stubs: Limb.all.count - branches.count)
        for (branch, limb) in zip(branches, Limb.all) {
            guard let seats = limb.seats(branch) else { return nil }
            for (i, place) in branch.places.enumerated() {
                let opener = branch.openers[i].map { branch.places[$0].skills[0].item }, start = branch.openers[i].map { seats[$0][0] } ?? Limb.middle
                for (skill, seat) in zip(place.skills, seats[i]) {
                    board.spots.append(.init(item: skill.item, box: box(seat, seats[i].count > 1 ? 38 : 30), framed: seats[i].count > 1))
                    board.lines.append(.init(item: skill.item, from: opener, points: [put(start), put(seat)]))
                }
                if seats[i].count > 1 { board.ors.append(put(Point(x: (seats[i][0].x + seats[i][1].x) / 2, y: (seats[i][0].y + seats[i][1].y) / 2))) }
            }
            let across = w * (limb.side == 0 ? 0.36 : 0.3), x = limb.side == 0 ? (w - across) / 2 : limb.side < 0 ? 5 : w - across - 5
            board.names.append(.init(branch: branch.id, text: branch.closed ?? branch.name, locked: branch.closed != nil, box: Box(x: x, y: limb.up ? 1 : h - 18, width: across, height: 17)))
        }
        return board
    }
    /// The directions without a branch, as a short bare line each.
    static func stubs(_ board: TreeBoard) -> [[Point]] {
        let sx = board.width / Limb.width, sy = board.height / Limb.height
        return Limb.all.suffix(board.stubs).map { limb in
            let a = Limb.middle, b = limb.trunk, end = Point(x: a.x + (b.x - a.x) * 0.9, y: a.y + (b.y - a.y) * 0.9)
            return [Point(x: a.x * sx, y: a.y * sy), Point(x: end.x * sx, y: end.y * sy)]
        }
    }
}
/// One of the six directions in which a branch grows: a skill beside the processor, a path of two skills, and a path that ends in a choice.
private struct Limb {
    static let width = 377.0, height = 474.0, middle = Point(x: 188, y: 237)
    var trunk: Point, path: [Point], fork: Point, choice: [Point]
    /// -1 for the left, 1 for the right, 0 for the middle.
    var side: Int { Int((trunk.x - Self.middle.x).signum()) }
    var up: Bool { trunk.y < Self.middle.y }
    var places: [Point] { [trunk] + path + [fork] + choice }
    /// The first four grow into the corners, the fifth up and the sixth down.
    static let all: [Limb] = {
        let corner = Limb(trunk: .init(x: 134, y: 189), path: [.init(x: 76, y: 197), .init(x: 22, y: 197)], fork: .init(x: 92, y: 127), choice: [.init(x: 22, y: 113), .init(x: 64, y: 51)])
        let top = Limb(trunk: .init(x: 188, y: 173), path: [.init(x: 152, y: 115), .init(x: 126, y: 53)], fork: .init(x: 218, y: 115), choice: [.init(x: 190, y: 53), .init(x: 246, y: 53)])
        return [corner, corner.turned(true, false), corner.turned(false, true), corner.turned(true, true), top, top.turned(false, true)]
    }()
    private func turned(_ across: Bool, _ down: Bool) -> Limb {
        let t = { (p: Point) in Point(x: across ? 2 * Self.middle.x - p.x : p.x, y: down ? 2 * Self.middle.y - p.y : p.y) }
        return Limb(trunk: t(trunk), path: path.map(t), fork: t(fork), choice: choice.map(t))
    }
    /// Where each place of a branch sits. Missing for a branch of another shape.
    func seats(_ b: SkillBranch) -> [[Point]]? {
        let from = b.openers, last = b.places.count - 1
        guard b.places.count == 5, from.count == 5, b.places.map(\.skills.count) == [1, 1, 1, 1, 2], from[0] == nil, let fork = from[last], from[fork] == 0 else { return nil }
        let rest = [1, 2, 3].filter { $0 != fork }
        guard from[rest[0]] == 0, from[rest[1]] == rest[0] else { return nil }
        var out: [[Point]] = Array(repeating: [], count: 5)
        out[0] = [trunk]; out[fork] = [self.fork]; out[last] = choice; out[rest[0]] = [path[0]]; out[rest[1]] = [path[1]]
        return out
    }
}
private extension Double { func signum() -> Double { self > 0 ? 1 : self < 0 ? -1 : 0 } }
/// Keys that were just drawn anew. A touch counts only if it began half a second after that, so a double tap starts no second job.
struct FreshKeys: Equatable {
    var since: Double
    // @spec CLI-JOB-018
    func accepts(touch began: Double) -> Bool { began >= since + Self.rest }
}

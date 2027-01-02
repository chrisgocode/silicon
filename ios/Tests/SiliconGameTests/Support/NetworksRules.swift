import Foundation
import Testing
@testable import SiliconGame

extension NetworksCatalog: Published {}

/// The rules with links, jobs and Challenges come from the engine that ships in the app, like those with designs and skills.
enum NetworksRules {
    struct Quote: Decodable {
        struct Grown: Decodable { var item: String, bonuses: [Int] }
        struct Tasks: Decodable { var slots: Int, pay: Int, work: Int }
        struct Share: Decodable { var item: String, bps: Int }
        struct Output: Decodable { var rates: TestEngine.Rates, shares: [Share], away: DesignsRules.Quote.Away, overclock: DesignsRules.Quote.Overclock, partPrices: Int, researchTime: Int, labs: Int, growing: [Grown], growingSkills: [Grown], tasks: Tasks }
        var reason: String?, price: String?, most: String?, insights: Int?, seconds: Int?, size: String?, pay: String?, present: Output?, after: Output?
        private enum Key: String, CodingKey { case reason, price, most, insights, seconds, size, pay, present, rates }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            reason = try c.decodeIfPresent(String.self, forKey: .reason); price = try c.decodeIfPresent(String.self, forKey: .price); most = try c.decodeIfPresent(String.self, forKey: .most)
            insights = try c.decodeIfPresent(Int.self, forKey: .insights); seconds = try c.decodeIfPresent(Int.self, forKey: .seconds); size = try c.decodeIfPresent(String.self, forKey: .size); pay = try c.decodeIfPresent(String.self, forKey: .pay)
            present = try c.decodeIfPresent(Output.self, forKey: .present); after = c.contains(.rates) ? try Output(from: decoder) : nil
        }
    }
    struct Effect: Decodable { var kind: String, sourceId: String, targetId: String, tick: Int, insights: Int?, bought: String?, cyclesMilli: String?, labSeconds: Int? }
    private struct QuoteInput: Encodable { var catalog: NetworksCatalog, state: MachineState, action: TestEngine.Move }
    private struct RunInput: Encodable { var context: TestEngine.Context, catalog: NetworksCatalog, state: MachineState?, events: [TestEngine.Event] }
    private struct Answer<E: Decodable>: Decodable { var result: String?, cause: String?, state: MachineState?, effects: [E]?, index: Int?, reason: String? }
    static func engine() throws -> any SimulationEngine { try shippedEngine() }

    static func quote(_ s: MachineState, _ m: TestEngine.Move, _ c: NetworksCatalog = networks) throws -> Quote {
        let out = try engine().quote(canonical(QuoteInput(catalog: c, state: s, action: m))), a = try JSONDecoder().decode(Answer<Effect>.self, from: out)
        if a.result == "fault" { throw DesignsRules.Fault(cause: a.cause ?? "") }
        return try JSONDecoder().decode(Quote.self, from: out)
    }
    static func run(_ events: [TestEngine.Event], from s: MachineState?, catalog c: NetworksCatalog = networks) throws -> (MachineState, [Effect]) { try run(events, from: s, catalog: c, effects: Effect.self) }
    static func run<E: Decodable>(_ events: [TestEngine.Event], from s: MachineState?, catalog c: NetworksCatalog, effects: E.Type) throws -> (MachineState, [E]) {
        let start = s?.tick ?? 0, end = start + events.reduce(0) { $0 + $1.deltaSeconds }
        let out = try engine().evaluate(canonical(RunInput(context: .init(initialTick: start, targetTick: end), catalog: c, state: s, events: events))), a = try JSONDecoder().decode(Answer<E>.self, from: out)
        if a.result == "reject" { throw TestEngine.Refused(index: a.index!, reason: a.reason!) }
        guard a.result == "complete" else { throw DesignsRules.Fault(cause: a.cause ?? a.result ?? "") }
        return (a.state!, a.effects!)
    }
}

private func shared(_ name: String) -> [CorpusCase] { try! JSONDecoder().decode([CorpusCase].self, from: Data(contentsOf: repository.appendingPathComponent("engine/corpus/\(name).json"))) }
private func rules(_ from: [CorpusCase]) -> NetworksCatalog { struct Input: Decodable { var catalog: NetworksCatalog }; return try! JSONDecoder().decode(Input.self, from: Data(from[0].input.utf8)).catalog }
let networkCorpus = shared("networks-1"), fixedCorpus = shared("networks-2"), awakeCorpus = shared("awakening-1"), wideCorpus = shared("expansion-1"), endlessCorpus = shared("infinite-1")
/// networks.1 and networks.2, taken from the shared corpus. A test app may use both.
let rising = rules(networkCorpus), steady: NetworksCatalog = { var c = rules(fixedCorpus); c.minimumBuild = rising.minimumBuild; return c }()
/// awakening.1, from the shared corpus too.
let awake: NetworksCatalog = { var c = rules(awakeCorpus); c.minimumBuild = rising.minimumBuild; return c }()
/// expansion.1, from the shared corpus too.
let wide: NetworksCatalog = { var c = rules(wideCorpus); c.minimumBuild = rising.minimumBuild; return c }()
/// infinite.1, from the shared corpus too.
let endless: NetworksCatalog = { var c = rules(endlessCorpus); c.minimumBuild = rising.minimumBuild; return c }()
/// infinite.2, which differs from it in one value.
let planning: NetworksCatalog = { var c = endless; c.catalogId = "infinite.2"; c.planFrom = c.stages[0].feature; return c }()
/// infinite.3, with lower goals for Server and Supercomputer.
let closer: NetworksCatalog = {
    var c = planning; c.catalogId = "infinite.3"
    for (stage, goals) in [("server", [("25", 29), ("6", 35), ("1", 39), ("3", 41), ("8", 42)]), ("supercomputer", [("2", 44), ("15", 47), ("3", 51), ("4", 53), ("15", 54)])] {
        let i = c.stages.firstIndex { $0.feature == stage }!, all = goals.map { $0.0 + String(repeating: "0", count: $0.1) }
        c.stages[i].operations = all[0]; for k in 1..<5 { c.stages[i].steps[k - 1].operations = all[k] }
    }
    return c
}()
/// The rules that the tests of the Hub, jobs and four sections play by. `scripts/test-app.sh` runs them a second time with fixed prices.
let playsFixed = ProcessInfo.processInfo.environment["SILICON_RULES"] == "networks.2"
let networks = playsFixed ? steady : rising
func reworked(_ change: (inout NetworksCatalog) -> Void) -> NetworksCatalog { var c = networks; change(&c); return c }
func rungs(_ c: NetworksCatalog = networks) -> [StepOf] { c.stages.flatMap { s in [StepOf(stage: s.feature, number: 1, operations: s.operations, insights: s.insights)] + s.steps.enumerated().map { StepOf(stage: s.feature, number: $0 + 2, operations: $1.operations, insights: $1.insights) } } }
let everyNetworkSkill = networks.tree.flatMap { $0.places.flatMap { $0 } }

/// A machine of these rules that has just reached this step and everything before it, with about as many parts as a player has there.
func networked(_ stage: String, _ step: Int = 1, _ c: NetworksCatalog = networks, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    var s = MachineState(); let all = rungs(c), count = all.firstIndex { $0.stage == stage && $0.number == step }! + 1, i = c.stages.firstIndex { $0.feature == stage }!, passed = c.stages[...i], next = c.stages[min(i + 1, c.stages.count - 1)]
    s.stateVersion = c.ruleVersion; s.operations = all[count - 1].operations; s.steps = count; s.insights = all.prefix(count).reduce(0) { $0 + $1.insights }
    s.speed = passed.reduce("1") { Digits.times($0, $1.speed) }; s.priceLevel = passed.reduce("1") { Digits.times($0, $1.prices) }
    s.unlocks = passed.map { .init(feature: $0.feature, source: $0.feature, catalogId: c.catalogId, tick: 0) }
    s.rebuild = i >= 2; s.goal = .init(feature: next.feature, operations: next.operations)
    let late = ["artificialIntelligence": 29, "generalIntelligence": 33, "superintelligence": 36, "autonomousFactory": 39, "planetaryNetwork": 43, "planetaryComputer": 46, "orbitalComputer": 47, "lunarGrid": 52, "dysonSwarm": 57, "matrioshkaBrain": 62, "interstellarNetwork": 67, "galacticIntelligence": 77, "blackHoleComputer": 85, "realitySimulator": 90, "universeEngine": 95, "digitalSingularity": 105]
    var parts = late[stage].map { "3" + String(repeating: "0", count: $0) } ?? ["dataCenter": "2000000000000", "edgeNetwork": "60000000000000", "computeGrid": "5000000000000000", "quantumComputer": "3000000000000000000", "neuralNetwork": "20000000000000000000000"][stage] ?? "1000"
    // Without rising prices a player owns far more of them.
    if c.ruleVersion > 5 { parts += "0000000" }
    var n = MachineState.Networks(); n.cores = parts; n.memory = parts; n.supplies = i >= 2 ? parts : "0"; n.links = s.has("dataCenter") ? parts : "0"; n.tasks.auto = true
    s.networks = n
    // The first Challenge runs from its stage on.
    if let first = c.challenges.first(where: { s.has($0.from) }) { s.networks!.challenge = .init(item: first.item, goal: first.operations + "000", done: "0") }
    if let mates = c.companions {
        let reached = Set(all.prefix(count).map { "\($0.stage).\($0.number)" })
        s.networks!.companions = mates.kinds.filter { reached.contains($0.from) }.map { .init(item: $0.item, lessons: 0) }; s.networks!.pairs = []; s.networks!.exchange = false
        // The first Challenge was over long before the first of them comes.
        if s.has("artificialIntelligence") { s.networks!.challenge = nil; s.networks!.challengesDone = [c.challenges[0].item]; s.networks!.breakthroughs = [.init(item: c.breakthroughs[0].item, bonuses: c.breakthroughs[0].effects.map(\.bonus))] }
    }
    if c.outposts != nil {
        s.networks!.outposts = []; s.networks!.spareSeconds = 0; s.networks!.leaderChange = false
        // By then the second Challenge is over too, and the third one starts with its stage.
        if s.has("orbitalComputer") {
            s.networks!.challengesDone = c.challenges.prefix(2).map(\.item); s.networks!.breakthroughs = c.breakthroughs.prefix(2).map { .init(item: $0.item, bonuses: $0.effects.map(\.bonus)) }
            s.networks!.challenge = s.has(c.challenges[2].from) ? .init(item: c.challenges[2].item, goal: c.challenges[2].operations + "000", done: "0") : nil
        }
    }
    if c.universes != nil {
        s.networks!.universes = .init()
        // The third one is over by then, and the fourth starts with its stage.
        if s.has("galacticIntelligence") {
            s.networks!.challengesDone = c.challenges.prefix(3).map(\.item); s.networks!.breakthroughs = c.breakthroughs.prefix(3).map { .init(item: $0.item, bonuses: $0.effects.map(\.bonus)) }
            s.networks!.challenge = s.has(c.challenges[3].from) ? .init(item: c.challenges[3].item, goal: c.challenges[3].operations + "000", done: "0") : nil
        }
    }
    if c.ruleVersion > 9 { s.networks!.paidInsights = .init(steps: s.insights, universes: 0) }
    if c.ruleVersion > 10 { s.networks!.daily = .init() }
    if c.ruleVersion > 11 { s.networks!.pass = .init(c.pass!.seasons[0].item, earns: c.ruleVersion > 12) }
    change(&s)
    return s
}
/// Learned skills as networks.1 gives them, in catalog order.
func masters(_ items: String...) -> [MachineState.Learned] { everyNetworkSkill.filter { items.contains($0.item) }.map { .init(item: $0.item, cost: $0.cost, bonuses: $0.effects.map(\.bonus)) } }
let everyLane = ["lanes", "secondJob", "autoJobs"]
/// After a while, with these decisions on the way. Every decision comes after its seconds.
func after(_ s: MachineState, away: Bool = false, _ moves: (Int, TestEngine.Move)...) throws -> MachineState { try after(s, networks, away: away, moves) }
func after(_ s: MachineState, _ c: NetworksCatalog, away: Bool = false, _ moves: (Int, TestEngine.Move)...) throws -> MachineState { try after(s, c, away: away, moves) }
private func after(_ s: MachineState, _ c: NetworksCatalog, away: Bool, _ moves: [(Int, TestEngine.Move)]) throws -> MachineState {
    try NetworksRules.run(moves.map { .init(eventId: UUID().uuidString, deltaSeconds: $0.0, activity: away ? "away" : "active", action: $0.1) }, from: s, catalog: c).0
}
let waiting = TestEngine.Move(kind: "wait", item: nil, quotedCost: nil, ceiling: nil)
func job(_ item: String) -> TestEngine.Move { .init(kind: "startTask", item: item, quotedCost: nil, ceiling: nil) }
func thought(_ item: String) -> TestEngine.Move { .init(kind: "chooseBreakthrough", item: item, quotedCost: nil, ceiling: nil) }

extension Phone {
    /// A phone with an app that knows every rule version, and a synced machine with jobs in this state.
    static func networker(_ state: MachineState, _ catalog: NetworksCatalog = networks) async throws -> (Phone, Game) {
        let p = Phone(); p.offerNetworks(catalog)
        let g = try await p.launch(); await g.idle()
        p.cloud.saves[p.save.id]!.catalog = catalog; p.become(state)
        await p.connect(g)
        try #require(g.screen.state.stateVersion == catalog.ruleVersion, "the app reads a save on the rules with jobs")
        try #require(g.screen.status == .synced)
        p.cloud.forget()
        return (p, g)
    }
    /// The server's active rules are those with jobs, and older saves can move to them.
    func offerNetworks(_ catalog: NetworksCatalog = networks, from: [String] = ["foundation.1", "machines.1", "machines.2", "machines.3"]) {
        ships = [foundation, machines, designs, skills, catalog]
        for c in ships { cloud.catalogs[c.catalogId] = c }
        cloud.bootstrap = ["active": cloud.reference(catalog), "migratesFrom": from]
    }
    /// The machine as another device left it.
    func show(_ state: MachineState, _ g: Game) async { become(state); await connect(g) }
}
extension Game {
    func tile(_ system: HubSystem) throws -> HubTile { try #require(screen.hub.tiles.first { $0.system == system }, "\(system) has a tile") }
    func offer(_ item: String) throws -> JobOffer { try #require(screen.hub.jobs.offers.first { $0.item.rawValue == item }, "\(item) is on offer") }
    func startJob(_ item: String) async throws -> TapOutcome { await tap(.startJob(Item(item), pay: try offer(item).pay)) }
    var jobsTold: [String] { screen.notices.compactMap { if case .jobsFinished(let what) = $0 { what } else { nil } } }
    var challengesTold: [String] { screen.notices.compactMap { if case .challengeFinished(let what) = $0 { what } else { nil } } }
}
extension Digits {
    /// Sums whole numbers in text, for expectations.
    static func sum(_ a: String, _ b: String) -> String {
        let n = max(a.count, b.count) + 1, x = [UInt8](String(repeating: "0", count: n - a.count).utf8) + [UInt8](a.utf8), y = [UInt8](String(repeating: "0", count: n - b.count).utf8) + [UInt8](b.utf8)
        var out = [UInt8](repeating: 48, count: n), carry: UInt8 = 0
        for i in (0..<n).reversed() { let d = x[i] - 48 + y[i] - 48 + carry; out[i] = 48 + d % 10; carry = d / 10 }
        return trim(String(decoding: out, as: UTF8.self))
    }
}

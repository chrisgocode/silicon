import Foundation
@testable import SiliconGame

/// Any published rules. The test engine picks the calculation from the rule version, as the real one does.
protocol Published: Codable, Sendable { var catalogId: String { get }; var minimumBuild: Int { get } }
extension Catalog: Published {}
extension MachinesCatalog: Published {}

/// A slow, simple engine for app tests. It counts one second at a time and is checked against the shared corpus.
/// Amounts are plain integers, so it is only for the small balances these tests use.
struct TestEngine: SimulationEngine {
    struct Refused: Error { let index: Int, reason: String }
    struct Event: Codable, Sendable { var eventId: String, deltaSeconds: Int, activity: String, action: Move }
    struct Move: Codable, Sendable, Equatable { var kind: String, item: String?, quotedCost: String?, ceiling: String?, levels: Int? = nil, order: [String]? = nil, quotedInsights: Int? = nil, skills: [String]? = nil, orders: OrderSettings? = nil, on: Bool? = nil
        /// From rule 5 on levels are text, because they pass what an Int holds.
        var count: String? = nil
        /// From rule 7 on: whom a job trains.
        var companion: String? = nil
        /// From rule 9 on: the pair for a universe, and its number.
        var laws: [String]? = nil, number: Int? = nil
    }
    struct Context: Codable { var mode = "solo", initialTick = 0, targetTick = 0, eventAllowance = 1_000_000 }
    struct Input: Codable { var context = Context(); var catalog: Catalog, state: MachineState?, events: [Event] }
    struct QuoteInput: Codable { var catalog: Catalog, state: MachineState, action: Move }
    struct Effect: Codable { var sourceId: String, kind: String, targetId: String, tick: Int, ordinal: Int, cyclesDelta: String? = nil, level: Int? = nil }
    struct Complete: Codable { var result = "complete"; var state: MachineState, effects: [Effect]; var incomeIntervals = 0 }
    struct Rejected: Codable { var result = "reject"; var index: Int, reason: String }
    struct Rates: Codable { var operationsMilli: String, cyclesMilli: String }
    struct Quote: Codable { var allowed: Bool, reason: String? = nil, price: String? = nil, rates: Rates? = nil, limiting: [String]? = nil }

    func describe() throws -> Data { Data(#"{"abiMajor":1,"engineBuild":"app-tests","features":[],"limits":{"inputBytes":1048576,"outputBytes":1048576},"ruleVersions":[1,2,3,4,5,6,7,8,9],"stateVersions":[1,2,3,4,5]}"#.utf8) }
    private struct Which: Decodable { struct Rules: Decodable { var ruleVersion: Int }; var catalog: Rules }
    private struct Machines: Decodable { var catalog: MachinesCatalog, state: MachineState?, events: [Event]?, action: Move? }
    private struct Failed: Codable { var result = "fault"; var cause: String }
    private static func machines(_ input: Data) throws -> Data {
        let i = try JSONDecoder().decode(Machines.self, from: input)
        do {
            if let action = i.action { return try canonical(MachinesEngine.quote(i.state!, i.catalog, action)) }
            let r = try MachinesEngine.run(i.events!, from: i.state, catalog: i.catalog); return try canonical(Complete(state: r.0, effects: r.1))
        } catch let r as Refused { return try canonical(Rejected(index: r.index, reason: r.reason)) } catch let f as MachinesEngine.Fault { return try canonical(Failed(cause: f.cause)) }
    }
    /// The app writes without spaces, so the number stands right behind its name. Reading the whole catalog for it would take most of the time of a test.
    private static func version(_ input: Data) throws -> Int {
        if let name = input.range(of: Data(#""ruleVersion":"#.utf8)), let n = Int(String(decoding: input[name.upperBound...].prefix { $0 >= 48 && $0 <= 57 }, as: UTF8.self)) { return n }
        return try JSONDecoder().decode(Which.self, from: input).catalog.ruleVersion
    }
    static func run(_ events: [Event], from start: MachineState?, catalog: any Published) throws -> (MachineState, [Effect]) {
        if let n = catalog as? NetworksCatalog { return try NetworksRules.run(events, from: start, catalog: n, effects: Effect.self) }
        if let s = catalog as? SkillsCatalog { return try SkillsRules.run(events, from: start, catalog: s, effects: Effect.self) }
        if let d = catalog as? DesignsCatalog { return try DesignsRules.run(events, from: start, catalog: d) }
        if let m = catalog as? MachinesCatalog { return try MachinesEngine.run(events, from: start, catalog: m) }
        return try run(events, from: start, catalog: catalog as! Catalog)
    }
    func evaluate(_ input: Data) throws -> Data {
        let version = try Self.version(input)
        if version > 4 { return try NetworksRules.engine().evaluate(input) }
        if version > 2 { return try shippedEngine().evaluate(input) }
        if version == 2 { return try Self.machines(input) }
        let i = try JSONDecoder().decode(Input.self, from: input)
        do { let r = try Self.run(i.events, from: i.state, catalog: i.catalog); return try canonical(Complete(state: r.0, effects: r.1)) }
        catch let r as Refused { return try canonical(Rejected(index: r.index, reason: r.reason)) }
    }
    func quote(_ input: Data) throws -> Data {
        let version = try Self.version(input)
        if version > 4 { return try NetworksRules.engine().quote(input) }
        if version > 2 { return try shippedEngine().quote(input) }
        if version == 2 { return try Self.machines(input) }
        let i = try JSONDecoder().decode(QuoteInput.self, from: input), c = i.catalog
        if let reason = Self.refusal(i.state, c, i.action, quoted: false) { return try canonical(Quote(allowed: false, reason: reason)) }
        var after = i.state
        if i.action.kind == "buy" { if i.action.item == "core" { after.cores += 1 } else { after.memory += 1 } }
        if i.action.kind == "overclock" { after.boost = .init(startId: "quote", endTick: after.tick + 1, cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor) }
        if i.action.kind == "startResearch" { after.researchBonusBps += c.research.bonusBps }
        let r = Self.rates(after, c), core = after.cores * c.coreRate, memory = after.memory * c.memoryRate
        return try canonical(Quote(allowed: true, price: String(Self.price(i.state, c, i.action)), rates: .init(operationsMilli: String(r.ops), cyclesMilli: String(r.cycles)), limiting: (core <= memory ? ["core"] : []) + (memory <= core ? ["memory"] : [])))
    }

    static func rates(_ s: MachineState, _ c: Catalog) -> (ops: Int, cycles: Int) {
        let base = min(s.cores * c.coreRate, s.memory * c.memoryRate) * 1000 * (10000 + s.researchBonusBps)
        let boost = s.boost.flatMap { s.tick < $0.endTick ? $0 : nil }
        return (base * (boost?.opsFactor ?? 1) / 10000, base * (boost?.cyclesFactor ?? 1) / 10000)
    }
    static func price(_ s: MachineState, _ c: Catalog, _ m: Move) -> Int {
        switch m.kind {
        case "buy": m.item == "core" ? Int(c.coreBase)! * s.cores * s.cores : Int(c.memoryBase)! * s.memory * s.memory
        case "startResearch": Int(c.research.baseCost)! * (s.researchLevel + 1)
        default: 0
        }
    }
    static func refusal(_ s: MachineState, _ c: Catalog, _ m: Move, quoted: Bool) -> String? {
        if m.kind == "startResearch" || m.kind == "repeatOn", !s.unlocks.contains(where: { $0.feature == c.research.feature }) { return "locked" }
        if m.kind == "buy", (m.item == "core" ? s.cores : s.memory) >= c.maxLevel { return "maxLevel" }
        if m.kind == "startResearch", s.researchLevel + (s.job == nil ? 0 : 1) >= c.research.limit { return "maxLevel" }
        if m.kind == "startResearch", s.job != nil { return "slotBusy" }
        if m.kind == "overclock", s.tick < s.cooldownUntil { return "cooling" }
        guard m.kind == "buy" || m.kind == "startResearch" else { return nil }
        if quoted, m.quotedCost != String(price(s, c, m)) { return "priceChanged" }
        return Int(s.cycles)! < price(s, c, m) ? "insufficientCycles" : nil
    }
    static func run(_ events: [Event], from start: MachineState?, catalog c: Catalog) throws -> (MachineState, [Effect]) {
        var s = start ?? { var s = MachineState(); s.cycles = c.startCycles; return s }(), effects: [Effect] = []
        var cycles = Int(s.cycles)! * 1000 + s.cyclesRemainder, ops = Int(s.operations)! * 1000 + s.opsRemainder
        func store() { s.cycles = String(cycles / 1000); s.cyclesRemainder = cycles % 1000; s.operations = String(ops / 1000); s.opsRemainder = ops % 1000 }
        func emit(_ source: String, _ kind: String, _ target: String, delta: Int? = nil, level: Int? = nil) {
            effects.append(.init(sourceId: source, kind: kind, targetId: target, tick: s.tick, ordinal: effects.count, cyclesDelta: delta.map { "-\($0)" }, level: level))
        }
        let goals = [(c.research.feature, Int(c.research.unlock)!)] + c.milestones.map { ($0.feature, Int($0.operations)!) }
        func milestones() {
            for (feature, need) in goals where ops / 1000 >= need && !s.unlocks.contains(where: { $0.feature == feature }) {
                s.unlocks.append(.init(feature: feature, source: feature, catalogId: c.catalogId, tick: s.tick)); emit(feature, "unlock", feature, level: 1)
            }
        }
        func begin(_ id: String) {
            let level = s.researchLevel + 1, cost = Int(c.research.baseCost)! * level
            cycles -= cost * 1000
            s.job = .init(startId: id, level: level, dueTick: s.tick + c.research.seconds * level, paid: String(cost), bonusBps: c.research.bonusBps)
            emit(id, "jobStarted", c.research.feature, delta: cost, level: level)
        }
        milestones()
        for (index, e) in events.enumerated() {
            for _ in 0..<e.deltaSeconds {
                var paid = true
                if e.activity == "active" { s.away = nil } else {
                    var a = s.away ?? .init(used: 0, allowance: c.awaySeconds)
                    paid = a.used < a.allowance
                    if paid { a.used += 1 }
                    s.away = a
                }
                if paid { let r = rates(s, c); cycles += r.cycles; ops += r.ops }
                s.tick += 1
                if let b = s.boost, b.endTick <= s.tick { emit(b.startId, "boostEnded", "overclock", level: 0); s.boost = nil }
                if let j = s.job, j.dueTick <= s.tick {
                    s.researchLevel = j.level; s.researchBonusBps += j.bonusBps
                    emit(j.startId, "jobFinished", c.research.feature, level: j.level); s.job = nil
                }
                milestones()
                if let ceiling = s.repeatCeiling, s.job == nil, s.researchLevel < c.research.limit {
                    let cost = Int(c.research.baseCost)! * (s.researchLevel + 1)
                    if cost <= Int(ceiling)!, cost * 1000 <= cycles { begin("repeat.\(c.research.feature).\(s.researchLevel + 1)") }
                }
            }
            store()
            let m = e.action
            if m.kind == "wait" { continue }
            if let reason = refusal(s, c, m, quoted: true) { throw Refused(index: index, reason: reason) }
            s.away = nil
            switch m.kind {
            case "buy":
                let cost = price(s, c, m); cycles -= cost * 1000
                if m.item == "core" { s.cores += 1 } else { s.memory += 1 }
                emit(e.eventId, "purchase", m.item!, delta: cost, level: m.item == "core" ? s.cores : s.memory)
            case "overclock":
                s.boost = .init(startId: e.eventId, endTick: s.tick + c.boost.duration, cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor)
                s.cooldownUntil = s.tick + c.boost.cooldown; emit(e.eventId, "boostStarted", "overclock", level: 1)
            case "startResearch": begin(e.eventId)
            case "repeatOn": s.repeatCeiling = m.ceiling
            default: s.repeatCeiling = nil
            }
            store()
        }
        store()
        return (s, effects)
    }
}

extension TestEngine.Move {
    private enum Key: String, CodingKey { case kind, item, quotedCost, ceiling, levels, order, quotedInsights, skills, orders, on, companion, laws, number }
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self), whole = try? c.decodeIfPresent(Int.self, forKey: .levels)
        self.init(kind: try c.decode(String.self, forKey: .kind), item: try c.decodeIfPresent(String.self, forKey: .item), quotedCost: try c.decodeIfPresent(String.self, forKey: .quotedCost), ceiling: try c.decodeIfPresent(String.self, forKey: .ceiling),
            levels: whole, order: try c.decodeIfPresent([String].self, forKey: .order), quotedInsights: try c.decodeIfPresent(Int.self, forKey: .quotedInsights), skills: try c.decodeIfPresent([String].self, forKey: .skills),
            orders: try c.decodeIfPresent(OrderSettings.self, forKey: .orders), on: try c.decodeIfPresent(Bool.self, forKey: .on), count: whole == nil ? try c.decodeIfPresent(String.self, forKey: .levels) : nil, companion: try c.decodeIfPresent(String.self, forKey: .companion),
            laws: try c.decodeIfPresent([String].self, forKey: .laws), number: try c.decodeIfPresent(Int.self, forKey: .number))
    }
    func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(kind, forKey: .kind); try c.encodeIfPresent(item, forKey: .item); try c.encodeIfPresent(quotedCost, forKey: .quotedCost); try c.encodeIfPresent(ceiling, forKey: .ceiling)
        if let count { try c.encode(count, forKey: .levels) } else { try c.encodeIfPresent(levels, forKey: .levels) }
        try c.encodeIfPresent(order, forKey: .order); try c.encodeIfPresent(quotedInsights, forKey: .quotedInsights); try c.encodeIfPresent(skills, forKey: .skills); try c.encodeIfPresent(orders, forKey: .orders); try c.encodeIfPresent(on, forKey: .on); try c.encodeIfPresent(companion, forKey: .companion)
        try c.encodeIfPresent(laws, forKey: .laws); try c.encodeIfPresent(number, forKey: .number)
    }
}

/// RFC 8785 for the ASCII keys and whole numbers used here.
func canonical(_ value: some Encodable) throws -> Data {
    let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try e.encode(value)
}
let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
struct CorpusCase: Codable, Sendable { var name: String, call: String, input: String, output: String }
let corpus: [CorpusCase] = try! JSONDecoder().decode([CorpusCase].self, from: Data(contentsOf: repository.appendingPathComponent("engine/corpus/foundation-1.json")))
/// The foundation rules every implementation shares, taken from the corpus and not typed again.
let foundation: Catalog = try! JSONDecoder().decode(TestEngine.Input.self, from: Data(corpus[0].input.utf8)).catalog

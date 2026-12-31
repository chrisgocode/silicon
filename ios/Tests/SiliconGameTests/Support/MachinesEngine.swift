import Foundation
@testable import SiliconGame

/// The rules of the Machines era for app tests, one second at a time. The shared corpus checks it.
/// `Decimal` is exact up to 38 digits, which is enough for every stage these tests reach.
enum MachinesEngine {
    typealias State = MachineState
    typealias Event = TestEngine.Event
    typealias Move = TestEngine.Move
    struct Fault: Error { let cause: String }
    struct Share: Codable { var item: String, bps: Int }
    struct Output: Codable { var rates: TestEngine.Rates, shares: [Share] }
    struct Quote: Codable { var allowed: Bool, reason: String? = nil, price: String? = nil, present: Output? = nil, most: Int? = nil, rates: TestEngine.Rates? = nil, shares: [Share]? = nil }

    static func number(_ s: String) -> Decimal { Decimal(string: s, locale: Locale(identifier: "en_US_POSIX"))! }
    static func text(_ d: Decimal) -> String { NSDecimalNumber(decimal: d).stringValue }
    static func whole(_ d: Decimal) -> Decimal { var from = d, to = Decimal(); NSDecimalRound(&to, &from, 0, .down); return to }
    static func power(_ base: Int, _ n: Int) -> Decimal { (0..<n).reduce(1) { p, _ in p * Decimal(base) } }

    static func has(_ s: State, _ stage: String?) -> Bool { stage == nil || s.unlocks.contains { $0.feature == stage } }
    static func owned(_ s: State, _ item: String) -> Int {
        switch item { case "core": s.cores; case "memory": s.memory; case "supply": s.supplies; case "cooler": s.coolers; default: s.upgrades.first { $0.item == item }?.level ?? 0 }
    }
    static func points(_ s: State, _ c: MachinesCatalog, _ raises: String) -> Int { c.upgrades.filter { $0.raises == raises }.reduce(0) { n, u in n + (s.upgrades.first { $0.item == u.item }?.bonus ?? 0) } }
    static func studied(_ s: State, _ c: MachinesCatalog, _ raises: String) -> Int { c.research.filter { $0.raises == raises }.reduce(0) { n, p in n + (s.research.first { $0.feature == p.feature }?.bonusBps ?? 0) } }
    static func one(_ s: State, _ c: MachinesCatalog, _ item: String) -> Decimal {
        Decimal(c.parts.first { $0.item == item }!.rate) * Decimal(10_000 + points(s, c, item)) * Decimal(item == "supply" ? 10_000 + studied(s, c, "efficiency") : 10_000)
    }
    static func contribution(_ s: State, _ c: MachinesCatalog, _ item: String) -> Decimal { Decimal(owned(s, item)) * one(s, c, item) }
    static func output(_ s: State, _ c: MachinesCatalog) -> Output {
        let items = c.parts.filter { has(s, $0.from) }.map(\.item), base = items.reduce(Decimal(0)) { $0 + contribution(s, c, $1) }, boost = s.boost.flatMap { s.tick < $0.endTick ? $0 : nil }
        let machine = base * 1000 * Decimal(10_000 + studied(s, c, "production")) * number(s.speed)
        let milli = { (p: Int, factor: Int) in text(whole(machine * Decimal(10_000 + p) * Decimal(factor) / Decimal(sign: .plus, exponent: 16, significand: 1))) }
        let shares = items.map { Share(item: $0, bps: NSDecimalNumber(decimal: whole(contribution(s, c, $0) * 10_000 / base)).intValue) }
        return Output(rates: .init(operationsMilli: milli(points(s, c, "operations"), boost?.opsFactor ?? 1), cyclesMilli: milli(points(s, c, "cycles"), boost?.cyclesFactor ?? 1)), shares: shares)
    }
    /// The stage that opens an item, its last level and what level `n` costs.
    static func offer(_ s: State, _ c: MachinesCatalog, _ item: String) -> (from: String?, limit: Int, cost: (Int) -> Decimal)? {
        let level = number(s.priceLevel)
        if let p = c.parts.first(where: { $0.item == item }) { return (p.from, p.limit, { number(p.baseCost) * power($0 - 1, 2) * level }) }
        if item == "cooler" { return (c.cooler.from, c.cooler.limit, { number(c.cooler.baseCost) * power($0, 2) * level }) }
        return c.upgrades.first { $0.item == item }.map { u in (u.from, u.limit, { number(u.baseCost) * power($0, u.costPower) * level }) }
    }
    static func project(_ s: State, _ c: MachinesCatalog, _ feature: String) -> (p: MachinesCatalog.Project, level: Int, cost: Decimal) {
        let p = c.research.first { $0.feature == feature }!, level = (s.research.first { $0.feature == feature }?.level ?? 0) + 1
        return (p, level, number(p.baseCost) * power(level, p.costPower) * number(s.priceLevel))
    }
    static func price(_ s: State, _ c: MachinesCatalog, _ m: Move) -> Decimal {
        if m.kind == "startResearch" { return project(s, c, m.item!).cost }
        guard m.kind == "buy" else { return 0 }
        let o = offer(s, c, m.item!)!, have = owned(s, m.item!)
        return (1...m.levels!).reduce(0) { $0 + o.cost(have + $1) }
    }
    static func check(_ c: MachinesCatalog, _ m: Move) throws {
        let known = { (f: String?) in c.research.contains { $0.feature == f } }
        let fine = switch m.kind {
        case "wait", "overclock", "planOff": true
        case "buy": (m.item == "cooler" || c.parts.contains { $0.item == m.item } || c.upgrades.contains { $0.item == m.item }) && (1...1000).contains(m.levels ?? 0)
        case "startResearch": known(m.item)
        case "planOn": m.order.map { !$0.isEmpty && Set($0).count == $0.count && $0.allSatisfy(known) } ?? false
        default: false
        }
        if !fine { throw Fault(cause: "malformed") }
    }
    static func refusal(_ s: State, _ c: MachinesCatalog, _ m: Move, quoted: Bool) -> String? {
        switch m.kind {
        case "planOff": return nil
        case "planOn": return has(s, c.planFrom) || m.order!.count == 1 && has(s, project(s, c, m.order![0]).p.from) ? nil : "locked"
        case "overclock": return s.tick < s.cooldownUntil ? "cooling" : nil
        case "buy":
            let o = offer(s, c, m.item!)!
            if !has(s, o.from) { return "locked" }
            if owned(s, m.item!) + m.levels! > o.limit { return "maxLevel" }
        default:
            let (p, level, _) = project(s, c, m.item!)
            if !has(s, p.from) { return "locked" }
            if level + (s.job?.feature == m.item ? 1 : 0) > p.limit { return "maxLevel" }
            if s.job != nil { return "slotBusy" }
        }
        let cost = price(s, c, m)
        if quoted, number(m.quotedCost!) != cost { return "priceChanged" }
        return number(s.cycles) < cost ? "insufficientCycles" : nil
    }
    private static func own(_ s: inout State, _ c: MachinesCatalog, _ item: String, _ levels: Int) {
        switch item {
        case "core": s.cores += levels
        case "memory": s.memory += levels
        case "supply": s.supplies += levels
        case "cooler": s.coolers += levels
        default:
            let u = c.upgrades.first { $0.item == item }!, old = s.upgrades.first { $0.item == item }, order = c.upgrades.map(\.item)
            s.upgrades = (s.upgrades.filter { $0.item != item } + [.init(item: item, level: (old?.level ?? 0) + levels, bonus: (old?.bonus ?? 0) + levels * u.bonus)]).sorted { order.firstIndex(of: $0.item)! < order.firstIndex(of: $1.item)! }
        }
    }
    private static func learn(_ s: inout State, _ c: MachinesCatalog, _ feature: String, _ level: Int, _ bonus: Int) {
        let order = c.research.map(\.feature), before = s.research.first { $0.feature == feature }?.bonusBps ?? 0
        s.research = (s.research.filter { $0.feature != feature } + [.init(feature: feature, level: level, bonusBps: before + bonus)]).sorted { order.firstIndex(of: $0.feature)! < order.firstIndex(of: $1.feature)! }
    }

    static func run(_ events: [Event], from start: State?, catalog c: MachinesCatalog) throws -> (State, [TestEngine.Effect]) {
        var s = start ?? { var s = State(); s.stateVersion = 2; s.cycles = c.startCycles; return s }(), effects: [TestEngine.Effect] = []
        for e in events { try check(c, e.action) }
        func emit(_ source: String, _ kind: String, _ target: String, delta: Decimal? = nil, level: Int) {
            effects.append(.init(sourceId: source, kind: kind, targetId: target, tick: s.tick, ordinal: effects.count, cyclesDelta: delta.map { "-\(text($0))" }, level: level))
        }
        func split(_ milli: Decimal) -> (String, Int) { let n = whole(milli / 1000); return (text(n), NSDecimalNumber(decimal: milli - n * 1000).intValue) }
        func arrive(_ stage: MachinesCatalog.Stage, known: Bool) {
            if !known { s.unlocks.append(.init(feature: stage.feature, source: stage.feature, catalogId: c.catalogId, tick: s.tick)) }
            emit(stage.feature, known ? "advance" : "unlock", stage.feature, level: 1)
            let prices = Decimal(stage.prices)
            s.speed = text(number(s.speed) * Decimal(stage.speed)); s.priceLevel = text(number(s.priceLevel) * prices)
            (s.cycles, s.cyclesRemainder) = split((number(s.cycles) * 1000 + Decimal(s.cyclesRemainder)) * prices)
            if let p = s.plan { s.plan!.ceiling = Digits.times(p.ceiling, Int(text(prices))!) }
            guard c.parts.first(where: { $0.item == "supply" })!.from == stage.feature else { return }
            if s.cores > s.supplies { s.supplies = s.cores; emit(stage.feature, "grant", "supply", level: s.supplies) }
        }
        func reach() { for stage in c.stages where !has(s, stage.feature) && number(s.operations) >= number(stage.operations) { arrive(stage, known: false) } }
        func begin(_ feature: String, _ id: String) {
            let (p, level, cost) = project(s, c, feature)
            s.cycles = text(number(s.cycles) - cost)
            s.job = .init(startId: id, feature: feature, level: level, dueTick: s.tick + p.seconds * level, paid: text(cost), bonusBps: p.bonusBps)
            emit(id, "jobStarted", feature, delta: cost, level: level)
        }
        func second(away: Bool) {
            var paid = true
            if !away { s.away = nil } else {
                var a = s.away ?? .init(used: 0, allowance: c.awaySeconds + s.coolers * c.cooler.seconds)
                paid = a.used < a.allowance
                if paid { a.used += 1 }
                s.away = a
            }
            if paid {
                let r = output(s, c).rates
                (s.operations, s.opsRemainder) = split(number(s.operations) * 1000 + Decimal(s.opsRemainder) + number(r.operationsMilli))
                (s.cycles, s.cyclesRemainder) = split(number(s.cycles) * 1000 + Decimal(s.cyclesRemainder) + number(r.cyclesMilli))
            }
            s.tick += 1
            if let b = s.boost, b.endTick <= s.tick { emit(b.startId, "boostEnded", "overclock", level: 0); s.boost = nil }
            if let j = s.job, j.dueTick <= s.tick { learn(&s, c, j.feature!, j.level, j.bonusBps); emit(j.startId, "jobFinished", j.feature!, level: j.level); s.job = nil }
            reach()
            guard let plan = s.plan, s.job == nil else { return }
            let next = plan.order.map { project(s, c, $0) }.first { has(s, $0.p.from) && $0.level <= $0.p.limit && Digits.atLeast(plan.ceiling, text($0.cost)) }
            if let next, next.cost <= number(s.cycles) { begin(next.p.feature, "repeat.\(next.p.feature).\(next.level)") }
        }
        if s.stateVersion == 1 {
            s.stateVersion = 2; s.job?.feature = "parallelism"; s.repeatCeiling = nil
            if s.researchLevel > 0 { s.research = [.init(feature: "parallelism", level: s.researchLevel, bonusBps: s.researchBonusBps)] }
            s.researchLevel = 0; s.researchBonusBps = 0
            for stage in c.stages where has(s, stage.feature) { arrive(stage, known: true) }
        }
        reach()
        for (index, e) in events.enumerated() {
            for _ in 0..<e.deltaSeconds { second(away: e.activity == "away") }
            let m = e.action
            if m.kind == "wait" { continue }
            if let reason = refusal(s, c, m, quoted: true) { throw TestEngine.Refused(index: index, reason: reason) }
            s.away = nil
            switch m.kind {
            case "buy":
                let cost = price(s, c, m)
                s.cycles = text(number(s.cycles) - cost); own(&s, c, m.item!, m.levels!)
                if let u = c.upgrades.first(where: { $0.item == m.item && $0.raises == "overclock" }) { s.boost?.endTick += m.levels! * u.bonus }
                emit(e.eventId, "purchase", m.item!, delta: cost, level: owned(s, m.item!))
            case "overclock":
                s.boost = .init(startId: e.eventId, endTick: max(s.tick + c.boost.duration + points(s, c, "overclock"), s.boost?.endTick ?? 0), cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor)
                s.cooldownUntil = s.tick + c.boost.cooldown; emit(e.eventId, "boostStarted", "overclock", level: 1)
            case "startResearch": begin(m.item!, e.eventId)
            case "planOn": s.plan = .init(order: m.order!, ceiling: m.ceiling!)
            default: s.plan = nil
            }
        }
        return (s, effects)
    }
    static func quote(_ s: State, _ c: MachinesCatalog, _ m: Move) throws -> Quote {
        try check(c, m)
        if let reason = refusal(s, c, m, quoted: false) { return Quote(allowed: false, reason: reason) }
        var after = s, most: Int?
        if m.kind == "overclock" { after.boost = .init(startId: "quote", endTick: s.tick + 1, cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor) }
        if m.kind == "startResearch" { let (p, level, _) = project(s, c, m.item!); learn(&after, c, p.feature, level, p.bonusBps) }
        if m.kind == "buy" {
            own(&after, c, m.item!, m.levels!)
            let o = offer(s, c, m.item!)!, have = owned(s, m.item!); var n = 0, left = number(s.cycles)
            while n < 1000, have + n < o.limit, o.cost(have + n + 1) <= left { left -= o.cost(have + n + 1); n += 1 }
            most = n
        }
        let r = output(after, c)
        return Quote(allowed: true, price: text(price(s, c, m)), present: output(s, c), most: most, rates: r.rates, shares: r.shares)
    }
}

let machineCorpus: [CorpusCase] = try! JSONDecoder().decode([CorpusCase].self, from: Data(contentsOf: repository.appendingPathComponent("engine/corpus/machines-1.json")))
/// The rules of the Machines era, taken from the shared corpus.
let machines: MachinesCatalog = { struct Input: Decodable { var catalog: MachinesCatalog }; return try! JSONDecoder().decode(Input.self, from: Data(machineCorpus[0].input.utf8)).catalog }()
/// A machine that has reached every stage up to the named one, with speed and price level to match.
func at(_ stage: String?, _ change: (inout MachineState) -> Void = { _ in }) -> MachineState {
    let passed = stage.map { name in Array(machines.stages.prefix { $0.feature != name }) + [machines.stages.first { $0.feature == name }!] } ?? []
    var s = MachineState(); s.stateVersion = 2; s.cycles = "0"; s.operations = passed.last?.operations ?? "0"
    s.speed = MachinesEngine.text(passed.reduce(1) { $0 * Decimal($1.speed) }); s.priceLevel = MachinesEngine.text(passed.reduce(1) { $0 * Decimal($1.prices) })
    s.supplies = passed.contains { $0.feature == "adder" } ? 1 : 0
    s.unlocks = passed.map { .init(feature: $0.feature, source: $0.feature, catalogId: "machines.1", tick: 0) }
    change(&s)
    return s
}

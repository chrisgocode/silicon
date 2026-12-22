import Foundation

// The main screen under rule version 2.
extension PartGroup {
    var items: [Item] { switch self { case .compute: [.core, .clock, .vector]; case .memory: [.memory, .bandwidth, .cache]; case .power: [.supply, .regulator, .cooler, .capacitor] } }
    var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}
extension Panel {
    // @spec CLI-UI-015, CLI-UI-017, CLI-UI-018, CLI-UI-019, CLI-UI-021, CLI-UI-033, CLI-UI-034, CLI-UI-035, CLI-UI-036, CLI-UI-037, CLI-UI-047
    init(_ s: MachineState, _ c: MachinesCatalog, _ rules: Rules, _ status: SaveStatus, _ batch: Batch) throws {
        let now = try rules.present(s), power = s.has(c.opening(.supply)), batches: [Batch] = power ? Batch.allCases : [], batch = power ? batch : .one
        let boostSeconds = c.upgrades.filter { $0.raises == "overclock" }.compactMap { Item(rawValue: $0.item) }.reduce(c.boost.duration) { $0 + s.bonus($1) }
        self.init(s, rules, status, rate: now.rates.operationsMilli, limits: now.limiting, circuit: Self.circuit(s, c), boost: (c.boost, boostSeconds), finished: "Every stage is reached")
        self.batches = batches

        /// The row for one item, and whether one level of it can be paid now.
        func row(_ item: Item) throws -> (Upgrade, Bool) {
            let level = s.level(item), left = c.limit(item) - level, one = try rules.quote(s, Move(kind: "buy", item: item.rawValue, levels: 1))
            guard left > 0 else { return (Upgrade(item, s, one, now: now.rates, now.limiting), false) }
            let levels = switch batch { case .one: 1; case .ten: min(10, left); case .hundred: min(100, left); case .max: max(1, one.most ?? 0) }
            let q = try levels == 1 && one.price != nil ? one : rules.offer(s, Move(kind: "buy", item: item.rawValue, levels: levels)), upgrade = c.upgrades.first { $0.item == item.rawValue }
            let gain: Gain? = item == .cooler ? .away(added: levels * c.cooler.seconds, total: c.awaySeconds + (level + levels) * c.cooler.seconds) : upgrade?.raises == "overclock" ? .overclock(added: levels * upgrade!.bonus, total: boostSeconds + levels * upgrade!.bonus) : nil
            return (Upgrade(item, s, q, levels: levels, sayLevels: batch != .one, now: now.rates, now.limiting, cycles: upgrade?.raises == "cycles", gain: gain), one.price != nil)
        }
        // There is nothing to divide until the first upgrade opens.
        if c.upgrades.contains(where: { s.has($0.from) }) {
            sections = try PartGroup.allCases.compactMap { group in
                let rows = try group.items.filter { s.has(c.opening($0)) }.map(row), limits = now.limiting.contains(group.items[0]), affordable = rows.contains { $0.1 }
                return rows.isEmpty ? nil : SectionPanel(section: group, limits: limits, affordable: affordable, rows: rows.map(\.0), spoken: "\(group.name)." + (limits ? " This is the limit." : "") + (affordable ? " You can afford something here." : ""))
            }
        } else { upgrades = try [Item.core, .memory].map { try row($0).0 } }

        projects = try c.research.filter { s.has($0.from) }.map { try Research($0, s, rules) }
        if !projects.isEmpty { plan = PlanPanel(s, c, projects) }
    }
    /// How much each part can carry, compared with the widest one. Only for drawing.
    private static func circuit(_ s: MachineState, _ c: MachinesCatalog) -> [CircuitLine] {
        let points = { (what: String) in c.upgrades.filter { $0.raises == what }.compactMap { Item(rawValue: $0.item) }.reduce(10_000) { $0 + s.bonus($1) } }
        let efficiency = c.research.filter { $0.raises == "efficiency" }.reduce(10_000) { sum, p in sum + (s.research.first { $0.feature == p.feature }?.bonusBps ?? 0) }
        let all = c.parts.filter { s.has($0.from) }.compactMap { p in Item(rawValue: p.item).map { ($0, Double(s.level($0) * p.rate) * Double(points(p.item)) * ($0 == .supply ? Double(efficiency) / 10_000 : 1)) } }
        let most = all.map(\.1).max() ?? 1
        return all.map { CircuitLine(item: $0.0, width: $0.1 / most) }
    }
}
extension MachinesCatalog {
    func limit(_ item: Item) -> Int { item == .cooler ? cooler.limit : parts.first { $0.item == item.rawValue }?.limit ?? upgrades.first { $0.item == item.rawValue }?.limit ?? 0 }
}
extension Research {
    // @spec CLI-UI-022
    init(_ p: MachinesCatalog.Project, _ s: MachineState, _ rules: Rules) throws {
        let mine = s.job?.feature == p.feature, move = Move(kind: "startResearch", item: p.feature), level = s.studied(p.feature), reached = mine ? s.job!.level : level
        var idle = s; idle.job = nil // While one level runs the engine refuses another, so ask for the price without it.
        if mine { idle.research = s.research.filter { $0.feature != p.feature } + [.init(feature: p.feature, level: reached, bonusBps: 0)] }
        let price = try rules.offer(idle, move).price
        self.init(name: Words.name(p.feature), level: level, price: price.map { Amount($0) }, running: mine ? s.job!.dueTick - s.tick : nil, bonus: "+\(Words.percent(p.bonusBps)) \(p.raises == "efficiency" ? "power" : "production")",
            available: s.job == nil && price.map { Digits.atLeast(s.cycles, $0) } ?? false, repeating: nil, feature: p.feature, seconds: p.seconds * (reached + 1), busy: s.job != nil && !mine)
    }
    /// The level that a start would reach.
    var nextLevel: Int { level + (running == nil ? 1 : 2) }
}
extension PlanPanel {
    // @spec CLI-UI-023, CLI-UI-026, CLI-UI-027, CLI-UI-044
    init(_ s: MachineState, _ c: MachinesCatalog, _ open: [Research]) {
        let several = s.has(c.planFrom)
        guard let plan = s.plan else { self.init(order: [], ceiling: nil, several: several, text: "Automatic research is off. You start every level yourself.", next: nil, missing: []); return }
        let listed = plan.order.compactMap { name in open.first { $0.feature == name } }, unfinished = listed.filter { $0.price != nil }
        let next = unfinished.first { Digits.atLeast(plan.ceiling, $0.price!.exact) }, ceiling = Amount(plan.ceiling)
        let text = if let next { "Next: \(next.name), level \(next.nextLevel) for \(next.price!.short) Cycles" + (s.job != nil ? ", after the running level" : next.available ? "" : ", once you have them") }
            else if !unfinished.isEmpty { "Nothing starts. Every next level costs more than your highest price of \(ceiling.short) Cycles." }
            else if listed.isEmpty { "Nothing starts until a project in the plan opens." }
            else { "Nothing is left to start. Every open project in the plan is at its highest level." }
        self.init(order: plan.order, ceiling: ceiling, several: several, text: text, next: next?.feature, missing: open.map(\.feature).filter { !plan.order.contains($0) })
    }
}
extension PlanDraft {
    // @spec CLI-UI-023, CLI-UI-024
    public mutating func add(_ project: String) { if !order.contains(project) { order.append(project) } }
    public mutating func remove(_ project: String) { order.removeAll { $0 == project } }
    public mutating func moveUp(_ project: String) { if let i = order.firstIndex(of: project), i > 0 { order.swapAt(i, i - 1) } }
    public mutating func moveDown(_ project: String) { if let i = order.firstIndex(of: project), i < order.count - 1 { order.swapAt(i, i + 1) } }
    /// The whole plan as one decision.
    // @spec CLI-UI-025
    public var tap: Tap { order.isEmpty ? .stopPlan : .plan(order: order, ceiling: ceiling) }
}

extension Card {
    /// `s` is on the rules in `c`. `before` and `after` are rates in thousandths and only belong to a change of rules.
    // @spec CLI-UI-028, CLI-UI-031, CLI-UI-032
    init(_ told: Record.Told, _ c: MachinesCatalog) {
        let stages = c.stages.filter { told.stages.contains($0.feature) }.map { stage in
            Stage(feature: stage.feature, name: Words.name(stage.feature), speed: stage.speed, opens: Item.allCases.filter { c.opening($0) == stage.feature }.map { Words.several($0.rawValue) }
                + c.research.filter { $0.from == stage.feature }.map { "\(Words.name($0.feature)) research" } + (c.planFrom == stage.feature ? ["Research plans with several projects"] : []))
        }
        let each = stages.map { "\($0.name) reached." + ($0.speed > 1 ? " Production is \($0.speed) times faster." : "") + ($0.opens.isEmpty ? "" : " It opens \(Words.list($0.opens)).") }
        let grew = "Prices and saved Cycles grew together, so your Cycles buy as much as before."
        if let before = told.before, let after = told.after {
            let from = Amount(milli: before), to = Amount(milli: after), again = told.plan ? " Automatic research was turned off, because prices changed. Set it again if you want it." : ""
            let text = { (a: String, b: String) in "Production went from \(a) to \(b) Operations per second. \(stages.isEmpty ? "" : grew + " ")Nothing was taken away.\(again)" }
            self.init(kind: .newRules, stages: stages, before: from, after: to, text: text(from.short, to.short), spoken: (["Your machine has new rules.", text(from.spoken, to.spoken)] + each).joined(separator: " "))
        } else { self.init(kind: .stages, stages: stages, before: nil, after: nil, text: grew, spoken: (each + [grew]).joined(separator: " ")) }
    }
}

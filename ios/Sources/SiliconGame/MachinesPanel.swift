import Foundation

// The main screen under rule version 2.
extension PartGroup {
    var items: [Item] { switch self { case .compute: [.core, .clock, .vector]; case .memory: [.memory, .bandwidth, .cache]; case .power: [.supply, .regulator, .cooler, .capacitor]; case .network: [.link]; case .designs: [] } }
    var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}
extension Panel {
    // @spec CLI-UI-015, CLI-UI-017, CLI-UI-018, CLI-UI-019, CLI-UI-021, CLI-UI-033, CLI-UI-034, CLI-UI-035, CLI-UI-036, CLI-UI-037, CLI-UI-047, CLI-UI-048, CLI-UI-050
    init(_ s: MachineState, _ c: MachinesCatalog, _ rules: Rules, _ status: SaveStatus, _ batch: Batch) throws {
        let now = try rules.present(s).output, power = s.has(c.opening(.supply)), batches: [Batch] = power ? Batch.fixed : [], batch = power ? batch : .one
        let boostSeconds = c.upgrades.filter { $0.raises == "overclock" }.map { Item($0.item) }.reduce(c.boost.duration) { $0 + s.bonus($1) }
        self.init(s, rules, status, rate: now.rates.operationsMilli, limits: nil, circuit: now.shares.map { CircuitLine(item: $0.item, width: Double($0.bps) / 10_000) }, overclock: Overclock(s, c.boost, boostSeconds), finished: "Every stage is reached")
        self.batches = batches
        spoken["circuit"] = Words.circuit(now.shares)
        let percent = { (item: Item) in (now.shares.first { $0.item == item }?.bps ?? 0) / 100 }

        /// The row for one item, and whether one level of it can be paid now.
        func row(_ item: Item) throws -> (Upgrade, Bool) {
            let level = s.level(item), left = c.limit(item) - level, one = try rules.quote(s, Move(kind: "buy", item: item.rawValue, levels: rules.levels(1)))
            guard left > 0 else { return (Upgrade(item, s, one, now: now.rates), false) }
            let levels = switch batch { case .one, .next: 1; case .ten: min(10, left); case .hundred: min(100, left); case .max: max(1, Digits.whole(one.most ?? "0")) }
            let q = try levels == 1 && one.price != nil ? one : rules.offer(s, Move(kind: "buy", item: item.rawValue, levels: rules.levels(levels))), upgrade = c.upgrades.first { $0.item == item.rawValue }
            let gain: Gain? = item == .cooler ? .away(added: levels * c.cooler.seconds, total: c.awaySeconds + (level + levels) * c.cooler.seconds) : upgrade?.raises == "overclock" ? .overclock(added: levels * upgrade!.bonus, total: boostSeconds + levels * upgrade!.bonus) : nil
            return (Upgrade(item, s, q, levels: levels, sayLevels: batch != .one, now: now.rates, cycles: upgrade?.raises == "cycles", gain: gain), one.price != nil)
        }
        // There is nothing to divide until the first upgrade opens.
        if c.upgrades.contains(where: { s.has($0.from) }) {
            sections = try PartGroup.allCases.filter { $0 != .designs && $0 != .network }.compactMap { group in
                let rows = try group.items.filter { s.has(c.opening($0)) }.map(row), share = percent(group.items[0]), affordable = rows.contains { $0.1 }
                return rows.isEmpty ? nil : SectionPanel(section: group, share: share, affordable: affordable, rows: rows.map(\.0))
            }
        } else { upgrades = try [Item.core, .memory].map { try row($0).0 } }

        projects = try c.research.filter { s.has($0.from) }.map { try Research($0, s, rules) }
        if !projects.isEmpty { plan = PlanPanel(s, planFrom: c.planFrom, projects, full: s.job != nil) }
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
            available: s.job == nil && price.map { Digits.atLeast(s.cycles, $0) } ?? false, repeating: nil, feature: p.feature, seconds: p.seconds * (reached + 1), busy: s.job != nil && !mine, ahead: mine ? 1 : 0)
    }
    /// The level that a start would reach.
    var nextLevel: Int { level + ahead + 1 }
}
extension PlanPanel {
    // @spec CLI-UI-023, CLI-UI-026, CLI-UI-027, CLI-UI-044, CLI-LAB-015
    /// `full` says that no other project can start now.
    init(_ s: MachineState, planFrom: String, _ open: [Research], full: Bool) {
        let several = s.has(planFrom)
        guard let plan = s.plan else { self.init(order: [], several: several, text: "Automatic research is off. You start every level yourself.", next: nil, missing: []); return }
        let listed = plan.order.compactMap { name in open.first { $0.feature == name } }, unfinished = listed.filter { $0.price != nil }
        let next = unfinished.first { Digits.atLeast(plan.ceiling, $0.price!.exact) }
        let text = if let next { "Next: \(next.name), level \(next.nextLevel) for \(next.price!.short) Cycles" + (full ? ", after the running level" : next.available ? "" : ", once you have them") }
            else if !unfinished.isEmpty { "Nothing starts. An old price limit stops it. Save the plan again." }
            else if listed.isEmpty { "Nothing starts until a project in the plan opens." }
            else { "Nothing is left to start. Every open project in the plan is at its highest level." }
        self.init(order: plan.order, several: several, text: text, next: next?.feature, missing: open.map(\.feature).filter { !plan.order.contains($0) })
    }
}
extension PlanDraft {
    /// Where the editor starts: at the plan that is set, or else at everything that a plan can hold now.
    // @spec CLI-UI-044, CLI-LAB-013
    init(_ plan: PlanPanel?, _ projects: [Research]) {
        let open = projects.compactMap { p in p.price.map { (feature: p.feature, price: $0.exact) } }, cheapest = open.min { !Digits.atLeast($0.price, $1.price) }
        self.init(order: plan?.order.isEmpty == false ? plan!.order : plan?.several == false ? cheapest.map { [$0.feature] } ?? [] : open.map(\.feature))
    }
    /// The only project of a plan that can hold one.
    // @spec CLI-LAB-013
    mutating func choose(_ project: String) { order = [project] }
    // @spec CLI-UI-023, CLI-UI-024
    public mutating func add(_ project: String) { if !order.contains(project) { order.append(project) } }
    public mutating func remove(_ project: String) { order.removeAll { $0 == project } }
    public mutating func moveUp(_ project: String) { if let i = order.firstIndex(of: project), i > 0 { order.swapAt(i, i - 1) } }
    public mutating func moveDown(_ project: String) { if let i = order.firstIndex(of: project), i < order.count - 1 { order.swapAt(i, i + 1) } }
    /// The whole plan as one decision.
    // @spec CLI-UI-025
    public var tap: Tap { order.isEmpty ? .stopPlan : .plan(order: order) }
}

extension Rulebook {
    /// What reaching a stage makes available.
    // @spec CLI-UI-028, CLI-UI-073, CLI-LAB-016
    func opens(_ stage: String) -> [String] {
        let first = stages.first?.feature, several = { (plan: String) in plan == stage && plan != first ? ["Research plans with several projects"] : [] }
        switch self {
        case .foundation: return []
        case .machines(let c): return Item.fixed.filter { c.opening($0) == stage }.map { Words.several($0.rawValue) } + c.research.filter { $0.from == stage }.map { "\(Words.name($0.feature)) research" } + several(c.planFrom)
        case .designs, .skills, .networks:
            let c = goods!
            return c.parts.filter { $0.from == stage }.map { Words.several($0.item) } + c.upgrades.filter { $0.from == stage }.map(\.name) + c.research.filter { $0.from == stage }.map { "\($0.name) research" } + several(c.planFrom) + (c.designs.contains { $0.from == stage } ? ["new designs"] : [])
        }
    }
}
extension Card {
    /// `s` is on the rules in `c`. `before` and `after` are rates in thousandths and only belong to a change of rules.
    // @spec CLI-UI-028, CLI-UI-031, CLI-UI-032, CLI-UI-069, CLI-UI-070, CLI-UI-073, CLI-UI-100, CLI-UI-104, CLI-UI-105, CLI-UI-125, CLI-UI-131, CLI-UI-132, CLI-UI-134, CLI-UI-135, CAT-MIG-025
    init(_ told: Record.Told, _ c: Rulebook, away limit: Int?) {
        let stages = c.stages.filter { told.stages.contains($0.feature) }.map { Stage(feature: $0.feature, name: Words.name($0.feature), speed: $0.speed, opens: c.opens($0.feature)) }
        let each = stages.map { "\($0.name) reached." + ($0.speed > 1 ? " Production is \($0.speed) times faster." : "") + ($0.opens.isEmpty ? "" : " It opens \(Words.list($0.opens)).") }
        let new = c.networks.map { News(told, $0, limit) }
        let grew = c.risingPrices ? "Prices and saved Cycles grew together, so your Cycles buy as much as before." : "Prices stay the same."
        if let before = told.before, let after = told.after {
            let from = Amount(milli: before), to = Amount(milli: after), skill = c.growth?.plans?.name
            let again = told.plan ? " Automatic research was turned off, because prices changed. " + (skill.map { "It now needs the skill \($0)." } ?? "Set it again if you want it.") : ""
            let news = c.ruleVersion > 2 && told.from ?? 0 < 3 ? " Every part now doubles when you own certain numbers of it, and there are designs to build." : ""
            let further = c.stages.first { $0.feature == told.further }.map { " \(Words.name($0.feature)) now needs \(Amount($0.operations).short) Operations." } ?? ""
            let larger = told.factor.map { " Your Operations, Cycles, production and prices are \(Words.grouped(String($0))) times larger than before, because later goals are higher now." + (told.from == 3 ? " Your progress to the next stage stayed the same." : "") } ?? ""
            let tree = c.ruleVersion < 4 ? "" : told.insights.map { " You received \(Words.insights($0)) to spend in the new skill tree." } ?? " There is also a skill tree. Further steps will bring the first Insights for it."
            let text = if let new { { (a: String, b: String) in new.move(from: a, to: b, stages.map(\.name), told, grew, larger, further, (told.from ?? 0) < 4 ? tree : "") } } else { { (a: String, b: String) in "Production went from \(a) to \(b) Operations per second. \(stages.isEmpty ? "" : grew + " ")Nothing \(told.plan && skill != nil ? "else " : "")was taken away.\(larger)\(news)\(tree)\(further)\(again)" } }
            self.init(kind: .newRules, stages: stages, before: from, after: to, text: text(from.short, to.short), spoken: (["Your machine has new rules.", text(from.spoken, to.spoken)] + each).joined(separator: " "), insights: new == nil ? nil : told.insights)
        } else {
            let text = ([grew + (told.insights.map { " You also received \(Words.insights($0))." } ?? "")] + (new?.lines ?? [])).joined(separator: " ")
            self.init(kind: .stages, stages: stages, before: nil, after: nil, text: text, spoken: (each + [text]).joined(separator: " "), insights: told.insights)
        }
        if kind == .stages { prices = c.risingPrices ? "Prices and your Cycles grew together." : "Prices stay the same." }
        if let new { links = new.links; branches = new.branches; away = new.away; company = new.company; place = new.place; perks = new.perks; universes = new.universes; spend = kind == .newRules && new.pays && insights ?? 0 > 0 }
    }
}
/// What stages of rule 5 open besides parts and projects, with the page each of them leads to.
// @spec CLI-UI-125, CLI-UI-131, CLI-UI-132, CAT-MIG-031
private struct News {
    var links: [HubSystem] = [], branches: [String] = [], away: String?, company: String?, place: String?, perks: String?, universes: [String] = [], lines: [String] = []
    private let next: String?, fixed: Bool, more: Bool
    /// Whether the move itself paid Insights.
    // @spec CAT-MIG-047
    let pays: Bool
    init(_ told: Record.Told, _ c: NetworksCatalog, _ limit: Int?) {
        let new = { told.stages.contains($0) }
        pays = c.ruleVersion > 9 && told.from ?? 0 > 3; fixed = c.ruleVersion > 5; more = fixed && told.from ?? 0 < 6
        let from = told.from ?? 0, first = from < 5 ? "dataCenter" : from < 7 ? "artificialIntelligence" : from < 8 ? "orbitalComputer" : "galacticIntelligence", at = c.stages.firstIndex { $0.feature == first }
        next = at.flatMap { $0 > 0 && (from < 5 || c.companions != nil && from < 7 || c.outposts != nil && from < 8 || c.universes != nil) ? "\(Words.name(first)) comes next, after \(Words.name(c.stages[$0 - 1].feature))." : nil }
        if c.parts.contains(where: { $0.item == "link" && $0.from.map(new) == true }) { lines.append("Links are a new part. They raise production too.") }
        if new(c.tasks.from) { links.append(.jobs); lines.append("Jobs are open in the Hub.") }
        if let from = c.daily?.from, from.hasSuffix(".1"), new(String(from.dropLast(2))) { links.append(.daily); lines.append("Daily is open in the Hub.") }
        for one in c.challenges where new(one.from) { links.append(.challenge); lines.append("The Challenge \(one.name) has started.") }
        let grown = c.tree.filter { told.branches?.contains($0.branch) == true }
        branches = grown.map(\.branch); lines += grown.map { "The skill branch \($0.name) is open." }
        // @spec CLI-MATE-013, CAT-MIG-037
        let here = (c.companions?.kinds ?? []).filter { k in told.arrived?.contains(k.item) ?? (new(String(k.from.dropLast(2))) && k.from.hasSuffix(".1")) }.map(\.name)
        if !here.isEmpty { links.append(.companions); company = Words.list(here) + (here.count == 1 ? " is here" : " are here"); lines.append("\(Words.list(here)) \(here.count == 1 ? "arrived and helps" : "arrived and help") from now on.") }
        // @spec CLI-POST-016
        let places = (c.outposts?.places ?? []).filter { new($0.stage) }.map { Words.called($0.name) }
        if !places.isEmpty { links.append(.outposts); place = "You can open \(Words.list(places))"; lines.append("\(place!) for an outpost. It grows by itself.") }
        // @spec CLI-PERK-013
        if let all = c.perks?.kinds, told.from == nil {
            let fresh = all.filter { k in k.from.map { $0.hasSuffix(".1") && new(String($0.dropLast(2))) } == true }
            if fresh.contains(all[0]) { perks = "Perks are open" }
            else if !fresh.isEmpty { perks = "New \(fresh.count == 1 ? "perk" : "perks") · " + Words.list(fresh.map(\.name)) }
            if let perks { lines.append(perks.replacing(" ·", with: ",") + ". You find them in Skills.") }
        }
        // @spec CLI-UNI-025
        universes = c.stages.filter { new($0.feature) }.flatMap { Words.universes(from: $0.feature, c) }
        if !universes.isEmpty { links.append(.universes); lines += universes.map { $0 + "." } }
        if let limit, c.stages.contains(where: { $0.awaySeconds != nil && new($0.feature) }) {
            away = Words.span(limit); lines.append("Time away is now paid for up to \(away!).")
        }
        if let last = c.stages.last?.feature, new(last) { lines.append("\(Words.name(last)) is the last stage.") }
    }
    func move(from: String, to: String, _ names: [String], _ told: Record.Told, _ grew: String, _ larger: String, _ further: String, _ tree: String) -> String {
        var all = ["Production went from \(from) to \(to) Operations per second."]
        // The rule that people notice first, so it stands before what the move brought.
        if more { all.append("A new stage no longer raises prices, and you received many more parts.") }
        if names.isEmpty { if let next { all.append(next) } }
        else { all += ["You reached \(Words.list(names))." + (fixed ? "" : " " + grew)] + lines }
        if tree.isEmpty, let paid = told.insights, paid > 0 { all.append(pays ? "The skill tree is much larger, and what you had already finished paid you \(Words.insights(paid))." : "You have \(Words.insights(paid)).") }
        if let better = told.stronger, !better.isEmpty { all.append("\(Words.list(better)) became stronger.") }
        return all.joined(separator: " ") + " Nothing was taken away." + larger + tree + further
    }
}

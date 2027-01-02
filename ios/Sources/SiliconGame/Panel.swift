import Foundation

/// Names and sentences for the player.
enum Words {
    static func name(_ feature: String) -> String {
        ["logicGate": "Logic Gate", "dataCenter": "Data Center", "edgeNetwork": "Edge Network", "computeGrid": "Compute Grid", "quantumComputer": "Quantum Computer", "neuralNetwork": "Neural Network", "artificialIntelligence": "Artificial Intelligence", "generalIntelligence": "General Intelligence", "autonomousFactory": "Autonomous Factory", "planetaryNetwork": "Planetary Network", "planetaryComputer": "Planetary Computer", "orbitalComputer": "Orbital Computer", "lunarGrid": "Lunar Grid", "dysonSwarm": "Dyson Swarm", "matrioshkaBrain": "Matrioshka Brain", "interstellarNetwork": "Interstellar Network", "galacticIntelligence": "Galactic Intelligence", "blackHoleComputer": "Black Hole Computer", "realitySimulator": "Reality Simulator", "universeEngine": "Universe Engine", "digitalSingularity": "Digital Singularity", "link": "Links", "clock": "Clock speed", "vector": "Vector units", "supply": "Power supply", "regulator": "Voltage regulator", "lowPower": "Low-power design"][feature] ?? feature.prefix(1).uppercased() + feature.dropFirst()
    }
    /// The step that opens a page, without the numeral of a stage's first step.
    static func opener(_ step: String, _ c: Growth, _ s: MachineState) -> String { step.hasSuffix(".1") ? name(String(step.dropLast(2))) : c.gate(step, s)?.name ?? "" }
    /// How a stage announces what it opens.
    static func several(_ feature: String) -> String { ["supply": "Power supplies", "link": "Links", "regulator": "Voltage regulators", "cooler": "Coolers", "capacitor": "Capacitors"][feature] ?? name(feature) }
    static func list(_ words: [String]) -> String { words.count < 2 ? words.joined() : words.dropLast().joined(separator: ", ") + " and " + words.last! }
    static func levels(_ n: Int) -> String { n == 1 ? "1 level" : "\(grouped(String(n))) levels" }
    static func unsent(_ n: Int) -> String { n == 0 ? "No unsent decisions" : n == 1 ? "1 unsent decision" : "\(grouped(String(n))) unsent decisions" }
    /// What a part is called where it stands for everything that belongs to it.
    static func part(_ item: Item) -> String { item == .supply ? "Power" : item == .link ? "Links" : name(item.rawValue) }
    /// What each part makes of production, for VoiceOver.
    static func circuit(_ shares: [Rules.Quote.Share]) -> String { shares.enumerated().map { i, share in "\(i == 0 ? part(share.item) : part(share.item).lowercased()) \(share.bps / 100)%" }.joined(separator: ", ") }
    /// Every part that holds production back. Nil if there is none to name.
    // @spec CLI-UI-014
    static func limit(_ parts: [Item]) -> String? {
        parts.isEmpty ? nil : list(parts.map(part)) + (parts.count == 1 ? " is the limit" : " are the limit")
    }
    static func limit(_ parts: [Item], balanced: Bool) -> String { balanced ? list(parts.map(part)) + " are balanced" : limit(parts)! }
    static func refusal(_ reason: String) -> String {
        ["locked": "This is not unlocked yet.", "maxLevel": "This is at its highest level.", "slotBusy": "Research is already running.", "cooling": "Overclock is still cooling down.", "insufficientCycles": "You need more Cycles.", "insufficientInsights": "You need more Insights."][reason] ?? "This is not possible right now."
    }
    static func grouped(_ digits: String) -> String {
        let parts = digits.split(separator: "."), whole = Array(parts[0]); var out = ""
        for (i, c) in whole.enumerated() { if i > 0, (whole.count - i) % 3 == 0 { out += "," }; out.append(c) }
        return parts.count > 1 ? out + "." + parts[1] : out
    }
    /// Dates come with a narrow space that the pixel typeface does not have.
    static func plain(_ date: String) -> String { date.replacing("\u{202F}", with: " ") }
    static func span(_ seconds: Int) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.days, .hours, .minutes]
        return Duration.seconds(seconds).formatted(.units(allowed: units, width: .wide, maximumUnitCount: 2))
    }
    /// Prices and limits that differ, in one short line each.
    // @spec CAT-MIG-011, CAT-MIG-016, CAT-MIG-022
    static func changes(from: Rulebook, _ was: MachineState, to: Rulebook, _ s: MachineState, factor: Int?) -> [String] {
        if from.ruleVersion == to.ruleVersion, let a = from.growth, let b = to.growth { return news(a, was, b, s, factor: factor) }
        if case .designs(let a) = from, case .designs(let b) = to { return news(Goods(a), was, Goods(b), s, further: to.further(s, than: from)) }
        guard case .foundation(let a) = from, case .foundation(let b) = to else { return [] }
        let pairs: [(String, String, String)] = [
            ("Core base price", a.coreBase, b.coreBase), ("Memory base price", a.memoryBase, b.memoryBase), ("Core rate", String(a.coreRate), String(b.coreRate)), ("Memory rate", String(a.memoryRate), String(b.memoryRate)),
            ("Highest level", String(a.maxLevel), String(b.maxLevel)), ("Paid time away, in seconds", String(a.awaySeconds), String(b.awaySeconds)),
            ("Overclock seconds", String(a.boost.duration), String(b.boost.duration)), ("Overclock cooldown", String(a.boost.cooldown), String(b.boost.cooldown)), ("Overclock Operations", "\(a.boost.opsFactor)×", "\(b.boost.opsFactor)×"), ("Overclock Cycles", "\(a.boost.cyclesFactor)×", "\(b.boost.cyclesFactor)×"),
            ("Research price", a.research.baseCost, b.research.baseCost), ("Research seconds", String(a.research.seconds), String(b.research.seconds)), ("Research levels", String(a.research.limit), String(b.research.limit)), ("Research bonus", percent(a.research.bonusBps), percent(b.research.bonusBps)), ("\(name(a.research.feature)) unlocks at", a.research.unlock, b.research.unlock)
        ] + b.milestones.compactMap { m in a.milestones.first { $0.feature == m.feature }.map { ("\(name(m.feature)) unlocks at", $0.operations, m.operations) } }
        return pairs.filter { $0.1 != $0.2 }.map { "\($0.0): \($0.1), now \($0.2)" }
    }
    static func percent(_ bps: Int) -> String { bps % 100 == 0 ? "\(bps / 100)%" : "\(Double(bps) / 100)%" }
}

extension Amount {
    private static let units = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg", "Uvg", "Dvg", "Tvg", "Qav", "Qiv", "Sxv", "Spv", "Ovg", "Nvg", "Tg", "Utg", "Dtg", "Ttg", "Qat", "Qit", "Sxt", "Spt", "Otg", "Ntg", "Qag", "Uqg", "Dqg", "Tqg", "Qaq", "Qiq", "Sxq", "Spq", "Oqg", "Nqg", "Qig", "Uqi", "Dqi", "Tqi", "Qai", "Qii", "Sxi", "Spi", "Oqi", "Nqi",
        "Sxg", "Usg", "Dsg", "Tsg", "Qas", "Qis", "Sxs", "Sps", "Osg", "Nsg", "Spg", "Upg", "Dpg", "Tpg", "Qap", "Qip", "Sxp", "Spp", "Opg", "Npg", "Ocg", "Uoc", "Doc", "Toc", "Qao", "Qio", "Sxo", "Spo", "Ooc", "Noc", "Nog", "Unn", "Dnn", "Tnn", "Qan", "Qin", "Sxn", "Spn", "Onn", "Nnn"]
    /// Three digits and a unit, rounded down, so a price never looks affordable when it is not.
    // @spec CLI-UI-003, CLI-UI-068, CLI-UI-138
    init(_ exact: String) {
        let whole = exact.split(separator: ".")[0]
        guard whole.count > 3 else { self.init(short: exact, exact: exact); return }
        let group = (whole.count - 1) / 3, lead = whole.count - group * 3, digits = whole.prefix(3)
        var short = String(digits.prefix(lead)), rest = digits.dropFirst(lead)
        while rest.last == "0" { rest = rest.dropLast() }
        if !rest.isEmpty { short += "." + rest }
        // A space, so that Oc never reads as two zeros.
        if group < Self.units.count { short += "\u{A0}" + Self.units[group] } else { short = "\(digits.first!).\(digits.dropFirst())e\(whole.count - 1)" }
        self.init(short: short, exact: exact)
    }
    /// From thousandths.
    init(milli: String) {
        let padded = String(repeating: "0", count: max(0, 4 - milli.count)) + milli
        var part = padded.suffix(3); while part.last == "0" { part = part.dropLast() }
        self.init(String(padded.dropLast(3)) + (part.isEmpty ? "" : "." + part))
    }
    var spoken: String { Words.grouped(exact) }
}

extension Panel {
    // @spec CLI-UI-001, CLI-UI-004, CLI-UI-005, CLI-UI-007, CLI-PLAY-006
    init(_ s: MachineState, _ rules: Rules, _ status: SaveStatus, batch: Batch = .one) throws {
        switch rules.catalog {
        case .foundation(let c): try self.init(s, c, rules, status)
        case .machines(let c): try self.init(s, c, rules, status, batch)
        case .designs(let c): try self.init(s, Goods(c), rules, status, batch)
        case .skills(let c): try self.init(s, Growth(c), rules, status, batch)
        case .networks(let c): try self.init(s, Growth(c), rules, status, batch)
        }
        let picture = Picture(s, rules.catalog, self)
        self.picture = picture; spoken["picture"] = Words.picture(picture, s, self, rules.catalog)
    }
    /// The parts of the screen that look the same under every rule version. `limits` are the parts that hold production back, which only rule 1 has.
    init(_ s: MachineState, _ rules: Rules, _ status: SaveStatus, rate now: String, limits: [Item]?, circuit: [CircuitLine], overclock: Overclock, finished: String) {
        let rate = Amount(milli: now), cycles = Amount(s.cycles), operations = Amount(s.operations)
        let goal = rules.catalog.next(s), progress = goal.map { Progress($0, s.operations) }
        let unlocks = s.unlocks.map { UnlockRow(feature: $0.feature, source: $0.source == $0.feature ? UnlockRow.here : "From \($0.source.split(separator: ".").joined(separator: " "))") }
        let limitingText = limits.map { Words.limit($0, balanced: $0.count == circuit.count) }
        self.init(cycles: cycles, operations: operations, rate: rate, limiting: limits?[0], limitingText: limitingText, limitingShape: limits.map { $0.count > 1 ? "equal.circle" : $0 == [.core] ? "cpu" : "memorychip" },
            nextMilestone: progress?.text, upgrades: [], unlocks: unlocks, overclock: overclock, research: nil, progress: progress, circuit: circuit, spoken: [
            "cycles": "\(cycles.spoken) Cycles", "operations": "\(operations.spoken) Operations", "rate": "\(rate.spoken) Operations per second", "nextMilestone": progress.map { "Next: \($0.text)" } ?? finished,
            "overclock": overclock.active ? "Overclock is running, \(overclock.seconds) seconds left." + (overclock.ready ? " You can start it again now." : "") : overclock.ready ? "Overclock is ready. \(overclock.text)" : "Overclock is ready in \(overclock.seconds) seconds", "status": "Save status: \(status.rawValue)"
        ])
        spoken["limiting"] = limitingText
    }
    /// The first rules: two parts, and one project that can repeat.
    private init(_ s: MachineState, _ c: Catalog, _ rules: Rules, _ status: SaveStatus) throws {
        let now = try rules.rate(s), parts: [(Item, Rules.Quote)] = try [Item.core, .memory].map { ($0, try rules.offer(s, Move(kind: "buy", item: $0.rawValue))) }
        // The part that raises production when it grows is the one holding it back. If neither does, both are.
        let helps = parts.filter { ($0.1.rates?.operationsMilli ?? now) != now }.map(\.0), limits = helps.isEmpty ? [.core, .memory] : helps
        let capacity = [Double(s.cores * c.coreRate), Double(s.memory * c.memoryRate)], most = capacity.max()!
        self.init(s, rules, status, rate: now, limits: limits, circuit: [CircuitLine(item: .core, width: capacity[0] / most), CircuitLine(item: .memory, width: capacity[1] / most)], overclock: Overclock(s, c.boost, c.boost.duration), finished: "Every goal is reached")
        upgrades = parts.map { item, q in Upgrade(item, s, q, now: .init(operationsMilli: now, cyclesMilli: "0"), limits) }
        guard s.has(c.research.feature) else { return }
        let q = try rules.offer(s, Move(kind: "startResearch", item: c.research.feature))
        // While one level runs the engine refuses another, so ask for the price without it.
        var idle = s; if let j = s.job { idle.researchLevel = j.level; idle.job = nil }
        let price = try q.price ?? rules.offer(idle, Move(kind: "startResearch", item: c.research.feature)).price
        research = Research(name: Words.name(c.research.feature), level: s.researchLevel, price: price.map { Amount($0) }, running: s.job.map { $0.dueTick - s.tick }, bonus: "+\(Words.percent(c.research.bonusBps)) production", available: q.price.map { Digits.atLeast(s.cycles, $0) } ?? false, repeating: s.repeatCeiling)
    }
}
extension Progress {
    // @spec CLI-UI-013
    init(_ goal: Catalog.Milestone, _ operations: String) {
        let share = Digits.share(operations, of: goal.operations), threshold = Amount(goal.operations)
        // Every digit of a small goal, and the short form once nobody would count the zeros.
        self.init(stage: goal.feature, threshold: threshold, share: share, text: "\(Words.name(goal.feature)) at \(goal.operations.count < 10 ? threshold.spoken : threshold.short) Operations, \(Int(share * 100))% reached")
    }
}
extension Overclock {
    // @spec CLI-UI-043
    init(_ s: MachineState, _ b: Catalog.Boost, _ duration: Int) { self.init(s, operations: String(b.opsFactor), cycles: String(b.cyclesFactor), duration) }
    init(_ s: MachineState, operations: String, cycles: String, brief: String? = nil, _ duration: Int) {
        let active = s.boost.map { s.tick < $0.endTick } ?? false
        self.init(active: active, ready: s.tick >= s.cooldownUntil, seconds: active ? s.boost!.endTick - s.tick : max(0, s.cooldownUntil - s.tick), brief: "×" + (brief ?? operations), lasts: duration, text: "\(operations)× Operations and \(cycles)× Cycles for \(duration < 120 ? "\(duration) s" : Words.span(duration))")
    }
}
extension Upgrade {
    /// `q` is the price of `levels` levels, or a refusal at the last level. `gain` is left out where production is what changes.
    // @spec CLI-UI-002, CLI-UI-016, CLI-UI-018, CLI-UI-040, CLI-UI-041, CLI-UI-042, CLI-UI-049
    init(_ item: Item, _ s: MachineState, _ q: Rules.Quote, levels: Int = 1, sayLevels: Bool = false, now: Rules.Quote.Rates, _ limits: [Item]? = nil, cycles: Bool = false, gain time: Gain? = nil) {
        let level = s.level(item), name = Words.name(item.rawValue), current = Amount(milli: now.operationsMilli)
        let points = s.bonus(item), so = time == nil && points > 0 ? "+\(Words.percent(points)) now" : nil, start = "\(name), level \(level)." + (so.map { " \($0)." } ?? "")
        guard let price = q.price, let after = q.rates else {
            self.init(item: item, level: level, now: so, price: nil, rateAfter: current, change: Amount("0"), available: false, spoken: "\(start) This is the highest level.", name: name); return
        }
        let change = Amount(milli: Digits.subtract(after.operationsMilli, now.operationsMilli)), canPay = Digits.atLeast(s.cycles, price)
        let gain = time ?? (cycles ? .cycles(Amount(milli: Digits.subtract(after.cyclesMilli, now.cyclesMilli))) : .operations(change))
        let blockedBy: String? = if let limits, case .operations(let a) = gain, a.exact == "0" { Words.limit(limits.filter { $0 != item.capacity }) } else { nil }
        let effect = blockedBy.map { "Adds nothing yet. \($0)" } ?? gain.spoken
        self.init(item: item, level: level, levels: levels, now: so, price: Amount(price), rateAfter: Amount(milli: after.operationsMilli), change: change, gain: gain, available: canPay, blockedBy: blockedBy,
            spoken: "\(start) Costs \(price) Cycles\(sayLevels ? " for \(Words.levels(levels))" : ""). \(effect)\(canPay ? "" : " You need more Cycles.")", name: name)
    }
}
extension Gain {
    // @spec CLI-UI-016, CLI-UI-041, CLI-UI-049
    var spoken: String {
        switch self {
        case .operations(let a): "Adds \(a.spoken) Operations per second."
        case .cycles(let a): "Adds \(a.spoken) Cycles per second."
        case .away(let added, let total): "Runs \(Words.span(added)) longer while you are away, \(Words.span(total)) in total."
        case .overclock(let added, let total): "Overclock lasts \(Words.span(added)) longer, \(Words.span(total)) in total."
        }
    }
}
extension Item {
    /// The limit that this part or upgrade raises.
    var capacity: Item? { switch self { case .core, .clock: .core; case .memory, .bandwidth: .memory; case .supply, .regulator: .supply; default: nil } }
}

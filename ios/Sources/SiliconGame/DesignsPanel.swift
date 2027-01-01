import Foundation

// The main screen under rule version 3, and all of it that rule 4 shares. Names come from the catalog and every number from the engine.
extension Panel {
    // @spec CLI-UI-051, CLI-UI-052, CLI-UI-053, CLI-UI-059, CLI-UI-065, CLI-UI-067, CLI-UI-137
    init(_ s: MachineState, _ c: Goods, _ rules: Rules, _ status: SaveStatus, _ batch: Batch) throws {
        let shop = try Shop(s, c, rules, batch), now = shop.output, extra = shop.extra, boost = extra.overclock, power = s.has(c.opening(.supply))
        self.init(s, rules, status, rate: now.rates.operationsMilli, limits: nil, circuit: now.shares.map { CircuitLine(item: $0.item, width: Double($0.bps) / 10_000) },
            overclock: Overclock(s, operations: Words.factor(boost.opsBps), cycles: Words.factor(boost.cyclesBps), brief: Words.factor(Words.tidy(boost.opsBps - 10_000) + 10_000), boost.seconds), finished: "Every stage is reached")
        if let g = rules.catalog.growth { // @spec CLI-NEW-004, CLI-NEW-005
            if g.points("burn", s) != nil { overclock.flames = overclock.active ? [600, 1200, 1800].filter { s.tick - (s.boost?.since ?? s.tick) >= $0 }.count : 0 }
            order = try OrderKey(s, rules)
        }
        batches = power || !rules.catalog.risingPrices ? Batch.allCases : []
        // Overclock lasts seconds. With it, every waiting time would jump twice.
        income = overclock.active ? Digits.up(Digits.times(now.rates.cyclesMilli, 10_000), boost.cyclesBps) : now.rates.cyclesMilli
        let percent = { (item: Item) in (now.shares.first { $0.item == item }?.bps ?? 0) / 100 }
        spoken["circuit"] = Words.circuit(now.shares)

        longest = extra.away.seconds
        let designs = try shop.designs()
        // There is nothing to divide until the first upgrade opens.
        if c.upgrades.contains(where: { s.has($0.from) }) {
            sections = try PartGroup.allCases.filter { $0 != .designs }.compactMap { group in
                let rows = try shop.items(group).map(shop.row), affordable = rows.contains { $0.affordable }
                return rows.isEmpty ? nil : SectionPanel(section: group, share: percent(group.items[0]), affordable: affordable, rows: rows.map(\.row))
            } + [designs]
        } else {
            upgrades = try [Item.core, .memory].map { try shop.row($0).row }
            self.designs = designs
        }
        // @spec CLI-JOB-019
        if s.tasks.labSeconds > 0 { labTime = "\(span(s.tasks.labSeconds)) of lab time saved. The next project uses it." }
        labs = extra.labs ?? 1; projects = try c.research.filter { s.has($0.from) }.map { try Research($0, shop.machine, labs: labs) }
        if !projects.isEmpty { plan = PlanPanel(s, planFrom: c.planFrom, projects, full: s.running.count >= labs) }
        if c.owns(s, raising: "away") {
            let rate = Amount(milli: extra.away.rates.operationsMilli)
            away = AwayLine(rate: rate, seconds: extra.away.seconds, text: "While away \(rate.short) a second, for up to \(Words.span(extra.away.seconds))")
            spoken["away"] = "While away \(rate.spoken) Operations per second, for up to \(Words.span(extra.away.seconds))"
        }
    }
    /// Marks the open designs that the player has not looked at on this device, and Insights that came since the skill tree was open.
    // @spec CLI-UI-057, CLI-UI-084, CLI-BUY-024
    mutating func mark(seen: Set<String>, insights: Int) {
        func marked(_ p: SectionPanel) -> SectionPanel {
            var p = p
            for i in p.built.indices where !seen.contains(p.built[i].item.rawValue) { p.built[i].isNew = true; p.built[i].spoken += " New." }
            for i in p.rows.indices where !seen.contains(p.rows[i].item.rawValue) { p.rows[i].isNew = true; p.rows[i].spoken += " New."; p.isNew = true }
            return p
        }
        designs = designs.map(marked)
        if let i = sections.firstIndex(where: { $0.section == .designs }) { sections[i] = marked(sections[i]) }
        if let earned = skills?.earned, earned > insights { skills!.isNew = true; skills!.spoken += " New." }
    }
    /// The designs, wherever they stand.
    var workshop: SectionPanel? { designs ?? sections.first { $0.section == .designs } }
    var openDesigns: [String] { (workshop?.rows ?? []).map(\.item.rawValue) }
    /// Whether a design can be bought. Parts almost always can, so a mark for them would never go out.
    // @spec CLI-UI-114
    var designReady: Bool { workshop?.rows.contains { $0.available } == true }
    /// Whether a slot is free for a level that can be paid.
    // @spec CLI-UI-114
    var labReady: Bool { running.count < labs && projects.contains { $0.available } }
    /// Seconds until the balance pays for something, at the present income. Missing if it already does, or if it takes more than 99 days.
    // @spec CLI-UI-115
    func wait(for price: Amount?) -> Int? {
        guard let price, price.exact != cycles.exact, Digits.atLeast(price.exact, cycles.exact) else { return nil }
        return Digits.over(Digits.times(Digits.subtract(price.exact, cycles.exact), 1000), income).flatMap { $0 <= 99 * 86_400 ? $0 : nil }
    }
}
extension SectionPanel {
    /// What VoiceOver says about the section as a whole.
    // @spec CLI-UI-036, CLI-UI-037, CLI-UI-051
    public var spoken: String {
        "\(section.name). " + (section == .designs ? (open ?? 0) == 0 ? "None is open." : "\(open!) open." : "Makes \(share)% of production.") + (affordable ? " You can afford something here." : "") + (isNew ? " Something is new." : "")
    }
}
extension Panel {
    /// What a tap on one thing buys now, exactly as its row says it, without working out the rest of the screen.
    // @spec CLI-BUY-027
    static func offer(_ item: Item, _ s: MachineState, _ rules: Rules, _ status: SaveStatus, _ batch: Batch) throws -> Upgrade? {
        if let c = rules.catalog.goods { return try Shop(s, c, rules, batch).offer(item) }
        let panel = try Panel(s, rules, status, batch: batch)
        return (panel.upgrades + panel.sections.flatMap(\.rows)).first { $0.item == item }
    }
}
extension Goods {
    func owns(_ s: MachineState, raising: String) -> Bool {
        upgrades.contains { $0.raises == raising && s.bonus(Item($0.item)) > 0 } || designs.contains { $0.effects.contains { $0.raises == raising } && s.level(Item($0.item)) > 0 } || research.contains { $0.raises == raising && s.studied($0.feature) > 0 }
    }
}

/// Everything one machine can buy, with prices and effects from the engine.
private struct Shop {
    let s: MachineState, c: Goods, machine: Rules.Asked, batch: Batch, output: Rules.Quote.Output, extra: Rules.Quote.Extra
    var now: Rules.Quote.Rates { output.rates }
    /// The share of free parts and the free levels of every upgrade.
    let free: Int, more: Int

    init(_ s: MachineState, _ c: Goods, _ rules: Rules, _ batch: Batch) throws {
        let present = try rules.present(s)
        guard let extra = present.extra else { throw EngineFailure(cause: "no present effects") }
        self.s = s; self.c = c; self.batch = s.has(c.opening(.supply)) || !rules.catalog.risingPrices ? batch : .one; self.extra = extra; free = rules.catalog.growth?.points("freeParts", s) ?? 0; more = rules.catalog.growth?.points("freeLevels", s) ?? 0; output = present.output; machine = try rules.asking(s)
    }
    /// One thing alone, as its row shows it. Nil if it is not for sale.
    func offer(_ item: Item) throws -> Upgrade? {
        if let d = c.designs.first(where: { $0.item == item.rawValue }) { return s.level(item) == 0 && s.has(d.from) && isOpen(d) ? try design(d) : nil }
        return PartGroup.allCases.contains { $0 != .designs && items($0).contains(item) } ? try row(item).row : nil
    }
    private func isOpen(_ d: Goods.Design) -> Bool { d.needs.allSatisfy { Digits.atLeast(s.owned(Item($0.item)), $0.count) } }
    /// Links are open, so what raises them or all production has a section of its own.
    private var network: Bool { c.parts.contains { $0.item == Item.link.rawValue && s.has($0.from) } }
    // @spec CLI-UI-051, CLI-UI-067, CLI-UI-127
    func items(_ group: PartGroup) -> [Item] {
        let part = group.items[0], upgrades = c.upgrades.filter { PartGroup(raising: $0.raises, network: network) == group && s.has($0.from) }.map { Item($0.item) }
        return (c.parts.contains { $0.item == part.rawValue && s.has($0.from) } ? [part] : []) + upgrades
    }
    private func offer(_ item: Item, _ levels: String) throws -> Rules.Quote { try machine.offer(Move(kind: "buy", item: item.rawValue, levels: machine.rules.levels(levels))) }
    private func canPay(_ price: String?) -> Bool { price.map { Digits.atLeast(s.cycles, $0) } ?? false }

    /// The next milestone of a part that it can still reach.
    // @spec CLI-UI-058
    private func doubling(_ item: Item) -> Doubling? {
        let count = s.owned(item)
        guard c.parts.contains(where: { $0.item == item.rawValue }), let at = c.milestones.first(where: { !Digits.atLeast(count, $0) }), Digits.atLeast(c.limit(item), at) else { return nil }
        let from = c.milestones.last { Digits.atLeast(count, $0) } ?? "0", missing = Digits.subtract(at, count), way = Digits.subtract(at, from)
        return Doubling(at: Digits.whole(at), missing: Digits.whole(missing), share: Digits.share(Digits.subtract(count, from), of: way), text: "Doubles at \(Words.grouped(at)), \(Words.grouped(missing)) to go", goal: Words.count(at), left: Words.count(missing))
    }
    /// What a tap on a part or an upgrade buys, and whether one level of it can be paid now.
    // @spec CLI-UI-059, CLI-UI-060, CLI-UI-061, CLI-UI-074, CLI-UI-075
    func row(_ item: Item) throws -> (row: Upgrade, affordable: Bool) {
        let left = Digits.subtract(c.limit(item), s.owned(item)), doubles = doubling(item), isPart = c.parts.contains { $0.item == item.rawValue }
        guard left != "0" else { return (row(item, Rules.Quote(), "1", nil), false) }
        let one = try offer(item, "1"), affordable = canPay(one.price)
        let most = { affordable ? try machine.quote(Move(kind: "buy", item: item.rawValue, levels: machine.rules.levels(1))).most.flatMap { $0 == "0" ? nil : $0 } ?? "1" : "1" }
        let next = { c.milestones.first { !Digits.atLeast(s.owned(item), $0) }.map { Digits.subtract($0, s.owned(item)) } }
        let levels = switch batch { case .one: "1"; case .ten: Digits.least("10", left); case .hundred: Digits.least("100", left); case .next: try isPart ? doubles == nil ? most() : Digits.paid(for: next()!, free: free) : "1"; case .max: try most() }
        return (row(item, levels == "1" ? one : try offer(item, levels), levels, doubles), affordable)
    }
    private func row(_ item: Item, _ q: Rules.Quote, _ count: String, _ doubles: Doubling?) -> Upgrade {
        let levels = Digits.whole(count), upgrade = c.upgrades.first { $0.item == item.rawValue }, name = upgrade?.name ?? Words.name(item.rawValue), level = s.level(item)
        let gives = upgrade.map { $0.compounds == true ? Words.tidy($0.points(levels)) : $0.points(levels) } ?? 0
        // @spec CLI-NEW-001, CLI-NEW-002
        let more = upgrade == nil ? 0 : more, brings = q.free.flatMap { $0 == "0" ? nil : Digits.plus(count, $0) }
        let has = upgrade.flatMap(worth), start = ["\(name), level \(Words.grouped(s.owned(item)))\(more > 0 ? " and \(more) free" : "")."] + [has, doubles?.text].compactMap { $0.map { $0 + "." } }
        let whole = machine.rules.countsInText
        return finish(Upgrade(item: item, level: level, levels: levels, now: has, price: nil, rateAfter: Amount(milli: now.operationsMilli), change: Amount("0"), available: false, spoken: "", name: name, doubles: doubles, brief: Brief.about(upgrade?.raises ?? "", gives), raises: upgrade?.raises ?? item.rawValue, owned: whole ? Amount(s.owned(item)) : nil, count: whole ? count : nil, brings: brings, more: more), q, raises: upgrade?.raises ?? item.rawValue, start: start) {
            Words.about(upgrade?.raises ?? "", gives)
        }
    }
    // @spec CLI-UI-118
    /// What the bought levels of an upgrade add by now, with everything that strengthens upgrades. Seconds stand beside their total instead.
    private func worth(_ u: DesignsCatalog.Upgrade) -> String? {
        var points = s.bonus(Item(u.item))
        if more > 0 { let extra = u.points(more); points = u.compounds == true ? (10_000 + points) * (10_000 + extra) / 10_000 - 10_000 : points + extra }
        guard points > 0, !["awaySeconds", "overclockSeconds"].contains(u.raises) else { return nil }
        if ["partPrices", "researchTime"].contains(u.raises) { return "\(Words.percent(points)) less now" }
        if u.raises != "levels" {
            let stronger = c.upgrades.filter { $0.raises == "levels" }.map { s.bonus(Item($0.item)) } + s.built.compactMap { d in zip(c.effects(d.item), d.bonuses).first { $0.0.raises == "levels" }?.1 } + s.research.filter { p in c.research.contains { $0.feature == p.feature && $0.raises == "levels" } }.map(\.bonusBps)
            for bonus in stronger { points += points * bonus / 10_000 }
        }
        if u.compounds == true, points >= 10_000 { return "×\(Words.factor(Words.tidy(points) + 10_000)) now" }
        return "+\(Words.percent(u.compounds == true ? Words.tidy(points) : points)) now"
    }

    /// Open designs first and then the next closed ones, three of them once the machine has sections.
    // @spec CLI-UI-052, CLI-UI-053, CLI-UI-054, CLI-UI-055, CLI-UI-056, CLI-UI-071, CLI-UI-072
    func designs() throws -> SectionPanel {
        let mine = c.designs.filter { s.level(Item($0.item)) > 0 }, here = c.designs.filter { s.level(Item($0.item)) == 0 && s.has($0.from) }
        let rows = try here.filter(isOpen).map(design), closed = here.filter { !isOpen($0) }.prefix(c.upgrades.contains { s.has($0.from) } ? 3 : 1).map(shown)
        let next = c.stages.first { stage in !s.has(stage.feature) && c.designs.contains { $0.from == stage.feature } }
        let more = next.map { "More designs at \(Words.name($0.feature))" } ?? (here.isEmpty ? "Every design is built" : nil)
        return SectionPanel(section: .designs, share: 0, affordable: rows.contains { $0.available }, rows: rows, open: rows.count, closed: Array(closed), built: mine.map(shown), more: more)
    }
    /// A design as it stands in a list, without a price.
    // @spec CLI-UI-054, CLI-UI-056, CLI-UI-063, CLI-UI-066
    private func shown(_ d: Goods.Design) -> Upgrade {
        let item = Item(d.item), level = s.level(item), about = Words.about(d.effects), grows = d.effects.compactMap(\.grows).first
        let growing: Growing? = grows.map { Growing(now: extra.bonus(item), most: $0.most, with: Words.counted($0.with)) }, whole = machine.rules.countsInText
        let needs: [Need] = level > 0 ? [] : d.needs.map { n in
            let have = s.owned(Item(n.item))
            var need = Need(item: Item(n.item), count: Digits.whole(n.count), owned: Digits.whole(have))
            if whole { need.wanted = Words.telling(n.count, from: have); need.has = Words.telling(have, from: n.count) }
            return need
        }
        let spoken = ["\(d.name). \(about)."] + [growing.map { $0.text + "." }].compactMap { $0 } + (needs.isEmpty ? [] : ["Needs \(Words.list(needs.map(\.text)))."])
        return Upgrade(item: item, level: level, price: nil, rateAfter: Amount(milli: now.operationsMilli), change: Amount("0"), available: false, spoken: spoken.joined(separator: " "), name: d.name, about: about, needs: needs, growing: growing, brief: Brief.about(d.effects), raises: d.effects[0].raises)
    }
    private func design(_ d: Goods.Design) throws -> Upgrade {
        var row = shown(d); row.needs = []
        return finish(row, try offer(row.item, "1"), raises: d.effects[0].raises, start: ["\(d.name). \(row.about!)."] + [row.growing.map { $0.text + "." }].compactMap { $0 }) { row.about! }
    }

    /// Adds the price and what the purchase changes. `otherwise` describes an entry that changes nothing on this machine yet, such as stronger upgrades before the first one is bought.
    // @spec CLI-UI-051, CLI-UI-062, CLI-UI-064, CLI-UI-074
    private func finish(_ row: Upgrade, _ q: Rules.Quote, raises: String, start: [String], otherwise: () -> String) -> Upgrade {
        var row = row, words = start
        guard let price = q.price, let rates = q.rates, let after = q.after else { row.spoken = (start + ["This is the highest level."]).joined(separator: " "); return row }
        let operations = Amount(milli: Digits.subtract(rates.operationsMilli, now.operationsMilli)), cycles = Amount(milli: Digits.subtract(rates.cyclesMilli, now.cyclesMilli))
        switch raises {
        case "awaySeconds": row.gain = .away(added: after.away.seconds - extra.away.seconds, total: after.away.seconds)
        case "overclockSeconds", "overclockLength": row.gain = .overclock(added: after.overclock.seconds - extra.overclock.seconds, total: after.overclock.seconds)
        default:
            row.effect = Effect(raises, extra, after)
            if row.effect == nil { row.gain = operations.exact != "0" ? .operations(operations) : cycles.exact != "0" ? .cycles(cycles) : nil }
            // Something that strengthens upgrades may only touch those that work while away or in Overclock.
            if row.effect == nil && row.gain == nil { row.effect = ["away", "overclock"].lazy.compactMap { Effect($0, extra, after) }.first { !$0.isEmpty } }
        }
        let grown = c.designs.filter { d in d.effects.contains { $0.grows != nil } && s.level(Item(d.item)) > 0 && after.bonus(Item(d.item)) > extra.bonus(Item(d.item)) }.map { Words.raised($0.effects[0].raises) }
        if !grown.isEmpty { row.strengthens = Words.list(grown.enumerated().filter { i, name in grown.firstIndex(of: name) == i }.map(\.element)) }
        if row.gain == nil && row.effect == nil && row.about == nil { row.about = otherwise() }
        row.price = Amount(price); row.available = canPay(price); row.change = operations; row.rateAfter = Amount(milli: rates.operationsMilli)
        words.append("Costs \(price) Cycles\(batch != .one && !c.designs.contains { $0.item == row.item.rawValue } ? " for \(row.count.map(Words.levels) ?? Words.levels(row.levels))" : "").")
        if let gain = row.gain { words.append(gain.spoken) } else if let effect = row.effect { words.append(effect.text(exact: true) + ".") }
        if let strengthens = row.strengthens { words.append("Also strengthens \(strengthens).") }
        if !row.available { words.append("You need more Cycles.") }
        row.spoken = words.joined(separator: " ")
        return row
    }
}

extension PartGroup {
    /// `network` is on once links are open. Without them, what raises all production stands beside Power.
    // @spec CLI-UI-067
    init(raising: String, network: Bool = false) { self = ["core", "operations"].contains(raising) ? .compute : ["memory", "cycles"].contains(raising) ? .memory : network && ["link", "production"].contains(raising) ? .network : .power }
}
extension Research {
    /// `labs` is how many projects can run at once.
    // @spec CLI-UI-051, CLI-UI-062, CLI-UI-066, CLI-UI-103
    init(_ p: DesignsCatalog.Project, _ machine: Rules.Asked, labs: Int) throws {
        let s = machine.state, rules = machine.rules, own = s.running.filter { $0.feature == p.feature }, mine = !own.isEmpty, level = s.studied(p.feature), reached = own.map(\.level).max() ?? level, full = s.running.count >= labs
        var idle = s
        if full { idle.job = nil; idle.jobs = [] } // While every lab works the engine refuses another level, so ask for the price without them.
        if full && mine { idle.research = rules.catalog.projects.compactMap { name in name == p.feature ? .init(feature: name, level: reached, bonusBps: 0) : s.research.first { $0.feature == name } } }
        let q = try (full ? rules.asking(idle) : machine).offer(Move(kind: "startResearch", item: p.feature)), effect: Effect? = if !(full && mine), let before = q.before, let after = q.after { Effect(p.raises, before, after) } else { nil }
        self.init(name: p.name, level: level, price: q.price.map { Amount($0) }, running: own.map { $0.dueTick - s.tick }.min(), bonus: Words.bonus(p.raises, p.bonusBps),
            available: !full && q.price.map { Digits.atLeast(s.cycles, $0) } ?? false, repeating: nil, feature: p.feature, seconds: q.seconds, busy: full && !mine, effect: effect, brief: Brief.about(p.raises, p.bonusBps), ahead: own.count, free: !full)
    }
}
extension Effect {
    /// The values that a kind of entry changes, or nil if production shows its effect.
    // @spec CLI-UI-062
    init?(_ raises: String, _ a: Rules.Quote.Extra, _ b: Rules.Quote.Extra) {
        switch raises {
        case "away": self = .awayRate(before: Amount(milli: a.away.rates.operationsMilli), after: Amount(milli: b.away.rates.operationsMilli))
        case "overclock": self = .strength(before: a.overclock.opsBps, after: b.overclock.opsBps)
        case "partPrices": self = .partPrices(before: a.partPrices, after: b.partPrices)
        case "researchTime": self = .researchTime(before: a.researchTime, after: b.researchTime)
        default: return nil
        }
    }
    var isEmpty: Bool { switch self { case .awayRate(let a, let b): a == b; case .strength(let a, let b), .partPrices(let a, let b), .researchTime(let a, let b): a == b } }
    /// `exact` is for VoiceOver.
    public func text(exact: Bool = false) -> String {
        switch self {
        case .awayRate(let a, let b): exact ? "While away \(b.spoken) Operations per second instead of \(a.spoken)" : "While away \(b.short) a second instead of \(a.short)"
        case .strength(let a, let b): "Overclock makes \(Words.factor(b))× Operations instead of \(Words.factor(a))×"
        case .partPrices(let a, let b): "Part prices go from \(Words.left(a)) to \(Words.left(b))"
        case .researchTime(let a, let b): "Research time goes from \(Words.left(a)) to \(Words.left(b))"
        }
    }
}
extension Growing {
    public var text: String { "Now \(Words.percent(now))" + (most.map { now >= $0 ? ", which is the most" : ", at most \(Words.percent($0))" } ?? ", and grows with \(with)") }
}
extension Need {
    public var text: String { "\(wanted?.spoken ?? Words.grouped(String(count))) \(Words.counted(item.rawValue)), you own \(has?.spoken ?? Words.grouped(String(owned)))" }
}

extension Words {
    /// Basis points as a factor, such as 3.24.
    static func factor(_ bps: Int) -> String {
        var part = String(String(bps % 10_000 + 10_000).dropFirst()); while part.last == "0" { part.removeLast() }
        return grouped(String(bps / 10_000)) + (part.isEmpty ? "" : "." + part)
    }
    /// Points without digits that nobody reads: whole percents from 10% on, hundredths of a factor from twice as much on, and whole factors from a hundred on.
    static func tidy(_ points: Int) -> Int { let unit = points >= 990_000 ? 10_000 : points >= 1000 ? 100 : 1; return points / unit * unit }
    /// What is left of a price or a time, from millionths. Small values keep three digits.
    static func left(_ millionths: Int) -> String {
        let percent = Double(millionths) / 10_000
        return (percent >= 1 ? percent.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US"))) : percent.formatted(.number.precision(.significantDigits(1...3)).locale(Locale(identifier: "en_US")))) + "%"
    }
    /// What a design counts, in the plural.
    static func counted(_ what: String) -> String { ["core": "cores", "memory": "memory banks", "supply": "power supplies", "link": "links", "research": "research levels", "designs": "designs", "skills": "skills", "coolers": "coolers", "running": "running projects", "newDesigns": "new designs", "newSteps": "new steps", "challenges": "Grand Challenges", "tasks": "jobs done", "mateLevels": "companion levels", "posts": "outposts", "layers": "full layers", "universes": "complete universes"][what] ?? name(what) }
    static func one(_ what: String) -> String { ["core": "core", "memory": "memory bank", "supply": "power supply", "link": "link", "research": "research level", "designs": "design", "skills": "skill", "coolers": "cooler", "running": "running project", "newDesigns": "new design", "newSteps": "new step", "challenges": "Grand Challenge", "tasks": "job done", "mateLevels": "companion level", "posts": "outpost", "layers": "full layer", "universes": "complete universe"][what] ?? name(what) }
    /// The part or number that something raises, where a row names it.
    static func raised(_ raises: String) -> String {
        ["core": "Core", "memory": "Memory", "supply": "Power", "link": "Network", "production": "all production", "operations": "Operations", "cycles": "Cycles", "away": "income while away", "overclock": "Overclock", "overclockLength": "Overclock", "partPrices": "lower part prices", "researchTime": "faster research", "levels": "upgrades"][raises] ?? name(raises)
    }
    /// One level of a project.
    // @spec CLI-UI-066
    static func bonus(_ raises: String, _ bps: Int) -> String {
        switch raises {
        case "partPrices": "\(percent(bps)) lower part prices"
        case "researchTime": "\(percent(bps)) less research time"
        case "awaySeconds": "\(span(bps)) more paid time away"
        case "overclockSeconds": "\(span(bps)) more Overclock"
        case "overclock": "+\(percent(bps)) Overclock strength"
        case "overclockLength": "+\(percent(bps)) Overclock time"
        case "supply", "core", "memory", "link": "+\(percent(bps)) \(raised(raises).lowercased())"
        case "production": "+\(percent(bps)) production"
        default: "+\(percent(bps)) \(raised(raises))"
        }
    }
    /// What an entry does, from what it raises.
    // @spec CLI-UI-063, CLI-UI-066
    static func about(_ raises: String, _ bonus: Int, _ grows: DesignsCatalog.Growth? = nil) -> String {
        let times = grows == nil && bonus >= 10_000 ? "\(factor(bonus + 10_000)) times as" : nil, more = percent(bonus)
        let what = switch raises {
        case "core": "Cores make \(times.map { $0 + " much" } ?? more + " more")"
        case "memory": "Memory makes \(times.map { $0 + " much" } ?? more + " more")"
        case "supply": "Power makes \(times.map { $0 + " much" } ?? more + " more")"
        case "link": "Links make \(times.map { $0 + " much" } ?? more + " more")"
        case "taskSlots": "\(grouped(String(bonus + 1))) jobs run at once"
        case "taskPay": "Jobs pay \(times.map { $0 + " much" } ?? more + " more")"
        case "taskWork": "Jobs are done \(times.map { $0.replacing(" as", with: "") + " faster" } ?? more + " faster")"
        case "autoTasks": "The next job starts by itself while you are away"
        case "production": "Production is \(times.map { $0 + " high" } ?? more + " higher")"
        case "operations": "Production of Operations is \(times.map { $0 + " high" } ?? more + " higher")"
        case "cycles": "Production of Cycles is \(times.map { $0 + " high" } ?? more + " higher")"
        case "away": "Income while away is \(times.map { $0 + " high" } ?? more + " higher")"
        case "overclock": "Overclock is \(times.map { $0 + " strong" } ?? more + " stronger")"
        case "overclockLength": "Overclock lasts \(times.map { $0 + " long" } ?? more + " longer")"
        case "partPrices": "Part prices fall by \(more)"
        case "researchTime": "Research takes \(more) less time"
        case "doublings": "Each time a part has doubled, it makes \(more) more"
        case "projects": "Finished projects give \(more) more"
        case "labs": bonus == 1 ? "One more project can run at once" : "\(grouped(String(bonus))) more projects can run at once"
        case "orders": "The machine buys by itself while you are away"
        case "autoOverclock": "Overclock starts by itself while you are away"
        case "overclockLabs": "Overclock speeds up the labs"
        case "ownTask": "Its own job pays \(times.map { $0 + " much" } ?? more + " more")"
        case "outposts": "Each stage of an outpost gives \(more) more"
        case "refunds": "A bought upgrade gives back \(more) of its price"
        case "companions": "Companions are \(times.map { $0 + " strong" } ?? more + " stronger")"
        case "levels": "Upgrades give \(times.map { $0 + " much" } ?? more + " more")"
        case "awaySeconds": "The machine runs \(span(bonus)) longer while you are away"
        case "overclockSeconds": "Overclock lasts \(span(bonus)) longer"
        default: skill(raises, bonus)?.about ?? "It improves the machine"
        }
        guard let g = grows else { return what }
        return what + (g.every == 1 ? " for each \(one(g.with))" : " for every \(grouped(String(g.every))) \(counted(g.with))") + (g.most.map { ", up to \(percent($0))" } ?? "")
    }
    /// Whether an entry gives more in a new list than in the old one, or than what the player has of it.
    static func stronger(_ new: [SkillsCatalog.Effect], _ old: [SkillsCatalog.Effect], _ bonuses: [Int]?) -> Bool {
        zip(new, zip(old, bonuses ?? old.map(\.bonus))).contains { now, then in
            let (before, has) = then
            guard now.raises == before.raises else { return true }
            if ["orders", "autoOverclock"].contains(now.raises) ? now.bonus < has : now.bonus > has { return true }
            guard let a = before.grows, let b = now.grows else { return false }
            return b.every < a.every || a.most != nil && b.most ?? .max > a.most!
        } || new.count > old.count
    }
    /// Several effects in one line. What raises two parts by the same factor names them together.
    // @spec CLI-UI-129
    static func about(_ effects: [SkillsCatalog.Effect]) -> String {
        let parts = ["core": "cores", "memory": "memory", "supply": "power", "link": "links"], named = effects.compactMap { parts[$0.raises] }
        if effects.count > 1, named.count == effects.count, Set(effects.map(\.bonus)).count == 1, effects.allSatisfy({ $0.grows == nil }) {
            let all = list(named)
            return all.prefix(1).uppercased() + all.dropFirst() + " make " + (effects[0].bonus >= 10_000 ? "\(factor(effects[0].bonus + 10_000)) times as much" : "\(percent(effects[0].bonus)) more")
        }
        return effects.map { about($0.raises, $0.bonus, $0.grows) }.enumerated().map { $0 == 0 ? $1 : $1.prefix(1).lowercased() + $1.dropFirst() }.joined(separator: ", and ")
    }
    /// A count in the short form, or with every digit if the short form of another number would look the same.
    // @spec CLI-UI-126
    static func telling(_ count: String, from other: String) -> Amount {
        let a = Amount(count)
        return count != other && a.short == Amount(other).short ? Amount(short: grouped(count), exact: count) : a
    }
    /// Every digit while somebody would count them, and the short form after that.
    static func count(_ n: String) -> String { n.count < 10 ? grouped(n) : Amount(n).short }
    static func levels(_ n: String) -> String { n == "1" ? "1 level" : "\(grouped(n)) levels" }
    /// What a new list with the same rules brings to a machine that was on the old one.
    /// The last four add what only rules with skills have. `lost` says that `more` names something that is gone.
    // @spec CAT-MIG-016
    static func news(_ a: Goods, _ was: MachineState, _ b: Goods, _ s: MachineState, further: Catalog.Milestone?, new skills: [String] = [], stronger known: [String] = [], more: [String] = [], lost: Bool = false) -> [String] {
        let owned = Set(a.upgrades.map(\.item) + a.designs.map(\.item) + a.research.map(\.feature) + a.parts.map(\.item))
        let new = (b.upgrades.map { ($0.item, $0.name) } + b.designs.map { ($0.item, $0.name) } + b.research.map { ($0.feature, $0.name) }).filter { !owned.contains($0.0) }.map(\.1) + skills
        // A bonus once bought never falls, so only what it was worth on this device counts.
        let upgrades = b.upgrades.filter { u in guard u.compounds != true else { return false }; let i = Item(u.item), n = min(was.level(i) > 0 ? was.level(i) : s.level(i), u.limit); return n > 0 && (was.level(i) > 0 ? was.bonus(i) : n * (a.upgrades.first { $0.item == u.item }?.bonus ?? .max / n)) < n * u.bonus }.map(\.name)
        let designs = b.designs.filter { d in
            guard s.level(Item(d.item)) > 0, let old = a.designs.first(where: { $0.item == d.item }) else { return false }
            return stronger(d.effects, old.effects, was.built.first { $0.item == d.item }?.bonuses)
        }.map(\.name)
        let projects = b.research.filter { p in let n = min(was.studied(p.feature) > 0 ? was.studied(p.feature) : s.studied(p.feature), p.limit); return n > 0 && (was.research.first { $0.feature == p.feature }?.bonusBps ?? n * (a.research.first { $0.feature == p.feature }?.bonusBps ?? .max / n)) < n * p.bonusBps }.map(\.name)
        // @spec CAT-MIG-023
        let gentler = b.upgrades.contains { u in u.compounds == true && s.level(Item(u.item)) > 0 && a.upgrades.contains { $0.item == u.item && $0.compounds != true } }
        let parts = b.parts.filter { p in s.level(Item(p.item)) > 0 && a.parts.first { $0.item == p.item }?.rate ?? .max < p.rate }.map { part(Item($0.item)) }, stronger = parts + upgrades + designs + projects + known
        return (new.isEmpty ? [] : ["New: \(list(new))."]) + (stronger.isEmpty ? [] : ["Stronger now: \(list(stronger))."]) + (further.map { ["\(name($0.feature)) now needs \(Amount($0.operations).short) Operations."] } ?? []) + (gentler ? ["Upgrade levels cost less now. Yours went up to match their strength."] : []) + more + [lost ? "Nothing else was taken away." : "Nothing was taken away."]
    }
}

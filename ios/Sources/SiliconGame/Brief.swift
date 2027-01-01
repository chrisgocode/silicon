import Foundation

/// What stands on the screen, as short as it can be. VoiceOver reads the full sentences of `Words` instead.
// @spec CLI-LAY-022
enum Brief {
    /// Said wherever a price, a time or an effect moved between looking and tapping.
    static let changed = "Price changed", notSaved = "Not saved. Free some storage."

    static func rate(_ a: Amount) -> String { a.short + "/s" }
    /// The next goal without its Insights, which stand behind it with their symbol.
    static func goal(_ p: Progress) -> String { "\(name(p)) · \(Words.goal(p.threshold.exact))" }
    static func name(_ p: Progress) -> String { Words.name(p.stage) + (p.step > 1 ? " " + Words.roman(p.step) : "") }
    /// One unit, rounded up, so that it counts down calmly.
    // @spec CLI-UI-115
    static func wait(_ seconds: Int) -> String {
        let up = { (unit: Int) in (seconds + unit - 1) / unit * unit }
        return span(seconds <= 55 ? up(5) : seconds <= 59 * 60 ? up(60) : seconds <= 23 * 3600 ? up(3600) : up(86_400))
    }
    // @spec CLI-UI-065
    static func away(_ a: AwayLine) -> String { "Away \(rate(a.rate)) · max \(span(a.seconds))" }

    /// Effects that no value before and after shows.
    // @spec CLI-UI-130
    static let wordsOnly: Set<String> = Words.events.union(["labs", "taskSlots", "taskPay", "taskWork", "autoTasks", "orders", "autoOverclock"])
    /// What an entry does, from what it raises.
    // @spec CLI-UI-063, CLI-UI-066
    static func about(_ raises: String, _ bonus: Int, _ grows: DesignsCatalog.Growth? = nil) -> String {
        let growth = grows.map { g in " per " + (g.every == 1 ? Words.one(g.with) : "\(Words.grouped(String(g.every))) \(Words.counted(g.with))") } ?? ""
        let what = ["core": "Cores", "memory": "Memory", "supply": "Power", "link": "Links", "production": "production", "operations": "Ops/s", "cycles": "Cycles/s", "away": "away income",
                    "overclock": "Overclock", "overclockLength": "Overclock time", "doublings": "per doubling", "projects": "research bonus", "levels": "upgrade bonus", "companions": "companion strength"]
        switch raises {
        case "partPrices": return "−\(Words.percent(bonus)) part prices\(growth)"
        case "researchTime": return "−\(Words.percent(bonus)) Lab time\(growth)"
        case "awaySeconds": return "+\(span(bonus)) away\(growth)"
        case "overclockSeconds": return "+\(span(bonus)) Overclock\(growth)"
        case "labs": return "+\(bonus) Lab \(bonus == 1 ? "slot" : "slots")\(growth)"
        case "taskSlots": return "\(bonus + 1) jobs at once"
        case "taskPay": return "Job pay ×\(Words.factor(bonus + 10_000))"
        case "taskWork": return "Jobs ×\(Words.factor(bonus + 10_000)) faster"
        case "overclockLabs": return "Overclock gives \(Words.percent(bonus)) lab time"
        case "ownTask": return "Its job pays +\(Words.percent(bonus))"
        case "outposts": return "+\(Words.percent(bonus)) per outpost stage"
        case "refunds": return "Upgrades give \(Words.percent(bonus)) back"
        case "autoTasks": return "Next job starts by itself"
        case "orders": return "Buys every \(span(bonus)) while away"
        case "autoOverclock": return "Overclocks every \(span(bonus)) while away"
        default:
            if let own = Words.skill(raises, bonus) { return own.brief }
            guard let name = what[raises] else { return "Improves the machine" }
            if grows == nil, bonus >= 10_000 { return "\(name.prefix(1).uppercased() + name.dropFirst()) ×\(Words.factor(bonus + 10_000))" }
            return "+\(Words.percent(bonus)) \(name)\(growth)"
        }
    }
    // @spec CLI-UI-129
    static func about(_ effects: [SkillsCatalog.Effect]) -> String {
        let parts = ["core": "Cores", "memory": "memory", "supply": "power", "link": "links"], named = effects.compactMap { parts[$0.raises] }
        guard effects.count > 1, named.count == effects.count, Set(effects.map(\.bonus)).count == 1, effects.allSatisfy({ $0.grows == nil }) else { return effects.map { about($0.raises, $0.bonus, $0.grows) }.joined(separator: ", ") }
        let all = Words.list(named), bonus = effects[0].bonus
        return bonus >= 10_000 ? all.prefix(1).uppercased() + all.dropFirst() + " ×\(Words.factor(bonus + 10_000))" : "+\(Words.percent(bonus)) \(all)"
    }
    /// The value before and after, with every factor included.
    // @spec CLI-UI-062
    static func effect(_ e: Effect) -> String {
        switch e {
        case .awayRate(let a, let b): "Away \(rate(a)) to \(rate(b))"
        case .strength(let a, let b): "Overclock ×\(Words.factor(a)) to ×\(Words.factor(b))"
        case .partPrices(let a, let b): "Part prices \(Words.left(a)) to \(Words.left(b))"
        case .researchTime(let a, let b): "Lab time \(Words.left(a)) to \(Words.left(b))"
        }
    }
    /// What one tap on a row adds.
    static func gain(_ u: Upgrade) -> String {
        switch u.gain {
        case .away(let n, _): "+\(span(n)) away"
        case .overclock(let n, _): "+\(span(n)) Overclock"
        case .cycles(let a): "+\(a.short) Cycles/s"
        case .operations(let a): "+\(a.short) Ops/s"
        case nil:
            if u.price == nil { u.about == nil ? u.now ?? "" : u.brief ?? "" } // The last level, or a design in a list.
            else { u.effect.map(effect) ?? u.brief ?? "+\(u.change.short) Ops/s" }
        }
    }
    static func growing(_ g: Growing) -> String { "Now +\(Words.percent(g.now))" + (g.most.map { " · max \(Words.percent($0))" } ?? "") }

    // MARK: What a guarded action takes with it
    // @spec CLI-SET-006, CLI-SET-009
    static func signOut(unsent n: Int) -> String { "Your progress stays on this device." + (n == 0 ? "" : " \(Words.unsent(n)) \(n == 1 ? "goes" : "go") to the cloud when you sign in again.") }
    static func erase(cloud: Bool, unsent n: Int) -> String {
        cloud ? "Your cloud save stays." + (n == 0 ? "" : " \(Words.unsent(n)) \(n == 1 ? "is" : "are") lost.") : "This device has the only save. It is gone for good."
    }
    static func delete(unsent n: Int) -> String { "Your account and cloud save are deleted for good. This device keeps its save" + (n == 0 ? "." : " with \(Words.unsent(n)).") }
    static func leave(unsent n: Int) -> String? { n == 0 ? nil : "\(Words.unsent(n)) \(n == 1 ? "stays" : "stay") on this device." }

    /// What automatic research does next.
    // @spec CLI-UI-026, CLI-LAB-015
    static func plan(_ p: PlanPanel, _ projects: [Research]) -> String {
        if p.locked { return "Auto research" }
        if p.order.isEmpty { return "Auto research · Off" }
        if let next = projects.first(where: { $0.feature == p.next }) { return "Next · \(next.name) \(next.nextLevel)" }
        return projects.contains { p.order.contains($0.feature) && $0.price != nil } ? "Auto research · Save the plan again" : "Auto research · Nothing left"
    }
    /// What keeps a skill from being learned, where the button does not say it. `names` turns an item into its name.
    // @spec CLI-UI-088, CLI-UI-091, CLI-UI-093, CLI-UI-096
    static func state(_ row: SkillRow, _ name: (Item) -> String) -> String? {
        let others = row.forfeited.map(name)
        return switch row.standing {
        case .learned, .needsAbove: nil
        case .available: others.isEmpty ? nil : "Instead of \(Words.either(others))"
        case .missing(let n): "Needs \(Words.insights(n)) more"
        case .notChosen: row.swap.map { $0.ready ? "Replaces \($0.name)" : "Next swap at \($0.next!)" } ?? "Locked by \(Words.either(others))"
        case .needsFirst(let what): what
        }
    }
}

/// The same with seconds, for times that a purchase changes by less than a minute.
func fineSpan(_ seconds: Int) -> String { brief(seconds, [.hours, .minutes, .seconds]) }
/// 7,384 seconds reads as "2 hr 3 min".
func span(_ seconds: Int) -> String { brief(seconds, seconds < 60 ? [.seconds] : [.days, .hours, .minutes]) }
private func brief(_ seconds: Int, _ units: Set<Duration.UnitsFormatStyle.Unit>) -> String {
    Duration.seconds(seconds).formatted(.units(allowed: units, width: .abbreviated, maximumUnitCount: 2)).replacing(",", with: "").replacing("\u{202F}", with: " ")
}

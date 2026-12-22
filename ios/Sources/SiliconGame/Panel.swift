import Foundation

/// Names and sentences for the player.
enum Words {
    static func name(_ feature: String) -> String {
        ["core": "Core", "memory": "Memory", "overclock": "Overclock", "parallelism": "Parallelism", "logicGate": "Logic Gate", "register": "Register"][feature] ?? feature.prefix(1).uppercased() + feature.dropFirst()
    }
    static func refusal(_ reason: String) -> String {
        ["locked": "This is not unlocked yet.", "maxLevel": "This is at its highest level.", "slotBusy": "Research is already running.", "cooling": "Overclock is still cooling down.", "insufficientCycles": "You need more Cycles."][reason] ?? "This is not possible right now."
    }
    static func grouped(_ digits: String) -> String {
        let parts = digits.split(separator: "."), whole = Array(parts[0]); var out = ""
        for (i, c) in whole.enumerated() { if i > 0, (whole.count - i) % 3 == 0 { out += "," }; out.append(c) }
        return parts.count > 1 ? out + "." + parts[1] : out
    }
    static func span(_ seconds: Int) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.days, .hours, .minutes]
        return Duration.seconds(seconds).formatted(.units(allowed: units, width: .wide, maximumUnitCount: 2))
    }
    /// Prices and limits that differ, in one short line each.
    // @spec CAT-MIG-011
    static func changes(from a: Catalog, to b: Catalog) -> [String] {
        let pairs: [(String, String, String)] = [
            ("Core base price", a.coreBase, b.coreBase), ("Memory base price", a.memoryBase, b.memoryBase), ("Core rate", String(a.coreRate), String(b.coreRate)), ("Memory rate", String(a.memoryRate), String(b.memoryRate)),
            ("Highest level", String(a.maxLevel), String(b.maxLevel)), ("Paid time away, in seconds", String(a.awaySeconds), String(b.awaySeconds)),
            ("Overclock seconds", String(a.boost.duration), String(b.boost.duration)), ("Overclock cooldown", String(a.boost.cooldown), String(b.boost.cooldown)), ("Overclock Operations", "\(a.boost.opsFactor)×", "\(b.boost.opsFactor)×"), ("Overclock Cycles", "\(a.boost.cyclesFactor)×", "\(b.boost.cyclesFactor)×"),
            ("Research price", a.research.baseCost, b.research.baseCost), ("Research seconds", String(a.research.seconds), String(b.research.seconds)), ("Research levels", String(a.research.limit), String(b.research.limit)), ("Research bonus", percent(a.research.bonusBps), percent(b.research.bonusBps)), ("\(name(a.research.feature)) unlocks at", a.research.unlock, b.research.unlock)
        ] + b.milestones.compactMap { m in a.milestones.first { $0.feature == m.feature }.map { ("\(name(m.feature)) unlocks at", $0.operations, m.operations) } }
        return pairs.filter { $0.1 != $0.2 }.map { "\($0.0): \($0.1) → \($0.2)" }
    }
    static func percent(_ bps: Int) -> String { bps % 100 == 0 ? "\(bps / 100)%" : "\(Double(bps) / 100)%" }
}

extension Amount {
    private static let units = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
    /// Three digits and a unit, rounded down, so a price never looks affordable when it is not.
    // @spec CLI-UI-003
    init(_ exact: String) {
        let whole = exact.split(separator: ".")[0]
        guard whole.count > 3 else { self.init(short: exact, exact: exact); return }
        let group = (whole.count - 1) / 3, lead = whole.count - group * 3, digits = whole.prefix(3)
        var short = String(digits.prefix(lead)), rest = digits.dropFirst(lead)
        while rest.last == "0" { rest = rest.dropLast() }
        if !rest.isEmpty { short += "." + rest }
        if group < Self.units.count { short += Self.units[group] } else { short = "\(digits.first!).\(digits.dropFirst())e\(whole.count - 1)" }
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
    // @spec CLI-UI-001, CLI-UI-002, CLI-UI-004, CLI-UI-005, CLI-UI-007, CLI-PLAY-006
    init(_ s: MachineState, _ rules: Rules, _ status: SaveStatus) throws {
        let c = rules.catalog, now = try rules.rate(s), rate = Amount(milli: now), cycles = Amount(s.cycles), operations = Amount(s.operations)
        var helps: Set<Item> = []
        let upgrades: [Upgrade] = try [Item.core, .memory].map { item in
            let q = try rules.offer(s, Move(kind: "buy", item: item.rawValue)), level = item == .core ? s.cores : s.memory
            guard let price = q.price, let after = q.rates?.operationsMilli else { return Upgrade(item: item, level: level, price: Amount("0"), rateAfter: rate, change: Amount("0"), available: false, spoken: "\(Words.name(item.rawValue)), level \(level). 0 Cycles. Highest level reached.") }
            let more = Digits.subtract(after, now), change = Amount(milli: more), canPay = Digits.atLeast(s.cycles, price)
            if more != "0" { helps.insert(item) }
            return Upgrade(item: item, level: level, price: Amount(price), rateAfter: Amount(milli: after), change: change, available: canPay,
                spoken: "\(Words.name(item.rawValue)), level \(level). Costs \(price) Cycles. " + (more == "0" ? "Adds nothing until the other part grows." : "Adds \(change.spoken) Operations per second.") + (canPay ? "" : " You need more Cycles."))
        }
        // The part that raises production when it grows is the one holding it back. If neither does, both are.
        let limiting: Item = helps == [.memory] ? .memory : .core, balanced = helps.isEmpty
        let limitingText = balanced ? "Core and Memory are balanced" : limiting == .core ? "Core is the limit" : "Memory is the limit"
        let goals = ([(c.research.feature, c.research.unlock)] + c.milestones.map { ($0.feature, $0.operations) }).filter { g in !s.unlocks.contains { $0.feature == g.0 } }
        let next = goals.min { !Digits.atLeast($0.1, $1.1) }.map { "\(Words.name($0.0)) at \(Words.grouped($0.1)) Operations" }
        let unlocks = s.unlocks.map { UnlockRow(feature: $0.feature, source: $0.source == $0.feature ? "Reached in this machine" : "From \($0.source.split(separator: ".").joined(separator: " "))") }

        let boosted = s.boost.map { s.tick < $0.endTick } ?? false, ready = s.tick >= s.cooldownUntil
        let overclock = Overclock(active: boosted, ready: ready, seconds: boosted ? s.boost!.endTick - s.tick : max(0, s.cooldownUntil - s.tick), text: "\(c.boost.opsFactor)× Operations and \(c.boost.cyclesFactor)× Cycles for \(c.boost.duration) s")
        var research: Research?
        if s.unlocks.contains(where: { $0.feature == c.research.feature }) {
            let q = try rules.offer(s, Move(kind: "startResearch", item: c.research.feature)), name = Words.name(c.research.feature)
            // While one level runs the engine refuses another, so ask for the price without it.
            var idle = s; if let j = s.job { idle.researchLevel = j.level; idle.job = nil }
            let price = try q.price ?? rules.offer(idle, Move(kind: "startResearch", item: c.research.feature)).price
            research = Research(name: name, level: s.researchLevel, price: price.map { Amount($0) }, running: s.job.map { $0.dueTick - s.tick }, bonus: "+\(Words.percent(c.research.bonusBps)) production", available: q.price.map { Digits.atLeast(s.cycles, $0) } ?? false, repeating: s.repeatCeiling)
        }
        self.init(cycles: cycles, operations: operations, rate: rate, limiting: limiting, limitingText: limitingText, limitingShape: balanced ? "equal.circle" : limiting == .core ? "cpu" : "memorychip", balance: Double(s.cores * c.coreRate) / Double(s.memory * c.memoryRate), nextMilestone: next, upgrades: upgrades, unlocks: unlocks, overclock: overclock, research: research, spoken: [
            "cycles": "\(cycles.spoken) Cycles", "operations": "\(operations.spoken) Operations", "rate": "\(rate.spoken) Operations per second", "limiting": limitingText, "nextMilestone": next.map { "Next: \($0)" } ?? "Every goal is reached",
            "overclock": boosted ? "Overclock is running, \(overclock.seconds) seconds left" : ready ? "Overclock is ready. \(overclock.text)" : "Overclock is ready in \(overclock.seconds) seconds", "status": "Save status: \(status.rawValue)"
        ])
    }
}

extension CircuitMotion {
    // @spec CLI-UI-006, CLI-UI-011
    public init(reduceMotion: Bool, lowPower: Bool) { self.init(movesSignals: !reduceMotion, framesPerSecond: lowPower ? 15 : 60, showsStatus: true) }
}

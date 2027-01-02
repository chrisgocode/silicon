import Foundation

// The levels of a season, which the goals of Daily fill. The engine counts and pays. This file finds the words and the color of the material.

/// One level on the page of the season, or a reward after the last one.
public struct SeasonLevel: Sendable, Equatable {
    public enum Standing: Sendable, Equatable { case ahead, waits, taken }
    public enum Reward: Sendable, Equatable { case cycles, insights, medal }
    /// `text` is the amount. It is empty for a medal and for what was taken, because the save does not keep it.
    public var at: Int, reward: Reward, text: String, standing: Standing, spoken: String
}
/// A season whose last level was reached.
public struct SeasonMedal: Sendable, Equatable { public var number: Int, material: String, name: String; public var spoken: String { "\(name) medal, season \(number)" } }
public struct SeasonPage: Sendable, Equatable {
    public var closed: String? = nil
    /// The material by its ID and by its name.
    public var material = "", name = ""
    /// The level reached, and how many goals of the next one, or of the next reward after the last level, are finished.
    public var level = 0, last = 0, have = 0, need = 1
    /// Seconds until the season ends.
    public var left = 0
    public var rows: [SeasonLevel] = [], medals: [SeasonMedal] = []
    public var share: Double { last == 0 ? 0 : Double(level) / Double(last) }
    public var full: Bool { level == last }
    public var waiting: [SeasonLevel] { rows.filter { $0.standing == .waits } }
    /// The row with which the list opens.
    // @spec CLI-PASS-010
    public var opens: Int { waiting.first?.at ?? (full ? rows.last?.at ?? last : max(1, level)) }
    public var next: String { let more = need - have; return "\(more) \(more == 1 ? "goal" : "goals") to \(full ? "more Cycles" : "level \(level + 1)")" }
    /// “14 days left”, and hours on the last day.
    public var days: String { left >= 86_400 ? "\(left / 86_400) \(left < 172_800 ? "day" : "days") left" : span(left) + " left" }
    var daysSpoken: String { left >= 86_400 ? days : Words.span(left) + " left" }
    public var spoken: String { "\(name) season. Level \(level) of \(last). \(next). \(daysSpoken)." }
}
/// The colors of a material: one for surfaces and a lighter one for text.
public enum Material {
    static let hues: [String: (main: Int, light: Int)] = [
        "copper": (0xe58a54, 0xffc59a), "cobalt": (0x5b94ff, 0xb9d8ff), "jade": (0x45c48c, 0xa8f0cf), "gold": (0xf2b632, 0xffe08a), "ruby": (0xf2607f, 0xffb8c6), "amethyst": (0xb37bff, 0xdcc4ff),
        "amber": (0xff9a2e, 0xffd092), "silver": (0xaebbd0, 0xeaf0f8), "emerald": (0x3ccf6e, 0xaef2c2), "coral": (0xff8270, 0xffc6bc), "opal": (0x86ddd6, 0xd9f9f4), "titanium": (0x9a9fb8, 0xd5d8ea)
    ]
    // @spec CLI-PASS-015
    static func hue(_ item: String) -> (main: Int, light: Int) { hues[item] ?? (0xc097ff, 0xe0ccff) }
}
extension NetworksCatalog.Pass {
    /// The goals that are finished when a level is complete, for each level.
    var ends: [Int] { var sum = 0; return levels.flatMap { Array(repeating: $0.goals, count: $0.count) }.map { sum += $0; return sum } }
    func level(_ goals: Int) -> Int { ends.prefix { $0 <= goals }.count }
    func material(_ number: Int) -> Material { materials[(number - 1) % materials.count] }
    func name(_ item: String) -> String { materials.first { $0.item == item }?.name ?? Words.name(item) }
}
extension Desk {
    // @spec CLI-PASS-002, CLI-PASS-005, CLI-PASS-006, CLI-PASS-007, CLI-PASS-009, CLI-PASS-013, CLI-PASS-014
    func season() -> SeasonPage {
        var page = SeasonPage()
        guard let rules = c.pass, let p = n.pass else { return page }
        page.medals = p.medals.map { let m = rules.material($0); return SeasonMedal(number: $0, material: m.item, name: m.name) }
        let ends = rules.ends, m = rules.material(p.number), last = ends.count
        (page.material, page.name, page.last) = (m.item, m.name, last)
        guard let weeks = p.weeks, let shift = n.daily?.shift, let worth = value else { page.closed = "Every goal of Daily fills a level of the season, and levels bring rewards."; return page }
        let week = 604_800; page.left = weeks * week - (s.tick + shift) % week
        // A season that began in the middle of a week counts the end of that week as well.
        page.level = rules.level(p.goals); let before = page.level == 0 ? 0 : ends[page.level - 1]
        let after = p.goals - ends[last - 1], extras = max(0, after / rules.extra)
        (page.have, page.need) = page.full ? (after % rules.extra, rules.extra) : (p.goals - before, ends[page.level] - before)
        let row = { (at: Int) in
            let waits = p.rewards.first { $0.at == at }, gems = waits.map { $0.insights != nil } ?? (at < last && at % rules.every == 0), reward: SeasonLevel.Reward = at == last ? .medal : gems ? .insights : .cycles
            let standing: SeasonLevel.Standing = waits != nil ? .waits : at <= (at > last ? last + extras : page.level) ? .taken : .ahead
            let text = standing == .taken || at == last ? "" : gems ? Words.grouped(String(waits?.insights ?? worth.insights)) : Amount(milli: waits?.cycles ?? worth.cycles).short
            let what = at == last ? "\(m.name) medal" : text.isEmpty ? gems ? "Insights" : "Cycles" : "\(text) \(!gems ? "Cycles" : text == "1" ? "Insight" : "Insights")"
            return SeasonLevel(at: at, reward: reward, text: text, standing: standing, spoken: (at > last ? "Reward after level \(last). " : "Level \(at). ") + what + (standing == .taken ? ", taken." : standing == .waits ? ", ready." : "."))
        }
        // What was collected after the last level is gone. The next one always stands at the end.
        page.rows = (1...last).map(row) + (page.full ? p.rewards.filter { $0.at > last }.map { row($0.at) } + [row(last + extras + 1)] : [])
        return page
    }
    // @spec CLI-PASS-001, CLI-PASS-002, CLI-HUB-008
    func tile(_ page: SeasonPage) -> HubTile {
        if page.closed != nil, let rules = c.daily { return closed(.season, rules.opener(Growth(c), s)) }
        let line = "\(page.name), level \(page.level)", ready = !page.waiting.isEmpty
        var tile = HubTile(system: .season, name: "Season", line: line, share: page.share, ready: ready, spoken: "Season\(ready ? ", a reward is ready" : ""). \(line) of \(page.last). \(page.daysSpoken).")
        tile.more = page.days; tile.material = page.material
        return tile
    }
}
/// What a season brought by itself. Cycles are in thousandths.
struct Seasonal: Sendable, Equatable {
    var level: Int?, paid = "0", insights = 0, rewards = 0, over: (item: String, level: Int)?
    static func == (a: Seasonal, b: Seasonal) -> Bool { a.level == b.level && a.paid == b.paid && a.insights == b.insights && a.rewards == b.rewards && a.over?.item == b.over?.item && a.over?.level == b.over?.level }
    mutating func add(_ e: Rules.Effect) {
        if e.kind == "passLevel" { level = e.level }
        // What the player collected shows on the page.
        if e.kind == "passReward", e.sourceId.hasPrefix("daily.") { rewards += 1; paid = Digits.plus(paid, e.cyclesMilli ?? "0"); insights += e.insights ?? 0 }
        // The level of a season that ended stands with its end.
        if e.kind == "passEnded" { over = (e.targetId, e.level ?? 0); level = nil }
    }
    // @spec CLI-PASS-011, CLI-PASS-012
    var reached: String? { level.map { "Season level \($0)" } }
    var week: String? { rewards == 0 ? nil : "Season rewards · " + Words.rewards(paid, insights) }
    func ended(_ c: NetworksCatalog?) -> String? { over.map { "\(c?.pass?.name($0.item) ?? Words.name($0.item)) season over · Level \($0.level)" } }
}
extension Words {
    /// Cycles in thousandths and Insights, as far as there are any.
    static func rewards(_ cycles: String, _ insights: Int) -> String { ((cycles == "0" ? [] : ["+\(Amount(milli: cycles).short) Cycles"]) + (insights == 0 ? [] : ["+" + Words.insights(insights)])).joined(separator: " · ") }
}
extension SeasonPage {
    /// What one tap would pay, in one line.
    // @spec CLI-PASS-008
    static func collected(_ p: MachineState.Networks.Pass) -> String { "Collected " + Words.rewards(p.rewards.reduce("0") { Digits.plus($0, $1.cycles ?? "0") }, p.rewards.reduce(0) { $0 + ($1.insights ?? 0) }) }
}

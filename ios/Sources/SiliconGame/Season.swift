import Foundation

// The levels of a season, which XP fills, or under rule 12 the goals of Daily. The engine counts and pays, and the list says everything that makes one season different from another.
// Nothing here or on the page names a season, a level or a reward of its own, so a new season needs no new app.

/// One level on the page of the season, or a reward after the last one.
public struct SeasonLevel: Sendable, Equatable {
    public enum Standing: Sendable, Equatable { case ahead, waits, taken }
    public enum Reward: Sendable, Equatable { case cycles, insights, medal }
    /// `text` is the amount. It is empty for a medal and for what was taken, because the save does not keep it.
    public var at: Int, reward: Reward, text: String, standing: Standing, spoken: String
}
/// A season whose last level was reached.
public struct SeasonMedal: Sendable, Equatable { public var number: Int, name: String, look: SeasonLook; public var spoken: String { "\(name) medal, season \(number)" } }
public struct SeasonPage: Sendable, Equatable {
    public var closed: String? = nil
    public var name = "", look = SeasonLook.plain
    /// The level reached, and how much of the next one, or of the next reward after the last level, is done: XP, or goals under rule 12.
    public var level = 0, last = 0, have = 0, need = 1, earns = false
    /// Seconds until the season ends. Before Daily brings the calendar the season has all its weeks.
    public var left = 0, weeks: Int?
    /// What a player can do now for XP.
    public var ways: [SeasonWay] = []
    /// What comes again and again after the last level.
    public var beyond = SeasonLevel.Reward.cycles
    public var rows: [SeasonLevel] = [], medals: [SeasonMedal] = []
    /// Under rule 12 the share of all levels, and with XP that of the present one.
    public var share: Double { last == 0 ? 0 : earns ? Double(have) / Double(need) : Double(level) / Double(last) }
    public var full: Bool { level == last }
    public var waiting: [SeasonLevel] { rows.filter { $0.standing == .waits } }
    /// The row with which the list opens.
    // @spec CLI-PASS-010
    public var opens: Int { waiting.first?.at ?? (full ? rows.last?.at ?? last : max(1, level)) }
    public var next: String { let more = need - have; return "\(more) \(earns ? "XP" : more == 1 ? "goal" : "goals") to \(full ? beyond == .insights ? "more Insights" : "more Cycles" : "level \(level + 1)")" }
    /// “14 days left”, and hours on the last day.
    public var days: String { if let weeks { return "\(weeks) weeks left" }; return left >= 86_400 ? "\(left / 86_400) \(left < 172_800 ? "day" : "days") left" : span(left) + " left" }
    var daysSpoken: String { weeks != nil || left >= 86_400 ? days : Words.span(left) + " left" }
    public var spoken: String { "\(name) season. Level \(level) of \(last). \(next). \(daysSpoken)." }
}
/// One line of the list that says what gives XP.
public struct SeasonWay: Sendable, Equatable { public var name: String, xp: Int; public var spoken: String { "\(name), \(xp) XP" } }
/// The colors of a season: one for surfaces and a lighter one for text.
public struct SeasonLook: Sendable, Equatable {
    public var main: Int, light: Int
    /// The colors of Insights, for a list without seasons.
    public static let plain = SeasonLook(main: 0xc097ff, light: 0xe0ccff)
    // @spec CLI-PASS-015
    static func of(_ s: NetworksCatalog.Pass.Season) -> SeasonLook { .init(main: Int(s.color, radix: 16) ?? plain.main, light: Int(s.light, radix: 16) ?? plain.light) }
}
extension NetworksCatalog.Pass {
    func season(_ item: String) -> Season? { seasons.first { $0.item == item } }
    /// What gives XP now, in the order of the list.
    // @spec CLI-XP-008
    func ways(_ c: Growth, _ s: MachineState) -> [SeasonWay] {
        let met = { (step: String) in c.gate(step, s)?.closed == false }
        return (gains ?? []).compactMap { g in
            guard g.until.map(met) != true, let now = g.amounts.last(where: { met($0.from) }) else { return nil }
            // Every Challenge is done once.
            if g.item == "challenges", let n = s.networks, let all = c.networks?.challenges.count, n.challengesDone.count >= all { return nil }
            return .init(name: now.count == 1 ? g.name : "\(now.count) \(g.name)", xp: g.xp)
        }
    }
    func track(_ item: String) -> Track? { season(item).flatMap { s in tracks.first { $0.item == s.track } } }
}
extension NetworksCatalog.Pass.Track {
    /// The XP or the goals that are there when a level is complete, for each level.
    var ends: [Int] { var sum = 0; return levels.map { sum += $0.takes; return sum } }
    /// What a level pays, or a reward after the last one.
    func reward(_ at: Int) -> NetworksCatalog.Pass.Reward { at <= levels.count ? levels[at - 1].free : extra.free }
}
extension NetworksCatalog.Pass.Reward { var kind: SeasonLevel.Reward { medal == true ? .medal : steps != nil ? .insights : .cycles } }
extension Desk {
    // @spec CLI-PASS-002, CLI-PASS-005, CLI-PASS-006, CLI-PASS-007, CLI-PASS-009, CLI-PASS-013, CLI-PASS-014
    func season() -> SeasonPage {
        var page = SeasonPage()
        guard let rules = c.pass, let p = n.pass, let season = rules.season(p.item), let track = rules.track(p.item) else { return page }
        page.medals = p.medals.compactMap { m in rules.season(m.item).map { SeasonMedal(number: m.number, name: $0.name, look: .of($0)) } }
        let ends = track.ends, last = ends.count
        (page.name, page.look, page.last, page.beyond) = (season.name, .of(season), last, track.extra.free.kind)
        page.earns = rules.gains != nil; page.ways = rules.ways(Growth(c), s)
        let open = rules.from.map { Growth(c).gate($0, s)?.closed == false } ?? (p.weeks != nil)
        guard open, let worth = value else { page.closed = page.earns ? "Playing earns XP. XP fills the levels of a season, and levels bring rewards." : "Every goal of Daily fills a level of the season, and levels bring rewards."; return page }
        let week = 604_800; if let weeks = p.weeks, let shift = n.daily?.shift { page.left = weeks * week - (s.tick + shift) % week } else { page.weeks = track.weeks }
        // A season that began in the middle of a week counts the end of that week as well.
        let points = p.xp ?? p.goals ?? 0
        page.level = ends.prefix { $0 <= points }.count; let before = page.level == 0 ? 0 : ends[page.level - 1]
        let more = track.extra.takes, after = points - ends[last - 1], extras = max(0, after / more)
        (page.have, page.need) = page.full ? (after % more, more) : (points - before, ends[page.level] - before)
        let row = { (at: Int) in
            let waits = p.rewards.first { $0.at == at }, rule = track.reward(at), now = worth.now(rule)
            let reward = waits.map { $0.insights == nil ? .cycles : .insights } ?? rule.kind, gems = reward == .insights
            let standing: SeasonLevel.Standing = waits != nil ? .waits : at <= (at > last ? last + extras : page.level) ? .taken : .ahead
            let text = standing == .taken || reward == .medal ? "" : gems ? Words.grouped(String(waits?.insights ?? now?.insights ?? 0)) : Amount(milli: waits?.cycles ?? now?.cycles ?? "0").short
            let what = reward == .medal ? "\(season.name) medal" : text.isEmpty ? gems ? "Insights" : "Cycles" : "\(text) \(!gems ? "Cycles" : text == "1" ? "Insight" : "Insights")"
            return SeasonLevel(at: at, reward: reward, text: text, standing: standing, spoken: (at > last ? "Reward after level \(last). " : "Level \(at). ") + what + (standing == .taken ? ", taken." : standing == .waits ? ", ready." : "."))
        }
        // What was collected after the last level is gone. The next one always stands at the end.
        page.rows = (1...last).map(row) + (page.full ? p.rewards.filter { $0.at > last }.map { row($0.at) } + [row(last + extras + 1)] : [])
        return page
    }
    // @spec CLI-PASS-001, CLI-PASS-002, CLI-HUB-008
    func tile(_ page: SeasonPage) -> HubTile {
        if page.closed != nil, let rules = c.daily { return closed(.season, c.pass?.from.map { Words.opener($0, Growth(c), s) } ?? rules.opener(Growth(c), s)) }
        let line = "\(page.name), level \(page.level)", ready = !page.waiting.isEmpty
        var tile = HubTile(system: .season, name: "Season", line: line, share: page.share, ready: ready, spoken: "Season\(ready ? ", a reward is ready" : ""). \(line) of \(page.last). \(page.daysSpoken).")
        tile.more = page.days; tile.look = page.look
        return tile
    }
}
/// What a season brought by itself. Cycles are in thousandths.
struct Seasonal: Sendable, Equatable {
    /// The XP of a stretch of play, from rule 13 on. What a new season already has comes after its turn.
    // @spec CLI-XP-002, CLI-XP-004
    static func earned(_ was: MachineState, _ now: MachineState) -> Int {
        guard let old = was.networks?.pass, let new = now.networks?.pass, let had = old.xp, let has = new.xp else { return 0 }
        return max(0, old.number == new.number ? has - had : has)
    }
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
    func ended(_ c: NetworksCatalog?) -> String? { over.map { "\(c?.pass?.season($0.item)?.name ?? Words.name($0.item)) season over · Level \($0.level)" } }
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

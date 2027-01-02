import Foundation

// Five goals for each day, and prizes for what was finished in a week. The engine deals, counts and pays. This file finds the words.

/// One goal of today as its row shows it.
public struct DailyGoal: Sendable, Equatable { public var kind: Item, icon: String, text: String, have: String, need: String, share: Double, finished: Bool, spoken: String }
/// One prize of the week. It is worth more with every step until its goal is finished, and waits with a fixed amount from then on.
public struct WeekPrize: Sendable, Equatable {
    public enum Standing: Sendable, Equatable { case ahead, waits, taken }
    /// `at` counts the goals that bring it. `insights` says what `text` counts.
    public var at: Int, text: String, insights: Bool, standing: Standing, spoken: String
}
public struct DailyPage: Sendable, Equatable {
    /// How many goals one row of the week holds, and how many rows there are.
    public static let row = 5, rows = 6
    public var closed: String? = nil, goals: [DailyGoal] = [], prizes: [WeekPrize] = []
    /// The Cycles that every goal pays now, and how many goals were finished this week.
    public var pays = "", done = 0
    /// Whether another kind of goal can take the place of one of these.
    public var swaps = false
    /// Seconds until new goals come and until a new week begins.
    public var day = 0, week = 0
    public var finished: Int { goals.filter(\.finished).count }
    public var squares: String { "\(min(done, Self.row * Self.rows)) of \(Self.row * Self.rows) goals done this week. A new week begins in \(Words.span(week))." }
}
extension MachineState {
    var daily: Networks.Daily? { networks?.daily }
}
extension NetworksCatalog.Daily {
    /// The stage that opens it, by its name.
    func opener(_ c: Growth, _ s: MachineState) -> String { from.hasSuffix(".1") ? Words.name(String(from.dropLast(2))) : c.gate(from, s)?.name ?? "" }
}
extension Desk {
    // @spec CLI-DAILY-002, CLI-DAILY-003, CLI-DAILY-004, CLI-DAILY-005, CLI-DAILY-007, CLI-DAILY-008, CLI-DAILY-009, CLI-DAILY-011, CLI-DAILY-016
    func daily() throws -> DailyPage {
        var page = DailyPage(); let book = Growth(c)
        guard let rules = c.daily, let d = n.daily, let worth else { return page }
        if book.gate(rules.from, s)?.closed == true { page.closed = "Daily has five goals for every day and prizes for the week."; return page }
        page.pays = Amount(milli: worth.pays).short
        page.goals = d.goals.map { g in
            let name = rules.kinds.first { $0.item == g.item }?.name ?? Words.name(g.item), made = ["spend", "operations"].contains(g.item), over = Digits.atLeast(g.done, g.need)
            let show = { (x: String) in made ? Amount(milli: x).short : Words.grouped(Digits.trim(String(x.dropLast(3)))) }
            let text = Words.goal(g.item, name, show(g.need)), have = show(g.done), need = show(g.need)
            return DailyGoal(kind: Item(g.item), icon: Art.goal(g.item), text: text, have: have, need: need, share: over ? 1 : Digits.share(g.done, of: g.need), finished: over, spoken: "\(text). " + (over ? "Done." : "\(have) of \(need). Pays \(page.pays) Cycles."))
        }
        page.done = d.done
        page.prizes = rules.prizes.map { p in
            let waits = d.prizes.first { $0.at == p.at }, now = waits ?? worth.prizes.first { $0.at == p.at }, gems = now?.insights != nil, standing: WeekPrize.Standing = waits != nil ? .waits : d.done >= p.at ? .taken : .ahead
            let text = now?.insights.map { Words.grouped(String($0)) } ?? now?.cycles.map { Amount(milli: $0).short } ?? "", what = "\(text) \(!gems ? "Cycles" : now?.insights == 1 ? "Insight" : "Insights")"
            return WeekPrize(at: p.at, text: text, insights: gems, standing: standing, spoken: "Prize for \(p.at == 1 ? "the first goal" : "\(p.at) goals"). " + (standing == .taken ? "Taken." : standing == .waits ? "\(what), ready." : "\(what)."))
        }
        if let shift = d.shift { let day = 86_400, at = s.tick + shift; page.day = day - at % day; page.week = 7 * day - at % (7 * day) }
        if let open = page.goals.first(where: { !$0.finished }) { page.swaps = try machine.quote(Move(kind: "swapGoal", item: open.kind.rawValue)).reason == nil }
        return page
    }
    // @spec CLI-DAILY-002, CLI-DAILY-003, CLI-HUB-008
    func tile(_ page: DailyPage) -> HubTile {
        if page.closed != nil, let rules = c.daily { return closed(.daily, rules.opener(Growth(c), s)) }
        let line = "\(page.finished) of \(page.goals.isEmpty ? c.daily?.goals ?? 0 : page.goals.count) today", ready = page.prizes.contains { $0.standing == .waits }
        var tile = HubTile(system: .daily, name: "Daily", line: line, ready: ready, spoken: "Daily\(ready ? ", a prize is ready" : ""). \(line).")
        tile.goals = page.goals.isEmpty ? Array(repeating: false, count: c.daily?.goals ?? 0) : page.goals.map(\.finished)
        return tile
    }
}
/// Goals and prizes that were finished and paid by themselves. Cycles are in thousandths.
struct Dailies: Sendable, Equatable {
    var goals = 0, cycles = "0", prizes = 0, paid = "0", insights = 0
    mutating func add(_ e: Rules.Effect) {
        if e.kind == "goalFinished" { goals += 1; cycles = Digits.plus(cycles, e.cyclesMilli ?? "0") }
        // A prize that the player opened shows on the page.
        if e.kind == "prize", e.sourceId.hasPrefix("daily.") { prizes += 1; paid = Digits.plus(paid, e.cyclesMilli ?? "0"); insights += e.insights ?? 0 }
    }
    // @spec CLI-DAILY-014, CLI-DAILY-015
    var done: String? { goals == 0 ? nil : "\(goals == 1 ? "Goal" : "\(goals) goals") done · +\(Amount(milli: cycles).short) Cycles" }
    var week: String? { prizes == 0 ? nil : (["Prizes of the week"] + (paid == "0" ? [] : ["+\(Amount(milli: paid).short) Cycles"]) + (insights == 0 ? [] : ["+" + Words.insights(insights)])).joined(separator: " · ") }
}
extension Words {
    /// What to do for a goal of this kind. A kind that the app has never heard of has the name of its catalog.
    // @spec CLI-DAILY-004, CLI-DAILY-017
    static func goal(_ kind: String, _ name: String, _ amount: String) -> String {
        let one = amount == "1", many = { (what: String) in one ? what : what + "s" }
        return switch kind {
        case "parts": "Buy \(amount) \(many("part"))"
        case "overclocks": one ? "Overclock once" : "Overclock \(amount) times"
        case "projects": "Finish \(amount) \(many("project"))"
        case "steps": one ? "Reach a new step" : "Reach \(amount) new steps"
        case "spend": "Spend \(amount) Cycles"
        case "tasks": "Finish \(amount) \(many("job"))"
        case "upgrades": "Buy \(amount) \(many("upgrade"))"
        case "operations": "Make \(amount) Operations"
        case "companions": "Gain \(amount) companion \(many("level"))"
        case "climbs": "Climb \(amount) outpost \(many("stage"))"
        default: "\(name) · \(amount)"
        }
    }
    /// Why a goal or a prize that was on screen is not there any more.
    static func gone(_ kind: String) -> String { kind == "openPrize" ? "A new week began. The prize was paid to you." : kind == "collectPass" ? "A new week began. The rewards were paid to you." : "The goals have changed." }
}
/// Whole seconds from a moment to the next Monday at midnight where the device is. A week in which the clocks go back is longer, and the engine takes seven days at most.
// @spec CLI-DAILY-001
func untilMonday(_ now: Date, _ zone: TimeZone = .current) -> Int {
    var days = Calendar(identifier: .gregorian); days.timeZone = zone
    let next = days.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0, second: 0, weekday: 2), matchingPolicy: .nextTime) ?? now
    return min(604_800, max(0, Int(next.timeIntervalSince(now).rounded(.up))))
}
extension Store {
    /// Starts Daily as soon as this save can, without asking.
    // @spec CLI-DAILY-001
    func startDaily() {
        guard record.state.networks?.daily.map({ $0.shift == nil }) == true, waitsForDaily else { return }
        _ = try? tap(Move(kind: "startDaily", number: untilMonday(environment.clock.wall)))
    }
}

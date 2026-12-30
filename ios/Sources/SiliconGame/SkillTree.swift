import Foundation

// What the screen needs to know about steps and skills, rule version 4. Names and the shape of the tree come from the catalog, and every number from the engine.

/// The row below Designs that opens the skill tree.
public struct SkillsRow: Sendable, Equatable { public var insights: Int, affordable: Bool, isNew: Bool, text: String, spoken: String
    /// All Insights ever earned.
    var earned = 0
}
/// One value that learning or swapping changes. `before` and `after` are exactly what the engine's quote says.
public struct Change: Sendable, Equatable {
    /// Rates are in thousandths, times in seconds, strength in basis points, and prices and research time in millionths of what is left.
    public enum Value: String, Sendable, CaseIterable { case operations, cycles, away, awaySeconds, overclock, overclockSeconds, partPrices, researchTime
        /// From rule 5 on: how many jobs run at once, and the factors of their pay and their speed in millionths.
        case taskSlots, taskPay, taskWork
    }
    public var value: Value, before: String, after: String, text: String
    /// The same in three pieces, for a line that shows the two values beside each other.
    public var name: String, was: String, now: String
    /// Less than before, or more where less is better.
    // @spec CLI-UI-123
    public var worse: Bool { before != after && Digits.atLeast(before, after) != [.partPrices, .researchTime].contains(value) }
}
/// Exchanges a learned skill for another one of the same choice.
public struct Swap: Sendable, Equatable { public var replaces: Item, name: String
    /// Every skill to have afterwards, and what they cost together.
    var skills: [Item], cost: Int
    /// Whether the machine can swap now.
    public var ready: Bool
    /// The stage that brings the next swap, if one is left.
    public var next: String?
}
public enum SkillStanding: Sendable, Equatable {
    case learned, available, missing(insights: Int), needsAbove, notChosen
    /// What the machine needs first, such as a finished project.
    case needsFirst(String)
}
public struct SkillRow: Sendable, Equatable {
    public var item: Item, name: String, about: String, cost: Int, standing: SkillStanding, status: String
    /// Only for a skill that can be learned or swapped in now.
    public var changes: [Change]
    /// When the machine will act, or how many projects run at once.
    public var note: String?
    /// The question before learning one of two. Missing where one tap is enough.
    public var question: String?
    var forfeited: [Item] = []
    /// Only for a skill that was not chosen.
    public var swap: Swap? = nil
    public var spoken: String
    /// What it does, for the screen.
    public var brief = ""
    /// Under rule 5: every skill still missing on the way to this one, with it, what they cost together, and what it opens. `ends` says that the path ends here.
    public var way: [Item] = [], wayCost = 0, opens: [String] = [], ends = false
    /// What the key says while another skill comes first, and the page of the Hub that a learned skill leads to.
    public var toward: String? = nil, leads: HubSystem? = nil
}
/// One place of a branch. `heading` is there when it holds a choice.
public struct SkillPlace: Sendable, Equatable { public var skills: [SkillRow], heading: String? }
/// The switches for automatic orders. `text` says what the machine will do with them.
public struct OrdersPanel: Sendable, Equatable {
    public static let reserves = [0, 1000, 2500, 5000, 7500]
    public var settings: OrderSettings, text: String
    /// Which place of the branch, counted from 0, holds the skill that the settings belong to.
    public var place: Int
}
public struct SkillBranch: Sendable, Equatable { public var id: String, name: String, learned: Int, skills: Int, spoken: String, places: [SkillPlace], orders: OrdersPanel?
    /// The step that opens the branch, while it is closed.
    public var closed: String? = nil
    public var canLearn: Bool { places.contains { $0.skills.contains { $0.standing == .available } } }
}
public struct SkillTree: Sendable, Equatable {
    /// `next` is the next step that pays, or missing if none does.
    public var insights: Int, next: String?, branches: [SkillBranch], open: String
    /// Why settings that the player had begun are gone.
    public var message: String?
    /// The next step that pays, for the screen, and how many Insights it pays.
    public var nextBrief = "", nextInsights = 0
    /// Whether a branch of these rules splits into two paths. The board then grows out of the processor.
    public var splits = false
}
/// The stage a machine is in, with its step where it has several.
public struct StageLine: Sendable, Equatable { public var text: String, spoken: String }
/// One level that runs now.
public struct RunningProject: Sendable, Equatable { public var feature: String, name: String, level: Int, seconds: Int, spoken: String }

/// What the player looks at in the open tree. None of it is in the game until it is confirmed.
struct TreeView {
    var branch: String?, orders: OrderSettings?, message: String?
}

/// One machine and the skills of its rules. The engine says what can be learned and what that changes.
struct Skills {
    let s: MachineState, c: SkillsCatalog, rules: Rules
    typealias Skill = SkillsCatalog.Skill
    /// The places that hold a skill, from the first one of its branch down to its own.
    private func way(to item: String) -> [[Skill]] {
        for b in c.tree { if let depth = b.places.firstIndex(where: { $0.contains { $0.item == item } }) { return Array(b.places[...depth]) } }
        return []
    }
    /// The skills of the first place on the way where nothing is learned yet.
    private func above(_ way: [[Skill]]) -> [String] { way.dropLast().first { !$0.contains { s.knows($0.item) } }?.map(\.name) ?? [] }
    private func cost(_ skill: Skill) -> Int { s.skills.first { $0.item == skill.item }?.cost ?? skill.cost }

    // MARK: Learning

    // @spec CLI-UI-088, CLI-TREE-021
    private func standing(_ skill: Skill, _ q: Rules.Quote?) -> SkillStanding {
        let way = way(to: skill.item)
        if s.knows(skill.item) { return .learned }
        if way.last!.contains(where: { s.knows($0.item) }) { return .notChosen }
        guard let q else { return .needsAbove }
        if q.after != nil { return .available }
        return q.reason == "insufficientInsights" ? .missing(insights: skill.cost - s.spendable) : .needsFirst(Words.needs(skill, c))
    }
    /// What the engine says about learning a skill, if the tree lets the player ask.
    private func quote(_ skill: Skill) throws -> Rules.Quote? {
        let way = way(to: skill.item)
        guard !way.last!.contains(where: { s.knows($0.item) }), way.count < 2 || way[way.count - 2].contains(where: { s.knows($0.item) }) else { return nil }
        return try rules.quote(s, Move(kind: "learn", item: skill.item))
    }
    /// The exchange that brings in a skill of a choice already made, and what it changes. Missing if it never can.
    // @spec CLI-UI-092, CLI-UI-093, CLI-UI-096, CLI-UI-122
    private func swap(_ skill: Skill) throws -> (swap: Swap, quote: Rules.Quote?)? {
        guard let rival = way(to: skill.item).last!.first(where: { s.knows($0.item) }) else { return nil }
        let all = c.tree.flatMap(\.places).joined().filter { $0.item == skill.item || $0.item != rival.item && s.knows($0.item) }, next = c.stages.first { !s.has($0.feature) }.map { Words.name($0.feature) }
        var swap = Swap(replaces: Item(rival.item), name: rival.name, skills: all.map { Item($0.item) }, cost: all.reduce(0) { $0 + cost($1) }, ready: false, next: next)
        guard s.rebuild else { return next == nil ? nil : (swap, nil) }
        let q = try rules.quote(s, Move(kind: "rebuild", skills: all.map(\.item)))
        guard q.after != nil else { return nil }
        swap.ready = true
        return (swap, q)
    }
    // @spec CLI-UI-081, CLI-UI-082, CLI-UI-083
    func summary() throws -> SkillsRow? {
        guard s.insights > 0 else { return nil }
        let left = s.spendable, can = try c.tree.contains { try $0.places.contains { try $0.contains { try $0.cost <= left && quote($0)?.after != nil } } }
        return SkillsRow(insights: left, affordable: can, isNew: false, text: Words.insights(left), spoken: "Skill tree. \(Words.insights(left)) to spend." + (can ? " You can learn a skill." : ""), earned: s.insights)
    }
    // @spec CLI-UI-088, CLI-UI-089, CLI-UI-090, CLI-UI-091, CLI-UI-106, CLI-UI-120
    func row(_ skill: Skill) throws -> SkillRow {
        let learn = try quote(skill), standing = standing(skill, learn), swap = standing == .notChosen ? try swap(skill) : nil, q = learn ?? swap?.quote, way = way(to: skill.item), others = way.last!.filter { $0.item != skill.item }.map(\.name), price = cost(skill)
        let status = switch standing {
        case .learned: "Learned"
        case .available: "Can be learned"
        case .missing(let n): "\(Words.insights(n)) missing"
        case .needsAbove: "Needs \(Words.either(above(way)))"
        case .notChosen: swap.map { $0.swap.ready ? "Can replace \($0.swap.name)" : "Not chosen. Next swap at \($0.swap.next!)" } ?? "Not chosen"
        case .needsFirst(let what): what
        }
        let plans = c.planSkill == skill.item, sooner = way.dropLast().contains { $0.contains { $0.effects.contains { $0.raises == "autoOverclock" } } }
        let about = skill.effects.map { $0.raises == "autoOverclock" && sooner ? "Overclock starts by itself more often while you are away" : Words.about($0.raises, $0.bonus, $0.grows) }.joined(separator: ". ") + (plans ? ". It also brings automatic research" : "")
        let changes = q.map { Change.all($0).filter { $0.before != $0.after } } ?? [], note = note(skill)
        let question = standing == .available && !others.isEmpty ? "Learn \(skill.name)? You can only choose one: \(Words.either([skill.name] + others))." : nil
        let spoken = ([skill.name, about, "\(standing == .learned ? "Cost" : "Costs") \(Words.insights(price))", status] + changes.map(\.text) + [note].compactMap { $0 }).map { $0 + "." }.joined(separator: " ")
        return SkillRow(item: Item(skill.item), name: skill.name, about: about, cost: price, standing: standing, status: status, changes: changes, note: note, question: question, forfeited: way.last!.filter { $0.item != skill.item }.map { Item($0.item) }, swap: swap?.swap, spoken: spoken,
            brief: (skill.effects.map { Brief.about($0.raises, $0.bonus, $0.grows) } + (plans ? ["Auto research"] : [])).joined(separator: ", "))
    }
    /// When the machine will act, or how many projects run at once.
    // @spec CLI-UI-090
    private func note(_ skill: Skill) -> String? {
        for e in skill.effects {
            switch e.raises {
            case "orders": return "It buys \(Words.every(e.bonus)) while you are away"
            case "autoOverclock": return "It starts \(Words.every(e.bonus)) while you are away"
            case "labs":
                let more = c.tree.flatMap(\.places).joined().filter { $0.item != skill.item && s.knows($0.item) }.flatMap(\.effects).filter { $0.raises == "labs" }.reduce(1 + e.bonus) { $0 + $1.bonus }
                return "\(more) projects run at once"
            default: continue
            }
        }
        return nil
    }

    // MARK: The tree

    // @spec CLI-UI-085, CLI-UI-086, CLI-UI-087, CLI-UI-106
    // @spec CLI-TREE-018
    func tree(_ view: TreeView) throws -> SkillTree {
        let ladder = c.ladder, next = ladder.dropFirst(s.steps).first { $0.insights > 0 }
        let branches = try c.tree.map { b in
            let places = try b.places.map { SkillPlace(skills: try $0.map(row), heading: $0.count > 1 ? "Choose one" : nil) }, learned = b.places.joined().filter { s.knows($0.item) }.count
            let branch = SkillBranch(id: b.branch, name: b.name, learned: learned, skills: b.places.joined().count, spoken: "", places: places, orders: orders(b, view.orders))
            return with(branch) { $0.spoken = "\(b.name). \(learned) \(learned == 1 ? "skill" : "skills") learned." + (branch.canLearn ? " You can learn a skill here." : "") }
        }
        return SkillTree(insights: s.spendable, next: next.map { "\($0.number > 1 ? $0.name : Words.name($0.stage)) at \(Words.goal($0.operations)) Operations pays \(Words.insights($0.insights))" }, branches: branches,
            open: branches.first { $0.id == view.branch }?.id ?? branches.first?.id ?? "", message: view.message,
            nextBrief: next.map { "\($0.number > 1 ? $0.name : Words.name($0.stage)) · \(Words.goal($0.operations))" } ?? "", nextInsights: next?.insights ?? 0)
    }
    /// The interval in force, which is the shortest of the learned ones.
    var interval: Int? {
        s.skills.compactMap { k in c.tree.flatMap(\.places).joined().first { $0.item == k.item }.flatMap { skill in zip(skill.effects, k.bonuses).filter { $0.0.raises == "orders" }.map(\.1).min() } }.min()
    }
    // @spec CLI-UI-098, CLI-UI-110
    private func orders(_ b: SkillsCatalog.Branch, _ draft: OrderSettings?) -> OrdersPanel? {
        guard let interval, let place = b.places.firstIndex(where: { $0.contains { s.knows($0.item) && $0.effects.contains { $0.raises == "orders" } } }) else { return nil }
        let o = draft ?? s.orders, buys = (o.designs ? ["designs"] : []) + (o.upgrades ? ["cheap upgrades"] : []) + (o.parts ? ["parts"] : []), when = Words.every(interval)
        let text = buys.isEmpty ? "Every switch is off, so nothing will be ordered."
            : "\(when.prefix(1).uppercased() + when.dropFirst()) while you are away, the machine buys \(buys.joined(separator: ", then ")), and \(o.reserveBps == 0 ? "may spend all your Cycles" : "keeps \(Words.percent(o.reserveBps)) of your Cycles")."
        return OrdersPanel(settings: o, text: text, place: place)
    }
}
private func with<T>(_ value: T, _ change: (inout T) -> Void) -> T { var v = value; change(&v); return v }

extension Change {
    /// Every value of a quote before and after the action, also those that stay the same.
    // @spec CLI-UI-089
    static func all(_ q: Rules.Quote) -> [Change] {
        guard let a = q.present?.rates, let b = q.rates, let before = q.before, let after = q.after else { return [] }
        let pairs: [(Value, String, String)] = [
            (.operations, a.operationsMilli, b.operationsMilli), (.cycles, a.cyclesMilli, b.cyclesMilli), (.away, before.away.rates.operationsMilli, after.away.rates.operationsMilli), (.awaySeconds, String(before.away.seconds), String(after.away.seconds)),
            (.overclock, String(before.overclock.opsBps), String(after.overclock.opsBps)), (.overclockSeconds, String(before.overclock.seconds), String(after.overclock.seconds)), (.partPrices, String(before.partPrices), String(after.partPrices)), (.researchTime, String(before.researchTime), String(after.researchTime))
        ]
        return pairs.map(change)
    }
    private static func change(_ v: Value, _ a: String, _ b: String) -> Change {
        let show: (String) -> String = switch v {
        case .operations, .cycles, .away: { Amount(milli: $0).short + " a second" }
        case .awaySeconds, .overclockSeconds: { Words.fine(Int($0)!) }
        case .overclock: { Words.factor(Int($0)!) + "×" }
        case .partPrices, .researchTime: { Words.left(Int($0)!) }
        case .taskSlots, .taskPay, .taskWork: { $0 }
        }
        let name = switch v { case .operations: "Operations"; case .cycles: "Cycles"; case .away: "Operations while away"; case .awaySeconds: "Paid time away"; case .overclock: "Strength of Overclock"; case .overclockSeconds: "Length of Overclock"; case .partPrices: "Part prices"; case .researchTime: "Research time"; case .taskSlots: "Jobs at once"; case .taskPay: "Pay of jobs"; case .taskWork: "Speed of jobs" }
        let text = a == b ? "\(name): still \(show(a))" : "\(name): \(show(b)) instead of \(show(a))", rate = [.operations, .cycles, .away].contains(v)
        let short = { (x: String) in rate ? Amount(milli: x).short : [.awaySeconds, .overclockSeconds].contains(v) ? fineSpan(Int(x)!) : v == .overclock ? "×" + Words.factor(Int(x)!) : show(x) }
        return Change(value: v, before: a, after: b, text: text, name: [.operations: "Ops/s", .cycles: "Cycles/s", .away: "Away Ops/s", .awaySeconds: "Paid time away", .overclock: "Overclock", .overclockSeconds: "Overclock time", .partPrices: "Part prices", .researchTime: "Lab time", .taskSlots: "Jobs at once", .taskPay: "Job pay", .taskWork: "Job speed"][v]!, was: short(a), now: short(b))
    }
}
extension Panel {
    // @spec CLI-UI-076, CLI-UI-077, CLI-UI-078, CLI-UI-079, CLI-UI-080, CLI-UI-102
    init(_ s: MachineState, _ c: SkillsCatalog, _ rules: Rules, _ status: SaveStatus, _ batch: Batch) throws {
        try self.init(s, c.shop, rules, status, batch)
        let ladder = c.ladder
        if let next = ladder.dropFirst(s.steps).first {
            var p = Progress(.init(feature: next.stage, operations: next.operations), s.operations)
            if next.number > 1 { p.text = next.name + p.text.dropFirst(Words.name(next.stage).count) }
            if next.insights > 0 { p.text += ", pays \(Words.insights(next.insights))"; p.insights = next.insights }
            p.step = next.number
            progress = p; nextMilestone = p.text
            spoken["nextMilestone"] = "Next: " + Words.aloud(p.text)
            if next.number > 1 { nextStage = ladder.dropFirst(s.steps).first { $0.number == 1 }.map { "Next stage: \(Words.name($0.stage)) at \(Words.goal($0.operations)) Operations" } }
        }
        if s.steps > 0, s.steps <= ladder.count { let name = ladder[s.steps - 1].name; stage = StageLine(text: name, spoken: "Stage: \(Words.aloud(name))") }
        skills = try Skills(s: s, c: c, rules: rules).summary()
        // @spec CLI-UI-119
        if let skill = c.plans, !s.knows(skill.item), plan != nil {
            plan!.needs = .init(item: Item(skill.item), name: skill.name)
            if plan!.locked { plan!.text = "Automatic research needs the skill \(skill.name)." }
        }
        // The goal that opens the skill tree is the first one that pays, which is not always the next one.
        // @spec CLI-UI-082
        if s.insights == 0, let pays = ladder.dropFirst(s.steps).first(where: { $0.insights > 0 }) {
            var p = Progress(.init(feature: pays.stage, operations: pays.operations), s.operations)
            p.step = pays.number; p.insights = pays.insights
            p.text = "\(Words.aloud(pays.name)) at \(Words.goal(pays.operations)) Operations, pays \(Words.insights(pays.insights))"
            firstAward = p
        }
        running = s.jobs.map { j in
            let name = rules.catalog.name(j.feature ?? ""), left = j.dueTick - s.tick
            return RunningProject(feature: j.feature ?? "", name: name, level: j.level, seconds: left, spoken: "\(name), level \(j.level), is ready in \(Words.span(left))")
        }
    }
}
extension ReturnSummary {
    /// Adds what the machine did by itself. The same absence is played once more to see it, because dividing an absence changes nothing.
    // @spec CLI-TIME-021, CLI-TIME-022, CLI-TIME-023
    mutating func add(_ was: MachineState, _ now: MachineState, _ seconds: Int, _ c: SkillsCatalog, _ rules: Rules) throws {
        if was.stateVersion == 4, now.steps > was.steps, now.insights > was.insights, now.steps <= c.ladder.count { steps = Words.reached(c.ladder[now.steps - 1], now.insights - was.insights) }
        var bought: [String: Int] = [:], starts = 0
        guard was.stateVersion == 4, !was.skills.isEmpty else { return }
        let run = try rules.run(was, [Entry(eventId: "away", deltaSeconds: seconds, activity: "away", action: .wait)]) { e in
            if e.sourceId.hasPrefix("auto.orders."), e.kind == "purchase" { bought[e.targetId, default: 0] += e.levels ?? 1 }
            if e.sourceId.hasPrefix("auto.overclock."), e.kind == "boostStarted" { starts += 1 }
        }
        guard case .complete(let end) = run, end == now else { return } // Another device played on, so this is not what happened.
        self.designs = c.designs.filter { bought[$0.item] != nil }.map(\.item)
        let designs = c.designs.filter { bought[$0.item] != nil }.map(\.name), more = designs.count - 3, upgrades = c.upgrades.reduce(0) { $0 + (bought[$1.item] ?? 0) }
        if !designs.isEmpty { orders.append("Built \(Words.list(designs.prefix(3) + (more > 0 ? ["\(more) more \(more == 1 ? "design" : "designs")"] : [])))") }
        for p in c.parts { if let n = bought[p.item] { orders.append("Bought \(Amount(String(n)).short) \(n == 1 ? Words.one(p.item) : Words.counted(p.item))") } }
        if upgrades > 0 { orders.append("Bought \(Words.grouped(String(upgrades))) upgrade \(upgrades == 1 ? "level" : "levels")") }
        if starts > 0 { overclocks = "Overclock ran \(starts == 1 ? "once" : "\(starts) times")" }
    }
}
extension Words {
    static func insights(_ n: Int) -> String { n == 1 ? "1 Insight" : "\(grouped(String(n))) Insights" }
    static func either(_ names: [String]) -> String { names.count < 2 ? names.joined() : names.dropLast().joined(separator: ", ") + " or " + names.last! }
    static func roman(_ n: Int) -> String {
        var left = n, out = ""
        for (value, sign) in [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] { while left >= value { out += sign; left -= value } }
        return out
    }
    /// A step is written as a Roman numeral, and read as a number.
    // @spec CLI-UI-079
    static func aloud(_ text: String) -> String {
        let numbers = Dictionary(uniqueKeysWithValues: (1...39).map { (roman($0), $0) })
        return text.split(separator: " ", omittingEmptySubsequences: false).map { word in numbers[String(word)].map { "step \($0)" } ?? String(word) }.joined(separator: " ")
    }
    /// A threshold with every digit while somebody would count them.
    static func goal(_ operations: String) -> String { operations.count < 10 ? grouped(operations) : Amount(operations).short }
    static func reached(_ rung: SkillsCatalog.Rung, _ paid: Int) -> String { "\(rung.name) reached" + (paid > 0 ? ", \(insights(paid))" : "") }
    static func every(_ seconds: Int) -> String { seconds == 3600 ? "once an hour" : "every \(span(seconds))" }
    /// Like `span`, with seconds.
    static func fine(_ seconds: Int, _ width: Duration.UnitsFormatStyle.UnitWidth = .wide) -> String { Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: width, maximumUnitCount: 2)) }
    /// What a machine needs before a skill has something to act on.
    // @spec CLI-UI-088
    static func needs(_ skill: SkillsCatalog.Skill, _ c: SkillsCatalog) -> String {
        for e in skill.effects {
            switch e.raises {
            case "doublings": return "Needs a part that has doubled"
            case "projects": return "Needs a finished research project"
            case "levels": return "Needs an upgrade"
            case "supply": if let from = c.parts.first(where: { $0.item == "supply" })?.from { return "Needs the stage \(name(from))" }
            default: continue
            }
        }
        return "Needs more of the machine"
    }
    /// What a new list with the same rules brings to a machine with skills.
    // @spec CAT-MIG-022
    static func news(_ a: SkillsCatalog, _ was: MachineState, _ b: SkillsCatalog, _ s: MachineState, factor: Int?) -> [String] {
        let old = a.tree.flatMap(\.places).joined(), all = b.tree.flatMap(\.places).joined()
        let new = all.filter { k in !old.contains { $0.item == k.item } }.map(\.name)
        let stronger = all.filter { k in
            guard s.knows(k.item), let before = old.first(where: { $0.item == k.item }) else { return false }
            let bonuses = was.skills.first { $0.item == k.item }?.bonuses ?? before.effects.map(\.bonus)
            return zip(k.effects, zip(before.effects, bonuses)).contains { now, then in
                (["orders", "autoOverclock"].contains(now.raises) ? now.bonus < then.1 : now.bonus > then.1) || (now.grows?.every ?? 0) < (then.0.grows?.every ?? 0)
            }
        }.map(\.name)
        // @spec CAT-MIG-025
        let learn = b.plans.flatMap { k in a.planSkill == nil && !s.knows(k.item) ? "Automatic research now needs the skill \(k.name)." + (s.plan == nil ? "" : " Yours keeps running.") : nil }
        let paid = b.ladder.prefix(was.steps).reduce(0) { $0 + $1.insights } - was.insights
        return news(a.shop, was, b.shop, s, further: nil, new: new, stronger: stronger, more: (factor.map { ["Your numbers are \(grouped(String($0))) times larger, because a later goal is higher now. Your progress stayed the same."] } ?? []) + (paid > 0 ? ["You received \(insights(paid))."] : []) + (learn.map { [$0] } ?? []), lost: learn != nil && s.plan == nil)
    }
}

// MARK: What the player does in the tree

extension Game {
    /// Opens the tree. Its Insights are then no longer news on this device.
    // @spec CLI-UI-084, CLI-UI-086
    public func openSkills() {
        guard case .skills = rules?.catalog, screen.state.insights > 0 else { return }
        treeOpen = true; seenInsights = max(seenInsights, screen.state.insights)
        Task { [store, seenInsights] in await store.saw(insights: seenInsights) }
        drawTree()
    }
    /// Leaves the tree. Changed settings for orders are saved now, as one decision.
    // @spec CLI-UI-099
    public func closeSkills() async {
        treeOpen = false; view.message = nil; screen.tree = nil
        await store.saw(insights: seenInsights)
        await saveOrders()
        await show()
    }
    // @spec CLI-UI-086
    public func show(branch: String) { view.branch = branch; drawTree() }
    /// Opens the branch of a skill, where the tree shows one at a time.
    // @spec CLI-UI-119
    public func show(skill: Item) { if let branch = screen.tree?.branches.first(where: { $0.places.contains { $0.skills.contains { $0.item == skill } } }) { show(branch: branch.id) } }
    // @spec CLI-UI-098, CLI-UI-099
    public func change(orders: OrderSettings) {
        if view.orders == nil { draftBase = orderBase }
        view.orders = orders
        drawTree()
    }
    func discardOrders() {
        view.orders = nil; draftBase = nil; reviewOrders = false; orderWriteFailed = false
        drawTree()
    }
    // @spec CLI-EDIT-022, CLI-EDIT-023, CLI-EDIT-024, CLI-EDIT-026
    func applyOrders(against displayed: Store.OrderBase? = nil) async {
        if let displayed, orderBase != displayed { reviewOrders = true; return }
        draftBase = displayed ?? orderBase
        reviewOrders = false
        orderWriteFailed = false
        await saveOrders()
        await show()
    }
    // @spec CLI-UI-099
    func saveOrders() async {
        if let savingOrders { return await savingOrders.value }
        guard let orders = view.orders, let expected = draftBase, !reviewOrders else { return }
        let work = Task { [store, courier] in
            #if DEBUG && os(iOS)
            let delay = beforeOrderWrite
            beforeOrderWrite = nil
            await delay?()
            #endif
            let outcome = try? await store.apply(orders, expected)
            guard store === self.store else { return }
            if outcome == .saved {
                if view.orders == orders { discardOrders() }
                await courier.sync(everything: false)
            } else {
                reviewOrders = true
                orderWriteFailed = outcome == .notSaved || outcome == nil
                await show()
            }
        }
        savingOrders = work
        await work.value
        savingOrders = nil
    }
    private func drawTree() {
        let tree = tree(screen.state)
        if tree != screen.tree { screen.tree = tree }
    }
    /// The open tree for this machine. What the player had begun is kept as far as it is still possible.
    // @spec CLI-UI-109
    func tree(_ s: MachineState) -> SkillTree? {
        guard let rules, case .skills(let c) = rules.catalog else { treeOpen = false; view = TreeView(); return nil }
        let skills = Skills(s: s, c: c, rules: rules)
        // @spec CLI-EDIT-012
        if skills.interval == nil, view.orders != nil {
            view.orders = nil; draftBase = nil; reviewOrders = false; orderWriteFailed = false
            view.message = "Auto orders are unavailable on this machine. Your draft was not applied."
        }
        guard treeOpen else { return nil }
        seenInsights = max(seenInsights, s.insights)
        return (try? skills.tree(view)) ?? screen.tree
    }
}
extension MachineState {
    /// Whether a learned skill places orders under these rules.
    func knowsOrders(_ rules: Rules?) -> Bool { if let rules, case .skills(let c) = rules.catalog { Skills(s: self, c: c, rules: rules).interval != nil } else { false } }
}

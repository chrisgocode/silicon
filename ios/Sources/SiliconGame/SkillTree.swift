import Foundation

// What the screen needs to know about steps and skills, rule version 4. Names and the shape of the tree come from the catalog, and every number from the engine.

/// The row below Designs that opens the skill tree.
public struct SkillsRow: Sendable, Equatable { public var insights: Int, affordable: Bool, isNew: Bool, text: String, spoken: String
    /// All Insights ever earned.
    var earned = 0
}
/// One value that learning or rebuilding changes. `before` and `after` are exactly what the engine's quote says.
public struct Change: Sendable, Equatable {
    /// Rates are in thousandths, times in seconds, strength in basis points, and prices and research time in millionths of what is left.
    public enum Value: String, Sendable, CaseIterable { case operations, cycles, away, awaySeconds, overclock, overclockSeconds, partPrices, researchTime }
    public var value: Value, before: String, after: String, text: String
    /// The same in three pieces, for a line that shows the two values beside each other.
    public var name: String, was: String, now: String
}
public enum SkillStanding: Sendable, Equatable {
    case learned, available, missing(insights: Int), needsAbove, notChosen
    /// What the machine needs first, such as a finished project.
    case needsFirst(String)
}
public struct SkillRow: Sendable, Equatable {
    public var item: Item, name: String, about: String, cost: Int, standing: SkillStanding, status: String
    /// Only for a skill that can be learned now.
    public var changes: [Change]
    /// When the machine will act, or how many projects run at once.
    public var note: String?
    /// The question before learning one of two. Missing where one tap is enough.
    public var question: String?
    var forfeited: [Item] = []
    public var spoken: String
    /// What it does, for the screen.
    public var brief = ""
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
    public var canLearn: Bool { places.contains { $0.skills.contains { $0.standing == .available } } }
}
/// A rebuild while the player marks skills. `why` says what keeps it from being confirmed.
public struct Rearranging: Sendable, Equatable { public var marked: Set<Item>, left: Int, changes: [Change], ready: Bool, why: String?
    /// Said when the last tap could not mark a skill.
    public var refusal: String? = nil
    /// The machine would lose the skill for research plans while a plan is set.
    public var stopsResearch = false
    /// How many skills of a branch are marked.
    public func chosen(_ b: SkillBranch) -> Int { b.places.flatMap(\.skills).filter { marked.contains($0.item) }.count }
}
public struct SkillTree: Sendable, Equatable {
    /// `next` is the next step that pays, or missing if none does.
    public var insights: Int, next: String?, branches: [SkillBranch], open: String
    /// Whether the sheet offers "Rearrange skills".
    public var canRearrange: Bool, rearranging: Rearranging?
    /// Said after a rebuild: when the next one comes.
    public var message: String?
    /// The next step that pays, for the screen, and how many Insights it pays.
    public var nextBrief = "", nextInsights = 0
}
/// The stage a machine is in, with its step where it has several.
public struct StageLine: Sendable, Equatable { public var text: String, spoken: String }
/// One level that runs now.
public struct RunningProject: Sendable, Equatable { public var feature: String, name: String, level: Int, seconds: Int, spoken: String }

/// What the player looks at in the open tree. None of it is in the game until it is confirmed.
struct TreeView {
    var branch: String?, marks: Set<Item>?, orders: OrderSettings?, message: String?, refusal: String?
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
    // @spec CLI-UI-081, CLI-UI-082, CLI-UI-083
    func summary() throws -> SkillsRow? {
        guard s.insights > 0 else { return nil }
        let left = s.spendable, can = try c.tree.contains { try $0.places.contains { try $0.contains { try $0.cost <= left && quote($0)?.after != nil } } }
        return SkillsRow(insights: left, affordable: can, isNew: false, text: Words.insights(left), spoken: "Skill tree. \(Words.insights(left)) to spend." + (can ? " You can learn a skill." : ""), earned: s.insights)
    }
    // @spec CLI-UI-088, CLI-UI-089, CLI-UI-090, CLI-UI-091, CLI-UI-106, CLI-UI-120
    func row(_ skill: Skill) throws -> SkillRow {
        let q = try quote(skill), standing = standing(skill, q), way = way(to: skill.item), others = way.last!.filter { $0.item != skill.item }.map(\.name), price = cost(skill)
        let status = switch standing {
        case .learned: "Learned"
        case .available: "Can be learned"
        case .missing(let n): "\(Words.insights(n)) missing"
        case .needsAbove: "Needs \(Words.either(above(way)))"
        case .notChosen: "Not chosen"
        case .needsFirst(let what): what
        }
        let plans = c.planSkill == skill.item, sooner = way.dropLast().contains { $0.contains { $0.effects.contains { $0.raises == "autoOverclock" } } }
        let about = skill.effects.map { $0.raises == "autoOverclock" && sooner ? "Overclock starts by itself more often while you are away" : Words.about($0.raises, $0.bonus, $0.grows) }.joined(separator: ". ") + (plans ? ". It also brings automatic research" : "")
        let changes = q.map { Change.all($0).filter { $0.before != $0.after } } ?? [], note = note(skill)
        let question = standing == .available && !others.isEmpty ? "Learn \(skill.name)? You can only choose one: \(Words.either([skill.name] + others))." : nil
        let spoken = ([skill.name, about, "\(standing == .learned ? "Cost" : "Costs") \(Words.insights(price))", status] + changes.map(\.text) + [note].compactMap { $0 }).map { $0 + "." }.joined(separator: " ")
        return SkillRow(item: Item(skill.item), name: skill.name, about: about, cost: price, standing: standing, status: status, changes: changes, note: note, question: question, forfeited: way.last!.filter { $0.item != skill.item }.map { Item($0.item) }, spoken: spoken,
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

    // @spec CLI-UI-085, CLI-UI-086, CLI-UI-087, CLI-UI-092, CLI-UI-106
    // @spec CLI-TREE-015, CLI-TREE-018
    func tree(_ view: TreeView) throws -> SkillTree {
        let ladder = c.ladder, next = ladder.dropFirst(s.steps).first { $0.insights > 0 }
        let branches = try c.tree.map { b in
            let places = try b.places.map { SkillPlace(skills: try $0.map(row), heading: $0.count > 1 ? "Choose one" : nil) }, learned = b.places.joined().filter { s.knows($0.item) }.count
            let branch = SkillBranch(id: b.branch, name: b.name, learned: learned, skills: b.places.joined().count, spoken: "", places: places, orders: orders(b, view.orders))
            return with(branch) { $0.spoken = "\(b.name). \(learned) \(learned == 1 ? "skill" : "skills") learned." + (branch.canLearn ? " You can learn a skill here." : "") }
        }
        return SkillTree(insights: s.spendable, next: next.map { "\($0.number > 1 ? $0.name : Words.name($0.stage)) at \(Words.goal($0.operations)) Operations pays \(Words.insights($0.insights))" }, branches: branches,
            open: branches.first { $0.id == view.branch }?.id ?? branches.first?.id ?? "", canRearrange: s.rebuild && !s.skills.isEmpty, rearranging: try view.marks.map { try rearranging($0, view.refusal) }, message: view.message,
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

    // MARK: Rebuilding

    /// The marked skills in the order of the catalog, with what they cost together.
    func marked(_ marks: Set<Item>) -> (items: [String], cost: Int) {
        let all = c.tree.flatMap(\.places).joined().filter { marks.contains(Item($0.item)) }
        return (all.map(\.item), all.reduce(0) { $0 + cost($1) })
    }
    /// Asks as if there were Insights for everything, so that only the tree and the machine decide.
    private func rebuilt(_ items: [String]) throws -> Rules.Quote {
        var rich = s; rich.rebuild = true; rich.insights = max(s.insights, c.tree.flatMap(\.places).joined().reduce(0) { $0 + cost($1) })
        return try rules.quote(rich, Move(kind: "rebuild", skills: items))
    }
    /// What the machine lacks for a skill, or for one that has to stand above it.
    func lacks(_ item: Item) throws -> String? {
        var chosen: [String] = []
        for place in way(to: item.rawValue) {
            let skill = place.first { $0.item == item.rawValue } ?? place.first { s.knows($0.item) } ?? place[0]
            chosen.append(skill.item)
            if try rebuilt(chosen).after == nil { return "\(skill.name): \(Words.needs(skill, c).prefix(1).lowercased() + Words.needs(skill, c).dropFirst())." }
        }
        return nil
    }
    /// Why the marked skills cannot stand together, whatever they cost.
    // @spec CLI-UI-094
    private func clash(_ marks: Set<Item>) -> String? {
        let on = { (skill: Skill) in marks.contains(Item(skill.item)) }
        for b in c.tree {
            for (depth, place) in b.places.enumerated() {
                let here = place.filter(on)
                if let first = here.first, depth > 0, !b.places[depth - 1].contains(where: on) { return "\(first.name) needs \(Words.either(b.places[depth - 1].map(\.name)))." }
                if here.count > 1 { return "You can only choose one: \(Words.either(here.map(\.name)))." }
            }
        }
        return nil
    }
    /// The marks that this machine can still have.
    // @spec CLI-UI-097
    func possible(_ marks: Set<Item>) throws -> Set<Item> {
        let marks = marks.filter { !way(to: $0.rawValue).isEmpty }
        if try clash(marks) == nil && rebuilt(marked(marks).items).after != nil { return marks }
        return try marks.filter { try lacks($0) == nil }
    }
    // @spec CLI-UI-093, CLI-UI-094, CLI-UI-121
    func rearranging(_ marks: Set<Item>, _ refusal: String?) throws -> Rearranging {
        let (items, cost) = marked(marks), left = s.insights - cost, clash = clash(marks)
        let why = marks == Set(s.skills.map { Item($0.item) }) ? "Nothing has changed yet." : clash ?? (left < 0 ? "This costs \(Words.insights(-left)) more than you have." : nil)
        let always: Set<Change.Value> = [.operations, .away, .awaySeconds, .overclock, .overclockSeconds]
        let changes = clash == nil ? Change.all(try rebuilt(items)).filter { always.contains($0.value) || $0.before != $0.after } : []
        let stops = c.planSkill.map { s.plan != nil && s.knows($0) && !marks.contains(Item($0)) } ?? false
        return Rearranging(marked: marks, left: left, changes: changes, ready: why == nil, why: why, refusal: refusal, stopsResearch: stops)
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
        }
        let name = switch v { case .operations: "Operations"; case .cycles: "Cycles"; case .away: "Operations while away"; case .awaySeconds: "Paid time away"; case .overclock: "Strength of Overclock"; case .overclockSeconds: "Length of Overclock"; case .partPrices: "Part prices"; case .researchTime: "Research time" }
        let text = a == b ? "\(name): still \(show(a))" : "\(name): \(show(b)) instead of \(show(a))", rate = [.operations, .cycles, .away].contains(v)
        let short = { (x: String) in rate ? Amount(milli: x).short : [.awaySeconds, .overclockSeconds].contains(v) ? fineSpan(Int(x)!) : v == .overclock ? "×" + Words.factor(Int(x)!) : show(x) }
        return Change(value: v, before: a, after: b, text: text, name: [.operations: "Ops/s", .cycles: "Cycles/s", .away: "Away Ops/s", .awaySeconds: "Paid time away", .overclock: "Overclock", .overclockSeconds: "Overclock time", .partPrices: "Part prices", .researchTime: "Lab time"][v]!, was: short(a), now: short(b))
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
    // @spec CLI-UI-095, CLI-UI-099
    public func closeSkills() async {
        treeOpen = false; view.marks = nil; view.message = nil; view.refusal = nil; screen.tree = nil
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
    // @spec CLI-UI-092
    public func rearrange() {
        guard screen.tree?.canRearrange == true else { return }
        view.marks = Set(screen.state.skills.map { Item($0.item) }); view.message = nil; view.refusal = nil
        drawTree()
    }
    // @spec CLI-UI-093, CLI-UI-094
    public func mark(_ skill: Item) {
        guard var marks = view.marks, let skills else { return }
        view.refusal = nil
        if marks.remove(skill) == nil { if let lacking = try? skills.lacks(skill) { view.refusal = lacking } else { marks.insert(skill) } }
        view.marks = marks; drawTree()
    }
    public func forgetRefusal() { view.refusal = nil; drawTree() }
    // @spec CLI-UI-095
    public func stopRearranging() { view.marks = nil; view.refusal = nil; drawTree() }
    /// Rebuilds the tree with the marked skills.
    // @spec CLI-UI-094, CLI-UI-096, CLI-UI-108
    public func confirmRebuild() async -> TapOutcome {
        guard let marks = view.marks, let plan = screen.tree?.rearranging, let skills else { return .refused("There is nothing to rebuild now.") }
        if let why = plan.why { return .refused(why) }
        let (items, cost) = skills.marked(marks)
        let origin = store
        await letAnswer()
        guard origin === store, view.marks == marks else { return .refused("The machine changed. Check the preview.") }
        let outcome = await decide(Move(kind: "rebuild", quotedInsights: cost, skills: items), checking: .rebuild(plan))
        if outcome == .saved {
            view.marks = nil
            view.message = skills.c.stages.allSatisfy { screen.state.has($0.feature) } ? "Your skills are rearranged. There is none left in this era." : "Your skills are rearranged. The next stage lets you do it again."
            await courier.sync(everything: false)
        }
        await show()
        return outcome
    }
    private var skills: Skills? { if let rules, case .skills(let c) = rules.catalog { Skills(s: screen.state, c: c, rules: rules) } else { nil } }
    private func drawTree() {
        let tree = tree(screen.state)
        if tree != screen.tree { screen.tree = tree }
    }
    /// The open tree for this machine. What the player had begun is kept as far as it is still possible.
    // @spec CLI-UI-097, CLI-UI-109
    func tree(_ s: MachineState) -> SkillTree? {
        guard let rules, case .skills(let c) = rules.catalog else { treeOpen = false; view = TreeView(); return nil }
        let skills = Skills(s: s, c: c, rules: rules)
        if s.rebuild { view.message = nil }
        // @spec CLI-EDIT-012
        if skills.interval == nil, view.orders != nil {
            view.orders = nil; draftBase = nil; reviewOrders = false; orderWriteFailed = false
            view.message = "Auto orders are unavailable on this machine. Your draft was not applied."
        }
        if let marks = view.marks {
            view.marks = s.rebuild && !s.skills.isEmpty ? try? skills.possible(marks) : nil
            if view.marks != marks { view.message = "The machine changed. Some choices are no longer available." }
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

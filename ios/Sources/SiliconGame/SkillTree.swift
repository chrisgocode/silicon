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
    /// From rule 10 on: the level of a skill that can be learned again and again, whether its step is still to come, and the one line of the card that depends on its state.
    public var level: Int? = nil, gated = false, line = ""
}
/// One place of a branch. `heading` is there when it holds a choice.
public struct SkillPlace: Sendable, Equatable { public var skills: [SkillRow], heading: String? }
/// What the settings for automatic orders offer.
public enum OrdersPanel { public static let reserves = [0, 1000, 2500, 5000, 7500] }
public struct SkillBranch: Sendable, Equatable { public var id: String, name: String, learned: Int, skills: Int, spoken: String, places: [SkillPlace]
    /// The step that opens the branch, while it is closed.
    public var closed: String? = nil
    /// The place that opens each place. Nil stands for the processor.
    public var openers: [Int?] = []
    /// From rule 10 on: every place that each place needs, counted from 0.
    public var needs: [[Int]] = []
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
    /// Whether the rules have places that need more than one other, so that the whole tree stands on one board.
    public var whole = false
    /// The page beside the tree. Empty under rules without perks.
    public var perks: [PerkCard] = []
    /// The stage that opens the first perk, while it is still to come.
    public var perksWait: String? = nil
    /// How many skills are learned. A crown counts once, and a perk not at all.
    // @spec CLI-PERK-010
    public var learned: Int { branches.reduce(0) { $0 + $1.learned } }
}
/// The stage a machine is in, with its step where it has several.
public struct StageLine: Sendable, Equatable { public var text: String, spoken: String }
/// One level that runs now.
public struct RunningProject: Sendable, Equatable { public var feature: String, name: String, level: Int, seconds: Int, spoken: String }

/// What the player looks at in the open tree. None of it is in the game until it is confirmed.
struct TreeView {
    var branch: String?, message: String?
}

/// One machine and the skills of its rules. The engine says what can be learned and what that changes.
struct Skills {
    let s: MachineState, c: Growth, rules: Rules
    typealias Skill = SkillsCatalog.Skill
    /// The branch of a skill, and its place there.
    private func home(_ item: String) -> (branch: SkillsCatalog.Branch, place: Int)? {
        c.tree.lazy.compactMap { b in b.places.firstIndex { $0.contains { $0.item == item } }.map { (b, $0) } }.first
    }
    /// The places that lead to a skill, from the first one of its branch down to its own.
    private func way(to item: String) -> [[Skill]] { home(item).map { b, place in b.way(to: place).map { b.places[$0] } } ?? [] }
    /// The skills of the first place on the way where nothing is learned yet.
    private func above(_ way: [[Skill]]) -> [String] { way.dropLast().first { !$0.contains { s.knows($0.item) } }?.map(\.name) ?? [] }
    /// What a learned skill has cost, or what the next level of any other costs.
    private func cost(_ skill: Skill) -> Int { skill.levelBps == nil ? s.skills.first { $0.item == skill.item }?.cost ?? skill.cost : skill.price(after: level(skill)) }
    private func level(_ skill: Skill) -> Int { s.skills.first { $0.item == skill.item }.map { $0.level ?? 1 } ?? 0 }
    /// Whether the rules show the whole tree on one board.
    private var whole: Bool { c.tree.contains { $0.needs != nil } }
    /// The step that a skill still waits for: that of its branch, or from rule 10 on its own.
    // @spec CLI-TREE-027, CLI-TREE-044
    private func gate(_ skill: Skill) -> String? {
        for gate in [home(skill.item).flatMap { c.gate($0.branch, s) }, skill.from.flatMap { c.gate($0, s) }] { if let gate, gate.closed { return gate.name } }
        return nil
    }

    // MARK: Learning

    // @spec CLI-UI-088, CLI-TREE-021
    private func standing(_ skill: Skill, _ q: Rules.Quote?) -> SkillStanding {
        let way = way(to: skill.item)
        if s.knows(skill.item), skill.levelBps == nil { return .learned }
        if way.last!.contains(where: { $0.item != skill.item && s.knows($0.item) }) { return .notChosen }
        if let gate = gate(skill) { return .needsFirst("Opens with \(gate)") }
        guard let q else { return .needsAbove }
        if q.after != nil { return .available }
        return q.reason == "insufficientInsights" ? .missing(insights: cost(skill) - s.spendable) : .needsFirst(Words.needs(skill, c))
    }
    /// What the engine says about learning a skill, if the tree lets the player ask.
    private func quote(_ skill: Skill) throws -> Rules.Quote? {
        guard let (branch, place) = home(skill.item), skill.levelBps != nil || !branch.places[place].contains(where: { s.knows($0.item) }), skill.from == nil || gate(skill) == nil,
              branch.openers(of: place).allSatisfy({ branch.places[$0].contains { s.knows($0.item) } }) else { return nil }
        return try rules.quote(s, Move(kind: "learn", item: skill.item))
    }
    /// The exchange that brings in a skill of a choice already made, and what it changes. Missing if it never can.
    // @spec CLI-UI-092, CLI-UI-093, CLI-UI-096, CLI-UI-122
    private func swap(_ skill: Skill) throws -> (swap: Swap, quote: Rules.Quote?)? {
        guard let rival = way(to: skill.item).last!.first(where: { s.knows($0.item) }) else { return nil }
        let all = (c.skills + c.perks).filter { $0.item == skill.item || $0.item != rival.item && s.knows($0.item) }, next = c.stages.first { !s.has($0.feature) }.map { Words.name($0.feature) }
        var swap = Swap(replaces: Item(rival.item), name: rival.name, skills: all.map { Item($0.item) }, cost: all.reduce(0) { $0 + cost($1) }, ready: false, next: next)
        guard s.rebuild else { return next == nil ? nil : (swap, nil) }
        let q = try rules.quote(s, Move(kind: "rebuild", skills: all.map(\.item)))
        guard q.after != nil else { return nil }
        swap.ready = true
        if let held = q.insights { swap.cost = held } // What was paid for levels is more than their next price says.
        return (swap, q)
    }
    // @spec CLI-UI-081, CLI-UI-082, CLI-UI-083
    func summary() throws -> SkillsRow? {
        guard s.insights > 0 else { return nil }
        let left = s.spendable, skill = try c.tree.contains { try $0.places.contains { try $0.contains { try cost($0) <= left && quote($0)?.after != nil } } }, perk = try !skill && perks().contains { $0.standing == .open }, can = skill || perk
        return SkillsRow(insights: left, affordable: can, isNew: false, text: Words.insights(left), spoken: "Skill tree. \(Words.insights(left)) to spend." + (skill ? " You can learn a skill." : perk ? " You can buy a perk." : ""), earned: s.insights)
    }
    // @spec CLI-UI-088, CLI-UI-089, CLI-UI-090, CLI-UI-091, CLI-UI-106, CLI-UI-120
    func row(_ skill: Skill) throws -> SkillRow {
        let learn = try quote(skill), standing = standing(skill, learn), swap = standing == .notChosen ? try swap(skill) : nil, q = learn ?? swap?.quote, way = way(to: skill.item), others = way.last!.filter { $0.item != skill.item }.map(\.name), price = cost(skill), missing = missing(skill, way), together = missing.reduce(0) { $0 + cost($1) }, gated = gate(skill) != nil
        let status = switch standing {
        case .learned: "Learned"
        case .available: "Can be learned"
        case .missing(let n): "\(Words.insights(n)) missing"
        case .needsAbove where missing.count > 1: "\(missing.count) skills, \(Words.insights(together))"
        case .needsAbove: "Needs \(Words.either(above(way)))"
        case .notChosen: swap.map { $0.swap.ready ? "Can replace \($0.swap.name)" : "Not chosen. Next swap at \($0.swap.next!)" } ?? "Not chosen"
        case .needsFirst(let what): what
        }
        let plans = c.planSkill == skill.item, sooner = way.dropLast().contains { $0.contains { $0.effects.contains { $0.raises == "autoOverclock" } } }
        let about = skill.effects.map { $0.raises == "autoOverclock" && sooner ? "Overclock starts by itself more often while you are away" : Words.about($0.raises, $0.bonus, $0.grows) }.joined(separator: ". ") + (plans ? ". It also brings automatic research" : "")
        let changes = q.map { Change.all($0).filter { $0.was != $0.now } } ?? [], note = note(skill) // A change too small to see says nothing, so the words take its place.
        let question = standing == .available && !others.isEmpty ? "Learn \(skill.name)? You can only choose one: \(Words.either([skill.name] + others))." : nil
        let spoken = ([skill.name, about, "\(standing == .learned ? "Cost" : "Costs") \(Words.insights(price))", status] + changes.map(\.text) + [note].compactMap { $0 }).map { $0 + "." }.joined(separator: " ")
        let row = SkillRow(item: Item(skill.item), name: skill.name, about: about, cost: price, standing: standing, status: status, changes: changes, note: note, question: question, forfeited: way.last!.filter { $0.item != skill.item }.map { Item($0.item) }, swap: swap?.swap, spoken: spoken,
            brief: (skill.effects.filter { c.networks == nil || changes.isEmpty || Brief.wordsOnly.contains($0.raises) }.map { Brief.about($0.raises, $0.bonus, $0.grows) } + (plans ? ["Auto research"] : [])).joined(separator: ", "), // @spec CLI-TREE-031
            way: missing.map { Item($0.item) }, wayCost: together, opens: opens(skill), ends: c.networks != nil && opens(skill).isEmpty,
            toward: missing.count < 2 ? nil : whole ? "Show way" : gated ? nil : "To \(missing[0].name)",
            leads: standing == .learned && skill.effects.contains { ["orders", "autoOverclock", "autoTasks", "orderNow"].contains($0.raises) } ? .automation : nil, // @spec CLI-AUTO-001
            level: skill.levelBps == nil ? nil : level(skill), gated: gated)
        guard whole else { return row }
        return with(row) { row in
            row.line = line(row, skill, swap?.swap, others)
            if let gift = q?.gift { row.brief += " · \(Amount(milli: gift).short)"; row.spoken += " Now \(Amount(milli: gift).spoken) Cycles." }
            if skill.levelBps != nil { row.spoken += " \(row.line)." }
        }
    }
    /// The line of the card that depends on the state of a skill.
    // @spec CLI-TREE-043, CLI-TREE-044, CLI-TREE-047
    private func line(_ row: SkillRow, _ skill: Skill, _ swap: Swap?, _ others: [String]) -> String {
        let levels = row.level.flatMap { n in n == 0 ? nil : "Level \(Words.grouped(String(n)))" + skill.effects.prefix(1).map { ", \(Words.multiplied($0.raises)) ×\(Words.power($0.bonus, n))" }.joined() }
        return switch row.standing {
        case .learned: "Learned"
        case .available: levels ?? (row.level != nil ? "Can be learned again and again" : !others.isEmpty ? "Instead of \(Words.either(others))" : row.opens.isEmpty ? "End of this path" : "Leads to \(Words.list(row.opens))")
        case .missing(let n): levels.map { "\($0) · \(Words.grouped(String(n))) to go" } ?? "\(Words.insights(n)) to go"
        case .needsAbove: "\(row.way.count) skills, \(Words.insights(row.wayCost))"
        case .notChosen: "You chose \(swap?.name ?? Words.either(others))" + (swap.flatMap { $0.ready ? nil : $0.next }.map { " · next swap at \($0)" } ?? "")
        case .needsFirst(let what): what
        }
    }
    /// Every skill that is still missing up to this one, with it. Where a choice lies on the way, its first skill counts.
    /// From rule 10 on its cheaper one does.
    // @spec CLI-TREE-024, CLI-TREE-045
    private func missing(_ skill: Skill, _ way: [[Skill]]) -> [Skill] {
        guard c.networks != nil, skill.levelBps != nil || !way.last!.contains(where: { s.knows($0.item) }) else { return [] }
        return way.dropLast().filter { !$0.contains { s.knows($0.item) } }.map { place in whole ? place.dropFirst().reduce(place[0]) { $1.cost < $0.cost ? $1 : $0 } : place[0] } + [skill]
    }
    /// What a skill opens. A place that holds a choice names both.
    // @spec CLI-TREE-026
    private func opens(_ skill: Skill) -> [String] {
        guard c.networks != nil, let (branch, place) = home(skill.item) else { return [] }
        return branch.places.indices.filter { branch.openers(of: $0).contains(place) }.map { Words.either(branch.places[$0].map(\.name)) }
    }
    /// When the machine will act, or how many projects run at once.
    // @spec CLI-UI-090
    private func note(_ skill: Skill) -> String? {
        for e in skill.effects {
            switch e.raises {
            case "orders": return "It buys \(Words.every(e.bonus)) while you are away"
            case "autoOverclock": return "It starts \(Words.every(e.bonus)) while you are away"
            case "labs":
                let more = c.skills.filter { $0.item != skill.item && s.knows($0.item) }.flatMap(\.effects).filter { $0.raises == "labs" }.reduce(1 + e.bonus) { $0 + $1.bonus }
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
            let branch = SkillBranch(id: b.branch, name: b.name, learned: learned, skills: b.places.joined().count, spoken: "", places: places, closed: c.gate(b, s).flatMap { $0.closed ? $0.name : nil }, openers: b.places.indices.map { i in b.opener(of: i) }, needs: b.needs == nil ? [] : b.places.indices.map(b.openers))
            return with(branch) { $0.spoken = "\(b.name). \(learned) \(learned == 1 ? "skill" : "skills") learned." + (branch.canLearn ? " You can learn a skill here." : "") }
        }
        return SkillTree(insights: s.spendable, next: next.map { "\($0.number > 1 ? $0.name : Words.name($0.stage)) at \(Words.goal($0.operations)) Operations pays \(Words.insights($0.insights))" }, branches: branches,
            open: branches.first { $0.id == view.branch }?.id ?? branches.first?.id ?? "", message: view.message,
            nextBrief: next.map { "\($0.number > 1 ? $0.name : Words.name($0.stage)) · \(Words.goal($0.operations))" } ?? "", nextInsights: next?.insights ?? 0, splits: c.tree.contains(where: \.splits), whole: whole, perks: try perks(), perksWait: waiting)
    }
    /// The interval in force for orders or for Overclock, which is the shortest of the learned ones.
    func interval(_ raises: String) -> Int? {
        s.skills.compactMap { k in c.skills.first { $0.item == k.item }.flatMap { skill in zip(skill.effects, k.bonuses).filter { $0.0.raises == raises }.map(\.1).min() } }.min()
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
        ] + (before.tasks.flatMap { a in after.tasks.map { b in [(.taskSlots, String(a.slots), String(b.slots)), (.taskPay, String(a.pay), String(b.pay)), (.taskWork, String(a.work), String(b.work))] } } ?? [])
        return pairs.map(change)
    }
    private static func change(_ v: Value, _ a: String, _ b: String) -> Change {
        let show: (String) -> String = switch v {
        case .operations, .cycles, .away: { Amount(milli: $0).short + " a second" }
        case .awaySeconds, .overclockSeconds: { Words.fine(Int($0)!) }
        case .overclock: { Words.factor(Int($0)!) + "×" }
        case .partPrices, .researchTime: { Words.left(Int($0)!) }
        case .taskSlots: { $0 }
        case .taskPay, .taskWork: { "×" + Words.factor(Int($0)! / 100) }
        }
        let name = switch v { case .operations: "Operations"; case .cycles: "Cycles"; case .away: "Operations while away"; case .awaySeconds: "Paid time away"; case .overclock: "Strength of Overclock"; case .overclockSeconds: "Length of Overclock"; case .partPrices: "Part prices"; case .researchTime: "Research time"; case .taskSlots: "Jobs at once"; case .taskPay: "Pay of jobs"; case .taskWork: "Speed of jobs" }
        let text = a == b ? "\(name): still \(show(a))" : "\(name): \(show(b)) instead of \(show(a))", rate = [.operations, .cycles, .away].contains(v)
        let short = { (x: String) in rate ? Amount(milli: x).short : [.awaySeconds, .overclockSeconds].contains(v) ? fineSpan(Int(x)!) : v == .overclock ? "×" + Words.factor(Int(x)!) : show(x) }
        return Change(value: v, before: a, after: b, text: text, name: [.operations: "Ops/s", .cycles: "Cycles/s", .away: "Away Ops/s", .awaySeconds: "Paid time away", .overclock: "Overclock", .overclockSeconds: "Overclock time", .partPrices: "Part prices", .researchTime: "Lab time", .taskSlots: "Jobs at once", .taskPay: "Job pay", .taskWork: "Job speed"][v]!, was: short(a), now: short(b))
    }
}
extension Panel {
    // @spec CLI-UI-076, CLI-UI-077, CLI-UI-078, CLI-UI-079, CLI-UI-080, CLI-UI-102
    init(_ s: MachineState, _ c: Growth, _ rules: Rules, _ status: SaveStatus, _ batch: Batch) throws {
        try self.init(s, c.goods, rules, status, batch)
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
    mutating func add(_ was: MachineState, _ now: MachineState, _ seconds: Int, _ c: Growth, _ rules: Rules) throws {
        if was.stateVersion > 3, now.steps > was.steps, now.insights > was.insights, now.steps <= c.ladder.count { steps = Words.reached(c.ladder[now.steps - 1], now.insights - was.insights) }
        // Jobs of a new kind pay Insights without a step.
        else if was.stateVersion > 4, now.steps == was.steps, now.insights > was.insights { steps = Words.insights(now.insights - was.insights) } // @spec CLI-TIME-024
        // @spec CLI-MATE-012
        if let m = c.networks?.companions {
            let here = Dictionary(uniqueKeysWithValues: was.companions.map { ($0.item, m.level($0.lessons).level) }), new = now.companions.filter { here[$0.item] == nil }
            if !new.isEmpty { arrived = Words.list(new.map { rules.catalog.name($0.item) }) + " arrived" }
            var all = Paid()
            for one in now.companions { if let old = here[one.item], m.level(one.lessons).level > old { all.levels.append((rules.catalog.name(one.item), m.level(one.lessons).level)) } }
            levels = all.risen
        }
        if let c = c.networks, let grown = Words.outposts(was, now, c) { outposts = grown.stages; complete = grown.complete }
        universes = Words.universes(was, now)
        var bought: [String: String] = [:], starts = 0, jobs = Paid(), gifts = Gifts(), dailies = Dailies(), seasonal = Seasonal(), thought: String?
        guard was.stateVersion > 3, !was.skills.isEmpty || !was.tasks.running.isEmpty || was.networks?.challenge != nil || was.daily?.shift != nil || was.networks?.pass?.xp != nil else { return }
        let run = try rules.run(was, [Entry(eventId: "away", deltaSeconds: seconds, activity: "away", action: .wait)]) { e in
            if e.sourceId.hasPrefix("auto.orders."), e.kind == "purchase" { bought[e.targetId] = Digits.plus(bought[e.targetId] ?? "0", e.bought ?? String(e.levels ?? 1)) }
            if e.sourceId.hasPrefix("auto.overclock."), e.kind == "boostStarted" { starts += 1 }
            if e.kind == "taskFinished" { jobs.add(e, rules) }
            if e.kind == "gift" { gifts.add(e, among: [], rules) }
            dailies.add(e); seasonal.add(e)
            if e.kind == "challengeFinished" { thought = e.targetId }
        }
        guard case .complete(let end) = run, end == now else { return } // Another device played on, so this is not what happened.
        // @spec CLI-TIME-024, CLI-TIME-025
        self.jobs = jobs.count == 0 ? nil : jobs.text
        // @spec CLI-DAILY-015
        goals = dailies.done; prizes = dailies.week
        // @spec CLI-PASS-012
        let open = c.networks?.pass?.from.flatMap { c.gate($0, now) }?.closed == false, xp = open ? Seasonal.earned(was, now) : 0, gained = [xp > 0 ? "+\(Words.grouped(String(xp))) XP" : nil, seasonal.reached].compactMap { $0 } // @spec CLI-XP-004
        season = gained.isEmpty ? nil : gained.joined(separator: " · ")
        rewards = seasonal.week; seasonOver = seasonal.ended(rules.catalog.networks)
        // The Insights of the prizes and rewards stand with them.
        let apart = dailies.insights + seasonal.insights
        if apart > 0 { let paid = now.insights - was.insights - apart; steps = paid <= 0 && now.steps == was.steps ? nil : now.steps > was.steps ? Words.reached(c.ladder[now.steps - 1], paid) : Words.insights(paid) }
        self.gifts = gifts.count == 0 ? nil : gifts.text // @spec CLI-NEW-003
        challenge = thought.map { "\(rules.catalog.name($0)) is done. You can choose a Breakthrough." }
        self.designs = c.goods.designs.filter { bought[$0.item] != nil }.map(\.item)
        let designs = c.goods.designs.filter { bought[$0.item] != nil }.map(\.name), more = designs.count - 3, upgrades = c.goods.upgrades.reduce(0) { $0 + Digits.whole(bought[$1.item] ?? "0") }
        if !designs.isEmpty { orders.append("Built \(Words.list(designs.prefix(3) + (more > 0 ? ["\(more) more \(more == 1 ? "design" : "designs")"] : [])))") }
        for p in c.goods.parts { if let n = bought[p.item] { orders.append("Bought \(Amount(n).short) \(n == "1" ? Words.one(p.item) : Words.counted(p.item))") } }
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
    static func needs(_ skill: SkillsCatalog.Skill, _ c: Growth) -> String {
        for e in skill.effects {
            switch e.raises {
            case "doublings": return "Needs a part that has doubled"
            case "projects": return "Needs a finished research project"
            case "levels": return "Needs an upgrade"
            case "headStart", "outpostWork", "climbSpeed", "climbPay", "homeLeaders": return "Needs an outpost"
            case "bothResults": return "Needs a result of a pair"
            case "youngLaws", "dawn": return "Needs a universe"
            case "supply": if let from = c.goods.parts.first(where: { $0.item == "supply" })?.from { return "Needs the stage \(name(from))" }
            default: continue
            }
        }
        return "Needs more of the machine"
    }
    /// What a new list with the same rules brings to a machine with skills.
    // @spec CAT-MIG-022, CAT-MIG-031
    static func news(_ a: Growth, _ was: MachineState, _ b: Growth, _ s: MachineState, factor: Int?) -> [String] {
        let known = Set(a.skills.map(\.item) + (a.networks?.listed.map(\.item) ?? [])), new = (b.skills.map { ($0.item, $0.name) } + (b.networks?.listed ?? [])).filter { !known.contains($0.item) }.map(\.name)
        // @spec CAT-MIG-025
        let learn = b.plans.flatMap { k in a.planSkill == nil && !s.knows(k.item) ? "Automatic research now needs the skill \(k.name)." + (s.plan == nil ? "" : " Yours keeps running.") : nil }
        // @spec CAT-MIG-043
        let several = !s.has(a.goods.planFrom) && s.has(b.goods.planFrom) && (s.plan != nil || b.plans.map { s.knows($0.item) } ?? true) ? ["A research plan can hold several projects now."] : []
        // @spec CAT-MIG-044
        let near = zip(a.ladder, b.ladder).dropFirst(was.steps).filter { Digits.atLeast($0.operations, $1.operations) && $0.operations != $1.operations }.map(\.1.stage).reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } }
        let closer = near.isEmpty ? [] : ["\(list(near.map(name))) \(near.count == 1 ? "needs" : "need") fewer Operations now."]
        let paid = b.ladder.prefix(was.steps).reduce(0) { $0 + $1.insights } - was.insights
        let arrived = s.companions.filter { one in !was.companions.contains { $0.item == one.item } }.compactMap { b.networks?.companion($0.item)?.name } // @spec CAT-MIG-037
        return news(a.goods, was, b.goods, s, further: nil, new: new, stronger: stronger(a, was, b, s), more: daily(a, b, s) + season(a, b, s) + perks(a, b, s) + (arrived.isEmpty ? [] : ["\(list(arrived)) arrived."]) + (factor.map { ["Your numbers are \(grouped(String($0))) times larger, because a later goal is higher now. Your progress stayed the same."] } ?? []) + (paid > 0 ? ["You received \(insights(paid))."] : []) + closer + several + (learn.map { [$0] } ?? []), lost: learn != nil && s.plan == nil)
    }
    /// The season, if a new list brings it to a machine that can have it.
    // @spec CLI-PASS-017
    private static func season(_ a: Growth, _ b: Growth, _ s: MachineState) -> [String] {
        guard let pass = b.networks?.pass, let from = pass.from ?? b.networks?.daily?.from, b.gate(from, s)?.closed == false else { return [] }
        if a.networks?.pass == nil { return ["The Hub has a season now. \(pass.gains == nil ? "Every goal of Daily" : "Playing") fills its levels, and levels bring rewards."] }
        // @spec CLI-XP-012
        return a.networks?.pass?.gains == nil && pass.gains != nil ? ["Everything you do fills the season now, not only Daily. Your level and your rewards stayed the same."] : []
    }
    /// Daily, if a new list brings it to a machine that can have it.
    // @spec CLI-DAILY-001
    private static func daily(_ a: Growth, _ b: Growth, _ s: MachineState) -> [String] { a.networks?.daily == nil && b.networks?.daily.flatMap { b.gate($0.from, s) }?.closed == false ? ["The Hub has Daily now, with five goals a day and prizes for the week."] : [] }
    /// Perks that a new list brings, if the machine can buy them.
    // @spec CLI-PERK-013
    private static func perks(_ a: Growth, _ b: Growth, _ s: MachineState) -> [String] {
        let new = b.perks.filter { k in !a.perks.contains { $0.item == k.item } && k.from.flatMap { b.gate($0, s) }?.closed == false }
        return new.isEmpty ? [] : a.perks.isEmpty ? ["Skills has a second page now, Perks."] : ["New in Perks: \(list(new.map(\.name)))."]
    }
    /// Learned skills and chosen Breakthroughs that give more in a new list.
    // @spec CAT-MIG-029
    static func stronger(_ a: Growth, _ was: MachineState, _ b: Growth, _ s: MachineState) -> [String] {
        let old = a.skills, skills = b.skills.filter { k in
            guard s.knows(k.item), let before = old.first(where: { $0.item == k.item }) else { return false }
            return stronger(k.effects, before.effects, was.skills.first { $0.item == k.item }?.bonuses)
        }.map(\.name)
        let thoughts = (b.networks?.breakthroughs ?? []).filter { t in
            guard let mine = was.networks?.breakthroughs.first(where: { $0.item == t.item }), let before = a.networks?.breakthroughs.first(where: { $0.item == t.item }) else { return false }
            return stronger(t.effects, before.effects, mine.bonuses)
        }.map(\.name)
        let pairs = (b.networks?.companions?.pairs.flatMap(\.results) ?? []).filter { r in
            guard let mine = was.networks?.pairs?.first(where: { $0.item == r.item }), let before = a.networks?.companions?.pairs.flatMap(\.results).first(where: { $0.item == r.item }) else { return false }
            return stronger(r.effects, before.effects, mine.bonuses)
        }.map(\.name)
        // Whoever is here gives what the new list says, whatever it was before.
        let mates = (b.networks?.companions?.kinds ?? []).filter { k in was.companions.contains { $0.item == k.item } && a.networks?.companion(k.item).map { stronger(k.effects, $0.effects, nil) } == true }.map(\.name)
        return skills + thoughts + mates + pairs
    }
}

// MARK: What the player does in the tree

extension Game {
    /// Opens the tree. Its Insights are then no longer news on this device.
    // @spec CLI-UI-084, CLI-UI-086
    public func openSkills() {
        guard rules?.catalog.growth != nil, screen.state.insights > 0 else { return }
        treeOpen = true; seenInsights = max(seenInsights, screen.state.insights)
        Task { [store, seenInsights] in await store.saw(insights: seenInsights) }
        drawTree()
    }
    /// Leaves the tree.
    public func closeSkills() async {
        treeOpen = false; view.message = nil; screen.tree = nil
        await store.saw(insights: seenInsights)
        await show()
    }
    // @spec CLI-UI-086
    public func show(branch: String) { view.branch = branch; drawTree() }
    /// Opens the branch of a skill, where the tree shows one at a time.
    // @spec CLI-UI-119
    public func show(skill: Item) { if let branch = screen.tree?.branches.first(where: { $0.places.contains { $0.skills.contains { $0.item == skill } } }) { show(branch: branch.id) } }
    /// Changes between the tree and the perks beside it.
    // @spec CLI-PERK-011
    public func show(perks: Bool) { guard perks != perksShown else { return }; perksShown = perks; drawTree() }
    private func drawTree() {
        let tree = tree(screen.state)
        if tree != screen.tree { screen.tree = tree }
    }
    /// The open tree for this machine. The branch that was open stays open.
    func tree(_ s: MachineState) -> SkillTree? {
        guard let rules, let c = rules.catalog.growth else { treeOpen = false; view = TreeView(); return nil }
        let skills = Skills(s: s, c: c, rules: rules)
        guard treeOpen else { return nil }
        seenInsights = max(seenInsights, s.insights)
        return (try? skills.tree(view)) ?? screen.tree
    }
}
extension MachineState {
    /// Whether a learned skill places orders under these rules.
    func knowsOrders(_ rules: Rules?) -> Bool { rules.flatMap { r in r.catalog.growth.map { Skills(s: self, c: $0, rules: r).interval("orders") != nil } } ?? false }
}

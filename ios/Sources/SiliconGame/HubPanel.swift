import Foundation

// Works out what the Hub shows. The engine gives every number, and the catalog the names and what opens what.

/// Jobs that finished together, with what they paid. Cycles are in thousandths.
struct Paid: Sendable, Equatable {
    var count = 0, name = "", cycles = "0", lab = 0, insights = 0, kept = false
    /// The most lab time that the engine keeps, in seconds.
    static let most = (1 << 53) - 1
    /// The highest level that each companion reached with them.
    var levels: [(name: String, level: Int)] = []
    static func == (a: Paid, b: Paid) -> Bool { a.text == b.text && a.message == b.message }
    // @spec CLI-JOB-023, CLI-MATE-012
    mutating func rise(_ e: Rules.Effect, _ rules: Rules) { let name = rules.catalog.name(e.targetId); levels.removeAll { $0.name == name }; levels.append((name, e.level ?? 1)) }
    /// Such as "Frost and Pulse reached a new level".
    var risen: String? { levels.isEmpty ? nil : levels.count == 1 ? "\(levels[0].name) reached level \(levels[0].level)" : levels.count > 3 ? "\(levels.count) companions reached a new level" : "\(Words.list(levels.map(\.name))) reached a new level" }
    // @spec CLI-JOB-025
    mutating func add(_ e: Rules.Effect, _ rules: Rules) {
        count += 1; name = rules.catalog.name(e.targetId); cycles = Digits.plus(cycles, e.cyclesMilli ?? "0"); lab = min(lab + (e.labSeconds ?? 0), Self.most)
    }
    private var earned: String? { cycles == "0" ? nil : Amount(milli: Digits.subtract(cycles, Digits.under(cycles, 1000))).short }
    /// For a return, such as "9 jobs · 6.3 Qid · 5 hr of lab time". Their Insights stand with those of the steps.
    // @spec CLI-TIME-024
    var text: String { ([count == 1 ? "1 job" : "\(count) jobs", earned] + [lab == 0 ? nil : "\(span(lab)) of lab time"]).compactMap { $0 }.joined(separator: " · ") }
    /// For the message line while the app is open.
    // @spec CLI-JOB-008, CLI-JOB-017, CLI-JOB-019
    var message: String { ([count == 1 ? name : "\(count) jobs", earned.map { "+" + $0 + " Cycles" }, lab == 0 ? nil : "\(span(lab)) of lab time" + (kept ? " kept" : ""), insights == 0 ? nil : Words.insights(insights), levels.count > 1 ? risen : levels.first.map { "\($0.name) level \($0.level)" }]).compactMap { $0 }.joined(separator: " · ") }
}

extension NetworksCatalog {
    /// Everything beside goods and skills that has a name.
    var listed: [(item: String, name: String)] { tasks.kinds.map { ($0.item, $0.name) } + challenges.map { ($0.item, $0.name) } + breakthroughs.map { ($0.item, $0.name) } + (companions.map { m in m.kinds.map { ($0.item, $0.name) } + m.pairs.flatMap(\.results).map { ($0.item, $0.name) } } ?? []) + (outposts?.places ?? []).map { ($0.item, $0.name) } + (universes?.laws ?? []).map { ($0.item, $0.name) } }
    func companion(_ id: String) -> Companion? { companions?.kinds.first { $0.item == id } }
}

/// One machine and the pages of its Hub.
struct Desk {
    let s: MachineState, c: NetworksCatalog, rules: Rules, machine: Rules.Asked, n: MachineState.Networks
    /// Production and jobs without Overclock, because one ends after seconds.
    let normal: String, tasks: Rules.Quote.Extra.Tasks
    /// The points of every companion with everything that raises them.
    let points: [Rules.Quote.Extra.Grown]
    /// The factor, the leader's points and the time of every open outpost.
    let posts: [Rules.Quote.Extra.Outpost]
    /// What the laws give, and the universes that run and come next.
    let sky: Rules.Quote.Extra.Universes?
    /// What a goal and every prize is worth now.
    let worth: Rules.Quote.Extra.Daily?
    /// What the next rewards of the season would pay now.
    let value: Rules.Quote.Extra.Pass?
    /// Companions whose card was open on this device.
    let met: Set<String>

    init(_ s: MachineState, _ c: NetworksCatalog, _ rules: Rules, met: Set<String>) throws {
        guard let n = s.networks else { throw EngineFailure(cause: "no networks") }
        var calm = s; calm.boost = nil; calm.cooldownUntil = 0
        let now = try rules.present(calm)
        self.s = s; self.c = c; self.rules = rules; self.n = n; machine = try rules.asking(s)
        self.met = met; points = now.extra?.companions ?? []; sky = now.extra?.universes; worth = now.extra?.daily; value = now.extra?.pass
        // The times count with the Overclock that runs now.
        posts = s.outposts.isEmpty ? [] : s.boost == nil ? now.extra?.outposts ?? [] : try rules.present(s).extra?.outposts ?? []
        normal = now.output.rates.operationsMilli; tasks = now.extra?.tasks ?? .init(slots: 1, pay: 1_000_000, work: 1_000_000)
    }

    // MARK: Jobs

    private var opened: Bool { s.has(c.tasks.from) }
    /// Seconds until the work is done. The engine adds at least what finishes the job within its length.
    // @spec CLI-JOB-006
    func left(_ r: MachineState.Networks.Running) -> Int {
        let work = Digits.over1M(normal, tasks.work), least = Digits.up(r.size, r.seconds)
        return Digits.over(Digits.subtract(r.size, r.done), Digits.atLeast(work, least) ? work : least) ?? r.seconds
    }
    private func kind(_ item: String) -> NetworksCatalog.Kind? { c.tasks.kinds.first { $0.item == item } }
    /// `pay` is in thousandths of a Cycle or of a second.
    // @spec CLI-JOB-002
    private func pays(_ kind: NetworksCatalog.Kind?, _ pay: String) -> String {
        kind?.pays == "labTime" ? "\(span(Digits.whole(pay) / 1000)) of lab time" : Amount(milli: Digits.subtract(pay, Digits.under(pay, 1000))).short + " Cycles"
    }
    /// The kind of each length that was done least often and does not run.
    // @spec CLI-JOB-002, CLI-JOB-009
    private var kinds: [NetworksCatalog.Kind] { c.tasks.kinds.filter { $0.by == nil && s.has($0.from) } }
    private var onOffer: [NetworksCatalog.Kind] {
        let times = { (k: NetworksCatalog.Kind) in n.tasks.finished.first { $0.item == k.item }?.count ?? 0 }
        return c.tasks.lengths.compactMap { l in kinds.filter { k in k.length == l.length && !n.tasks.running.contains { $0.item == k.item } }.min { times($0) < times($1) } }
    }
    // @spec CLI-JOB-001, CLI-JOB-004, CLI-JOB-007
    func jobs() throws -> JobsPage {
        guard opened else { return JobsPage(closed: "Jobs pay Cycles, Insights or lab time and open with \(Words.name(c.tasks.from)).") }
        let running = n.tasks.running.map { r in
            let k = kind(r.item), seconds = left(r), pay = pays(k, Digits.over1M(r.pay, tasks.pay)), name = k?.name ?? Words.name(r.item)
            return JobSlot(spoken: "\(name). \(Words.span(seconds)) left. Pays \(pay).", item: Item(r.item), name: name, seconds: seconds, pays: pay, share: Digits.share(r.done, of: r.size), trains: r.companion.flatMap(face), own: k?.by != nil, also: r.companion.flatMap { second(after: $0, lessons(of: k)) })
        }
        let free = max(0, tasks.slots - running.filter { !$0.own }.count), helped = !s.companions.isEmpty
        let offers = try onOffer.compactMap { k -> JobOffer? in
            let q = try machine.quote(Move(kind: "startTask", item: k.item))
            guard let pay = q.pay, let seconds = q.seconds else { return nil }
            let insights = n.tasks.finished.contains { $0.item == k.item } ? nil : q.insights ?? k.insights, text = pays(k, pay)
            // The one that waits keeps the companion it was chosen for.
            let chosen = n.tasks.next?.item == k.item, training = (chosen ? n.tasks.next?.companion ?? q.companion : q.companion).flatMap { training($0, q.lessons ?? 0) }
            // @spec CLI-JOB-024
            let pushes = q.outpost.flatMap { id in c.outposts?.places.first { $0.item == id } }
            let adds = q.lessons ?? 0, also = training.flatMap { second(after: $0.face.item.rawValue, adds) }
            // @spec CLI-NEW-008
            let others = growth.points("anyFace", s) == nil ? [] : s.companions.compactMap { o in self.training(o.item, adds).map { Taker(training: $0, pushes: q.outpost == nil ? nil : pushed(by: o.item), also: second(after: o.item, adds)) } }
            return JobOffer(item: Item(k.item), name: k.name, seconds: seconds, pay: pay, pays: text, insights: insights, busy: free == 0,
                spoken: "\(k.name). At most \(Words.span(seconds)). Pays \(text)" + (insights.map { " and \(Words.insights($0))" } ?? "") + "." + (training.map { " \($0.text)." } ?? "") + (also.map { " \($0.name) learns along." } ?? "") + (pushes.map { " It pushes \(Words.called($0.name)) ahead." } ?? "") + (free == 0 ? helped ? chosen ? " It starts next." : " It would start in the next free slot." : " No slot is free." : ""), training: training, next: chosen, pushes: pushes.map { Face(item: Item($0.item), name: $0.name) }, also: also, others: others)
        }
        let kinds = kinds.map { k in
            let done = n.tasks.finished.first { $0.item == k.item }?.count ?? 0
            return JobKind(item: Item(k.item), name: k.name, done: done, spoken: done == 0 ? "\(k.name), not done yet" : "\(k.name), done \(done == 1 ? "once" : "\(done) times")")
        }
        return JobsPage(slots: running.filter { !$0.own } + (0..<free).map { _ in JobSlot(spoken: "This slot is free.") } + running.filter(\.own), offers: offers, kinds: kinds, stamps: stamps())
    }

    // MARK: Companions

    func face(_ id: String) -> Face? { c.companion(id).map { Face(item: Item($0.item), name: $0.name) } }
    func lessons(_ id: String) -> Int? { s.companions.first { $0.item == id }?.lessons }
    // @spec CLI-JOB-020
    private func training(_ id: String, _ adds: Int) -> Training? {
        guard let m = c.companions, let face = face(id), let have = lessons(id) else { return nil }
        let now = m.level(have), then = m.level(have + adds), up = then.level > now.level
        return Training(face: face, before: now.share, after: up ? 1 : then.share, level: up ? then.level : nil, text: up ? "\(face.name) to level \(then.level)" : "Trains \(face.name)")
    }
    /// How many steps until this companion comes.
    private func steps(to k: NetworksCatalog.Companion) -> Int? {
        let part = k.from.split(separator: "."), all = Growth(c).ladder
        return all.firstIndex { $0.stage == part[0] && $0.number == Int(part.last ?? "") }.map { $0 + 1 - s.steps }
    }
    // @spec CLI-MATE-001, CLI-MATE-002, CLI-MATE-003, CLI-MATE-006, CLI-MATE-007, CLI-MATE-008, CLI-MATE-010
    func companions() throws -> CompanionsPage {
        guard let m = c.companions else { return CompanionsPage() }
        var page = CompanionsPage()
        if s.companions.isEmpty { page.closed = "Companions live in the machine, always help and learn from jobs. The first one comes with \(Words.name(String(m.kinds[0].from.split(separator: ".")[0])))." }
        let coming = m.kinds.first { lessons($0.item) == nil }, busy = Set(n.tasks.running.compactMap(\.companion))
        func seat(_ id: String) -> Seat {
            let face = face(id)!
            guard let have = lessons(id) else {
                let steps = id == coming?.item ? steps(to: coming!) : nil
                return Seat(face: face, steps: steps, spoken: steps.map { "\(face.name) comes in \($0 == 1 ? "1 step" : "\($0) steps")." } ?? "")
            }
            let level = m.level(have).level
            return Seat(face: face, level: level, busy: busy.contains(id), spoken: "\(face.name), level \(level)" + (busy.contains(id) ? ", on a job" : "") + (met.contains(id) ? "" : ", new"))
        }
        func held(_ p: NetworksCatalog.Pair) -> MachineState.Learned? { n.pairs?.first { h in p.results.contains { $0.item == h.item } } }
        func whole(_ p: NetworksCatalog.Pair) -> Bool { p.companions.allSatisfy { lessons($0) != nil } }
        let paired = Set(m.pairs.flatMap(\.companions))
        page.columns = m.pairs.map { p in Column(top: seat(p.companions[0]), bottom: seat(p.companions[1]), joined: held(p) != nil, open: whole(p) && held(p) == nil) } + m.kinds.filter { !paired.contains($0.item) }.map { Column(top: seat($0.item)) }
        page.new = m.kinds.filter { lessons($0.item) != nil && !met.contains($0.item) }.map { Item($0.item) }
        // @spec CLI-PIC-074
        page.guests = Array((page.new + n.tasks.running.compactMap { $0.companion.map { Item($0) } }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }.filter { !page.new.contains($0) }).prefix(3))
        page.choices = m.pairs.filter { p in whole(p) && held(p) == nil && p.results.contains { $0.cost <= s.spendable } }.map { Item($0.companions[0]) }
        page.cards = try m.kinds.compactMap { k in
            guard let have = lessons(k.item), let effect = k.effects.first else { return nil }
            let (level, share) = m.level(have), pair = m.pair(of: k.item), bonus = points.first { $0.item == k.item }?.bonuses.first ?? effect.bonus, words = Words.companion(effect)
            var card = CompanionCard(face: face(k.item)!, level: level, share: share, about: words.about, value: words.value(bonus), line: Words.says(k.item, level: level, paired: pair.flatMap(held) != nil), spoken: "")
            if let pair, whole(pair) {
                let mine = held(pair), names = pair.companions.compactMap { face($0)?.name }
                card.partner = pair.companions.first { $0 != k.item }.flatMap(face)
                card.results = try pair.results.map { r in
                    let chosen = mine?.item == r.item, cost = mine == nil ? r.cost : !chosen && n.exchange == true ? 0 : nil
                    // @spec CLI-NEW-011
                    let share = mine == nil || chosen ? nil : growth.points("bothResults", s), plain = Brief.about(r.effects)
                    let about = share.map { part in (part == 5000 ? "Half" : Words.percent(part)) + " · " + Brief.about(r.effects.map { e in var e = e; e.bonus = e.bonus * part / 10_000; return e }) } ?? plain
                    let changes = chosen || cost == nil ? [] : Change.all(try machine.quote(Move(kind: "choosePair", item: r.item))).filter { $0.before != $0.after }
                    return PairResult(item: Item(r.item), name: r.name, about: about, cost: cost, payable: cost.map { $0 <= s.spendable } ?? false, chosen: chosen, changes: changes,
                        question: mine == nil ? "Each new stage lets \(Words.list(names)) swap once." : "It replaces \(pair.results.first { $0.item == mine?.item }?.name ?? "the other one"). The next swap comes with a new stage.",
                        spoken: "\(r.name). \(about)." + (chosen ? " Chosen." : cost.map { $0 == 0 ? " Free swap." : " Costs \(Words.insights($0))." } ?? "") + changes.map { " \($0.text)." }.joined(), half: share != nil)
                }
            }
            card.spoken = "\(card.face.name), level \(level). \(card.about), \(card.value). \(Int(share * 100))% of the way to level \(level + 1)."
            return card
        }
        return page
    }
    // @spec CLI-HUB-003, CLI-HUB-007, CLI-HUB-008
    private func tile(_ page: CompanionsPage) -> HubTile {
        guard let m = c.companions else { return closed(.companions, "After next sync") }
        if page.closed != nil { return closed(.companions, Words.name(String(m.kinds[0].from.split(separator: ".")[0]))) }
        let here = m.kinds.filter { lessons($0.item) != nil }, next = m.kinds.first { lessons($0.item) == nil }, left = next.flatMap(steps)
        var tile = HubTile(system: .companions, name: "Companions", line: left.map { "Next in " + ($0 == 1 ? "1 step" : "\($0) steps") } ?? "All are here", spoken: "", faces: here.map { Item($0.item) }, next: next.map { Item($0.item) })
        if let wants = page.wants(c) { tile.line = wants; tile.ready = true }
        tile.spoken = "Companions\(tile.ready ? ", ready" : ""). \(tile.line). \(Words.list(here.map(\.name))) \(here.count == 1 ? "is" : "are") here."
        return tile
    }
    // @spec CLI-HUB-003, CLI-HUB-005, CLI-HUB-008
    private func tile(_ page: JobsPage) -> HubTile {
        guard page.closed == nil else { return closed(.jobs, Words.name(c.tasks.from)) }
        let ready = page.slots.contains { $0.item == nil }
        // The job that a companion does beside the slots ends none of them.
        guard let first = n.tasks.running.filter({ kind($0.item)?.by == nil }).min(by: { left($0) < left($1) }) else { return HubTile(system: .jobs, name: "Jobs", line: "Choose one", ready: true, spoken: "Jobs, ready. Choose one.") }
        let time = left(first)
        return HubTile(system: .jobs, name: "Jobs", line: span(time), share: Digits.share(first.done, of: first.size), ready: ready, spoken: "Jobs\(ready ? ", ready" : ""). \(kind(first.item)?.name ?? "A job") ends in \(Words.span(time)).")
    }
    func closed(_ system: HubSystem, _ opens: String) -> HubTile { HubTile(system: system, name: system.name, line: opens, closed: true, spoken: "\(system.name), closed. Opens with \(opens).") }

    // MARK: Challenge and Breakthroughs

    private var undone: NetworksCatalog.Challenge? { c.challenges.first { !n.challengesDone.contains($0.item) } }
    // @spec CLI-JOB-010, CLI-JOB-011
    func challenge() -> ChallengePage {
        guard let one = c.challenges.first(where: { $0.item == n.challenge?.item }) ?? undone ?? c.challenges.last else { return ChallengePage() }
        var page = ChallengePage(name: one.name, done: undone == nil)
        page.faster = ["Each job you finish adds \(Words.percent(one.taskBps))", "Overclock works \(c.tasks.overclock) times as fast"]
        page.leads = c.breakthroughs.filter { $0.from == one.item }.map { Item($0.item) }
        if let r = n.challenge { page.share = Digits.share(r.done, of: r.goal); page.seconds = Digits.over(Digits.subtract(r.goal, r.done), normal) } else if page.done { page.share = 1 }
        if n.challenge == nil, !n.challengesDone.isEmpty, undone != nil { page.opens = "Starts with \(Words.name(one.from))" }
        if n.challenge == nil, n.challengesDone.isEmpty, !s.has(one.from) { page.closed = "A Challenge is one great calculation that ends with a Breakthrough and opens with \(Words.name(one.from))." }
        return page
    }
    // @spec CLI-HUB-006
    private func tile(_ page: ChallengePage) -> HubTile {
        if page.closed != nil { return closed(.challenge, Words.name(undone?.from ?? "")) }
        if page.done { return HubTile(system: .challenge, name: "Challenge", line: "Done", spoken: "Challenge. \(page.name) is done.") }
        guard n.challenge != nil else { let next = Words.name(undone?.from ?? ""); return HubTile(system: .challenge, name: "Challenge", line: next, spoken: "Challenge. The next one opens with \(next).") }
        let line = page.seconds.map(span) ?? "Running"
        return HubTile(system: .challenge, name: "Challenge", line: line, share: page.share, spoken: "Challenge. \(page.name), \(Int(page.share * 100))% done" + (page.seconds.map { ", \(Words.span($0)) left." } ?? "."))
    }
    private var offered: [NetworksCatalog.Breakthrough] { s.choices > n.breakthroughs.count ? c.breakthroughs.filter { b in n.challengesDone.contains(b.from) && !n.breakthroughs.contains { $0.item == b.item } } : [] }
    // @spec CLI-JOB-012, CLI-JOB-013, CLI-JOB-015
    func breakthroughs() throws -> BreakthroughsPage {
        let later = undone.map { "Comes with \($0.name)" } ?? (c.universes == nil ? "Comes with a later update" : "Comes with the next full star")
        func row(_ b: NetworksCatalog.Breakthrough) -> BreakthroughRow { let about = Words.about(b.effects); return BreakthroughRow(item: Item(b.item), name: b.name, about: about, spoken: "\(b.name). \(about).") }
        var page = BreakthroughsPage(); let offered = offered
        page.open = try offered.map { b in
            var r = row(b); r.changes = Change.all(try machine.quote(Move(kind: "chooseBreakthrough", item: b.item))).filter { $0.before != $0.after }
            r.question = "It stays for good. " + (undone == nil ? c.universes == nil ? "A later update brings the next choice." : "The next full star brings another choice." : "The others come back with the next Challenge.")
            r.spoken += r.changes.map { " \($0.text)." }.joined()
            return r
        }
        page.chosen = c.breakthroughs.filter { b in n.breakthroughs.contains { $0.item == b.item } }.map(row)
        page.others = c.breakthroughs.filter { b in !offered.contains(b) && !n.breakthroughs.contains { $0.item == b.item } }.map { b in var r = row(b); r.next = later; r.spoken += " \(later)."; return r }
        if n.challengesDone.isEmpty { page.closed = "Breakthroughs make the machine stronger for good, and every finished Challenge lets you choose one." }
        return page
    }
    private func tile(_ page: BreakthroughsPage) -> HubTile {
        if page.closed != nil { return closed(.breakthroughs, "First Challenge") }
        if !page.open.isEmpty { return HubTile(system: .breakthroughs, name: "Breakthroughs", line: "Choose one", ready: true, spoken: "Breakthroughs, ready. Choose one.") }
        let line = "\(page.chosen.count) of \(c.breakthroughs.count)"
        return HubTile(system: .breakthroughs, name: "Breakthroughs", line: line, spoken: "Breakthroughs. \(line) chosen.")
    }
    func hub() throws -> (Hub, last: [HubTile]) {
        var hub = Hub(); hub.jobs = try jobs(); hub.challenge = challenge(); hub.breakthroughs = try breakthroughs()
        hub.companions = try companions()
        hub.tiles = [tile(hub.jobs), tile(hub.challenge), tile(hub.breakthroughs)]
        hub.outposts = outposts(); hub.universes = try universes(); hub.daily = try daily(); hub.season = season()
        return (hub, c.companions == nil ? [] : [tile(hub.companions)] + (c.outposts == nil ? [] : [tile(hub.outposts)]) + (c.universes == nil ? [] : [tile(hub.universes)]) + (c.daily == nil ? [] : [tile(hub.daily)]) + (c.pass == nil ? [] : [tile(hub.season)]))
    }
}
extension CompanionsPage {
    /// What waits here: somebody to meet, or a pair with something to choose.
    // @spec CLI-HUB-008, CLI-HUB-014
    func wants(_ c: NetworksCatalog) -> String? { new.first.map { "Meet " + (c.companion($0.rawValue)?.name ?? "") } ?? pair(c) }
    func pair(_ c: NetworksCatalog) -> String? { choices.first.flatMap { c.companions?.pair(of: $0.rawValue) }.map { $0.companions.compactMap { c.companion($0)?.name }.joined(separator: " + ") } }
}
extension HubSystem { public var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() } }

extension Hub {
    /// `update` says that the active rules need a newer app.
    // @spec CLI-HUB-002, CLI-HUB-004, CLI-HUB-010, CLI-HUB-013
    init(_ s: MachineState, _ rules: Rules, update: Bool, met: Set<String> = []) throws {
        let later = update ? "After an app update" : "After next sync", way = update ? "come with an app update" : "come with the next sync"
        var last: [HubTile] = []
        if case .networks(let c) = rules.catalog, s.networks != nil { (self, last) = try Desk(s, c, rules, met: met).hub() } else {
            self.init()
            tiles = [HubSystem.jobs, .challenge, .breakthroughs].map { HubTile(system: $0, name: $0.name, line: later, closed: true, spoken: "\($0.name), closed. \(later).") }
            jobs.closed = "Jobs pay Cycles, Insights or lab time and \(way)."
            challenge.closed = "Challenges are great calculations that end with a Breakthrough and \(way)."
            breakthroughs.closed = "Breakthroughs make the machine stronger for good and \(way)."
        }
        automation = AutomationPage(s, rules)
        let on = automation.idle == nil, line = automation.closed != nil ? "Skills" : on ? "On" : "Off"
        tiles.append(HubTile(system: .automation, name: "Automation", line: line, closed: automation.closed != nil, spoken: automation.closed != nil ? "Automation, closed. Opens with Skills." : "Automation, \(line.lowercased())."))
        if last.isEmpty { companions.closed = "Companions live in the machine, always help and learn from jobs. They \(way)." }
        if last.count < 2 { outposts.closed = "Outposts are small copies of your machine that grow by themselves. They \(way)." }
        if last.count < 3 { universes.closed = "Universes are small worlds that grow with your Operations. They \(way)." }
        if last.count < 4 { daily.closed = "Daily has five goals for every day and prizes for the week. They \(way)." }
        if last.count < 5 { season.closed = "Playing earns XP. XP fills the levels of a season, and levels bring rewards. Seasons \(way)." }
        tiles += last + [HubSystem.companions, .outposts, .universes, .daily, .season].dropFirst(last.count).map { HubTile(system: $0, name: $0.name, line: later, closed: true, spoken: "\($0.name), closed. \(later).") }
        if let c = rules.catalog.networks { meet = companions.new.first.map { "Meet " + (c.companion($0.rawValue)?.name ?? "") }; join = companions.pair(c) }
        goal = HubGoal(s, rules.catalog, universes)
    }
}
extension AutomationPage {
    // @spec CLI-AUTO-001, CLI-AUTO-002, CLI-AUTO-003, CLI-AUTO-004, CLI-AUTO-005, CLI-AUTO-011, CLI-HUB-007
    init(_ s: MachineState, _ rules: Rules) {
        self.init()
        let kinds: [(AutomationRow.Kind, String, String)] = [(.orders, "orders", "Orders"), (.nextJob, "autoTasks", "Next job"), (.overclock, "autoOverclock", "Overclock")]
        if let g = rules.catalog.growth {
            let skills = Skills(s: s, c: g, rules: rules)
            rows = kinds.compactMap { kind, raises, name in
                let all = g.skills.filter { $0.effects.contains { $0.raises == raises } }
                guard let first = all.first else { return nil }
                guard all.contains(where: { s.knows($0.item) }) else { return AutomationRow(kind: kind, name: name, line: "Needs \(first.name)", needs: .init(item: Item(first.item), name: first.name)) }
                let every = { (n: Int) in n == 3600 ? "Every hour" : "Every \(span(n))" }
                let line = switch kind { case .orders: every(skills.interval(raises) ?? 3600) + " while away"; case .nextJob: "Starts while away"; case .overclock: every(skills.interval(raises) ?? 3600) + " while away" }
                return AutomationRow(kind: kind, name: name, line: line)
            }
            let ready = rows, has = { (kind: AutomationRow.Kind) in ready.contains { $0.kind == kind && $0.needs == nil } }
            if has(.orders) { orders = s.orders }
            if has(.nextJob) { nextJob = s.tasks.auto }
            if orders.map({ $0.parts || $0.upgrades || $0.designs }) == true || nextJob == true || has(.overclock) { return }
        }
        if rows.contains(where: { $0.needs == nil }) { idle = "The machine does nothing by itself." }
        else { closed = "The machine works by itself while you are away once you learn a skill for it." }
    }
}
extension HubGoal {
    // @spec CLI-HUB-011
    init?(_ s: MachineState, _ c: Rulebook, _ page: UniversesPage = .init()) {
        guard !c.stages.isEmpty else { return nil }
        // Every machine starts as a transistor, which is no stage of the rules.
        let marks = ([true] + c.stages.map { s.has($0.feature) }).sorted { $0 && !$1 }, reached = "\(marks.filter { $0 }.count) of \(marks.count) stages reached."
        var name = "", brings = "", operations: String?
        if let g = c.growth {
            let doors = g.tree.compactMap { b in g.gate(b, s).map { (b.name, $0.name) } }
            if let r = g.ladder.dropFirst(s.steps).first(where: { r in r.number == 1 || doors.contains { $0.1 == r.name } }) {
                name = r.number > 1 ? r.name : Words.name(r.stage); operations = r.operations
                brings = r.number > 1 ? "Opens \(doors.first { $0.1 == r.name }!.0)" : c.brings(r.stage)
            }
        } else if let next = c.next(s) { name = Words.name(next.feature); operations = next.operations; brings = c.brings(next.feature) }
        // After the last stage the star goes on.
        if operations == nil, c.networks?.universes != nil {
            let row = page.nearest, now = page.full != nil ? "Choose one" : row?.text ?? "Start a universe"
            self.init(name: "Star \(page.star)", threshold: nil, share: page.full != nil ? 1 : row?.share ?? 0, brings: now, marks: (0..<NetworksCatalog.Universes.lines).map { $0 < page.lit }, spoken: "Star \(page.star). \(page.lit) of \(NetworksCatalog.Universes.lines) done. \(now).")
            return
        }
        guard let operations else { self.init(name: "Every stage is reached", threshold: nil, share: 1, brings: "", marks: marks, spoken: "Every stage is reached."); return }
        let p = Progress(.init(feature: name, operations: operations), s.operations)
        self.init(name: name, threshold: p.threshold, share: p.share, brings: brings, marks: marks, spoken: "Next: \(Words.aloud(name)) at \(Words.goal(operations)) Operations. \(brings). \(reached)")
    }
}
extension Rulebook {
    /// The one thing that a stage brings: a system or a section, or its production factor.
    // @spec CLI-HUB-011
    func brings(_ stage: String) -> String {
        if let n = networks {
            if n.tasks.from == stage { return "Opens Jobs" }
            if n.challenges.contains(where: { $0.from == stage }) { return "Opens a Challenge" }
            if let first = n.universes?.places.first, first == stage + ".1" { return "Opens Universes" }
            if n.daily?.from == stage + ".1" { return "Opens Daily" }
            if let all = n.outposts?.places, let i = all.firstIndex(where: { $0.stage == stage }) { return i == 0 ? "Opens Outposts" : "Opens \(Words.called(all[i].name))" }
        }
        if let part = goods?.parts.first(where: { $0.from == stage }) { return part.item == Item.link.rawValue ? "Opens links" : "Opens \(Words.part(Item(part.item)))" }
        // @spec CLI-HUB-011
        if let m = networks?.companions { if m.kinds[0].from == stage + ".1" { return "Opens Companions" }; if let k = m.kinds.first(where: { $0.from == stage + ".1" }) { return "\(k.name) arrives" } }
        let speed = stages.first { $0.feature == stage }?.speed ?? 1
        return speed > 1 ? "\(speed)× production" : "Opens \(opens(stage).first ?? "new designs")"
    }
}
extension WaitingKey {
    /// `seen` says that the player has looked at the open choice.
    // @spec CLI-HUB-014
    init?(_ hub: Hub, seen: Bool) {
        guard hub.jobs.closed == nil, !hub.jobs.slots.isEmpty else { return nil }
        let choice = !hub.breakthroughs.open.isEmpty, free = hub.jobs.slots.contains { $0.item == nil }, first = hub.jobs.slots.filter { $0.item != nil && !$0.own }.min { $0.seconds ?? 0 < $1.seconds ?? 0 }
        if let meet = hub.meet, !(choice && !seen) { self.init(system: .companions, text: meet, seconds: nil, spoken: "Hub. \(meet).") }
        else if let place = hub.outposts.ready, !(choice && !seen) { self.init(system: .outposts, text: "Open \(place.called)", seconds: nil, spoken: "Hub. Open \(place.called).") }
        // @spec CLI-HUB-014
        else if !hub.universes.begun, hub.universes.ready, !(choice && !seen) { self.init(system: .universes, text: "Start a universe", seconds: nil, spoken: "Hub. Start a universe.") }
        else if choice && !seen || choice && !free { self.init(system: .breakthroughs, text: "Breakthrough", seconds: nil, spoken: "Hub. A Breakthrough can be chosen.") }
        else if free { self.init(system: .jobs, text: "Choose a job", seconds: nil, spoken: "Hub. Choose a job.") }
        else if let join = hub.join { self.init(system: .companions, text: join, seconds: nil, spoken: "Hub. \(join.replacing("+", with: "and")) can do something together.") }
        else if let first, let left = first.seconds { self.init(system: .jobs, text: span(left), seconds: left, spoken: "Hub. \(first.name ?? "A job") ends in \(Words.span(left)).") } else { return nil }
    }
}
extension OrderSettings {
    // @spec CLI-AUTO-006
    func with(_ change: OrderChange) -> OrderSettings {
        var o = self
        switch change { case .parts(let on): o.parts = on; case .upgrades(let on): o.upgrades = on; case .designs(let on): o.designs = on; case .reserve(let bps): o.reserveBps = bps }
        return o
    }
}
extension FreshKeys {
    static let rest = 0.5
}
extension Digits {
    /// The part of a whole number below `unit`, which is a power of ten.
    static func under(_ a: String, _ unit: Int) -> String { trim(String(a.suffix(String(unit).count - 1))) }
    /// Times a factor in millionths, rounded down.
    static func over1M(_ a: String, _ factor: Int) -> String { trim(String(times(a, factor).dropLast(6))) }
    /// Divided by a small number, rounded up.
    static func up(_ a: String, _ n: Int) -> String {
        var out: [UInt8] = [], rest = 0
        for d in a.utf8 { rest = rest * 10 + Int(d) - 48; out.append(UInt8(48 + rest / n)); rest %= n }
        let floor = trim(String(decoding: out, as: UTF8.self))
        return rest == 0 ? floor : plus(floor, "1")
    }
}

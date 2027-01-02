import Foundation

/// Everything about one save except its history, kept as one row.
struct Record: Codable, Sendable {
    struct Moment: Codable, Sendable { var tick: Int, operations: String }
    struct Left: Codable, Sendable { var state: MachineState, activeSeconds: Int, activeOperations: String }
    /// What the open card tells: stages reached and, after a change of rules, production before and after, whether automatic research was on, and the next stage if it moved further away.
    struct Told: Codable, Sendable, Equatable { var stages: [String], before: String? = nil, after: String? = nil, plan = false, further: String? = nil
        /// Insights paid with these stages or received in the move, the rules the save comes from, and how many times larger its numbers became.
        var insights: Int? = nil, from: Int? = nil, factor: Int? = nil
        /// Branches of the skill tree that a step reached with these stages opened, and skills that became stronger in the move.
        var branches: [String]? = nil, stronger: [String]? = nil
        /// Companions that came with a move to other rules.
        var arrived: [String]? = nil
        mutating func add(_ paid: Int) { if paid > 0 { insights = (insights ?? 0) + paid } }
        mutating func add(branches new: [String]) { if !new.isEmpty { branches = (branches ?? []) + new } }
    }
    var saveId: String, catalogId: String
    /// The machine after the whole journal.
    var state: MachineState
    var profileId: String?, deviceId: String?, linked = false
    /// `awaiting` means the cloud save was not loaded yet. `closed` means the account was deleted.
    var awaiting = false, signedOut = false, closed = false, importing = false, cannotSync = false, needsApple = false, askDeletion = false
    /// The sequence number of the next event sent.
    var next = 1
    /// The instant through which this device has settled time, and the continuous clock and boot at that instant.
    var mark: Date, continuous: Double, boot: String?
    /// Server time minus this device's clock at the last answer.
    var offset: Double?, timed = false, behind = false
    var since: Moment, left: Left? = nil
    var reviewing = false, conflict: String?, refusedBuild: Int?, requiredBuild: Int?
    /// The build that the cloud save itself needs. Until this app is that new it sends nothing.
    var neededBuild: Int? = nil
    var recovering = false, candidate: Candidate?, proved: String?
    /// When the server registered this profile, once it matters, and whether the player agreed to count from then.
    var registered: Date?, limited: Bool?
    /// Saved with the machine, so a stage reached or a move made just before the app ends is still told.
    var told: Told?
    /// The stage whose picture this device last showed completely. The next zoom starts there.
    var pictured: String? = nil
    /// Open designs the player has looked at on this device.
    var seen: Set<String>? = nil
    /// Insights earned when the player last opened the skill tree on this device.
    var seenInsights: Int? = nil
    /// The skill that was selected last in the tree.
    var skill: String? = nil
    /// Challenges that were done when the player last looked at the Breakthroughs on this device.
    var seenChoice: Int? = nil
    /// Companions whose card was shown on this device.
    var met: Set<String>? = nil
    /// How far each outpost had climbed when this device last showed its picture.
    var posted: [String: Int]? = nil
    /// How many completed universes this device has shown.
    var lighted: Int? = nil
    /// Whether the ending still waits to be played. Missing where this device never reached the last step itself.
    var ending: Bool? = nil
    /// Whether another device ever confirmed this save.
    var elsewhere: Bool? = nil
}

/// One save on this device. It owns the save file, settles time and runs every decision through the engine.
actor Store {
    struct Row { var n: Int, entry: Entry, upload: String?, frozen: Bool }
    /// Local play that was put aside. It keeps the save it was built on, so it can be sent again.
    struct Aside: Codable, Sendable { var id: String, deviceName: String, state: MachineState, catalogId: String, base: String?, entries: [Entry], refusedBuild: Int? }
    struct Outgoing: Sendable { var id: String, ordinal: Int, last: Int, key: String, body: Data }
    /// What the first upload says about when play may have started. `unproven` only asks the server when the player registered.
    enum Start: Sendable { case proven(AppEvidence), registration, unproven }
    enum Ready: Sendable { case nothing, needsEvidence, send(Outgoing) }
    enum Step: Sendable { case ignored, adopted, waiting, sendProof, checkHeld, needsCatalog(CatalogRef) }
    /// What an answer said and when it arrived, by the server's clock and this device's clocks.
    struct Heard: Codable, Sendable { var server: Date, continuous: Double, wall: Date }

    let environment: Environment
    private let db: Database
    private(set) var record: Record
    private var rules: Rules
    /// The confirmed save that the journal continues from, and the newest confirmed one. Usually the same.
    private var base: Checkpoint?, newest: Checkpoint?
    private var visible = false, active = false, unsaved: Move?, looks = 0, saveFailed = false, needsAppCheck = false
    /// The machine right before each of the last purchases on this device.
    private var recent: [MachineState] = []
    private var notices: [Notice] = [], summary: ReturnSummary?
    /// The step reached last while the app is open, with the Insights of all that were reached with it.
    private var step: String?, stepTick = 0
    /// Finished jobs and a Challenge that no message has told yet, and the message that stands now with the second it appeared.
    private var paid = Paid(), finished = Finished(), gifts = Gifts(), dailies = Dailies(), seasonal = Seasonal(), thought: String?, earned = 0, short: (notice: Notice, tick: Int)?

    // MARK: Opening

    init(url: URL, environment: Environment) throws {
        self.environment = environment
        db = try SaveStore.open(url)
        guard let body = try db.rows("select body from record").first?["body"] as? String else { throw Database.Failure(code: 0, message: "empty") }
        record = try JSONDecoder().decode(Record.self, from: Data(body.utf8))
        if record.pictured == nil { record.pictured = MachineStage(of: record.state).rawValue } // A save from before the pictures does not zoom.
        rules = try Self.rules(record.catalogId, db, environment)
        base = try Self.checkpoint("base", db); newest = try Self.checkpoint("newest", db)
    }
    /// Creates a save. A guest starts with a new machine. A cloud profile waits for its save.
    // @spec CLI-PLAY-001, CLI-PLAY-004, CLI-SAVE-006
    init(creating url: URL, saveId: String, session: Vault.Session?, offset: Double?, environment e: Environment) throws {
        environment = e; let file = try SaveStore.open(url), data = try e.catalogs().last!, rules = try Rules(engine: e.engine, catalog: data)
        guard case .complete(let state) = try rules.run(nil) else { throw EngineFailure(cause: "no first machine") }
        var r = Record(saveId: saveId, catalogId: rules.catalog.catalogId, state: state, mark: e.clock.wall.addingTimeInterval(offset ?? 0), continuous: e.clock.continuous, boot: e.clock.bootSession, offset: offset, since: .init(tick: 0, operations: "0"))
        r.pictured = MachineStage(of: state).rawValue
        if let session { r.profileId = session.profileId; r.deviceId = session.deviceId; r.linked = session.linked; r.awaiting = true }
        try file.transaction {
            try file.rows("insert into catalog(id, body) values (?, ?)", r.catalogId, data)
            try file.rows("insert into record(id, body) values (1, ?)", compact(r))
            try e.beforeCommit()
        }
        db = file; record = r; self.rules = rules
    }
    private static func rules(_ id: String, _ db: Database, _ e: Environment) throws -> Rules {
        guard let body = try db.rows("select body from catalog where id = ?", id).first?["body"] as? Data else { throw Database.Failure(code: 0, message: "no catalog \(id)") }
        return try Rules(engine: e.engine, catalog: body)
    }
    private static func checkpoint(_ name: String, _ db: Database) throws -> Checkpoint? { try raw(name, db).map { try JSONDecoder().decode(Checkpoint.self, from: $0) } }
    private static func raw(_ name: String, _ db: Database) throws -> Data? { try db.rows("select body from checkpoint where name = ?", name).first?["body"] as? Data }

    // MARK: Time

    private var clock: any DeviceClock { environment.clock }
    /// Whole seconds since time was last settled.
    private var measured: Int { max(0, Int((clock.continuous - record.continuous + 1e-6).rounded(.down))) }
    private func wait(_ seconds: Int, away: Bool) -> Entry { Entry(eventId: newId(), deltaSeconds: seconds, activity: away ? "away" : "active", action: .wait) }

    /// Saves changes, the time they took and the clock marker together, or nothing at all.
    // @spec CLI-SAVE-001, CLI-TIME-005
    private func commit(settling seconds: Int = 0, _ change: (inout Record) throws -> Void) throws {
        var r = record
        r.mark += Double(seconds); r.continuous += Double(seconds); r.boot = clock.bootSession
        do {
            try db.transaction {
                try change(&r)
                try db.rows("update record set body = ? where id = 1", compact(r))
                try environment.beforeCommit()
            }
        } catch { saveFailed = true; throw error }
        record = r; saveFailed = false
    }
    /// Time joins the last wait if no server has seen that one, so long play stays a short history.
    #if DEBUG && os(iOS)
    private var failingEntry: String?
    func failNextEntry(_ kind: String) { failingEntry = kind }
    #endif
    private func append(_ e: Entry, frozen: Bool = false) throws {
        #if DEBUG && os(iOS)
        if failingEntry == e.action.kind {
            failingEntry = nil
            throw CocoaError(.fileWriteOutOfSpace)
        }
        #endif
        var e = e
        if !frozen, let last = try rows("order by n desc limit 1").first, !last.frozen, !last.entry.action.decides, last.entry.activity == e.activity {
            e.deltaSeconds += last.entry.deltaSeconds
            try db.rows("delete from journal where n = ?", last.n)
        }
        if e.deltaSeconds == 0 && !e.action.decides { return }
        try db.rows("insert into journal(id, seconds, away, action, frozen) values (?, ?, ?, ?, ?)", e.eventId, e.deltaSeconds, e.activity == "away" ? 1 : 0, compact(e.action), frozen ? 1 : 0)
    }
    private func after(_ state: MachineState, _ entries: [Entry], _ rules: Rules, _ happened: (Rules.Effect) -> Void = { _ in }) throws -> MachineState {
        guard case .complete(let next) = try rules.run(state, entries, happened) else { throw EngineFailure(cause: "waiting was refused") }
        return next
    }
    private func settle() throws {
        let n = measured
        guard n > 0 else { return }
        var done: [Rules.Effect] = []
        let e = wait(n, away: !active), was = record.state, next = try after(was, [e], rules) { done.append($0) }
        try commit(settling: n) { r in r.told = told(next); r.ending = ending(next); r.state = next; try append(e) }
        if active { announce(from: was, done) }
    }
    /// Starts measuring after the app was opened. In the same boot the continuous clock ran all along.
    // @spec CLI-TIME-001, CLI-TIME-006, CLI-TIME-007, CLI-TIME-010, CLI-TIME-008
    func launch() {
        let now = clock.continuous, boot = clock.bootSession
        if record.boot == nil || record.boot != boot || now < record.continuous {
            let gap = clock.wall.addingTimeInterval(record.offset ?? 0).timeIntervalSince(record.mark)
            record.behind = gap < -1
            record.continuous = now - max(0, gap); record.boot = boot
        }
        if record.left == nil { record.left = .init(state: record.state, activeSeconds: 0, activeOperations: "0") } // The app ended without warning.
        enterForeground()
    }
    /// Settles the absence. If it cannot be saved, the next refresh tries again and nothing counts as active until then.
    // @spec CLI-TIME-004
    func enterForeground() {
        visible = true
        guard !active else { return }
        notices.removeAll(); step = nil; paid = Paid(); finished = Finished(); dailies = Dailies(); seasonal = Seasonal(); thought = nil; short = nil
        do {
            try settle()
            let left = record.left
            try commit { r in r.left = nil; r.since = .init(tick: r.state.tick, operations: r.state.operations) }
            active = true
            if let left { summary = try Self.summary(left, record.state, rules) }
        } catch {}
    }
    // @spec CLI-TIME-003
    func enterBackground() {
        visible = false; summary = nil
        if active {
            let n = measured, e = wait(n, away: false)
            _ = try? commit(settling: n) { r in
                let next = try after(r.state, [e], rules)
                r.told = told(next); r.ending = ending(next); r.state = next; try append(e)
                r.left = .init(state: r.state, activeSeconds: r.state.tick - r.since.tick, activeOperations: Digits.subtract(r.state.operations, r.since.operations))
            }
        }
        active = false
    }
    /// Saves a marker every few seconds, so a crash turns only those into time away.
    // @spec CLI-TIME-002
    func refresh() {
        if visible && !active { enterForeground() } else if measured >= 5 { _ = try? settle() }
        startDaily()
    }
    /// Whether Daily is open and this save is the one that is being played.
    var waitsForDaily: Bool { active && !record.awaiting && !record.closed && rules.catalog.networks?.daily.flatMap { rules.catalog.growth?.gate($0.from, record.state) }?.closed == false }
    /// Puts measured time into the history, so the coming sync includes it.
    func refreshForSync() { _ = try? settle() }
    // @spec CLI-TIME-011, CLI-TIME-018, CLI-TIME-019, CLI-TIME-020
    private static func summary(_ left: Record.Left, _ now: MachineState, _ rules: Rules) throws -> ReturnSummary? {
        let c = rules.catalog
        let away = now.tick - left.state.tick, paid = (now.away?.used ?? 0) - (left.state.away?.used ?? 0)
        guard away > 0 else { return nil }
        let completed = c.projects.flatMap { p in (left.state.studied(p)..<max(left.state.studied(p), now.studied(p))).map { "\(c.name(p)) level \($0 + 1) finished" } }
        let capped = max(0, away - max(0, paid))
        let limit = capped == 0 ? nil : c.coolers(now).map { "The machine became too hot and stopped after \(Words.span(away - capped))." + ($0.left ? " \($0.name) make it run longer." : "") } ?? "The last \(Words.span(capped)) earned nothing, because time away has a limit."
        var all = ReturnSummary(activeSeconds: left.activeSeconds, activeOperations: left.activeOperations, awaySeconds: away, awayOperations: Digits.subtract(now.operations, left.state.operations),
            cappedSeconds: capped, completed: completed, limit: limit, overheated: capped > 0 && c.coolers(now) != nil)
        if left.state.knowsOrders(rules) { all.effectiveOrders = left.state.orders }
        all.netCycles = Digits.atLeast(now.cycles, left.state.cycles)
            ? Digits.subtract(now.cycles,left.state.cycles) : "-" + Digits.subtract(left.state.cycles,now.cycles)
        if let growth = c.growth { try all.add(left.state, now, away, growth, rules) }
        return all
    }
    /// Learns the server's time from any answer. A machine that was never confirmed starts trusting it from here.
    // @spec CLI-TIME-013, CLI-TIME-014, CLI-TIME-015
    func hear(_ h: Heard) throws {
        let offset = h.server.timeIntervalSince(h.wall), first = !record.timed && base?.anchor == nil && !record.awaiting
        guard first || abs(offset - (record.offset ?? .infinity)) > 1 else { return }
        if first { try settle() }
        let now = clock.continuous
        try commit { r in
            r.offset = offset
            if first { r.timed = true; r.behind = false; r.mark = h.server + (now - h.continuous) - (now - r.continuous) }
        }
    }
    private var serverNow: Date { clock.wall.addingTimeInterval(record.offset ?? 0) }

    // MARK: Decisions

    // @spec CLI-SAVE-001, CLI-SAVE-002, CLI-SAVE-003, CLI-PLAY-003
    enum Preview: Sendable {
        case project(Research), skill(SkillRow), plan(MachineState.Plan?), job(Item, pay: String, queued: Bool = false), breakthrough([Item]), pair(Item, cost: Int)
        case outpost(Item, leader: Item, cost: Int), leader(Item, leader: Item, instead: Item, from: Item?)
        case universe([Item], number: Int), heart(star: Int)
    }
    // Recheck what the player saw after any pending sync and in the same actor turn as the write.
    // @spec CLI-LAB-007, CLI-TREE-019, CLI-TREE-020
    private func matches(_ preview: Preview) throws -> Bool {
        let state = project()
        switch preview {
        // @spec CLI-EDIT-013
        case .plan(let displayed): return state.plan == displayed
        case .project(let offer):
            let panel = try Panel(state, rules, status, batch: .one)
            guard let current = panel.projects.first(where: { $0.feature == offer.feature }) else { return false }
            return current.price == offer.price && current.nextLevel == offer.nextLevel &&
                current.effect == offer.effect && current.seconds == offer.seconds && current.available
        case .skill(let offer):
            guard let book = rules.catalog.growth, let item = book.skills.first(where: { $0.item == offer.item.rawValue }) else { return false }
            return try Skills(s:state,c:book,rules:rules).row(item) == offer
        // A pay that rose since is no reason to ask again.
        // @spec CLI-JOB-004, CLI-JOB-005, CLI-JOB-021
        case .job(let item, let pay, let queued): return try Hub(state, rules, update: false).jobs.offers.contains { $0.item == item && (!$0.busy || queued && $0.training != nil) && Digits.atLeast($0.pay, pay) }
        // @spec CLI-MATE-009
        case .pair(let result, let cost): return try Hub(state, rules, update: false).companions.cards.contains { $0.results.contains { $0.item == result && $0.cost == cost && $0.payable } }
        // @spec CLI-POST-013
        case .outpost(let place, let leader, let cost):
            let page = try Hub(state, rules, update: false).outposts
            return page.places.contains { $0.item == place && $0.standing == .open && $0.payable && $0.cost == cost } && !page.places.contains { $0.post?.leader.item == leader }
        case .leader(let place, let leader, let instead, let from):
            let page = try Hub(state, rules, update: false).outposts
            return page.change && page.places.contains { $0.item == place && $0.post?.leader.item == instead } && page.places.first { $0.post?.leader.item == leader }?.item == from
        // @spec CLI-UNI-016
        case .universe(let laws, let number):
            let page = try Hub(state, rules, update: false).universes, at = laws.compactMap { law in page.points.firstIndex { $0.item == law } }
            return page.next?.number == number && (page.begun ? page.lines.contains { [$0.from, $0.to] == at && $0.look == .open } : at.count == 2)
        case .heart(let star): return try Hub(state, rules, update: false).universes.full?.number == star
        // @spec CLI-JOB-014
        case .breakthrough(let offered): return try Hub(state, rules, update: false).breakthroughs.open.map(\.item) == offered
        }
    }
    func tap(_ move: Move, checking preview: Preview? = nil) throws -> TapOutcome {
        if let preview, try !matches(preview) { return .refused("Offer changed. Check the new details.") }
        if record.awaiting { return .refused("Load your cloud save or start playing separately first.") }
        if !active { enterForeground() }
        // A setting shows its saved value again, so nothing waits to be saved later.
        // @spec CLI-AUTO-007
        let editor = ["planOn","planOff","setOrders","setAutoTasks","startDaily"].contains(move.kind)
        guard active else { if !editor { unsaved = move }; return .notSaved }
        let n = measured, was = record.state, e = Entry(eventId: newId(), deltaSeconds: n, activity: "active", action: move)
        var done: [Rules.Effect] = []
        switch try rules.run(record.state, [e], { done.append($0) }) {
        case .refused("priceChanged"):
            let now = project(), asked = Move(kind: move.kind, item: move.item, levels: move.levels, skills: move.skills)
            if move.quotedInsights != nil { return try rules.quote(now, asked).insights.map { .priceChanged(to: String($0)) } ?? .refused(Words.refusal("insufficientInsights")) } // @spec CLI-UI-108
            return .priceChanged(to: try rules.offer(now, asked).price ?? "0")
        case .refused("locked") where ["swapGoal", "openPrize", "collectPass"].contains(move.kind): return .refused(Words.gone(move.kind))
        case .refused(let reason): return .refused(move.kind == "learn" && reason == "maxLevel" ? "You have already learned this skill." : move.kind == "learn" && reason == "locked" ? "This skill cannot be learned now." : Words.refusal(reason))
        case .complete(let next):
            do { try commit(settling: n) { r in r.told = told(next); r.ending = ending(next); r.state = next; r.since = .init(tick: next.tick, operations: next.operations); try append(e) } } catch { if !editor { unsaved = move }; return .notSaved }
            announce(from: was, done)
            // @spec CLI-NEW-005
            if move.kind == "placeOrder", let c = rules.catalog.goods, let text = Words.ordered(done.filter { $0.sourceId == e.eventId }, c) { short = (.extras(text), next.tick) }
            unsaved = nil
            return .saved
        }
    }
    /// One switch or the reserve, on top of what was saved last. Taps arrive here one after another, so quick ones build on each other.
    // @spec CLI-AUTO-006, CLI-AUTO-008
    func set(_ change: OrderChange) throws -> TapOutcome { try tap(Move(kind: "setOrders", orders: record.state.orders.with(change))) }
    func retrySaving() throws -> TapOutcome {
        if let unsaved { return try tap(unsaved) }
        try settle(); try commit { _ in }
        return .saved
    }
    /// The open card once the machine is in this state. Stages reached since the last save join it.
    // @spec CLI-UI-028, CLI-UI-045
    private func told(_ next: MachineState) -> Record.Told? {
        guard !rules.catalog.stages.isEmpty else { return record.told }
        let new = rules.catalog.stages(next).filter { !record.state.has($0) && record.told?.stages.contains($0) != true }
        guard !new.isEmpty else { return record.told }
        var t = record.told ?? .init(stages: []); t.stages += new
        // A job that ended in the same second tells its own Insights.
        t.add(rules.catalog.growth.map { $0.ladder[record.state.steps..<next.steps].reduce(0) { $0 + $1.insights } } ?? 0)
        t.add(branches: opened(record.state, next, rules))
        return t
    }
    /// The branches of the skill tree that this machine opened on the way from one state to a later one.
    private func opened(_ was: MachineState?, _ now: MachineState, _ rules: Rules) -> [String] {
        guard let c = rules.catalog.growth else { return [] }
        return c.tree.filter { b in c.gate(b, now)?.closed == false && was.flatMap { c.gate(b, $0)?.closed } != false }.map(\.branch)
    }
    /// Steps reached with a stage are told on its card.
    // @spec CLI-UI-100
    private func announce(from was: MachineState, _ done: [Rules.Effect]) {
        let now = record.state
        earned += Seasonal.earned(was, now) // @spec CLI-XP-002
        for e in done {
            if e.kind == "taskFinished" { paid.add(e, rules); if now.tasks.labSeconds > 0, e.labSeconds != nil { paid.kept = true } } // @spec CLI-JOB-019
            if e.kind == "companionLevel" { paid.rise(e, rules) }
            // @spec CLI-NEW-015
            if e.kind == "insights" { if ["universe", "star"].contains(e.targetId) { finished.insights += e.insights ?? 0 } else { paid.insights += e.insights ?? 0 } }
            if e.kind == "gift" { gifts.add(e, among: done, rules) } // @spec CLI-NEW-003
            dailies.add(e); seasonal.add(e) // @spec CLI-DAILY-014, CLI-PASS-011
            if e.kind == "challengeFinished" { thought = "\(rules.catalog.name(e.targetId)): Breakthrough ready" }
            if e.kind == "universeFinished" || e.kind == "starFilled", let c = rules.catalog.networks { finished.add(e, c, star: was.universes.full) }
        }
        guard let c = rules.catalog.growth, now.steps > was.steps, now.unlocks.count == was.unlocks.count else { return }
        step = Words.reached(c.ladder[now.steps - 1], c.ladder[was.steps..<now.steps].reduce(0) { $0 + $1.insights }); stepTick = now.tick
    }
    /// Lets the next message stand once no card, zoom or other short message comes before it. Jobs that ended meanwhile share one.
    // @spec CLI-JOB-008, CLI-JOB-016, CLI-JOB-017
    private func tell(_ state: MachineState) {
        if let (_, tick) = short, state.tick >= tick + 30 { short = nil }
        guard thought != nil || paid.count > 0 || gifts.count > 0 || dailies != Dailies() || seasonal != Seasonal() || finished.message != nil, active, told(state) == nil, MachineStage(of: state) <= pictured, step == nil || state.tick >= stepTick + 6, short.map({ state.tick >= $0.tick + 6 }) ?? true else { return }
        if let thought { short = (.challengeFinished(thought), state.tick); self.thought = nil } else if let done = finished.message { short = (.universesFinished(done), state.tick); finished = Finished() }
        else if paid.count > 0 { short = (.jobsFinished(paid.message), state.tick); paid = Paid() } else if let text = weekly() { short = (.extras(text), state.tick) } else { short = (.extras(gifts.message), state.tick); gifts = Gifts() }
    }
    /// What a new week paid, a season that ended, and then the goals with the level they completed.
    // @spec CLI-DAILY-014, CLI-PASS-011
    private func weekly() -> String? {
        if let text = dailies.week { dailies.prizes = 0; dailies.paid = "0"; dailies.insights = 0; return text }
        if let text = seasonal.week { seasonal.rewards = 0; seasonal.paid = "0"; seasonal.insights = 0; return text }
        if let text = seasonal.ended(rules.catalog.networks) { seasonal.over = nil; return text }
        defer { dailies = Dailies(); seasonal = Seasonal() }
        let all = [dailies.done, seasonal.reached].compactMap { $0 }; return all.isEmpty ? nil : all.joined(separator: " · ")
    }
    /// The player looked at the open choice, so it no longer comes before other things.
    // @spec CLI-HUB-014
    func sawChoice() { let n = record.state.choices; if n > record.seenChoice ?? 0 { try? commit { r in r.seenChoice = n } } }
    // @spec CLI-MATE-004
    func met(_ companion: String) { if record.met?.contains(companion) != true { try? commit { r in r.met = (r.met ?? []).union([companion]) } } }
    /// This device has shown the picture of an outpost up to this climb. If it cannot be saved, the passage only comes again.
    // @spec CLI-POST-019
    func posted(_ place: String, _ climbed: Int) { if climbed > record.posted?[place] ?? -1 { try? commit { r in r.posted = (r.posted ?? [:]).merging([place: climbed]) { max($0, $1) } } } }
    /// The last step of rules with universes makes the ending wait, once for each save.
    // @spec CLI-UNI-027, CLI-UNI-028
    private func ending(_ next: MachineState) -> Bool? { record.ending ?? (!rules.catalog.ended(record.state) && rules.catalog.ended(next) ? true : nil) }
    // @spec CLI-UNI-029
    func lighted(_ done: Int) { if done > record.lighted ?? -1 { try? commit { r in r.lighted = done } } }
    func ended() { if record.ending != false { try? commit { r in r.ending = false } } }
    /// The player opened the skill tree, so its Insights are no longer news.
    // @spec CLI-UI-084
    // @spec CLI-TREE-048
    func keep(skill: String) { if skill != record.skill { try? commit { r in r.skill = skill } } }
    func saw(insights: Int) { step = nil; if insights > record.seenInsights ?? 0 { try? commit { r in r.seenInsights = insights } } }
    /// The stage from which the next zoom starts, once another save has been taken in. What this device reached itself still zooms. What another device reached does not.
    // @spec CLI-PIC-025
    private func picture(adopting head: MachineState, _ next: MachineState, quiet: Bool) -> MachineStage {
        let was = MachineStage(of: record.state), theirs = MachineStage(of: head), now = MachineStage(of: next)
        return quiet || record.awaiting || now < was ? now : theirs > was ? max(pictured, theirs) : pictured
    }
    /// The open card once a confirmed save replaces the present machine.
    // @spec CLI-UI-031, CLI-UI-032, CLI-UI-046, CLI-UI-069, CLI-UI-101, CLI-UI-104, CLI-UI-105
    private func told(adopting head: MachineState, _ next: MachineState, _ rules: Rules) throws -> Record.Told? {
        let old = record.state
        if record.awaiting || rules.catalog.ruleVersion < self.rules.catalog.ruleVersion { return nil }
        if rules.catalog.ruleVersion > self.rules.catalog.ruleVersion {
            // From rule 2 on the factors of earlier stages are already in production, so only new ones are news.
            let new = rules.catalog.stages(next).filter { old.stateVersion < 2 || !old.has($0) }
            // A machine that came from rule 3 moved with its goal, so the higher number is not a longer way. Entering fixed prices brings the next step at once.
            let from = self.rules.catalog.ruleVersion, further = from == 3 && rules.catalog.ruleVersion > 3 || !rules.catalog.risingPrices ? nil : rules.catalog.further(next, than: self.rules.catalog)?.feature
            return .init(stages: new, before: try self.rules.rate(old), after: try rules.rate(next), plan: old.repeatCeiling != nil || old.plan != nil, further: further,
                insights: rules.catalog.ruleVersion > 9 && from > 3 ? next.insights - old.insights : next.insights > 0 ? next.insights : nil, from: from, // @spec CAT-MIG-047
                factor: try rules.growth(old),
                branches: rules.catalog.networks == nil ? nil : opened(from < 5 ? nil : old, next, rules), stronger: self.rules.catalog.growth.flatMap { a in rules.catalog.growth.map { Words.stronger(a, old, $0, next) } },
                arrived: next.companions.isEmpty ? nil : next.companions.map(\.item))
        }
        guard !rules.catalog.stages.isEmpty else { return nil }
        var t = record.told ?? .init(stages: [])
        let new = rules.catalog.stages(next).filter { !old.has($0) && !head.has($0) && !t.stages.contains($0) }
        if !new.isEmpty { t.stages += new; t.add(next.insights - max(old.insights, head.insights)); t.add(branches: opened(head, next, rules)) }
        return t.stages.isEmpty && t.before == nil ? nil : t
    }
    /// Closes the card the player saw. A stage reached meanwhile stays for the next one.
    // @spec CLI-UI-029
    func close(_ card: Card) throws {
        try settle()
        let rest = record.told?.stages.filter { s in !card.stages.contains { $0.feature == s } } ?? [], paid = (record.told?.insights ?? 0) - (card.insights ?? 0)
        try commit { r in r.told = rest.isEmpty ? nil : .init(stages: rest, insights: paid > 0 ? paid : nil) }
    }
    /// Remembers designs the player has looked at. If it cannot be saved they only stay marked as new.
    // @spec CLI-UI-057
    func saw(_ designs: Set<String>) { if !designs.isSubset(of: record.seen ?? []) { try? commit { r in r.seen = (r.seen ?? []).union(designs) } } }
    private var pictured: MachineStage { record.pictured.flatMap(MachineStage.init) ?? MachineStage(of: record.state) }
    /// The large picture has shown a stage completely. If this cannot be saved, the zoom only comes again.
    // @spec CLI-PIC-049, CLI-PIC-050
    func pictured(_ stage: MachineStage) { if stage > pictured, stage <= MachineStage(of: project()) { try? commit { r in r.pictured = stage.rawValue } } }
    /// The machine at this moment, without saving anything.
    private func project() -> MachineState { measured == 0 ? record.state : (try? after(record.state, [wait(measured, away: !active)], rules)) ?? record.state }

    // MARK: History

    private func rows(_ rest: String, _ values: (any Sendable)?...) throws -> [Row] {
        try db.rows("select * from journal \(rest)", values.first ?? nil).map {
            Row(n: $0["n"] as! Int, entry: Entry(eventId: $0["id"] as! String, deltaSeconds: $0["seconds"] as! Int, activity: $0["away"] as! Int == 1 ? "away" : "active", action: try JSONDecoder().decode(Move.self, from: Data(($0["action"] as! String).utf8))),
                upload: $0["upload"] as? String, frozen: $0["frozen"] as! Int == 1)
        }
    }
    private func count(_ sql: String) -> Int { ((try? db.rows("select count(*) as c from \(sql)").first?["c"]) as? Int) ?? 0 }
    /// Decisions the server has not confirmed. `unsent` counts only those it has not received.
    func decisions(unsent: Bool = false) -> Int { count("journal where action <> '{\"kind\":\"wait\"}'\(unsent ? " and upload is null" : "")") }
    var uploading: Bool { count("upload where status = 'sending'") > 0 }
    private var held: Int { count("upload where status <> 'sending'") }
    var confirmed: Bool { base?.anchor != nil }
    var needsCloudSave: Bool { base == nil || record.awaiting }
    var untouched: Bool { !confirmed && decisions() == 0 }
    func lastRow() throws -> Int { try db.rows("select max(n) as n from journal").first?["n"] as? Int ?? 0 }
    func heldUploads() throws -> [(id: String, last: Int)] { try db.rows("select id, last from upload where status <> 'sending' order by last").map { ($0["id"] as! String, $0["last"] as! Int) } }

    /// Freezes unsent history into one upload and saves its exact requests before anything is sent.
    // @spec CLI-SYNC-004, CLI-SYNC-006, CLI-SYNC-016, CLI-SYNC-018, CLI-SYNC-019, CLI-SYNC-020, CLI-SYNC-013
    func nextUpload(start proof: Start?, includingTime: Bool) throws -> Ready {
        // @spec CLI-SYNC-035
        if let needed = record.neededBuild, needed > environment.build { return .nothing }
        if let u = try db.rows("select c.*, u.last from upload u join chunk c on c.upload = u.id and c.ordinal = u.next where u.status = 'sending'").first {
            return .send(.init(id: u["upload"] as! String, ordinal: u["ordinal"] as! Int, last: u["last"] as! Int, key: u["key"] as! String, body: u["body"] as! Data))
        }
        if let b = record.refusedBuild { if b == environment.build { return .nothing }; try commit { r in r.refusedBuild = nil } }
        guard let base, !record.closed, !record.awaiting, !record.importing, !record.cannotSync else { return .nothing }
        let unsent = try rows("where upload is null order by n")
        guard unsent.contains(where: { $0.entry.action.decides || includingTime && confirmed && !record.reviewing && $0.entry.activity == "active" }) else { return .nothing }
        let first = !confirmed && !record.reviewing
        if first && proof == nil { return .needsEvidence }
        var evidence: AppEvidence?, limited: Bool?
        switch proof { case .proven(let e): evidence = e; case .registration: limited = true; default: break }
        struct Numbered: Encodable { var action: Move, activity: String, deltaSeconds: Int, eventId: String, sequence: Int }
        struct Body: Encodable { var appTransaction: String?, base: Position, catalogId: String, chunkIndex: Int, deviceVerificationId: String?, events: [Numbered], final: Bool, limitToRegistration: Bool?, startedAt: String?, uploadId: String }
        let id = newId(), start = started, size = 128
        try commit { r in
            try db.rows("insert into upload(id, base, status, last) values (?, ?, 'sending', ?)", id, compact(base.position), unsent.last!.n)
            for (ordinal, from) in stride(from: 0, to: unsent.count, by: size).enumerated() {
                let part = unsent[from..<min(from + size, unsent.count)], opening = first && ordinal == 0
                let events = part.enumerated().map { Numbered(action: $1.entry.action, activity: $1.entry.activity, deltaSeconds: $1.entry.deltaSeconds, eventId: $1.entry.eventId, sequence: r.next + from + $0) }
                let body = Body(appTransaction: opening ? evidence?.appTransaction : nil, base: base.position, catalogId: base.catalog.catalogId, chunkIndex: ordinal, deviceVerificationId: opening ? evidence?.deviceVerificationId.uuidString.lowercased() : nil,
                    events: events, final: from + size >= unsent.count, limitToRegistration: opening ? limited : nil, startedAt: opening ? stamp(start) : nil, uploadId: id)
                try db.rows("insert into chunk(upload, ordinal, key, body) values (?, ?, ?, ?)", id, ordinal, newId(), Data(compact(body).utf8))
            }
            try db.rows("update journal set upload = ?, frozen = 1 where upload is null", id)
            r.next += unsent.count
        }
        return try nextUpload(start: nil, includingTime: false)
    }
    /// Where this device's numbering starts on the save that the history continues from.
    var firstSequence: Int? { base?.nextSequence }
    /// When this machine started, by the server's clock.
    private var started: Date { serverNow - Double(record.state.tick + measured) }
    /// Seconds of play from before the profile was registered.
    private var early: Int? { record.registered.map { max(0, Int($0.timeIntervalSince(started).rounded(.up))) } }
    /// How to start without Apple's proof, or nil when that would take more than a moment of play and the player has not agreed.
    // @spec CLI-SYNC-014, CLI-SYNC-027
    var startWithoutProof: Start? { early.map { $0 <= 120 || record.limited == true ? .registration : nil } ?? .unproven }
    /// The machine as it would be if time counted from registration. `after` is nil when a purchase, an unlock or anything else needs the missing time.
    // @spec CLI-SYNC-028
    func limitedToRegistration() throws -> (seconds: Int, before: MachineState, after: MachineState?)? {
        try settle()
        guard let base, !confirmed, let early else { return nil }
        let whole = try rows("order by n").map(\.entry)
        var entries = whole, left = max(0, entries.reduce(0) { $0 + $1.deltaSeconds } - early)
        for i in entries.indices { entries[i].deltaSeconds = min(left, entries[i].deltaSeconds); left -= entries[i].deltaSeconds }
        let limited = try rules.outcomes(base.state, entries), full = try rules.outcomes(base.state, whole)
        return (early, record.state, limited?.events == full?.events ? limited?.state : nil)
    }
    func received(_ id: String, next: Int) throws { try commit { _ in try db.rows("update upload set next = ? where id = ?", next, id) } }
    func hold(_ id: String) throws { try commit { _ in try db.rows("update upload set status = 'held' where id = ?", id) } }
    // @spec CLI-REV-003
    func review(_ id: String, conflict: String) throws {
        try commit { r in try db.rows("update upload set status = 'review' where id = ?", id); r.reviewing = true; r.conflict = conflict }
    }
    /// Takes history back that the server will not confirm, so it can be sent again under a new upload ID.
    // @spec CLI-SYNC-017
    func takeBack(_ id: String?, next: Int? = nil, refused: Bool = false) throws {
        try commit { r in
            if let id { try db.rows("update journal set upload = null where upload = ?", id); try db.rows("delete from upload where id = ?", id) }
            else { try db.rows("update journal set upload = null"); try db.rows("delete from upload") }
            if let next { r.next = next }
            if refused { r.refusedBuild = environment.build }
        }
    }

    // MARK: Confirmed saves

    func newestProof() throws -> (id: String, raw: Data)? { try newest.flatMap { n in try n.anchor == nil ? nil : Self.raw("newest", db).map { (n.position.checkpointId, $0) } } }
    func baseProof() throws -> (id: String, raw: Data)? { try base.flatMap { b in try b.anchor == nil ? nil : Self.raw("base", db).map { (b.position.checkpointId, $0) } } }
    func proved(_ id: String) throws { try commit { r in r.proved = id } }

    /// Decides what a newer cloud save means for this one.
    // @spec CLI-SYNC-009, CLI-SYNC-010, CLI-SYNC-021, CLI-ACCT-017, CLI-REC-006, CLI-REV-014, CLI-UI-046
    func consider(_ s: SyncAnswer, raw: Data, heard: Heard) throws -> Step {
        let head = s.head.position
        if let newest, head.isOlder(than: newest.position) { return .ignored }
        guard try db.rows("select 1 from catalog where id = ?", s.head.catalog.catalogId).first != nil else { return .needsCatalog(s.head.catalog) }
        // Another device confirmed these stages first, so they were announced there.
        if let base, let told = record.told, told.before == nil {
            let rest = told.stages.filter { !s.head.state.has($0) || base.state.has($0) }
            if rest.count < told.stages.count { try commit { r in r.told!.stages = rest; if rest.isEmpty { r.told = nil } } }
        }
        if held > 0, record.conflict.map({ !s.conflicts.contains($0) }) ?? true { return .checkHeld }
        defer { if record.conflict != s.conflicts.first { _ = try? commit { r in r.conflict = s.conflicts.first; r.reviewing = !s.conflicts.isEmpty } } }
        if let from = s.recoveredFrom, let newest, newest.anchor != nil, newest.position.generation < head.generation, from.isOlder(than: newest.position), record.proved != newest.position.checkpointId { return .sendProof }
        if !confirmed && s.head.anchor == nil && !record.awaiting { // A new profile. Its first upload starts here.
            if base?.position != head { try commit { r in try keep(raw, s.head); r.next = s.head.nextSequence }; base = s.head; newest = s.head }
            return .waiting
        }
        // While the cloud save is still being loaded nothing can be played here, so time that passes meanwhile is not play.
        let time = try !record.awaiting && rows("where upload is null").contains { $0.entry.activity == "active" }
        if decisions() > 0 || time {
            // The cloud was restored to exactly the save this history continues from.
            if let from = s.recoveredFrom, from.checkpointId == base?.position.checkpointId, base?.position != head, held == 0 { _ = try adopt(raw, heard: heard, through: 0) }
            // A choice or new rules from another device replaced the save this time was spent on. There is nothing to choose here, and the server's clock still counts the time.
            else if decisions() == 0, !uploading, let base, head.generation > base.position.generation || s.head.catalog != base.catalog { _ = try adopt(raw, heard: heard, through: nil); return .adopted }
            // Decisions that no server has seen go on under the new rules, unless one of them no longer fits.
            // @spec CLI-SYNC-036
            else if try rewrites(s), try adopt(raw, heard: heard, through: 0, rewriting: true) {}
            else if !uploading { try commit { r in r.next = s.head.nextSequence } }
            return .waiting
        }
        // The position is not one that this device made, so somebody else plays this save too.
        let foreign = base?.position != head
        _ = try adopt(raw, heard: heard, through: nil)
        if foreign, record.elsewhere != true { try commit { r in r.elsewhere = true } }
        return .adopted
    }
    /// Whether another device moved this save to rules that write decisions differently, while everything made here is still unsent.
    private func rewrites(_ s: SyncAnswer) throws -> Bool {
        guard let base, confirmed, !uploading, held == 0, !record.reviewing, s.conflicts.isEmpty, s.head.catalog != base.catalog else { return false }
        return try Self.rules(s.head.catalog.catalogId, db, environment).countsInText && !rules.countsInText && rows("where frozen = 1").isEmpty
    }
    private func keep(_ raw: Data, _ head: Checkpoint, base: Bool = true) throws {
        for name in base ? ["base", "newest"] : ["newest"] { try db.rows("insert or replace into checkpoint(name, body) values (?, ?)", name, raw) }
    }
    /// Replaces the confirmed save. History after row `through` is kept and applied again. Without `through` nothing is kept.
    /// Returns false when a later decision no longer fits. Then both versions stay and the save needs a review.
    // @spec CLI-SYNC-007, CLI-SYNC-008, CLI-SAVE-009, CLI-TIME-009, CLI-TIME-012, CLI-TIME-015, CLI-TIME-016, CLI-TIME-017
    func adopt(_ raw: Data, heard: Heard, through: Int?, trimmed: Int = 0, puttingAside: Bool = false, finishing: String? = nil, rewriting: Bool = false) throws -> Bool {
        try settle()
        let head = try JSONDecoder().decode(Checkpoint.self, from: raw), rules = try Self.rules(head.catalog.catalogId, db, environment), now = clock.continuous, server = heard.server + (now - heard.continuous)
        var tail = try through.map { try rows("where n > ? order by n", $0) } ?? [], mark = record.mark, continuous = record.continuous, gap = 0
        // An upload can be confirmed on a save that another device has moved meanwhile. What was decided after it takes the form of the new rules too. @spec CLI-SYNC-036
        let rewritten = try rewriting || rules.countsInText && !self.rules.countsInText && !tail.isEmpty && rows("where n > ? and frozen = 1", through!).isEmpty
        if rewritten { for i in tail.indices { tail[i].entry.action = tail[i].entry.action.written(for: rules) } }
        let anchor = instant(head.anchor)
        if let anchor {
            let available = max(0, Int(server.timeIntervalSince(anchor).rounded(.down)))
            if tail.reduce(0, { $0 + $1.entry.deltaSeconds }) > available + 120 {
                var left = available
                for i in tail.indices { tail[i].entry.deltaSeconds = min(left, tail[i].entry.deltaSeconds); left -= tail[i].entry.deltaSeconds }
            }
            mark = anchor + Double(tail.reduce(0) { $0 + $1.entry.deltaSeconds })
            gap = max(0, Int((server.timeIntervalSince(mark) + 1e-3).rounded(.down)))
            mark += Double(gap); continuous = now - max(0, server.timeIntervalSince(mark))
        } else if record.awaiting { mark = server; continuous = now }
        guard case .complete(var state) = try rules.run(head.state, tail.map(\.entry)) else {
            if rewriting { return false }
            try commit { r in
                try keep(raw, head, base: false)
                try db.rows("update journal set upload = 'confirmed' where n <= ?", through!); try db.rows("delete from upload where last <= ?", through!)
                r.reviewing = true; r.next = head.nextSequence
            }
            newest = head
            return false
        }
        let rest = wait(gap, away: true)
        if gap > 0 { state = try after(state, [rest], rules) }
        let told = try told(adopting: head.state, state, rules), was = record.state, renewed = rules.catalog != self.rules.catalog && rules.catalog.ruleVersion == self.rules.catalog.ruleVersion
        let factor = renewed && rules.catalog.ruleVersion > 3 ? try rules.growth(was) : nil
        let picture = picture(adopting: head.state, state, quiet: puttingAside || rules.catalog.ruleVersion != self.rules.catalog.ruleVersion)
        try commit { r in
            r.pictured = picture.rawValue
            if let finishing { try db.rows("delete from request where kind = ?", finishing) }
            if puttingAside || (finishing == "restore" && decisions() > 0) { try putAside() }
            if let through { try db.rows("delete from journal where n <= ?", through); try db.rows("delete from upload where last <= ?", through) } else { try db.rows("delete from journal"); try db.rows("delete from upload") }
            for t in tail { try db.rows("update journal set seconds = ? where n = ?", t.entry.deltaSeconds, t.n); if rewritten { try db.rows("update journal set action = ? where n = ?", compact(t.entry.action), t.n) } }
            if gap > 0 { try append(rest) }
            try keep(raw, head)
            if r.state.operations != state.operations { r.since = .init(tick: state.tick, operations: state.operations) }
            r.told = told; r.state = state; r.catalogId = head.catalog.catalogId; r.mark = mark; r.continuous = continuous
            if !uploading { r.next = head.nextSequence }
            if held == 0 && r.conflict == nil { r.reviewing = false }
            if through == nil { r.reviewing = false; r.conflict = nil; r.refusedBuild = nil }
            r.timed = r.timed || anchor != nil; r.behind = false; r.awaiting = false; r.proved = nil
        }
        base = head; newest = head
        if trimmed > 120 { notices.append(.timeRemoved(seconds: trimmed)) }
        // A change of the rule version has a card instead.
        if renewed { notices.append(.rulesChanged(Words.changes(from: self.rules.catalog, was, to: rules.catalog, state, factor: factor))) }
        self.rules = rules
        return true
    }
    // @spec CLI-ARCH-002, CLI-ARCH-007, CLI-ARCH-009, CLI-ARCH-013
    func restorePosition() throws -> Position {
        guard let base, base.position == newest?.position, decisions() == 0, !uploading,
              !record.reviewing, !record.recovering, !record.closed, record.conflict == nil,
              try saved("restore") == nil else { throw NotNow.gone }
        return base.position
    }
    func submitRestore(_ preview: Courier.Preview) throws {
        guard try restorePosition() == preview.position, record.saveId == preview.save else { throw NotNow.gone }
        struct Body: Encodable { var expected: Position }
        _ = try request("restore", path: "/v1/archives/\(preview.id)/restore", body: Data(compact(Body(expected: preview.position)).utf8))
    }
    // @spec CLI-DEL-018
    struct Delayed: Codable { var raw: Data, heard: Heard, last: Int, trimmed: Int }
    func holdCommit(_ raw: Data, _ heard: Heard, _ last: Int, _ trimmed: Int) throws {
        _ = try request("heldCommit", path: "", body: JSONEncoder().encode(Delayed(raw: raw, heard: heard, last: last, trimmed: trimmed)))
    }
    func reconcileHeld() throws {
        guard let r = try saved("heldCommit") else { return }
        let held = try JSONDecoder().decode(Delayed.self, from: r.body)
        _ = try adopt(held.raw, heard: held.heard, through: held.last, trimmed: held.trimmed, finishing: "heldCommit")
    }
    /// `instead` says that the save played here gave way to another one.
    // @spec CLI-REV-014, CLI-REV-025
    func adoptRestored(_ raw: Data, heard: Heard, instead: Bool = false) throws {
        _ = try adopt(raw, heard: heard, through: nil, puttingAside: decisions(unsent: true) > 0)
        if instead { notices.append(.otherSaveFurther) }
    }

    /// The rules that a confirmed save names and this device does not have yet.
    func missing(_ raw: Data) throws -> CatalogRef? {
        let ref = try JSONDecoder().decode(CatalogOnly.self, from: raw).catalog
        return (try? Self.rules(ref.catalogId, db, environment)) == nil ? ref : nil
    }
    private struct CatalogOnly: Decodable { var catalog: CatalogRef }
    /// Keeps a downloaded catalog only if it is exactly the one the server named and this app can run it.
    // @spec CAT-DIST-005, CAT-DIST-006
    func install(_ ref: CatalogRef, _ body: Data) throws -> Bool {
        struct Description: Decodable { var ruleVersions: [Int] }
        guard sha256(body) == ref.digest, let c = try? JSONDecoder().decode(Rulebook.self, from: body), c.catalogId == ref.catalogId else { return false }
        guard c.minimumBuild <= environment.build, try JSONDecoder().decode(Description.self, from: environment.engine.describe()).ruleVersions.contains(c.ruleVersion) else { try require(build: max(c.minimumBuild, environment.build + 1)); return false }
        try commit { _ in try db.rows("insert or ignore into catalog(id, body) values (?, ?)", ref.catalogId, body) }
        return true
    }
    func has(catalog id: String) throws -> Bool { try db.rows("select 1 from catalog where id = ?", id).first != nil }
    /// Remembers that the cloud save needs a newer app, or that this one can read it again.
    // @spec CLI-SYNC-035
    func needs(build: Int?) throws { if record.neededBuild != build { try commit { r in r.neededBuild = build } } }
    func require(build: Int?) throws { if record.requiredBuild != build { try commit { r in r.requiredBuild = build } } }
    /// The position new rules can start from, once nothing is waiting to be confirmed.
    // @spec CAT-MIG-002, CAT-MIG-010, CAT-MIG-015
    func migrationBase(to target: CatalogRef, from sources: [String]) throws -> Position? {
        guard confirmed, record.catalogId != target.catalogId, sources.contains(record.catalogId), decisions() == 0, count("upload") == 0, !record.closed else { return nil }
        return base!.position
    }

    // MARK: Requests

    /// Saves a request before it is sent. An earlier one of this kind without a known result is returned instead.
    // @spec CLI-SYNC-004, CLI-SYNC-005
    func request(_ kind: String, path: String, body: Data) throws -> (path: String, key: String, body: Data, isNew: Bool) {
        if let r = try saved(kind) { return (r.path, r.key, r.body, false) }
        let key = newId()
        try commit { _ in try db.rows("insert into request(kind, path, key, body) values (?, ?, ?, ?)", kind, path, key, body) }
        return (path, key, body, true)
    }
    func saved(_ kind: String) throws -> (path: String, key: String, body: Data)? { try db.rows("select * from request where kind = ?", kind).first.map { ($0["path"] as! String, $0["key"] as! String, $0["body"] as! Data) } }
    func finish(_ kind: String) throws { try commit { _ in try db.rows("delete from request where kind = ?", kind) } }
    func keepReceipt(_ a: UploadAnswer) throws { try commit { _ in try db.rows("insert or replace into receipt(upload, status, position) values (?, ?, ?)", a.uploadId, a.status, a.head.map { try compact($0.position) }) } }

    // MARK: Recoverable saves

    #if DEBUG && os(iOS)
    func showOtherSave() { notices.append(.otherSaveFurther) }
    private var nextOffer: (@Sendable (inout Upgrade) -> Void)?
    func replaceNextOffer(_ adjust:@escaping @Sendable (inout Upgrade) -> Void) { nextOffer = adjust }
    func removeJourneyRegulator() throws {
        // Keep fields that Swift does not decode but the simulation needs.
        let data = Data(rules.text.utf8)
        var raw = try JSONSerialization.jsonObject(with:data) as! [String:Any]
        var upgrades = raw["upgrades"] as! [[String:Any]]
        guard let index = upgrades.firstIndex(where:{ $0["item"] as? String == "regulator" }) else { throw NotNow.gone }
        upgrades[index]["from"] = "supercomputer"
        raw["upgrades"] = upgrades
        rules = try Rules(engine:environment.engine,catalog:JSONSerialization.data(withJSONObject:raw,options:[.sortedKeys,.withoutEscapingSlashes]))
        _ = try look(.one)
    }
    func replaceJourneySibling() throws {
        let text = rules.text.replacingOccurrences(of:"\"scaling\"",with:"\"replacement\"")
        guard text != rules.text else { throw NotNow.gone }
        rules = try Rules(engine:environment.engine,catalog:Data(text.utf8))
        _ = try look(.one)
    }
    func seedRecovery() throws {
        try putAside()
        try change { $0.recovering = true }
    }
    #endif
    private func putAside() throws {
        let a = Aside(id: "local-" + newId(), deviceName: environment.deviceName, state: record.state, catalogId: record.catalogId, base: try Self.raw("base", db).map { String(decoding: $0, as: UTF8.self) }, entries: try rows("order by n").map(\.entry), refusedBuild: record.refusedBuild)
        try db.rows("insert into aside(id, body) values (?, ?)", a.id, Data(compact(a).utf8))
    }
    func asides() throws -> [Aside] { try db.rows("select body from aside order by rowid").map { try JSONDecoder().decode(Aside.self, from: $0["body"] as! Data) } }
    /// Plays on from a save that was put aside. Unsent play takes its place. The server compares both when it arrives.
    // @spec CLI-REV-033, CLI-REV-034, CLI-REV-035, CLI-REV-036
    func canBringBack() throws -> Bool {
        guard !record.recovering, !record.reviewing, record.conflict == nil, !record.closed, !uploading,
              try db.rows("select 1 from request limit 1").isEmpty,
              try !Vault(store:environment.secrets).blocked(record.saveId, record.profileId) else { return false }
        return true
    }
    func bringBack(_ id: String) throws -> Bool {
        guard try canBringBack(), let a = try asides().first(where: { $0.id == id }) else { return false }
        try settle()
        try commit { r in
            if decisions(unsent: true) > 0 { try putAside() }
            for table in ["journal", "upload"] { try db.rows("delete from \(table)") }
            try db.rows("delete from aside where id = ?", id)
            for e in a.entries { try append(e, frozen: true) }
            if let raw = a.base { try db.rows("insert or replace into checkpoint(name, body) values ('base', ?)", Data(raw.utf8)) } else { try db.rows("delete from checkpoint where name = 'base'") }
            r.pictured = MachineStage(of: a.state).rawValue; r.told = nil; r.state = a.state; r.catalogId = a.catalogId; r.refusedBuild = a.refusedBuild; r.reviewing = false; r.conflict = nil
            r.since = .init(tick: a.state.tick, operations: a.state.operations)
        }
        base = try Self.checkpoint("base", db); rules = try Self.rules(record.catalogId, db, environment)
        return true
    }

    // MARK: Accounts and recovery

    func change(_ work: @Sendable (inout Record) -> Void) throws { try commit { work(&$0) } }
    /// A sign-in for this save. A different installation numbers its events from its own start.
    func signedIn(_ s: Vault.Session) throws {
        if let old = record.deviceId, old != s.deviceId, let u = try db.rows("select id from upload where status = 'sending'").first { try takeBack(u["id"] as? String) }
        try commit { r in r.profileId = s.profileId; r.deviceId = s.deviceId; r.linked = s.linked; r.signedOut = false; r.needsApple = false }
    }
    /// The guest's profile is gone and nothing was ever confirmed. The whole history becomes a first upload again.
    // @spec CLI-ACCT-010
    func startOver() throws {
        try takeBack(nil, next: 1)
        try commit { r in try db.rows("delete from checkpoint"); r.profileId = nil; r.deviceId = nil; r.reviewing = false; r.conflict = nil; r.registered = nil; r.limited = nil }
        base = nil; newest = nil
    }
    /// A new guest profile now starts at this save's confirmed state. Everything after it is sent there.
    // @spec CLI-ACCT-008, CLI-SYNC-017
    func imported(_ raw: Data, _ s: Vault.Session) throws {
        let head = try JSONDecoder().decode(Checkpoint.self, from: raw)
        try takeBack(nil, next: head.nextSequence)
        try commit { r in try keep(raw, head); r.importing = false; r.profileId = s.profileId; r.deviceId = s.deviceId; r.linked = false; r.reviewing = false; r.conflict = nil }
        base = head; newest = head
    }
    func recovery(_ a: RecoveryAnswer) throws {
        let holds = a.status == "rebuilding" || a.status == "choice"
        try commit { r in r.candidate = a.candidate; if !holds { r.recovering = false } }
    }
    func askForAppCheck(_ needed: Bool) { needsAppCheck = needed }

    // MARK: What the player sees

    // @spec CLI-REV-001, CLI-REV-002, CLI-REV-011, CLI-REC-002
    private var status: SaveStatus { record.recovering ? .recovering : record.reviewing ? .review : confirmed && decisions() == 0 ? .synced : .onDevice }
    // @spec CLI-SYNC-014, CLI-REV-013, CLI-REC-003, CLI-REC-005, CLI-ACCT-006, CLI-ACCT-014, CLI-ACCT-015
    private var offers: Set<Offer> {
        let r = record; var all: Set<Offer> = []
        if unsaved != nil || saveFailed { all.insert(.retrySaving) }
        if needsAppCheck && !confirmed { all.insert(.retryAppCheck); if r.registered != nil { all.insert(.syncWithoutAppCheck) } }
        if r.refusedBuild == environment.build { all.insert(.loadCloudSave) }
        if r.needsApple || r.signedOut { all.insert(.signInWithApple) }
        if r.candidate != nil { all.insert(.restoreRecovered) }
        if r.awaiting { all.insert(.playSeparately); if !r.recovering { all.insert(.loadCloudSave) } }
        if r.signedOut { all.insert(.playSeparately) }
        if r.closed { all.insert(.eraseLocalSave) }
        if r.askDeletion { all.insert(.confirmDeletionAgain) }
        return all
    }
    /// Also returns the rules, so that another choice of levels can be shown without asking again.
    struct Look: Sendable { var generation: Int; var store: Store, number: Int, screen: Screen, rules: Rules, record: Record, confirmed: Bool }
    func look(_ batch: Batch) throws -> Look {
        looks += 1; tell(project())
        return Look(generation: base?.position.generation ?? 0, store: self, number: looks, screen: try screen(batch), rules: rules, record: record, confirmed: confirmed)
    }
    private func screen(_ batch: Batch) throws -> Screen {
        let state = project(), status = status
        var shown = notices + (step.map { [.stepReached($0)] } ?? []) + (short.map { [$0.notice] } ?? [])
        if record.behind { shown.append(.connectToRestoreAwayTime) }
        if record.cannotSync { shown.append(.cannotSync) }
        let needed = max(record.requiredBuild ?? 0, record.neededBuild ?? 0), update = needed > environment.build
        if update { shown.append(.updateRequired(build: needed)) }
        let found = record.candidate.map { RecoveredSave(date: instant($0.savedAt) ?? .distantPast, operations: $0.state.operations, cycles: $0.state.cycles, upgrades: $0.state.purchases, warning: "Later progress may be missing. Open the game on another device first, because it may hold a newer save.") }
        let stage = MachineStage(of: state), hub = try Hub(state, rules, update: update, met: record.met ?? [])
        var panel = try Panel(state, rules, status, batch: batch); panel.waiting = WaitingKey(hub, seen: record.seenChoice ?? 0 >= state.choices)
        // @spec CLI-PIC-074
        if !hub.companions.guests.isEmpty { let names = hub.companions.guests.map { rules.catalog.name($0.rawValue) }; panel.spoken["picture"]? += " \(Words.list(names)) \(names.count == 1 ? "sits" : "sit") on the screen." }
        // @spec CLI-PIC-076
        let ended = rules.catalog.ended(state), scene = Surroundings(of: state, ended: ended)
        if scene.outposts { let names = hub.outposts.places.compactMap { p in p.post.map { "\(p.name) at \($0.stageName) with \($0.leader.name)" } }; if !names.isEmpty { panel.spoken["picture"]? += " \(names.count == 1 ? "Outpost" : "Outposts"): \(Words.list(names))." } }
        // @spec CLI-UNI-026
        if scene.worlds, let row = hub.universes.nearest { panel.spoken["picture"]? += " A universe with \(row.name.replacing(" +", with: " and"))." }
        let card = rules.catalog.stages.isEmpty ? nil : told(state).map { Card($0, rules.catalog, away: panel.longest) }
        return Screen(saveId: record.saveId, state: state, panel: panel, status: status, summary: summary, notices: shown, offers: offers, recovery: found, card: card, batch: batch, hub: hub,
            zoomFrom: stage > pictured ? pictured : nil, messages: Message.reached(state, rules.catalog), posted: record.posted ?? [:], scene: scene, lighted: record.lighted, ending: ended && ending(state) == true, ended: ended, xp: earned)
    }
}

extension Upgrade {
    func matches(_ other: Upgrade) -> Bool {
        item == other.item && level == other.level && levels == other.levels && price == other.price &&
        available == other.available && gain == other.gain && effect == other.effect && change == other.change &&
        rateAfter == other.rateAfter && blockedBy == other.blockedBy
    }
}
extension MachineState {
    /// Whether nothing but purchases separates this machine from a later one.
    func bought(into later: MachineState) -> Bool {
        var s = self
        let boosted = { (s: MachineState) in s.boost.map { s.tick < $0.endTick } ?? false }
        guard boosted(s) == boosted(later) else { return false }
        s.tick = later.tick; s.cycles = later.cycles; s.operations = later.operations; s.cyclesRemainder = later.cyclesRemainder; s.opsRemainder = later.opsRemainder; s.away = later.away
        s.cores = later.cores; s.memory = later.memory; s.supplies = later.supplies; s.coolers = later.coolers; s.upgrades = later.upgrades; s.designs = later.designs
        if var n = s.networks, let to = later.networks {
            n.cores = to.cores; n.memory = to.memory; n.supplies = to.supplies; n.links = to.links; n.designs = to.designs
            // Work goes on by itself. A job that ended or started is something else.
            if n.tasks.running.map(\.startId) == to.tasks.running.map(\.startId) { n.tasks.running = to.tasks.running }
            n.challenge?.done = to.challenge?.done ?? ""
            // Outposts grow by themselves, and prices do not follow them.
            if n.outposts?.map(\.companion) == to.outposts?.map(\.companion) { n.outposts = to.outposts; n.spareSeconds = to.spareSeconds }
            // So do universes. One that was completed raises production.
            if n.universes?.done == to.universes?.done, n.universes?.laws == to.universes?.laws { n.universes = to.universes }
            // Goals count what was bought, and no price follows them.
            n.daily = to.daily; n.pass = to.pass
            s.networks = n
        }
        return s == later
    }
}
extension Store {
    /// Buys what a key offered when it was pressed. Fingers are faster than the screen, so the key may still show an offer from before the player's own last purchases.
    /// Then the tap buys the same number of levels at their price now. Whatever else changed the offer refuses the tap. Nil if the tap came after the last level the player could pay.
    // @spec CLI-BUY-010, CLI-BUY-011, CLI-BUY-012, CLI-BUY-022, CLI-BUY-026
    func purchase(_ offered: Upgrade, _ batch: Batch) throws -> TapOutcome? {
        let machine = project()
        let earlier = { [recent, rules, status] in
            try recent.reversed().contains { was in try was.bought(into: machine) && Panel.offer(offered.item, was, rules, status, batch)?.matches(offered) == true }
        }
        guard var actual = try Panel.offer(offered.item, machine, rules, status, batch) else { return try earlier() ? nil : .refused(Brief.changed) }
        #if DEBUG && os(iOS)
        nextOffer?(&actual)
        nextOffer = nil
        #endif
        if try !actual.matches(offered) && !earlier() { return .refused(Brief.changed) }
        guard let price = actual.price, actual.available, actual.levels == offered.levels else { return actual.level == offered.level ? .refused(Brief.changed) : nil }
        let result = try tap(Move(kind: "buy",item: actual.item.rawValue,quotedCost:price.exact,levels:record.state.stateVersion > 1 ? rules.levels(actual.count ?? String(actual.levels)) : nil))
        if result == .saved { recent = (recent + [machine]).suffix(8) }
        return result
    }
}

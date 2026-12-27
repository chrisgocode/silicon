import Foundation
import Observation

/// The game the screens talk to. It shows one save at a time and passes work to that save's store and sync.
@MainActor @Observable public final class Game {
    /// Choices about this device rather than about one save.
    private struct Device: Codable { var selected: String?, wifiOnly = false, ignored: [String] = [] }

    public internal(set) var screen: Screen
    /// What account settings offers this player.
    public private(set) var accountOffers: Set<Offer> = []
    /// The last purchase, for the picture, and whether the settings offer the measurement.
    public private(set) var arrived: Arrived?
    public private(set) var offersMeasuring = false

    @ObservationIgnored let environment: Environment
    @ObservationIgnored private let vault: Vault
    @ObservationIgnored private let settings: Settings
    @ObservationIgnored private(set) var store: Store
    @ObservationIgnored private(set) var courier: Courier
    @ObservationIgnored private var device: Device
    /// Offers that are not about the open save, such as a cloud save this device can load.
    @ObservationIgnored private var extra: Set<Offer> = []
    @ObservationIgnored private var dismissed: Set<Offer> = []
    @ObservationIgnored private var damaged: String?
    /// The comparison on screen, how it was shown, and the one before it.
    @ObservationIgnored private var seen: ConflictAnswer?
    @ObservationIgnored private var shown: Review?
    @ObservationIgnored private var previous: Review?
    /// What the player looks at. None of it is saved or sent.
    @ObservationIgnored private var section: PartGroup?
    @ObservationIgnored private var batch = Batch.one
    @ObservationIgnored private var closed: Card?
    /// The number of the look at the open save that is on screen.
    @ObservationIgnored private var latest = 0
    @ObservationIgnored private(set) var rules: Rules?
    /// The skill tree: whether it is open, what the player began there, and the Insights that were on screen in it.
    @ObservationIgnored var treeOpen = false
    @ObservationIgnored var view = TreeView()
    @ObservationIgnored var seenInsights = 0
    /// Opens with the first answer about a newer save, while another device may have played this one.
    @ObservationIgnored private var newer: Latch?
    @ObservationIgnored private var spokenStep: String?
    /// Open designs the player has seen on this device, and those on screen since the section was opened.
    @ObservationIgnored private var seenDesigns: Set<String> = []
    @ObservationIgnored private var looked: Set<String> = []

    /// Read by sync work on other threads.
    private final class Settings: Sendable {
        private let lock = NSLock(); nonisolated(unsafe) private var value = false
        var wifiOnly: Bool { get { lock.withLock { value } } set { lock.withLock { value = newValue } } }
    }

    // MARK: Opening

    /// Opens the selected save. It never waits for a server.
    // @spec CLI-PLAY-001, CLI-PLAY-002, CLI-SAVE-004, CLI-SAVE-005, CLI-SAVE-011
    public static func launch(_ environment: Environment) async throws -> Game {
        try FileManager.default.createDirectory(at: folder(environment), withIntermediateDirectories: true)
        var device = (try? JSONDecoder().decode(Device.self, from: Data(contentsOf: environment.directory.appendingPathComponent("device.json")))) ?? Device()
        let saves = try saves(environment)
        var id = device.selected.flatMap { saves.contains($0) ? $0 : nil } ?? saves.first, damaged: String?, store: Store?
        if let known = id {
            do { store = try Store(url: url(known, environment), environment: environment) } catch let e where isDamage(e) { damaged = known }
        }
        if store == nil {
            // A damaged save stays where it is until the player decides. Meanwhile a temporary machine fills the screen.
            id = damaged ?? newId()
            let file = damaged == nil ? url(id!, environment) : FileManager.default.temporaryDirectory.appendingPathComponent(newId() + ".sqlite")
            store = try await fresh(file, id!, nil, environment)
        }
        device.selected = id
        let game = Game(environment, device, store!, id!, damaged)
        try? game.keepDevice()
        await store!.launch()
        try await game.begin()
        return game
    }
    private init(_ e: Environment, _ d: Device, _ s: Store, _ id: String, _ damaged: String?) {
        environment = e; device = d; store = s; self.damaged = damaged; vault = Vault(store: e.secrets); settings = Settings(); settings.wifiOnly = d.wifiOnly
        screen = Screen(saveId: id)
        courier = Courier(store: s, saveId: id, environment: e, allowed: { false }, changed: {})
    }
    deinit { courier.life.end() }

    private static func folder(_ e: Environment) -> URL { e.directory.appendingPathComponent("saves", isDirectory: true) }
    private static func url(_ id: String, _ e: Environment) -> URL { folder(e).appendingPathComponent(id + ".sqlite") }
    /// Newest first.
    private static func saves(_ e: Environment) throws -> [String] {
        try FileManager.default.contentsOfDirectory(at: folder(e), includingPropertiesForKeys: [.contentModificationDateKey]).filter { $0.pathExtension == "sqlite" }
            .sorted { (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast > (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
            .map { $0.deletingPathExtension().lastPathComponent }
    }
    /// A full disk, a locked phone or a busy file is not damage. Nothing is deleted either way.
    private static func isDamage(_ e: any Error) -> Bool { if let f = e as? Database.Failure { return ![5, 6, 13, 14, 23].contains(f.code & 0xff) } else { return e is DecodingError } }
    private static func fresh(_ file: URL, _ id: String, _ session: Vault.Session?, _ e: Environment, offset: Double? = nil) async throws -> Store {
        let store = try Store(creating: file, saveId: id, session: session, offset: offset, environment: e)
        #if os(iOS)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: file.path)
        #endif
        return store
    }
    private func keepDevice() throws { try Data(compact(device).utf8).write(to: environment.directory.appendingPathComponent("device.json"), options: .atomic) }
    /// Starts the sync for the open save and shows it.
    private func begin() async throws {
        let id = device.selected!, environment = environment, settings = settings
        courier.life.end()
        courier = Courier(store: store, saveId: id, environment: environment, allowed: { environment.connection() == .wifi || environment.connection() == .mobile && !settings.wifiOnly }, changed: { [weak self] in await self?.show() })
        dismissed = []; seen = nil; shown = nil; previous = nil; section = nil; closed = nil; looked = []; seenDesigns = await store.record.seen ?? []
        treeOpen = false; view = TreeView(); seenInsights = await store.record.seenInsights ?? 0
        extra = damaged == nil ? [] : [.replaceDamagedSave]
        if try damaged == nil && orphan() != nil { extra.formUnion([.loadCloudSave, .playSeparately]) }
        try await display()
        if damaged == nil { await ask() }
        // The App Store may answer late or never, so nothing waits for it.
        Task { [environment] in offersMeasuring = await environment.origin().isTest }
    }
    /// Asks for the newest save. If another device has played this one, the first decision waits a moment for the answer.
    // @spec CLI-SYNC-030
    private func ask() async {
        let online = environment.connection() == .wifi || environment.connection() == .mobile && !wifiOnly
        let shared = await store.record.elsewhere == true
        newer = online && shared ? Latch() : nil
        await courier.sync(everything: true, answered: newer)
    }
    /// A sign-in this device still has for a save whose file is gone, as after a reinstall.
    private func orphan() throws -> String? {
        let here = try Set(Self.saves(environment))
        return try vault.sessions().keys.filter { try !here.contains($0) && !device.ignored.contains($0) && !vault.unplayed().contains($0) }.sorted().first
    }
    private func display() async throws { try put(try await look()) }
    /// What the store holds at one moment. Taken in one step, so its parts belong together.
    func look() async throws -> Store.Look { try await store.look(batch) }
    /// Shows it. Updates overlap, and on a busy phone an earlier look can arrive after a later one.
    // @spec CLI-UI-111
    func put(_ look: Store.Look) throws {
        guard look.store === store, look.number > latest else { return }
        latest = look.number
        var next = look.screen
        let rules = look.rules, r = look.record
        self.rules = rules
        if next.batch != batch { next.batch = batch; next.panel = try Panel(next.state, rules, next.status, batch: batch) } // Chosen while the store was busy.
        if next.card == closed { next.card = nil }
        // Once the machine has sections, designs no longer stand below the parts.
        if screen.panel.designs != nil && next.panel.designs == nil { leaveDesigns() }
        next.tree = tree(next.state); next.held = screen.held
        next.panel.mark(seen: seenDesigns, insights: seenInsights)
        let sections = next.panel.sections
        // The first look goes to where something can be bought. After that only the player switches.
        if !sections.contains(where: { $0.section == section }) { section = (sections.first { $0.affordable } ?? sections.first)?.section }
        next.section = section
        if section == .designs || next.panel.designs != nil { looked.formUnion(next.panel.openDesigns) }
        next.offers = next.offers.union(extra).subtracting(dismissed)
        let account: Set<Offer> = r.closed || r.linked && !r.signedOut && !r.needsApple ? [] : !r.linked && look.confirmed ? [.linkApple] : [.signInWithApple]
        let news = next.card.flatMap { card in card.stages.count > (screen.card?.stages.count ?? -1) ? card.spoken : nil }
        if next != screen { screen = next }
        if let news { environment.announce(news) } // @spec CLI-UI-030
        let step = next.notices.lazy.compactMap { if case .stepReached(let what) = $0 { what } else { nil } }.first
        if step != spokenStep { spokenStep = step; if let step { environment.announce(Words.aloud(step)) } } // @spec CLI-UI-100
        if account != accountOffers { accountOffers = account }
    }
    func show() async { try? await display() }
    /// What was on screen is no longer new.
    // @spec CLI-UI-057
    private func leaveDesigns() {
        guard !looked.isEmpty else { return }
        seenDesigns.formUnion(looked); looked = []
        Task { [store, seenDesigns] in await store.saw(seenDesigns) }
    }

    // MARK: Playing

    /// Settles elapsed time. The app calls it while visible, at any rate.
    // @spec CLI-PLAY-007
    public func refresh() async { await store.refresh(); await show() }
    public func tap(_ tap: Tap) async -> TapOutcome {
        guard damaged == nil else { return .refused("This save is damaged. Choose what to do with it first.") }
        let move: Move = switch tap {
        case .buy(let item, let levels, let quoted): Move(kind: "buy", item: item.rawValue, quotedCost: quoted, levels: screen.state.stateVersion > 1 ? levels : nil)
        case .overclock: Move(kind: "overclock")
        case .research(let project, let quoted): Move(kind: "startResearch", item: project, quotedCost: quoted)
        case .repeatOn(let ceiling): Move(kind: "repeatOn", ceiling: ceiling)
        case .repeatOff: Move(kind: "repeatOff")
        case .plan(let order, let ceiling): Move(kind: "planOn", ceiling: ceiling, order: order)
        case .stopPlan: Move(kind: "planOff")
        case .learn(let skill, let quoted): Move(kind: "learn", item: skill.rawValue, quotedInsights: quoted) // @spec CLI-UI-091
        }
        if newer != nil { screen.held = tap; await letAnswer(); screen.held = nil }
        let outcome = await decide(move)
        if outcome == .saved { await courier.sync(everything: false) }
        await show()
        return outcome
    }
    // @spec CLI-PIC-015, CLI-PIC-016, CLI-PIC-018
    func decide(_ move: Move) async -> TapOutcome {
        let outcome = (try? await store.tap(move)) ?? .refused("The game could not work this out. Nothing was changed.")
        if outcome == .saved, let target = target(move, await store.record.state) { arrived = Arrived(number: (arrived?.number ?? 0) + 1, target: target) }
        return outcome
    }
    /// What a saved decision changed in the picture. Overclock glows instead.
    private func target(_ m: Move, _ s: MachineState) -> Target? {
        switch m.kind {
        case "learn", "rebuild": return .machine
        case "startResearch": return .lab(max(0, s.running.count - 1))
        case "buy":
            guard let item = m.item.map({ Item($0) }), let book = rules?.catalog else { return nil }
            if let part = [Item.core: PartGroup.compute, .memory: .memory, .supply: .power][item] { return .place(part) }
            if let mark = book.built(s).firstIndex(where: { $0.item == item.rawValue }) { return .mark(mark) }
            guard let shop = book.shop else { return item == .cooler ? .coolers : PartGroup.allCases.first { $0.items.contains(item) }.map { .section($0) } }
            return shop.upgrades.first { $0.item == item.rawValue }.map { $0.raises == "awaySeconds" ? .coolers : .section(PartGroup(raising: $0.raises)) }
        default: return nil
        }
    }
    /// The large picture has shown this stage completely. The next zoom starts there.
    // @spec CLI-PIC-049
    public func pictured(_ stage: MachineStage) async { await store.pictured(stage); await show() }
    /// Waits at most one second for the first answer about a newer save. The decision then meets the save that is current.
    // @spec CLI-SYNC-030, CLI-SYNC-031
    func letAnswer() async {
        guard let newer else { return }
        await newer.wait(atMost: 1, environment.clock)
        self.newer = nil
    }
    /// Opens a section, sets how many levels a tap buys, and closes the card. None of them is a decision in the game.
    // @spec CLI-UI-038, CLI-UI-039
    public func show(_ section: PartGroup) {
        if self.section == .designs && section != .designs { leaveDesigns() }
        self.section = section; screen.section = section
        if section == .designs { looked.formUnion(screen.panel.openDesigns) }
    }
    // @spec CLI-UI-017, CLI-UI-020
    public func buy(_ batch: Batch) {
        self.batch = batch
        guard let rules, var panel = try? Panel(screen.state, rules, screen.status, batch: batch) else { return }
        panel.mark(seen: seenDesigns, insights: seenInsights)
        screen.batch = batch; screen.panel = panel
    }
    // @spec CLI-UI-029
    public func closeCard() {
        guard let card = screen.card else { return }
        closed = card; screen.card = nil
        Task { try? await store.close(card); if closed == card { closed = nil } }
    }
    // @spec CLI-SYNC-025, CLI-UI-099
    public func enterBackground() async { await saveOrders(); leaveDesigns(); await store.saw(seenDesigns); await store.enterBackground(); await courier.hurry(); await show() }
    /// Syncs because the player asked for it. If the App Store has to be asked first, the screen offers that instead.
    // @spec CLI-SYNC-029
    public func syncNow() async throws {
        do { try await courier.alone { try await $0.syncNow() } } catch { try await display(); if !screen.offers.contains(.retryAppCheck) { throw error } }
        try await display()
    }
    public func enterForeground() async { await store.enterForeground(); await show(); await ask() }
    public func connectionChanged() async { await courier.sync(everything: true) }
    // @spec CLI-SYNC-003
    public var wifiOnly: Bool {
        get { device.wifiOnly }
        set { device.wifiOnly = newValue; settings.wifiOnly = newValue; try? keepDevice() }
    }
    /// Returns when all sync work has finished or waits for the clock, the network or the player.
    public func idle() async { await courier.idle() }

    // MARK: Offers

    // @spec CLI-SAVE-003, CLI-SAVE-005, CLI-SAVE-011, CLI-SYNC-014, CLI-REC-004, CLI-REC-005
    public func accept(_ offer: Offer) async throws {
        defer { extra.remove(offer) }
        switch offer {
        case .linkApple: try await link()
        case .signInWithApple: try await signIn()
        case .retrySaving: guard try await store.retrySaving() == .saved else { throw NotNow(errorDescription: "This could not be saved. Free some space and try again.") }; await courier.sync(everything: false)
        case .retryAppCheck:
            do { try await courier.alone { try await $0.checkApp(refresh: true) } } catch { throw NotNow(errorDescription: "The App Store did not confirm this app. Your play is safe on this device. Please try again.") }
            await courier.sync(everything: true)
        case .syncWithoutAppCheck: _ = try await syncWithoutAppCheck(confirmed: true)
        case .restoreRecovered: try await courier.alone { try await $0.restoreRecovered() }
        case .loadCloudSave:
            if extra.contains(.loadCloudSave), let id = try orphan(), let session = try vault.session(id) { extra = []; try await create(id, session) }
            else { try await courier.alone { try await $0.loadCloudSave() } }
        case .playSeparately:
            if extra.contains(.playSeparately) {
                device.ignored += try vault.sessions().keys.filter { id in !(try Self.saves(environment)).contains(id) }
                extra.subtract([.loadCloudSave, .playSeparately]); try keepDevice()
            } else { try await create(newId(), nil) }
        case .replaceDamagedSave: try await replaceDamaged()
        case .eraseLocalSave: _ = try await eraseLocalSave(confirmed: true)
        case .confirmDeletionAgain: _ = try await deleteAccount(confirmed: true)
        }
        extra.remove(offer)
        try await display()
    }
    /// Counts play from when this device first reached the server, because the App Store gave no proof of an earlier start.
    // @spec CLI-SYNC-014, CLI-SYNC-028
    public func syncWithoutAppCheck(confirmed: Bool) async throws -> Guarded {
        guard let r = try await store.limitedToRegistration() else { throw NotNow.gone }
        if !confirmed {
            let time = Words.span(r.seconds), show = { Words.grouped($0) }
            guard let after = r.after else { return .needsConfirmation(losing: "Some purchases or unlocks need the \(time) this machine ran before it first connected. Nothing is lost now. The server keeps both saves and you can compare them. It confirms this machine by itself once that much time has passed.") }
            return .needsConfirmation(losing: "The \(time) this machine ran before it first connected would not count. Operations go from \(show(r.before.operations)) to \(show(after.operations)), and Cycles from \(show(r.before.cycles)) to \(show(after.cycles)). You keep every purchase.")
        }
        try await store.change { $0.limited = true }; await store.askForAppCheck(false)
        await courier.sync(everything: true)
        try await display()
        return .done
    }
    public func dismiss(_ offer: Offer) { dismissed.insert(offer); screen.offers.remove(offer) }
    /// Keeps the damaged files next to the saves and starts a new machine.
    private func replaceDamaged() async throws {
        guard let id = damaged else { return }
        let aside = environment.directory.appendingPathComponent("damaged/\(newId())", isDirectory: true), files = FileManager.default
        try files.createDirectory(at: aside, withIntermediateDirectories: true)
        for f in try files.contentsOfDirectory(at: Self.folder(environment), includingPropertiesForKeys: nil) where f.lastPathComponent.hasPrefix(id) { try files.moveItem(at: f, to: aside.appendingPathComponent(f.lastPathComponent)) }
        damaged = nil
        try await create(newId(), nil)
    }

    // MARK: Two saves

    /// Loads the current comparison. Fields that differ from the one shown before are named in `changed`.
    // @spec CLI-REV-004, CLI-REV-005, CLI-REV-007, CLI-REV-016, CLI-REV-017
    public func openReview() async throws -> Review {
        let c = try await courier.alone { try await $0.comparison() }
        if c.comparisonId != seen?.comparisonId { previous = shown }
        let sides = [(Choice.cloud, c.cloud as BranchAnswer?), (.proposed, c.proposed), (.bounded, c.bounded)]
        let newest = sides.compactMap { $0.1?.state.stateVersion }.max()!
        let versions = sides.compactMap { choice, b in b.map { b in
            SaveVersion(choice: choice, deviceName: b.deviceName, operations: b.state.operations, cycles: b.state.cycles, purchases: b.purchaseCount, jobs: b.state.running.map { "\(rules?.catalog.name($0.feature ?? "parallelism") ?? "Research") level \($0.level)" },
                olderRules: b.state.stateVersion < newest ? "This save is on older rules. Its production and Cycles will be raised when it moves to the new ones." : nil,
                insights: b.state.stateVersion > 3 ? b.state.insights : nil, skills: b.state.stateVersion > 3 ? b.state.skills.count : nil)
        } }
        let clock = c.reason == "clock"
        var r = Review(comparisonId: c.comparisonId, versions: versions, choices: Set(c.choices.compactMap(Choice.init)), lastSharedSync: instant(c.lastSyncAt), timeAdjustment: max(0, c.claimedSeconds - (c.availableSeconds ?? c.claimedSeconds)),
            recommended: clock ? nil : .cloud, why: clock ? "This device counted more time than has really passed. You can wait, or keep what fits." : "The cloud save is already shared with your other devices. The purchases in the two saves cannot both be kept.", changed: [])
        if let old = previous {
            let fields: [(String, (Review) -> [String])] = [("deviceName", { $0.versions.map(\.deviceName) }), ("operations", { $0.versions.map(\.operations) }), ("cycles", { $0.versions.map(\.cycles) }), ("purchases", { $0.versions.map { String($0.purchases) } }), ("jobs", { $0.versions.map { $0.jobs.joined() } }), ("timeAdjustment", { [String($0.timeAdjustment)] }), ("choices", { $0.choices.map(\.rawValue).sorted() })]
            r.changed = Set(fields.filter { $0.1(old) != $0.1(r) }.map(\.0))
        }
        seen = c; shown = r
        return r
    }
    // @spec CLI-REV-006
    public func choose(_ choice: Choice) async throws -> ChoiceOutcome {
        guard let seen else { return .chooseAgain }
        let outcome = try await courier.alone { try await $0.choose(choice, shown: seen) }
        if outcome != .chooseAgain { self.seen = nil; shown = nil; previous = nil }
        try await display()
        return outcome
    }
    // @spec CLI-REV-008
    public func postponeReview() {}

    // @spec CLI-REV-010
    public func recoverableSaves() async throws -> [RecoverableSave] {
        let local = try await store.asides().map { RecoverableSave(id: $0.id, deviceName: $0.deviceName, operations: $0.state.operations, cycles: $0.state.cycles, expires: nil, onThisDevice: true) }
        guard try vault.session(device.selected!) != nil, let cloud = try? await courier.alone({ try await $0.archives() }) else { return local }
        return local + cloud.map { RecoverableSave(id: $0.archiveId, deviceName: $0.branch.deviceName, operations: $0.branch.state.operations, cycles: $0.branch.state.cycles, expires: instant($0.expiresAt), onThisDevice: false) }
    }
    // @spec CLI-REV-010, CLI-REV-012
    public func restore(_ id: String, confirmed: Bool) async throws -> Guarded {
        guard confirmed else { return .needsConfirmation(losing: "This save replaces the current one. The current one stays recoverable for 90 days.") }
        if id.hasPrefix("local-") {
            guard try await courier.alone({ try await $0.store.bringBack(id) }) else { throw NotNow.gone }
            await courier.sync(everything: true)
        } else { try await courier.alone { try await $0.restore(archive: id) } }
        try await display()
        return .done
    }

    // MARK: Accounts

    /// A guest with progress is linked first, so the machine keeps its history.
    // @spec CLI-ACCT-011
    public func signInWithApple() async throws {
        let r = await store.record
        if !r.linked, !r.signedOut, damaged == nil, await !store.untouched { try await link() } else { try await signIn() }
    }
    private func link() async throws {
        if try await !courier.alone(within: 10, { try await $0.link() }) { extra.insert(.signInWithApple) }
        extra.remove(.linkApple)
        await courier.sync(everything: true)
        try await display()
    }
    /// Opens the save that belongs to the Apple Account. The save on screen is never sent to another profile.
    // @spec CLI-ACCT-002, CLI-ACCT-012, CLI-ACCT-015
    private func signIn() async throws {
        let a = try await courier.alone(within: 10) { try await $0.signIn() }, session = Vault.Session(a)
        for id in try Self.saves(environment) {
            guard let other = id == device.selected ? store : try? Store(url: Self.url(id, environment), environment: environment), await other.record.profileId == a.profileId, await !other.record.closed else { continue }
            try vault.keep(session, for: id); try await other.signedIn(session)
            if id == device.selected { try await begin() } else { try await open(save: id) }
            return
        }
        try await create(try vault.sessions().first { $0.value.profileId == a.profileId }?.key ?? newId(), session)
    }
    /// Local saves on this device, by `saveId`.
    // @spec CLI-SAVE-006
    public func savesOnDevice() throws -> [String] { try Self.saves(environment) }
    public func open(save: String) async throws {
        let next = try Store(url: Self.url(save, environment), environment: environment)
        await store.enterBackground(); await courier.handOver()
        try await use(next, save)
    }
    private func use(_ next: Store, _ id: String) async throws {
        courier.life.end()
        store = next; latest = 0; device.selected = id; try keepDevice()
        await next.launch()
        let r = await next.record
        // Opening a guest's save again continues it. Its lost sign-in is replaced as on a new phone.
        if r.signedOut, !r.linked { try await next.change { $0.signedOut = false } }
        try await begin()
    }
    private func create(_ id: String, _ session: Vault.Session?) async throws {
        if damaged == nil { await store.enterBackground(); await courier.handOver() }
        let next = try await Self.fresh(Self.url(id, environment), id, session, environment, offset: store.record.offset)
        if let session { try vault.keep(session, for: id) }
        try await use(next, id)
    }
    private func unsent() async -> String? {
        let n = await store.decisions(), s = screen.state
        return n == 0 ? nil : "\(n) \(n == 1 ? "decision is" : "decisions are") not in the cloud yet. This machine has \(Words.grouped(s.operations)) Operations and \(Words.grouped(s.cycles)) Cycles."
    }
    // @spec CLI-ACCT-001, CLI-ACCT-002, CLI-ACCT-018
    public func signOut(confirmed: Bool) async throws -> Guarded {
        await courier.handOver()
        let r = await store.record
        if !confirmed {
            if !r.linked { extra.insert(.linkApple); try await display(); return .needsConfirmation(losing: "This guest save has no Apple Account. Without one, only this device can open it. Link it first to keep it safe.") }
            if let unsent = await unsent() { return .needsConfirmation(losing: "\(unsent) It stays on this device and syncs when you sign in again.") }
        }
        courier.life.end()
        try vault.leave(device.selected!)
        try await store.change { $0.signedOut = true }
        try await begin()
        return .done
    }
    // @spec CLI-ACCT-003
    public func eraseLocalSave(confirmed: Bool) async throws -> Guarded {
        await courier.handOver()
        let r = await store.record, unsent = await unsent()
        if !confirmed, !r.closed, unsent != nil || !r.linked {
            return .needsConfirmation(losing: unsent ?? "This guest save has no Apple Account, so its cloud copy cannot be opened again.")
        }
        let id = device.selected!
        courier.life.end()
        try vault.leave(id)
        let next = newId(), new = try await Self.fresh(Self.url(next, environment), next, nil, environment, offset: r.offset)
        try await use(new, next)
        for f in try FileManager.default.contentsOfDirectory(at: Self.folder(environment), includingPropertiesForKeys: nil) where f.lastPathComponent.hasPrefix(id) { try FileManager.default.removeItem(at: f) }
        return .done
    }
    // @spec CLI-ACCT-004, CLI-ACCT-006
    public func deleteAccount(confirmed: Bool) async throws -> Guarded {
        guard confirmed else { return .needsConfirmation(losing: "Your account, cloud save, rankings and devices are deleted for good. The save on this device stays until you erase it.") }
        defer { Task { await self.show() } }
        try await courier.alone { try await $0.deleteAccount() }
        try await display()
        return .done
    }
}

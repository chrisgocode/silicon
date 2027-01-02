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
    /// What the last answers said about the ranking.
    public internal(set) var ranking = Ranking()

    @ObservationIgnored let environment: Environment
    /// Taps on buy keys that are not saved yet.
    @ObservationIgnored private var buying = 0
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
    /// The skill that was selected last in the tree of this save.
    @ObservationIgnored public private(set) var lastSkill: Item?
    // @spec CLI-TREE-048
    public func keep(skill: Item) { guard skill != lastSkill else { return }; lastSkill = skill; Task { [store] in await store.keep(skill: skill.rawValue) } }
    /// Whether Skills shows the perks and not the tree. It stays so until another save opens.
    // @spec CLI-PERK-011
    public internal(set) var perksShown = false
    /// Whose card was open last in this session.
    @ObservationIgnored public internal(set) var lastCompanion: Item?
    /// Opens with the first answer about a newer save, while another device may have played this one.
    @ObservationIgnored private var newer: Latch?
    @ObservationIgnored private var spokenStep: String?
    @ObservationIgnored private var spokenShort: String?
    /// Open designs the player has seen on this device, and those on screen since the section was opened.
    @ObservationIgnored private var seenDesigns: Set<String> = []
    @ObservationIgnored private var looked: Set<String> = []

    /// Read by sync work on other threads.
    private final class Settings: Sendable {
        private let lock = NSLock(); nonisolated(unsafe) private var value = false
        var wifiOnly: Bool { get { lock.withLock { value } } set { lock.withLock { value = newValue } } }
    }

    @ObservationIgnored var profiles: Profiles?
    var profile: Profiles.Card?
    var closedAccount = false
    private(set) var closedNumber: Int?
    private var profileIdentity: String?
    private var resetTarget: Profiles.Reset?
    private var profileSave: String?
    @ObservationIgnored private var browsingOpen = false
    // @spec CLI-OWN-011, CLI-OWN-028, CLI-PROF-005
    func reloadProfile() {
        resetTarget = nil
        do {
            if profiles == nil { profiles = try Profiles(environment.directory) }
            guard let save = device.selected else { return }
            closedNumber = nil
            if closedAccount {
                try profiles?.remove(save, entire: true)
                closedNumber = try profiles?.closedNumber(save)
                profile = nil
            }
            else { profile = try profiles?.open(save, verified: profileIdentity) }
        } catch {
            profile = nil
            if let save = device.selected, !closedAccount { resetTarget = try? profiles?.resetTarget(save) }
        }
    }
    func resetProfile() throws {
        guard let resetTarget, let profiles, !closedAccount, resetTarget.save == device.selected else { throw NotNow.gone }
        try profiles.reset(resetTarget)
        reloadProfile()
        guard profile != nil else { throw NotNow.gone }
    }
    func saveProfile(_ value: Appearance, original: Profiles.Card, choosing: Bool = false) throws {
        guard let profiles, !closedAccount, original.save == screen.saveId else { throw NotNow.gone }
        profile = try profiles.write(value, for: original, choosing: choosing)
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
        // A sibling save may have been retired by an accepted deletion while
        // this one was inactive. Check before starting the next courier.
        if profiles == nil { profiles = try? Profiles(environment.directory) }
        if (try? profiles?.closedNumber(id)) != nil, await !store.record.closed {
            try await store.change { $0.closed = true }
            try vault.keep(nil,for:id)
        }
        courier.life.end()
        courier = Courier(store: store, saveId: id, environment: environment, allowed: { environment.connection() == .wifi || environment.connection() == .mobile && !settings.wifiOnly }, changed: { [weak self] in await self?.show() })
        profile = nil; profileSave = nil; browsingOpen = false; profileIdentity = nil; closedAccount = false
        batch = .one; arrived = nil; restorePreview = nil; dismissed = []; section = nil; closed = nil; looked = []; seenDesigns = await store.record.seen ?? []
        treeOpen = false; perksShown = false; view = TreeView(); ranking = Ranking(); seenInsights = await store.record.seenInsights ?? 0; lastSkill = await store.record.skill.map { Item($0) } // @spec CLI-RANK-014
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
        if r.closed != closedAccount || profileSave != r.saveId || profileIdentity != r.profileId {
            profileSave = r.saveId; closedAccount = r.closed; profileIdentity = r.profileId
            reloadProfile()
        }
        self.rules = rules
        if next.batch != batch { let waiting = next.panel.waiting; next.batch = batch; next.panel = try Panel(next.state, rules, next.status, batch: batch); next.panel.waiting = waiting } // Chosen while the store was busy.
        if next.card == closed { next.card = nil }
        // Once the machine has sections, designs no longer stand below the parts.
        if screen.panel.designs != nil && next.panel.designs == nil { leaveDesigns() }
        next.tree = tree(next.state); next.held = screen.held
        next.panel.mark(seen: seenDesigns, insights: seenInsights)
        let sections = next.panel.sections
        // The first look goes to where something can be bought. After that only the player switches.
        if !sections.contains(where: { $0.section == section }) { section = (sections.first { $0.affordable && $0.section != .designs } ?? sections.first)?.section }
        next.section = section
        if browsingOpen { looked.formUnion(next.panel.openDesigns) }
        next.offers = next.offers.union(extra).subtracting(dismissed)
        let account: Set<Offer> = r.closed || r.linked && !r.signedOut && !r.needsApple ? [] : !r.linked && look.confirmed ? [.linkApple] : [.signInWithApple]
        let news = next.card.flatMap { card in card.stages.count > (screen.card?.stages.count ?? -1) ? card.spoken : nil }
        if next != screen { screen = next }
        // @spec CLI-UI-030
        if let news { environment.announce(news) }
        let step = next.notices.lazy.compactMap { if case .stepReached(let what) = $0 { what } else { nil } }.first
        if step != spokenStep { spokenStep = step; if let step { environment.announce(Words.aloud(step)) } } // @spec CLI-UI-100
        // @spec CLI-JOB-008, CLI-JOB-016
        let short = next.notices.lazy.compactMap { switch $0 { case .jobsFinished(let what), .challengeFinished(let what), .universesFinished(let what), .extras(let what): what; default: nil } }.first
        if short != spokenShort { spokenShort = short; if let short { environment.announce(short) } }
        if account != accountOffers { accountOffers = account }
    }
    func show() async { try? await display() }
    /// What was on screen is no longer new.
    // @spec CLI-UI-057
    func browseOpen() {
        browsingOpen = true
        looked.formUnion(screen.panel.openDesigns)
    }
    func finishBrowsing() {
        browsingOpen = false
        guard !looked.isEmpty else { return }
        leaveDesigns()
        // Returning before the next clock refresh must show the same read state.
        buy(batch)
    }
    func sawBuilt(_ item: Item) { looked.insert(item.rawValue) }
    private func leaveDesigns() {
        guard !looked.isEmpty else { return }
        seenDesigns.formUnion(looked); looked = []
        Task { [store, seenDesigns] in await store.saw(seenDesigns) }
    }

    // MARK: Playing

    /// Settles elapsed time. The app calls it while visible, at any rate.
    // @spec CLI-PLAY-007
    public func refresh() async { await store.refresh(); await show() }
    public func tap(_ tap: Tap) async -> TapOutcome { await self.tap(tap,checking:nil) }
    func tap(_ tap: Tap, checking preview: Store.Preview?) async -> TapOutcome {
        let origin = store
        guard damaged == nil else { return .refused("This save is damaged. Choose what to do with it first.") }
        let version = screen.state.stateVersion, move = switch tap {
        case .buy(let item, let levels, let quoted): Move(kind: "buy", item: item.rawValue, quotedCost: quoted, levels: version > 1 ? .init(String(levels), text: version > 4) : nil)
        case .take(let item, let count, let quoted): Move(kind: "buy", item: item.rawValue, quotedCost: quoted, levels: version > 1 ? .init(count, text: version > 4) : nil) // @spec CLI-UI-126
        case .overclock: Move(kind: "overclock")
        case .research(let project, let quoted): Move(kind: "startResearch", item: project, quotedCost: quoted)
        case .repeatOn: Move(kind: "repeatOn", ceiling: Move.unlimited(version))
        case .repeatOff: Move(kind: "repeatOff")
        case .plan(let order): Move(kind: "planOn", ceiling: Move.unlimited(version), order: order)
        case .stopPlan: Move(kind: "planOff")
        case .learn(let skill, let quoted): Move(kind: "learn", item: skill.rawValue, quotedInsights: quoted) // @spec CLI-UI-091
        case .swap(let skills, let quoted): Move(kind: "rebuild", quotedInsights: quoted, skills: skills.map(\.rawValue)) // @spec CLI-UI-122
        case .startJob(let item, _, let who): Move(kind: "startTask", item: item.rawValue, companion: who?.rawValue) // @spec CLI-JOB-003, CLI-JOB-022
        case .queueJob(let item, _, let who): Move(kind: "nextTask", item: item.rawValue, companion: who?.rawValue) // @spec CLI-JOB-021, CLI-JOB-022
        case .join(let result, let quoted): Move(kind: "choosePair", item: result.rawValue, quotedInsights: quoted) // @spec CLI-MATE-007, CLI-MATE-009
        case .openOutpost(let place, let leader, let quoted): Move(kind: "openOutpost", item: place.rawValue, quotedInsights: quoted, companion: leader.rawValue) // @spec CLI-POST-011
        case .leadOutpost(let place, let leader, _, _): Move(kind: "leadOutpost", item: place.rawValue, companion: leader.rawValue) // @spec CLI-POST-012
        case .universe(let laws, let number): Move(kind: "chooseUniverse", laws: laws.map(\.rawValue), number: number) // @spec CLI-UNI-008, CLI-UNI-010
        case .heart(let law, _): Move(kind: "chooseHeart", item: law.rawValue) // @spec CLI-UNI-015
        case .order: Move(kind: "placeOrder") // @spec CLI-NEW-005
        case .nextJob(let on): Move(kind: "setAutoTasks", on: on) // @spec CLI-AUTO-006
        case .swapGoal(let kind): Move(kind: "swapGoal", item: kind.rawValue) // @spec CLI-DAILY-006
        case .openPrize(let at): Move(kind: "openPrize", number: at) // @spec CLI-DAILY-010
        case .collectPass: Move(kind: "collectPass") // @spec CLI-PASS-008
        case .breakthrough(let item, _): Move(kind: "chooseBreakthrough", item: item.rawValue)
        case .orders: Move(kind: "setOrders")
        }
        var preview = preview
        if case .startJob(let item, let pay, _) = tap { preview = .job(item, pay: pay) }
        if case .queueJob(let item, let pay, _) = tap { preview = .job(item, pay: pay, queued: true) }
        if case .join(let result, let quoted) = tap { preview = .pair(result, cost: quoted) }
        if case .openOutpost(let place, let leader, let quoted) = tap { preview = .outpost(place, leader: leader, cost: quoted) }
        if case .leadOutpost(let place, let leader, let instead, let from) = tap { preview = .leader(place, leader: leader, instead: instead, from: from) }
        if case .universe(let laws, let number) = tap { preview = .universe(laws, number: number) }
        if case .heart(_, let star) = tap { preview = .heart(star: star) }
        if case .breakthrough(_, let offered) = tap { preview = .breakthrough(offered) }
        if newer != nil { screen.held = tap; await letAnswer(); screen.held = nil }
        guard origin === store else { return .refused("Machine changed.") }
        let outcome: TapOutcome
        if case .orders(let change) = tap { outcome = (try? await origin.set(change)) ?? .notSaved } else { outcome = await decide(move, checking:preview) }
        if outcome == .saved {
            // @spec CLI-BUY-018
            switch tap {
            case .buy(let item, let levels, _): environment.announce("Bought \(levels) \(rules?.catalog.name(item.rawValue) ?? item.rawValue)")
            case .take(let item, let count, _): environment.announce("Bought \(Words.grouped(screen.panel.brings(item, for: count) ?? count)) \(rules?.catalog.name(item.rawValue) ?? item.rawValue)")
            default: break
            }
            await courier.sync(everything: false)
        }
        await show()
        return outcome
    }
    // @spec CLI-PIC-015, CLI-PIC-016, CLI-PIC-018
    func decide(_ move: Move, checking preview: Store.Preview? = nil) async -> TapOutcome {
        #if DEBUG && os(iOS)
        let update = beforeDecision
        beforeDecision = nil
        do { try await update?() } catch { assertionFailure("Journey update failed") }
        #endif
        let outcome = (try? await store.tap(move,checking:preview)) ?? .refused("The game could not work this out. Nothing was changed.")
        if outcome == .saved, let target = target(move, await store.record.state) { arrived = Arrived(number: (arrived?.number ?? 0) + 1, target: target) }
        return outcome
    }
    /// What a saved decision changed in the picture. Overclock glows instead.
    private func target(_ m: Move, _ s: MachineState) -> Target? {
        switch m.kind {
        case "learn", "rebuild", "chooseBreakthrough", "choosePair", "openOutpost", "leadOutpost", "chooseHeart": return .machine
        case "startResearch": return .lab(max(0, s.running.count - 1))
        case "buy":
            guard let item = m.item.map({ Item($0) }), let book = rules?.catalog else { return nil }
            if let part = [Item.core: PartGroup.compute, .memory: .memory, .supply: .power, .link: .network][item] { return .place(part) }
            if let mark = book.shown(s).firstIndex(where: { $0.item == item.rawValue }) { return .mark(mark) }
            guard let shop = book.goods else { return item == .cooler ? .coolers : PartGroup.allCases.first { $0.items.contains(item) }.map { .section($0) } }
            return shop.upgrades.first { $0.item == item.rawValue }.map { $0.raises == "awaySeconds" ? .coolers : .section(PartGroup(raising: $0.raises, network: book.goods?.parts.contains { $0.item == Item.link.rawValue && s.has($0.from) } == true)) }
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
    func selectSection(_ section: PartGroup) { self.section = section; screen.section = section }
    public func show(_ section: PartGroup) {
        if section != .designs { finishBrowsing() }
        selectSection(section)
        if section == .designs { browseOpen() }
    }
    // @spec CLI-UI-017, CLI-UI-020
    public func buy(_ batch: Batch) {
        self.batch = batch
        guard let rules, var panel = try? Panel(screen.state, rules, screen.status, batch: batch) else { return }
        panel.mark(seen: seenDesigns, insights: seenInsights); panel.waiting = screen.panel.waiting
        screen.batch = batch; screen.panel = panel
    }
    /// The player looks at a page of the Hub. An open choice counts as seen from then on.
    // @spec CLI-HUB-014
    public func opened(_ system: HubSystem) {
        guard system == .breakthroughs, !screen.hub.breakthroughs.open.isEmpty else { return }
        screen.panel.waiting = WaitingKey(screen.hub, seen: true)
        Task { [store] in await store.sawChoice(); await show() }
    }
    /// The card of a companion was shown, so it has been met.
    // @spec CLI-MATE-004
    public func met(_ companion: Item) {
        lastCompanion = companion
        guard screen.hub.companions.new.contains(companion) else { return }
        Task { [store] in await store.met(companion.rawValue); await show() }
    }
    /// The picture of an outpost was shown up to this climb.
    // @spec CLI-POST-019
    public func posted(_ place: Item, _ climbed: Int) { Task { [store] in await store.posted(place.rawValue, climbed); await show() } }
    /// The star was shown with so many completed universes, and the ending has played to its end.
    // @spec CLI-UNI-017, CLI-UNI-027, CLI-UNI-029
    public func lighted(_ done: Int) { Task { [store] in await store.lighted(done); await show() } }
    public func ended() { screen.ending = false; Task { [store] in await store.ended(); await show() } }
    // @spec CLI-UI-029
    public func closeCard() {
        guard let card = screen.card else { return }
        closed = card; screen.card = nil
        Task { try? await store.close(card); if closed == card { closed = nil } }
    }
    // @spec CLI-SYNC-025
    public func enterBackground() async {
        let source = store, endpoint = courier
        leaveDesigns()
        await source.saw(seenDesigns)
        await source.enterBackground()
        #if DEBUG && os(iOS)
        do { try await afterBackground?() } catch { assertionFailure("Could not advance the isolated journey") }
        #endif
        await endpoint.hurry()
        await show()
    }
    /// Syncs because the player asked for it. If the App Store has to be asked first, the screen offers that instead.
    // @spec CLI-SYNC-029
    public func syncNow() async throws {
        #if DEBUG && os(iOS)
        await (environment.transport as? JourneyService)?.manualSync()
        #endif
        do { try await courier.alone { try await $0.syncNow() } } catch { try await display(); if !screen.offers.contains(.retryAppCheck) { throw error } }
        try await display()
    }
    public func enterForeground() async {
        await store.enterForeground()
        await show()
        await ask()
    }
    private(set) var connectivityRevision = 0
    public func connectionChanged() async {
        connectivityRevision += 1
        await courier.sync(everything: true)
    }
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

    // MARK: Old saves
    private var restorePreview: Courier.Preview?
    var restoreStage: String? { restorePreview?.stage }
    public private(set) var archivesUnavailable = false

    // @spec CLI-REV-010, CLI-REV-027, CLI-REV-036
    func deviceCopies() async throws -> (items:[RecoverableSave], ready:Bool) {
        let origin = store
        let items = try await origin.asides().map {
            RecoverableSave(id:$0.id, deviceName:$0.deviceName, operations:$0.state.operations,
                            cycles:$0.state.cycles, expires:nil, onThisDevice:true)
        }
        let ready = try await origin.canBringBack()
        guard origin === store else { throw NotNow.gone }
        return (items,ready)
    }

    // @spec CLI-REV-028, CLI-REV-029, CLI-REV-030, CLI-REV-031
    func cloudCopies() async throws -> (items:[RecoverableSave], issue:String?) {
        let origin = store, endpoint = courier
        guard let id = device.selected else { throw NotNow.gone }
        archivesUnavailable = true
        guard environment.connection() != .none else { return ([],"No connection. Use Wi-Fi or mobile data.") }
        if environment.connection() == .mobile && wifiOnly { return ([],"Wi-Fi only is on in your profile.") }
        guard try vault.session(id) != nil else { return ([],"Sign in to see them") }
        let cloud = try await endpoint.alone { try await $0.archiveListing() }
        guard origin === store, !Task.isCancelled else { throw NotNow.gone }
        archivesUnavailable = !cloud.complete
        let entries = cloud.items.map {
            RecoverableSave(id:$0.archiveId, deviceName:$0.branch.deviceName, operations:$0.branch.state.operations,
                            cycles:$0.branch.state.cycles, expires:instant($0.expiresAt), onThisDevice:false)
        }
        return (entries,cloud.complete ? nil : "Can’t reach the cloud. Check your connection.")
    }

    public func recoverableSaves() async throws -> [RecoverableSave] {
        let origin = store
        let local = try await deviceCopies()
        let remote = try await cloudCopies()
        guard origin === store else { throw NotNow.gone }
        return local.items + remote.items
    }
    // @spec CLI-REV-010, CLI-REV-012
    public func restore(_ id: String, confirmed: Bool) async throws -> Guarded {
        if !confirmed { restorePreview = nil }
        if id.hasPrefix("local-") {
            let origin = store
            guard try await origin.canBringBack(), origin === store else { throw NotNow.gone }
            guard confirmed else { return .needsConfirmation(losing: "Restore this device copy? Your current progress stays on this device as a recovery copy.") }
            guard try await courier.alone({ try await $0.store.bringBack(id) }) else { throw NotNow.gone }
            await courier.sync(everything: true)
        } else if !confirmed {
            let original = store
            let preview = try await courier.alone { try await $0.prepare(id) }
            guard store === original else { throw NotNow.gone }
            restorePreview = preview
            return .needsConfirmation(losing: preview.summary)
        } else {
            guard let preview = restorePreview, preview.id == id else { throw NotNow.gone }
            restorePreview = nil
            try await courier.alone { try await $0.restore(preview) }
        }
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
    #if DEBUG && os(iOS)
    @ObservationIgnored var afterBackground: (@MainActor () async throws -> Void)?
    @ObservationIgnored var beforeDecision: (@MainActor () async throws -> Void)?
    @ObservationIgnored var beforePurchase: (@MainActor () async -> Void)?
    @ObservationIgnored var beforeSwitch: (@MainActor () async throws -> Void)?
    #endif
    // @spec CLI-NAV-020
    public func open(save: String) async throws {
        guard save != device.selected, try savesOnDevice().contains(save) else { throw NotNow.gone }
        let next = try Store(url: Self.url(save, environment), environment: environment)
        guard await next.record.saveId == save else { throw NotNow.gone }
        let original = store
        await store.enterBackground(); await courier.handOver()
        guard original === store else { throw NotNow.gone }
        do {
            #if DEBUG && os(iOS)
            try await beforeSwitch?()
            #endif
            try await use(next, save)
        }
        catch {
            if original === store { await original.enterForeground() }
            throw error
        }
    }
    private func use(_ next: Store, _ id: String) async throws {
        await next.launch()
        let r = await next.record
        // Opening a guest's save again continues it. Its lost sign-in is replaced as on a new phone.
        if r.signedOut, !r.linked { try await next.change { $0.signedOut = false } }
        // Read the new projection and durably select it before detaching the current session.
        _ = try await next.look(.one)
        let previous = device.selected
        device.selected = id
        do { try keepDevice() } catch { device.selected = previous; throw error }
        courier.life.end()
        store = next; latest = 0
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
        try profiles?.remove(id, entire: false)
        try vault.leave(id)
        let next = newId(), new = try await Self.fresh(Self.url(next, environment), next, nil, environment, offset: r.offset)
        try await use(new, next)
        for f in try FileManager.default.contentsOfDirectory(at: Self.folder(environment), includingPropertiesForKeys: nil) where f.lastPathComponent.hasPrefix(id) { try FileManager.default.removeItem(at: f) }
        return .done
    }
    // @spec CLI-ACCT-004, CLI-ACCT-006, CLI-DEL-015
    public func deleteAccount(confirmed: Bool) async throws -> Guarded {
        guard confirmed else { return .needsConfirmation(losing: "Your account, cloud save and list of devices are deleted for good. The save on this device stays until you erase it.") }
        defer { Task { await self.show() } }
        try await courier.alone { try await $0.deleteAccount() }
        try await display()
        return .done
    }
}

extension Game {
    /// Nil if there was nothing left to buy after the taps before this one.
    // @spec CLI-BUY-017, CLI-BUY-018, CLI-BUY-026
    func purchase(_ u: Upgrade) async -> TapOutcome? {
        buying += 1
        let origin = store
        let result = await buy(u, origin)
        buying -= 1
        // Drawing the screen for a tap that another one already follows would only keep that one waiting.
        if origin === store, buying == 0 { await show() }
        return result
    }
    private func buy(_ u: Upgrade, _ origin: Store) async -> TapOutcome? {
        await letAnswer()
        guard origin === store, damaged == nil else { return .refused("Machine changed.") }
        #if DEBUG && os(iOS)
        await beforePurchase?()
        #endif
        let result: TapOutcome?
        do { result = try await origin.purchase(u,screen.batch) } catch { result = .notSaved }
        guard origin === store else { return result }
        if result == .saved {
            let state = await origin.record.state
            guard origin === store else { return result }
            if let target = target(Move(kind: "buy", item: u.item.rawValue), state) {
                arrived = Arrived(number: (arrived?.number ?? 0) + 1, target: target)
            }
            environment.announce("Bought \(u.count.map(Words.grouped) ?? String(u.levels)) \(u.name). \(u.rateAfter.exact) Operations per second.")
            await courier.sync(everything:false)
        }
        return result
    }
}

extension Game {
    struct MachineLabel: Identifiable {
        let id: String, number: Int, stage: String, last: Date
    }
    // @spec CLI-SET-005, CLI-OWN-009, CLI-DEL-016
    func machineLabels() async throws -> [MachineLabel] {
        guard let profiles else { throw NotNow.gone }
        var labels: [MachineLabel] = []
        for id in try savesOnDevice() {
            let deviceStore = id == screen.saveId ? store : try Store(url:Self.url(id,environment),environment:environment)
            let r = await deviceStore.record
            let number: Int
            if let existing = try profiles.closedNumber(id) {
                number = existing
            } else if r.closed {
                try profiles.remove(id,entire:true)
                guard let retained = try profiles.closedNumber(id) else { continue }
                number = retained
            } else { number = try profiles.open(id,verified:r.profileId).number }
            labels.append(.init(id:id,number:number,stage:Words.name(MachineStage(of:r.state).rawValue),last:r.mark))
        }
        return labels.sorted { $0.number < $1.number }
    }
}

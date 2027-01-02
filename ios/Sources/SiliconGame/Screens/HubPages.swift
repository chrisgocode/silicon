#if os(iOS)
import SwiftUI

extension HubSystem {
    var color: Color { switch self { case .jobs: .sea; case .challenge: .gold; case .breakthroughs: .violet; case .automation: .sky; case .companions: .ember; case .outposts: .pink; case .universes: .lime; case .daily: .sea; case .season: .violet } }
}
/// The page of tiles, or the page of one system.
// @spec CLI-HUB-001, CLI-HUB-010, CLI-HUB-012
struct HubRoom: View {
    let game: Game
    @Binding var system: HubSystem?
    let stages: () -> Void, openSkill: (Item) -> Void
    @State private var problem: String?
    /// What the rewards of the season paid, for a moment.
    @State private var collected: String?
    /// The place whose leader is being chosen on the page Outposts.
    @State private var asking: Item?
    /// The list of what earns XP on the page Season.
    @State private var ways = false
    /// The page of the ranking that is open. Opening the Hub again shows the tiles.
    @State private var ranking: RankingPage?
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    var hub: Hub { game.screen.hub }
    var body: some View {
        Group {
            if let system {
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Button { if asking != nil { asking = nil } else { self.system = nil } } label: { Sprite("arrow", 21).scaleEffect(x: -1).frame(width: 44, height: 44).contentShape(Rectangle()) }
                            .accessibilityLabel(asking == nil ? "Back to the Hub" : "Back to the map").accessibilityIdentifier("hub.back")
                        // @spec CLI-PASS-003
                        if [.daily, .season].contains(system), hub.season.closed == nil, hub.daily.closed == nil, hub.tiles.contains(where: { $0.system == .season && !$0.closed }) { SeasonKeys(hub: hub, system: $system) }
                        else { Text(system.name).font(.pixel(28)).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader) }
                        Spacer(minLength: 0)
                        // @spec CLI-UNI-022
                        if system == .jobs, let stamps = hub.jobs.stamps { StampCard(stamps: stamps).padding(.trailing, 8) }
                        if system == .universes, hub.universes.closed == nil { Text(hub.universes.title).font(.pixel(21)).foregroundStyle(Color.faint).lineLimit(1).padding(.trailing, 8).accessibilityIdentifier("universes.title") }
                        // @spec CLI-DAILY-011
                        if system == .daily, hub.daily.closed == nil {
                            VStack(alignment: .trailing, spacing: 0) { Text("New goals in \(span(hub.daily.day))"); Text("New week in \(span(hub.daily.week))") }.font(.pixel(17)).foregroundStyle(Color.faint).multilineTextAlignment(.trailing).lineLimit(size.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.4).padding(.trailing, 8)
                                .accessibilityElement(children: .ignore).accessibilityLabel("New goals in \(Words.span(hub.daily.day)). New week in \(Words.span(hub.daily.week)).").accessibilityIdentifier("daily.left")
                        }
                        // @spec CLI-PASS-005
                        if system == .season, hub.season.closed == nil {
                            Text(hub.season.days).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.5).padding(.trailing, 8).accessibilityHidden(true)
                        }
                    }.padding(.horizontal, 4)
                    if system == .season, hub.season.closed == nil { SeasonRoom(page: hub.season, ways: $ways) { await collect() } }
                    else if system == .daily, hub.daily.closed == nil { DailyRoom(page: hub.daily) { await tap($0) } }
                    else if system == .outposts {
                        OutpostsView(page: hub.outposts, shown: game.screen.posted, saw: game.posted, asking: $asking) { await tap($0) }
                    } else if system == .universes {
                        UniversesView(page: hub.universes, lighted: game.screen.lighted, saw: game.lighted) { await tap($0) }
                    } else { GeometryReader { area in ScrollView { page(system, low: area.size.height < 560).page() }.scrollBounceBehavior(.basedOnSize) } }
                }
                .id(system).accessibilityElement(children: .contain).accessibilityIdentifier("hub.page." + system.rawValue)
                .onAppear { game.opened(system) }
                .onChange(of: hub.breakthroughs.open.isEmpty) { game.opened(system) }
            } else if ranking != nil { RankingRoom(game: game, page: $ranking) } else { tiles }
        }.feedback(problem, id: "offer.changed") { problem = nil }
        .feedback(collected, id: "season.collected") { collected = nil }
        .onChange(of: system) { problem = nil; collected = nil; asking = nil; ranking = nil; ways = false }
        .task { await game.lookAtRanking(after: 300, quietly: true) } // @spec CLI-RANK-002
    }
    @ViewBuilder private func page(_ system: HubSystem, low: Bool) -> some View {
        switch system {
        case .jobs: JobsView(page: hub.jobs, low: low) { await tap($0) }
        case .challenge: ChallengeView(page: hub.challenge, name: { item in rows.first { $0.item == item }?.name ?? Words.name(item.rawValue) }) { self.system = .breakthroughs }
        case .breakthroughs: BreakthroughsView(page: hub.breakthroughs) { await tap($0) }
        case .automation: AutomationView(page: hub.automation, openSkill: openSkill) { await tap($0) }
        case .companions: CompanionsView(page: hub.companions, low: low, last: game.lastCompanion, met: game.met) { await tap($0) }
        case .daily: Closed(text: hub.daily.closed ?? "")
        case .season: Closed(text: hub.season.closed ?? "")
        case .outposts, .universes: EmptyView()
        }
    }
    private var rows: [BreakthroughRow] { hub.breakthroughs.open + hub.breakthroughs.chosen + hub.breakthroughs.others }
    // @spec CLI-JOB-005, CLI-JOB-014, CLI-AUTO-007
    @discardableResult private func tap(_ t: Tap) async -> Bool {
        let outcome = await game.tap(t)
        switch outcome {
        case .saved: problem = nil; Knock.key()
        case .priceChanged: problem = "The offer changed"
        case .refused(let why): problem = why
        case .notSaved: problem = Brief.notSaved
        }
        return outcome == .saved
    }

    // @spec CLI-PASS-008
    private func collect() async -> Bool {
        let text = game.screen.state.networks?.pass.map(SeasonPage.collected)
        collected = nil
        guard await tap(.collectPass) else { return false }
        collected = text; return true
    }

    // MARK: Tiles

    // @spec CLI-HUB-002, CLI-HUB-009, CLI-HUB-012
    private var tiles: some View {
        GeometryReader { area in
            ScrollView {
                VStack(spacing: 8) {
                    if let goal = hub.goal { card(goal) }
                    if size.isAccessibilitySize { ForEach(hub.tiles.filter { ![.daily, .season].contains($0.system) }, id: \.system) { tile($0) }; places; ForEach(hub.tiles.filter { [.daily, .season].contains($0.system) }, id: \.system) { tile($0) } } else {
                        let six = hub.tiles.filter { ![.universes, .daily, .season].contains($0.system) }, short = area.size.height < 700 && six.count < hub.tiles.count || area.size.height < 620
                        ForEach(Array(stride(from: 0, to: six.count, by: 2)), id: \.self) { i in
                            HStack(spacing: 8) { ForEach(six[i..<min(i + 2, six.count)], id: \.system) { tile($0, low: short) } }
                        }
                        let last = hub.tiles.first { $0.system == .universes }
                        HStack(spacing: 8) { if let last { wide(last, short: short) }; places(short: short) }
                        // @spec CLI-DAILY-002, CLI-DAILY-003, CLI-PASS-001, CLI-PASS-002
                        ForEach(hub.tiles.filter { [.daily, .season].contains($0.system) }, id: \.system) { wide($0, short: short) }
                    }
                }.padding(8).frame(maxWidth: 580).frame(maxWidth: .infinity, minHeight: area.size.height)
            }.scrollBounceBehavior(.basedOnSize)
        }
    }
    // @spec CLI-HUB-011
    private func card(_ goal: HubGoal) -> some View {
        Button(action: stages) {
            VStack(alignment: .leading, spacing: 6) {
                Ends {
                    Text(goal.threshold != nil ? "Next at " + goal.name : goal.brings.isEmpty ? "" : goal.name).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6)
                } end: {
                    HStack(spacing: 4) { Text("Stages"); Sprite("arrow", 16) }.font(.pixel(19)).foregroundStyle(Color.faint)
                }
                // After the last stage the one sentence takes the large line.
                if let text = !goal.brings.isEmpty ? goal.brings : goal.threshold == nil ? goal.name : nil { Text(text).font(.pixel(27)).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6) }
                HStack(spacing: 3) {
                    let next = goal.marks.firstIndex(of: false)
                    ForEach(goal.marks.indices, id: \.self) { i in Rectangle().fill(goal.marks[i] ? Color.sky : i == next ? .gold : Color.dim).frame(height: 8) }
                }
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.deck).border(Color.sky, width: 2).contentShape(Rectangle())
        }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(goal.spoken).accessibilityHint("Shows every stage").accessibilityIdentifier("hub.goal")
    }
    /// The last row is lower than the others, with the symbol beside two lines.
    // @spec CLI-HUB-002, CLI-HUB-008
    private func wide(_ t: HubTile, short: Bool) -> some View {
        let hue = color(t)
        return Button { system = t.system } label: {
            low(Art.system(t.system), t.closed ? .dull : hue, t.name, t.line, closed: t.closed, short: short, goals: t.closed ? [] : t.goals, more: t.more, room: t.ready)
                .background(t.closed ? Color.closed : .raised).border(t.closed ? Color.dim : .edge, width: 2)
                .overlay(alignment: .top) { if !t.closed { hue.frame(height: 4) } }
                .overlay(alignment: .bottomLeading) { if t.system == .season, let share = t.share { GeometryReader { a in hue.frame(width: a.size.width * share, height: 4).frame(maxHeight: .infinity, alignment: .bottom) } } }
                .overlay(alignment: .topTrailing) { if t.ready { Text("READY").tag().padding(.top, 4) } }.contentShape(Rectangle())
        }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(t.spoken).accessibilityIdentifier("hub.tile." + t.system.rawValue)
    }
    /// The season wears its own colors.
    private func color(_ t: HubTile) -> Color { t.look?.text ?? t.system.color }
    // @spec CLI-RANK-001
    private var places: some View { places(short: false) }
    private func places(short: Bool) -> some View {
        Button { ranking = .all } label: {
            low("trophy", .gold, "Ranking", game.ranking.line, closed: false, short: short).background(Color.raised).border(Color.edge, width: 2)
                .overlay(alignment: .top) { Color.gold.frame(height: 4) }.contentShape(Rectangle())
        }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel("Ranking. " + game.ranking.spoken).accessibilityIdentifier("hub.ranking")
    }
    private func low(_ art: String, _ hue: Color, _ name: String, _ line: String, closed: Bool, short: Bool, goals: [Bool] = [], more: String = "", room: Bool = false) -> some View {
        HStack(spacing: 8) {
            Sprite(art, 26, tint: hue)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.pixel(24)).foregroundStyle(closed ? Color.faint : .ink)
                HStack(spacing: 4) { if closed { Sprite("lock", 16, tint: .faint) }; Text(line).font(.pixel(19)).foregroundStyle(Color.faint) }
            }.lineLimit(size.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.5)
            Spacer(minLength: 0)
            if !more.isEmpty { Text(more).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, room ? 52 : 4) }
            if !goals.isEmpty { HStack(spacing: 5) { ForEach(goals.indices, id: \.self) { i in (goals[i] ? hue : Color.closed).frame(width: 22, height: 22).border(goals[i] ? hue : .edge, width: 2) } }.padding(.trailing, room ? 52 : 4) }
        }.padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: short ? 56 : 64)
    }
    // @spec CLI-HUB-003, CLI-HUB-005, CLI-HUB-006, CLI-HUB-008, CLI-HUB-009
    /// Where the height is short, the symbol stands beside the name.
    private func tile(_ t: HubTile, low: Bool = false) -> some View {
        let hue = color(t), title = low ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 6))
        return Button { system = t.system } label: {
            VStack(spacing: low ? 4 : 6) {
                title {
                    if t.faces.isEmpty, t.places.isEmpty { Sprite(Art.system(t.system), low ? 26 : 34, tint: t.closed ? Color.dull : hue) }
                    Text(t.name).font(.pixel(low ? 21 : 24)).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(t.closed ? Color.faint : .ink)
                }
                // @spec CLI-HUB-007
                if !t.faces.isEmpty {
                    // Nine of them stand like on their page, five above four, and the outline of the next one last.
                    let side: CGFloat = low ? 18 : 24
                    VStack(spacing: 3) {
                        ForEach(Array(stride(from: 0, to: t.faces.count + (t.next == nil ? 0 : 1), by: 5)), id: \.self) { from in
                            HStack(spacing: 6) {
                                ForEach(t.faces.dropFirst(from).prefix(5), id: \.self) { Sprite(Art.face($0, small: low), side) }
                                if let next = t.next, t.faces.count - from < 5 { Sprite(Art.face(next, line: true), 24).opacity(0.6) }
                            }
                        }
                    }
                }
                if !t.places.isEmpty {
                    HStack(spacing: size.isAccessibilitySize ? 2 : 6) {
                        ForEach(t.places, id: \.self) { p in let there = t.opened.contains(p); Sprite(Art.place(p), low ? 21 : 26).saturation(there ? 1 : 0).opacity(there ? 1 : 0.35) }
                    }
                }
                HStack(spacing: 4) {
                    if t.closed { Sprite("lock", 16, tint: .faint) }
                    Text(t.line).font(.pixel(19)).lineLimit(size.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.5).foregroundStyle(Color.faint)
                }
                if !t.more.isEmpty { Text(t.more).font(.pixel(19)).foregroundStyle(Color.faint) }
                // Its place stays, so a tile looks the same with a job and without.
                if t.system != .companions, t.system != .universes, t.places.isEmpty { Meter(share: t.share ?? 0, color: hue).frame(maxWidth: 150).opacity(t.share == nil ? 0 : 1) }
            }.padding(low ? 6 : 10).frame(maxWidth: .infinity, minHeight: low ? 82 : 118, maxHeight: size.isAccessibilitySize ? nil : .infinity)
                .background(t.closed ? Color.closed : .raised).border(t.closed ? Color.dim : .edge, width: 2)
                .overlay(alignment: .top) { if !t.closed { hue.frame(height: 4) } }
                .overlay(alignment: .topTrailing) { if t.ready { Text("READY").tag().padding(.top, low ? 4 : 9).padding(.trailing, low ? 0 : 6) } }
                .contentShape(Rectangle())
        }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(t.spoken).accessibilityIdentifier("hub.tile." + t.system.rawValue)
    }
}
/// What a system will do and what opens it.
// @spec CLI-HUB-010
private struct Closed: View {
    let text: String
    var body: some View {
        VStack(spacing: 12) { Sprite("lock", 43); Text(text).multilineTextAlignment(.center) }.padding(.vertical, 12).frame(maxWidth: .infinity).card()
            .accessibilityElement(children: .combine).accessibilityIdentifier("hub.closed")
    }
}
/// A row of a page with its symbol, two lines and what stands at the end.
private struct Line<End: View>: View {
    let art: String, hue: Color, name: String, about: String
    @ViewBuilder let end: End
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    var body: some View {
        (size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
            HStack(spacing: 8) {
                Sprite(art, 26, tint: hue).frame(width: size.isAccessibilitySize ? nil : 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.pixel(24)).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6)
                    if !about.isEmpty { Text(about).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(size.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.7) }
                }
                if !size.isAccessibilitySize { Spacer(minLength: 0) }
            }
            end
        }
    }
}

// MARK: Jobs

// @spec CLI-JOB-001, CLI-JOB-002, CLI-JOB-003, CLI-JOB-004, CLI-JOB-007, CLI-JOB-009, CLI-JOB-018
private struct JobsView: View {
    let page: JobsPage, low: Bool, tap: (Tap) async -> Bool
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @State private var fresh = FreshKeys(since: -.infinity)
    @State private var touched: (at: Double, offer: JobOffer)?
    @State private var starting = false
    @State private var started = 0
    /// Whose face of an offer was touched, and whom the player chose for it instead.
    @State private var asking: JobOffer?
    @State private var picked: [Item: Item] = [:]
    /// The jobs of companions get a lower row of their own once the slots fill the first one.
    private var main: [JobSlot] { apart ? page.slots.filter { !$0.own } : page.slots }
    private var apart: Bool { page.slots.count > 3 && !size.isAccessibilitySize }
    private static var now: Double { ProcessInfo.processInfo.systemUptime }
    var body: some View {
        if let closed = page.closed { Closed(text: closed) } else {
            VStack(spacing: 8) {
                (size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
                    ForEach(main.indices, id: \.self) { slot(main[$0], $0) }
                }.burst(started, .sea)
                if apart { HStack(spacing: 8) { ForEach(page.slots.filter(\.own), id: \.item) { own($0) } } }
                ForEach(page.offers.indices, id: \.self) { offer(page.offers[$0].with(picked[page.offers[$0].item])) }
                kinds
            }.onChange(of: page.offers.map(\.item)) { fresh.since = Self.now }
                .window(Binding(get: { asking != nil }, set: { if !$0 { asking = nil } })) { if let o = asking { choice(o) } }
        }
    }
    /// Every companion that could take the job.
    // @spec CLI-NEW-008
    private func choice(_ o: JobOffer) -> some View {
        Framed(escape: { asking = nil }) {
            VStack(spacing: 10) {
                Text("Who takes \(o.name)?").font(.pixel(26)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8), count: size.isAccessibilitySize ? 1 : 3), spacing: 8) {
                    ForEach(o.others, id: \.training.face.item) { one in
                        let mine = one.training.face.item == (picked[o.item] ?? o.training?.face.item)
                        Button { picked[o.item] = one.training.face.item; asking = nil } label: {
                            VStack(spacing: 3) {
                                Sprite(Art.face(one.training.face.item), 40)
                                Text(one.training.face.name).font(.pixel(20))
                                Text(one.training.level.map { "to level \($0)" } ?? " ").font(.pixel(17)).foregroundStyle(Color.sea)
                            }.lineLimit(1).minimumScaleFactor(0.6).padding(6).frame(maxWidth: .infinity).background(mine ? Color.raised : .deck).border(mine ? Color.ink : .edge, width: 2).contentShape(Rectangle())
                        }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(mine ? [.isButton, .isSelected] : .isButton).accessibilityLabel(one.training.text).accessibilityIdentifier("job.face." + one.training.face.item.rawValue)
                    }
                }
            }
        } keys: { Button("Close") { asking = nil }.buttonStyle(ArcadeKey(color: .sky, wide: true)).accessibilityIdentifier("back") }
    }
    /// The job of a companion beside the slots, in one line.
    // @spec CLI-NEW-010
    private func own(_ s: JobSlot) -> some View {
        HStack(spacing: 6) {
            if let who = s.trains { Sprite(Art.face(who.item), 24) }
            VStack(alignment: .leading, spacing: 2) {
                Ends { Text(s.name ?? "") } end: { Text(span(s.seconds ?? 0)).foregroundStyle(Color.faint) }.font(.pixel(18)).lineLimit(1).minimumScaleFactor(0.6)
                Meter(share: s.share, color: .sea)
            }
        }.padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, minHeight: 40).background(Color.deck).border(Color.edge, width: 2)
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(s.spoken).accessibilityIdentifier("job.running." + (s.item?.rawValue ?? ""))
    }
    @ViewBuilder private func slot(_ s: JobSlot, _ i: Int) -> some View {
        let height: CGFloat = low && apart ? 84 : 104
        if let item = s.item, let name = s.name {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) { if let who = s.trains { Sprite(Art.face(who.item), 24) } else { Sprite(Art.work(item.rawValue), 21, tint: .sea) }; if let also = s.also { Sprite(Art.face(also.item), 24) }; Text(name).lineLimit(1).minimumScaleFactor(0.6) }
                Text(fineSpan(s.seconds ?? 0)).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.6)
                Text("+" + (s.pays ?? "").replacing(" of ", with: " ")).font(.pixel(19)).lineLimit(1).minimumScaleFactor(0.6)
                Meter(share: s.share, color: .sea)
            }.padding(8).frame(maxWidth: .infinity, minHeight: height, alignment: .leading).background(Color.deck).border(Color.sea, width: 2)
                .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(s.spoken).accessibilityIdentifier("job.running." + item.rawValue)
        } else {
            Text("Free").foregroundStyle(Color.faint).padding(8).frame(maxWidth: .infinity, minHeight: height)
                .overlay { Rectangle().strokeBorder(Color.edge, style: .init(lineWidth: 2, dash: [6, 4])) }
                .accessibilityLabel(s.spoken).accessibilityIdentifier("job.slot.\(i + 1)")
        }
    }
    private func offer(_ o: JobOffer) -> some View {
        let cycles = o.pays.hasSuffix(" Cycles")
        return JobLine(offer: o, face: o.others.count < 2 ? nil : { asking = o }) {
            HStack(spacing: 8) {
                VStack(alignment: size.isAccessibilitySize ? .leading : .trailing, spacing: 1) {
                    HStack(spacing: 4) {
                        Text("+" + (cycles ? String(o.pays.dropLast(7)) : o.pays.replacing(" of lab time", with: ""))).lineLimit(1).minimumScaleFactor(0.7)
                        if cycles { Sprite("coin", 16) }
                    }
                    // A length of time and what it is for don't fit on one line beside the key.
                    if !cycles { Text("lab time").foregroundStyle(Color.faint) }
                    if let n = o.insights { HStack(spacing: 4) { Text("+\(n)").foregroundStyle(Color.violet); Sprite("gem", 16) } }
                }.font(.pixel(20)).frame(maxWidth: size.isAccessibilitySize ? .infinity : 138, alignment: size.isAccessibilitySize ? .leading : .trailing)
                    .accessibilityHidden(true)
                // The word on the key never breaks. What the job pays gives way first.
                // @spec CLI-JOB-021
                let next = o.busy && o.training != nil && !o.next, off = o.next || o.busy && !next
                Button { start(o) } label: { Text(o.next ? "Up next" : next ? "Do next" : o.busy ? "Busy" : "Start").lineLimit(1).fixedSize() }
                    .buttonStyle(ArcadeKey(color: .sea, filled: !next) { press(o, $0) })
                    .disabled(off).accessibilityLabel((o.next ? "Up next. " : next ? "Do next: " : o.busy ? "Busy. " : "Start ") + o.spoken).accessibilityIdentifier("job.start." + o.item.rawValue)
            }
        }.padding(8).frame(maxWidth: .infinity, minHeight: o.training == nil ? 80 : 94, maxHeight: size.isAccessibilitySize ? nil : o.training == nil ? 80 : 94).background(Color.raised).border(o.next ? Color.sea : .edge, width: 2)
            .accessibilityElement(children: .contain)
    }
    /// A press ends with its touch. A quick tap is told only after it acted, and what is left of it must not count for the next one.
    private func press(_ o: JobOffer, _ down: Bool) {
        if down { touched = (Self.now, o); return }
        let ended = touched?.at
        Task { if touched?.at == ended { touched = nil } }
    }
    private func start(_ now: JobOffer) {
        // A quick tap acts before its touch is told, and then the offer on screen is the one that was meant.
        let touch = touched ?? (Self.now, now)
        touched = nil
        guard !starting, fresh.accepts(touch: touch.at) else { return }
        starting = true
        Task {
            let o = touch.offer, who = o.training?.face.item
            if await tap(o.busy ? .queueJob(o.item, pay: o.pay, trains: who) : .startJob(o.item, pay: o.pay, trains: who)) { fresh.since = Self.now; started += 1 }
            starting = false
        }
    }
    private var kinds: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 4), count: size.isAccessibilitySize ? 5 : max(1, page.kinds.count)), spacing: 6) {
            ForEach(page.kinds, id: \.item) { k in
                Sprite(Art.work(k.item.rawValue), 21, tint: k.done > 0 ? .sea : Color.dull).frame(maxWidth: .infinity, minHeight: 30)
                    .overlay(alignment: .bottomTrailing) { if k.done > 0 { Sprite("check", 16) } }
                    .accessibilityElement().accessibilityLabel(k.spoken).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("job.kind." + k.item.rawValue)
            }
        }
    }
}

/// As many marks as jobs belong to one round.
// @spec CLI-NEW-007
private struct StampCard: View {
    let stamps: Stamps
    var body: some View {
        HStack(spacing: 5) {
            if stamps.next { Text("Next job pays double").font(.pixel(19)).foregroundStyle(Color.gold).lineLimit(1).minimumScaleFactor(0.6) }
            ForEach(0..<stamps.of, id: \.self) { i in Rectangle().fill(i < stamps.filled ? Color.gold : .shade).frame(width: 12, height: 12).border(i == stamps.of - 1 ? Color.gold : .dull, width: 2) }
        }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(stamps.spoken).accessibilityIdentifier("jobs.stamps")
    }
}
/// What an offer is, how long it takes and whom it trains.
// @spec CLI-JOB-020
private struct JobLine<End: View>: View {
    let offer: JobOffer
    /// Lets the player choose another companion.
    var face: (() -> Void)? = nil
    @ViewBuilder let end: End
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    var body: some View {
        if let t = offer.training {
            (size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))) {
                portrait(t).overlay(alignment: .bottom) {
                    // Below the face, in the room that the row already has.
                    // @spec CLI-JOB-024
                    if let there = offer.pushes { HStack(spacing: 1) { Sprite("fast", 14, tint: .sea); Sprite(Art.place(there.item, small: true), 14) }.fixedSize().offset(y: 18) }
                }.offset(y: offer.pushes == nil ? 0 : -8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(offer.name).font(.pixel(24)).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6)
                    Text(span(offer.seconds) + " at most").font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7)
                    Text(t.text + (offer.also.map { t.level == nil ? " and \($0.name)" : ", also \($0.name)" } ?? "")).font(.pixel(18)).foregroundStyle(t.level == nil ? Color.faint : .sea).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Color.shade; Color.sea.frame(width: g.size.width * t.after); Color.dull.frame(width: g.size.width * t.before)
                        }
                    }.frame(height: 6)
                }.frame(maxWidth: .infinity, alignment: .leading)
                end
            }
        } else { Line(art: Art.work(offer.item.rawValue), hue: .sea, name: offer.name, about: span(offer.seconds) + " at most") { end } }
    }
    // @spec CLI-NEW-008
    @ViewBuilder private func portrait(_ t: Training) -> some View {
        if let face { Button(action: face) { Sprite(Art.face(t.face.item), 36).frame(width: 44, height: 44).background(Color.deck).border(Color.sea, width: 2) }.buttonStyle(Quiet()).accessibilityLabel("\(t.face.name) takes \(offer.name). Choose somebody else").accessibilityIdentifier("job.pick." + offer.item.rawValue) }
        else { Sprite(Art.face(t.face.item), 40) }
    }
}

// MARK: Challenge

// @spec CLI-JOB-010, CLI-JOB-011
private struct ChallengeView: View {
    let page: ChallengePage, name: (Item) -> String, show: () -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    var body: some View {
        if let closed = page.closed { Closed(text: closed) } else {
            VStack(spacing: 8) {
                VStack(spacing: 10) {
                    Sprite("peak", 86, tint: .gold)
                    Text(page.name).font(.pixel(28)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                    Meter(share: page.share).padding(.top, 2)
                    HStack {
                        Text("\(Int(page.share * 100))%"); Spacer(minLength: 8)
                        Text(page.done ? page.opens ?? "Done" : page.seconds.map { "About " + Brief.wait($0) } ?? "")
                    }.font(.pixel(21)).foregroundStyle(Color.faint)
                }.card(.gold).accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel("\(page.name). " + (page.done ? "Done." + (page.opens.map { " The next one \($0.lowercased())." } ?? "") : "\(Int(page.share * 100))% done." + (page.seconds.map { " About \(Words.span($0)) left." } ?? ""))).accessibilityIdentifier("challenge")
                if !page.done { ForEach(page.faster, id: \.self) { line in
                    HStack(spacing: 8) { Sprite(line.hasPrefix("Overclock") ? "bolt" : "stack", 21, tint: line.hasPrefix("Overclock") ? .gold : .sea); Text(line).font(.pixel(21)) }.card().accessibilityElement(children: .combine)
                } }
                if !page.leads.isEmpty {
                    Text(page.done ? "It led to" : "Then choose one").font(.pixel(19)).foregroundStyle(Color.faint).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                    (size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
                        ForEach(page.leads, id: \.self) { item in
                            Button(action: show) {
                                VStack(spacing: 6) { Sprite(Art.work(item.rawValue), 26, tint: .violet); Text(name(item)).font(.pixel(19)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                                    .padding(8).frame(maxWidth: .infinity, minHeight: 84, maxHeight: size.isAccessibilitySize ? nil : .infinity).background(Color.deck).border(Color.edge, width: 2).contentShape(Rectangle())
                            }.accessibilityLabel(name(item)).accessibilityHint("Shows what it does").accessibilityIdentifier("challenge.leads." + item.rawValue)
                        }
                    }.fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: Breakthroughs

// @spec CLI-JOB-012, CLI-JOB-013, CLI-JOB-014, CLI-JOB-015
private struct BreakthroughsView: View {
    let page: BreakthroughsPage, tap: (Tap) async -> Bool
    @State private var asked: (row: BreakthroughRow, offered: [Item])?
    var body: some View {
        VStack(spacing: 8) {
            if let closed = page.closed { Closed(text: closed) }
            if !page.open.isEmpty { Text("Choose one. It stays for good.").font(.pixel(19)).foregroundStyle(Color.faint).frame(maxWidth: .infinity, alignment: .leading) }
            ForEach(page.open, id: \.item) { row in
                VStack(alignment: .leading, spacing: 5) {
                    Line(art: Art.work(row.item.rawValue), hue: .violet, name: row.name, about: row.about) {
                        Button("Choose") { asked = (row, page.open.map(\.item)) }.buttonStyle(ArcadeKey(color: .violet)).accessibilityLabel("Choose " + row.spoken).accessibilityIdentifier("breakthrough.choose." + row.item.rawValue)
                    }
                    ForEach(row.changes, id: \.value) { ChangeRow(change: $0) }
                }.card().accessibilityElement(children: .contain)
            }
            ForEach(page.chosen, id: \.item) { row in
                Line(art: Art.work(row.item.rawValue), hue: .violet, name: row.name, about: row.about) { Sprite("check", 32) }.card(.violet)
                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel("Chosen. " + row.spoken).accessibilityIdentifier("breakthrough.chosen." + row.item.rawValue)
            }
            if page.open.isEmpty {
                ForEach(page.others, id: \.item) { row in
                    VStack(alignment: .leading, spacing: 3) {
                        Line(art: Art.work(row.item.rawValue), hue: .faint, name: row.name, about: row.about) { EmptyView() }
                        if let next = row.next { Text(next).font(.pixel(18)).foregroundStyle(Color.gold) }
                    }.card().accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(row.spoken).accessibilityIdentifier("breakthrough.other." + row.item.rawValue)
                }
            }
        }
        .ask(asked.map { "Choose \($0.row.name)?" } ?? "", Binding { asked != nil } set: { if !$0 { asked = nil } }, detail: asked?.row.question, detailID: "breakthrough.question",
             (asked.map { a in [Answer("Choose", "breakthrough.confirm") { Task { if await tap(.breakthrough(a.row.item, offered: a.offered)) { Knock.reward() } } }] } ?? []) + [Answer("Cancel", "breakthrough.cancel", .other)])
        .onChange(of: page.open.map(\.item)) { asked = nil }
    }
}

// MARK: Automation

/// Every tap is saved at once, and the switches show what is saved.
// @spec CLI-AUTO-001, CLI-AUTO-002, CLI-AUTO-003, CLI-AUTO-004, CLI-AUTO-005, CLI-AUTO-006, CLI-AUTO-007, CLI-AUTO-010, CLI-AUTO-011
private struct AutomationView: View {
    let page: AutomationPage, openSkill: (Item) -> Void, tap: (Tap) async -> Bool
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @State private var last: Task<Void, Never>?
    var body: some View {
        VStack(spacing: 8) {
            if let idle = page.idle { Text(idle).font(.pixel(21)).frame(maxWidth: .infinity, alignment: .leading).card(.gold).accessibilityIdentifier("automation.idle") }
            if let closed = page.closed { Closed(text: closed) }
            ForEach(page.rows, id: \.kind) { row in
                if let needs = row.needs {
                    Button { openSkill(needs.item) } label: {
                        HStack(spacing: 8) {
                            Sprite("lock", 21, tint: .faint)
                            Text(row.name).foregroundStyle(Color.faint); Spacer(minLength: 4)
                            Text(needs.name).font(.pixel(20)).foregroundStyle(Color.violet).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6); Sprite("arrow", 16)
                        }.frame(minHeight: 36).card().contentShape(Rectangle())
                    }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel("\(row.name). \(row.line)").accessibilityHint("Shows the skill").accessibilityIdentifier("automation.skill." + needs.item.rawValue)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Ends {
                            HStack(spacing: 8) { Sprite(["orders": "hammer", "nextJob": "stack", "overclock": "bolt"][row.kind.rawValue] ?? "loop", 21); Text(row.name).font(.pixel(24)) }
                        } end: { Text(row.line).font(.pixel(19)).foregroundStyle(Color.faint) }
                            .accessibilityElement(children: .combine).accessibilityIdentifier("automation." + row.kind.rawValue)
                        switch row.kind {
                        case .orders: if let o = page.orders { orders(o) }
                        case .nextJob: if let on = page.nextJob { toggle("Start the next job", on, "automation.next") { .nextJob($0) } }
                        case .overclock: EmptyView()
                        }
                    }.card()
                }
            }
        }
    }
    @ViewBuilder private func orders(_ o: OrderSettings) -> some View {
        toggle("Parts", o.parts, "automation.parts") { .orders(.parts($0)) }
        toggle("Upgrades", o.upgrades, "automation.upgrades") { .orders(.upgrades($0)) }
        toggle("Designs", o.designs, "automation.designs") { .orders(.designs($0)) }
        Text("Cycles to keep").font(.pixel(20)).foregroundStyle(Color.faint).padding(.top, 4)
        (size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 4))) {
            ForEach(OrdersPanel.reserves, id: \.self) { bps in
                Button(Words.percent(bps)) { send(.orders(.reserve(bps))) }.buttonStyle(Chip(on: bps == o.reserveBps, color: .sky))
                    .accessibilityLabel("Keep \(Words.percent(bps)) of your Cycles").accessibilityAddTraits(bps == o.reserveBps ? .isSelected : []).accessibilityIdentifier("automation.keep.\(bps)")
            }
        }
    }
    private func toggle(_ title: String, _ on: Bool, _ id: String, _ make: @escaping (Bool) -> Tap) -> some View {
        Toggle(title, isOn: Binding { on } set: { send(make($0)) }).toggleStyle(PixelToggle()).accessibilityValue(on ? "On" : "Off").accessibilityIdentifier(id)
    }
    /// One after the other, in the order of the taps.
    // @spec CLI-AUTO-008
    private func send(_ t: Tap) {
        let before = last
        last = Task { await before?.value; _ = await tap(t) }
    }
}
#endif

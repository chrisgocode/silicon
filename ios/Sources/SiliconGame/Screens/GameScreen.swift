#if os(iOS)
import SwiftUI

public struct GameScreen: View {
    let game: Game, calm: Bool?
    public init(game: Game, calm: Bool? = nil) { self.game = game; self.calm = calm }
    public var body: some View { Console(game: game, calm: calm == true).font(.pixel()).scrollIndicators(.hidden).id(game.screen.saveId) }
}
private enum Destination: String {
    case machine, build, designs, hub, lab, skills
    var sprite: String { switch self { case .machine: "monitor"; case .build: "hammer"; case .designs: "mask"; case .hub: "chip"; case .lab: "flask"; case .skills: "tree" } }
    var color: Color { switch self { case .machine, .hub: .sky; case .build: .gold; case .designs: .coral; case .lab: .sea; case .skills: .violet } }
    /// Both show the live picture above half a page of tiles.
    var shop: Bool { self == .build || self == .designs }
}
// @spec CLI-LAY-006, CLI-NAV-029, CLI-PIC-026, CLI-UI-113
// Reserve space for the actual card, wrapped text and actions before sizing the room.
// When even the smallest room won't fit, the surrounding scroll view owns the overflow.
private struct MachineStack: Layout {
    struct Room: LayoutValueKey { static let defaultValue = false }
    let viewport: CGFloat

    private func heights(_ views: Subviews, width: CGFloat) -> [CGFloat] {
        let proposal = ProposedViewSize(width: width, height: nil)
        var heights = views.map { $0[Room.self] ? 0 : $0.sizeThatFits(proposal).height }
        if let room = views.firstIndex(where: { $0[Room.self] }) {
            heights[room] = min(420, max(100, viewport - heights.reduce(0, +)))
        }
        return heights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: heights(subviews, width: width).reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (view, height) in zip(subviews, heights(subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.midX, y: y), anchor: .top,
                       proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height
        }
    }
}

private struct Console: View {
    let game: Game, calm: Bool
    enum Page: String, Identifiable {
        case profile, account, messages, plan, stage, card
        var id: Self { self }
    }
    @SwiftUI.Environment(\.dynamicTypeSize) var textSize
    @SwiftUI.Environment(\.accessibilityReduceMotion) var reduced
    @SwiftUI.Environment(\.scenePhase) var phase
    @AppStorage("reduceMotion") var preference = false
    @State var tab = Destination.machine
    @State var sheet: Page?
    @State var refusal: String?
    @State var summaryClosed: ReturnSummary?
    @State var missing: Set<String> = []
    @State var live = LiveMachine()
    @State var build = BuildState()
    @State var machineOffset: CGFloat = 0
    @State var labOffset: CGFloat = 0
    @State var skillOffset: CGFloat = 0
    @State var labRequest = 0
    @State var selectedProject: String?
    /// One unit of the room on Machine. Build shows the same room at the same size.
    @State var roomUnit: CGFloat = 0
    @AccessibilityFocusState var caller: Page?
    @ScaledMetric(relativeTo: .body) private var textScale = 1.0
    @State var selectedSkill: Item?
    /// The page of a system inside the Hub. Nil is the page of tiles.
    @State var system: HubSystem?
    @State var seen = 1.0
    /// The ending plays now, for the first time or again.
    @State var ends = false
    /// Lights up Ops/s for a moment after a purchase.
    @State var gained = false
    var s: Screen { game.screen }
    var p: Panel { s.panel }
    var stage: String { Words.name(MachineStage(of: s.state).rawValue) }
    var motion: PictureMotion { PhoneState.shared.motion(reduceMotion: calm || preference || reduced) }
    // @spec CLI-NAV-023, CLI-NAV-024, CLI-NAV-031, CLI-PIC-040
    var lastAbsence: ReturnSummary? {
        guard let summary = s.summary, summary.awaySeconds >= 60 else { return nil }
        return summary
    }
    var welcome: ReturnSummary? {
        guard sheet == nil, lastAbsence != summaryClosed else { return nil }
        return lastAbsence
    }
    var covered: Bool { sheet != nil || welcome != nil || ends }
    var visible: Bool { phase == .active && !covered }
    /// Whether the machine is in sight at rest, so that the ending can begin with it.
    // @spec CLI-UNI-027
    var rests: Bool { visible && tab == .machine && seen > 0.6 && live.show?.phase == .resting }
    /// Pages close in place, and VoiceOver returns to what opened them.
    // @spec CLI-NAV-011, CLI-LAY-013
    func close() {
        let was = sheet
        sheet = nil
        Task { caller = was }
    }
    // @spec CLI-NAV-001, CLI-NAV-002, CLI-NAV-003, CLI-NAV-005, CLI-NAV-017, CLI-NAV-018, CLI-NAV-021, CLI-NAV-022
    // @spec CLI-LAY-001, CLI-LAY-002, CLI-LAY-003, CLI-LAY-004, CLI-LAY-005, CLI-LAY-006, CLI-LAY-007, CLI-LAY-008
    var body: some View {
        GeometryReader { g in
            let split = UIDevice.current.userInterfaceIdiom == .pad && g.size.width >= 760 && !textSize.isAccessibilitySize && tab != .machine
            let compactBuild = tab.shop && !split && !textSize.isAccessibilitySize && g.size.height >= 520
            let show = split || tab == .machine || compactBuild
            VStack(spacing: 0) {
                header
                GeometryReader { area in
                    playArea(area.size, split: split, compactBuild: compactBuild)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .top) {
                            if tab.shop, let (item, text) = build.error, (p.workshop.map { $0.rows + $0.closed + $0.built }?.contains { $0.item == item } == true) == (tab == .designs) {
                                purchaseFeedback(item, text)
                            } else if let refusal {
                                Feedback(refusal, id: "refusal") { self.refusal = nil }
                            }
                        }
                }
                tabs
            }
            .onChange(of: Watched(s, motion, visible && show ? seen : 0), initial: true) { _, w in
                live.update(s, large: true, seen: w.seen, motion) { stage in Task { await game.pictured(stage) } }
            }
            .onChange(of: game.arrived) {
                if let a = game.arrived { live.add(a.target, seen: show && visible) }
                gained = true
                Task { try? await Task.sleep(for: .milliseconds(350)); gained = false }
            }
        }
        .ignoresSafeArea(.keyboard)
        // Everything opens over the game within one frame. The game stays drawn, but nothing can reach it.
        // @spec CLI-LAY-017, CLI-LAY-025, CLI-NAV-019
        .allowsHitTesting(!covered).accessibilityHidden(covered)
        .overlay {
            if let page = sheet {
                destination(page).background(Color.wafer.ignoresSafeArea()).accessibilityElement(children: .contain).accessibilityIdentifier("page").accessibilityAddTraits(.isModal)
                    .onAppear { AccessibilityNotification.ScreenChanged().post() }
            } else if let summary = welcome {
                ReturnDialog(summary: summary, dismiss: { summaryClosed = summary }) { returnLinks(summary) }
            } else if ends { Ending(page: s.hub.universes, calm: !motion.moves) { ends = false; if s.ending { game.ended() } } }
        }
        .background(Color.wafer.ignoresSafeArea()).foregroundStyle(Color.ink)
        .tint(Color.sea).buttonStyle(Quiet()).environment(\.calm, !motion.moves)
        .onChange(of: s.card?.stages.count ?? 0) { old, new in if new > old { Knock.reward() } }
        .onChange(of: s.ending && rests, initial: true) { _, now in if now { ends = true } }
        .onChange(of: s.summary) { _, summary in
            missing = []
            if summary == nil { summaryClosed = nil }
        }
    }
    // @spec CLI-LAY-018, CLI-PIC-040
    @ViewBuilder private func playArea(_ size: CGSize, split: Bool, compactBuild: Bool) -> some View {
        if compactBuild {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    stageBar
                    scene.overlay(alignment: .top) { card }.overlay(alignment: .bottomLeading) { quickBoost }.overlay(alignment: .bottomTrailing) { HStack(alignment: .bottom, spacing: 0) { orderNow.padding(.vertical, 8).padding(.trailing, lastAbsence == nil ? 8 : 0); clock } }
                }.frame(height: size.height / 2)
                task.padding(.top, 8).overlay(alignment: .top) { Color.edge.frame(height: 2) }
            }.frame(maxWidth: 580)
        } else {
            HStack(spacing: 0) {
                if split || tab == .machine {
                    machine(size.height).frame(maxWidth: split ? size.width * 0.46 : 580)
                }
                if split { Color.edge.frame(width: 2) }
                if tab != .machine { task.frame(maxWidth: 680) }
            }
        }
    }

    // @spec CLI-LAY-019, CLI-BUY-016, CLI-BUY-019
    @ViewBuilder private func purchaseFeedback(_ item: Item, _ text: String) -> some View {
        if s.offers.contains(.retrySaving) {
            Ends {
                Text(text).multilineTextAlignment(.leading).accessibilityLabel(Words.name(item.rawValue) + ". " + text).accessibilityIdentifier("error." + item.rawValue)
            } end: {
                Button("Retry") {
                    Task { try? await game.accept(.retrySaving) }
                }.buttonStyle(ArcadeKey(color: .sky)).accessibilityIdentifier("retry." + item.rawValue)
            }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 76).background(Color.deck).border(Color.gold, width: 2)
        } else {
            Feedback(text, id: text == Brief.changed ? "offer.changed" : "error." + item.rawValue) { build.error = nil }
        }
    }
    @ViewBuilder var task: some View {
        switch tab {
        case .machine: EmptyView()
        case .build: Workbench(game: game, designs: false, state: $build)
        case .designs:
            if s.state.stateVersion < 3 { olderRules("Designs") } else { Workbench(game: game, designs: true, state: $build) { item in
                let group = p.sections.first { $0.section != .designs && $0.rows.contains { $0.item == item } }?.section ?? .compute
                go(.build); game.show(group); build.focus(item, in: group.rawValue)
            } }
        case .hub: HubRoom(game: game, system: $system, stages: { sheet = .stage }, openSkill: open)
        case .lab:
            if p.projects.isEmpty && p.research == nil { locked("Lab", p.progress) }
            else { Laboratory(game: game, selected: $selectedProject, offset: $labOffset, focusRequest: labRequest, moving: visible && motion.moves, plan: { sheet = .plan }, openSkill: open, tap: tap) }
        case .skills:
            if s.state.stateVersion < 4 { olderRules("Skills") }
            else if let tree = s.tree { Board(game:game, tree:tree, selected:$selectedSkill, offset:$skillOffset, openHub: open, openProject: { project in
                selectedProject = project
                labOffset = 0
                labRequest += 1
                go(.lab)
            }) }
            else { locked("Skills", p.firstAward ?? p.progress) }
        }
    }
    // @spec CLI-TREE-001, CLI-TREE-002, CLI-TREE-003, CLI-TREE-004, CLI-TREE-005, CLI-UI-133
    func olderRules(_ what: String) -> some View {
        let id = what.lowercased()
        return VStack {
            Text("\(what) need newer game rules. You can keep playing offline.").multilineTextAlignment(.center).accessibilityIdentifier(id + ".rules")
            if s.notices.contains(where: { if case .updateRequired = $0 { true } else { false } }) {
                Text("Update SILICON to continue.").accessibilityIdentifier(id + ".update")
            } else {
                Button("Sync now") { Task { try? await game.syncNow(); if tab == .skills { game.openSkills() } } }.buttonStyle(ArcadeKey()).accessibilityIdentifier(id + ".sync")
            }
        }.padding()
    }
    /// The page of one system, from anywhere.
    // @spec CLI-HUB-014, CLI-AUTO-001
    func open(_ page: HubSystem) { go(.hub); system = page }
    // @spec CLI-UI-119, CLI-AUTO-005
    func open(_ skill: Item) {
        selectedSkill = skill
        game.show(perks: false)
        go(.skills)
        game.show(skill: skill)
    }
    // @spec CLI-NAV-004, CLI-TREE-006
    func locked(_ title: String, _ goal: Progress?) -> some View {
        VStack(spacing: 16) {
            Sprite("lock", 52)
            Text(title).font(.pixel(36))
            Button { go(.machine) } label: { goalLine(goal) }.accessibilityLabel(goal?.text ?? "Show machine")
                .buttonStyle(ArcadeKey(color: tab.color, filled: false)).accessibilityIdentifier("prerequisite")
        }.padding()
    }
    // @spec CLI-NAV-006, CLI-NAV-007, CLI-NAV-008, CLI-HUB-001
    func go(_ next: Destination) {
        guard next != tab else { return }
        if tab == .skills { Task { if tab != .skills { await game.closeSkills() } } }
        if tab == .designs { game.finishBrowsing(); build.openOrder = [] }
        refusal = nil
        system = nil
        tab = next
        if next == .skills { game.openSkills() }
    }
    // @spec CLI-NAV-012, CLI-NAV-013, CLI-LAY-015
    // @spec CLI-UI-081, CLI-UI-083, CLI-UI-084
    var tabs: some View {
        HStack(spacing: 2) {
            // @spec CLI-NAV-032
            ForEach([Destination.build, .designs, .hub, .lab, .skills], id: \.self) { dest in
                let active = dest == tab
                let summary = dest == .skills ? p.skills : nil
                // @spec CLI-UI-083, CLI-UI-084, CLI-UI-114
                let fresh = !active && (dest == .designs ? p.workshop?.isNew : summary?.isNew) == true
                let waiting = dest == .hub ? s.hub.waiting : 0
                let ready = switch dest { case .designs: p.designReady; case .lab: p.labReady; case .hub: waiting > 0; default: summary?.affordable == true }
                let can = switch dest { case .designs: "Design ready"; case .lab: "Slot free"; case .hub: "\(waiting) waiting"; default: "Can learn" }
                let middle = dest == .hub
                Button { go(active ? .machine : dest) } label: {
                    VStack(spacing: 1) {
                        Sprite(dest.sprite, middle ? 34 : 28, tint: middle ? (active ? .shade : .sky) : dest == .designs ? .coral : nil).frame(height: middle ? 34 : 28)
                        Text(dest.rawValue.capitalized).font(.pixel(21)).lineLimit(1).minimumScaleFactor(0.38)
                            .foregroundStyle(active ? middle ? Color.shade : .white : Color(hex:0xe5def6))
                    }.padding(.horizontal, 2).frame(maxWidth: .infinity, minHeight: 62, maxHeight: .infinity).contentShape(Rectangle())
                    // The frame of the Hub reaches the end of the screen like the color in it.
                    .background { Rectangle().fill(active ? middle ? Color.sky : .deck : middle ? Color(hex: 0x1b2a42) : .shade).overlay { if middle { Rectangle().strokeBorder(Color.sky, lineWidth: 3) } }.ignoresSafeArea(edges: .bottom) }
                    .overlay(alignment: .top) { if !middle { Rectangle().fill(active ? dest.color : Color.edge).frame(height: 3) } }
                    // The mark lies in the corner, so nothing else moves when it comes.
                    .overlay(alignment: .topTrailing) {
                        Group {
                            if waiting > 0 { Corner(text: "\(waiting)") } else if fresh { Corner(text: "NEW") } else if ready { Plus() }
                        }.padding(.top, 5).padding(.trailing, waiting > 0 ? 5 : 1).accessibilityHidden(true)
                    }
                }.accessibilityIdentifier("tab." + dest.rawValue)
                    .accessibilityLabel(dest.rawValue.capitalized)
                    .accessibilityValue([summary?.text, ready ? can : nil, fresh ? "New" : nil].compactMap { $0 }.joined(separator: ". "))
                    .accessibilityHint(active ? "Tap again to show Machine" : "")
                    .accessibilityAddTraits(active ? .isSelected : [])
            }
        }.frame(height: textSize.isAccessibilitySize ? 112 : 64).background(Color.shade)
    }
    // @spec CLI-PROF-001, CLI-PROF-002, CLI-NAV-011, CLI-REV-018
    var portraitKey: String {
        let key = "p" + String(game.profile?.value.portrait ?? 0)
        return Sprite.available(key) ? key : "p0"
    }
    var header: some View {
        HStack(spacing: 5) {
            stat("coin","Cycles",p.cycles,"cycles",.gold)
            stat("wave","Ops/s",p.rate,"rate",gained ? .ink : .sea)
            if s.state.insights > 0 { stat("gem","Insights", Amount(String(s.state.spendable)),"insights",.violet, spoken: Words.insights(s.state.spendable)) }
            // Always there, so that a warning moves no counter.
            ZStack { warnings }.frame(width: 44, height: 44)
            Button { sheet = .profile } label: {
                Sprite(portraitKey,40).frame(width: 44,height: 44).contentShape(Rectangle())
                    // The spinner covers the portrait, so the counters do not move.
                    .overlay { if s.held != nil { Color.shade.opacity(0.7); HeldRow().allowsHitTesting(false) } }
            }.accessibilityLabel("Player profile and settings").accessibilityIdentifier("portrait").accessibilityFocused($caller, equals: .profile)
                // Beside the key and not in it, so that the key keeps its size under the tag.
                .overlay(alignment: .bottomTrailing) { if earns { SeasonTag(total: s.xp, look: s.hub.season.look) } }
        }.padding(.horizontal, 8).padding(.vertical, 4)
            // The bar is part of the background, in the margin below the counters. So nothing moves when the season opens, and nothing takes it for a control.
            .background { if earns { ZStack { SeasonEdge(share: 1).fill(Color.closed); SeasonEdge(share: s.hub.season.share).fill(s.hub.season.look.hue) } } }.background(Color.deck)
    }
    /// A season runs that fills with XP.
    var earns: Bool { s.hub.season.earns && s.hub.season.closed == nil }
    /// All counters share one size, also when large text leaves no room for their symbols.
    func stat(_ art: String, _ label: String, _ value: Amount, _ id: String, _ hue: Color, spoken: String? = nil) -> some View {
        // Grows with the text size, but slower than the page, because three counters share one line.
        let large = textScale > 1.25, figure = 22 * (1 + 0.2 * (textScale - 1)) / textScale
        return HStack(spacing: 4) {
            if !large { Sprite(art, 16) }
            VStack(alignment: .leading,spacing: 0) {
                Text(label.uppercased()).font(.pixel(figure * 0.73)).foregroundStyle(Color.faint)
                Text(value.short).font(.pixel(figure)).foregroundStyle(hue)
            }
        }.lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity, alignment: .leading)
            .modifier(Said(id: id,text: spoken ?? p.spoken[id] ?? (value.exact + " " + label)))
    }
    // @spec CLI-REV-001, CLI-REV-002, CLI-REV-003, CLI-REV-011, CLI-SET-007, CLI-SET-008
    // Urgent actions occupy the counter bar. They never insert a row above play.
    @ViewBuilder var warnings: some View {
        if s.offers.contains(.retrySaving) {
            warning("Retry save", "save.warning") { Task { try? await game.accept(.retrySaving) } }
        } else if s.status == .recovering {
            warning("Recovery", "recovery") { sheet = .account }
        } else if !s.offers.isEmpty {
            warning("Account", "reviewAccount") { sheet = .account }
        } else if let c = s.card, tab == .hub || tab == .lab || tab == .skills {
            // Machine, Build and Designs show it on the picture.
            warning(c.spoken, "card", "star") { sheet = .card }
        }
    }

    func warning(_ label: String, _ id: String, _ art: String = "alert", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Sprite(art, 21).frame(width: 40, height: 40).background(Color.raised).border(Color.gold, width: 2)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(label).accessibilityIdentifier(id).accessibilityFocused($caller, equals: .account)
    }

    // @spec CLI-NAV-026, CLI-NAV-027, CLI-NAV-028, CLI-NAV-029
    // @spec CLI-PIC-026, CLI-PIC-034, CLI-PIC-040, CLI-PIC-051, CLI-PIC-056, CLI-PIC-058, CLI-PIC-059, CLI-PIC-062
    // @spec CLI-UI-001, CLI-UI-013, CLI-UI-077, CLI-UI-078, CLI-UI-079, CLI-MSG-001, CLI-MSG-003, CLI-MSG-004
    func machine(_ height: CGFloat) -> some View {
        ScrollView {
            MachineStack(viewport: height) {
                stageBar
                scene.overlay(alignment: .top) { card }.overlay(alignment: .bottomTrailing) { clock }.layoutValue(key: MachineStack.Room.self, value: true)
                let message = s.notices.last.map { $0.headline } ?? (s.ended ? s.hub.universes.nearest?.words : nil) ?? Message.shown(s.messages,with: live.show?.stage ?? MachineStage(of: s.state)) // @spec CLI-UNI-030
                Button { sheet = .messages } label: {
                    HStack { Text(">").foregroundStyle(Color.sea); Text(message).multilineTextAlignment(.leading).lineLimit(textSize.isAccessibilitySize ? 9 : textScale > 1 ? 2 : 1, reservesSpace: textScale > 1 && !textSize.isAccessibilitySize); Spacer(minLength: 0); Sprite("book",21) }
                        .font(.pixel(21)).frame(minHeight: 44).padding(.horizontal,12).background(Color.deck)
                }.accessibilityLabel(message).accessibilityIdentifier("message").accessibilityFocused($caller, equals: .messages)
                VStack(spacing: 8) {
                    boost
                    if p.projects.isEmpty {
                        Button { go(.build) } label: { HStack { Sprite("hammer"); Text("Build parts"); Spacer(); Sprite("arrow",16) } }
                            .buttonStyle(ArcadeKey(color:.sky,filled:false,wide:true)).accessibilityIdentifier("startingParts")
                    } else {
                        // @spec CLI-LAY-016, CLI-HUB-014, CLI-HUB-015
                        (textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
                            Button { labRequest += 1; go(.lab) } label: {
                                HStack(spacing: 6) { Sprite("flask", 21); Text(labStatus).lineLimit(textSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6); Spacer(minLength: 0); if p.waiting == nil { Sprite("arrow",16) } }
                            }.buttonStyle(ArcadeKey(color:.sea,filled:false,wide:true)).accessibilityLabel(labSpoken).accessibilityIdentifier("lab.shortcut")
                            if let key = p.waiting {
                                let hue = key.system.color
                                Button { open(key.system) } label: {
                                    HStack(spacing: 6) { Sprite(Art.system(key.system), 21, tint: hue); Text(key.text).lineLimit(textSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.6); Spacer(minLength: 0) }
                                }.buttonStyle(ArcadeKey(color: key.seconds == nil ? hue : .ink, filled: false, wide: true)).accessibilityLabel(key.spoken).accessibilityIdentifier("hub.shortcut")
                            }
                        }
                    }
                    // Only the first rules have a limit, and there the line is always present.
                    if let limit = p.limitingText { Text(limit).foregroundStyle(Color.faint) }
                }.padding(8)
            }
        }.scrollBounceBehavior(.basedOnSize).rememberOffset($machineOffset)
    }
    @ViewBuilder private var stageBar: some View {
        Button { sheet = .stage } label: {
            HStack {
                Text(stage.uppercased()).font(.pixel(32)).lineLimit(1).minimumScaleFactor(0.34)
                Spacer()
                Text(p.operations.short + " Ops").font(.pixel()).lineLimit(1).minimumScaleFactor(0.4).foregroundStyle(Color.sky)
                Sprite("arrow",16)
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.padding(.horizontal,12).accessibilityIdentifier("stage").accessibilityFocused($caller, equals: .stage)
        VStack(alignment: .leading,spacing: 4) {
            Meter(share: p.progress?.share ?? star?.share ?? 1)
            goalLine(p.progress).font(.pixel(19)).foregroundStyle(Color.faint)
        }.padding(.horizontal,12).padding(.bottom,8).accessibilityElement(children:.ignore).accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(p.progress?.text ?? star?.spoken ?? "Final stage").accessibilityIdentifier("progress")
    }
    /// After the last stage the star goes on.
    // @spec CLI-HUB-011
    private var star: HubGoal? { p.progress == nil ? s.hub.goal.flatMap { $0.brings.isEmpty ? nil : $0 } : nil }
    /// The next goal with what it pays.
    // @spec CLI-UI-013, CLI-UI-077
    func goalLine(_ goal: Progress?) -> some View {
        HStack(spacing: 5) {
            Text(goal.map(Brief.goal) ?? star.map { "\($0.name) · \($0.brings)" } ?? "Final stage").lineLimit(1).minimumScaleFactor(0.5)
            if let pays = goal?.insights { Text("· +\(pays)").lineLimit(1).minimumScaleFactor(0.5); Sprite("gem", 16) }
        }
    }
    /// The first level to finish, or the free slots while nothing runs.
    // @spec CLI-LAB-001
    var labStatus: String {
        guard let job = p.running.min(by: { $0.seconds < $1.seconds }) else { return "Lab · \(p.labs) free" }
        return "\(job.name) \(job.level) · \(span(job.seconds))"
    }
    private var labSpoken: String { "Lab. " + (p.running.min { $0.seconds < $1.seconds }.map { $0.spoken + ". " } ?? "") + "\(max(0, p.labs - p.running.count)) free" }
    // @spec CLI-PIC-057
    var scene: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                let fit = max(w / 192,h / 154), unit = tab == .machine ? fit : max(fit, roomUnit)
                SceneView(live: live, present: s.scene, picture: p.picture, guests: s.hub.companions.guests, posts: s.hub.outposts.places, world: s.hub.universes.nearest, overclock: p.overclock.active, unit: unit, drawn: visible && seen > 0, playing: visible && seen > 0 && motion.brightens, motion: motion)
            }.frame(width:w,height:h,alignment:.top).clipped().allowsHitTesting(false)
                .onChange(of: g.size, initial: true) { if tab == .machine { roomUnit = max(w / 192, h / 154) } }.accessibilityHidden(true)
                .onGeometryChange(for: Double.self) { proxy in
                    let rect = proxy.frame(in: .scrollView)
                    return max(0,min(1,rect.maxY/max(1,rect.height)))
                } action: { seen = $0 }
        }
            .contentShape(Rectangle())
            .accessibilityElement(children:.ignore).accessibilityAddTraits(.isImage).accessibilityIdentifier("picture")
            .accessibilityLabel(p.spoken["picture"] ?? stage).accessibilityValue(motion.moves ? "" : "still")
            #if DEBUG
            .overlay {
                // Only for the test that nothing covers the machine.
                if ProcessInfo.processInfo.arguments.contains("-uiTest") {
                    GeometryReader { g in
                        let fit = max(g.size.width / 192, g.size.height / 154), unit = tab == .machine ? fit : max(fit, roomUnit), box = s.scene.screen
                        Color.clear.frame(width: box.width * unit, height: box.height * unit).accessibilityElement().accessibilityLabel("Screen").accessibilityIdentifier("picture.screen")
                            .offset(x: g.size.width / 2 + (box.x - 96) * unit, y: box.y * unit)
                    }.allowsHitTesting(false)
                }
            }
            #endif
    }
    var boost: some View {
        let o = p.overclock
        // @spec CLI-LAY-021
        let available = o.ready && !o.active
        return Button { if available { tap(.overclock) } } label: {
            HStack {
                // Drawn dark on gold and light on the flat key.
                Sprite("bolt").colorMultiply(available ? .shade : .white)
                Text("OVERCLOCK " + o.brief).font(.pixel(26)); Spacer(minLength: 10)
                flames(o)
                Text(o.active ? span(o.seconds) + " left" : o.ready ? span(o.lasts) : "Ready in " + span(o.seconds))
            }.lineLimit(1).minimumScaleFactor(0.5).frame(minHeight: 44)
        }.buttonStyle(ArcadeKey(color: o.active ? .sea : .gold, filled: available, wide: true, lit: o.active))
            .disabled(!available)
            .accessibilityIdentifier("overclock").accessibilityLabel(p.spoken["overclock"] ?? o.text)
    }
    // @spec CLI-PIC-051, CLI-NAV-023, CLI-UI-028, CLI-UI-029
    @ViewBuilder var card: some View {
        if let c = s.card {
            Button { sheet = .card } label: {
                HStack { Sprite("star", 16); Text(c.stages.last.map { $0.name + " reached" } ?? "New rules").lineLimit(1).minimumScaleFactor(0.5); Sprite("arrow", 16) }
                    .frame(maxWidth: .infinity, minHeight: 44).background(Color.raised)
            }.foregroundStyle(Color.gold).accessibilityLabel(c.spoken).accessibilityIdentifier("card")
        }
    }
    // @spec CLI-NAV-031
    @ViewBuilder var clock: some View {
        if lastAbsence != nil {
            Button { missing = []; summaryClosed = nil } label: {
                Sprite("clock", 21).frame(width: 44, height: 44).background(Color.deck).border(Color.edge, width: 2)
            }.padding(8).accessibilityLabel("While away").accessibilityIdentifier("return.clock")
        }
    }
    /// Overclock without leaving Build. It stands on the picture, where Machine has room for the whole key.
    // @spec CLI-UI-117
    var quickBoost: some View {
        let o = p.overclock, available = o.ready && !o.active
        return Button { if available { tap(.overclock) } } label: {
            HStack(spacing: 4) {
                Sprite("bolt", 21).colorMultiply(available ? .shade : .white)
                Text(available ? o.brief : span(o.seconds))
                flames(o)
            }.lineLimit(1)
        }.buttonStyle(ArcadeKey(color: o.active ? .sea : .gold, filled: available, lit: o.active)).disabled(!available).padding(8)
            .accessibilityIdentifier("overclock").accessibilityLabel(p.spoken["overclock"] ?? o.text)
    }
    /// Three small flames that light up while Overclock burns on.
    // @spec CLI-NEW-004
    @ViewBuilder private func flames(_ o: Overclock) -> some View {
        if o.active, let lit = o.flames { HStack(spacing: 1) { ForEach(0..<3, id: \.self) { Sprite("fire", 14).saturation($0 < lit ? 1 : 0).opacity($0 < lit ? 1 : 0.35) } }.accessibilityHidden(true) }
    }
    /// An order at once. It stands on the picture, opposite Overclock.
    // @spec CLI-NEW-005
    @ViewBuilder var orderNow: some View {
        if let order = p.order {
            Button { tap(.order) } label: { Text("Buy for me").lineLimit(1) }
                .buttonStyle(ArcadeKey(color: .sea, filled: order.ready)).disabled(!order.ready).accessibilityLabel(order.spoken).accessibilityIdentifier("order.now")
        }
    }
    @ViewBuilder func destination(_ page: Page) -> some View {
        switch page {
        case .profile, .account: PlayerPage(game:game, system:reduced || calm, account:page == .account, close:close)
        case .plan:
            PlanSheet(projects:p.projects,plan:p.plan,committed:s.state.plan,close:close) { decision, shown in
                await game.tap(decision,checking:.plan(shown))
            }
        case .messages, .stage, .card:
            VStack(spacing: 0) {
                PageBar(page == .messages ? "Machine log" : page == .card ? "New stage" : stage, back: close)
                ScrollView {
                    Group {
                        switch page {
                        case .messages: MessageList(messages:s.messages, notices:s.notices, again: s.ended ? { close(); ends = true } : nil)
                        case .card: if let card = s.card { StageCard(card:card, open: { game.closeCard(); close(); open($0) }, tree: { game.closeCard(); close(); game.show(perks: false); go(.skills) }, perks: { game.closeCard(); close(); game.show(perks: true); go(.skills) }) { game.closeCard(); close() } }
                        default: StageLadder(panel:p, state:s.state, stages:game.rules?.catalog.stages ?? [], star: star)
                        }
                    }.page()
                }.scrollBounceBehavior(.basedOnSize)
            }
        }
    }
    // @spec CLI-TIME-011, CLI-NAV-009, CLI-NAV-010, CLI-NAV-023, CLI-NAV-024, CLI-NAV-025, CLI-NAV-031, CLI-BUY-025
    @ViewBuilder func returnLinks(_ a: ReturnSummary) -> some View {
        // What happened leads to where the player can answer it.
        // @spec CLI-NAV-025
        if a.overheated, a.cappedSeconds > 0 {
            returnKey("fire", "Overheated after " + span(a.awaySeconds - a.cappedSeconds), .gold, "return.coolers", spoken: (a.limit ?? "") + " Show Coolers") {
                build.focus(.cooler, in: PartGroup.power.rawValue)
                game.show(.power); go(.build); summaryClosed = a
            }
        }
        if !a.completed.isEmpty {
            returnKey("flask", a.completed.count == 1 ? "1 Lab level done" : "\(a.completed.count) Lab levels done", .sea, "return.lab") { go(.lab); summaryClosed = a }
        }
        // @spec CLI-MATE-012
        if let arrived = a.arrived { returnKey("mates", arrived, .ember, "return.arrived") { open(.companions); summaryClosed = a } }
        if let levels = a.levels { returnKey("mates", levels, .ember, "return.levels") { open(.companions); summaryClosed = a } }
        // @spec CLI-POST-015
        if let posts = a.outposts { returnKey("orbit", posts, .coral, "return.outposts") { open(.outposts); summaryClosed = a } }
        if let done = a.complete { returnKey("check", done, .coral, "return.complete") { open(.outposts); summaryClosed = a } }
        // @spec CLI-UNI-023
        if let worlds = a.universes { returnKey("universe", worlds, .lime, "return.universes") { open(.universes); summaryClosed = a } }
        if let jobs = a.jobs { returnKey("stack", jobs, .sea, "return.jobs") { open(.jobs); summaryClosed = a } }
        if let challenge = a.challenge { returnKey("star", challenge, .gold, "return.challenge") { open(.breakthroughs); summaryClosed = a } }
        // @spec CLI-DAILY-015
        if let goals = a.goals { returnKey("calendar", goals, .sea, "return.goals") { open(.daily); summaryClosed = a } }
        if let prizes = a.prizes { returnKey("calendar", prizes, .gold, "return.prizes") { open(.daily); summaryClosed = a } }
        // @spec CLI-PASS-012
        if let over = a.seasonOver { returnKey("medal", over, .violet, "return.season.over") { open(.season); summaryClosed = a } }
        if let rewards = a.rewards { returnKey("season", rewards, .gold, "return.season.rewards") { open(.season); summaryClosed = a } }
        if let season = a.season { returnKey("season", season, .violet, "return.season") { open(.season); summaryClosed = a } }
        if let steps = a.steps { returnKey("gem", steps, .violet, "return.skills") { go(.skills); summaryClosed = a } }
        ForEach(a.designs.prefix(3),id:\.self) { id in
            returnKey("bot", missing.contains(id) ? "No longer available" : "Built " + (game.rules?.catalog.name(id) ?? Words.name(id)), .sea, missing.contains(id) ? "target.changed" : "return."+id) {
                let list = p.workshop
                let built = list?.built.contains { $0.item.rawValue == id } == true
                guard built || p.openDesigns.contains(id) else { missing.insert(id); return }
                build.filter = built ? "built" : "open"
                build.focus(Item(id),in:build.filter)
                go(.designs)
                summaryClosed = a
            }.disabled(missing.contains(id))
        }
        if a.designs.count > 3 {
            returnKey("bot", "\(a.designs.count - 3) more built", .sea, "return.designs") {
                build.filter = "built"; go(.designs); summaryClosed = a
            }
        }
    }
    private func returnKey(_ art: String, _ text: String, _ hue: Color, _ id: String, spoken: String? = nil, _ work: @escaping () -> Void) -> some View {
        Button(action: work) {
            HStack(spacing: 10) { Sprite(art, 21); Text(text).lineLimit(textSize.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.6).multilineTextAlignment(.leading); Spacer(minLength: 0); Sprite("arrow", 16) }
        }.buttonStyle(ArcadeKey(color: hue, filled: false, wide: true)).accessibilityLabel(spoken ?? text).accessibilityIdentifier(id)
    }
    // @spec CLI-SAVE-002, CLI-SAVE-003, CLI-UI-008
    private func tap(_ t: Tap) {
        Task {
            switch await game.tap(t) {
            case .saved: refusal = nil; Knock.key()
            case .priceChanged: refusal = Brief.changed
            case .refused(let why): refusal = why
            case .notSaved: refusal = Brief.notSaved
            }
        }
    }
}

/// A number that shows all its digits while it is tapped on.
// @spec CLI-UI-003
struct Figure: View {
    let amount: Amount
    @State private var exact = false
    var body: some View {
        Text(exact ? Words.grouped(amount.exact) : amount.short).fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle()).onTapGesture { exact.toggle() }.accessibilityRemoveTraits(.isButton)
    }
}
extension Notice {
    var headline: String {
        switch self {
        case .otherSaveFurther: "Your other save was further along"
        case .timeRemoved(let seconds): span(seconds) + " removed · See log"
        case .rulesChanged: "Rules updated · See log"
        case .connectToRestoreAwayTime: "Connect to restore time away"
        case .cannotSync: "This save can’t sync"
        case .stepReached(let text), .jobsFinished(let text), .challengeFinished(let text), .universesFinished(let text), .extras(let text): text
        case .updateRequired: "Update to sync"
        }
    }
}
struct NoticeRow: View {
    let notice: Notice
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch notice {
            case .otherSaveFurther: text("Your other save was further along", "It is open now. The one from here is in Old saves for 90 days.")
            case .timeRemoved(let s): text("\(span(s)) removed", "The server saw less time pass. All purchases are kept.")
            case .rulesChanged(let what): text("Rules updated", what.joined(separator: "\n"))
            case .connectToRestoreAwayTime: text("Time away is missing", "The clock moved back. Connect once to get it.")
            case .cannotSync: text("This save can’t sync", "You can keep playing it here.")
            case .stepReached(let what), .jobsFinished(let what), .challengeFinished(let what), .universesFinished(let what), .extras(let what): Text(what).font(.pixel(24)).accessibilityLabel(Words.aloud(what)) // @spec CLI-UI-100
            case .updateRequired: text("Update to sync", "You can keep playing until then.")
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func text(_ title: String, _ detail: String) -> some View { Text(title).font(.pixel(24)); Text(detail).font(.pixel(20)).foregroundStyle(Color.faint) }
}
/// A number and its caption are one thing to VoiceOver, read as one sentence.
private struct Said: ViewModifier {
    let id: String, text: String
    func body(content: Content) -> some View { content.accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(text).accessibilityIdentifier(id) }
}
#endif

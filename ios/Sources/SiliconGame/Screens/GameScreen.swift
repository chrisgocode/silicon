#if os(iOS)
import SwiftUI

public struct GameScreen: View {
    let game: Game, calm: Bool?
    public init(game: Game, calm: Bool? = nil) { self.game = game; self.calm = calm }
    public var body: some View { Console(game: game, calm: calm == true).font(.pixel()).scrollIndicators(.hidden).id(game.screen.saveId) }
}
private enum Destination: String {
    case machine, build, lab, skills
    var sprite: String { switch self { case .machine: "monitor"; case .build: "hammer"; case .lab: "flask"; case .skills: "tree" } }
    var color: Color { switch self { case .machine: .sky; case .build: .gold; case .lab: .sea; case .skills: .violet } }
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
    @State var editingOrders = false
    enum Departure: Equatable {
        case tab(Destination), profile
    }
    @State var departure: Departure?
    @State var seen = 1.0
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
        guard sheet == nil, departure == nil, lastAbsence != summaryClosed else { return nil }
        return lastAbsence
    }
    var covered: Bool { sheet != nil || welcome != nil || departure != nil }
    var visible: Bool { phase == .active && sheet == nil && welcome == nil }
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
            let compactBuild = tab == .build && !split && !textSize.isAccessibilitySize && g.size.height >= 520
            let show = split || tab == .machine || compactBuild
            VStack(spacing: 0) {
                header
                GeometryReader { area in
                    playArea(area.size, split: split, compactBuild: compactBuild)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .top) {
                            if tab == .build, let (item, text) = build.error {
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
            } else if let target = departure {
                DialogCard(title: "Discard changes?", detail: nil, detailID: "", answers: [
                    Answer("Keep editing", "keepEditing"),
                    Answer("Discard", "discard", .danger) { game.discardOrders(); leave(target) }
                ], choose: { departure = nil; $0.work() }, escape: { departure = nil })
            }
        }
        .background(Color.wafer.ignoresSafeArea()).foregroundStyle(Color.ink)
        .tint(Color.sea).buttonStyle(Quiet()).environment(\.calm, !motion.moves)
        .onChange(of: s.card?.stages.count ?? 0) { old, new in if new > old { Knock.reward() } }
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
                    scene.overlay(alignment: .top) { card }.overlay(alignment: .bottomLeading) { quickBoost }.overlay(alignment: .bottomTrailing) { clock }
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
        case .build: Workbench(game: game, state: $build)
        case .lab:
            if p.projects.isEmpty && p.research == nil { locked("Lab", p.progress) }
            else { Laboratory(game: game, selected: $selectedProject, offset: $labOffset, focusRequest: labRequest, moving: visible && motion.moves, plan: { sheet = .plan }, openSkill: { skill in
                selectedSkill = skill
                go(.skills)
                game.show(skill: skill)
            }, tap: tap) }
        case .skills:
            if s.state.stateVersion < 4 { olderRules }
            else if let tree = s.tree { Board(game:game, tree:tree, selected:$selectedSkill, editing:$editingOrders, offset:$skillOffset) { project in
                selectedProject = project
                labOffset = 0
                labRequest += 1
                go(.lab)
            } }
            else { locked("Skills", p.firstAward ?? p.progress) }
        }
    }
    // @spec CLI-TREE-001, CLI-TREE-002, CLI-TREE-003, CLI-TREE-004, CLI-TREE-005
    var olderRules: some View {
        VStack {
            Text("Skills need newer game rules. You can keep playing offline.").multilineTextAlignment(.center).accessibilityIdentifier("skills.rules")
            if s.notices.contains(where: { if case .updateRequired = $0 { true } else { false } }) {
                Text("Update SILICON to continue.").accessibilityIdentifier("skills.update")
            } else {
                Button("Sync now") { Task { try? await game.syncNow(); game.openSkills() } }.buttonStyle(ArcadeKey()).accessibilityIdentifier("skills.sync")
            }
        }.padding()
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
    // @spec CLI-NAV-006, CLI-NAV-007, CLI-NAV-008, CLI-EDIT-025
    func go(_ next: Destination) {
        guard next != tab else { return }
        request(.tab(next))
    }
    // @spec CLI-EDIT-001, CLI-EDIT-009, CLI-EDIT-025, CLI-EDIT-027
    func request(_ next: Departure) {
        if tab == .skills {
            if let saving = game.savingOrders {
                Task {
                    await saving.value
                    if game.view.orders == nil && !game.reviewOrders { leave(next) }
                }
                return
            }
            if game.view.orders != nil {
                game.reviewOrders = true
                departure = next; return
            }
        }
        leave(next)
    }
    func leave(_ target: Departure) {
        guard case .tab(let next) = target else { sheet = .profile; return }
        if tab == .skills {
            editingOrders = false
            Task { if tab != .skills { await game.closeSkills() } }
        }
        if tab == .build { game.finishBrowsing(); build.openOrder = [] }
        refusal = nil
        tab = next
        if next == .skills { game.openSkills() }
    }
    // @spec CLI-NAV-012, CLI-NAV-013, CLI-LAY-015
    // @spec CLI-UI-081, CLI-UI-083, CLI-UI-084
    var tabs: some View {
        HStack(spacing: 2) {
            // @spec CLI-NAV-032
            ForEach([Destination.build, .lab, .skills], id: \.self) { dest in
                let active = dest == tab
                let summary = dest == .skills ? p.skills : nil
                // @spec CLI-UI-083, CLI-UI-084, CLI-UI-114
                let fresh = !active && (dest == .build ? p.workshop?.isNew : summary?.isNew) == true
                let ready = switch dest { case .build: p.designReady; case .lab: p.labReady; default: summary?.affordable == true }
                let can = switch dest { case .build: "Design ready"; case .lab: "Slot free"; default: "Can learn" }
                Button { go(active ? .machine : dest) } label: {
                    VStack(spacing: 1) {
                        let slot: CGFloat? = textSize.isAccessibilitySize ? nil : 30
                        HStack(spacing: 2) {
                            ZStack { if ready && !fresh { Plus() } }.frame(width: 16, height: 16).accessibilityHidden(true).frame(width: slot, alignment: .trailing)
                            if !(fresh && textSize.isAccessibilitySize) { Sprite(dest.sprite, 28) }
                            ZStack {
                                if fresh { Text("NEW").font(.pixel(15)).lineLimit(1).minimumScaleFactor(0.35).foregroundStyle(Color.gold) }
                            }.frame(width: slot, alignment: .leading)
                        }.frame(height: 28)
                        Text(dest.rawValue.capitalized).font(.pixel(22)).lineLimit(1).minimumScaleFactor(0.38)
                            .foregroundStyle(active ? Color.white : Color(hex:0xe5def6))
                    }.frame(maxWidth: .infinity, minHeight: 62, maxHeight: .infinity).contentShape(Rectangle())
                    .background(active ? Color.deck : Color.shade)
                    .overlay(alignment: .top) { Rectangle().fill(active ? dest.color : Color.edge).frame(height: 3) }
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
            Button { request(.profile) } label: {
                Sprite(portraitKey,40).frame(width: 44,height: 44).contentShape(Rectangle())
                    // The spinner covers the portrait, so the counters do not move.
                    .overlay { if s.held != nil { Color.shade.opacity(0.7); HeldRow().allowsHitTesting(false) } }
            }.accessibilityLabel("Player profile and settings").accessibilityIdentifier("portrait").accessibilityFocused($caller, equals: .profile)
        }.padding(.horizontal, 8).padding(.vertical, 4).background(Color.deck)
    }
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
        } else if let c = s.card, tab == .lab || tab == .skills {
            // Build and Machine show it on the picture.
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
                let message = s.notices.last.map { $0.headline } ?? Message.shown(s.messages,with: live.show?.stage ?? MachineStage(of: s.state))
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
                        // @spec CLI-LAY-016
                        Button { labRequest += 1; go(.lab) } label: {
                            HStack { Sprite("flask"); Text(labStatus).lineLimit(textSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7); Spacer(minLength: 0); Sprite("arrow",16) }
                        }.buttonStyle(ArcadeKey(color:.sea,filled:false,wide:true)).accessibilityLabel(labSpoken).accessibilityIdentifier("lab.shortcut")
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
            Meter(share: p.progress?.share ?? 1)
            goalLine(p.progress).font(.pixel(19)).foregroundStyle(Color.faint)
        }.padding(.horizontal,12).padding(.bottom,8).accessibilityElement(children:.ignore).accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(p.progress?.text ?? "Final stage").accessibilityIdentifier("progress")
    }
    /// The next goal with what it pays.
    // @spec CLI-UI-013, CLI-UI-077
    func goalLine(_ goal: Progress?) -> some View {
        HStack(spacing: 5) {
            Text(goal.map(Brief.goal) ?? "Final stage").lineLimit(1).minimumScaleFactor(0.5)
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
                LoopArt(key: p.overclock.active ? "hot" : "room", playing: visible && seen > 0 && motion.brightens)
                    .frame(width:192*unit,height:154*unit)
                if let picture = p.picture {
                    // The circuit is the rack's live diagnostic display. The two fans and terminal remain visible.
                    let server = picture.stage == .server
                    MachineView(live:live,picture:picture,width:unit * (server ? 23 : 44),drawn:visible && seen > 0,motion:motion)
                        .background(Color.shade)
                        .overlay { Rectangle().strokeBorder(Color.edge,lineWidth:unit) }
                        .offset(x:unit * (server ? 50 : -15),y:unit * (server ? 5 : -17))
                    if !picture.marks.isEmpty {
                        Marks(live:live,marks:picture.marks,drawn:visible && seen > 0).frame(width:unit*42).offset(x:-15*unit,y:7*unit)
                    }
                }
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
    }
    var boost: some View {
        let o = p.overclock
        // @spec CLI-LAY-021
        let available = o.ready && !o.active
        return Button { if available { tap(.overclock) } } label: {
            HStack {
                // Drawn dark on gold and light on the flat key.
                Sprite("bolt").colorMultiply(available ? .shade : .white)
                Text("OVERCLOCK " + o.brief).font(.pixel(26)); Spacer(minLength: 0)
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
            }.lineLimit(1)
        }.buttonStyle(ArcadeKey(color: o.active ? .sea : .gold, filled: available, lit: o.active)).disabled(!available).padding(8)
            .accessibilityIdentifier("overclock").accessibilityLabel(p.spoken["overclock"] ?? o.text)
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
                        case .messages: MessageList(messages:s.messages, notices:s.notices)
                        case .card: if let card = s.card { StageCard(card:card) { game.closeCard(); close() } }
                        default: StageLadder(panel:p, state:s.state, stages:game.rules?.catalog.stages ?? [])
                        }
                    }.page()
                }.scrollBounceBehavior(.basedOnSize)
            }
        }
    }
    // @spec CLI-TIME-011, CLI-NAV-009, CLI-NAV-010, CLI-NAV-023, CLI-NAV-024, CLI-NAV-025, CLI-NAV-031, CLI-BUY-025
    @ViewBuilder func returnLinks(_ a: ReturnSummary) -> some View {
        if game.skippedOrders, let orders = a.effectiveOrders {
            Text("Auto orders · " + orders.descriptionForPlayer).accessibilityIdentifier("return.orders")
            Text("Unsaved edits skipped").foregroundStyle(Color.gold).accessibilityIdentifier("orders.skipped")
        }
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
        if let steps = a.steps { returnKey("gem", steps, .violet, "return.skills") { go(.skills); summaryClosed = a } }
        ForEach(a.designs.prefix(3),id:\.self) { id in
            returnKey("bot", missing.contains(id) ? "No longer available" : "Built " + (game.rules?.catalog.name(id) ?? Words.name(id)), .sea, missing.contains(id) ? "target.changed" : "return."+id) {
                let list = p.designs ?? p.sections.first { $0.section == .designs }
                let built = list?.built.contains { $0.item.rawValue == id } == true
                guard built || p.openDesigns.contains(id) else { missing.insert(id); return }
                build.earlyDesigns = true
                build.filter = built ? "built" : "open"
                build.focus(Item(id),in:build.filter)
                game.selectSection(.designs)
                go(.build)
                summaryClosed = a
            }.disabled(missing.contains(id))
        }
        if a.designs.count > 3 {
            returnKey("bot", "\(a.designs.count - 3) more built", .sea, "return.designs") {
                build.earlyDesigns = true; build.filter = "built"
                game.selectSection(.designs); go(.build); summaryClosed = a
            }
        }
    }
    private func returnKey(_ art: String, _ text: String, _ hue: Color, _ id: String, spoken: String? = nil, _ work: @escaping () -> Void) -> some View {
        Button(action: work) {
            HStack(spacing: 10) { Sprite(art, 21); Text(text).multilineTextAlignment(.leading); Spacer(minLength: 0); Sprite("arrow", 16) }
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
        case .stepReached(let text), .jobsFinished(let text), .challengeFinished(let text): text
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
            case .stepReached(let what), .jobsFinished(let what), .challengeFinished(let what): Text(what).font(.pixel(24)).accessibilityLabel(Words.aloud(what)) // @spec CLI-UI-100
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

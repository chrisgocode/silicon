#if os(iOS)
import SwiftUI

public struct GameScreen: View {
    let game: Game, calm: Bool?
    public init(game: Game, calm: Bool? = nil) { self.game = game; self.calm = calm }
    public var body: some View { Console(game: game, calm: calm == true).font(.pixel()).id(game.screen.saveId) }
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
        case profile, account, messages, review, plan, stage, card, welcome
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
    @State var selectedSkill: Item?
    @State var editingOrders = false
    enum Departure: Equatable {
        case tab(Destination), profile
    }
    @State var departure: Departure?
    @State var seen = 1.0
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
        guard tab == .machine, sheet == nil, departure == nil, lastAbsence != summaryClosed else { return nil }
        return lastAbsence
    }
    var visible: Bool { phase == .active && sheet == nil && welcome == nil }
    // @spec CLI-NAV-001, CLI-NAV-002, CLI-NAV-003, CLI-NAV-005, CLI-NAV-017, CLI-NAV-018, CLI-NAV-021, CLI-NAV-022
    // @spec CLI-LAY-001, CLI-LAY-002, CLI-LAY-003, CLI-LAY-004, CLI-LAY-005, CLI-LAY-006, CLI-LAY-007, CLI-LAY-008
    var body: some View {
        GeometryReader { g in
            let split = UIDevice.current.userInterfaceIdiom == .pad && g.size.width >= 760 && !textSize.isAccessibilitySize && tab != .machine
            let compactBuild = tab == .build && !split && !textSize.isAccessibilitySize && g.size.height >= 520
            let show = split || tab == .machine || compactBuild
            // Keep the caller's selection in Console, but remove play from the private accessibility tree.
            // @spec CLI-LAY-017, CLI-NAV-019
            Group {
                if sheet == .profile || sheet == .account {
                    Color.wafer.ignoresSafeArea()
                } else {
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
                }
            }
            .onChange(of: Watched(s, motion, visible && show ? seen : 0), initial: true) { _, w in
                live.update(s, large: true, seen: w.seen, motion) { stage in Task { await game.pictured(stage) } }
            }
            .onChange(of: game.arrived) { if let a = game.arrived { live.add(a.target, seen: show && visible) } }
        }
        .background(Color.wafer.ignoresSafeArea()).foregroundStyle(Color.ink)
        .tint(Color.sea).buttonStyle(.plain)
        .disabled(welcome != nil)
        .accessibilityHidden(welcome != nil)
        .fullScreenCover(item: Binding(
            get: { sheet ?? (welcome == nil ? nil : Page.welcome) },
            set: { sheet = $0 }
        )) { page in
            if page == .welcome, let summary = welcome {
                ReturnDialog(summary: summary, dismiss: { summaryClosed = summary }) {
                    returnLinks(summary)
                }
                .foregroundStyle(Color.ink).presentationBackground(.clear)
                .interactiveDismissDisabled()
            } else {
                destination(page).font(.pixel()).foregroundStyle(Color.ink).tint(Color.sea)
            }
        }
        .onChange(of: s.summary) { _, summary in
            missing = []
            if summary == nil { summaryClosed = nil }
        }
        .disabled(departure != nil)
        .accessibilityHidden(departure != nil)
        .overlay {
            if let target = departure {
                DialogCard(title: "Discard changes?", detail: nil, detailID: "", answers: [
                    Answer("Keep editing", "keepEditing"),
                    Answer("Discard", "discard", .danger) { game.discardOrders(); game.stopRearranging(); leave(target) }
                ]) { departure = nil; $0.work() }.accessibilityAction(.escape) { departure = nil }
            }
        }
    }
    // @spec CLI-LAY-018, CLI-PIC-040
    @ViewBuilder private func playArea(_ size: CGSize, split: Bool, compactBuild: Bool) -> some View {
        if compactBuild {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    stageBar
                    scene
                }.frame(height: size.height / 2)
                task.padding(.top, 6).overlay(alignment: .top) { Color.gold.frame(height: 2) }
            }.frame(maxWidth: 580)
        } else {
            HStack(spacing: 0) {
                if split || tab == .machine {
                    machine(size.height).frame(maxWidth: split ? size.width * 0.46 : 580)
                }
                if split { Divider().overlay(Color.edge) }
                if tab != .machine { task.frame(maxWidth: 680) }
            }
        }
    }

    // @spec CLI-LAY-019, CLI-BUY-016, CLI-BUY-019
    @ViewBuilder private func purchaseFeedback(_ item: Item, _ text: String) -> some View {
        if s.offers.contains(.retrySaving) {
            HStack {
                Text(Words.name(item.rawValue) + " · " + text).accessibilityIdentifier("error." + item.rawValue)
                Button("Retry") {
                    Task { try? await game.accept(.retrySaving) }
                }.buttonStyle(ArcadeKey()).accessibilityIdentifier("retry." + item.rawValue)
            }.padding(8).background(Color.deck).border(Color.gold, width: 2).padding(6)
        } else {
            Feedback(text, id: text.contains("changed") ? "offer.changed" : "error." + item.rawValue) { build.error = nil }
        }
    }
    @ViewBuilder var task: some View {
        switch tab {
        case .machine: EmptyView()
        case .build: Workbench(game: game, state: $build)
        case .lab:
            if p.projects.isEmpty && p.research == nil { locked("Research") }
            else { Laboratory(game: game, selected: $selectedProject, offset: $labOffset, focusRequest: labRequest, moving: visible && motion.moves, plan: { sheet = .plan }, tap: tap) }
        case .skills:
            if s.state.stateVersion < 4 { olderRules }
            else if let tree = s.tree { Board(game:game, tree:tree, selected:$selectedSkill, editing:$editingOrders, offset:$skillOffset) { project in
                selectedProject = project
                labOffset = 0
                labRequest += 1
                go(.lab)
            } }
            else { locked("Skills") }
        }
    }
    // @spec CLI-TREE-001, CLI-TREE-002, CLI-TREE-003, CLI-TREE-004, CLI-TREE-005
    var olderRules: some View {
        VStack {
            Text("Skills need newer game rules. You can keep playing offline.").accessibilityIdentifier("skills.rules")
            if s.notices.contains(where: { if case .updateRequired = $0 { true } else { false } }) {
                Text("Update SILICON to continue.").accessibilityIdentifier("skills.update")
            } else {
                Button("Sync now") { Task { try? await game.syncNow(); game.openSkills() } }.buttonStyle(ArcadeKey()).accessibilityIdentifier("skills.sync")
            }
        }.padding()
    }
    // @spec CLI-NAV-004, CLI-TREE-006
    func locked(_ title: String) -> some View {
        VStack(spacing: 16) {
            Sprite("lock", 52)
            Text(title).font(.pixel(36))
            Button(p.progress?.goal ?? "Show machine") { go(.machine) }
                .buttonStyle(ArcadeKey(color: tab.color)).accessibilityIdentifier("prerequisite")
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
            if game.view.orders != nil || s.tree?.rearranging != nil {
                if game.view.orders != nil { game.reviewOrders = true }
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
                let fresh = summary?.isNew == true && !active
                let ready = summary?.affordable == true
                Button { go(active ? .machine : dest) } label: {
                    VStack(spacing: 1) {
                        let slot: CGFloat? = textSize.isAccessibilitySize ? nil : 30
                        HStack(spacing: 2) {
                            ZStack {
                                if ready {
                                    Color.sea
                                    Rectangle().fill(Color.shade).frame(width: 10, height: 2)
                                    Rectangle().fill(Color.shade).frame(width: 2, height: 10)
                                }
                            }.frame(width: 16, height: 16).accessibilityHidden(true).frame(width: slot, alignment: .trailing)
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
                    .accessibilityValue([summary?.text, ready ? "Can learn" : nil, fresh ? "New" : nil].compactMap { $0 }.joined(separator: ". "))
                    .accessibilityHint(active ? "Tap again to show Machine" : "")
                    .accessibilityAddTraits(active ? .isSelected : [])
            }
        }.frame(height: textSize.isAccessibilitySize ? 89 : 64).background(Color.shade)
    }
    // @spec CLI-PROF-001, CLI-PROF-002, CLI-NAV-011, CLI-REV-018
    var portraitKey: String {
        let key = "p" + String(game.profile?.value.portrait ?? 0)
        return Sprite.available(key) ? key : "p0"
    }
    var header: some View {
        HStack(spacing: 5) {
            stat("coin","Cycles",p.cycles,"cycles",.gold)
            stat("wave","Ops/s",p.rate,"rate",.sea)
            if s.state.insights > 0 { stat("gem","Insights", Amount(String(s.state.spendable)),"insights",.violet, spoken: Words.insights(s.state.spendable)) }
            warnings
            Button { request(.profile) } label: {
                Sprite(portraitKey,40).frame(width: 44,height: 44).contentShape(Rectangle())
                    // The spinner covers the portrait, so the counters do not move.
                    .overlay { if s.held != nil { Color.shade.opacity(0.7); HeldRow().allowsHitTesting(false) } }
            }.accessibilityLabel("Player profile and settings").accessibilityIdentifier("portrait")
        }.padding(.leading, 10).padding(4).background(Color.deck)
    }
    func stat(_ art: String, _ label: String, _ value: Amount, _ id: String, _ hue: Color, spoken: String? = nil) -> some View {
        HStack(spacing: 4) {
            if !textSize.isAccessibilitySize { Sprite(art, 20) }
            VStack(alignment: .leading,spacing: 0) {
                Text(label.uppercased()).font(.pixel(16)).foregroundStyle(Color.faint)
                Text(value.short).font(.pixel(24)).foregroundStyle(hue)
            }
        }.lineLimit(1).minimumScaleFactor(0.35).frame(maxWidth: .infinity, alignment: .leading)
            .modifier(Said(id: id,text: spoken ?? p.spoken[id] ?? (value.exact + " " + label)))
    }
    // @spec CLI-EDIT-008, CLI-REV-001, CLI-REV-002, CLI-REV-003, CLI-REV-011, CLI-SET-007, CLI-SET-008
    // Urgent actions occupy the counter bar. They never insert a row above play.
    @ViewBuilder var warnings: some View {
        if s.offers.contains(.retrySaving) {
            warning("Retry save", "save.warning") { Task { try? await game.accept(.retrySaving) } }
        } else if s.status == .recovering {
            warning("Recovery", "recovery") { sheet = .account }
        } else if s.status == .review {
            warning("Review saves", "review") {
                if game.view.orders != nil { game.reviewOrders = true }
                sheet = .review
            }
        } else if !s.offers.isEmpty {
            warning("Account", "reviewAccount") { sheet = .account }
        }
    }

    func warning(_ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.pixel(18)).lineLimit(2).minimumScaleFactor(0.52)
                .frame(width: 64, height: 44).foregroundStyle(Color.gold)
                .background(Color.raised).border(Color.gold, width: 2)
        }.accessibilityIdentifier(id)
    }

    // @spec CLI-NAV-026, CLI-NAV-027, CLI-NAV-028, CLI-NAV-029
    // @spec CLI-PIC-026, CLI-PIC-034, CLI-PIC-040, CLI-PIC-051, CLI-PIC-056, CLI-PIC-058, CLI-PIC-059, CLI-PIC-062
    // @spec CLI-UI-001, CLI-UI-013, CLI-UI-077, CLI-UI-078, CLI-UI-079, CLI-MSG-001, CLI-MSG-003, CLI-MSG-004
    func machine(_ height: CGFloat) -> some View {
        ScrollView {
            MachineStack(viewport: height) {
                stageBar
                scene.overlay(alignment: .top) {
                    if let c = s.card {
                        Button { sheet = .card } label: { HStack { Sprite("star", 20); Text(c.stages.last.map { $0.name + " reached" } ?? "New rules"); Sprite("arrow", 14) } }
                            .frame(maxWidth: .infinity,minHeight: 44).background(Color.raised).foregroundStyle(Color.gold)
                            .accessibilityLabel(c.spoken).accessibilityIdentifier("card")
                    }
                }.layoutValue(key: MachineStack.Room.self, value: true)
                let message = s.notices.last.map { $0.headline } ?? Message.shown(s.messages,with: live.show?.stage ?? MachineStage(of: s.state))
                Button { sheet = .messages } label: {
                    HStack { Text(">").foregroundStyle(Color.sea); Text(message).lineLimit(textSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(textSize.isAccessibilitySize ? 1 : 0.7); Spacer(); Sprite("book",20) }
                        .font(.pixel(21)).frame(minHeight: 44).padding(.horizontal,12).background(Color.deck)
                }.accessibilityLabel(message).accessibilityIdentifier("message")
                VStack(spacing: 8) {
                    boost
                    if p.projects.isEmpty {
                        Button { go(.build) } label: { HStack { Sprite("hammer"); Text("Build starting parts"); Spacer(); Sprite("arrow",18) } }
                            .buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("startingParts")
                    } else {
                        // @spec CLI-LAY-016
                        Button { labRequest += 1; go(.lab) } label: {
                            HStack { Sprite("flask"); Text(labStatus); Spacer(); Sprite("arrow",18) }
                        }.buttonStyle(ArcadeKey(color:.sea,filled:false)).accessibilityIdentifier("lab.shortcut")
                    }
                    // Only the first rules have a limit, and there the line is always present.
                    if let limit = p.limitingText { Text(limit).foregroundStyle(Color.faint) }
                }.padding(12)
            }
        }.scrollBounceBehavior(.basedOnSize).rememberOffset($machineOffset)
    }
    @ViewBuilder private var stageBar: some View {
        HStack(spacing: 4) {
            Button { sheet = .stage } label: {
                HStack {
                    Text(stage.uppercased()).font(.pixel(32)).lineLimit(1).minimumScaleFactor(0.34)
                    Spacer()
                    Text(p.operations.short + " OPS").font(.pixel()).lineLimit(1).minimumScaleFactor(0.4).foregroundStyle(Color.sky)
                    Sprite("arrow",18)
                }.frame(minHeight: 44).contentShape(Rectangle())
            }.accessibilityIdentifier("stage")
            if tab == .machine, lastAbsence != nil {
                Button { missing = []; summaryClosed = nil } label: {
                    Sprite("clock", 26).frame(width: 44, height: 44).contentShape(Rectangle())
                }.accessibilityLabel("While away").accessibilityIdentifier("return.clock")
            }
        }.padding(.horizontal,12)
        VStack(alignment: .leading,spacing: 4) {
            Meter(share: p.progress?.share ?? 1)
            Text(p.progress?.goal ?? "Final stage").font(.pixel(19)).foregroundStyle(Color.faint)
        }.padding(.horizontal,12).padding(.bottom,8).accessibilityElement(children:.ignore).accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(p.progress?.text ?? "Final stage").accessibilityIdentifier("progress")
    }
    var labStatus: String {
        let free = max(0,p.labs - p.running.count)
        guard let job = p.running.min(by: { $0.seconds < $1.seconds }) else { return "Lab · \(free) free" }
        return "\(job.name) \(job.level) · \(span(job.seconds)) · \(free) free"
    }
    // @spec CLI-PIC-057
    var scene: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                let unit = max(w / 192,h / 154)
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
            }.frame(width:w,height:h).clipped().allowsHitTesting(false).accessibilityHidden(true)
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
                Sprite("bolt"); Text("OVERCLOCK").font(.pixel(26)); Spacer()
                Text(o.active ? span(o.seconds) + " left" : o.ready ? "Start" : span(o.seconds))
            }.frame(minHeight: 44)
        }.buttonStyle(ArcadeKey(color: o.active ? .sea : o.ready ? .gold : .faint))
            .disabled(!available)
            .accessibilityIdentifier("overclock").accessibilityLabel(p.spoken["overclock"] ?? o.text)
    }
    @ViewBuilder func destination(_ page: Page) -> some View {
        switch page {
        case .profile, .account: PlayerPage(game:game, system:reduced || calm, account:page == .account)
        case .review: ReviewSheet(game:game)
        case .plan:
            PlanSheet(projects:p.projects,plan:p.plan,committed:s.state.plan) { decision, shown in
                await game.tap(decision,checking:.plan(shown))
            }
        default:
            VStack(spacing: 0) {
                PageBar(page == .messages ? "Machine log" : page == .card ? "New stage" : stage) { sheet = nil }
                Group {
                    if page == .messages { MessageList(messages:s.messages, notices:s.notices) }
                    else { ScrollView {
                        VStack(alignment:.leading,spacing:14) {
                            if page == .card, let card = s.card { StageCard(card:card) { game.closeCard(); sheet = nil } }
                            else {
                                Text(p.progress?.text ?? "Final stage").accessibilityIdentifier("goal")
                                if let next = p.nextStage { Text(next) } // @spec CLI-UI-078
                                if let away = p.away { Text(away.text).accessibilityIdentifier("away") }
                                Text(p.operations.exact + " Operations")
                                if !p.unlocks.isEmpty { unlocks }
                            }
                        }.padding().frame(maxWidth: .infinity, alignment: .leading)
                    }.onWafer() }
                }
            }.background(Color.wafer.ignoresSafeArea())
        }
    }
    // @spec CLI-TIME-011, CLI-NAV-009, CLI-NAV-010, CLI-NAV-023, CLI-NAV-024, CLI-NAV-025, CLI-NAV-031, CLI-BUY-025
    @ViewBuilder func returnLinks(_ a: ReturnSummary) -> some View {
        if game.skippedOrders, let orders = a.effectiveOrders {
            Text("Auto orders · " + orders.descriptionForPlayer).accessibilityIdentifier("return.orders")
            Text("Unconfirmed edits skipped.").foregroundStyle(Color.gold).accessibilityIdentifier("orders.skipped")
        }
        ForEach(a.designs,id:\.self) { id in
            Button(missing.contains(id) ? "No longer available" : "View " + (game.rules?.catalog.name(id) ?? Words.name(id))) {
                let list = p.designs ?? p.sections.first { $0.section == .designs }
                let built = list?.built.contains { $0.item.rawValue == id } == true
                guard built || p.openDesigns.contains(id) else { missing.insert(id); return }
                build.earlyDesigns = true
                build.filter = built ? "built" : "open"
                build.focus(Item(id),in:build.filter)
                game.selectSection(.designs)
                go(.build)
                summaryClosed = a
            }.buttonStyle(ArcadeKey(color: missing.contains(id) ? .faint : .sky, filled: false)).disabled(missing.contains(id))
                .accessibilityIdentifier(missing.contains(id) ? "target.changed" : "return."+id)
        }
    }
    // @spec CLI-UI-007
    private var unlocks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Unlocked").font(.pixel(24)).foregroundStyle(Color.gold)
            // Only a stage that came from elsewhere needs to say so.
            ForEach(s.panel.unlocks, id: \.feature) { u in
                Text(Words.name(u.feature) + (u.here ? "" : " · " + u.source)).accessibilityLabel(Words.name(u.feature) + ". " + u.source)
            }
        }
    }
    // @spec CLI-SAVE-002, CLI-SAVE-003, CLI-UI-008
    private func tap(_ t: Tap) {
        Task {
            switch await game.tap(t) {
            case .saved: refusal = nil
            case .priceChanged(let price): refusal = "The price is now \(Words.grouped(price)) Cycles. Nothing was spent. Tap again to buy."
            case .refused(let why): refusal = why
            case .notSaved: refusal = "This was not saved. Free some space on this device, then try again."
            }
        }
    }
}

/// A number that shows all its digits while it is tapped on.
// @spec CLI-UI-003
struct Figure: View {
    let amount: Amount, style: Font.TextStyle
    @State private var exact = false
    var body: some View {
        Text(exact ? Words.grouped(amount.exact) : amount.short).font(.pixel(style == .title2 ? 30 : 22)).fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle()).onTapGesture { exact.toggle() }.accessibilityRemoveTraits(.isButton)
    }
}
/// The picture does not fade under a finger, because it moves by itself.
struct Still: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label } }
/// A solid block in one layer color. An action that is not possible yet is only outlined, and still says why when tapped.
struct Slab: ButtonStyle {
    let layer: Layer, enabled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.multilineTextAlignment(.leading).padding(14).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .foregroundStyle(enabled ? Color.white : Color.ink)
            .background { if enabled { Rectangle().fill(layer.fill) } else { Rectangle().strokeBorder(layer.line, lineWidth: 1.5) } }
            .contentShape(Rectangle()).opacity(configuration.isPressed ? 0.75 : 1)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, now in now }
    }
}
struct ResearchRow: View {
    let research: Research, tap: (Tap) -> Void
    @State private var choosing = false
    private func limits(_ price: Amount) -> [Answer] {
        guard let p = Int(price.exact) else { return [] }
        return [1, 2, 5, 10].map { times in Answer("\(Words.grouped(String(p * times))) Cycles", "repeat.\(times)") { tap(.repeatOn(ceiling: String(p * times))) } }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { if let p = research.price { tap(.research(quoted: p.exact)) } } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Research \(research.name), level \(research.level)").font(.pixel(24))
                    if let left = research.running { Text("Next level in \(span(left))").font(.pixel(20)) }
                    else if let p = research.price { Text("\(p.short) Cycles for \(research.bonus)").font(.pixel(20)) }
                    else { Text("Highest level reached").font(.pixel(20)) }
                }
            }
            .buttonStyle(Slab(layer: .output, enabled: research.available)).accessibilityIdentifier("research")
            if let price = research.price {
                Button { choosing = true } label: {
                    HStack(spacing: 8) { Sprite("loop", 20); Text(research.repeating.map { "Repeats up to \(Words.grouped($0)) Cycles" } ?? "Repeat automatically") }
                }
                .buttonStyle(ArcadeKey(color: .ink, filled: false)).accessibilityIdentifier("repeat")
                .ask("Repeat while a level costs at most", $choosing, limits(price) + (research.repeating == nil ? [] : [Answer("Stop repeating", "repeat.off", .danger) { tap(.repeatOff) }]) + [Answer("Cancel", "cancel", .other)])
            }
        }
    }
}
extension Notice {
    var headline: String {
        switch self {
        case .timeRemoved(let seconds): span(seconds) + " removed · See log"
        case .rulesChanged: "Rules updated · See log"
        case .connectToRestoreAwayTime: "Connect to restore away time"
        case .cannotSync: "This save can’t sync"
        case .stepReached(let text): text
        case .updateRequired: "Update to sync"
        }
    }
}
struct NoticeRow: View {
    let notice: Notice
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch notice {
            case .timeRemoved(let s): text("\(span(s)) was removed", "The server saw less time pass than this device did. Everything you bought is kept.")
            case .rulesChanged(let what): text("The rules changed", what.joined(separator: "\n"))
            case .connectToRestoreAwayTime: text("Time away could not be counted", "This device's clock moved back. Connect once and the missing time is added.")
            case .cannotSync: text("This save cannot sync", "You can keep playing it on this device.")
            case .stepReached(let what): Text(what).font(.pixel(24)).accessibilityLabel(Words.aloud(what)) // @spec CLI-UI-100
            case .updateRequired: text("An update is needed to sync", "Update SILICON in the App Store. You can keep playing until then.")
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

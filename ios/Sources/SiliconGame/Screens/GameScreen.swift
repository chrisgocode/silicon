#if os(iOS)
import SwiftUI

public struct GameScreen: View {
    let game: Game, calm: Bool?
    public init(game: Game, calm: Bool? = nil) { self.game = game; self.calm = calm }
    public var body: some View { Console(game: game, calm: calm == true).id(game.screen.saveId) }
}
private enum Destination: String, CaseIterable {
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
        case profile, account, messages, review, plan, stage, card, report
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
    @State var missingTarget = false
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
    var returnReport: ReturnSummary? {
        guard let summary = s.summary, summary.awaySeconds >= 60 else { return nil }
        return summary
    }
    var welcome: ReturnSummary? {
        guard tab == .machine, sheet == nil, departure == nil, returnReport != summaryClosed else { return nil }
        return returnReport
    }
    var visible: Bool { phase == .active && sheet == nil && welcome == nil }
    func openReport(_ summary: ReturnSummary) {
        summaryClosed = summary
        missingTarget = false
        sheet = .report
    }
    // @spec CLI-NAV-001, CLI-NAV-002, CLI-NAV-003, CLI-NAV-005, CLI-NAV-017, CLI-NAV-018, CLI-NAV-021, CLI-NAV-022
    // @spec CLI-LAY-001, CLI-LAY-002, CLI-LAY-003, CLI-LAY-004, CLI-LAY-005, CLI-LAY-006, CLI-LAY-007, CLI-LAY-008
    var body: some View {
        GeometryReader { g in
            let split = UIDevice.current.userInterfaceIdiom == .pad && g.size.width >= 760 && !textSize.isAccessibilitySize && tab != .machine
            let show = split || tab == .machine
            // Keep the caller's selection in Console, but remove play from the private accessibility tree.
            // @spec CLI-LAY-017, CLI-NAV-019
            Group {
                if sheet == .profile || sheet == .account {
                    Color.wafer.ignoresSafeArea()
                } else {
                    VStack(spacing: 0) {
                        header
                        warnings
                        HStack(spacing: 0) {
                            if show {
                                GeometryReader { area in machine(area.size.height) }
                                    .frame(maxWidth: split ? g.size.width * 0.46 : 580)
                            }
                            if split { Divider().overlay(Color.edge) }
                            if tab != .machine { task.frame(maxWidth: 680) }
                        }.frame(maxWidth: .infinity, maxHeight: .infinity)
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
            get: { sheet ?? (welcome == nil ? nil : Page.report) },
            set: { sheet = $0 }
        )) { page in
            // The welcome and its details share a presentation, so opening the
            // report never briefly returns focus to the controls underneath.
            if page == .report, let summary = welcome {
                ReturnDialog(summary: summary, report: { openReport(summary) },
                             dismiss: { summaryClosed = summary })
                    .foregroundStyle(Color.ink).presentationBackground(.clear)
                    .interactiveDismissDisabled()
            } else {
                destination(page).foregroundStyle(Color.ink).tint(Color.sea)
            }
        }
        .onChange(of: s.summary) { _, summary in
            if summary == nil { summaryClosed = nil }
        }
        .disabled(departure != nil)
        .accessibilityHidden(departure != nil)
        .overlay {
            if let target = departure {
                ZStack {
                    Color.black.opacity(0.7).ignoresSafeArea()
                    VStack(spacing:12) {
                        Text("Discard changes?").font(.pixel(28))
                        Button("Keep editing") { departure = nil }
                            .buttonStyle(ArcadeKey()).accessibilityIdentifier("keepEditing")
                        Button("Discard",role:.destructive) {
                            departure = nil
                            game.discardOrders(); game.stopRearranging()
                            leave(target)
                        }.buttonStyle(ArcadeKey(color:.gold,filled:false)).accessibilityIdentifier("discard")
                    }.padding().frame(maxWidth:340).background(Color.deck).border(Color.edge,width:2).padding()
                        .accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape) { departure = nil }
                }
            }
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
            Button(p.progress.map { "Next goal · " + $0.text } ?? "View machine progress") { go(.machine) }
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
        tab = next
        if next == .skills { game.openSkills() }
    }
    // @spec CLI-NAV-012, CLI-NAV-013, CLI-LAY-015
    // @spec CLI-UI-081, CLI-UI-083, CLI-UI-084
    var tabs: some View {
        HStack(spacing: 2) {
            ForEach(Destination.allCases, id: \.self) { dest in
                let active = dest == tab
                let summary = dest == .skills ? p.skills : nil
                let fresh = summary?.isNew == true && !active
                let ready = summary?.affordable == true
                Button { go(dest) } label: {
                    VStack(spacing: 1) {
                        HStack(spacing: 2) {
                            if ready {
                                ZStack {
                                    Color.sea
                                    Rectangle().fill(Color.shade).frame(width: 10, height: 2)
                                    Rectangle().fill(Color.shade).frame(width: 2, height: 10)
                                }.frame(width: 16, height: 16).accessibilityHidden(true)
                            }
                            if !(fresh && textSize.isAccessibilitySize) { Sprite(dest.sprite, 28) }
                            if fresh {
                                Text("NEW").font(.pixel(15)).lineLimit(1).minimumScaleFactor(0.35)
                                    .foregroundStyle(Color.gold)
                            }
                        }.frame(height: 28)
                        Text(dest.rawValue.capitalized).font(.pixel(22)).lineLimit(1).minimumScaleFactor(0.38)
                            .foregroundStyle(active ? Color.white : Color(hex:0xe5def6))
                    }.frame(maxWidth: .infinity, minHeight: 62, maxHeight: .infinity).contentShape(Rectangle())
                    .background(active ? Color.deck : Color.shade)
                    .overlay(alignment: .top) { Rectangle().fill(active ? dest.color : Color.edge).frame(height: 3) }
                }.accessibilityIdentifier("tab." + dest.rawValue)
                    .accessibilityLabel(dest.rawValue.capitalized)
                    .accessibilityValue([summary?.text, ready ? "Can learn" : nil, fresh ? "New" : nil].compactMap { $0 }.joined(separator: ". "))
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
            if s.state.insights > 0 { stat("gem","Insights", Amount(String(s.state.spendable)),"insights",.violet) }
            Button { request(.profile) } label: {
                Sprite(portraitKey,40).frame(width: 44,height: 44).contentShape(Rectangle())
            }.accessibilityLabel("Player profile and settings").accessibilityIdentifier("portrait")
        }.padding(.leading, 10).padding(4).background(Color.deck)
    }
    func stat(_ art: String, _ label: String, _ value: Amount, _ id: String, _ hue: Color) -> some View {
        HStack(spacing: 4) {
            if !textSize.isAccessibilitySize { Sprite(art, 20) }
            VStack(alignment: .leading,spacing: 0) {
                Text(label.uppercased()).font(.pixel(16)).foregroundStyle(Color.faint)
                Text(value.short).font(.pixel(24)).foregroundStyle(hue)
            }
        }.lineLimit(1).minimumScaleFactor(0.35).frame(maxWidth: .infinity, alignment: .leading)
            .modifier(Said(id: id,text: p.spoken[id] ?? (value.exact + " " + label)))
    }
    // @spec CLI-EDIT-008, CLI-REV-001, CLI-REV-002, CLI-REV-003, CLI-REV-011, CLI-SET-007, CLI-SET-008
    @ViewBuilder var warnings: some View {
        if s.held != nil { HeldRow() }
        if s.offers.contains(.retrySaving) { Button("Save failed · Retry") { Task { try? await game.accept(.retrySaving) } }.accessibilityIdentifier("save.warning").buttonStyle(ArcadeKey()) }
        if s.status == .recovering { Button("Recovery options") { sheet = .account }.accessibilityIdentifier("recovery").buttonStyle(ArcadeKey()) }
        else if s.status == .review { Button("Review two saves") {
            if game.view.orders != nil { game.reviewOrders = true }
            sheet = .review
        }.accessibilityIdentifier("review").buttonStyle(ArcadeKey()) }
        else if !s.offers.subtracting([.retrySaving]).isEmpty { Button("Review account") { sheet = .account }.accessibilityIdentifier("reviewAccount").buttonStyle(ArcadeKey()) }
        if let refusal { Button(refusal) { self.refusal = nil }.font(.callout).frame(minHeight: 44) }
    }
    // @spec CLI-NAV-026, CLI-NAV-027, CLI-NAV-028, CLI-NAV-029
    // @spec CLI-PIC-026, CLI-PIC-034, CLI-PIC-040, CLI-PIC-051, CLI-PIC-056, CLI-PIC-058, CLI-PIC-059, CLI-PIC-062
    // @spec CLI-UI-001, CLI-UI-013, CLI-UI-077, CLI-UI-078, CLI-UI-079, CLI-MSG-001, CLI-MSG-003, CLI-MSG-004
    func machine(_ height: CGFloat) -> some View {
        ScrollView {
            MachineStack(viewport: height) {
                if let c = s.card {
                    Button("★  " + (c.stages.last?.name ?? "New rules") + " reached  ›") { sheet = .card }
                        .frame(maxWidth: .infinity,minHeight: 44).background(Color.raised).foregroundStyle(Color.gold)
                        .accessibilityLabel(c.spoken).accessibilityIdentifier("card")
                }
                HStack(spacing: 4) {
                    Button { sheet = .stage } label: {
                        HStack {
                            Text(stage.uppercased()).font(.pixel(32)).lineLimit(1).minimumScaleFactor(0.34)
                            Spacer()
                            Text(p.operations.short + " OPS").font(.pixel()).lineLimit(1).minimumScaleFactor(0.4).foregroundStyle(Color.sky)
                            Sprite("arrow",18)
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }.accessibilityIdentifier("stage")
                    if welcome == nil, let summary = returnReport {
                        Button { openReport(summary) } label: {
                            Sprite("clock", 26).frame(width: 44, height: 44).contentShape(Rectangle())
                        }.accessibilityLabel("Return report").accessibilityIdentifier("return.report")
                    }
                }.padding(.horizontal,12)
                VStack(alignment: .leading,spacing: 4) {
                    Meter(share: p.progress?.share ?? 1)
                    Text(p.progress?.text ?? "Final stage").font(.pixel(19)).foregroundStyle(Color.faint)
                }.padding(.horizontal,12).padding(.bottom,8).accessibilityElement(children:.combine).accessibilityIdentifier("progress")
                scene.layoutValue(key: MachineStack.Room.self, value: true)
                let message = Message.shown(s.messages,with: live.show?.stage ?? MachineStage(of: s.state))
                Button { sheet = .messages } label: {
                    HStack { Text(">").foregroundStyle(Color.sea); Text(message); Spacer(); Sprite("book",20) }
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
                    Text(p.limitingText ?? p.away?.text ?? p.overclock.text)
                        .font(.footnote).foregroundStyle(Color.faint).accessibilityIdentifier("status")
                    ForEach(Array(s.notices.enumerated()), id: \.offset) { _, n in NoticeRow(notice:n) }
                }.padding(12)
            }
        }.scrollBounceBehavior(.basedOnSize).rememberOffset($machineOffset)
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
        return Button { tap(.overclock) } label: {
            HStack {
                Sprite("bolt"); Text("OVERCLOCK").font(.pixel(26)); Spacer()
                Text(o.active ? span(o.seconds) + " left" : o.ready ? "Start" : span(o.seconds))
            }.frame(minHeight: 44)
        }.buttonStyle(ArcadeKey(color: o.active ? .sea : o.ready ? .gold : .faint))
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
            NavigationStack {
                Group {
                    if page == .messages { MessageList(messages:s.messages) }
                    else { ScrollView {
                        VStack(alignment:.leading,spacing:14) {
                            if page == .card, let card = s.card { StageCard(card:card) { game.closeCard(); sheet = nil } }
                            else if page == .report, let summary = s.summary { report(summary) }
                            else {
                                Text(stage).font(.pixel(36))
                                Text(p.progress?.text ?? "Final stage").accessibilityIdentifier("goal")
                                Text(p.away?.text ?? "Away production follows this machine’s current limits.").accessibilityIdentifier("away")
                                Text(p.operations.exact + " Operations")
                                Text(p.overclock.text)
                                unlocks
                            }
                        }.padding()
                    }.onWafer() }
                }.toolbar { ToolbarItem(placement:.cancellationAction) { Button("Back") { sheet = nil }.accessibilityIdentifier("back") } }
            }
        }
    }
    // @spec CLI-TIME-011, CLI-NAV-009, CLI-NAV-010, CLI-NAV-023, CLI-NAV-024, CLI-NAV-025, CLI-NAV-031, CLI-BUY-025
    @ViewBuilder func report(_ a: ReturnSummary) -> some View {
        Text("Return report").font(.pixel(32)).foregroundStyle(Color.gold)
        Text("Active · \(a.activeOperations) Operations in \(span(a.activeSeconds))").accessibilityIdentifier("return.active")
        Text("Away · \(a.awayOperations) Operations in \(span(a.awaySeconds)) · \(a.netCycles) net Cycles").accessibilityIdentifier("return.away")
        Text("Capped · \(span(a.cappedSeconds))").accessibilityIdentifier("return.capped")
        if let limit = a.limit { Text(limit) }
        Text("Completed work").font(.pixel(26)).accessibilityIdentifier("return.completed")
        if let steps = a.steps { Text(steps) }
        if let orders = a.effectiveOrders {
            Text("Auto orders · " + orders.descriptionForPlayer).accessibilityIdentifier("return.orders")
            if game.skippedOrders {
                Text("Changes awaiting review were skipped. The saved settings stayed in effect.")
                    .accessibilityIdentifier("orders.skipped")
            }
        }
        ForEach(a.completed + a.orders + (a.overclocks.map { [$0] } ?? []), id:\.self) { Text($0) }
        if missingTarget { Text("This design is no longer available.").accessibilityIdentifier("target.changed") }
        ForEach(a.designs,id:\.self) { id in
            Button("View " + (game.rules?.catalog.name(id) ?? Words.name(id))) {
                let list = p.designs ?? p.sections.first { $0.section == .designs }
                let built = list?.built.contains { $0.item.rawValue == id } == true
                guard built || p.openDesigns.contains(id) else { missingTarget = true; return }
                build.earlyDesigns = true
                build.filter = built ? "built" : "open"
                build.focus(Item(id),in:build.filter)
                game.selectSection(.designs)
                go(.build)
                sheet = nil
            }.buttonStyle(ArcadeKey()).accessibilityIdentifier("return."+id)
        }
        Text(s.status.rawValue).accessibilityIdentifier("return.pending")
    }
    // @spec CLI-UI-007
    private var unlocks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Unlocked").font(.headline)
            ForEach(s.panel.unlocks, id: \.feature) { u in
                VStack(alignment: .leading, spacing: 0) { Text(Words.name(u.feature)); Text(u.source).font(.subheadline).foregroundStyle(Color.faint) }.accessibilityElement(children: .combine)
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
            if let refusal { AccessibilityNotification.Announcement(refusal).post() }
        }
    }
}

/// A number that shows all its digits while it is tapped on.
// @spec CLI-UI-003
struct Figure: View {
    let amount: Amount, style: Font.TextStyle
    @State private var exact = false
    var body: some View {
        Text(exact ? Words.grouped(amount.exact) : amount.short).font(.figure(style)).fixedSize(horizontal: false, vertical: true)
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
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { if let p = research.price { tap(.research(quoted: p.exact)) } } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Research \(research.name), level \(research.level)").font(.headline)
                    if let left = research.running { Text("Next level in \(span(left))").font(.subheadline) }
                    else if let p = research.price { Text("\(p.short) Cycles for \(research.bonus)").font(.subheadline) }
                    else { Text("Highest level reached").font(.subheadline) }
                }
            }
            .buttonStyle(Slab(layer: .output, enabled: research.available)).accessibilityIdentifier("research")
            if let price = research.price {
                Menu {
                    ForEach([1, 2, 5, 10], id: \.self) { times in
                        if let p = Int(price.exact) { Button("While a level costs at most \(Words.grouped(String(p * times))) Cycles") { tap(.repeatOn(ceiling: String(p * times))) } }
                    }
                    if research.repeating != nil { Button("Stop repeating") { tap(.repeatOff) } }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "repeat"); Text(research.repeating.map { "Repeats up to \(Words.grouped($0)) Cycles" } ?? "Repeat automatically"); Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.ink).contentShape(Rectangle())
                }
                .frame(minHeight: 44).accessibilityIdentifier("repeat")
            }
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
            case .stepReached(let what): Text(what).font(.headline).accessibilityLabel(Words.aloud(what)) // @spec CLI-UI-100
            case .updateRequired: text("An update is needed to sync", "Update SILICON in the App Store. You can keep playing until then.")
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func text(_ title: String, _ detail: String) -> some View { Text(title).font(.headline); Text(detail).font(.subheadline).foregroundStyle(Color.faint) }
}
/// A number and its caption are one thing to VoiceOver, read as one sentence.
private struct Said: ViewModifier {
    let id: String, text: String
    func body(content: Content) -> some View { content.accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(text).accessibilityIdentifier(id) }
}
#endif

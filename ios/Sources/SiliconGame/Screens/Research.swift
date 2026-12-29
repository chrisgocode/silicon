#if os(iOS)
import SwiftUI

struct Laboratory: View {
    let game: Game
    @Binding var selected: String?
    @Binding var offset: CGFloat
    let focusRequest: Int
    @AccessibilityFocusState private var capacityFocused: Bool
    let moving: Bool, plan: () -> Void, tap: (Tap) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @State private var offered: Research?
    @State private var changed = false
    @State private var starting = false
    var p: Panel { game.screen.panel }
    var free: Int { max(0,p.labs-p.running.count) }
    // @spec CLI-LAB-001, CLI-LAB-002, CLI-LAB-003, CLI-LAB-004, CLI-LAB-005, CLI-LAB-006, CLI-LAB-008, CLI-LAB-009, CLI-PIC-061
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:6) {
                LoopArt(key:"lab",playing:moving).aspectRatio(180/46,contentMode:.fit)
                    .accessibilityElement(children:.ignore).accessibilityLabel(moving ? "Lab" : "Lab, still").accessibilityIdentifier("lab.scene")
                slots
                if let planInfo = p.plan {
                    HStack {
                        Text(planInfo.order.isEmpty ? "Auto research · Off" : planInfo.text).font(.pixel(21)).accessibilityLabel(planInfo.text).accessibilityIdentifier("plan.summary")
                        Spacer()
                        Button("Plan") { plan() }.buttonStyle(ArcadeKey(color:.sea)).accessibilityLabel("Edit research plan").accessibilityIdentifier("plan.edit")
                    }.padding(7).background(Color.raised)
                }
                ForEach(p.projects,id:\.feature) { project in
                    let open = selected == project.feature
                    VStack(spacing: 0) {
                        Button { selected = open ? nil : project.feature; changed = false } label: {
                            HStack {
                                Sprite("lab"); Text(project.name); Spacer()
                                Text("Lv \(project.level)").foregroundStyle(Color.sea)
                                Sprite("arrow",16).rotationEffect(.degrees(open ? 90 : 0))
                            }.padding(10).frame(minHeight:54).contentShape(Rectangle())
                        }.font(.pixel()).accessibilityAddTraits(open ? .isSelected : []).accessibilityIdentifier("research."+project.feature)
                        if open { detail(project) }
                    }.background(Color.deck).border(open ? Color.sea : Color.edge,width:2)
                }
                if let single = p.research, p.projects.isEmpty { ResearchRow(research:single,tap:tap) }
            }.padding(9)
        }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
        .feedback(changed ? "Offer changed. Check this level." : nil, id: "offer.changed") { changed = false }
        .onChange(of:focusRequest,initial:true) { if focusRequest > 0 { capacityFocused = true } }
    }
    /// One tile for each slot, busy or free, so a level that starts or ends moves nothing.
    // @spec CLI-LAB-002, CLI-LAB-009, CLI-LAY-019
    private var slots: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 6), count: size.isAccessibilitySize ? 1 : min(2, max(1, p.labs, p.running.count))), spacing: 6) {
            ForEach(Array(p.running.enumerated()),id:\.offset) { i, job in
                tile("\(job.name) \(job.level)", fineSpan(job.seconds), .sea)
                    .accessibilityIdentifier("job.\(job.feature).\(job.level)")
            }
            ForEach(0..<free,id:\.self) { i in tile("Free slot", " ", .faint).accessibilityLabel("Free slot").accessibilityIdentifier("slot.\(i + 1)") }
        }
        .accessibilityElement(children:.contain).accessibilityLabel("\(p.labs) slots, \(free) free").accessibilityIdentifier("lab.capacity").accessibilityFocused($capacityFocused)
    }
    private func tile(_ name: String, _ time: String, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7)
            Text(time).font(.pixel(19)).accessibilityHidden(time == " ")
        }.font(.pixel(21)).foregroundStyle(hue).padding(8).frame(maxWidth: .infinity, alignment: .leading).background(Color.raised)
            .accessibilityElement(children: .combine)
    }
    // @spec CLI-LAB-006, CLI-LAB-007, CLI-UI-103
    func detail(_ r: Research) -> some View {
        let reason = free == 0 ? "Slots busy" : r.price == nil ? "Highest level" : r.available ? nil : "Need more Cycles"
        return VStack(alignment:.leading,spacing:6) {
            Text("Level \(r.nextLevel)").foregroundStyle(Color.sea).accessibilityLabel("\(r.name), level \(r.nextLevel)").accessibilityIdentifier("project."+r.feature)
            Text(r.effect?.text() ?? r.bonus).accessibilityIdentifier("project.effect")
            HStack(spacing: 5) {
                Sprite("coin", 18); Text(r.price?.short ?? "—").accessibilityLabel((r.price?.spoken ?? "No") + " Cycles").accessibilityIdentifier("project.price")
                Sprite("clock", 18).padding(.leading, 12); Text(fineSpan(r.seconds ?? 0)).accessibilityIdentifier("project.duration")
            }
            Button {
                defer { offered = nil }
                let old = offered ?? r
                guard old.price == r.price, old.seconds == r.seconds, old.effect == r.effect, old.nextLevel == r.nextLevel,
                      old.available == r.available, let price = r.price else { changed = true; return }
                guard !starting else { return }
                starting = true
                Task {
                    defer { starting = false }
                    let outcome = await game.tap(.research(r.feature,quoted:price.exact),checking:.project(old))
                    changed = outcome != .saved
                }
            } label: { Text(reason ?? "Start").frame(maxWidth: .infinity) }
                .buttonStyle(ArcadeKey(color:reason == nil ? .sea : .faint,filled:reason == nil,onPress:{ offered = r })).disabled(starting || reason != nil)
                .accessibilityLabel(reason.map { "Start. " + $0 } ?? "Start").accessibilityIdentifier("project.start")
        }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What a value is now and what it would be. VoiceOver reads the whole sentence.
// @spec CLI-UI-089
struct ChangeRow: View {
    let change: Change
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 6))
        layout {
            Text(change.name).foregroundStyle(Color.faint)
            if !size.isAccessibilitySize { Spacer(minLength: 0) }
            HStack(spacing: 6) { Text(change.was); Sprite("arrow", 14); Text(change.now).foregroundStyle(Color.sea) }
        }.font(.pixel(20)).accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(change.text)
    }
}
extension OrderSettings {
    var descriptionForPlayer: String {
        let enabled = [parts ? "parts" : nil, upgrades ? "upgrades" : nil, designs ? "designs" : nil].compactMap { $0 }
        return (enabled.isEmpty ? "Off" : enabled.joined(separator:", ")) + " · Keep " + Words.percent(reserveBps)
    }
}

struct Board: View {
    let game: Game, tree: SkillTree
    @Binding var selected: Item?
    @Binding var editing: Bool
    @Binding var offset: CGFloat
    let openProject: (String) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) var size
    @State private var discarding = false
    @State private var fork: SkillRow?
    @State private var pressedPlan: Rearranging?
    @State private var confirming = false
    @State private var revision: String?
    @State private var problem: String?
    var skills: [SkillRow] { tree.branches.flatMap(\.places).flatMap(\.skills) }
    var orders: OrdersPanel? { tree.branches.compactMap(\.orders).first }
    private var boardMessage: String? {
        if editing && game.orderWriteFailed { return "Orders not saved. Check storage and retry." }
        return revision ?? problem ?? tree.message
    }
    private var boardMessageID: String {
        if editing && game.orderWriteFailed { return "orders.error" }
        return revision == nil ? "offer.changed" : "rebuild.changed"
    }
    let hues: [Color] = [.sky,.gold,.sea,.violet]
    var body: some View {
        VStack(spacing:0) {
            GeometryReader { area in
                ScrollView {
                    VStack(spacing:6) {
                        if editing, let orders { editor(orders) }
                        else {
                            if let next = tree.next { Text(next).font(.pixel(18)).foregroundStyle(Color.faint).accessibilityIdentifier("tree.next") }
                            if !size.isAccessibilitySize && area.size.width >= 320 && area.size.height >= 540 && tree.branches.count == 4 && tree.branches.allSatisfy({ $0.places.flatMap(\.skills).count <= 6 }) {
                                graph
                            } else { list }
                            if let plan = tree.rearranging { rebuild(plan) }
                            else {
                                // Above the detail, whose height differs from skill to skill.
                                HStack {
                                    if tree.canRearrange { Button("Rearrange") { game.rearrange() }.accessibilityIdentifier("rearrange") }
                                    if orders != nil { Button("Auto orders") { editing = true }.accessibilityIdentifier("orders.edit") }
                                }.buttonStyle(ArcadeKey(color:.violet,filled:false))
                                if let row = skills.first(where:{ $0.item == selected }) { detail(row) }
                            }
                        }
                    }.padding(.horizontal,6).padding(.vertical,4)
                }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
            }
        }
        .feedback(boardMessage, id: boardMessageID) { problem = nil; revision = nil }
        .onChange(of:orders == nil) { if orders == nil { editing = false } }
        .ask("Discard rebuild?", $discarding, [Answer("Keep editing", "keepEditing"), Answer("Discard", "discard", .danger) { game.stopRearranging() }])
    }
    // @spec CLI-TREE-007, CLI-TREE-008, CLI-TREE-010, CLI-TREE-011
    var graph: some View {
        VStack(spacing: 2) {
            captions(0..<2)
            GeometryReader { proxy in
                let center = CGPoint(x: proxy.size.width/2, y: proxy.size.height/2)
                ZStack {
                    ForEach(Array(tree.branches.enumerated()),id:\.element.id) { index,branch in
                        quarter(branch,index,center)
                    }
                    Sprite("chip",38).background(Color.raised).border(Color.gold,width:2)
                        .accessibilityElement().accessibilityLabel("Processor").accessibilityIdentifier("tree.processor").position(center)
                }
            }.frame(height: 324)
            captions(2..<4)
        }.padding(.vertical, 3).background(Color.deck)
            .accessibilityElement(children:.contain).accessibilityIdentifier("tree.board")
    }
    // Keep the captions outside the node grid so both lines can grow with Dynamic Type.
    // @spec CLI-UI-085, CLI-UI-087
    func captions(_ indices: Range<Int>) -> some View {
        HStack(spacing: 4) {
            ForEach(indices, id: \.self) { i in
                let branch = tree.branches[i]
                VStack(spacing: 0) {
                    if i >= 2, let fork = branch.places.last?.heading { Text(fork).font(.pixel(16)) }
                    Text(branch.name).font(.pixel(18)).accessibilityLabel("\(branch.name), \(branch.learned) learned")
                        .accessibilityValue(branch.canLearn ? "You can learn a skill here" : "")
                        .accessibilityIdentifier("count." + branch.id)
                    if i < 2, let fork = branch.places.last?.heading { Text(fork).font(.pixel(16)) }
                }.foregroundStyle(hues[i]).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    func quarter(_ branch: SkillBranch,_ i:Int,_ center:CGPoint) -> some View {
        let dx:CGFloat = i%2 == 0 ? -1 : 1, dy:CGFloat = i<2 ? -1 : 1
        let coords = [(51,28),(118,28),(118,82),(51,82),(26,137),(91,137)]
        let points = coords.map { CGPoint(x:center.x+dx*CGFloat($0.0)*center.x/160,y:center.y+dy*CGFloat($0.1)) }
        let nodes = branch.places.flatMap(\.skills)
        return ZStack {
            ForEach(Array(nodes.enumerated()),id:\.element.item) { j,row in
                let from = j == 0 ? center : points[min(3,j-1)], to = points[j]
                let ready = j == 0 || nodes[min(3,j-1)].standing == .learned
                Path { path in
                    path.move(to:from)
                    if j == 0 { path.addLine(to:CGPoint(x:center.x+dx*26,y:center.y)); path.addLine(to:CGPoint(x:center.x+dx*26,y:to.y)) }
                    if j >= 4 { path.addLine(to:CGPoint(x:from.x,y:from.y+dy*27)); path.addLine(to:CGPoint(x:to.x,y:from.y+dy*27)) }
                    path.addLine(to:to)
                }.stroke(ready ? hues[i] : Color.edge,style:StrokeStyle(lineWidth:3,dash:ready ? [4,3] : []))
                .allowsHitTesting(false)
                node(row,hues[i],j+i*6).position(to).zIndex(1)
            }
        }
    }
    // @spec CLI-TREE-009, CLI-UI-085, CLI-UI-086, CLI-UI-087, CLI-UI-107
    @ViewBuilder var list: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(tree.branches,id:\.id) { b in
                    Button { game.show(branch:b.id) } label: { HStack(spacing: 4) { Text("\(b.name) \(b.learned)"); Sprite("check", 16) } }
                        .buttonStyle(ArcadeKey(color:.violet,filled:b.id == tree.open))
                        .accessibilityLabel(b.spoken).accessibilityIdentifier("branch."+b.id)
                        .accessibilityAddTraits(b.id == tree.open ? .isSelected : [])
                }
            }
        }
        if let b = tree.branches.first(where:{ $0.id == tree.open }) {
            ForEach(Array(b.places.enumerated()), id: \.offset) { _, place in
                if let heading = place.heading {
                    Text(heading).font(.pixel()).foregroundStyle(Color.violet).accessibilityAddTraits(.isHeader)
                }
                ForEach(place.skills, id: \.item) { node($0,.violet,nil) }
            }
        }
    }
    func node(_ row:SkillRow,_ hue:Color,_ index:Int?) -> some View {
        let marked = tree.rearranging?.marked.contains(row.item) ?? (row.standing == .learned)
        let key = (tree.rearranging == nil ? "skill." : "mark.") + row.item.rawValue
        let art = ["chip","grid","ram","up","twin","wave","clock","fire","moon","battery","night","bolt","flask","book","lab","tune","fast","crystal","bot","loop","link","gear","target","star"]
        return Button {
            if tree.rearranging != nil { revision = nil; game.mark(row.item) }
            selected = row.item; problem = nil; fork = nil
        } label: {
            HStack {
                if let index { Sprite(art[index],26).opacity(row.standing == .needsAbove ? 0.52 : 1) }
                else { Text(row.name); Spacer(); if marked { Sprite("check", 20) } else { Text(String(row.cost)) } }
            }.font(.pixel()).padding(.horizontal,5).frame(minWidth:44,minHeight:44)
                .background(marked ? hue.opacity(0.42) : Color.raised).background(Color.deck).contentShape(Rectangle())
                .border(selected == row.item ? Color.ink : row.standing == .needsAbove ? Color.edge : hue,width:selected == row.item ? 4 : 2)
                .overlay(alignment:.bottomTrailing) { if marked && index != nil { Sprite("check", 16).background(Color.shade) } }
        }.accessibilityIdentifier(key).accessibilityLabel(row.spoken).accessibilityAddTraits((tree.rearranging == nil ? selected == row.item : marked) ? .isSelected : [])
    }
    // @spec CLI-TREE-012, CLI-TREE-013, CLI-TREE-014, CLI-TREE-020, CLI-UI-091
    func detail(_ row:SkillRow) -> some View {
        VStack(alignment:.leading,spacing:3) {
            HStack {
                Text(row.name).font(.pixel(25)).foregroundStyle(Color.violet)
                Spacer()
                if row.standing != .learned {
                    Button("Learn · \(row.cost)") {
                        if row.question != nil { fork = row } else { learn(row) }
                    }.buttonStyle(ArcadeKey(color:.violet,filled:row.standing == .available))
                        .disabled(row.standing != .available).accessibilityIdentifier("learn."+row.item.rawValue)
                }
            }
            Text(row.about).font(.pixel(21))
            Text(row.status).font(.pixel(21)).foregroundStyle(Color.gold).accessibilityIdentifier("skill.detail")
            ForEach(row.changes,id:\.value) { ChangeRow(change: $0) }
            if row.standing == .needsAbove, let branch = tree.branches.first(where:{ $0.places.flatMap(\.skills).contains(row) }),
               let prior = branch.places.flatMap(\.skills).first(where:{ $0.standing != .learned }) {
                Button("Inspect " + prior.name) { selected = prior.item }.accessibilityIdentifier("prerequisite."+prior.item.rawValue).buttonStyle(ArcadeKey())
            }
            if case .needsFirst = row.standing, case .skills(let book) = game.rules?.catalog,
               let skill = book.tree.flatMap(\.places).joined().first(where:{ $0.item == row.item.rawValue }),
               skill.effects.contains(where:{ $0.raises == "projects" }),
               let project = game.screen.panel.projects.first {
                Button("Inspect " + project.name + " in Lab") { openProject(project.feature) }
                    .buttonStyle(ArcadeKey(color:.sea)).accessibilityIdentifier("prerequisite.project")
            }
        }.padding(9).frame(maxWidth: .infinity, alignment: .leading).background(Color.raised)
            .ask("Learn " + row.name + "?", Binding { fork != nil } set: { if !$0 { fork = nil } }, detail: fork.map { ($0.question ?? "") + " Costs " + Words.insights($0.cost) }, detailID: "fork.summary",
                 (fork.map { chosen in [Answer("Learn", "fork.confirm") { learn(chosen) }] } ?? []) + [Answer("Cancel", "cancel", .other)])
    }
    func learn(_ row:SkillRow) {
        guard skills.contains(row) else { problem = "The offer changed. Check again."; return }
        Task { if case .refused(let message) = await game.tap(.learn(row.item,quoted:row.cost),checking:.skill(row)) { problem = message } }
    }
    // @spec CLI-TREE-016, CLI-UI-092, CLI-UI-094, CLI-UI-095
    func rebuild(_ p:Rearranging) -> some View {
        VStack {
            HStack {
                Button("Cancel") { discarding = true }.accessibilityIdentifier("rebuild.cancel")
                Button("Rebuild") {
                    defer { pressedPlan = nil }
                    guard !confirming, pressedPlan == nil || pressedPlan == p else {
                        problem = "Preview changed. Check the revised skills."
                        return
                    }
                    confirming = true
                    Task {
                        defer { confirming = false }
                        let outcome = await game.confirmRebuild()
                        if let new = game.screen.tree?.rearranging, new != p {
                            let removed = p.marked.subtracting(new.marked).map { game.rules?.catalog.name($0.rawValue) ?? Words.name($0.rawValue) }
                            revision = removed.isEmpty ? "Preview changed. Review it again." : "Unavailable now · " + removed.sorted().joined(separator:", ")
                            return
                        }
                        switch outcome {
                        case .saved: problem = nil
                        case .refused(let why): problem = why
                        case .notSaved: problem = "Rebuild not saved. Check storage and retry."
                        case .priceChanged: problem = "The cost changed. Review the preview."
                        }
                    }
                }.buttonStyle(ArcadeKey(color:.violet,onPress:{ pressedPlan = p })).disabled(!p.ready || confirming).accessibilityIdentifier("rebuild.confirm")
            }.buttonStyle(ArcadeKey(color:.violet))
            Text("Refund · " + Words.insights(game.screen.state.skills.reduce(0) { $0 + $1.cost })).accessibilityIdentifier("rebuild.refund")
            Text(Words.insights(p.left) + " left").accessibilityIdentifier("rebuild.remaining")
            let lost = game.screen.state.skills.filter { !p.marked.contains(Item($0.item)) }
            if !lost.isEmpty {
                Text("Removed · " + lost.map { game.rules?.catalog.name($0.item) ?? Words.name($0.item) }.joined(separator:", "))
                if lost.contains(where:{ $0.item == "orders" }) { Text("Automatic orders will stop.") }
            }
            if let why = p.why { Text(why) }
            ForEach(p.changes,id:\.value) { change in
                ChangeRow(change: change).accessibilityIdentifier("rebuild." + (change.value == .operations ? "rate" : change.value.rawValue))
            }
        }
    }
    // @spec CLI-EDIT-013, CLI-EDIT-021, CLI-EDIT-022, CLI-EDIT-026, CLI-EDIT-027
    func editor(_ panel:OrdersPanel) -> some View {
        let displayed = game.orderBase
        let retry = game.orderWriteFailed, review = game.reviewOrders
        return VStack(alignment:.leading,spacing:12) {
            OrdersView(orders:panel,change:game.change)
            Button(retry ? "Retry" : review ? "Apply" : "Done") {
                Task {
                    if review { await game.applyOrders(against:displayed) } else { await game.saveOrders() }
                    if !game.reviewOrders { editing = false }
                }
            }.buttonStyle(ArcadeKey(color:.violet)).accessibilityIdentifier(retry ? "orders.retry" : review ? "orders.apply" : "orders.done")
            // Below the button, so a draft that needs review does not move it.
            if review {
                if let current = displayed?.settings {
                    Text("Current · " + current.descriptionForPlayer).accessibilityIdentifier("orders.current")
                }
                Text("Proposed · " + panel.settings.descriptionForPlayer).accessibilityIdentifier("orders.proposed")
                Button("Discard") { game.discardOrders(); editing = false }.buttonStyle(ArcadeKey(color:.danger,filled:false)).accessibilityIdentifier("discard")
            }
        }.padding(10).disabled(game.savingOrders != nil)
    }
}
#endif

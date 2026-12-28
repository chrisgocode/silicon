#if os(iOS)
import SwiftUI

struct Laboratory: View {
    let game: Game
    @Binding var selected: String?
    @Binding var offset: CGFloat
    let focusRequest: Int
    @AccessibilityFocusState private var capacityFocused: Bool
    let moving: Bool, plan: () -> Void, tap: (Tap) -> Void
    @State private var help = false
    @State private var offered: Research?
    @State private var changed = false
    @State private var starting = false
    var p: Panel { game.screen.panel }
    var free: Int { max(0,p.labs-p.running.count) }
    // @spec CLI-LAB-001, CLI-LAB-002, CLI-LAB-003, CLI-LAB-004, CLI-LAB-005, CLI-LAB-006, CLI-LAB-008, CLI-LAB-009, CLI-PIC-061
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Rail(text:"Lab",icon:"flask",hue:.sea)
                Text("\(p.labs) slots · \(free) free").font(.pixel(20)).accessibilityIdentifier("lab.capacity").accessibilityFocused($capacityFocused)
                Button("?") { help.toggle() }.buttonStyle(ArcadeKey(color:.sea,filled:false)).accessibilityIdentifier("lab.help")
            }.background(Color.deck)
            ScrollView {
                VStack(alignment:.leading,spacing:6) {
                    LoopArt(key:"lab",playing:moving).aspectRatio(180/46,contentMode:.fit)
                        .accessibilityElement(children:.ignore).accessibilityLabel(moving ? "Lab" : "Lab, still").accessibilityIdentifier("lab.scene")
                    if help { Text("Inspect any project. Start spends Cycles and occupies a slot until the simulation finishes that level.") }
                    ForEach(p.running,id:\.spoken) { job in
                        Text("\(job.name) \(job.level)  ·  \(fineSpan(job.seconds))").font(.pixel()).foregroundStyle(Color.sea)
                            .accessibilityIdentifier("job.\(job.feature).\(job.level)")
                    }
                    if let planInfo = p.plan {
                        HStack {
                            Text(planInfo.text).font(.callout).accessibilityIdentifier("plan.summary")
                            Spacer()
                            Button("Plan") { plan() }.buttonStyle(ArcadeKey(color:.sea)).accessibilityIdentifier("plan.edit")
                        }.padding(7).background(Color.raised)
                    }
                    ForEach(p.projects,id:\.feature) { project in
                        Button { selected = project.feature; changed = false } label: {
                            HStack {
                                Sprite("lab"); Text(project.name); Spacer()
                                Text("Lv \(project.level)").foregroundStyle(Color.sea)
                                Sprite("arrow",16)
                            }.padding(10).frame(minHeight:54).background(Color.deck)
                                .border(selected == project.feature ? Color.sea : Color.edge,width:2)
                        }.font(.pixel()).accessibilityIdentifier("research."+project.feature)
                        if selected == project.feature { detail(project) }
                    }
                    if let single = p.research, p.projects.isEmpty { ResearchRow(research:single,tap:tap) }
                }.padding(9)
            }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
        }
        .onChange(of:focusRequest,initial:true) { if focusRequest > 0 { capacityFocused = true } }
    }
    // @spec CLI-LAB-006, CLI-LAB-007, CLI-UI-103
    func detail(_ r: Research) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Text("\(r.name) · Level \(r.nextLevel)").font(.pixel(24)).accessibilityIdentifier("project."+r.feature)
            Text(r.effect?.text() ?? r.bonus).accessibilityIdentifier("project.effect")
            Text((r.price?.short ?? "—") + " Cycles").accessibilityIdentifier("project.price")
            Text(fineSpan(r.seconds ?? 0)).accessibilityIdentifier("project.duration")
            if free == 0 || !r.available {
                Text(free == 0 ? "All slots are busy. Wait for a project to finish." :
                     r.price == nil ? "No more levels available." : "You need more Cycles to start this level.")
                    .foregroundStyle(Color.gold).accessibilityIdentifier("project.reason")
            }
            if changed { Text("Offer changed. Review this level.").accessibilityIdentifier("offer.changed") }
            Button("Start") {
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
            }.buttonStyle(ArcadeKey(color:.sea,filled:r.available,onPress:{ offered = r })).disabled(starting || !r.available || free == 0)
                .accessibilityIdentifier("project.start")
        }.padding()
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
    @State private var help = false
    @State private var discarding = false
    @State private var fork: SkillRow?
    @State private var pressedPlan: Rearranging?
    @State private var confirming = false
    @State private var revision: String?
    @State private var problem: String?
    var skills: [SkillRow] { tree.branches.flatMap(\.places).flatMap(\.skills) }
    var orders: OrdersPanel? { tree.branches.compactMap(\.orders).first }
    let hues: [Color] = [.sky,.gold,.sea,.violet]
    var body: some View {
        VStack(spacing:2) {
            HStack {
                if !size.isAccessibilitySize { Rail(text:"Skills",icon:"tree",hue:.violet) }
                Text(Words.insights(tree.insights)).font(.pixel()).lineLimit(1).minimumScaleFactor(0.5).accessibilityIdentifier("tree.insights")
                Button("?") { help.toggle() }.buttonStyle(ArcadeKey(color:.violet,filled:false)).accessibilityIdentifier("skills.help")
            }.frame(maxWidth:.infinity).background(Color.deck)
            GeometryReader { area in
                ScrollView {
                    VStack(spacing:6) {
                        if help {
                            // @spec CLI-TREE-017
                            Text(Words.insights(tree.insights)).accessibilityIdentifier("help.insights")
                            Text("Follow tracks from the processor. Inspect a node to see its cost and effect.")
                        }
                        if let problem = problem ?? tree.message { Text(problem).foregroundStyle(Color.gold).accessibilityIdentifier("offer.changed") }
                        if editing, let orders { editor(orders) }
                        else {
                            if let next = tree.next { Text(next).font(.pixel(18)).foregroundStyle(Color.faint).accessibilityIdentifier("tree.next") }
                            if !size.isAccessibilitySize && area.size.width >= 320 && area.size.height >= 540 && tree.branches.count == 4 && tree.branches.allSatisfy({ $0.places.flatMap(\.skills).count <= 6 }) {
                                graph
                            } else { list }
                            if let plan = tree.rearranging { rebuild(plan) }
                            else {
                                if let row = skills.first(where:{ $0.item == selected }) { detail(row) }
                                HStack {
                                    if tree.canRearrange { Button("Rearrange") { game.rearrange() }.accessibilityIdentifier("rearrange") }
                                    if orders != nil { Button("Auto orders") { editing = true }.accessibilityIdentifier("orders.edit") }
                                }.buttonStyle(ArcadeKey(color:.violet,filled:false))
                            }
                        }
                    }.padding(.horizontal,6)
                }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
            }
        }
        .onChange(of:orders == nil) { if orders == nil { editing = false } }
        .confirmationDialog("Discard rebuild?",isPresented:$discarding) {
            Button("Discard",role:.destructive) { game.stopRearranging() }.accessibilityIdentifier("discard")
        }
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
                    Text("\(branch.name) · \(branch.learned) learned").font(.pixel(18))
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
                    Button("\(b.name) · \(b.learned) ✓") { game.show(branch:b.id) }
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
                else { Text(row.name); Spacer(); Text(marked ? "✓" : String(row.cost)) }
            }.font(.pixel()).padding(.horizontal,5).frame(minWidth:44,minHeight:44)
                .background(marked ? hue.opacity(0.42) : Color.raised).background(Color.deck).contentShape(Rectangle())
                .border(selected == row.item ? Color.ink : row.standing == .needsAbove ? Color.edge : hue,width:selected == row.item ? 4 : 2)
                .overlay(alignment:.bottomTrailing) { if marked { Text("✓").font(.caption.bold()).background(Color.shade) } }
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
            Text(row.about).font(.callout)
            Text(row.status).font(.callout).foregroundStyle(Color.gold).accessibilityIdentifier("skill.detail")
            ForEach(row.changes,id:\.value) { Text($0.text).font(.caption) }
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
            if let fork {
                Text((fork.question ?? "") + " Costs " + Words.insights(fork.cost)).accessibilityIdentifier("fork.summary")
                Button("Confirm") { learn(fork); self.fork = nil }.buttonStyle(ArcadeKey()).accessibilityIdentifier("fork.confirm")
            }
        }.padding(9).background(Color.raised)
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
            if let revision { Text(revision).foregroundStyle(Color.gold).accessibilityIdentifier("rebuild.changed") }
            Text("Refund · " + Words.insights(game.screen.state.skills.reduce(0) { $0 + $1.cost })).accessibilityIdentifier("rebuild.refund")
            Text(Words.insights(p.left) + " left").accessibilityIdentifier("rebuild.remaining")
            let lost = game.screen.state.skills.filter { !p.marked.contains(Item($0.item)) }
            if !lost.isEmpty {
                Text("Removed · " + lost.map { game.rules?.catalog.name($0.item) ?? Words.name($0.item) }.joined(separator:", "))
                if lost.contains(where:{ $0.item == "orders" }) { Text("Automatic orders will stop.") }
            }
            if let why = p.why { Text(why) }
            ForEach(p.changes,id:\.value) { change in
                Text(change.text).font(.callout).accessibilityIdentifier("rebuild." + (change.value == .operations ? "rate" : change.value.rawValue))
            }
        }
    }
    // @spec CLI-EDIT-013, CLI-EDIT-021, CLI-EDIT-022, CLI-EDIT-026, CLI-EDIT-027
    func editor(_ panel:OrdersPanel) -> some View {
        let displayed = game.orderBase
        let retry = game.orderWriteFailed, review = game.reviewOrders
        return VStack(alignment:.leading,spacing:12) {
            OrdersView(orders:panel,change:game.change)
            if review {
                if retry {
                    Text("Orders weren’t saved. Check storage and try again.").accessibilityIdentifier("orders.error")
                }
                Text("Review changes").accessibilityIdentifier("orders.review")
                if let current = displayed?.settings {
                    Text("Current · " + current.descriptionForPlayer).accessibilityIdentifier("orders.current")
                }
                Text("Proposed · " + panel.settings.descriptionForPlayer).accessibilityIdentifier("orders.proposed")
                Button("Discard") { game.discardOrders(); editing = false }.accessibilityIdentifier("discard")
            }
            Button(retry ? "Retry" : review ? "Apply" : "Done") {
                Task {
                    if review { await game.applyOrders(against:displayed) } else { await game.saveOrders() }
                    if !game.reviewOrders { editing = false }
                }
            }.buttonStyle(ArcadeKey(color:.violet)).accessibilityIdentifier(retry ? "orders.retry" : review ? "orders.apply" : "orders.done")
        }.padding(10).disabled(game.savingOrders != nil)
    }
}
#endif

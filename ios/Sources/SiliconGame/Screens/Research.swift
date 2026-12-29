#if os(iOS)
import SwiftUI

struct Laboratory: View {
    let game: Game
    /// The project that another page pointed at.
    @Binding var selected: String?
    @Binding var offset: CGFloat
    let focusRequest: Int
    @AccessibilityFocusState private var capacityFocused: Bool
    let moving: Bool, plan: () -> Void, openSkill: (Item) -> Void, tap: (Tap) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @State private var offered: Research?
    @State private var problem: String?
    @State private var starting: String?
    @State private var started: [String: Int] = [:]
    var p: Panel { game.screen.panel }
    var free: Int { max(0,p.labs-p.running.count) }
    private func columns(_ count: Int) -> [GridItem] { Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8, alignment: .top), count: size.isAccessibilitySize ? 1 : count) }
    // @spec CLI-LAB-001, CLI-LAB-002, CLI-LAB-003, CLI-LAB-004, CLI-LAB-005, CLI-LAB-006, CLI-LAB-008, CLI-LAB-009, CLI-PIC-061
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:8) {
                LoopArt(key:"lab",playing:moving).aspectRatio(180/46,contentMode:.fit)
                    .accessibilityElement(children:.ignore).accessibilityLabel(moving ? "Lab" : "Lab, still").accessibilityIdentifier("lab.scene")
                slots
                if let planInfo = p.plan {
                    Ends {
                        Text(Brief.plan(planInfo, p.projects)).font(.pixel(21)).accessibilityLabel(planInfo.text).accessibilityIdentifier("plan.summary")
                    } end: {
                        // @spec CLI-UI-119
                        if planInfo.locked, let skill = planInfo.needs {
                            Button("Needs " + skill.name) { openSkill(skill.item) }.buttonStyle(ArcadeKey(color:.violet,filled:false)).accessibilityIdentifier("plan.skill")
                        } else {
                            Button("Plan") { plan() }.buttonStyle(ArcadeKey(color:.sea,filled:false)).accessibilityLabel("Edit research plan").accessibilityIdentifier("plan.edit")
                        }
                    }.padding(.leading, 10).background(Color.deck).border(Color.edge, width: 2)
                }
                LazyVGrid(columns: columns(2), spacing: 8) { ForEach(p.projects,id:\.feature) { card($0) } }
                if let single = p.research, p.projects.isEmpty { ResearchRow(research:single,tap:tap) }
            }.page()
        }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
        .feedback(problem, id: "offer.changed") { problem = nil }
        .onChange(of:focusRequest,initial:true) { if focusRequest > 0 { capacityFocused = true } }
    }
    /// One tile for each slot, busy or free, so a level that starts or ends moves nothing.
    // @spec CLI-LAB-002, CLI-LAB-009, CLI-LAY-019
    private var slots: some View {
        LazyVGrid(columns: columns(min(2, max(1, p.labs, p.running.count))), spacing: 8) {
            ForEach(0..<(p.running.count + free), id: \.self) { i in
                if i < p.running.count {
                    let job = p.running[i]
                    slot("\(job.name) \(job.level)", fineSpan(job.seconds), .sea).accessibilityIdentifier("job.\(job.feature).\(job.level)")
                } else { slot("Free", " ", .faint).accessibilityIdentifier("slot.\(i - p.running.count + 1)") }
            }
        }
        .accessibilityElement(children:.contain).accessibilityLabel("\(p.labs) slots, \(free) free").accessibilityIdentifier("lab.capacity").accessibilityFocused($capacityFocused)
    }
    private func slot(_ name: String, _ time: String, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).lineLimit(1).minimumScaleFactor(0.5)
            Text(time).font(.pixel(19)).accessibilityHidden(time == " ")
        }.font(.pixel(21)).foregroundStyle(hue).padding(8).frame(maxWidth: .infinity, alignment: .leading).background(time == " " ? Color.clear : .raised)
            .overlay { if time == " " { Rectangle().strokeBorder(Color.edge, style: .init(lineWidth: 2, dash: [6, 4])) } }
            .accessibilityElement(children: .combine)
    }
    /// A project with its next level. One tap on the price starts it.
    // @spec CLI-LAB-003, CLI-LAB-006, CLI-LAB-007, CLI-UI-022, CLI-UI-103
    func card(_ r: Research) -> some View {
        let id = r.feature, reason = r.price == nil ? "Max" : free == 0 ? "Busy" : nil
        return VStack(alignment:.leading,spacing:5) {
            HStack(alignment: .top, spacing: 6) {
                Sprite(Art.symbol(id), 21)
                Text(r.name).font(.pixel(22)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if r.price != nil { Text(r.effect.map(Brief.effect) ?? r.brief).font(.pixel(19)).foregroundStyle(Color.sea).accessibilityIdentifier("effect." + id) }
            HStack(spacing: 5) {
                Text("Lv \(r.level)").foregroundStyle(Color.sky).accessibilityIdentifier("level." + id)
                Spacer(minLength: 0)
                if r.price != nil { Sprite("clock", 16); Text(fineSpan(r.seconds ?? 0)).accessibilityLabel("Takes " + Words.fine(r.seconds ?? 0)).accessibilityIdentifier("time." + id) }
            }.font(.pixel(18))
            Button {
                defer { offered = nil }
                let old = offered ?? r
                guard old.price == r.price, old.seconds == r.seconds, old.effect == r.effect, old.nextLevel == r.nextLevel,
                      old.available == r.available, let price = r.price else { problem = Brief.changed; return }
                guard starting == nil else { return }
                starting = id
                Task {
                    defer { starting = nil }
                    switch await game.tap(.research(id,quoted:price.exact),checking:.project(old)) {
                    case .saved: problem = nil; started[id, default: 0] += 1; Knock.key()
                    case .notSaved: problem = Brief.notSaved
                    default: problem = Brief.changed
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    if let reason { Text(reason) } else if let price = r.price { PriceTag(price: price, wait: p.wait(for: price)) }
                }.frame(minHeight: 36)
            }
                .buttonStyle(ArcadeKey(wide:true,onPress:{ offered = $0 ? r : nil })).disabled(reason != nil || !r.available)
                .accessibilityLabel(r.price.map { "Start \(r.name), level \(r.nextLevel), for \($0.spoken) Cycles" } ?? "\(r.name) is at its highest level")
                .accessibilityValue(r.price == nil ? "" : free == 0 ? "Slots busy" : r.available ? "" : PriceTag.spoken(p.wait(for: r.price)))
                .accessibilityIdentifier("start." + id)
        }.padding(9).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color.deck).border(selected == id ? Color.sea : Color.edge,width:2).burst(started[id] ?? 0, .sea)
            .accessibilityElement(children: .contain).accessibilityIdentifier("research." + id).accessibilityAddTraits(selected == id ? .isSelected : [])
    }
}
/// The one project of the first rules, with a price limit for repeating it.
struct ResearchRow: View {
    let research: Research, tap: (Tap) -> Void
    @State private var choosing = false
    private func limits(_ price: Amount) -> [Answer] {
        guard let p = Int(price.exact) else { return [] }
        return [1, 2, 5, 10].map { times in Answer("\(Amount(String(p * times)).short) Cycles", "repeat.\(times)") { tap(.repeatOn(ceiling: String(p * times))) } }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) { Sprite(Art.symbol(research.feature), 21); Text(research.name); Spacer(minLength: 0); Text("Lv \(research.level)").foregroundStyle(Color.sky) }
            Text(research.running.map { "Next level in " + span($0) } ?? research.bonus).font(.pixel(19)).foregroundStyle(Color.sea)
            Button { if let p = research.price { tap(.research(quoted: p.exact)) } } label: {
                HStack(spacing: 4) { if let p = research.price { Sprite("coin", 16); Text(p.short) } else { Text("Max") } }
            }.buttonStyle(ArcadeKey(wide: true)).disabled(!research.available)
                .accessibilityLabel("Research \(research.name), level \(research.level)").accessibilityValue(research.price.map { $0.spoken + " Cycles" } ?? "Highest level").accessibilityIdentifier("research")
            if let price = research.price {
                Button { choosing = true } label: {
                    HStack(spacing: 8) { Sprite("loop", 21); Text(research.repeating.map { "Repeats up to \(Amount($0).short)" } ?? "Repeat") }
                }
                .buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true)).accessibilityIdentifier("repeat")
                .ask("Price limit", $choosing, limits(price) + (research.repeating == nil ? [] : [Answer("Stop repeating", "repeat.off", .danger) { tap(.repeatOff) }]) + [Answer("Cancel", "cancel", .other)])
            }
        }.card()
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
            HStack(spacing: 6) { Text(change.was); Sprite("arrow", 16); Text(change.now).foregroundStyle(Color.sea) }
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
    @State private var learned: Item?
    @State private var lessons = 0
    @State private var pressedPlan: Rearranging?
    @State private var confirming = false
    @State private var revision: String?
    @State private var problem: String?
    var skills: [SkillRow] { tree.branches.flatMap(\.places).flatMap(\.skills) }
    var orders: OrdersPanel? { tree.branches.compactMap(\.orders).first }
    private var boardMessage: String? {
        if editing && game.orderWriteFailed { return Brief.notSaved }
        return revision ?? problem ?? tree.rearranging?.refusal ?? tree.message
    }
    private var boardMessageID: String {
        if editing && game.orderWriteFailed { return "orders.error" }
        if revision != nil { return "rebuild.changed" }
        return problem == nil && tree.rearranging?.refusal != nil ? "mark.refused" : "offer.changed"
    }
    let hues: [Color] = [.sky,.gold,.sea,.violet]
    var body: some View {
        VStack(spacing:0) {
            GeometryReader { area in
                ScrollView {
                    VStack(spacing:6) {
                        if editing, let orders { editor(orders) }
                        else {
                            actions
                            if !size.isAccessibilitySize && area.size.width >= 320 && area.size.height >= 500 && tree.branches.count == 4 && tree.branches.allSatisfy({ $0.places.flatMap(\.skills).count <= 6 }) {
                                graph(min(324, max(272, area.size.height - 268)))
                            } else { list }
                            if let plan = tree.rearranging { rebuild(plan) }
                            else if let row = skills.first(where:{ $0.item == selected }) { detail(row) }
                        }
                    }.padding(8)
                }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
            }
        }
        .feedback(boardMessage, id: boardMessageID) { problem = nil; revision = nil; if tree.rearranging?.refusal != nil { game.forgetRefusal() } }
        .onChange(of:orders == nil) { if orders == nil { editing = false } }
        .ask("Discard changes?", $discarding, [Answer("Keep editing", "keepEditing"), Answer("Discard", "discard", .danger) { game.stopRearranging() }])
    }
    /// Always there and always as tall, so neither the board nor the detail moves when an action appears.
    // @spec CLI-LAY-019, CLI-TREE-011, CLI-UI-085, CLI-UI-092
    @ViewBuilder var actions: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        layout {
            if let plan = tree.rearranging {
                Button("Cancel") { discarding = true }.buttonStyle(ArcadeKey(color:.ink,filled:false)).accessibilityIdentifier("rebuild.cancel")
                if !size.isAccessibilitySize { Spacer(minLength: 0) }
                HStack(spacing: 4) { Text("\(max(0, plan.left)) left"); Sprite("gem", 16) }.foregroundStyle(Color.violet)
                    .accessibilityElement(children: .ignore).accessibilityLabel(Words.insights(plan.left) + " left").accessibilityAddTraits(.isStaticText).accessibilityIdentifier("rebuild.remaining")
                if !size.isAccessibilitySize { Spacer(minLength: 0) }
                confirm(plan)
            } else {
                if let next = tree.next {
                    HStack(spacing: 5) {
                        Text("\(tree.nextBrief) · +\(tree.nextInsights)"); Sprite("gem", 16)
                    }.font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.5)
                        .accessibilityElement(children: .ignore).accessibilityLabel(next).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("tree.next")
                }
                if !size.isAccessibilitySize { Spacer(minLength: 0) }
                if tree.canRearrange { Button("Rearrange") { game.rearrange() }.buttonStyle(ArcadeKey(color:.violet,filled:false)).accessibilityIdentifier("rearrange") }
                if orders != nil { Button("Auto") { editing = true }.buttonStyle(ArcadeKey(color:.violet,filled:false)).accessibilityLabel("Auto orders").accessibilityIdentifier("orders.edit") }
            }
        }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
    // @spec CLI-TREE-007, CLI-TREE-008, CLI-TREE-010, CLI-TREE-011
    func graph(_ height: CGFloat) -> some View {
        VStack(spacing: 2) {
            captions(0..<2)
            GeometryReader { proxy in
                let center = CGPoint(x: proxy.size.width/2, y: proxy.size.height/2)
                ZStack {
                    ForEach(Array(tree.branches.enumerated()),id:\.element.id) { index,branch in
                        quarter(branch,index,center)
                    }
                    Sprite("chip",32).frame(width: 38, height: 38).background(Color.raised).border(Color.gold,width:2)
                        .accessibilityElement().accessibilityLabel("Processor").accessibilityIdentifier("tree.processor").position(center)
                }
            }.frame(height: height)
            captions(2..<4)
        }.padding(.vertical, 3).background(Color.deck)
            .accessibilityElement(children:.contain).accessibilityIdentifier("tree.board")
    }
    // Keep the captions outside the node grid so they can grow with Dynamic Type.
    // @spec CLI-UI-085
    func captions(_ indices: Range<Int>) -> some View {
        HStack(spacing: 4) {
            ForEach(indices, id: \.self) { i in
                let branch = tree.branches[i]
                Text(branch.name).font(.pixel(18))
                    .accessibilityValue("\(branch.learned) learned" + (branch.canLearn ? ". You can learn a skill here" : ""))
                    .accessibilityIdentifier("count." + branch.id)
                    .foregroundStyle(hues[i]).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    func quarter(_ branch: SkillBranch,_ i:Int,_ center:CGPoint) -> some View {
        let dx:CGFloat = i%2 == 0 ? -1 : 1, dy:CGFloat = i<2 ? -1 : 1
        let coords = [(51,28),(118,28),(118,82),(51,82),(26,137),(91,137)]
        let rise = min(1, (center.y - 25) / 137), points = coords.map { CGPoint(x:center.x+dx*CGFloat($0.0)*center.x/160,y:center.y+dy*CGFloat($0.1)*rise) }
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
                        .buttonStyle(Chip(on: b.id == tree.open, color: .violet))
                        .accessibilityLabel(b.spoken).accessibilityIdentifier("branch."+b.id)
                        .accessibilityAddTraits(b.id == tree.open ? .isSelected : [])
                }
            }
        }
        if let b = tree.branches.first(where:{ $0.id == tree.open }) {
            ForEach(Array(b.places.enumerated()), id: \.offset) { _, place in
                // Two skills in one frame are a choice. The detail says what each one locks.
                VStack(spacing: 6) { ForEach(place.skills, id: \.item) { node($0,.violet,nil) } }
                    .padding(place.heading == nil ? 0 : 6).border(place.heading == nil ? Color.clear : Color.violet, width: 2)
                    .accessibilityElement(children: .contain).accessibilityLabel(place.heading ?? "")
            }
        }
    }
    /// Lit when it is learned or can be learned now. One that costs too much yet only shows the color of its branch.
    // @spec CLI-TREE-008, CLI-TREE-013
    func node(_ row:SkillRow,_ hue:Color,_ index:Int?) -> some View {
        let marked = tree.rearranging?.marked.contains(row.item) ?? (row.standing == .learned)
        let key = (tree.rearranging == nil ? "skill." : "mark.") + row.item.rawValue
        let art = ["chip","grid","ram","up","twin","wave","clock","fire","moon","battery","night","bolt","flask","book","lab","tune","fast","crystal","bot","loop","link","gear","target","star"]
        let buyable = tree.rearranging == nil && row.standing == .available
        let near = switch row.standing { case .missing, .needsFirst: true; default: false }
        let lit = marked || buyable || tree.rearranging != nil && row.standing != .needsAbove
        return Button {
            if tree.rearranging != nil { revision = nil; game.mark(row.item) }
            selected = row.item; problem = nil; fork = nil
        } label: {
            HStack {
                if let index { Sprite(art[index],26).opacity(lit ? 1 : 0.52) }
                else { Text(row.name).multilineTextAlignment(.leading); Spacer(); if marked { Sprite("check", 21) } else { Text(String(row.cost)); Sprite("gem", 16) } }
            }.font(.pixel()).padding(.horizontal,5).frame(minWidth:44,minHeight:44)
                .background(marked ? hue.opacity(0.42) : Color.raised).background(Color.deck).contentShape(Rectangle())
                .border(selected == row.item ? Color.ink : lit ? hue : near ? hue.opacity(0.45) : Color.edge,width:selected == row.item ? 4 : 2)
                .overlay(alignment:.bottomTrailing) { if marked && index != nil { Sprite("check", 16).background(Color.shade) } }
                .overlay(alignment:.topTrailing) { if buyable && index != nil { Plus(side: 14) } }
                .burst(learned == row.item ? lessons : 0, hue)
        }.accessibilityIdentifier(key).accessibilityLabel(row.spoken).accessibilityAddTraits((tree.rearranging == nil ? selected == row.item : marked) ? .isSelected : [])
    }
    // @spec CLI-TREE-012, CLI-TREE-013, CLI-TREE-014, CLI-TREE-020, CLI-UI-091
    func detail(_ row:SkillRow) -> some View {
        VStack(alignment:.leading,spacing:4) {
            HStack {
                Text(row.name).font(.pixel(25)).foregroundStyle(Color.violet).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                switch row.standing {
                case .learned: Sprite("check", 32).frame(width: 44, height: 44).accessibilityElement().accessibilityLabel("Learned").accessibilityIdentifier("learned." + row.item.rawValue)
                case .needsAbove:
                    if let prior = missing(before: row) {
                        Button("Needs " + prior.name) { selected = prior.item }.accessibilityIdentifier("prerequisite."+prior.item.rawValue).buttonStyle(ArcadeKey(color: .sky, filled: false))
                    }
                default:
                    Button { if row.question != nil { fork = row } else { learn(row) } } label: { HStack(spacing: 4) { Text("Learn · \(row.cost)"); Sprite("gem", 16) } }
                        .buttonStyle(ArcadeKey(color:.violet))
                        .disabled(row.standing != .available).accessibilityLabel("Learn for " + Words.insights(row.cost)).accessibilityIdentifier("learn."+row.item.rawValue)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(row.brief).font(.pixel(21)).accessibilityLabel(row.about)
                if let state = Brief.state(row, name) { Text(state).font(.pixel(21)).foregroundStyle(Color.gold) }
            }.accessibilityElement(children: .ignore).accessibilityLabel(([row.about, row.status, row.note].compactMap { $0 } + [row.question].compactMap { $0 }).joined(separator: ". ")).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("skill.detail")
            ForEach(row.changes,id:\.value) { ChangeRow(change: $0) }
            if case .needsFirst = row.standing, case .skills(let book) = game.rules?.catalog,
               let skill = book.tree.flatMap(\.places).joined().first(where:{ $0.item == row.item.rawValue }),
               skill.effects.contains(where:{ $0.raises == "projects" }),
               let project = game.screen.panel.projects.first {
                Button(project.name + " in Lab") { openProject(project.feature) }
                    .buttonStyle(ArcadeKey(color:.sea,filled:false)).accessibilityIdentifier("prerequisite.project")
            }
        }.card(.violet)
            .ask("Learn " + row.name + "?", Binding { fork != nil } set: { if !$0 { fork = nil } }, detail: fork.map { "Locks \(names($0.forfeited)). Costs \(Words.insights($0.cost))." }, detailID: "fork.summary",
                 (fork.map { chosen in [Answer("Learn", "fork.confirm") { learn(chosen) }] } ?? []) + [Answer("Cancel", "cancel", .other)])
    }
    private func name(_ item: Item) -> String { skills.first { $0.item == item }?.name ?? Words.name(item.rawValue) }
    private func names(_ items: [Item]) -> String { Words.list(items.map(name)) }
    /// The first skill on the way to a blocked one that is still missing.
    private func missing(before row: SkillRow) -> SkillRow? {
        let places = tree.branches.first { $0.places.contains { $0.skills.contains(row) } }?.places ?? []
        return places.first { place in !place.skills.contains { $0.standing == .learned } }?.skills.first
    }
    func learn(_ row:SkillRow) {
        guard skills.contains(row) else { problem = Brief.changed; return }
        Task {
            switch await game.tap(.learn(row.item,quoted:row.cost),checking:.skill(row)) {
            case .refused(let message): problem = message
            case .saved: learned = row.item; lessons += 1; Knock.reward()
            default: break
            }
        }
    }
    // @spec CLI-TREE-016, CLI-UI-092, CLI-UI-094, CLI-UI-095
    private func confirm(_ p:Rearranging) -> some View {
        Button("Apply") {
            defer { pressedPlan = nil }
            guard !confirming, pressedPlan == nil || pressedPlan == p else {
                problem = "The skills changed."
                return
            }
            confirming = true
            Task {
                defer { confirming = false }
                let outcome = await game.confirmRebuild()
                if let new = game.screen.tree?.rearranging, new != p {
                    let removed = p.marked.subtracting(new.marked).map(name)
                    revision = removed.isEmpty ? "The skills changed." : "Unavailable now · " + removed.sorted().joined(separator:", ")
                    return
                }
                switch outcome {
                case .saved: problem = nil
                case .refused(let why): problem = why
                case .notSaved: problem = Brief.notSaved
                case .priceChanged: problem = Brief.changed
                }
            }
        }.buttonStyle(ArcadeKey(color:.violet,onPress:{ pressedPlan = $0 ? p : nil })).disabled(!p.ready || confirming).accessibilityIdentifier("rebuild.confirm")
    }
    func rebuild(_ p:Rearranging) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Refund · " + Words.insights(game.screen.state.skills.reduce(0) { $0 + $1.cost })).accessibilityIdentifier("rebuild.refund")
            let lost = game.screen.state.skills.filter { !p.marked.contains(Item($0.item)) }
            if !lost.isEmpty {
                Text("Removed · " + lost.map { name(Item($0.item)) }.joined(separator:", "))
                if lost.contains(where:{ $0.item == "orders" }) { Text("Auto orders stop") }
                if p.stopsResearch { Text("Auto research stops").accessibilityIdentifier("rebuild.research") }
            }
            if let why = p.why { Text(why).foregroundStyle(Color.gold) }
            ForEach(p.changes,id:\.value) { change in
                ChangeRow(change: change).accessibilityIdentifier("rebuild." + (change.value == .operations ? "rate" : change.value.rawValue))
            }
        }.font(.pixel(21)).card(.violet)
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
            }.buttonStyle(ArcadeKey(color:.violet,wide:true,lit:game.savingOrders != nil)).disabled(game.savingOrders != nil).accessibilityIdentifier(retry ? "orders.retry" : review ? "orders.apply" : "orders.done")
            // Below the button, so a draft that needs review does not move it.
            if review {
                if let current = displayed?.settings {
                    Text("Current · " + current.descriptionForPlayer).accessibilityIdentifier("orders.current")
                }
                Text("Yours · " + panel.settings.descriptionForPlayer).accessibilityIdentifier("orders.proposed")
                Button("Discard") { game.discardOrders(); editing = false }.buttonStyle(ArcadeKey(color:.danger,filled:false,wide:true)).accessibilityIdentifier("discard")
            }
        }.card(.violet).allowsHitTesting(game.savingOrders == nil)
    }
}
#endif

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
                // @spec CLI-JOB-019
                if let time = p.labTime {
                    HStack(spacing: 8) { Sprite("clock", 21, tint: .sea); Text(time).font(.pixel(20)) }.card().accessibilityElement(children: .combine).accessibilityIdentifier("lab.time")
                }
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
        LazyVGrid(columns: columns(min(3, max(1, p.labs, p.running.count))), spacing: 8) {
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
/// The one project of the first rules, which can repeat.
struct ResearchRow: View {
    let research: Research, tap: (Tap) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) { Sprite(Art.symbol(research.feature), 21); Text(research.name); Spacer(minLength: 0); Text("Lv \(research.level)").foregroundStyle(Color.sky) }
            Text(research.running.map { "Next level in " + span($0) } ?? research.bonus).font(.pixel(19)).foregroundStyle(Color.sea)
            Button { if let p = research.price { tap(.research(quoted: p.exact)) } } label: {
                HStack(spacing: 4) { if let p = research.price { Sprite("coin", 16); Text(p.short) } else { Text("Max") } }
            }.buttonStyle(ArcadeKey(wide: true)).disabled(!research.available)
                .accessibilityLabel("Research \(research.name), level \(research.level)").accessibilityValue(research.price.map { $0.spoken + " Cycles" } ?? "Highest level").accessibilityIdentifier("research")
            if research.price != nil {
                Button { tap(research.repeating == nil ? .repeatOn : .repeatOff) } label: {
                    HStack(spacing: 8) { Sprite("loop", 21); Text(research.repeating == nil ? "Repeat" : "Stop repeating") }
                }
                .buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true)).accessibilityIdentifier("repeat")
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
            HStack(spacing: 6) { Text(change.was); Sprite("arrow", 16); Text(change.now).foregroundStyle(change.worse ? Color.danger : Color.sea) }
        }.font(.pixel(20)).accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(change.text)
    }
}
struct Board: View {
    let game: Game, tree: SkillTree
    @Binding var selected: Item?
    @Binding var offset: CGFloat
    let openHub: (HubSystem) -> Void, openProject: (String) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) var size
    @State private var fork: SkillRow?
    @State private var learned: Item?
    @State private var lessons = 0
    /// Until then the key takes no tap, so a double tap never learns two.
    @State private var quiet = Date.distantPast
    @State private var problem: String?
    var skills: [SkillRow] { tree.branches.flatMap(\.places).flatMap(\.skills) }
    let hues: [Color] = [.sky,.gold,.sea,.violet,.coral,.pink,.lime,Color(hex: 0x8fa8ff)]
    /// The color of the branch that holds a skill.
    private func hue(_ item: Item) -> Color { tree.branches.firstIndex { $0.places.contains { $0.skills.contains { $0.item == item } } }.map { hues[$0 % hues.count] } ?? .violet }
    /// Room for the tallest card, so that the board keeps its size whatever is selected.
    // @spec CLI-TREE-007, CLI-TREE-032
    @ScaledMetric(relativeTo: .body) private var cardHeight = 146.0
    @ScaledMetric(relativeTo: .body) private var line = 24.0
    /// The selected skill, or at first one that can be learned.
    private var current: SkillRow? { skills.first { $0.item == selected } ?? skills.first { $0.standing == .available } ?? skills.first }
    // @spec CLI-TREE-030
    private func board(in area: CGSize) -> TreeBoard? {
        guard tree.splits else { return nil }
        return tree.board(width: area.width - 16, height: area.height - 34 - cardHeight, largeText: size.isAccessibilitySize)
    }
    var body: some View {
        VStack(spacing:0) {
            if !tree.perks.isEmpty { pages }
            if game.perksShown, !tree.perks.isEmpty { PerksPage(game: game, tree: tree) { problem = $0 } }
            else if !size.isAccessibilitySize, let map = SkillMap(tree) {
                WholeTree(game: game, tree: tree, map: map, rows: Dictionary(uniqueKeysWithValues: skills.map { ($0.item, $0) }), pop: learned.map { ($0, lessons) }, selected: $selected) { goal } card: { wholeCard($0, map) }
            } else {
            GeometryReader { area in
                ScrollView {
                    if let board = board(in: area.size) {
                        VStack(spacing: 3) {
                            goal.frame(height: 22)
                            splitting(board)
                            card(current ?? skills[0]).frame(minHeight: cardHeight, alignment: .top)
                        }.padding(.horizontal, 8).padding(.top, 3).padding(.bottom, 3)
                    } else {
                    VStack(spacing:6) {
                            goal.frame(maxWidth: .infinity, minHeight: size.isAccessibilitySize ? 44 : 26, alignment: .leading)
                            if !tree.splits && !size.isAccessibilitySize && area.size.width >= 320 && area.size.height >= 500 && tree.branches.count == 4 && tree.branches.allSatisfy({ $0.places.flatMap(\.skills).count <= 6 }) {
                                graph(min(324, max(272, area.size.height - 268)))
                            } else { list }
                            if let row = skills.first(where:{ $0.item == selected }) { if tree.splits { card(row) } else { detail(row) } }
                    }.padding(8)
                    }
                }.scrollBounceBehavior(.basedOnSize).rememberOffset($offset)
            }
            }
        }
        .feedback(problem ?? tree.message, id: "offer.changed") { problem = nil }
        .ask(fork?.swap.map { "Swap \($0.name) for \(fork!.name)?" } ?? "Learn \(fork?.name ?? "")?", Binding { fork != nil } set: { if !$0 { fork = nil } }, detail: fork.map(terms), detailID: "fork.summary",
             (fork.map { chosen in [Answer(chosen.swap == nil ? "Learn" : "Swap", "fork.confirm") { learn(chosen) }] } ?? []) + [Answer("Cancel", "cancel", .other)])
    }
    /// The keys to the tree and to the perks beside it.
    // @spec CLI-PERK-001, CLI-PERK-002, CLI-PERK-014
    private var pages: some View {
        HStack(spacing: 2) {
            Button("Tree") { game.show(perks: false) }.buttonStyle(Chip(on: !game.perksShown, color: .violet)).accessibilityAddTraits(game.perksShown ? [] : .isSelected).accessibilityIdentifier("page.tree")
            Button { fork = nil; game.show(perks: true) } label: {
                let closed = tree.perksWait != nil
                VStack(spacing: -2) {
                    HStack(spacing: 6) { Text("Perks").font(.pixel(closed ? 18 : 20)); if !game.perksShown, tree.payable > 0 { Text("\(tree.payable)").foregroundStyle(Color.shade).padding(.horizontal, 5).background(Color.sea) } }
                    if let stage = tree.perksWait { HStack(spacing: 4) { Sprite("lock", 10, tint: .dull); Text(stage).font(.pixel(15)) } }
                }.foregroundStyle(closed && !game.perksShown ? Color.dull : game.perksShown ? .ink : .faint)
            }.buttonStyle(Chip(on: game.perksShown, color: .violet)).accessibilityLabel(tree.perksWait.map { "Perks, closed. Opens with \($0)." } ?? "Perks").accessibilityValue(tree.payable == 0 ? "" : "\(tree.payable) can be paid").accessibilityAddTraits(game.perksShown ? .isSelected : []).accessibilityIdentifier("page.perks")
        }.padding(.horizontal, 8).padding(.top, 4)
    }
    /// The next step that pays.
    // @spec CLI-TREE-011, CLI-UI-085
    var goal: some View {
        HStack(spacing: 0) {
            if let next = tree.next {
                HStack(spacing: 5) {
                    Text("\(tree.nextBrief) · +\(tree.nextInsights)"); Sprite("gem", 16)
                }.font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityElement(children: .ignore).accessibilityLabel(next).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("tree.next")
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: The tree of rule 5

    /// What a skill's line and place look like.
    private enum Look { case learned, open, later, shut, way
        init(_ row: SkillRow, closed: Bool, way: Bool) {
            if row.standing == .learned { self = .learned } else if way { self = .way } else if closed { self = .shut }
            else { self = switch row.standing { case .available, .missing: .open; case .notChosen: .shut; default: .later } }
        }
    }
    // @spec CLI-TREE-008, CLI-TREE-022, CLI-TREE-023, CLI-TREE-024, CLI-TREE-027, CLI-TREE-029
    private func splitting(_ board: TreeBoard) -> some View {
        let rows = Dictionary(uniqueKeysWithValues: skills.map { ($0.item, $0) }), closed = Set(tree.branches.filter { $0.closed != nil }.flatMap(\.places).flatMap(\.skills).map(\.item))
        let way = Set(current.map(\.item).flatMap { rows[$0] }.map { $0.way.count > 1 ? $0.way : [] } ?? [])
        func look(_ item: Item) -> Look { rows[item].map { Look($0, closed: closed.contains(item), way: way.contains(item)) } ?? .later }
        return ZStack(alignment: .topLeading) {
            Canvas { c, _ in
                func path(_ points: [Point]) -> Path { var p = Path(); p.addLines(points.map { CGPoint(x: $0.x, y: $0.y) }); return p }
                for stub in SkillTree.stubs(board) { c.stroke(path(stub), with: .color(.dim), lineWidth: 3) }
                // Bright lines lie over the others where they begin at the same place.
                let order: [Look] = [.shut, .later, .open, .learned, .way]
                for line in board.lines.map({ ($0, look($0.item)) }).sorted(by: { order.firstIndex(of: $0.1)! < order.firstIndex(of: $1.1)! }) {
                    let tone = hue(line.0.item), p = path(line.0.points)
                    switch line.1 {
                    case .learned: c.stroke(p, with: .color(tone.opacity(0.3)), lineWidth: 7); c.stroke(p, with: .color(tone), lineWidth: 3)
                    case .way: c.stroke(p, with: .color(.white), lineWidth: 4)
                    case .open: c.stroke(p, with: .color(tone), style: .init(lineWidth: 3, dash: [5, 4]))
                    case .later: c.stroke(p, with: .color(tone.opacity(0.35)), lineWidth: 3)
                    case .shut: c.stroke(p, with: .color(.dim), lineWidth: 3)
                    }
                }
            }.accessibilityHidden(true)
            at(board.processor) { Sprite("chip", 32).frame(width: board.processor.width, height: board.processor.height).background(Color.raised).border(Color.gold, width: 3) }
                .accessibilityElement().accessibilityLabel("Processor").accessibilityIdentifier("tree.processor")
            ForEach(board.names, id: \.branch) { name in
                let i = tree.branches.firstIndex { $0.id == name.branch } ?? 0, side = name.box.x < 10 ? Alignment.leading : name.box.x + name.box.width > board.width - 10 ? .trailing : .center
                HStack(spacing: 3) { if name.locked { Sprite("lock", 16, tint: .faint) }; Text(name.text) }.font(.pixel(17)).lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(name.locked ? Color.faint : hues[i % hues.count]).frame(width: name.box.width, height: name.box.height, alignment: side).offset(x: name.box.x, y: name.box.y)
                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(name.locked ? "\(tree.branches[i].name). Opens with \(name.text)" : name.text)
                    .accessibilityValue("\(tree.branches[i].learned) learned" + (tree.branches[i].canLearn ? ". You can learn a skill here" : "")).accessibilityIdentifier("count." + name.branch)
            }
            let choices = tree.branches.flatMap(\.places).filter { $0.skills.count > 1 }.map { Words.either($0.skills.map(\.name)) }
            ForEach(board.ors.indices, id: \.self) { i in
                Text("or").font(.pixel(16)).foregroundStyle(Color.faint).padding(.horizontal, 2).background(Color.closed).accessibilityLabel(choices[i]).position(x: board.ors[i].x, y: board.ors[i].y)
            }
            ForEach(board.spots, id: \.item) { spot in if let row = rows[spot.item] { place(row, spot, look(spot.item)) } }
        }.frame(width: board.width, height: board.height).background(Color.closed).frame(maxWidth: .infinity)
            .accessibilityElement(children: .contain).accessibilityIdentifier("tree.board")
    }
    private func at<V: View>(_ box: Box, @ViewBuilder _ view: () -> V) -> some View { view().position(x: box.x + box.width / 2, y: box.y + box.height / 2) }
    private func place(_ row: SkillRow, _ spot: TreeBoard.Spot, _ look: Look) -> some View {
        let tone = hue(row.item), side = spot.box.width, chosen = current?.item == row.item, pays = row.standing == .available
        let line: Color = switch look { case .way: .white; case .learned, .open: spot.framed ? .gold : tone; case .later: spot.framed ? .gold.opacity(0.45) : tone.opacity(0.45); case .shut: spot.framed ? .gold.opacity(0.3) : .dim }
        return at(spot.box) {
            Button { selected = row.item; problem = nil; fork = nil } label: {
                Sprite(Art.skill(row.item.rawValue), spot.framed ? 26 : 21, tint: look == .learned ? .shade : .ink).opacity([.learned, .open, .way].contains(look) ? 1 : 0.4)
                    .frame(width: side, height: side).background(look == .learned ? tone : .deck).border(line, width: 2)
                    .overlay { if chosen { Rectangle().strokeBorder(Color.white, lineWidth: 3).padding(-4) } }
                    .overlay(alignment: .topTrailing) { if pays { Plus(side: 14).offset(x: 6, y: -6) } }
                    .burst(learned == row.item ? lessons : 0, tone)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityElement(children: .ignore).accessibilityLabel(row.spoken).accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton).accessibilityIdentifier("skill." + row.item.rawValue)
        }
    }
    /// The name with its key, what changes now, and what the skill opens.
    // @spec CLI-TREE-012, CLI-TREE-013, CLI-TREE-014, CLI-TREE-019, CLI-TREE-020, CLI-TREE-024, CLI-TREE-025, CLI-TREE-026, CLI-TREE-027, CLI-TREE-031, CLI-TREE-032, CLI-AUTO-001
    private func card(_ row: SkillRow) -> some View {
        let tone = hue(row.item), large = size.isAccessibilitySize
        let state = row.standing == .needsAbove ? row.status : Brief.state(row, name)
        return VStack(alignment: .leading, spacing: 2) {
            (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.name).font(.pixel(25)).foregroundStyle(tone).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                    if let state { Text(state).font(.pixel(18)).foregroundStyle(Color.gold).lineLimit(large ? nil : 1).minimumScaleFactor(0.6) }
                }.accessibilityHidden(true)
                if !large { Spacer(minLength: 0) }
                key(row)
            }.frame(minHeight: 44)
            Wrapping(spacing: 10, line: 0) {
                if !row.brief.isEmpty { Text(row.brief).fixedSize(horizontal: false, vertical: true) }
                ForEach(row.changes, id: \.value) { c in
                    HStack(spacing: 4) { Text(c.name).foregroundStyle(Color.faint); Text(c.was); Sprite("arrow", 16); Text(c.now).foregroundStyle(c.worse ? Color.danger : .sea) }.lineLimit(1)
                }
            }.font(.pixel(19)).accessibilityHidden(true)
            Text(row.ends ? "End of this path" : "Opens " + row.opens.joined(separator: ", ")).font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6).accessibilityHidden(true)
        }.card(tone)
            // The sentence stands on the card as a whole, and its key keeps its own name.
            .background { Color.clear.accessibilityElement().accessibilityAddTraits(.isStaticText).accessibilitySortPriority(1).accessibilityLabel(([row.spoken, row.note] + [row.ends ? "End of this path." : "Opens " + row.opens.joined(separator: ", ") + "."]).compactMap { $0 }.joined(separator: " ")).accessibilityIdentifier("skill.detail") }
    }
    /// The card of the big tree: the name with its key, what the skill does, and one line for its state. It has the same height for every skill.
    // @spec CLI-TREE-043, CLI-TREE-044, CLI-TREE-046, CLI-TREE-047
    private func wholeCard(_ row: SkillRow, _ map: SkillMap) -> some View {
        let tone = hue(row.item)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(row.name).font(.pixel(25)).foregroundStyle(tone).lineLimit(1).minimumScaleFactor(0.5).accessibilityHidden(true)
                Spacer(minLength: 0)
                wholeKey(row, map)
            }.frame(height: 44)
            VStack(alignment: .leading, spacing: 3) {
                // One line: a change that does not fit is left out, and the sentence of the card says it.
                Wrapping(spacing: 10, line: 4) {
                    if !row.brief.isEmpty { Text(row.brief).lineLimit(1).minimumScaleFactor(0.5) }
                    ForEach(row.changes, id: \.value) { c in
                        HStack(spacing: 4) { Text(c.name).foregroundStyle(Color.faint); Text(c.was); Sprite("arrow", 16); Text(c.now).foregroundStyle(c.worse ? Color.danger : .sea) }.lineLimit(1).minimumScaleFactor(0.5)
                    }
                }.font(.pixel(20)).frame(height: line, alignment: .top).clipped()
                Text(row.line).font(.pixel(18)).foregroundStyle(row.standing == .available || row.standing == .learned ? Color.faint : .gold).lineLimit(1).minimumScaleFactor(0.5)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .accessibilityElement(children: .ignore).contentShape(.accessibility, Rectangle()).accessibilityAddTraits(.isStaticText).accessibilitySortPriority(1).accessibilityLabel([row.spoken, row.note, row.line + "."].compactMap { $0 }.joined(separator: " ")).accessibilityIdentifier("skill.detail")
        }.padding(.horizontal, 10).padding(.top, 4).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color.deck).border(tone, width: 2)
    }
    // @spec CLI-TREE-044, CLI-TREE-046
    @ViewBuilder private func wholeKey(_ row: SkillRow, _ map: SkillMap) -> some View {
        if row.toward != nil, let first = row.way.first {
            Button("Show way") { selected = first }.buttonStyle(ArcadeKey(color: .sky, filled: false)).accessibilityIdentifier("skill.toward")
        } else if row.standing == .learned, let next = map.next(from: row.item) {
            if let page = row.leads { Button("Settings") { openHub(page) }.buttonStyle(ArcadeKey(color: .sky, filled: false)).accessibilityIdentifier("skill.settings") }
            Button("Next") { if Date() > quiet { selected = next } }.buttonStyle(ArcadeKey(color: .sky, filled: false)).accessibilityIdentifier("skill.next")
        } else if [.learned, .notChosen].contains(row.standing) || !row.gated && row.standing != .available && needsProject(row) { key(row) } else {
            let can = row.standing == .available
            Button { if Date() > quiet { if row.question != nil { fork = row } else { learn(row) } } } label: { HStack(spacing: 4) { Text((can ? "Learn " : "") + Words.grouped(String(row.cost))); Sprite("gem", 16) } }
                .buttonStyle(ArcadeKey(color: .violet)).disabled(!can).accessibilityLabel("Learn for " + Words.insights(row.cost)).accessibilityIdentifier("learn." + row.item.rawValue)
        }
    }
    @ViewBuilder private func key(_ row: SkillRow) -> some View {
        if let toward = row.toward, let first = row.way.first {
            Button { selected = first; fork = nil } label: { Text(toward).lineLimit(1).minimumScaleFactor(0.6) }.buttonStyle(ArcadeKey(color: .sky, filled: false)).accessibilityIdentifier("skill.toward")
        } else {
            switch row.standing {
            case .learned:
                if let page = row.leads { Button("Settings") { openHub(page) }.buttonStyle(ArcadeKey(color: .sky, filled: false)).accessibilityIdentifier("skill.settings") }
                Sprite("check", 32).frame(width: 44, height: 44).accessibilityElement().accessibilityLabel("Learned").accessibilityIdentifier("learned." + row.item.rawValue)
            case .needsFirst: if needsProject(row), let project = game.screen.panel.projects.first {
                Button("To the Lab") { openProject(project.feature) }.buttonStyle(ArcadeKey(color:.sea,filled:false)).accessibilityLabel(project.name + " in Lab").accessibilityIdentifier("prerequisite.project")
            }
            case .notChosen:
                if let swap = row.swap { Button("Swap") { fork = row }.buttonStyle(ArcadeKey(color:.violet)).disabled(!swap.ready).accessibilityLabel("Swap with " + swap.name).accessibilityIdentifier("swap."+row.item.rawValue) }
            default:
                Button { if row.question != nil { fork = row } else { learn(row) } } label: { HStack(spacing: 4) { Text("Learn · \(row.cost)"); Sprite("gem", 16) } }
                    .buttonStyle(ArcadeKey(color:.violet)).disabled(row.standing != .available).accessibilityLabel("Learn for " + Words.insights(row.cost)).accessibilityIdentifier("learn."+row.item.rawValue)
            }
        }
    }
    private func needsProject(_ row: SkillRow) -> Bool {
        game.rules?.catalog.growth?.skills.first { $0.item == row.item.rawValue }?.effects.contains { $0.raises == "projects" } == true
    }

    // MARK: The boards of earlier rules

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
        HStack(spacing: 2) {
            ForEach(tree.branches,id:\.id) { b in
                let tone = hues[(tree.branches.firstIndex { $0.id == b.id } ?? 0) % hues.count]
                Button { game.show(branch:b.id) } label: { Sprite(b.places.first?.skills.first.map { Art.skill($0.item.rawValue) } ?? "grid", 26, tint: b.closed == nil ? tone : .dull) }
                    .buttonStyle(Chip(on: b.id == tree.open, color: tone, mark: b.canLearn))
                    .accessibilityLabel(b.spoken).accessibilityIdentifier("branch."+b.id)
                    .accessibilityAddTraits(b.id == tree.open ? .isSelected : [])
            }
        }
        if let b = tree.branches.first(where:{ $0.id == tree.open }) {
            HStack(spacing: 6) { if b.closed != nil { Sprite("lock", 21) }; Text(b.closed.map { "\(b.name) · \($0)" } ?? b.name).font(.pixel(25)) }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            ForEach(Array(b.places.enumerated()), id: \.offset) { _, place in
                // Two skills in one frame are a choice. The detail says what each one locks.
                VStack(spacing: 6) { ForEach(place.skills, id: \.item) { node($0,.violet,nil) } }
                    .padding(place.heading == nil ? 0 : 6).border(place.heading == nil ? Color.clear : Color.violet, width: 2)
                    .accessibilityElement(children: .contain).accessibilityLabel(place.heading ?? "")
            }
        }
    }
    /// Lit when it is learned or can be learned now. One that costs too much yet or can be swapped in only shows the color of its branch.
    // @spec CLI-TREE-008, CLI-TREE-013
    func node(_ row:SkillRow,_ hue:Color,_ index:Int?) -> some View {
        let marked = row.standing == .learned
        let buyable = row.standing == .available
        let near = switch row.standing { case .missing, .needsFirst: true; case .notChosen: row.swap?.ready == true; default: false }
        let lit = marked || buyable
        return Button {
            selected = row.item; problem = nil; fork = nil
        } label: {
            HStack {
                if index != nil { Sprite(Art.skill(row.item.rawValue),26).opacity(lit ? 1 : 0.52) }
                else { Text(row.name).multilineTextAlignment(.leading); Spacer(); if marked { Sprite("check", 21) } else { Text(String(row.cost)); Sprite("gem", 16) } }
            }.font(.pixel()).padding(.horizontal,5).frame(minWidth:44,minHeight:44)
                .background(marked ? hue.opacity(0.42) : Color.raised).background(Color.deck).contentShape(Rectangle())
                .border(selected == row.item ? Color.ink : lit ? hue : near ? hue.opacity(0.45) : Color.edge,width:selected == row.item ? 4 : 2)
                .overlay(alignment:.bottomTrailing) { if marked && index != nil { Sprite("check", 16).background(Color.shade) } }
                .overlay(alignment:.topTrailing) { if buyable && index != nil { Plus(side: 14) } }
                .burst(learned == row.item ? lessons : 0, hue)
        }.accessibilityIdentifier("skill." + row.item.rawValue).accessibilityLabel(row.spoken).accessibilityAddTraits(selected == row.item ? .isSelected : [])
    }
    // @spec CLI-TREE-012, CLI-TREE-013, CLI-TREE-014, CLI-TREE-019, CLI-TREE-020, CLI-UI-091, CLI-UI-092, CLI-UI-094, CLI-UI-096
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
                case .notChosen:
                    if let swap = row.swap {
                        Button("Swap") { fork = row }.buttonStyle(ArcadeKey(color:.violet)).disabled(!swap.ready).accessibilityLabel("Swap with " + swap.name).accessibilityIdentifier("swap."+row.item.rawValue)
                    } else { Color.clear.frame(width: 44, height: 44) }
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
            if row.leads != nil { Button("Settings") { openHub(.automation) }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("skill.settings") }
            if case .needsFirst = row.standing, needsProject(row),
               let project = game.screen.panel.projects.first {
                Button(project.name + " in Lab") { openProject(project.feature) }
                    .buttonStyle(ArcadeKey(color:.sea,filled:false)).accessibilityIdentifier("prerequisite.project")
            }
        }.card(.violet)
    }
    private func name(_ item: Item) -> String { skills.first { $0.item == item }?.name ?? Words.name(item.rawValue) }
    /// What a choice between two costs. A swap is free, but there is only one at a time.
    private func terms(_ row: SkillRow) -> String {
        guard let swap = row.swap else { return "Instead of \(Words.either(row.forfeited.map(name))). Costs \(Words.insights(row.cost))." }
        return "Free. " + (swap.next.map { "Next swap at \($0)." } ?? "Last swap for now.")
    }
    /// The first skill on the way to a blocked one that is still missing.
    private func missing(before row: SkillRow) -> SkillRow? {
        let places = tree.branches.first { $0.places.contains { $0.skills.contains(row) } }?.places ?? []
        return places.first { place in !place.skills.contains { $0.standing == .learned } }?.skills.first
    }
    func learn(_ row:SkillRow) {
        guard skills.contains(row) else { problem = Brief.changed; return }
        Task {
            switch await game.tap(row.swap.map { .swap($0.skills,quoted:$0.cost) } ?? .learn(row.item,quoted:row.cost),checking:.skill(row)) {
            case .refused(let message): problem = message
            case .saved: learned = row.item; lessons += 1; quiet = Date().addingTimeInterval(0.25); if tree.whole && row.level == nil { Knock.key() } else { Knock.reward() }
            default: break
            }
        }
    }
}
#endif

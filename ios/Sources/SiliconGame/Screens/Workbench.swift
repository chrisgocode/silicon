#if os(iOS)
import SwiftUI

struct BuildState {
    var visible: [String:[Item]] = [:]
    var filter = "open", openOrder: [Upgrade] = []
    var positions: [String:Item] = [:]
    var offsets: [String:CGFloat] = [:]
    mutating func focus(_ item: Item?, in key: String) {
        offsets[key] = nil
        positions[key] = item
    }
    var error: (Item,String)?
}
extension Need {
    // @spec CLI-UI-126
    var owns: String { has?.short ?? String(owned) }
    var asks: String { wanted?.short ?? String(count) }
    var lacks: String {
        if met { return "0" }
        if let has, let wanted { return Amount(Digits.subtract(wanted.exact, has.exact)).short }
        return String(count - owned)
    }
    var met: Bool { if let has, let wanted { Digits.atLeast(has.exact, wanted.exact) } else { owned >= count } }
}
struct Workbench: View {
    let game: Game
    /// Designs has a tab of its own with the same tiles.
    let designs: Bool
    @Binding var state: BuildState
    /// Leads to a part in Build.
    var build: (Item) -> Void = { _ in }
    @SwiftUI.Environment(\.dynamicTypeSize) var size
    @State private var details: Upgrade?
    @State private var pressed: Upgrade?
    @State private var pending: Set<Item> = []
    @State private var showBatches = false
    @State private var bought: [Item: Int] = [:]
    var panel: Panel { game.screen.panel }
    /// Empty until a stage divides the machine into sections.
    // @spec CLI-UI-033, CLI-UI-127
    var groups: [PartGroup] { panel.sections.map(\.section).filter { $0 != .designs } }
    var group: PartGroup { designs ? .designs : groups.first { $0 == game.screen.section } ?? .compute }
    var section: SectionPanel? { designs ? panel.workshop : panel.sections.first { $0.section == group } }
    var key: String { group == .designs ? state.filter : group.rawValue }
    var rows: [Upgrade] {
        guard group == .designs else { return section?.rows ?? panel.upgrades }
        switch state.filter {
        case "built": return section?.built ?? []
        default:
            // During a visit every tile keeps its place, whether it is bought, becomes available or stays closed.
            let now = (section?.rows ?? []) + (section?.closed ?? [])
            let installed = Set((section?.built ?? []).map(\.item))
            return state.openOrder.compactMap { initial in
                now.first { $0.item == initial.item } ?? (installed.contains(initial.item) ? initial : nil)
            } + now.filter { row in !state.openOrder.contains { $0.item == row.item } }
        }
    }
    // @spec CLI-NAV-016
    // @spec CLI-NAV-006, CLI-NAV-007, CLI-NAV-008, CLI-LAY-009, CLI-LAY-014, CLI-BUY-005, CLI-BUY-006, CLI-BUY-021
    var body: some View {
        VStack(spacing: 6) {
            // @spec CLI-UI-128, CLI-UI-037
            if !designs && !groups.isEmpty {
                HStack(spacing: 2) {
                    ForEach(groups,id:\.self) { g in
                        let mine = panel.sections.first { $0.section == g }, hue = Color(hex: Palette.section(g))
                        Button { select(g) } label: {
                            VStack(spacing: 0) {
                                HStack(spacing: 4) { if !size.isAccessibilitySize { Sprite(["compute": "chip", "memory": "ram", "power": "plug", "network": "link"][g.rawValue]!, 16, tint: hue) }; Text(g.rawValue.capitalized).font(.pixel(19)) }
                                Text("\(mine?.share ?? 0)%").font(.pixel(16)).foregroundStyle(Color.faint)
                            }
                        }.buttonStyle(Chip(on: g == group, color: hue, mark: mine?.affordable == true))
                            .accessibilityLabel("\(g.rawValue.capitalized), \(mine?.share ?? 0)% of production").accessibilityValue(mine?.affordable == true ? "You can afford something here" : "")
                            .accessibilityIdentifier("section."+g.rawValue).accessibilityAddTraits(g == group ? .isSelected : [])
                    }
                }
            }
            if group == .designs {
                HStack(spacing:2) {
                    ForEach(["open","built"],id:\.self) { f in
                        chip(f == "open" ? "To build" : "Built","designs."+f,state.filter == f) {
                            if f != state.filter { state.openOrder = []; state.filter = f }
                        }
                    }
                }
            } else if !panel.batches.isEmpty {
                if size.isAccessibilitySize {
                    Button("Quantity · " + label(game.screen.batch)) { showBatches.toggle() }
                        .buttonStyle(ArcadeKey(color: .ink, filled:false, wide:true)).accessibilityIdentifier("batch")
                }
                if !size.isAccessibilitySize || showBatches {
                    HStack(spacing: 2) {
                        ForEach(panel.batches,id:\.self) { b in
                            chip(label(b),"batch."+b.rawValue.lowercased(),game.screen.batch == b) { game.buy(b); showBatches = false }
                        }
                    }
                }
            }
            let source = key
            let list = ScrollView {
                // @spec CLI-LAY-018
                let count = size.isAccessibilitySize ? 1 : 2
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8, alignment: .top), count: count), spacing: 8) {
                    ForEach(rows,id:\.item) { u in row(u).id(u.item) }
                }.scrollTargetLayout()
                if group == .designs { footer }
            }.scrollBounceBehavior(.basedOnSize)
            if #available(iOS 18, *) {
                RememberReadingPosition(content:list, name:source, state:$state).id(source)
            } else {
                list.scrollPosition(id:Binding(get:{ state.positions[source] },set:{ if let id = $0 { state.positions[source] = id } }),anchor:.top)
                    .id(source)
            }
        }.padding(.horizontal, 8)
        // @spec CLI-NAV-014, CLI-NAV-015, CLI-NAV-030
        .onChange(of: game.screen.offers.contains(.retrySaving)) { _, retry in
            if !retry { state.error = nil }
        }
        .onChange(of: rows.map(\.item)) { old, current in
            let removed = state.visible[key]?.first { old.contains($0) && !current.contains($0) }
            guard let focus = removed ?? state.positions[key], !current.contains(focus), let i = old.firstIndex(of:focus) else { return }
            let candidates = old.indices.filter { current.contains(old[$0]) }
            let nearest = candidates.min { a,b in abs(a-i) == abs(b-i) ? a > b : abs(a-i) < abs(b-i) }
            state.focus(nearest.map { old[$0] } ?? current.first,in:key)
        }
        .onChange(of: key, initial: true) { old, new in
            if new == "open" { game.browseOpen() }
            else if old == "built" || old == "open", old != new { game.finishBrowsing() }
        }
        .onChange(of: key == "open" ? [section?.rows ?? [], section?.closed ?? []].map { $0.map(\.item) } : nil, initial: true) { _, ids in
            guard ids != nil else { return }
            for row in (section?.rows ?? []) + (section?.closed ?? []) {
                if let i = state.openOrder.firstIndex(where: { $0.item == row.item }) { state.openOrder[i] = row } else { state.openOrder.append(row) }
            }
        }
        .window(Binding(get:{ details != nil }, set:{ if !$0 { details = nil } })) { if let u = details { detail(u) } }
    }
    private func label(_ b: Batch) -> String { switch b { case .next: "To ×2"; case .max: "Max"; default: "×" + b.rawValue } }
    // @spec CLI-UI-037
    func chip(_ text:String,_ id:String,_ on:Bool,mark: Bool = false,_ action:@escaping () -> Void) -> some View {
        Button(text, action: action).buttonStyle(Chip(on: on, mark: mark)).accessibilityValue(mark ? "You can afford something here" : "").accessibilityIdentifier(id).accessibilityAddTraits(on ? .isSelected : [])
    }
    func select(_ g: PartGroup) {
        if group != g { pressed = nil }
        game.show(g)
    }
    // @spec CLI-BUY-007, CLI-BUY-009, CLI-BUY-014, CLI-BUY-015
    @ViewBuilder var footer: some View {
        if state.filter == "built" ? rows.isEmpty : section?.rows.isEmpty != false && section?.closed.isEmpty != false {
            Text(state.filter == "built" ? "None built yet" : "None left in this stage")
                .foregroundStyle(Color.faint).padding().accessibilityIdentifier("designs.empty")
        }
        if let more = section?.more { Text(more).font(.pixel(21)).foregroundStyle(Color.faint).padding(.vertical, 8).accessibilityIdentifier("designs.more") }
    }
    // @spec CLI-BUY-001, CLI-BUY-002, CLI-BUY-003, CLI-BUY-004, CLI-BUY-008, CLI-BUY-020, CLI-BUY-023
    func row(_ u: Upgrade) -> some View {
        let id = u.item.rawValue, installed = group == .designs && state.filter == "open" && section?.built.contains { $0.item == u.item } == true
        let name = u.name.isEmpty ? Words.name(id) : u.name
        let built = group == .designs && state.filter == "built", coming = group == .designs && !built && section?.closed.contains { $0.item == u.item } == true
        let closed = built || coming
        return VStack(alignment:.leading,spacing:5) {
            Button { details = installed ? section?.built.first { $0.item == u.item } : u } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 6) {
                        Sprite(Art.symbol(id, raises: u.raises), 21)
                        Text(name).font(.pixel(22)).fixedSize(horizontal: false, vertical: true)
                        if u.isNew { Spacer(minLength: 0); Sprite("star", 16) }
                    }
                    // A name with two lines grows into this gap, so the rows below stay in line with the tile beside it.
                    if !closed { Spacer(minLength: 0) }
                    if !closed { Text(Brief.gain(u)).font(.pixel(19)).foregroundStyle(Color.sea) }
                }.frame(maxWidth: .infinity, minHeight: closed ? 26 : 48, maxHeight: closed ? nil : .infinity, alignment: .topLeading).contentShape(Rectangle())
            }.accessibilityIdentifier((built ? "built." : coming ? "closed." : "detail.") + id)
                .accessibilityLabel(u.spoken + " " + u.needs.map { "\($0.owns) owned, \($0.lacks) missing" }.joined(separator:", "))
            if group != .designs {
                HStack(spacing: 6) {
                    Text("Lv " + (u.owned?.short ?? String(u.level))).font(.pixel(18)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Color.sky).accessibilityIdentifier("owned."+id)
                    // @spec CLI-NEW-002
                    if u.more > 0 { Text("+\(u.more)").font(.pixel(18)).foregroundStyle(Color.sea).accessibilityHidden(true).accessibilityIdentifier("free."+id) }
                    if let d = u.doubles { Meter(share: d.share, color: .sky); Text("×2").font(.pixel(18)).foregroundStyle(Color.faint).accessibilityHidden(true) }
                }
            }
            if !closed { price(u, installed) }
            if closed {
                Text(u.brief ?? Brief.gain(u)).font(.pixel(19)).foregroundStyle(Color.sea).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("effect."+id)
                // Beside a tile with more text the gap stands above the key and not between name and effect.
                Spacer(minLength: 0)
                ForEach(u.needs.filter { !$0.met },id:\.item) { need in
                    Button {
                        build(need.item)
                    } label: {
                        HStack(spacing: 4) { Text("\(Words.name(need.item.rawValue)) \(need.owns)/\(need.asks)").font(.pixel(20)); Spacer(minLength: 0); Sprite("arrow", 16) }
                    }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityLabel("\(Words.name(need.item.rawValue)), \(need.owns) of \(need.asks)").accessibilityHint("Shows where to build more").accessibilityIdentifier("shortage."+id+"."+need.item.rawValue)
                }
            }
        }.padding(9).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color.deck).border(coming ? Color.raised : Color.edge,width:2).burst(bought[u.item] ?? 0, .gold)
        .onAppear { if built { game.sawBuilt(u.item) } }
    }
    // @spec CLI-BUY-010, CLI-BUY-011, CLI-BUY-013, CLI-BUY-016, CLI-BUY-019, CLI-BUY-026
    func price(_ u: Upgrade,_ installed: Bool) -> some View {
        let id = u.item.rawValue
        return Button {
            let quote = pressed ?? u
            pressed = nil
            // A design is bought once. Everything else takes the next tap at once, however fast it comes.
            let once = panel.workshop?.rows.contains { $0.item == u.item } == true
            if once { pending.insert(u.item) }
            Task {
                defer { pending.remove(u.item) }
                switch await game.purchase(quote) {
                case nil: break
                case .saved:
                    state.error = nil
                    bought[u.item, default: 0] += 1; Knock.key()
                case .priceChanged: state.error = (u.item,Brief.changed)
                case .refused(let why): state.error = (u.item,why)
                case .notSaved: state.error = (u.item,Brief.notSaved)
                }
            }
        } label: {
            Group {
                if let price = u.price, !installed { PriceTag(price: price, wait: panel.wait(for: price), count: (u.brings ?? u.count).map { Amount($0).short } ?? String(u.levels)) }
                else { Text(installed ? "Installed" : "Max") }
            }.frame(minHeight: 36)
        }.buttonStyle(ArcadeKey(wide:true,onPress:{ pressed = $0 ? u : nil }))
            .disabled(installed || pending.contains(u.item) || !u.available)
            .accessibilityIdentifier((installed ? "installed." : "buy.")+id).accessibilityLabel(installed ? "Installed" : u.price.map { "Buy \((u.brings ?? u.count).map(Words.grouped) ?? String(u.levels)) × \(u.name.isEmpty ? Words.name(id) : u.name) for \($0.spoken) Cycles" } ?? "Highest level")
            .accessibilityValue(installed || u.available || u.price == nil ? "" : PriceTag.spoken(panel.wait(for: u.price)))
    }
    /// What an entry does, without repeating what its tile says about the price.
    // @spec CLI-BUY-009, CLI-UI-003, CLI-UI-058, CLI-UI-062, CLI-UI-063
    func detail(_ u: Upgrade) -> some View {
        let id = u.item.rawValue
        return Framed(escape: { details = nil }) {
            VStack(spacing: 10) {
                Sprite(Art.symbol(id, raises: u.raises), 43)
                Text(u.name.isEmpty ? Words.name(id) : u.name).font(.pixel(30)).foregroundStyle(Color.gold).multilineTextAlignment(.center)
                    .accessibilityLabel(u.spoken).accessibilityAddTraits(.isHeader).accessibilityIdentifier("exact")
                Text(Brief.gain(u)).font(.pixel(24)).foregroundStyle(Color.sea).multilineTextAlignment(.center).accessibilityIdentifier("effect")
                Rectangle().fill(Color.edge).frame(height: 2)
                if group != .designs { fact("Level", Words.grouped(u.owned?.exact ?? String(u.level)), "contribution") }
                if let now = u.now { fact("Total so far", now.replacing(" now", with: ""), "worth") }
                if let g = u.growing { fact("Now", "+" + Words.percent(g.now), "worth"); if let most = g.most { fact("Most", "+" + Words.percent(most), "most") } }
                if let d = u.doubles { fact("Doubles at", d.goal.isEmpty ? Words.grouped(String(d.at)) : d.goal, "milestone"); fact("Still missing", d.left.isEmpty ? Words.grouped(String(d.missing)) : d.left, "missing") }
                if let stronger = u.strengthens { fact("Also raises", stronger, "strengthens") }
                ForEach(u.needs, id: \.item) { n in fact(Words.name(n.item.rawValue), "\(n.owns)/\(n.asks)", "need." + n.item.rawValue) }
            }
        } keys: {
            Button("Close") { details = nil }.buttonStyle(ArcadeKey(color: .sky, wide: true)).accessibilityIdentifier("back")
        }
    }
    private func fact(_ name: String, _ value: String, _ id: String) -> some View {
        Ends { Text(name).foregroundStyle(Color.faint) } end: { Text(value).multilineTextAlignment(.trailing) }
            .accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }
}

/// On iOS 18, retain the fractional row displacement as well as the item identity.
/// An explicit link or a removed anchor clears the old offset.
@available(iOS 18, *)
private struct RememberReadingPosition<Content: View>: View {
    let content: Content, name: String
    @Binding var state: BuildState
    @State private var position = ScrollPosition(idType: Item.self)
    @State private var tracking = false

    private func remember(_ offset: CGFloat) {
        state.offsets[name] = offset
        if let id = position.viewID(type:Item.self) { state.positions[name] = id }
    }
    var body: some View {
        content.scrollPosition($position,anchor:.top)
            .task {
                // Scroll to a point after this section has its own content size.
                await Task.yield()
                guard !Task.isCancelled else { return }
                if let offset = state.offsets[name] { position.scrollTo(y:offset) }
                else if let item = state.positions[name] { position.scrollTo(id:item,anchor:.top) }
            }
            .onScrollTargetVisibilityChange(idType:Item.self,threshold:0.5) { ids in
                state.visible[name] = ids
            }
            .onScrollPhaseChange { _, phase, context in
                if phase == .interacting || phase == .decelerating { tracking = true }
                if tracking && phase == .idle {
                    let g = context.geometry
                    remember(max(0,g.contentOffset.y + g.contentInsets.top))
                    tracking = false
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { max(0,$0.contentOffset.y + $0.contentInsets.top) } action: { _, offset in
                if tracking { remember(offset) }
            }
            .onChange(of:state.positions[name]) { _, target in
                guard let target, state.offsets[name] == nil else { return }
                position.scrollTo(id:target,anchor:.center)
            }
    }
}
#endif

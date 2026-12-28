#if os(iOS)
import SwiftUI

struct BuildState {
    var visible: [String:[Item]] = [:]
    var earlyDesigns = false, filter = "open", openOrder: [Upgrade] = []
    var positions: [String:Item] = [:]
    var offsets: [String:CGFloat] = [:]
    mutating func focus(_ item: Item?, in key: String) {
        offsets[key] = nil
        positions[key] = item
    }
    var error: (Item,String)?
}
struct Workbench: View {
    let game: Game
    @Binding var state: BuildState
    @SwiftUI.Environment(\.dynamicTypeSize) var size
    @State private var details: Upgrade?
    @State private var pressed: Upgrade?
    @State private var pending: Set<Item> = []
    @State private var showBatches = false
    var panel: Panel { game.screen.panel }
    var groups: [PartGroup] { panel.sections.isEmpty ? [.compute,.designs] : panel.sections.map(\.section) }
    var group: PartGroup { panel.sections.isEmpty ? (state.earlyDesigns ? .designs : .compute) : game.screen.section ?? .compute }
    var section: SectionPanel? { panel.sections.first { $0.section == group } ?? (group == .designs ? panel.designs : nil) }
    var key: String { group == .designs ? state.filter : group.rawValue }
    var rows: [Upgrade] {
        guard group == .designs else { return section?.rows ?? panel.upgrades }
        switch state.filter {
        case "next": return section?.closed ?? []
        case "built": return section?.built ?? []
        default:
            let ready = section?.rows ?? []
            let installed = Set((section?.built ?? []).map(\.item))
            return state.openOrder.compactMap { initial in
                ready.first { $0.item == initial.item } ?? (installed.contains(initial.item) ? initial : nil)
            } + ready.filter { row in !state.openOrder.contains { $0.item == row.item } }
        }
    }
    // @spec CLI-NAV-016
    // @spec CLI-NAV-006, CLI-NAV-007, CLI-NAV-008, CLI-LAY-009, CLI-LAY-014, CLI-BUY-005, CLI-BUY-006, CLI-BUY-021
    var body: some View {
        VStack(spacing: 5) {
            if panel.overclock.active {
                Text("Overclock · " + panel.overclock.text).font(.pixel(19)).foregroundStyle(Color.sea)
                    .frame(minHeight:size.isAccessibilitySize ? 0 : 50).accessibilityIdentifier("build.overclock")
            } else if !size.isAccessibilitySize { Rail(text:"Build",icon:"hammer") }
            HStack(spacing: 1) {
                ForEach(groups,id:\.self) { g in
                    let label = panel.sections.isEmpty && g == .compute ? "Parts" : g.rawValue.capitalized
                    chip(label,"section."+g.rawValue,g == group) { select(g) }
                }
            }
            if group == .designs {
                HStack(spacing:2) {
                    ForEach(["open","next","built"],id:\.self) { f in
                        chip(f.capitalized,"designs."+f,state.filter == f) {
                            if f != state.filter { state.openOrder = []; state.filter = f }
                        }
                    }
                }
            } else if !panel.batches.isEmpty {
                if size.isAccessibilitySize {
                    Button("Quantity · " + game.screen.batch.rawValue) { showBatches.toggle() }
                        .buttonStyle(ArcadeKey(filled:false)).accessibilityIdentifier("batch")
                }
                if !size.isAccessibilitySize || showBatches {
                    HStack(spacing:1) {
                        ForEach(panel.batches,id:\.self) { b in
                            chip(b.rawValue,"batch."+b.rawValue.lowercased(),game.screen.batch == b) { game.buy(b); showBatches = false }
                        }
                    }
                }
            }
            let source = key
            let list = ScrollView {
                VStack(spacing: 5) {
                    ForEach(rows,id:\.item) { u in row(u).id(u.item) }
                    if group == .designs { footer }
                }.scrollTargetLayout()
            }.scrollBounceBehavior(.basedOnSize)
            if #available(iOS 18, *) {
                RememberReadingPosition(content:list, name:source, state:$state).id(source)
            } else {
                list.scrollPosition(id:Binding(get:{ state.positions[source] },set:{ if let id = $0 { state.positions[source] = id } }),anchor:.top)
                    .id(source)
            }
        }.padding(.horizontal,7)
        // @spec CLI-NAV-014, CLI-NAV-015, CLI-NAV-030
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
        .onChange(of: key == "open" ? section?.rows.map(\.item) : nil, initial: true) { _, ids in
            guard let ids else { return }
            let prior = Set(state.openOrder.map(\.item))
            state.openOrder += (section?.rows ?? []).filter { ids.contains($0.item) && !prior.contains($0.item) }
        }
        .sheet(isPresented: Binding(get:{ details != nil }, set:{ if !$0 { details = nil } })) {
            if let u = details { detail(u) }
        }
    }
    func chip(_ text:String,_ id:String,_ on:Bool,_ action:@escaping () -> Void) -> some View {
        Button(action:action) { Text(text).font(.pixel(20)).lineLimit(1).minimumScaleFactor(0.24).frame(maxWidth:.infinity) }
            .buttonStyle(ArcadeKey(color:on ? .gold : .faint,filled:on)).accessibilityIdentifier(id).accessibilityAddTraits(on ? .isSelected : [])
    }
    func select(_ g: PartGroup) {
        if group != g { state.openOrder = []; pressed = nil }
        state.earlyDesigns = g == .designs
        if g == .designs && state.filter != "open" { game.selectSection(g) } else { game.show(g) }
    }
    // @spec CLI-BUY-007, CLI-BUY-009, CLI-BUY-014, CLI-BUY-015
    @ViewBuilder var footer: some View {
        if rows.isEmpty || state.filter == "open" && section?.rows.isEmpty != false {
            Text(state.filter == "built" ? "No designs built yet." : state.filter == "next" ? "No other requirements in this stage." : "No designs ready. Check Next for parts.")
                .font(.pixel()).padding().accessibilityIdentifier("designs.empty")
        }
        if let more = section?.more { Text(more).font(.callout).accessibilityIdentifier("designs.more") }
    }
    // @spec CLI-BUY-001, CLI-BUY-002, CLI-BUY-003, CLI-BUY-004, CLI-BUY-008, CLI-BUY-020, CLI-BUY-023
    func row(_ u: Upgrade) -> some View {
        let id = u.item.rawValue, installed = group == .designs && state.filter == "open" && section?.built.contains { $0.item == u.item } == true
        let name = u.name.isEmpty ? Words.name(id) : u.name
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout())
        let closed = group == .designs && state.filter != "open"
        return VStack(alignment:.leading,spacing:5) {
            layout {
                Button { details = installed ? section?.built.first { $0.item == u.item } : u } label: {
                    HStack(spacing:8) {
                        Sprite(["core":"chip","memory":"ram","supply":"bolt","cooler":"fan","clock":"clock"][id] ?? (group == .designs ? "grid" : "tune"),30)
                        VStack(alignment:.leading,spacing:2) {
                            Text(name).font(.pixel(23))
                            Text(gain(u)).font(.pixel(18)).foregroundStyle(Color.sea)
                            if let d = u.doubles { Meter(share:d.share,color:.sky) }
                        }
                    }.frame(maxWidth:.infinity,minHeight:48,alignment:.leading).contentShape(Rectangle())
                        .overlay(alignment:.topLeading) {
                            if u.isNew { Sprite("star",15).accessibilityHidden(true).allowsHitTesting(false) }
                        }
                }.accessibilityIdentifier((closed ? (state.filter == "next" ? "closed." : "built.") : "detail.") + id)
                    .accessibilityLabel(u.spoken + " " + u.needs.map { "\($0.owned) owned, \(max(0,$0.count-$0.owned)) missing" }.joined(separator:", "))
                if group != .designs { Text("Lv \(u.level)").font(.pixel(19)).accessibilityIdentifier("owned."+id) }
                if !closed { price(u,installed) }
            }
            if closed {
                Text(u.about ?? gain(u)).font(.callout).accessibilityIdentifier("effect."+id)
                ForEach(u.needs.filter { $0.count > $0.owned },id:\.item) { need in
                    Button("\(Words.name(need.item.rawValue))  \(need.owned)/\(need.count)  ·  Build \(need.count-need.owned) more ›") {
                        let g = PartGroup.allCases.first { $0.items.contains(need.item) } ?? .compute
                        select(g); state.focus(need.item,in:key)
                    }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("shortage."+id+"."+need.item.rawValue)
                }
            }
            if state.error?.0 == u.item {
                Text(state.error?.1 ?? "").foregroundStyle(Color.gold).accessibilityIdentifier(state.error?.1.contains("changed") == true ? "offer.changed" : "error."+id)
                if game.screen.offers.contains(.retrySaving) {
                    Button("Retry") { Task { try? await game.accept(.retrySaving); if !game.screen.offers.contains(.retrySaving) { state.error = nil } } }
                        .accessibilityIdentifier("retry."+id).buttonStyle(ArcadeKey())
                }
            }
        }.padding(9).background(Color.deck).border(Color.edge,width:2)
        .onAppear { if closed && state.filter == "built" { game.sawBuilt(u.item) } }
    }
    func gain(_ u:Upgrade) -> String {
        switch u.gain {
        case .away(let n,_): "+" + span(n) + " away"
        case .overclock(let n,_): "+" + span(n) + " boost"
        case .cycles(let a): "+" + a.short + " Cycles/s"
        case .operations(let a): "+" + a.short + " Ops/s"
        default: u.effect?.text() ?? u.about ?? "+" + u.change.short + " Ops/s"
        }
    }
    // @spec CLI-BUY-010, CLI-BUY-011, CLI-BUY-013, CLI-BUY-016, CLI-BUY-019
    func price(_ u: Upgrade,_ installed: Bool) -> some View {
        let id = u.item.rawValue
        return Button {
            let quote = pressed ?? u
            pressed = nil
            guard !pending.contains(u.item), quote.matches(u) else { state.error = (u.item,"Offer changed. Please check again."); return }
            pending.insert(u.item)
            Task {
                defer { pending.remove(u.item) }
                switch await game.purchase(quote) {
                case .saved:
                    state.error = nil
                case .priceChanged: state.error = (u.item,"Offer changed. Check the new price.")
                case .refused(let why): state.error = (u.item,why)
                case .notSaved: state.error = (u.item,"Not saved. Check device storage.")
                }
            }
        } label: {
            VStack(spacing:0) {
                Text(installed ? "Installed" : u.price?.short ?? "Max")
                if u.price != nil { Text("×\(u.levels)").font(.pixel(17)).opacity(installed ? 0 : 1) }
            }.frame(minWidth:group == .designs ? 95 : 62,minHeight:40)
        }.buttonStyle(ArcadeKey(color:u.available ? .gold : .faint,filled:u.available,onPress:{ pressed = u }))
            .disabled(installed || pending.contains(u.item) || !u.available)
            .accessibilityIdentifier((installed ? "installed." : "buy.")+id).accessibilityLabel(installed ? "Installed" : "\(u.levels) × \(u.spoken)")
    }
    func detail(_ u: Upgrade) -> some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                Button("‹ Back") { details = nil }.buttonStyle(ArcadeKey(filled:false)).accessibilityIdentifier("back")
                Text(u.name).font(.pixel(32))
                Text(u.spoken).accessibilityIdentifier("exact")
                Text(u.now ?? u.rateAfter.exact + " Operations per second").accessibilityIdentifier("contribution")
                if let d = u.doubles { Text(d.text).accessibilityIdentifier("milestone") }
                Text(u.effect?.text(exact:true) ?? gain(u)).accessibilityIdentifier("effect")
            }.padding()
        }.onWafer()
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

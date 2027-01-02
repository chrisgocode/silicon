#if os(iOS)
import SwiftUI

extension SeasonLook {
    var hue: Color { Color(hex: UInt32(main)) }
    var text: Color { Color(hex: UInt32(light)) }
}
/// The keys at the top of Daily and Season that lead from one to the other.
// @spec CLI-PASS-003, CLI-PASS-004
struct SeasonKeys: View {
    let hub: Hub
    @Binding var system: HubSystem?
    var body: some View {
        HStack(spacing: 2) {
            key(.daily, hub.daily.prizes.filter { $0.standing == .waits }.count, .sea)
            key(.season, hub.season.waiting.count, hub.season.look.hue)
        }.frame(maxWidth: 190)
    }
    private func key(_ to: HubSystem, _ waiting: Int, _ hue: Color) -> some View {
        let on = system == to
        return Button { system = to } label: {
            HStack(spacing: 5) { Text(to.name); if !on, waiting > 0 { Text("\(waiting)").foregroundStyle(Color.shade).padding(.horizontal, 5).background(Color.gold) } }
        }.buttonStyle(Chip(on: on, color: hue)).accessibilityLabel(to.name).accessibilityValue(waiting == 0 ? "" : "\(waiting) to collect").accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("page." + to.rawValue)
    }
}
/// The levels of the season in one list from top to bottom, below a head that stays.
// @spec CLI-PASS-005, CLI-PASS-006, CLI-PASS-007, CLI-PASS-008, CLI-PASS-009, CLI-PASS-010, CLI-PASS-014, CLI-PASS-016, CLI-XP-006, CLI-XP-007, CLI-XP-008, CLI-XP-009
struct SeasonRoom: View {
    let page: SeasonPage, collect: () async -> Bool
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @State private var busy = false
    @State private var placed = false
    /// The list of what earns XP. Every visit begins with it closed.
    @State private var ways = false
    /// How often each row was collected, for its sparks.
    @State private var opened: [Int: Int] = [:]
    private var large: Bool { size.isAccessibilitySize }
    private var hue: Color { page.look.hue }
    private var light: Color { page.look.text }

    var body: some View {
        VStack(spacing: 0) {
            if page.earns { meter; key } else { head }
            GeometryReader { area in
                ScrollViewReader { list in
                    ScrollView {
                        VStack(spacing: 0) { ForEach(page.rows.indices, id: \.self) { i in row(page.rows[i], on: i + 1 < page.rows.count ? page.rows[i + 1].standing != .ahead : nil).id("level \(page.rows[i].at)") } }.padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: 580).frame(maxWidth: .infinity)
                    }.onAppear {
                        guard !placed else { return }
                        placed = true
                        // A part of the row before it stays in view. The IDs are words, because a bare number would mean the position in the list.
                        list.scrollTo("level \(page.opens)", anchor: UnitPoint(x: 0.5, y: min(0.4, 34 / max(1, area.size.height - 52))))
                    }
                }
            }.accessibilityElement(children: .contain).accessibilityIdentifier("season.list").accessibilityHidden(ways)
                .overlay(alignment: .top) { if ways { open } }
        }
    }

    // MARK: The head

    /// The level and how far it is, in XP. The bar is 24 points high, and taller only for the largest text.
    private var meter: some View {
        VStack(spacing: 4) {
            Ends { Text(page.name).font(.pixel(28)).foregroundStyle(light) } end: { Text("Level \(page.level)").font(.pixel(25)) }
            GeometryReader { area in
                let label = Text("\(page.have) / \(page.need) XP").font(.pixel(20)).lineLimit(1).minimumScaleFactor(0.4).frame(width: area.size.width, height: area.size.height)
                ZStack(alignment: .leading) {
                    label.foregroundStyle(Color.ink).background(Color.closed)
                    // The words change their color where the bar reaches them.
                    label.foregroundStyle(Color.shade).background(hue).mask(alignment: .leading) { Rectangle().frame(width: area.size.width * page.share) }
                }
            }.frame(height: large ? 44 : 24).border(Color.dim, width: 2)
        }.lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 12).padding(.top, 2).padding(.bottom, 8).frame(maxWidth: .infinity).background(Color.deck)
            .accessibilityElement(children: .ignore).accessibilityLabel(page.spoken).accessibilityAddTraits(.isHeader).accessibilityIdentifier("season.head")
    }
    /// Opens the list over the levels, so nothing moves.
    private var key: some View {
        Button { ways.toggle() } label: {
            HStack(spacing: 8) { Text("Playing earns XP").font(.pixel(21)); Spacer(minLength: 0); Sprite("arrow", 16).rotationEffect(.degrees(ways ? -90 : 90)) }
                .lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(ways ? Color.ink : .faint).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44).background(ways ? Color.raised : .deck)
                .overlay(alignment: .top) { Color.dim.frame(height: 2) }.overlay(alignment: .bottom) { hue.frame(height: 2) }.contentShape(Rectangle())
        }.accessibilityLabel("Playing earns XP").accessibilityValue(ways ? "Open" : "Closed").accessibilityHint(ways ? "Closes the list" : "Shows what earns XP").accessibilityIdentifier("season.ways")
    }
    private var open: some View {
        ZStack(alignment: .top) {
            Button { ways = false } label: { Color.shade.opacity(0.7).contentShape(Rectangle()) }.accessibilityLabel("Close the list").accessibilityIdentifier("season.ways.close")
            ViewThatFits(in: .vertical) { sources; ScrollView { sources } }
        }
    }
    private var sources: some View {
        VStack(spacing: 0) {
            ForEach(page.ways.indices, id: \.self) { i in
                let way = page.ways[i]
                HStack(spacing: 8) { Text(way.name); Spacer(minLength: 0); Text("+\(way.xp) XP").foregroundStyle(light) }.font(.pixel(21)).lineLimit(large ? 2 : 1).minimumScaleFactor(0.5).padding(.horizontal, 12).frame(minHeight: 32)
                    .background(i % 2 == 0 ? Color.raised : .deck).accessibilityElement(children: .ignore).accessibilityLabel(way.spoken).accessibilityIdentifier("season.way.\(i)")
            }
        }.frame(maxWidth: .infinity).overlay(alignment: .bottom) { hue.frame(height: 2) }
    }

    private var head: some View {
        (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))) {
            Text(page.name).font(.pixel(28)).foregroundStyle(light)
            HStack(spacing: 4) {
                ForEach(0..<page.need, id: \.self) { i in (i < page.have ? hue : Color.closed).frame(width: 26, height: 22).border(i < page.have ? light : .dim, width: 2) }
            }
            if !large { Spacer(minLength: 0) }
            VStack(alignment: large ? .leading : .trailing, spacing: 0) {
                Text("Level \(page.level)").font(.pixel(23))
                Text(page.next).font(.pixel(18)).foregroundStyle(Color.faint)
            }
        }.lineLimit(large ? 2 : 1).minimumScaleFactor(0.6).padding(.horizontal, 12).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.deck).overlay(alignment: .bottom) { hue.frame(height: 2) }
            .accessibilityElement(children: .ignore).accessibilityLabel(page.spoken).accessibilityAddTraits(.isHeader).accessibilityIdentifier("season.head")
    }

    // MARK: The levels

    /// `on` says whether the line goes on to a level that was reached, and is missing for the last row.
    private func row(_ l: SeasonLevel, on: Bool?) -> some View {
        let reached = l.standing != .ahead, high: CGFloat = l.reward == .medal ? 76 : 52
        return HStack(spacing: 10) {
            ZStack {
                // The line is filled up to the present level.
                VStack(spacing: 0) {
                    (l.at == 1 ? Color.clear : reached ? hue : .dim)
                    on.map { $0 ? hue : .dim } ?? Color.clear
                }.frame(width: 6)
                Text(l.at > page.last ? "+" : "\(l.at)").font(.pixel(20)).foregroundStyle(reached ? Color.shade : .faint).frame(minWidth: 34, minHeight: 28).background(reached ? hue : .closed).border(reached ? light : .dim, width: 2)
            }.frame(width: large ? 64 : 42)
            cell(l).padding(.vertical, 3)
        }.frame(minHeight: high)
    }
    private func cell(_ l: SeasonLevel) -> some View {
        let waits = l.standing == .waits
        return Button { take() } label: { face(l) }.buttonStyle(Quiet()).disabled(!waits || busy).burst(opened[l.at] ?? 0, .gold)
            .accessibilityElement(children: .ignore).accessibilityLabel(l.spoken).accessibilityHint(waits ? "Collects everything that is ready" : "").accessibilityAddTraits(waits ? .isButton : .isStaticText).accessibilityIdentifier("season.\(l.at)")
    }
    private func face(_ l: SeasonLevel) -> some View {
        let waits = l.standing == .waits, taken = l.standing == .taken, medal = l.reward == .medal
        return HStack(spacing: 8) {
            if medal { Sprite("medal", 48, tint: taken ? light : .dull) } else { Sprite(l.reward == .insights ? "gem" : "coin", 21).opacity(l.standing == .ahead || waits ? 1 : 0.6) }
            // The largest text leaves no room for the kind beside Collect. The picture shows it, and VoiceOver says it.
            Text(medal ? "\(page.name) medal" : large && waits ? "+" + l.text : l.text.isEmpty ? l.reward == .insights ? "Insights" : "Cycles" : "+\(l.text) \(l.reward == .insights ? l.text == "1" ? "Insight" : "Insights" : "Cycles")").font(.pixel(medal ? 24 : 22))
            Spacer(minLength: 0)
            if waits { Text("Collect").font(.pixel(22)) } else if taken { Sprite("check", 21, tint: .sea) }
        }.lineLimit(large ? 2 : 1).minimumScaleFactor(0.6).padding(.horizontal, 10).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
            .foregroundStyle(waits ? Color.shade : taken ? medal ? light : .faint : .ink)
            .background(waits ? Color.gold : taken ? .clear : .deck)
            .overlay(alignment: .bottom) { if waits { Color.shade.opacity(0.35).frame(height: 4) } }
            .border(waits ? Color.ink : taken ? medal ? hue : .clear : .edge, width: 2)
    }
    private func take() {
        guard !busy else { return }
        busy = true; let waiting = page.waiting.map(\.at)
        Task { if await collect() { for at in waiting { opened[at, default: 0] += 1 }; Knock.reward() }; busy = false }
    }
}
/// The thin bar at the lower edge of the counters: how far the present level of the season is.
// @spec CLI-XP-001, CLI-XP-005
struct SeasonEdge: View {
    let page: SeasonPage
    var body: some View {
        GeometryReader { area in page.look.hue.frame(width: area.size.width * page.share) }.frame(height: 4).background(Color.closed).allowsHitTesting(false).accessibilityHidden(true)
    }
}
/// The XP that just came, over the portrait for a moment. Gains close together add up in one tag.
// @spec CLI-XP-002, CLI-XP-003, CLI-XP-005
struct SeasonTag: View {
    let total: Int, look: SeasonLook
    @State private var sum = 0
    @State private var turn = 0
    var body: some View {
        ZStack { if sum > 0 { Text("+\(sum) XP").font(.pixel(19)).foregroundStyle(Color.shade).lineLimit(1).fixedSize().padding(.horizontal, 5).padding(.vertical, 1).background(look.text).border(look.hue, width: 2) } }
            .allowsHitTesting(false).accessibilityHidden(true)
            .onChange(of: total) { was, now in if now > was { sum += now - was; turn += 1 } }
            .task(id: turn) { guard sum > 0 else { return }; try? await Task.sleep(for: .milliseconds(1200)); if !Task.isCancelled { sum = 0 } }
    }
}
/// One medal for each season whose last level was reached.
// @spec CLI-PASS-013
struct Medals: View {
    let all: [SeasonMedal]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(all, id: \.number) { m in Sprite("medal", 48, tint: m.look.text).accessibilityElement().accessibilityLabel(m.spoken).accessibilityIdentifier("medal.\(m.number)") }
        }.card().accessibilityElement(children: .contain).accessibilityIdentifier("profile.medals")
    }
}
#endif

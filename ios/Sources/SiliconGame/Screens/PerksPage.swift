#if os(iOS)
import SwiftUI

/// Every perk on one page, two in a row. All cards have one height in every state, so nothing jumps.
// @spec CLI-PERK-003, CLI-PERK-004, CLI-PERK-005, CLI-PERK-006, CLI-PERK-007, CLI-PERK-008, CLI-PERK-009
struct PerksPage: View {
    let game: Game, tree: SkillTree, problem: (String?) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    @State private var bought: [Item: Int] = [:]
    @State private var pending: Set<Item> = []
    private static let hues: [String: Color] = ["perkOperations": .sky, "perkCycles": .gold, "perkParts": .sea, "perkOverclock": .gold, "perkAway": .violet, "perkResearch": .sea, "perkJobs": .coral, "perkCompanions": .lime, "perkOutposts": Color(hex: 0x8fa8ff), "perkUniverses": .pink]

    var body: some View {
        GeometryReader { area in
            let large = size.isAccessibilitySize, rows = (tree.perks.count + 1) / 2, gap = 6.0, height = min(118, (area.size.height - 8 - gap * Double(rows - 1)) / Double(max(1, rows)))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8, alignment: .top), count: large ? 1 : 2), spacing: gap) {
                    ForEach(tree.perks, id: \.item) { perk in
                        if large { card(perk, flat: false) } else { card(perk, flat: height < 108).frame(height: max(76, height)) }
                    }
                }.padding(.horizontal, 8).padding(.vertical, 4)
            }.scrollBounceBehavior(.basedOnSize)
        }
    }
    private func card(_ p: PerkCard, flat: Bool) -> some View {
        let hue = Self.hues[p.item.rawValue] ?? .violet, can = p.standing == .open && !pending.contains(p.item), id = p.item.rawValue
        return VStack(alignment: .leading, spacing: flat ? 0 : 4) {
            HStack(spacing: 6) {
                Sprite(p.icon, 21, tint: p.closed ? .faint : hue)
                Text(p.name).font(.pixel(22)).foregroundStyle(p.closed ? Color.faint : .ink).lineLimit(1).minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                if !p.closed { Text(p.levels).font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(1).fixedSize() }
            }
            if flat { HStack(spacing: 6) { effect(p, stacked: true); Spacer(minLength: 0); foot(p, hue, can, wide: false) }.frame(maxHeight: .infinity) }
            else { effect(p, stacked: false).frame(maxHeight: .infinity, alignment: .leading); foot(p, hue, can, wide: true) }
        }.padding(.horizontal, 9).padding(.vertical, flat ? 3 : 7).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(p.closed ? Color.closed : Color.deck).border(p.standing == .most ? hue : .edge, width: 2)
            .accessibilityElement(children: .ignore).accessibilityLabel(p.spoken).accessibilityAddTraits(.isButton).accessibilityRemoveTraits(can ? [] : .isButton).accessibilityAction { if can { buy(p) } }
            .accessibilityActivationPoint(flat ? UnitPoint(x: 0.85, y: 0.7) : UnitPoint(x: 0.5, y: 0.8)).accessibilityIdentifier("perk." + id)
            .burst(bought[p.item] ?? 0, hue)
    }
    /// What all levels give now and with the next one.
    @ViewBuilder private func effect(_ p: PerkCard, stacked: Bool) -> some View {
        let lines = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 5))
        if !p.closed {
            lines {
                if let about = p.about { Text(about).foregroundStyle(Color.faint) }
                if let now = p.now { Text(now + (p.next == nil || stacked ? "" : " ›")).foregroundStyle(p.next == nil ? Color.sea : .faint) }
                if let next = p.next { Text(next).foregroundStyle(Color.sea) }
            }.font(.pixel(19)).lineLimit(1).minimumScaleFactor(0.5)
        }
    }
    @ViewBuilder private func foot(_ p: PerkCard, _ hue: Color, _ can: Bool, wide: Bool) -> some View {
        switch p.standing {
        case .open, .short:
            Button { buy(p) } label: { HStack(spacing: 4) { Text(Amount(String(p.price)).short); Sprite("gem", 16) } }.buttonStyle(ArcadeKey(color: .violet, wide: wide)).disabled(!can)
        case .most: Text("Max").font(.pixel(21)).foregroundStyle(hue).frame(maxWidth: wide ? .infinity : nil, minHeight: 44)
        case .waits(let title, let what):
            VStack(alignment: wide ? .leading : .trailing, spacing: 0) { Text(title); Text(what).foregroundStyle(p.closed ? Color.faint : .gold) }
                .font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: wide ? .infinity : nil, minHeight: 44, alignment: .leading)
        }
    }
    private func buy(_ p: PerkCard) {
        guard !pending.contains(p.item) else { return }
        pending.insert(p.item)
        Task {
            defer { pending.remove(p.item) }
            switch await game.tap(.learn(p.item, quoted: p.price)) {
            case .saved: problem(nil); bought[p.item, default: 0] += 1; Knock.key()
            case .priceChanged: problem(Brief.changed)
            case .refused(let why): problem(why)
            case .notSaved: problem(Brief.notSaved)
            }
        }
    }
}
#endif

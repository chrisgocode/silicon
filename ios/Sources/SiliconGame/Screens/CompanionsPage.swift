#if os(iOS)
import SwiftUI

extension Color {
    /// The color of a companion, for its frame and its bar. Its shape tells it apart as well.
    static func mate(_ companion: Item) -> Color {
        switch companion.rawValue {
        case "dynamo": Color(hex: 0x60f1c0); case "frost": Color(hex: 0x7aa7ff); case "echo": Color(hex: 0xbb9aff); case "atlas": Color(hex: 0xdcb58f); case "hunch": .ink
        case "pulse": .gold; case "chorus": .ember; case "quirk": Color(hex: 0xff9ed8); default: Color(hex: 0xd9d2ec)
        }
    }
}
/// The nine places and one card. Nothing moves when somebody arrives.
// @spec CLI-MATE-001, CLI-MATE-002, CLI-MATE-003, CLI-MATE-004, CLI-MATE-005, CLI-MATE-006, CLI-MATE-007, CLI-MATE-008, CLI-MATE-010, CLI-MATE-014
struct CompanionsView: View {
    let page: CompanionsPage, low: Bool, last: Item?, met: (Item) -> Void, tap: (Tap) async -> Bool
    @State private var chosen: Item?
    /// Whom the player meets now. Its first words stand above everything else.
    @State private var greeting: Item?
    @State private var asked: PairResult?
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    private var large: Bool { size.isAccessibilitySize }
    /// Where the height is short, both results of a pair still fit below the faces.
    private var small: Bool { low && !large }
    var body: some View {
        if let closed = page.closed {
            VStack(spacing: 12) { Sprite("lock", 43); Text(closed).multilineTextAlignment(.center) }.padding(.vertical, 12).frame(maxWidth: .infinity).card()
                .accessibilityElement(children: .combine).accessibilityIdentifier("hub.closed")
        } else {
            VStack(spacing: 8) {
                if large { ForEach(page.columns.indices, id: \.self) { i in column(page.columns[i]) } } else {
                    HStack(alignment: .top, spacing: 3) { ForEach(page.columns.indices, id: \.self) { i in column(page.columns[i]) } }
                }
                if let card = page.cards.first(where: { $0.face.item == chosen }) { detail(card) }
            }
            .onAppear { if chosen == nil, let first = page.first(after: last) { choose(first) } }
            .ask(asked.map { ($0.cost == 0 ? "Swap to " : "Choose ") + $0.name + "?" } ?? "", Binding { asked != nil } set: { if !$0 { asked = nil } }, detail: asked?.question, detailID: "pair.question",
                 (asked.map { r in [Answer(r.cost == 0 ? "Swap" : "Choose", "pair.confirm") { Task { if await tap(.join(r.item, quoted: r.cost ?? 0)) { Knock.reward() } } }] } ?? []) + [Answer("Cancel", "pair.cancel", .other)])
            .onChange(of: page.cards.flatMap(\.results).map(\.cost)) { asked = nil }
        }
    }
    private func choose(_ who: Item) {
        greeting = page.new.contains(who) ? who : nil
        chosen = who; met(who)
    }

    // MARK: The nine

    private func column(_ c: Column) -> some View {
        (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(VStackLayout(spacing: 0))) {
            seat(c.top)
            if let bottom = c.bottom {
                if !large {
                    Line().stroke(c.joined ? Color.sea : c.open ? .gold : .edge, style: .init(lineWidth: 4, dash: c.joined ? [] : [4, 4])).frame(width: 4, height: small ? 8 : 16).accessibilityHidden(true)
                }
                seat(bottom)
            }
        }.frame(maxWidth: .infinity)
    }
    private struct Line: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.midX, y: 0)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); return p } }
    @ViewBuilder private func seat(_ s: Seat) -> some View {
        if let level = s.level {
            let mine = chosen == s.face.item
            Button { choose(s.face.item) } label: {
                (large ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 1))) {
                    Sprite(Art.face(s.face.item), small ? 36 : 48)
                    Text(s.face.name).font(.pixel(18)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("Level \(level)").font(.pixel(16)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.6)
                }.padding(3).frame(maxWidth: .infinity, minHeight: small ? 76 : 88, alignment: large ? .leading : .center)
                    .background(mine ? Color.raised : .clear).border(mine ? Color.mate(s.face.item) : .clear, width: 2)
                    .overlay(alignment: .topTrailing) { if s.busy { Sprite("stack", 16, tint: .shade).padding(2).background(Color.sea) } }
                    .overlay(alignment: .topLeading) { if page.new.contains(s.face.item) { Text("NEW").tag() } }
                    .contentShape(Rectangle())
            }.buttonStyle(Quiet()).accessibilityElement(children: .ignore).accessibilityAddTraits(mine ? [.isButton, .isSelected] : .isButton).accessibilityLabel(s.spoken).accessibilityIdentifier("companion." + s.face.item.rawValue)
        } else if !large || s.steps != nil {
            (large ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 1))) {
                Sprite(Art.face(s.face.item, line: true), small ? 36 : 48).opacity(s.steps == nil ? 0.18 : 0.6)
                if let steps = s.steps { Text(steps == 1 ? "1 step" : "\(steps) steps").font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.6) }
            }.padding(3).frame(maxWidth: .infinity, minHeight: small ? 76 : 88, alignment: large ? .leading : .top)
                .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(s.spoken).accessibilityHidden(s.steps == nil).accessibilityIdentifier("companion.next")
        }
    }

    // MARK: The card

    private func detail(_ c: CompanionCard) -> some View {
        let hue = Color.mate(c.face.item), hello = greeting == c.face.item
        return VStack(spacing: 6) {
            VStack(alignment: .leading, spacing: small ? 4 : 7) {
                if hello { quote(c, small ? 20 : 24) }
                VStack(alignment: .leading, spacing: small ? 3 : 6) {
                    Ends { Text(c.face.name).font(.pixel(28)) } end: { Text("Level \(c.level)").font(.pixel(20)).foregroundStyle(Color.faint) }
                    Ends { Text(c.about).font(.pixel(21)) } end: { Text(c.value).font(.pixel(24)).foregroundStyle(Color.sea) }
                    Meter(share: c.share, color: hue)
                }.accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(c.spoken).accessibilityIdentifier("companion.card")
                if let partner = c.partner { pair(c, partner) }
            }.card(hue)
            if !hello { quote(c, 20) }
        }
    }
    private func quote(_ c: CompanionCard, _ size: CGFloat) -> some View {
        Text("“\(c.line)”").font(.pixel(size)).foregroundStyle(Color.mate(c.face.item)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity).accessibilityIdentifier("companion.line")
    }
    @ViewBuilder private func pair(_ c: CompanionCard, _ partner: Face) -> some View {
        Rectangle().fill(Color.edge).frame(height: 2)
        HStack(spacing: 6) {
            Sprite(Art.face(c.face.item), 24); Sprite(Art.face(partner.item), 24)
            Text(c.results.contains { $0.chosen } ? "With " + partner.name : "With " + partner.name + ", choose one").font(.pixel(20)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
        }.accessibilityElement(children: .combine)
        ForEach(c.results.filter { r in r.chosen || r.half || r.cost != nil }, id: \.item) { r in
            (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))) {
                Sprite(Art.work(r.item.rawValue), 24, tint: r.chosen ? .sea : .ink)
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.name).font(.pixel(22)).lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
                    Text(r.about).font(.pixel(18)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
                    if let change = r.changes.first {
                        HStack(spacing: 5) { Text(change.name); Text(change.was); Sprite("arrow", 14); Text(change.now).foregroundStyle(Color.sea) }.font(.pixel(18)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(r.spoken).accessibilityIdentifier("pair.result." + r.item.rawValue)
                if r.chosen { Sprite("check", 26).accessibilityHidden(true) } else if let cost = r.cost {
                    Button { asked = r } label: { if cost == 0 { Text("Swap").lineLimit(1).fixedSize() } else { HStack(spacing: 4) { Text("Choose \(cost)").lineLimit(1).fixedSize(); Sprite("gem", 16) } } }
                        .buttonStyle(ArcadeKey(color: .violet, filled: r.payable)).disabled(!r.payable).accessibilityLabel((cost == 0 ? "Swap to " : "Choose ") + r.spoken).accessibilityIdentifier("pair.choose." + r.item.rawValue)
                }
            }
        }
    }
}
#endif

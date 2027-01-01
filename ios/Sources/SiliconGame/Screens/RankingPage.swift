#if os(iOS)
import SwiftUI

/// The pages behind the key Ranking in the Hub.
enum RankingPage: String { case all = "Ranking", top = "Top 100", name = "Your name" }

// @spec CLI-RANK-003, CLI-RANK-007
struct RankingRoom: View {
    let game: Game
    @Binding var page: RankingPage?
    /// Something was sent and its answer is not there yet.
    @State private var sending = false
    /// The switch where the finger left it, until the server has answered.
    @State private var wanted: Bool?
    @State private var problem: String?
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    private var ranking: Ranking { game.ranking }
    private var large: Bool { size.isAccessibilitySize }
    var body: some View {
        let page = page ?? .all, rows = page == .top ? ranking.top ?? [] : ranking.rows
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button { self.page = page == .all ? nil : .all } label: { Sprite("arrow", 21).scaleEffect(x: -1).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .accessibilityLabel(page == .all ? "Back to the Hub" : "Back to the ranking").accessibilityIdentifier("hub.back")
                Text(page.rawValue).font(.pixel(28)).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }.padding(.horizontal, 4)
            if page == .name && ranking.standing != nil { name }
            else if page != .name && !rows.isEmpty || ranking.standing != nil && page == .all { if page == .top { top(rows) } else { all } }
            else { nothing }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("ranking.page.\(page == .all ? "all" : page == .top ? "top" : "name")")
        .feedback(problem ?? (rows.isEmpty ? nil : ranking.trouble), id: "ranking.problem") { problem = nil; game.ranking.trouble = nil }
        .task(id: page) { problem = nil; await load() }
    }
    private func load() async { if page == .top { await game.lookAtTop() } else { await game.lookAtRanking() } }

    /// Before the first answer, or instead of one.
    // @spec CLI-RANK-007
    private var nothing: some View {
        VStack(spacing: 16) {
            if let trouble = ranking.trouble {
                Sprite("trophy", 52, tint: .dull)
                Text(trouble).multilineTextAlignment(.center).accessibilityIdentifier("ranking.trouble")
                Button("Try again") { Task { sending = true; await load(); sending = false } }.buttonStyle(ArcadeKey(color: .sky)).disabled(sending).accessibilityIdentifier("ranking.again")
            } else { Loader() }
        }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Places

    // @spec CLI-RANK-004, CLI-RANK-005, CLI-RANK-006, CLI-RANK-015
    private var all: some View {
        GeometryReader { area in
            ScrollView {
                VStack(spacing: 8) {
                    card
                    VStack(spacing: 3) {
                        ForEach(ranking.rows) { r in
                            if r.gap { HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in Color.edge.frame(width: 5, height: 5) } }.frame(height: 9).accessibilityHidden(true) }
                            row(r).frame(maxHeight: large ? nil : 58)
                        }
                    }.accessibilityElement(children: .contain).accessibilityIdentifier("ranking.rows")
                    Spacer(minLength: 0)
                    (large ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
                        Button("Top 100") { page = .top }.buttonStyle(ArcadeKey(color: .sky, filled: false, wide: true)).accessibilityIdentifier("ranking.top")
                        Button("Your name") { page = .name }.buttonStyle(ArcadeKey(color: .sky, filled: false, wide: true)).accessibilityIdentifier("ranking.name")
                    }
                }.page().frame(minHeight: area.size.height).frame(height: large ? nil : area.size.height)
            }.scrollBounceBehavior(.basedOnSize)
        }
    }
    private var card: some View {
        let card = ranking.card, placed = if case .shown? = ranking.standing { true } else { false }
        return (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))) {
            Sprite("trophy", 43, tint: placed ? .gold : .dull)
            if placed, let first = card.lines.first {
                VStack(alignment: .leading, spacing: 0) {
                    Text(card.title).font(.pixel(40)).lineLimit(1).minimumScaleFactor(0.4)
                    Text(first).font(.pixel(19)).foregroundStyle(Color.faint).lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
                }.layoutPriority(1)
                if !large { Spacer(minLength: 0) }
                VStack(alignment: large ? .leading : .trailing, spacing: 2) { ForEach(card.lines.dropFirst(), id: \.self) { Text($0).font(.pixel(20)).lineLimit(large ? nil : 1).minimumScaleFactor(0.6) } }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    Text(card.title).font(.pixel(26)).lineLimit(large ? nil : 1).minimumScaleFactor(0.6)
                    ForEach(card.lines, id: \.self) { Text($0).font(.pixel(19)).foregroundStyle(Color.faint) }
                }
            }
        }.frame(minHeight: 58).card(placed ? .gold : .edge)
            .accessibilityElement(children: .ignore).accessibilityLabel((placed ? ["Place " + card.title] : [card.title]).joined() + " " + card.lines.joined(separator: ". ")).accessibilityIdentifier("ranking.card")
    }
    // @spec CLI-RANK-009
    private func top(_ rows: [RankRow]) -> some View {
        ScrollView { LazyVStack(spacing: 3) { ForEach(rows) { row($0).frame(minHeight: 48) } }.page() }
    }
    // @spec CLI-RANK-004, CLI-RANK-015
    private func row(_ r: RankRow) -> some View {
        let place = Text(r.place).font(.pixel(r.place.count > 4 ? 19 : 24)).foregroundStyle(r.number == 1 ? Color.gold : r.own ? .sea : .faint).lineLimit(1).minimumScaleFactor(0.5)
        let amount = HStack(spacing: 4) { Sprite("wave", 16); Text(r.operations.short).font(.pixel(21)).foregroundStyle(Color.sea).lineLimit(1) }
        return Group {
            if large {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) { place; Sprite("p\(r.portrait)", 32); if r.own { Text("YOU").tag() } }
                    Text(r.name); Text(r.stage).foregroundStyle(Color.faint); amount
                }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 8) {
                    place.frame(width: 46, alignment: .trailing)
                    Sprite("p\(r.portrait)", 32)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 5) { Text(r.name).font(.pixel(21)).lineLimit(1).minimumScaleFactor(0.6); if r.own { Text("YOU").tag().fixedSize() } }
                        Text(r.stage).font(.pixel(16)).foregroundStyle(Color.faint).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 0)
                    amount.fixedSize()
                }.padding(.trailing, 8).frame(maxWidth: .infinity, minHeight: 40, maxHeight: .infinity)
            }
        }.background(r.own ? Color(hex: 0x1b4547) : .deck).border(r.own ? Color.sea : r.number == 1 ? .gold : .dim, width: 2)
            .accessibilityElement(children: .ignore).accessibilityLabel(r.spoken).accessibilityIdentifier(r.own ? "ranking.own" : "ranking.row.\(r.number)")
    }

    // MARK: Your name

    // @spec CLI-RANK-010, CLI-RANK-011, CLI-RANK-013
    private var name: some View {
        ScrollView {
            VStack(spacing: 8) {
                VStack(spacing: 10) {
                    Sprite("p\(ranking.portrait ?? 0)", 64)
                    Text(ranking.name ?? "Your name comes with the next sync").font(.pixel(30)).multilineTextAlignment(.center).lineLimit(large ? nil : 1).minimumScaleFactor(0.5).accessibilityIdentifier("ranking.yours")
                    Button("Another name") { send { try await game.anotherName() } }.buttonStyle(ArcadeKey(color: .sky)).disabled(ranking.name == nil || sending).accessibilityIdentifier("ranking.another")
                }.padding(.vertical, 8).frame(maxWidth: .infinity).card()
                Text(Ranking.seen).foregroundStyle(Color.faint).fixedSize(horizontal: false, vertical: true).card().accessibilityIdentifier("ranking.seen")
                Toggle("Show me in the ranking", isOn: Binding { wanted ?? !ranking.hidden } set: { on in wanted = on; send { try await game.showInRanking(on) } }).toggleStyle(PixelToggle())
                    .disabled(ranking.name == nil).allowsHitTesting(!sending).card().accessibilityIdentifier("ranking.shown")
            }.page()
        }.scrollBounceBehavior(.basedOnSize)
    }
    private func send(_ work: @escaping () async throws -> Void) {
        guard !sending else { return }
        sending = true; problem = nil
        Task {
            do { try await work(); Knock.key() } catch { problem = (error as? NotNow)?.errorDescription ?? NotNow.offline.errorDescription }
            wanted = nil; sending = false
        }
    }
}
#endif

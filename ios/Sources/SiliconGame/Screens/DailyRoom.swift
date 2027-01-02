#if os(iOS)
import SwiftUI

/// The goals of today above the squares of the week. Every row and square keeps its place in every state.
// @spec CLI-DAILY-004, CLI-DAILY-005, CLI-DAILY-006, CLI-DAILY-007, CLI-DAILY-008, CLI-DAILY-009, CLI-DAILY-010, CLI-DAILY-012, CLI-DAILY-013, CLI-DAILY-016
struct DailyRoom: View {
    let page: DailyPage, tap: (Tap) async -> Bool
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    /// What a prize paid, for a moment after it was opened.
    @State private var paid: [Int: String] = [:]
    @State private var opened: [Int: Int] = [:]
    @State private var busy = false
    static let hues: [Color] = [.sky, .sea, .lime, .gold, .ember, .pink]
    private static let colors: [String: Color] = ["parts": .sky, "overclocks": .gold, "projects": .sea, "steps": .pink, "spend": .gold, "tasks": .ember, "upgrades": .sky, "operations": .sea, "companions": .lime, "climbs": Color(hex: 0x8fa8ff)]
    private var large: Bool { size.isAccessibilitySize }

    var body: some View {
        if large {
            ScrollView { VStack(spacing: 8) { ForEach(page.goals.indices, id: \.self) { goal(page.goals[$0], low: false) }; week(56) }.padding(8) }.scrollBounceBehavior(.basedOnSize)
        } else {
            GeometryReader { area in
                // The goals get a little less than half of the height.
                let room = area.size.height - 16, rows = Double(max(1, page.goals.count)), high = min(64, (room * 0.46 - 4 * (rows - 1)) / rows)
                VStack(spacing: 8) {
                    VStack(spacing: 4) { ForEach(page.goals.indices, id: \.self) { goal(page.goals[$0], low: high < 48).frame(height: high) } }
                    week(min(52, (room - high * rows - 4 * (rows - 1) - 8 - 4 * Double(DailyPage.rows - 1)) / Double(DailyPage.rows)))
                }.padding(.horizontal, 8).padding(.top, 2).frame(maxWidth: 580).frame(maxWidth: .infinity, alignment: .top)
            }
        }
    }

    // MARK: Today

    private func goal(_ g: DailyGoal, low: Bool) -> some View {
        let hue = Self.colors[g.kind.rawValue] ?? .violet
        return HStack(spacing: 9) {
            Sprite(g.icon, 21, tint: g.icon == "coin" ? nil : g.finished ? .sea : hue).frame(width: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(g.text).font(.pixel(low ? 19 : 22)).foregroundStyle(Color.ink)
                (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))) {
                    Text(g.finished ? g.need : "\(g.have) / \(g.need)").foregroundStyle(Color.faint)
                    if !large { Spacer(minLength: 6) }
                    HStack(spacing: 3) { Text("+" + page.pays); Sprite("coin", 16) }.foregroundStyle(g.finished ? Color.sea : .gold)
                }.font(.pixel(low ? 16 : 18))
            }.lineLimit(large ? nil : 1).minimumScaleFactor(0.6).padding(.bottom, low ? 4 : 0)
            if large { Spacer(minLength: 0) }
            ZStack {
                if g.finished { Sprite("check", 21, tint: .sea) } else {
                    Button { swap(g) } label: { Sprite("trade", 21, tint: .faint).frame(width: 48).frame(maxHeight: .infinity).frame(minHeight: large ? 56 : 0).contentShape(Rectangle()) }
                        .buttonStyle(Quiet()).disabled(!page.swaps || busy).opacity(page.swaps ? 1 : 0)
                }
            }.frame(width: 48).frame(maxHeight: .infinity).overlay(alignment: .leading) { if !g.finished, page.swaps { Color.edge.frame(width: 2) } }
        }.padding(.leading, 9).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(g.finished ? Color(hex: 0x1b2f38) : .deck)
            .overlay(alignment: .bottomLeading) { GeometryReader { a in hue.frame(width: a.size.width * g.share, height: 4).frame(maxHeight: .infinity, alignment: .bottom) }.opacity(g.finished ? 0 : 1) }
            .border(g.finished ? Color.sea : .edge, width: 2)
            .accessibilityElement(children: .ignore).accessibilityLabel(g.spoken).accessibilityAddTraits(.isStaticText)
            .accessibilityActions { if !g.finished, page.swaps { Button("Swap for another goal") { swap(g) } } }
            .accessibilityActivationPoint(UnitPoint(x: g.finished || !page.swaps ? 0.5 : 0.94, y: 0.5)).accessibilityIdentifier("goal." + g.kind.rawValue)
    }
    private func swap(_ g: DailyGoal) {
        guard !busy else { return }
        busy = true; Task { _ = await tap(.swapGoal(g.kind)); busy = false }
    }

    // MARK: The week

    private func week(_ height: Double) -> some View {
        VStack(spacing: 4) {
            ForEach(0..<DailyPage.rows, id: \.self) { row in
                HStack(spacing: 4) {
                    HStack(spacing: 4) {
                        ForEach(0..<DailyPage.row, id: \.self) { i in
                            let n = row * DailyPage.row + i + 1, on = n <= page.done
                            // The first goal of a week brings a prize of its own.
                            if let first = page.prizes.first, first.at == n, n % DailyPage.row != 0 { prize(first, Self.hues[row], small: true) }
                            else { (on ? Self.hues[row] : Color.closed).border(on ? Self.hues[row] : Color.dim, width: 2).accessibilityHidden(true) }
                        }
                    }
                    Group { if let end = page.prizes.first(where: { $0.at == (row + 1) * DailyPage.row }) { prize(end, Self.hues[row], small: false) } else { Color.clear } }.frame(width: large ? 150 : 124)
                }.frame(height: max(20, height))
            }
        }.accessibilityElement(children: .contain).accessibilityLabel(page.squares).accessibilityIdentifier("daily.week")
    }
    /// The first prize stands in a square. The others stand at the end of their row.
    private func prize(_ p: WeekPrize, _ hue: Color, small: Bool) -> some View {
        let waits = p.standing == .waits, told = paid[p.at]
        return Button { open(p) } label: {
            HStack(spacing: 4) {
                if p.standing == .taken, told == nil { Sprite("check", small ? 16 : 21, tint: small ? .shade : .sea) }
                else if small { Sprite("coin", 21).opacity(waits ? 1 : 0.5) }
                else { Text("+" + (told ?? p.text)); Sprite(p.insights ? "gem" : "coin", 16) }
            }.font(.pixel(20)).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                .foregroundStyle(waits ? Color.shade : told != nil ? .sea : .faint)
                .background(waits ? Color.gold : p.standing == .taken ? small ? hue : .clear : .closed)
                .overlay(alignment: .bottom) { if waits { Color.shade.opacity(0.35).frame(height: 4) } }
                .border(waits ? Color.ink : p.standing == .taken ? small ? hue : .clear : .edge, width: 2)
        }.buttonStyle(Quiet()).disabled(!waits || busy).burst(opened[p.at] ?? 0, .gold)
            .accessibilityElement(children: .ignore).accessibilityLabel(p.spoken).accessibilityAddTraits(waits ? .isButton : .isStaticText).accessibilityIdentifier("prize.\(p.at)")
    }
    private func open(_ p: WeekPrize) {
        guard !busy else { return }
        busy = true
        Task {
            if await tap(.openPrize(p.at)) {
                opened[p.at, default: 0] += 1; paid[p.at] = p.text; Knock.reward()
                Task { try? await Task.sleep(for: .seconds(2)); paid[p.at] = nil }
            }
            busy = false
        }
    }
}
#endif

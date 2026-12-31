#if os(iOS)
import SwiftUI

/// The last screen of the machine becomes the world in the middle of a star that someone else looks at. A touch goes to the end, and the next one leads back.
// @spec CLI-UNI-027, CLI-UNI-028, CLI-UNI-019
struct Ending: View {
    let page: UniversesPage, calm: Bool, close: () -> Void
    @State private var began = Date.now.timeIntervalSinceReferenceDate
    @State private var over = false
    static let seconds = 7.0
    /// The same star with everything done, as it looks from outside.
    private var star: UniversesPage {
        var p = page; p.full = nil; p.next = nil; p.land = nil
        p.points = p.points.map { var x = $0; x.opens = nil; x.runs = false; x.done = 0; return x }
        p.lines = p.lines.map { var x = $0; x.look = .complete; return x }; return p
    }
    var body: some View {
        GeometryReader { g in
            TimelineView(.animation(minimumInterval: calm ? 0.2 : nil, paused: over)) { t in frame(over ? Self.seconds : t.date.timeIntervalSinceReferenceDate - began, g.size) }
        }.background(Color(hex: 0x0a1016).ignoresSafeArea()).contentShape(Rectangle())
            .onTapGesture { if over { close() } else { over = true } }
            .task { try? await Task.sleep(for: .seconds(Self.seconds)); over = true }
            .accessibilityElement(children: .ignore).accessibilityAddTraits([.isButton, .isModal]).accessibilityLabel("Computers. System started. Awaiting instructions. Someone started me. I started someone.").accessibilityHint("Leads back").accessibilityIdentifier("ending")
    }
    private func frame(_ time: Double, _ size: CGSize) -> some View {
        // With less motion it is three pictures: the machine, the star with its card, and the last line.
        let way = calm ? (time < 2.2 ? 0 : 1) : min(1, max(0, time / 3.6)), smooth = way * way * (3 - 2 * way), lines = calm ? way : min(1, max(0, (time - 1.4) / 1.8))
        let wide = Double(min(size.width, 580)), high = min(Double(size.height) * 0.62, 440), plan = StarPlan(width: wide, height: high, label: 0), small = 38 * plan.cell, from = min(1, wide / 390) * 390
        return VStack(spacing: 12) {
            ZStack {
                StarLines(page: star, plan: plan, pair: [], heart: nil, dark: []).hueRotation(.degrees(150)).saturation(0.75).opacity(lines)
                StageImage(stage: .digitalSingularity, width: from).scaleEffect(pow(small / from, smooth))
            }.frame(width: wide, height: high)
            VStack(alignment: .leading, spacing: 6) {
                Text("Computers").font(.pixel(27))
                Text("System started. Awaiting instructions.").font(.pixel(21)).foregroundStyle(Color.ember)
            }.lineLimit(1).minimumScaleFactor(0.6).padding(12).frame(maxWidth: wide, alignment: .leading).background(Color(hex: 0x16232b)).border(Color.ember, width: 2).padding(.horizontal, 12).opacity(time >= (calm ? 2.2 : 3.6) ? 1 : 0)
            Text("Someone started me. I started someone.").font(.pixel(23)).multilineTextAlignment(.center).minimumScaleFactor(0.6).padding(.horizontal, 12).padding(.top, 8).opacity(time >= (calm ? 4.6 : 5.2) ? 1 : 0)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
#endif

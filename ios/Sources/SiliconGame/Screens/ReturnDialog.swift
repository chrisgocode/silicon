#if os(iOS)
import SwiftUI

// @spec CLI-NAV-023, CLI-NAV-024, CLI-NAV-031, CLI-UI-003, CLI-UI-005
struct ReturnDialog: View {
    let summary: ReturnSummary
    let report: () -> Void
    let dismiss: () -> Void
    @AccessibilityFocusState private var focused: Bool
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    @State private var contentHeight: CGFloat?

    private var cycles: String {
        let value = summary.netCycles
        if value.hasPrefix("-") { return "−" + Amount(String(value.dropFirst())).short }
        return value == "0" ? value : "+" + Amount(value).short
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea().contentShape(Rectangle())
            VStack(spacing: 6) {
                // Keep the same text elements at every size. Only the body scrolls.
                ScrollView {
                    earnings.frame(maxWidth: .infinity)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            contentHeight = ceil($0)
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: contentHeight)
                HStack(spacing: 10) {
                    Button(action: report) {
                        Sprite("book", 26).frame(minWidth: 26, minHeight: 42)
                    }.buttonStyle(ArcadeKey(color: .gold, filled: false))
                        .accessibilityLabel("Full return report").accessibilityIdentifier("return.report")
                    Button(action: dismiss) {
                        Text("Continue").font(.pixel(28)).lineLimit(1).minimumScaleFactor(0.45)
                            .frame(maxWidth: .infinity, minHeight: 42)
                    }.buttonStyle(ArcadeKey()).accessibilityIdentifier("continue")
                }
            }
            .padding(18).frame(maxWidth: 380)
            .background(Color.deck)
            .clipShape(Bezel())
            .overlay { Bezel().stroke(Color.gold, lineWidth: 2).allowsHitTesting(false) }
            .padding(.horizontal, 22).padding(.vertical, 12)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, dismiss)
            .onAppear { focused = true }
        }
    }

    private var earnings: some View {
        VStack(spacing: 12) {
            Text("WHILE AWAY").foregroundStyle(Color.gold).font(.pixel(26))
            HStack(spacing: 10) {
                Sprite("coin", 34)
                Text(cycles).font(.pixel(44)).lineLimit(1).minimumScaleFactor(0.4)
                    .foregroundStyle(summary.netCycles.hasPrefix("-") ? Color.gold : Color.sea)
            }
            Text("Net Cycles").font(.pixel(21)).padding(.top, -10)
            Rectangle().fill(Color.edge).frame(height: 2)
            row("wave", "Operations", "+" + Amount(summary.awayOperations).short, .sky)
            row("clock", "Time away", span(summary.awaySeconds), .ink)
            if summary.cappedSeconds > 0 {
                row("fire", "Time capped", span(summary.cappedSeconds), .gold)
            }
            if !summary.completed.isEmpty {
                row("flask", "Lab levels finished", String(summary.completed.count), .sea)
            }
            if let steps = summary.steps { detail("gem", steps, .violet) }
            ForEach(summary.orders, id: \.self) { order in detail("bot", order, .sea) }
            if let boosts = summary.overclocks { detail("bolt", boosts, .gold) }
            if let limit = summary.limit {
                Text(limit).font(.callout).foregroundStyle(Color.faint).multilineTextAlignment(.center)
            }
        }.padding(.vertical, 8).accessibilityElement(children: .combine)
            .accessibilityIdentifier("return.summary").accessibilityFocused($focused)
    }

    private func row(_ icon: String, _ label: String, _ value: String, _ hue: Color) -> some View {
        HStack(spacing: 10) {
            Sprite(icon, 22)
            let layout = textSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout(spacing: 6))
            layout {
                Text(label)
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(value)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.foregroundStyle(hue).font(.pixel(22))
    }

    private func detail(_ icon: String, _ text: String, _ hue: Color) -> some View {
        HStack(spacing: 10) {
            Sprite(icon, 22)
            Text(text).frame(maxWidth: .infinity, alignment: .leading)
        }.foregroundStyle(hue).font(.pixel(22))
    }

    private struct Bezel: Shape {
        func path(in rect: CGRect) -> Path {
            let w = rect.width, h = rect.height
            var p = Path()
            p.addLines([CGPoint(x: 6, y: 0), CGPoint(x: w-6, y: 0), CGPoint(x: w-6, y: 6),
                        CGPoint(x: w, y: 6), CGPoint(x: w, y: h-6), CGPoint(x: w-6, y: h-6),
                        CGPoint(x: w-6, y: h), CGPoint(x: 6, y: h), CGPoint(x: 6, y: h-6),
                        CGPoint(x: 0, y: h-6), CGPoint(x: 0, y: 6), CGPoint(x: 6, y: 6)])
            p.closeSubpath()
            return p
        }
    }
}
#endif

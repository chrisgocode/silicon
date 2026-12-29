#if os(iOS)
import SwiftUI

// @spec CLI-NAV-023, CLI-NAV-024, CLI-NAV-031, CLI-UI-003, CLI-UI-005
struct ReturnDialog<Links: View>: View {
    let summary: ReturnSummary
    let dismiss: () -> Void
    @ViewBuilder let links: () -> Links
    @AccessibilityFocusState private var focused: Bool
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize

    private var cycles: String {
        let value = summary.netCycles
        if value.hasPrefix("-") { return "−" + Amount(String(value.dropFirst())).short }
        return value == "0" ? value : "+" + Amount(value).short
    }

    var body: some View {
        Framed(escape: dismiss) {
            VStack(spacing: 8) { earnings; links() }
        } keys: {
            Button(action: dismiss) { Text("Continue").font(.pixel(28)).lineLimit(1).minimumScaleFactor(0.45).frame(minHeight: 42) }
                .buttonStyle(ArcadeKey(color: .sea, wide: true)).accessibilityIdentifier("continue")
        }.onAppear { focused = true }
    }

    private var earnings: some View {
        VStack(spacing: 12) {
            Text("WHILE AWAY").foregroundStyle(Color.gold).font(.pixel(26))
            HStack(spacing: 10) {
                Sprite("coin", 34)
                Text(cycles).font(.pixel(44)).lineLimit(1).minimumScaleFactor(0.4)
                    .foregroundStyle(summary.netCycles.hasPrefix("-") ? Color.gold : Color.sea)
            }.accessibilityElement(children: .ignore).accessibilityLabel(cycles + " Cycles").accessibilityAddTraits(.isStaticText)
            Rectangle().fill(Color.edge).frame(height: 2)
            row("wave", "Operations", "+" + Amount(summary.awayOperations).short, .sky)
            row("clock", "Time away", span(summary.awaySeconds), .ink)
            if summary.cappedSeconds > 0 {
                if summary.overheated { row("fire", "Overheated after", span(summary.awaySeconds - summary.cappedSeconds), .gold).accessibilityElement(children: .ignore).accessibilityLabel(summary.limit ?? "") }
                else { row("clock", "Time capped", span(summary.cappedSeconds), .gold) }
            }
            if !summary.completed.isEmpty {
                row("flask", "Lab levels", String(summary.completed.count), .sea)
            }
            if let steps = summary.steps { detail("gem", steps, .violet) }
            ForEach(summary.orders, id: \.self) { order in detail("bot", order, .sea) }
            if let boosts = summary.overclocks { detail("bolt", boosts, .gold) }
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
}
#endif

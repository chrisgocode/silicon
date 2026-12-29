#if os(iOS)
import SwiftUI

/// Said while a tap waits for the first answer about a newer save.
// @spec CLI-SYNC-030
struct HeldRow: View {
    var body: some View {
        ProgressView().frame(width: 44, height: 44)
            .accessibilityLabel("Checking for newer play").accessibilityIdentifier("held")
    }
}
/// What the machine may buy by itself, and how much it leaves.
// @spec CLI-UI-098, CLI-UI-110
struct OrdersView: View {
    let orders: OrdersPanel, change: (OrderSettings) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What the machine may buy").font(.pixel(24)).accessibilityAddTraits(.isHeader)
            Text(orders.text).font(.pixel(20)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("orders.text")
            toggle("Buy parts", \.parts, "orders.parts")
            toggle("Buy upgrades", \.upgrades, "orders.upgrades")
            toggle("Buy designs", \.designs, "orders.designs")
            VStack(alignment: .leading, spacing: 8) {
                Text("Cycles to keep").font(.pixel(20))
                (textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 6))) {
                    ForEach(OrdersPanel.reserves, id: \.self) { bps in
                        let chosen = bps == orders.settings.reserveBps
                        Button { var o = orders.settings; o.reserveBps = bps; change(o) } label: { Text(Words.percent(bps)).font(.pixel(19)).lineLimit(1) }
                            .buttonStyle(Tab(layer: .output, open: chosen)).accessibilityLabel("Keep \(Words.percent(bps)) of your Cycles").accessibilityAddTraits(chosen ? .isSelected : []).accessibilityIdentifier("orders.keep.\(bps)")
                    }
                }
            }
            .accessibilityElement(children: .contain).accessibilityLabel("Cycles to keep").accessibilityValue(Words.percent(orders.settings.reserveBps)).accessibilityIdentifier("orders.reserve")
        }
        .padding(.bottom, 8)
    }
    private func toggle(_ title: String, _ key: WritableKeyPath<OrderSettings, Bool>, _ id: String) -> some View {
        Toggle(title, isOn: Binding { orders.settings[keyPath: key] } set: { var o = orders.settings; o[keyPath: key] = $0; change(o) }).tint(Layer.output.fill).frame(minHeight: 44).accessibilityIdentifier(id)
    }
}
#endif

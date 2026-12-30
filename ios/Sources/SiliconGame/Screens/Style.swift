#if os(iOS)
import SwiftUI

/// Chip designers draw each layer of a circuit in its own color and hatching. Here blue metal is Core and green diffusion is Memory.
/// The copper contacts carry Power. Red marks the gate where they meet and violet is what leaves it.
typealias Layer = Ink.Layer
extension Layer {
    init(_ group: PartGroup) { self = switch group { case .compute: .metal; case .memory: .diffusion; case .power: .contact; case .network: .link; case .designs: .output } }
    init(_ item: Item) { self.init(PartGroup.allCases.first { $0.items.contains(item) } ?? .designs) }
    /// For controls with white text on them.
    var fill: Color { Color(hex: Palette.fill(self)) }
    /// For lines, symbols and links on the background.
    var line: Color { Color(hex: Palette.line(self)) }
    /// The slope of the hatching, so the layers differ without color too.
    var slope: Double { switch self { case .metal: 1; case .diffusion: -1; case .contact: 0; case .gate: 0.4; case .output: 2; case .cool: -2; case .link: -0.4; case .lab: 4 } }
}
extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let wafer = Color(hex: 0x131123), ink = Color(hex: 0xfff1ce), danger = Color(hex: Palette.danger)
    /// Rows of a list.
    static let raised = Color(hex: 0x29263e)
    /// Secondary text.
    static let faint = Color(hex: 0xc0b6d4)
}
// @spec CLI-LAY-019, CLI-LAY-020
extension View {
    func feedback(_ message: String?, id: String, dismiss: @escaping () -> Void = {}) -> some View {
        overlay(alignment: .top) {
            if let message { Feedback(message, id: id, dismiss: dismiss) }
        }
    }
}

/// Feedback lives over the task. A new message starts a new announcement and timer.
/// Persistent save actions are separate from these dismissible explanations.
struct Feedback: View {
    let text: String, id: String, dismiss: () -> Void
    @State private var hidden = false

    init(_ text: String, id: String, dismiss: @escaping () -> Void) {
        self.text = text
        self.id = id
        self.dismiss = dismiss
    }
    private func close() { hidden = true; dismiss() }
    var body: some View {
        Group {
            if !hidden {
                Button(action: close) {
                    HStack(spacing: 10) {
                        Text(text).multilineTextAlignment(.leading).font(.pixel(21)).fixedSize(horizontal: false, vertical: true)
                        Sprite("cross", 21)
                    }.padding(10).frame(minHeight: 44).background(Color.deck).border(Color.gold, width: 2)
                }.buttonStyle(Quiet()).foregroundStyle(Color.ink).padding(8)
                    .accessibilityLabel(text).accessibilityHint("Dismiss").accessibilityIdentifier(id)
            }
        }
        .task(id: text) {
            hidden = false
            AccessibilityNotification.Announcement(text).post()
            do { try await Task.sleep(for: .seconds(7)) } catch { return }
            close()
        }
    }
}
#endif

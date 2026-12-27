#if os(iOS)
import SwiftUI

/// Chip designers draw each layer of a circuit in its own color and hatching. Here blue metal is Core and green diffusion is Memory.
/// The copper contacts carry Power. Red marks the gate where they meet and violet is what leaves it.
typealias Layer = Ink.Layer
extension Layer {
    init(_ group: PartGroup) { self = switch group { case .compute: .metal; case .memory: .diffusion; case .power: .contact; case .designs: .output } }
    init(_ item: Item) { self.init(PartGroup.allCases.first { $0.items.contains(item) } ?? .designs) }
    /// For controls with white text on them.
    var fill: Color { Color(hex: Palette.fill(self)) }
    /// For lines, symbols and links on the background.
    var line: Color { Color(hex: Palette.line(self)) }
    /// The slope of the hatching, so the layers differ without color too.
    var slope: Double { switch self { case .metal: 1; case .diffusion: -1; case .contact: 0; case .gate: 0.4; case .output: 2; case .cool: -2 } }
}
extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let wafer = Color(hex: Palette.page), ink = Color(hex: Palette.ink), danger = Color(hex: Palette.danger)
    /// Rows of a list.
    static let raised = Color(hex: Palette.raised)
    /// Secondary text.
    static let faint = Color(hex: Palette.faint)
}
extension View {
    /// Apple's lists and bars on the same background as the game.
    // @spec CLI-UI-112, CLI-UI-113
    func onWafer() -> some View { scrollContentBackground(.hidden).background(Color.wafer).tint(Layer.metal.line) }
}
/// A list whose rows have the color of the game.
struct Rows<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { List { Group { content }.listRowBackground(Color.raised) }.onWafer() }
}
/// A part of such a list. Apple's own grey for headings is too weak on this background.
struct Part<Content: View>: View {
    let title: String, content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View { Section { content } header: { Text(title).foregroundStyle(Color.faint) } }
}
extension Font {
    /// Only the machine speaks in this typeface.
    static let voice = Font.system(.footnote, design: .monospaced)
    /// Numbers use the wide cut with fixed digits, so they do not jump while counting.
    static func figure(_ style: Font.TextStyle) -> Font { .system(style).weight(.semibold).width(.expanded).monospacedDigit() }
}
/// The same with seconds, for times that a purchase changes by less than a minute.
func fineSpan(_ seconds: Int) -> String { Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2)) }
/// 7,384 seconds reads as "2 hr, 3 min".
func span(_ seconds: Int) -> String {
    let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.days, .hours, .minutes]
    return Duration.seconds(seconds).formatted(.units(allowed: units, width: .abbreviated, maximumUnitCount: 2))
}
#endif

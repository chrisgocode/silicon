#if os(iOS)
import SwiftUI

/// Chip designers draw each layer of a circuit in its own color and hatching. Here blue metal is Core and green diffusion is Memory.
/// The copper contacts carry Power. Red marks the gate where they meet and violet is what leaves it.
enum Layer {
    case metal, diffusion, contact, gate, output
    init(_ group: PartGroup) { self = switch group { case .compute: .metal; case .memory: .diffusion; case .power: .contact; case .designs: .output } }
    init(_ item: Item) { self.init(PartGroup.allCases.first { $0.items.contains(item) } ?? .designs) }
    /// Dark enough for white text on it in both appearances.
    var fill: Color { switch self { case .metal: Color(hex: 0x2B50D8); case .diffusion: Color(hex: 0x0E7048); case .contact: Color(hex: 0x96470A); case .gate: Color(hex: 0xC4243F); case .output: Color(hex: 0x5B3FC4) } }
    /// For lines on the background.
    func line(_ dark: Bool) -> Color {
        guard dark else { return fill }
        return switch self { case .metal: Color(hex: 0x86A2FF); case .diffusion: Color(hex: 0x55D6A2); case .contact: Color(hex: 0xFFB37A); case .gate: Color(hex: 0xFF7489); case .output: Color(hex: 0xB7A4FF) }
    }
    /// The slope of the hatching, so the layers differ without color too.
    var slope: Double { switch self { case .metal: 1; case .diffusion: -1; case .contact, .gate: 0; case .output: 1 } }
}
extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let wafer = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.075, green: 0.078, blue: 0.19, alpha: 1) : UIColor(red: 0.925, green: 0.94, blue: 0.98, alpha: 1) })
    static let ink = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.93, green: 0.94, blue: 1, alpha: 1) : UIColor(red: 0.08, green: 0.09, blue: 0.2, alpha: 1) })
    /// Secondary text. It still has at least 4.5 to 1 contrast on the background.
    static let faint = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.72, green: 0.74, blue: 0.88, alpha: 1) : UIColor(red: 0.28, green: 0.3, blue: 0.44, alpha: 1) })
}
extension Font {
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

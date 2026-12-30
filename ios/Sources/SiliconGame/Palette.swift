/// Colors as 0xRRGGBB. The app is always dark, so there is one of each.
// @spec CLI-UI-112, CLI-UI-113
public enum Palette {
    public static let page: UInt32 = 0x0D0E22, ink: UInt32 = 0xEDF0FF, faint: UInt32 = 0xB8BDE0, danger: UInt32 = 0xFF7489
    /// The rows of a list on the page.
    public static let raised: UInt32 = 0x171933
    /// For lines, symbols and links on the page.
    public static func line(_ layer: Ink.Layer) -> UInt32 { switch layer { case .metal: 0x86A2FF; case .diffusion: 0x55D6A2; case .contact: 0xFFB37A; case .gate: 0xFF7489; case .output: 0xB7A4FF; case .cool: 0x4FD8FF } }
    /// The color that Build gives a section, and the picture its places. Research in the picture has the color of text.
    public static func section(_ group: PartGroup) -> UInt32 { 0 }
    /// For filled controls with white text. No control is about cooling.
    public static func fill(_ layer: Ink.Layer) -> UInt32 { switch layer { case .metal: 0x2B50D8; case .diffusion: 0x0E7048; case .contact: 0x96470A; case .gate: 0xC4243F; case .output: 0x5B3FC4; case .cool: 0x4FD8FF } }
}

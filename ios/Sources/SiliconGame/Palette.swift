/// Colors as 0xRRGGBB. The app is always dark, so there is one of each.
// @spec CLI-UI-112, CLI-UI-113
public enum Palette {
    public static let page: UInt32 = 0x0D0E22, ink: UInt32 = 0xEDF0FF, faint: UInt32 = 0xB8BDE0, danger: UInt32 = 0xFF7489
    /// The rows of a list on the page.
    public static let raised: UInt32 = 0x171933
    /// For lines, symbols and links on the page.
    public static func line(_ layer: Ink.Layer) -> UInt32 { switch layer { case .metal: 0x6FDCFF; case .diffusion: 0xC097FF; case .contact: 0xFFD267; case .link: 0xFF9D7A; case .gate: 0xFF888D; case .output: 0x60F1C0; case .cool: 0x78A4FF; case .lab: ink } }
    /// The color that Build gives a section, and the picture its places. Research in the picture has the color of text.
    // @spec CLI-PIC-069, CLI-PIC-073
    public static func section(_ group: PartGroup) -> UInt32 { switch group { case .compute: line(.metal); case .memory: line(.diffusion); case .power: line(.contact); case .network: line(.link); case .designs: line(.output) } }
    /// For filled controls with white text. No control is about cooling.
    public static func fill(_ layer: Ink.Layer) -> UInt32 { switch layer { case .metal: 0x2B50D8; case .diffusion: 0x0E7048; case .contact: 0x96470A; case .gate: 0xC4243F; case .link: 0xA33A17; case .output: 0x5B3FC4; case .cool: 0x4FD8FF; case .lab: raised } }
}

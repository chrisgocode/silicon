#if os(iOS)
import SwiftUI
import CoreText

extension Color {
    static let gold = Color(hex: 0xffd267), sea = Color(hex: 0x60f1c0), violet = Color(hex: 0xc097ff), ember = Color(hex: 0xff9d7a)
    /// Something that is not open yet: its line, its symbol and its ground.
    static let dim = Color(hex: 0x3a3357), dull = Color(hex: 0x6b628c), closed = Color(hex: 0x1b182e)
    static let coral = Color(hex: 0xff9d7a), pink = Color(hex: 0xff9bd2), lime = Color(hex: 0xb8f06a)
    static let sky = Color(hex: 0x6fdcff), deck = Color(hex: 0x211d36), edge = Color(hex: 0x554c73), shade = Color(hex: 0x090818)
}
extension Font {
    static let registered: Bool = {
        guard let url = Bundle.module.url(forResource: "Jersey10", withExtension: "ttf", subdirectory: "Arcade") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
    public static func pixel(_ size: CGFloat = 22) -> Font {
        _ = registered
        return .custom("Jersey10-Regular", size: size, relativeTo: .body)
    }
}
/// A symbol at the size nearest to the wanted one at which every pixel of it covers whole pixels of the screen.
// @spec CLI-PIC-055, CLI-LAY-023
struct Sprite: View {
    let key: String, size: CGFloat?
    /// Drawn in one color instead of its own.
    var tint: Color? = nil
    @SwiftUI.Environment(\.displayScale) private var scale
    init(_ key: String, _ size: CGFloat? = 26, tint: Color? = nil) { self.key = key; self.size = size; self.tint = tint }
    private static let cache = NSCache<NSString, UIImage>()
    static func available(_ key: String) -> Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if key == "p2", args.contains("-uiTest"), args.contains("missingArtUntilRestart") { return false }
        #endif
        return Bundle.module.url(forResource:key,withExtension:"png",subdirectory:"Arcade") != nil
    }
    private var image: UIImage { Self.art(key) }
    static func art(_ key: String) -> UIImage {
        if let cached = cache.object(forKey: key as NSString) { return cached }
        guard let url = Bundle.module.url(forResource: key, withExtension: "png", subdirectory: "Arcade"),
              let art = UIImage(contentsOfFile: url.path) else { return UIImage() }
        cache.setObject(art, forKey: key as NSString)
        return art
    }
    var body: some View {
        let art = image, cells = max(1, art.size.width * art.scale)
        let side = size.map { max(1, ($0 * scale / cells).rounded()) * cells / scale }
        Image(uiImage: art).renderingMode(tint == nil ? .original : .template).resizable().interpolation(.none).foregroundStyle(tint ?? .white)
            .frame(width: side, height: side).accessibilityHidden(true)
    }
}

// MARK: Controls

/// The key of every action. Pressed, its label sinks by two points. Without an action it is flat.
// @spec CLI-LAY-024
struct ArcadeKey: ButtonStyle {
    var color: Color = .gold
    var filled = true
    /// As wide as the page.
    var wide = false
    /// Keeps its color while it shows something that runs.
    var lit = false
    // Observe the native press. A zero-distance drag steals vertical pans from the task list.
    /// Called when a finger goes down and when it leaves. A quick tap acts before either call.
    var onPress: ((Bool) -> Void)? = nil
    @SwiftUI.Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let live = enabled || lit, solid = filled && live, down = configuration.isPressed && enabled
        configuration.label.font(.pixel()).padding(.horizontal, 9).padding(.vertical, 4)
            .frame(maxWidth: wide ? .infinity : nil).frame(minWidth: 44, minHeight: 44)
            .offset(y: down ? 2 : 0).contentShape(Rectangle())
            .foregroundStyle(!live ? Color.faint : filled ? Color.shade : color)
            .background(!live ? Color.deck : filled ? color : Color.raised, ignoresSafeAreaEdges: [])
            .overlay(alignment: .top) { if live && !down { Rectangle().fill(.white.opacity(solid ? 0.42 : 0.15)).frame(height: 3) } }
            .overlay(alignment: .bottom) { if live && !down { Rectangle().fill(Color.shade.opacity(0.35)).frame(height: 4) } }
            .overlay { if down { Color.shade.opacity(0.2) } }
            .border(live ? Color.shade : Color.edge, width: 2)
            .animation(nil, value: configuration.isPressed)
            .onChange(of:configuration.isPressed) { _, pressed in onPress?(pressed) }
    }
}
/// Rows, tabs and pictures that are buttons. They darken at once and never fade the way Apple's do.
struct Quiet: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.overlay { if configuration.isPressed { Color.shade.opacity(0.3).allowsHitTesting(false) } }
            .animation(nil, value: configuration.isPressed)
    }
}
/// One of several choices. Filled gold is left to what costs Cycles, so the chosen one is raised with a line in the color of its page.
// @spec CLI-LAY-024
struct Chip: ButtonStyle {
    let on: Bool
    var color = Color.gold
    /// Something behind it can be bought.
    var mark = false
    /// Nothing behind it is open yet. It looks like a closed tile of the Hub.
    var closed = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.pixel(20)).lineLimit(1).minimumScaleFactor(0.24).padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            .foregroundStyle(on ? Color.ink : Color.faint)
            .background(on || configuration.isPressed ? Color.raised : closed ? Color.closed : Color.deck)
            .overlay(alignment: .bottom) { if on { Rectangle().fill(color).frame(height: 4) } }
            .overlay(alignment: .bottomTrailing) { if mark { Color.sea.frame(width: 6, height: 6).padding(.trailing, 6).padding(.bottom, 9) } }
            .border(on ? Color.edge : closed ? Color.dim : Color.shade, width: 2)
            .animation(nil, value: configuration.isPressed)
    }
}
/// The game's own switch. VoiceOver and Switch Control still find a switch.
// @spec CLI-LAY-024
struct PixelToggle: ToggleStyle {
    @SwiftUI.Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label.multilineTextAlignment(.leading).foregroundStyle(enabled ? Color.ink : Color.faint)
                Spacer(minLength: 0)
                ZStack(alignment: on ? .trailing : .leading) {
                    Rectangle().fill(on && enabled ? Color.sea : Color.shade)
                    ZStack {
                        Rectangle().fill(on && enabled ? Color.shade : enabled ? Color.faint : Color.edge)
                        if on { Sprite("check", 16) }
                    }.frame(width: 22, height: 22).padding(4)
                }.frame(width: 54, height: 30).border(on && enabled ? Color.shade : Color.edge, width: 2)
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(Quiet())
            .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
    }
}
/// A price with the time until the balance pays for it.
// @spec CLI-UI-115
struct PriceTag: View {
    let price: Amount, wait: Int?
    var count = "1"
    var body: some View {
        HStack(spacing: 4) {
            Sprite("coin", 16); Text(price.short)
            if count != "1" { Text("×\(count)").font(.pixel(17)) }
            if let wait { Sprite("clock", 16).padding(.leading, 3); Text(Brief.wait(wait)).font(.pixel(18)) }
        }.lineLimit(1).minimumScaleFactor(0.5)
    }
    static func spoken(_ wait: Int?) -> String { "You need more Cycles." + (wait.map { " Enough in about " + Brief.wait($0) } ?? "") }
}
/// The knock of a key that did something, and a longer one for a skill or a stage.
// @spec CLI-UI-116
@MainActor enum Knock {
    /// Kept awake between taps, because a new one knocks late.
    private static let light = UIImpactFeedbackGenerator(style: .rigid)
    static func key() { light.impactOccurred(); light.prepare() }
    static func reward() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}
extension EnvironmentValues { @Entry var calm = false }
/// Pixels that fly out of what was just bought. With less motion its frame lights up instead.
// @spec CLI-UI-116
struct Burst: ViewModifier {
    let count: Int, color: Color
    @SwiftUI.Environment(\.calm) private var calm
    @State private var began: Date?
    private static let length = 0.45
    func body(content: Content) -> some View {
        content.overlay {
            if let began {
                TimelineView(.animation(paused: calm)) { t in
                    let age = calm ? 0 : min(1, max(0, t.date.timeIntervalSince(began) / Self.length))
                    Canvas { c, size in
                        let frame = CGRect(origin: .zero, size: size).insetBy(dx: 28, dy: 28)
                        if age < 0.4 { c.stroke(Path(frame.insetBy(dx: 1.5, dy: 1.5)), with: .color(color), lineWidth: 3) }
                        guard !calm else { return }
                        for i in 0..<14 {
                            // Spread around the frame, each a little faster or slower than its neighbor.
                            let turn = Double(i) / 14 * 2 * .pi, reach = 0.42 + 0.07 * age * Double(1 + i % 3)
                            let side = (6 * (1 - age)).rounded(.up)
                            let x = frame.midX + cos(turn) * frame.width * reach, y = frame.midY + sin(turn) * frame.height * reach
                            c.fill(Path(CGRect(x: x.rounded() - side / 2, y: y.rounded() - side / 2, width: side, height: side)), with: .color(i % 2 == 0 ? color : .ink))
                        }
                    }.padding(-28)
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }.task(id: count) {
            guard count > 0 else { return }
            began = .now
            try? await Task.sleep(for: .seconds(Self.length))
            began = nil
        }
    }
}
extension View { func burst(_ count: Int, _ color: Color) -> some View { modifier(Burst(count: count, color: color)) } }
extension Text {
    /// A word or number in the corner of a tab or tile.
    // @spec CLI-UI-114, CLI-HUB-008
    func tag() -> some View { font(.pixel(15)).lineLimit(1).foregroundStyle(Color.shade).padding(.horizontal, 5).padding(.vertical, 1).background(Color.gold) }
}
/// A word or number in the corner of a tab. The corner does not grow with the text, so the word shrinks into it.
// @spec CLI-UI-114
struct Corner: View {
    let text: String
    var body: some View {
        Text(text).font(.pixel(15)).lineLimit(1).minimumScaleFactor(0.2).foregroundStyle(Color.shade)
            .frame(width: text.count > 2 ? 22 : 11, height: 16).padding(.horizontal, 2).background(Color.gold)
    }
}
/// The green plus that says that something can be had here.
// @spec CLI-UI-114
struct Plus: View {
    var side: CGFloat = 16
    var body: some View {
        ZStack {
            Color.sea
            Rectangle().fill(Color.shade).frame(width: side - 6, height: 2)
            Rectangle().fill(Color.shade).frame(width: 2, height: side - 6)
        }.frame(width: side, height: side).accessibilityHidden(true)
    }
}
/// Two things at the ends of a line. At the largest text sizes the second goes below, so no word breaks.
// @spec CLI-LAY-023
struct Ends<Start: View, End: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder let start: Start
    @ViewBuilder let end: End
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    var body: some View {
        if size.isAccessibilitySize { VStack(alignment: .leading, spacing: 4) { start; end }.frame(maxWidth: .infinity, alignment: .leading) }
        else { HStack(spacing: spacing) { start; Spacer(minLength: 0); end } }
    }
}
/// Things in a line that go on below where they no longer fit.
// @spec CLI-TREE-031
struct Wrapping: Layout {
    var spacing: CGFloat = 8, line: CGFloat = 4
    private func rows(_ views: Subviews, _ width: CGFloat) -> (places: [CGPoint], sizes: [CGSize], height: CGFloat) {
        var places: [CGPoint] = [], sizes: [CGSize] = [], x: CGFloat = 0, y: CGFloat = 0, tall: CGFloat = 0
        for v in views {
            let s = v.sizeThatFits(.init(width: width, height: nil))
            if x > 0, x + s.width > width { x = 0; y += tall + line; tall = 0 }
            places.append(CGPoint(x: x, y: y)); sizes.append(s); x += s.width + spacing; tall = max(tall, s.height)
        }
        return (places, sizes, y + tall)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { let w = proposal.width ?? 320; return CGSize(width: w, height: rows(subviews, w).height) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = rows(subviews, bounds.width)
        for (i, v) in subviews.enumerated() { v.place(at: CGPoint(x: bounds.minX + r.places[i].x, y: bounds.minY + r.places[i].y), proposal: .init(r.sizes[i])) }
    }
}
/// Three squares that light up in turn. Appears only once something takes noticeably long, so nothing flickers.
// @spec CLI-LAY-024
struct Loader: View {
    @SwiftUI.Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("reduceMotion") private var preference = false
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.2, paused: reduced || preference)) { time in
            let lit = reduced || preference ? -1 : Int(time.date.timeIntervalSinceReferenceDate * 4) % 3
            HStack(spacing: 4) { ForEach(0..<3, id: \.self) { i in Rectangle().fill(lit < 0 || i == lit ? Color.sea : Color.edge).frame(width: 7, height: 7) } }
        }.frame(minWidth: 34, minHeight: 20).accessibilityElement(children: .ignore).accessibilityLabel("Working").accessibilityAddTraits(.updatesFrequently)
    }
}
struct Meter: View {
    var share: Double, color = Color.gold
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.raised)
                Rectangle().fill(color).frame(width: g.size.width * max(0,min(share,1)))
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.35)).frame(height: 2) }
            }.border(Color.shade, width: 2)
        }.frame(height: 11).accessibilityHidden(true)
    }
}

// MARK: Surfaces

/// The notched frame of everything that opens over the game.
struct Bezel: Shape {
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
/// A window over the dimmed game. Its body scrolls when it has to, and its keys stay in reach.
// @spec CLI-LAY-012, CLI-LAY-024
struct Framed<Content: View, Keys: View>: View {
    let escape: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let keys: Keys
    @State private var height: CGFloat?
    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea().contentShape(Rectangle())
            VStack(spacing: 8) {
                ScrollView {
                    content.frame(maxWidth: .infinity).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = ceil($0) }
                }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden).frame(maxHeight: height)
                keys
            }.padding(18).frame(maxWidth: 380).background(Color.deck).clipShape(Bezel())
                .overlay { Bezel().stroke(Color.gold, lineWidth: 2).allowsHitTesting(false) }
                .padding(.horizontal, 22).padding(.vertical, 12)
                .accessibilityElement(children: .contain).accessibilityIdentifier("window").accessibilityAddTraits(.isModal).accessibilityAction(.escape, escape)
        }.font(.pixel()).foregroundStyle(Color.ink).buttonStyle(Quiet())
    }
}
extension View {
    /// One block of a page.
    func card(_ line: Color = .edge) -> some View {
        padding(10).frame(maxWidth: .infinity, alignment: .leading).background(Color.deck).border(line, width: 2)
    }
    /// What every page has in common: the margin, the width on a tablet and no scroll bar.
    // @spec CLI-LAY-024
    func page() -> some View {
        frame(maxWidth: 580, alignment: .leading).padding(8).frame(maxWidth: .infinity)
    }
}
struct LoopArt: View {
    var key: String, playing: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.16, paused: !playing)) { time in
            Sprite(key + String(playing ? Int(time.date.timeIntervalSinceReferenceDate * 6) % 8 : 0), nil)
        }
    }
}
// @spec CLI-NAV-006, CLI-NAV-007, CLI-NAV-012
extension View {
    @ViewBuilder func rememberOffset(_ offset: Binding<CGFloat>) -> some View {
        if #available(iOS 18, *) { modifier(TaskScroll(offset:offset)) }
        else { self }
    }
}

@available(iOS 18, *)
private struct TaskScroll: ViewModifier {
    @Binding var offset: CGFloat
    @State private var position = ScrollPosition(edge:.top)

    func body(content:Content) -> some View {
        content.scrollPosition($position)
            .task {
                guard offset > 0 else { return }
                await Task.yield()
                if !Task.isCancelled { position.scrollTo(y:offset) }
            }
            .onScrollPhaseChange { _, phase, context in
                if phase == .idle {
                    let g = context.geometry
                    offset = max(0,g.contentOffset.y + g.contentInsets.top)
                }
            }
    }
}
#endif

#if os(iOS)
import SwiftUI
import CoreText

extension Color {
    static let gold = Color(hex: 0xffd267), sea = Color(hex: 0x60f1c0), violet = Color(hex: 0xc097ff)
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
// @spec CLI-PIC-055
struct Sprite: View {
    let key: String, size: CGFloat?
    init(_ key: String, _ size: CGFloat? = 26) { self.key = key; self.size = size }
    private static let cache = NSCache<NSString, UIImage>()
    static func available(_ key: String) -> Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if key == "p2", args.contains("-uiTest"), args.contains("missingArtUntilRestart") { return false }
        #endif
        return Bundle.module.url(forResource:key,withExtension:"png",subdirectory:"Arcade") != nil
    }
    private var image: UIImage {
        if let cached = Self.cache.object(forKey: key as NSString) { return cached }
        guard let url = Bundle.module.url(forResource: key, withExtension: "png", subdirectory: "Arcade"),
              let art = UIImage(contentsOfFile: url.path) else { return UIImage() }
        Self.cache.setObject(art, forKey: key as NSString)
        return art
    }
    var body: some View {
        Image(uiImage: image).renderingMode(.original).resizable().interpolation(.none)
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}
struct ArcadeKey: ButtonStyle {
    var color: Color = .gold
    var filled = true
    // Observe the native press. A zero-distance drag steals vertical pans from the task list.
    var onPress: (() -> Void)? = nil
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.pixel()).padding(.horizontal, 9).padding(.vertical, 4)
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            .foregroundStyle(filled ? Color.shade : color)
            .background(filled ? color : Color.raised)
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(filled ? 0.42 : 0.15)).frame(height: 3) }
            .overlay(alignment: .bottom) { Rectangle().fill(Color.shade.opacity(0.35)).frame(height: 4) }
            .border(Color.shade, width: 2).brightness(configuration.isPressed ? -0.15 : 0)
            .onChange(of:configuration.isPressed) { _, pressed in if pressed { onPress?() } }
    }
}
struct Rail: View {
    var text: String, icon: String, hue = Color.gold
    var body: some View {
        HStack { Sprite(icon, 28); Text(text).font(.pixel(31)).foregroundStyle(hue); Spacer() }
            .padding(.horizontal, 12).frame(minHeight: 50).background(Color.deck)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text).accessibilityAddTraits(.isHeader)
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

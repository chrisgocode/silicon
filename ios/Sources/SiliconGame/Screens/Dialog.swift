#if os(iOS)
import SwiftUI

/// One answer in a dialog. The dialog has closed before `work` runs.
struct Answer {
    enum Kind { case main, other, danger }
    let label: String, id: String, kind: Kind, work: () -> Void
    init(_ label: String, _ id: String, _ kind: Kind = .main, _ work: @escaping () -> Void = {}) { self.label = label; self.id = id; self.kind = kind; self.work = work }
}
/// The question itself. Apple's alerts and action sheets cannot use the game's typeface.
struct DialogCard: View {
    let title: String, detail: String?, detailID: String, answers: [Answer], choose: (Answer) -> Void, escape: () -> Void
    var body: some View {
        Framed(escape: escape) {
            VStack(spacing: 12) {
                Text(title).font(.pixel(28)).foregroundStyle(Color.gold).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                if let detail { Text(detail).font(.pixel(21)).multilineTextAlignment(.center).accessibilityIdentifier(detailID) }
                ForEach(answers, id: \.id) { a in
                    Button(a.label) { choose(a) }.multilineTextAlignment(.center)
                        .buttonStyle(ArcadeKey(color: a.kind == .danger ? .danger : a.kind == .other ? .ink : .sky, filled: a.kind == .main, wide: true)).accessibilityIdentifier(a.id)
                }
            }
        } keys: { EmptyView() }
    }
}
extension View {
    /// Opens a window in place. Without the transaction its dark background slides up with it.
    // @spec CLI-LAY-012, CLI-LAY-025
    func window<Content: View>(_ shown: Binding<Bool>, closed: @escaping () -> Void = {}, @ViewBuilder _ content: @escaping () -> Content) -> some View {
        fullScreenCover(isPresented: shown, onDismiss: closed) { content().presentationBackground(.clear) }
            .transaction(value: shown.wrappedValue) { $0.disablesAnimations = true }
    }
    // @spec CLI-LAY-012, CLI-LAY-019, CLI-LAY-020
    func ask(_ title: String, _ shown: Binding<Bool>, detail: String? = nil, detailID: String = "dialog.detail", _ answers: [Answer]) -> some View {
        modifier(Asking(title: title, detail: detail, detailID: detailID, answers: answers, shown: shown))
    }
}
private struct Asking: ViewModifier {
    let title: String, detail: String?, detailID: String, answers: [Answer]
    @Binding var shown: Bool
    @State private var chosen: Answer?
    func body(content: Content) -> some View {
        content.window($shown, closed: { let a = chosen; chosen = nil; a?.work() }) {
            DialogCard(title: title, detail: detail, detailID: detailID, answers: answers, choose: { chosen = $0; shown = false }, escape: { shown = false })
        }
    }
}

/// The bar of every page over the game: the way back, the name and at most one action.
// @spec CLI-LAY-020
struct PageBar<Action: View>: View {
    let title: String, leave: String, leaveID: String, back: () -> Void
    @ViewBuilder let action: Action
    @SwiftUI.Environment(\.dynamicTypeSize) private var size
    init(_ title: String, leave: String = "‹ Back", id: String = "back", back: @escaping () -> Void, @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.title = title; self.leave = leave; leaveID = id; self.back = back; self.action = action()
    }
    private var name: some View { Text(title).font(.pixel(28)).foregroundStyle(Color.gold).accessibilityAddTraits(.isHeader) }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Button(leave, action: back).buttonStyle(ArcadeKey(color: .sky, filled: false)).accessibilityIdentifier(leaveID)
                if !size.isAccessibilitySize { name }
                Spacer(minLength: 0)
                action
            }
            if size.isAccessibilitySize { name }
        }.padding(8).background(Color.deck)
            .overlay(alignment: .bottom) { Color.edge.frame(height: 2) }
    }
}
/// Something that is being fetched, with the words beside it.
struct Working: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { HStack(spacing: 10) { Loader(); Text(text) }.accessibilityElement(children: .ignore).accessibilityLabel(text) }
}

/// What went wrong with an action, shown over the page that holds it.
struct Problem: PreferenceKey {
    struct Said: Equatable, Sendable { var text: String, id: String }
    static let defaultValue: Said? = nil
    static func reduce(value: inout Said?, nextValue: () -> Said?) { value = value ?? nextValue() }
}
extension View {
    func problem(_ text: String?, id: String) -> some View { preference(key: Problem.self, value: text.map { .init(text: $0, id: id) }) }
    func showsProblems() -> some View { overlayPreferenceValue(Problem.self, alignment: .top) { p in if let p { Feedback(p.text, id: p.id) {} } } }
}

/// Shown instead of the game while its save cannot be opened.
public struct CannotOpen: View {
    let retry: () -> Void
    public init(retry: @escaping () -> Void) { self.retry = retry }
    public var body: some View {
        VStack(spacing: 16) {
            Sprite("save", 52)
            Text("SILICON cannot open").font(.pixel(32)).accessibilityAddTraits(.isHeader)
            Text("Your save is safe. Free some storage and try again.")
            Button("Try again", action: retry).buttonStyle(ArcadeKey())
        }.multilineTextAlignment(.center).padding(24).frame(maxWidth: 420).frame(maxWidth: .infinity, maxHeight: .infinity)
            .font(.pixel()).foregroundStyle(Color.ink).background(Color.wafer.ignoresSafeArea())
    }
}
#endif

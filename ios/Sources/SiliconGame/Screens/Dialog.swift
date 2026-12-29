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
    let title: String, detail: String?, detailID: String, answers: [Answer], choose: (Answer) -> Void
    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            GeometryReader { area in ScrollView {
                VStack(spacing: 12) {
                    Text(title).font(.pixel(28)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                    if let detail { Text(detail).font(.pixel(21)).multilineTextAlignment(.center).accessibilityIdentifier(detailID) }
                    ForEach(answers, id: \.id) { a in
                        Button { choose(a) } label: { Text(a.label).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
                            .buttonStyle(ArcadeKey(color: a.kind == .danger ? .danger : .gold, filled: a.kind == .main)).accessibilityIdentifier(a.id)
                    }
                }.padding(18).frame(maxWidth: 340).background(Color.deck).border(Color.gold, width: 2).padding(20)
                    .frame(maxWidth: .infinity, minHeight: area.size.height)
            }.scrollBounceBehavior(.basedOnSize) }
        }
        .font(.pixel()).foregroundStyle(Color.ink).buttonStyle(.plain).accessibilityAddTraits(.isModal)
    }
}
private struct Asking: ViewModifier {
    let title: String, detail: String?, detailID: String, answers: [Answer]
    @Binding var shown: Bool
    @State private var chosen: Answer?
    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $shown, onDismiss: { let a = chosen; chosen = nil; a?.work() }) {
            DialogCard(title: title, detail: detail, detailID: detailID, answers: answers) { chosen = $0; shown = false }
                .presentationBackground(.clear)
                .accessibilityAction(.escape) { shown = false }
        }
        // A dialog appears in place. Without this the dark background slides up with it.
        .transaction(value: shown) { $0.disablesAnimations = true }
    }
}
extension View {
    // @spec CLI-LAY-012, CLI-LAY-019, CLI-LAY-020
    func ask(_ title: String, _ shown: Binding<Bool>, detail: String? = nil, detailID: String = "dialog.detail", _ answers: [Answer]) -> some View {
        modifier(Asking(title: title, detail: detail, detailID: detailID, answers: answers, shown: shown))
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
    }
}
/// Apple's spinner sets the font of its own label, so the words stand beside it.
struct Working: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { HStack(spacing: 10) { ProgressView(); Text(text) }.accessibilityElement(children: .combine) }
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
            Text("Your save was not changed. Free some space on this device and try again.")
            Button("Try again", action: retry).buttonStyle(ArcadeKey())
        }.multilineTextAlignment(.center).padding(24).frame(maxWidth: 420).frame(maxWidth: .infinity, maxHeight: .infinity)
            .font(.pixel()).foregroundStyle(Color.ink).background(Color.wafer.ignoresSafeArea())
    }
}
#endif

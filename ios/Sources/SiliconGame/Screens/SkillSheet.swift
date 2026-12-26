#if os(iOS)
import SwiftUI

// The skill tree, from rule version 4 on. A branch is drawn as one trace on the chip with a contact at each place.

/// The row below Designs that opens the tree.
// @spec CLI-UI-081, CLI-UI-083, CLI-UI-084
struct SkillsTab: View {
    let row: SkillsRow, open: () -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        let large = textSize.isAccessibilitySize, layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        Button(action: open) {
            layout {
                Text("Skill tree").font(.headline)
                Text(row.text).font(.footnote.weight(.medium))
                if !large { Spacer(minLength: 0) }
                if row.isNew { NewMark() }
                if row.affordable { Text("Can learn").font(.footnote.weight(.medium)) }
            }
        }
        .buttonStyle(Tab(layer: .output, open: false)).accessibilityLabel(row.spoken).accessibilityIdentifier("skills")
    }
}

/// The open tree: what can be spent, one branch at a time, and the way to rearrange it.
// @spec CLI-UI-085, CLI-UI-086, CLI-UI-092, CLI-UI-096, CLI-UI-107
struct SkillSheet: View {
    let game: Game
    @State private var asked: SkillRow?
    @State private var problem: String?
    @SwiftUI.Environment(\.dismiss) private var dismiss
    @SwiftUI.Environment(\.colorScheme) private var scheme
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    private var large: Bool { textSize.isAccessibilitySize }

    var body: some View {
        Group {
            if let tree = game.screen.tree { page(tree) } else { Color.wafer.onAppear { dismiss() } }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(Color.wafer).foregroundStyle(Color.ink)
        .tint(Layer.metal.line(scheme == .dark))
        // A choice between two is the only one that asks.
        .alert(asked.map { "Learn \($0.name)?" } ?? "", isPresented: Binding { asked != nil } set: { if !$0 { asked = nil } }, presenting: asked) { skill in
            Button("Learn \(skill.name)") { learn(skill) }; Button("Cancel", role: .cancel) {}
        } message: { Text($0.question ?? "") }
    }
    /// Apple's title bar stops growing at large text sizes. This one does not.
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Skill tree").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button { dismiss() } label: { Text("Done").font(.headline).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.foregroundStyle(Layer.metal.line(scheme == .dark)).accessibilityIdentifier("tree.close")
        }
        .padding(.horizontal, 20).padding(.top, 12).frame(maxWidth: 640).frame(maxWidth: .infinity).background(Color.wafer)
    }
    private func page(_ tree: SkillTree) -> some View {
        ScrollViewReader { view in ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let plan = tree.rearranging { PlanOfSkills(plan: plan); if large { controls(plan) } } else { head(tree) }
                branches(tree)
                if let b = tree.branches.first(where: { $0.id == tree.open }) { branch(b, tree.rearranging).id("branch") }
                if tree.rearranging == nil, tree.canRearrange {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("You can choose your skills again once in every stage.").font(.subheadline).fixedSize(horizontal: false, vertical: true).foregroundStyle(Color.faint)
                        Button("Rearrange skills") { problem = nil; game.rearrange() }.buttonStyle(ChoiceStyle(main: false)).accessibilityIdentifier("rearrange")
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 16).frame(maxWidth: 640).frame(maxWidth: .infinity).id("page")
        }
        // What a rebuild changes and what it did stand at the top, and its button stands at the end of a branch.
        .onChange(of: tree.rearranging == nil) { view.scrollTo("page", anchor: .top) }
        // The list of branches fills the screen at large text sizes, so the opened one would stay out of sight.
        .onChange(of: tree.open) { if large { view.scrollTo("branch", anchor: .top) } }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // At large text sizes the buttons would cover the tree, so they stand at its top.
            let plan = large ? nil : tree.rearranging
            if problem != nil || game.screen.held != nil || plan != nil {
                VStack(alignment: .leading, spacing: 12) {
                    if let problem { Label(problem, systemImage: "exclamationmark.triangle").font(.callout).accessibilityIdentifier("tree.problem") }
                    if game.screen.held != nil { HeldRow() }
                    if let plan { controls(plan) }
                }
                .padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity).background(Color.wafer)
                .overlay(alignment: .top) { Rectangle().fill(Color.ink).frame(height: 1) }
            }
        } }
    }
    private func head(_ tree: SkillTree) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Words.insights(tree.insights) + " to spend").font(.figure(.title2)).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("tree.insights")
            Text(tree.next ?? "Every step is reached, so there are no more Insights to earn.").font(.subheadline).foregroundStyle(Color.faint).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Words.aloud(tree.next ?? "Every step is reached, so there are no more Insights to earn.")).accessibilityIdentifier("tree.next")
            if let message = tree.message { Label(message, systemImage: "checkmark").font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true).padding(.top, 4).accessibilityIdentifier("tree.message") }
        }
    }
    private func branches(_ tree: SkillTree) -> some View {
        Columns(count: large ? 1 : 2, spacing: 8) {
            ForEach(tree.branches, id: \.id) { b in
                Button { game.show(branch: b.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(b.name).font(.headline)
                        Text(tree.rearranging.map { "\($0.chosen(b)) chosen" } ?? "\(b.learned) learned" + (b.canLearn ? ", can learn" : "")).font(.footnote.weight(.medium))
                    }
                }
                .buttonStyle(Tab(layer: .output, open: b.id == tree.open)).accessibilityLabel(tree.rearranging.map { "\(b.name). \($0.chosen(b)) \($0.chosen(b) == 1 ? "skill" : "skills") chosen." } ?? b.spoken).accessibilityAddTraits(b.id == tree.open ? .isSelected : []).accessibilityIdentifier("branch.\(b.id)")
            }
        }
    }
    // @spec CLI-UI-086, CLI-UI-087
    private func branch(_ b: SkillBranch, _ plan: Rearranging?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(b.places.enumerated()), id: \.offset) { i, place in
                let has = { (p: SkillPlace) in p.skills.contains { plan?.marked.contains($0.item) ?? ($0.standing == .learned) } }
                HStack(alignment: .top, spacing: 14) {
                    if !large { Trace(filled: has(place), first: i == 0, last: i == b.places.count - 1, reached: i > 0 && has(b.places[i - 1]) && has(place), leaves: has(place) && i + 1 < b.places.count && has(b.places[i + 1])) }
                    VStack(alignment: .leading, spacing: 10) {
                        if let heading = place.heading { Text(heading).font(.headline).accessibilityAddTraits(.isHeader) }
                        ForEach(place.skills, id: \.item) { skill in
                            SkillView(skill: skill, marked: plan.map { $0.marked.contains(skill.item) }, learn: { if skill.question == nil { learn(skill) } else { asked = skill } }, mark: { game.mark(skill.item) })
                        }
                        // The settings stand below the skill that they belong to.
                        if let orders = b.orders, orders.place == i, plan == nil { OrdersView(orders: orders) { game.change(orders: $0) }.padding(.top, 8) }
                    }
                    .padding(.bottom, 22)
                }
            }
        }
    }
    // @spec CLI-UI-094, CLI-UI-095
    private func controls(_ plan: Rearranging) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(plan.left < 0 ? "\(Words.insights(-plan.left)) too many" : "\(Words.insights(plan.left)) left").font(.figure(.headline)).accessibilityIdentifier("rebuild.left")
            if let why = plan.refusal ?? plan.why { Text(why).font(.subheadline).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("rebuild.why") }
            (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
                Button("Rebuild") { Task { say(await game.confirmRebuild()) } }.buttonStyle(ChoiceStyle(main: true)).disabled(!plan.ready).accessibilityLabel("Rebuild with the marked skills").accessibilityIdentifier("rebuild.confirm")
                Button("Keep my skills") { problem = nil; game.stopRearranging() }.buttonStyle(ChoiceStyle(main: false)).accessibilityIdentifier("rebuild.cancel")
            }
        }
    }
    // @spec CLI-UI-091, CLI-UI-108
    private func learn(_ skill: SkillRow) { Task { say(await game.tap(.learn(skill.item, quoted: skill.cost))) } }
    private func say(_ outcome: TapOutcome) {
        problem = switch outcome {
        case .saved: nil
        case .priceChanged(let cost): "This now costs \(Words.insights(Int(cost) ?? 0)). Nothing was spent. Tap again if you want it."
        case .refused(let why): why
        case .notSaved: "This was not saved. Free some space on this device, then try again."
        }
        if let problem { AccessibilityNotification.Announcement(problem).post() }
    }
}
/// Columns of the same width, filled row by row. A lazy grid drops what leaves the screen, and then Apple's audit cannot follow a text through the text sizes.
private struct Columns: Layout {
    let count: Int, spacing: Double
    private func rows(_ width: Double, _ subviews: Subviews) -> (column: Double, heights: [Double]) {
        let column = max(0, (width - spacing * Double(count - 1)) / Double(count))
        return (column, stride(from: 0, to: subviews.count, by: count).map { i in subviews[i..<min(i + count, subviews.count)].map { $0.sizeThatFits(ProposedViewSize(width: column, height: nil)).height }.max() ?? 0 })
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width, heights = rows(width, subviews).heights
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * Double(max(0, heights.count - 1)))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (column, heights) = rows(bounds.width, subviews); var y = bounds.minY
        for (i, height) in heights.enumerated() {
            for j in 0..<min(count, subviews.count - i * count) { subviews[i * count + j].place(at: CGPoint(x: bounds.minX + Double(j) * (column + spacing), y: y), proposal: ProposedViewSize(width: column, height: height)) }
            y += height + spacing
        }
    }
}
/// Said while a tap waits for the first answer about a newer save.
// @spec CLI-SYNC-030
struct HeldRow: View {
    var body: some View { HStack(spacing: 8) { ProgressView(); Text("Looking for newer play from your other device").font(.callout) }.accessibilityElement(children: .combine).accessibilityIdentifier("held") }
}
/// The piece of a branch beside one place: a contact, and the trace that joins it to its neighbors. It repeats what the words say, so VoiceOver skips it.
private struct Trace: View {
    let filled: Bool, first: Bool, last: Bool, reached: Bool, leaves: Bool
    @SwiftUI.Environment(\.colorScheme) private var scheme
    var body: some View {
        let color = Layer.output.line(scheme == .dark), side = 20.0, top = 16.0
        GeometryReader { g in
            let x = side / 2
            if !first { line(x, 0, top, reached, color) }
            if !last { line(x, top + side, g.size.height, leaves, color) }
            Rectangle().fill(filled ? color : Color.wafer).overlay { Rectangle().strokeBorder(color, lineWidth: 2) }.frame(width: side, height: side).position(x: x, y: top + side / 2)
        }
        .frame(width: side).accessibilityHidden(true)
    }
    private func line(_ x: Double, _ from: Double, _ to: Double, _ solid: Bool, _ color: Color) -> some View {
        Path { p in p.move(to: CGPoint(x: x, y: from)); p.addLine(to: CGPoint(x: x, y: max(from, to))) }.stroke(color, style: StrokeStyle(lineWidth: solid ? 6 : 2, dash: solid ? [] : [4, 4]))
    }
}
/// One skill with its state in words. It is filled once learned, outlined while it can be learned, and has a broken outline otherwise.
// @spec CLI-UI-088, CLI-UI-089, CLI-UI-090, CLI-UI-091, CLI-UI-107
private struct SkillView: View {
    let skill: SkillRow, marked: Bool?, learn: () -> Void, mark: () -> Void
    @SwiftUI.Environment(\.colorScheme) private var scheme
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        let filled = marked ?? (skill.standing == .learned), open = marked != nil || skill.standing == .available, color = Layer.output.line(scheme == .dark)
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                (textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))) {
                    Text(skill.name).font(.headline)
                    if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                    Text(Words.insights(skill.cost)).font(.figure(.subheadline))
                }
                Text(skill.about).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                if let note = skill.note { Text(note).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
                if marked == nil {
                    if !skill.changes.isEmpty { VStack(alignment: .leading, spacing: 4) { ForEach(skill.changes, id: \.value) { ChangeRow(change: $0) } }.padding(.top, 6) }
                    if skill.standing != .available { Text(skill.status).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(skill.spoken).accessibilityIdentifier("skill.\(skill.item.rawValue)")
            if let marked {
                Button(marked ? "Take out" : "Choose", action: mark).buttonStyle(Outlined(white: filled)).accessibilityLabel("\(marked ? "Take out" : "Choose") \(skill.name)").accessibilityAddTraits(marked ? .isSelected : []).accessibilityIdentifier("mark.\(skill.item.rawValue)")
            } else if skill.standing == .available {
                Button("Learn", action: learn).buttonStyle(ChoiceStyle(main: true)).accessibilityLabel("Learn \(skill.name) for \(Words.insights(skill.cost))").accessibilityIdentifier("learn.\(skill.item.rawValue)")
            }
        }
        .padding(14).foregroundStyle(filled ? Color.white : Color.ink)
        .background { if filled { Rectangle().fill(Layer.output.fill) } else { Rectangle().strokeBorder(color, style: StrokeStyle(lineWidth: 1.5, dash: open ? [] : [6, 4])) } }
    }
    /// The button inside a block of either kind.
    private struct Outlined: ButtonStyle {
        let white: Bool
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(.headline).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 44).foregroundStyle(white ? Color.white : Color.ink)
                .overlay { Rectangle().strokeBorder(white ? Color.white : Color.ink, lineWidth: 1.5) }.contentShape(Rectangle()).opacity(configuration.isPressed ? 0.75 : 1)
        }
    }
}
/// One value before and after. VoiceOver reads it as a sentence.
private struct ChangeRow: View {
    let change: Change
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        let large = textSize.isAccessibilitySize, same = change.before == change.after
        (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))) {
            Text(change.name)
            if !large { Spacer(minLength: 4) }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if !same { Text(change.was); Image(systemName: "arrow.right").font(.caption2.weight(.bold)).foregroundStyle(Color.faint) }
                Text(change.now).fontWeight(same ? .regular : .semibold)
            }
        }
        .font(.subheadline).foregroundStyle(Color.ink).accessibilityElement(children: .ignore).accessibilityLabel(change.text) // Small thin digits in the faint color nearly fail Apple's contrast check.
    }
}
/// What the machine would be with the marked skills.
// @spec CLI-UI-093
private struct PlanOfSkills: View {
    let plan: Rearranging
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Choose the skills you want").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text("Nothing changes until you rebuild.").font(.subheadline).fixedSize(horizontal: false, vertical: true).foregroundStyle(Color.faint)
            ForEach(plan.changes, id: \.value) { ChangeRow(change: $0) }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("rebuild.changes")
    }
}
/// What the machine may buy by itself, and how much it leaves.
// @spec CLI-UI-098, CLI-UI-110
private struct OrdersView: View {
    let orders: OrdersPanel, change: (OrderSettings) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What the machine may buy").font(.headline).accessibilityAddTraits(.isHeader)
            Text(orders.text).font(.subheadline).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("orders.text")
            toggle("Buy parts", \.parts, "orders.parts")
            toggle("Buy upgrades", \.upgrades, "orders.upgrades")
            toggle("Buy designs", \.designs, "orders.designs")
            VStack(alignment: .leading, spacing: 8) {
                Text("Cycles to keep").font(.subheadline)
                (textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 6))) {
                    ForEach(OrdersPanel.reserves, id: \.self) { bps in
                        let chosen = bps == orders.settings.reserveBps
                        Button { var o = orders.settings; o.reserveBps = bps; change(o) } label: { Text(Words.percent(bps)).font(.figure(.footnote)).lineLimit(1) }
                            .buttonStyle(Tab(layer: .output, open: chosen)).accessibilityLabel("Keep \(Words.percent(bps)) of your Cycles").accessibilityAddTraits(chosen ? .isSelected : []).accessibilityIdentifier("orders.keep.\(bps)")
                    }
                }
            }
            .accessibilityElement(children: .contain).accessibilityLabel("Cycles to keep").accessibilityIdentifier("orders.reserve")
        }
        .padding(.bottom, 8)
    }
    private func toggle(_ title: String, _ key: WritableKeyPath<OrderSettings, Bool>, _ id: String) -> some View {
        Toggle(title, isOn: Binding { orders.settings[keyPath: key] } set: { var o = orders.settings; o[keyPath: key] = $0; change(o) }).tint(Layer.output.fill).frame(minHeight: 44).accessibilityIdentifier(id)
    }
}
#endif

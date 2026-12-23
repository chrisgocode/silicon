#if os(iOS)
import SwiftUI

// The rows that appear once a machine has stages under rule version 2.

/// Stages that were reached, or a move to new rules. It stands above the machine and never covers it.
// @spec CLI-UI-028, CLI-UI-029, CLI-UI-031, CLI-UI-032
struct StageCard: View {
    let card: Card, close: () -> Void
    private var title: String { card.kind == .newRules ? "Your machine has new rules" : card.stages.count == 1 ? "\(card.stages[0].name) reached" : "\(card.stages.count) stages reached" }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
            ForEach(card.stages, id: \.feature) { stage in
                VStack(alignment: .leading, spacing: 2) {
                    if card.stages.count > 1 || card.kind == .newRules { Text(stage.name).font(.headline) }
                    if stage.speed > 1 { Text("Production is \(stage.speed) times faster").font(card.stages.count > 1 ? .subheadline : .headline) }
                    if !stage.opens.isEmpty { Text("Opens \(Words.list(stage.opens))").font(.subheadline) }
                }
                .accessibilityElement(children: .combine)
            }
            Text(card.text).font(.subheadline)
            Button("Continue", action: close).buttonStyle(ChoiceStyle(main: true)).accessibilityIdentifier("card.close").padding(.top, 2)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).overlay { Rectangle().strokeBorder(Layer.output.fill, lineWidth: 2) }
        .accessibilityElement(children: .contain).accessibilityIdentifier("card").padding(.top, 8)
    }
}
/// One of the three sections. What it makes and whether something is affordable stand there as words, so they do not depend on color.
// @spec CLI-UI-036, CLI-UI-037
struct SectionTab: View {
    let panel: SectionPanel, open: Bool, show: () -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        Button(action: show) {
            VStack(alignment: .leading, spacing: 2) {
                Text(panel.section.name).font(.headline)
                Text("Makes \(panel.share)%").font(.footnote.weight(.medium))
                // The line stays when it is empty, so the sections do not jump. Under each other they may.
                if panel.affordable || !textSize.isAccessibilitySize { Text(panel.affordable ? "Can buy" : " ").font(.footnote.weight(.medium)) }
            }
        }
        .buttonStyle(Tab(layer: Layer(panel.section), open: open)).accessibilityLabel(panel.spoken).accessibilityAddTraits(open ? .isSelected : []).accessibilityIdentifier("section.\(panel.section.rawValue)")
    }
}
/// A choice among several. The chosen one is filled.
struct Tab: ButtonStyle {
    let layer: Layer, open: Bool
    @SwiftUI.Environment(\.colorScheme) private var scheme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.multilineTextAlignment(.leading).padding(.horizontal, 10).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .foregroundStyle(open ? Color.white : Color.ink).background(open ? layer.fill : Color.clear).overlay { Rectangle().strokeBorder(layer.line(scheme == .dark), lineWidth: 1.5) }
            .contentShape(Rectangle()).opacity(configuration.isPressed ? 0.75 : 1)
    }
}
// @spec CLI-UI-017
struct BatchPicker: View {
    let choices: [Batch], chosen: Batch, choose: (Batch) -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        let row = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        row {
            Text("Levels per tap").font(.subheadline).foregroundStyle(Color.faint)
            ForEach(choices, id: \.self) { b in
                Button { choose(b) } label: { Text(b.rawValue).font(.figure(.subheadline)).lineLimit(1) }
                    .buttonStyle(Tab(layer: .output, open: b == chosen)).accessibilityAddTraits(b == chosen ? .isSelected : [])
                    .accessibilityLabel(b == .max ? "As many levels per tap as you can afford" : "\(Words.levels(Int(b.rawValue)!)) per tap").accessibilityIdentifier("batch.\(b)")
            }
        }
    }
}
/// A part, cooler or upgrade across the whole width: what it is on the left and what it costs on the right.
// @spec CLI-UI-002, CLI-UI-016, CLI-UI-018, CLI-UI-040, CLI-UI-041, CLI-UI-042
struct UpgradeRow: View {
    let upgrade: Upgrade, batch: Batch, buy: () -> Void
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    private var gain: String {
        switch upgrade.gain {
        case .operations(let a): upgrade.blockedBy.map { "Adds nothing yet. \($0)" } ?? "Adds \(a.short) per second"
        case .cycles(let a): "Adds \(a.short) Cycles per second"
        case .away(let added, let total): "Adds \(fineSpan(added)) away, \(fineSpan(total)) in total"
        case .overclock(let added, let total): "Adds \(fineSpan(added)), \(fineSpan(total)) in total"
        case nil: "Highest level"
        }
    }
    var body: some View {
        let large = textSize.isAccessibilitySize, row = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        Button(action: buy) {
            row {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Words.name(upgrade.item.rawValue)), level \(upgrade.level)").font(.headline)
                    if let now = upgrade.now { Text(now).font(.subheadline) }
                    Text(gain).font(.subheadline)
                }
                if !large { Spacer(minLength: 0) }
                if let p = upgrade.price {
                    VStack(alignment: large ? .leading : .trailing, spacing: 2) {
                        Text("\(p.short) Cycles").font(.figure(.subheadline))
                        if batch != .one { Text("for \(Words.levels(upgrade.levels))").font(.subheadline) }
                    }
                    .multilineTextAlignment(large ? .leading : .trailing)
                }
            }
        }
        .buttonStyle(Slab(layer: Layer(upgrade.item), enabled: upgrade.available)).accessibilityIdentifier("buy.\(upgrade.item.rawValue)").accessibilityLabel(upgrade.spoken)
    }
}
/// Every open project, and below them what automatic research does.
// @spec CLI-UI-022, CLI-UI-026, CLI-UI-027, CLI-UI-044
struct ResearchRows: View {
    let projects: [Research], plan: PlanPanel, tap: (Tap) -> Void, edit: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Research").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            ForEach(projects, id: \.feature) { p in
                Button { if let price = p.price { tap(.research(p.feature, quoted: price.exact)) } } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(p.name), level \(p.level)").font(.headline)
                        if let left = p.running { Text("Level \(p.level + 1) is ready in \(fineSpan(left))").font(.subheadline) }
                        else if let price = p.price { Text("\(price.short) Cycles and \(span(p.seconds ?? 0)) for \(p.bonus)").font(.subheadline); if p.busy { Text("Another project is running").font(.subheadline) } }
                        else { Text("Highest level reached").font(.subheadline) }
                    }
                }
                .buttonStyle(Slab(layer: .output, enabled: p.available)).accessibilityIdentifier("research.\(p.feature)")
            }
            Text(plan.text).font(.subheadline).accessibilityIdentifier("plan.text")
            if let ceiling = plan.ceiling, !plan.missing.isEmpty {
                Button("Add \(Words.list(plan.missing.map(Words.name))) to the plan") { tap(.plan(order: plan.order + plan.missing, ceiling: ceiling.exact)) }.buttonStyle(ChoiceStyle(main: false)).accessibilityIdentifier("plan.add")
            }
            if plan.several { Button(plan.order.isEmpty ? "Plan research" : "Change the research plan", action: edit).buttonStyle(ChoiceStyle(main: false)).accessibilityIdentifier("plan.edit") }
            else if let p = projects.first, p.price != nil || plan.ceiling != nil {
                Menu {
                    if let price = p.price { ForEach(PlanSheet.steps(price.exact, plan.ceiling?.exact), id: \.self) { c in Button("While a level costs at most \(Amount(c).short) Cycles") { tap(.plan(order: [p.feature], ceiling: c)) } } }
                    if plan.ceiling != nil { Button("Stop automatic research") { tap(.stopPlan) } }
                } label: {
                    HStack(spacing: 8) { Image(systemName: "repeat"); Text(plan.ceiling.map { "Repeats up to \($0.short) Cycles" } ?? "Repeat automatically"); Image(systemName: "chevron.up.chevron.down").imageScale(.small) }
                        .font(.subheadline.weight(.medium)).foregroundStyle(Color.ink).contentShape(Rectangle())
                }
                .frame(minHeight: 44).accessibilityIdentifier("repeat")
            }
        }
    }
}
/// Automatic research with several projects. Nothing changes until it is saved.
// @spec CLI-UI-023, CLI-UI-024, CLI-UI-025
struct PlanSheet: View {
    let projects: [Research], tap: (Tap) -> Void
    @State private var draft: PlanDraft
    private let choices: [String], running: Bool
    @SwiftUI.Environment(\.dismiss) private var dismiss

    init(projects: [Research], plan: PlanPanel?, tap: @escaping (Tap) -> Void) {
        self.projects = projects; self.tap = tap; running = plan?.order.isEmpty == false
        let open = projects.filter { $0.price != nil }, dearest = open.compactMap(\.price?.exact).max { !Digits.atLeast($0, $1) } ?? "1"
        choices = Self.steps(dearest, plan?.ceiling?.exact)
        _draft = State(initialValue: PlanDraft(order: running ? plan!.order : open.map(\.feature), ceiling: plan?.ceiling?.exact ?? choices[1]))
    }
    /// Highest prices to choose from: some multiples of the next price, and the present choice.
    static func steps(_ price: String, _ present: String?) -> [String] {
        let all = [1, 2, 5, 10, 100].map { Digits.times(price, $0) }
        return (all + (present.map { all.contains($0) ? [] : [$0] } ?? [])).sorted { !Digits.atLeast($0, $1) }
    }
    var body: some View {
        NavigationStack {
            List {
                Section { Text("When research is free, the first project below that can still improve and is not too expensive starts next. The machine saves Cycles for it.") }
                Section("Order") {
                    if draft.order.isEmpty { Text("No projects. Saving turns automatic research off.") }
                    ForEach(draft.order, id: \.self) { p in row(p) }.onMove { draft.order.move(fromOffsets: $0, toOffset: $1) }
                }
                let rest = projects.filter { !draft.order.contains($0.feature) }
                if !rest.isEmpty { Section("Not in the plan") { ForEach(rest, id: \.feature) { p in Button("Add \(p.name)") { withAnimation { draft.add(p.feature) } }.frame(minHeight: 44).accessibilityIdentifier("plan.add.\(p.feature)") } } }
                Section("Highest price for one level") {
                    ForEach(choices, id: \.self) { c in
                        Button { draft.ceiling = c } label: {
                            HStack { Text("\(Amount(c).short) Cycles").monospacedDigit(); Spacer(); if c == draft.ceiling { Image(systemName: "checkmark").fontWeight(.semibold) } }.foregroundStyle(Color.ink).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel("\(Words.grouped(c)) Cycles").accessibilityAddTraits(c == draft.ceiling ? .isSelected : [])
                    }
                }
                if running { Section { Button("Turn automatic research off", role: .destructive) { tap(.stopPlan); dismiss() }.frame(minHeight: 44) } }
            }
            .navigationTitle("Research plan").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { tap(draft.tap); dismiss() }.accessibilityIdentifier("plan.save") }
            }
        }
    }
    private func row(_ p: String) -> some View {
        let name = Words.name(p)
        return HStack(spacing: 4) {
            Text(name).accessibilityIdentifier("plan.row.\(p)")
            Spacer(minLength: 8)
            tool("Move \(name) earlier", "chevron.up", "plan.earlier.\(p)", off: p == draft.order.first) { draft.moveUp(p) }
            tool("Move \(name) later", "chevron.down", "plan.later.\(p)", off: p == draft.order.last) { draft.moveDown(p) }
            tool("Remove \(name)", "minus.circle", "plan.remove.\(p)", off: false) { draft.remove(p) }
        }
    }
    private func tool(_ title: String, _ icon: String, _ id: String, off: Bool, _ work: @escaping () -> Void) -> some View {
        Button { withAnimation { work() } } label: { Image(systemName: icon).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
            .buttonStyle(.borderless).disabled(off).accessibilityLabel(title).accessibilityIdentifier(id)
    }
}
#endif

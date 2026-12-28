#if os(iOS)
import SwiftUI

// The rows that appear once a machine has stages, from rule version 2 on.

/// Stages that were reached, or a move to new rules. Opened from the stage notice on Machine.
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
/// A choice among several. The chosen one is filled.
struct Tab: ButtonStyle {
    let layer: Layer, open: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.multilineTextAlignment(.leading).padding(.horizontal, 10).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .foregroundStyle(open ? Color.white : Color.ink).background(open ? layer.fill : Color.clear).overlay { Rectangle().strokeBorder(layer.line, lineWidth: 1.5) }
            .contentShape(Rectangle()).opacity(configuration.isPressed ? 0.75 : 1)
    }
}
/// Automatic research with several projects. Nothing changes until it is saved.
// @spec CLI-UI-023, CLI-UI-024, CLI-UI-025
struct PlanSheet: View {
    let projects: [Research], tap: (Tap, MachineState.Plan?) async -> TapOutcome
    let committed: MachineState.Plan?
    @State private var baseline: MachineState.Plan?
    private var needsReview: Bool { baseline != committed && draft != current }
    @State private var initial: PlanDraft
    @State private var saving = false
    @State private var discarding = false
    @State private var failure: String?
    private let current: PlanDraft
    private var invalid: [String] { draft.order.filter { id in !projects.contains { $0.feature == id && $0.price != nil } } }
    @State private var draft: PlanDraft
    private let choices: [String], running: Bool
    @SwiftUI.Environment(\.dismiss) private var dismiss

    init(projects: [Research], plan: PlanPanel?, committed: MachineState.Plan?, tap: @escaping (Tap, MachineState.Plan?) async -> TapOutcome) {
        self.committed = committed
        _baseline = State(initialValue:committed)
        self.projects = projects; self.tap = tap; running = plan?.order.isEmpty == false
        let open = projects.filter { $0.price != nil }, dearest = open.compactMap(\.price?.exact).max { !Digits.atLeast($0, $1) } ?? "1"
        choices = Self.steps(dearest, plan?.ceiling?.exact)
        current = PlanDraft(order: running ? plan!.order : open.map(\.feature), ceiling: plan?.ceiling?.exact ?? choices[1])
        _draft = State(initialValue: current)
        _initial = State(initialValue: current)
    }
    /// Highest prices to choose from: some multiples of the next price, and the present choice.
    static func steps(_ price: String, _ present: String?) -> [String] {
        let all = [1, 2, 5, 10, 100].map { Digits.times(price, $0) }
        return (all + (present.map { all.contains($0) ? [] : [$0] } ?? [])).sorted { !Digits.atLeast($0, $1) }
    }
    var body: some View {
        NavigationStack {
            Rows {
                Section { Text("When research is free, the first project below that can still improve and is not too expensive starts next. The machine saves Cycles for it.") }
                if let failure { Text(failure).foregroundStyle(Color.gold) }
                // @spec CLI-EDIT-013
                if needsReview {
                    Section {
                        Text("The saved plan changed. Compare both before saving.").foregroundStyle(Color.gold)
                        Text("Saved · " + (running ? description(current) : "Off")).accessibilityIdentifier("plan.current")
                        Text("Proposed · " + description(draft)).accessibilityIdentifier("plan.proposed")
                        Button("Use saved plan") { reload() }.accessibilityIdentifier("plan.useCurrent")
                    }
                }
                if !invalid.isEmpty {
                    Section {
                        ForEach(invalid,id:\.self) { id in
                            Text(Words.name(id) + " is unavailable. Remove it or reload.").accessibilityIdentifier("invalid."+id)
                        }
                        Button("Reload plan") { reload() }.accessibilityIdentifier("plan.reload")
                    }
                }
                Part("Order") {
                    if draft.order.isEmpty { Text("No projects. Saving turns automatic research off.") }
                    ForEach(draft.order, id: \.self) { p in row(p) }.onMove { draft.order.move(fromOffsets: $0, toOffset: $1) }
                }
                let rest = projects.filter { $0.price != nil && !draft.order.contains($0.feature) }
                if !rest.isEmpty { Part("Not in the plan") { ForEach(rest, id: \.feature) { p in Button("Add \(p.name)") { withAnimation { draft.add(p.feature) } }.frame(minHeight: 44).accessibilityIdentifier("plan.add.\(p.feature)") } } }
                Part("Highest price for one level") {
                    ForEach(choices, id: \.self) { c in
                        Button { draft.ceiling = c } label: {
                            HStack { Text("\(Amount(c).short) Cycles").monospacedDigit(); Spacer(); if c == draft.ceiling { Image(systemName: "checkmark").fontWeight(.semibold) } }.foregroundStyle(Color.ink).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel("\(Words.grouped(c)) Cycles").accessibilityAddTraits(c == draft.ceiling ? .isSelected : [])
                    }
                }
                if running { Section { Button("Turn automatic research off", role: .destructive) { submit(.stopPlan) }.foregroundStyle(Color.danger).frame(minHeight: 44) } }
            }
            .navigationTitle("Research plan").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if initial == draft { dismiss() } else { discarding = true } } }
                ToolbarItem(placement: .confirmationAction) { Button(needsReview ? "Apply" : "Save") { submit(draft.tap) }.disabled(!invalid.isEmpty).accessibilityIdentifier("plan.save") }
            }
        }
        .onChange(of:committed) {
            if !saving && (draft == initial || draft == current) { reload() }
        }
        .disabled(saving)
        .interactiveDismissDisabled(saving || draft != initial)
        .confirmationDialog("Discard plan changes?",isPresented:$discarding) {
            Button("Discard",role:.destructive) { dismiss() }
            Button("Keep editing",role:.cancel) {}
        }
    }
    // @spec CLI-LAB-010, CLI-LAB-011, CLI-LAB-012, CLI-EDIT-005, CLI-EDIT-006, CLI-EDIT-007, CLI-EDIT-011, CLI-EDIT-028
    private func reload() {
        draft = current
        draft.order.removeAll { id in !projects.contains { $0.feature == id && $0.price != nil } }
        initial = draft
        baseline = committed
        failure = nil
    }
    private func description(_ value:PlanDraft) -> String {
        if value.order.isEmpty { return "Off" }
        let names = value.order.map { id in projects.first { $0.feature == id }?.name ?? Words.name(id) }
        return names.joined(separator:" → ") + " · up to " + Words.grouped(value.ceiling) + " Cycles"
    }
    private func submit(_ decision: Tap) {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            switch await tap(decision,committed) {
            case .saved: dismiss()
            case .refused(let why): failure = why
            case .notSaved: failure = "Plan not saved. Check device storage and try again."
            case .priceChanged: failure = "The plan changed. Review it before saving."
            }
        }
    }
    private func row(_ p: String) -> some View {
        let name = projects.first { $0.feature == p }?.name ?? Words.name(p)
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

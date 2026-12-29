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
            Text(title).font(.pixel(30)).accessibilityAddTraits(.isHeader)
            ForEach(card.stages, id: \.feature) { stage in
                VStack(alignment: .leading, spacing: 2) {
                    if card.stages.count > 1 || card.kind == .newRules { Text(stage.name).font(.pixel(24)) }
                    if stage.speed > 1 { Text("Production is \(stage.speed) times faster").font(.pixel(card.stages.count > 1 ? 20 : 24)) }
                    if !stage.opens.isEmpty { Text("Opens \(Words.list(stage.opens))").font(.pixel(20)) }
                }
                .accessibilityElement(children: .combine)
            }
            Text(card.text).font(.pixel(20))
            Button("Continue", action: close).buttonStyle(ChoiceStyle(main: true)).accessibilityIdentifier("card.close").padding(.top, 2)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).overlay { Rectangle().strokeBorder(Layer.output.fill, lineWidth: 2) }
        .accessibilityElement(children: .contain).accessibilityIdentifier("card").padding(.top, 8)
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
        VStack(spacing: 0) {
            PageBar("Research plan", leave: "Cancel", id: "plan.cancel") { if initial == draft { dismiss() } else { discarding = true } } action: {
                Button(needsReview ? "Apply" : "Save") { submit(draft.tap) }.buttonStyle(ArcadeKey(color: .sea)).disabled(!invalid.isEmpty).accessibilityIdentifier("plan.save")
            }
            Rows {
                Part("Order") {
                    if draft.order.isEmpty { Text("No projects. Saving turns automatic research off.") }
                    ForEach(draft.order, id: \.self) { p in row(p) }.onMove { draft.order.move(fromOffsets: $0, toOffset: $1) }
                }
                let rest = projects.filter { $0.price != nil && !draft.order.contains($0.feature) }
                if !rest.isEmpty { Part("Not in the plan") { ForEach(rest, id: \.feature) { p in Button("Add \(p.name)") { withAnimation { draft.add(p.feature) } }.frame(minHeight: 44).accessibilityIdentifier("plan.add.\(p.feature)") } } }
                Part("Highest price for one level") {
                    ForEach(choices, id: \.self) { c in
                        Button { draft.ceiling = c } label: {
                            HStack { Text("\(Amount(c).short) Cycles").monospacedDigit(); Spacer(); if c == draft.ceiling { Sprite("check", 20) } }.foregroundStyle(Color.ink).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel("\(Words.grouped(c)) Cycles").accessibilityAddTraits(c == draft.ceiling ? .isSelected : [])
                    }
                }
                if running { Section { Button("Turn automatic research off", role: .destructive) { submit(.stopPlan) }.foregroundStyle(Color.danger).frame(minHeight: 44) } }
            }
            .feedback(failure, id: "plan.error") { failure = nil }
            // What changed meanwhile stands under the list, so the rows stay where they are.
            if needsReview || !invalid.isEmpty { changes }
        }.background(Color.wafer.ignoresSafeArea())
        .onChange(of:committed) {
            if !saving && (draft == initial || draft == current) { reload() }
        }
        .disabled(saving)
        .interactiveDismissDisabled(saving || draft != initial)
        .ask("Discard plan changes?", $discarding, [Answer("Keep editing", "keepEditing"), Answer("Discard", "discard", .danger) { dismiss() }])
    }
    // @spec CLI-EDIT-011, CLI-EDIT-013, CLI-LAY-019
    private var changes: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if needsReview {
                    Text("The saved plan changed. Compare both before saving.").foregroundStyle(Color.gold)
                    Text("Saved · " + (running ? description(current) : "Off")).accessibilityIdentifier("plan.current")
                    Text("Proposed · " + description(draft)).accessibilityIdentifier("plan.proposed")
                }
                ForEach(invalid,id:\.self) { id in
                    Text(Words.name(id) + " is unavailable. Remove it or reload.").accessibilityIdentifier("invalid."+id)
                }
                if invalid.isEmpty { Button("Use saved plan") { reload() }.buttonStyle(ArcadeKey()).accessibilityIdentifier("plan.useCurrent") }
                else { Button("Reload plan") { reload() }.buttonStyle(ArcadeKey()).accessibilityIdentifier("plan.reload") }
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
        }.scrollBounceBehavior(.basedOnSize).frame(maxHeight: 230).background(Color.deck).overlay(alignment: .top) { Color.gold.frame(height: 2) }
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
        return names.joined(separator:", then ") + " · up to " + Words.grouped(value.ceiling) + " Cycles"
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
            tool("Move \(name) earlier", 0, "plan.earlier.\(p)", off: p == draft.order.first) { draft.moveUp(p) }
            tool("Move \(name) later", 180, "plan.later.\(p)", off: p == draft.order.last) { draft.moveDown(p) }
            tool("Remove \(name)", nil, "plan.remove.\(p)", off: false) { draft.remove(p) }
        }
    }
    private func tool(_ title: String, _ turn: Double?, _ id: String, off: Bool, _ work: @escaping () -> Void) -> some View {
        Button { withAnimation { work() } } label: { Group { if let turn { Sprite("arrow", 20).rotationEffect(.degrees(turn - 90)) } else { Sprite("cross", 20) } }.opacity(off ? 0.35 : 1).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
            .buttonStyle(.borderless).disabled(off).accessibilityLabel(title).accessibilityIdentifier(id)
    }
}
#endif

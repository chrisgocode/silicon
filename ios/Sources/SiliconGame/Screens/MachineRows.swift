#if os(iOS)
import SwiftUI

/// The stages that were reached and the next goal, with what the machine makes while the player is away.
// @spec CLI-NAV-026, CLI-UI-003, CLI-UI-007, CLI-UI-065, CLI-UI-078
struct StageLadder: View {
    let panel: Panel, state: MachineState, stages: [MachinesCatalog.Stage]
    /// What goes on after the last stage.
    var star: HubGoal? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Ends { HStack { Sprite("wave", 21); Text("Operations") } } end: { Figure(amount: panel.operations).foregroundStyle(Color.sky) }.card()
            if let away = panel.away {
                HStack { Sprite("moon", 21); Text(Brief.away(away)) }.card()
                    .accessibilityElement(children: .ignore).accessibilityLabel(panel.spoken["away"] ?? away.text).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("away")
            }
            if let p = panel.progress {
                VStack(alignment: .leading, spacing: 6) {
                    Ends {
                        HStack(spacing: 5) {
                            Text(Brief.goal(p)).lineLimit(1).minimumScaleFactor(0.5)
                            if let pays = p.insights { Text("· +\(pays)").lineLimit(1).minimumScaleFactor(0.5); Sprite("gem", 16) }
                        }
                    } end: {
                        Text("\(Int(p.share * 100))%").foregroundStyle(Color.gold)
                    }
                    Meter(share: p.share)
                }.card(.gold).accessibilityElement(children: .ignore).accessibilityLabel(p.text).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("goal")
            } else if let star, !star.brings.isEmpty {
                VStack(alignment: .leading, spacing: 6) { Text("\(star.name) · \(star.brings)").lineLimit(1).minimumScaleFactor(0.5); Meter(share: star.share) }.card(.gold)
                    .accessibilityElement(children: .ignore).accessibilityLabel(star.spoken).accessibilityAddTraits(.isStaticText).accessibilityIdentifier("goal")
            } else { Text("Every stage reached").card(.gold).accessibilityIdentifier("goal") }
            VStack(alignment: .leading, spacing: 8) {
                // A further step of this stage comes before the next one.
                if let p = panel.progress, p.step > 1, let next = stages.first(where: { !state.has($0.feature) }) { row(next.feature, Words.goal(next.operations), false) }
                ForEach(stages.filter { state.has($0.feature) }.reversed(), id: \.feature) { row($0.feature, Words.goal($0.operations), true) }
                row(MachineStage.transistor.rawValue, "Start", true)
            }.card()
        }
    }
    private func row(_ stage: String, _ threshold: String, _ done: Bool) -> some View {
        let from = panel.unlocks.first { $0.feature == stage && !$0.here }?.source
        return HStack(spacing: 8) {
            Sprite(done ? "check" : "lock", 21).frame(width: 24)
            Ends {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Words.name(stage)).lineLimit(1).minimumScaleFactor(0.5)
                    // Only a stage that came from elsewhere needs to say so.
                    if done, let from { Text(from).font(.pixel(18)) }
                }
            } end: { Text(threshold) }
        }.foregroundStyle(done ? Color.ink : Color.faint).accessibilityElement(children: .combine).accessibilityValue(done ? "Reached" : "Next stage")
    }
}
/// Stages that were reached, or a move to new rules. Opened from the stage notice on Machine.
// @spec CLI-UI-028, CLI-UI-029, CLI-UI-031, CLI-UI-032, CLI-UI-134
struct StageCard: View {
    let card: Card, open: (HubSystem) -> Void, tree: () -> Void, close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if card.kind == .newRules { Text("New rules").font(.pixel(28)).foregroundStyle(Color.gold).accessibilityAddTraits(.isHeader) }
            ForEach(card.stages, id: \.feature) { stage in
                VStack(alignment: .leading, spacing: 6) {
                    Text(stage.name).font(.pixel(28)).foregroundStyle(Color.gold).accessibilityAddTraits(.isHeader)
                    if stage.speed > 1 { line("wave", "Production ×\(stage.speed)", "Production is \(stage.speed) times faster") }
                    if !stage.opens.isEmpty { line("lock", "Opens " + Words.list(stage.opens), "Opens " + Words.list(stage.opens)) }
                }.card()
            }
            // @spec CLI-MATE-013
            if card.kind == .stages, let company = card.company { line("mates", company, company) }
            // @spec CLI-POST-016
            if card.kind == .stages, let place = card.place { line("orbit", place, place) }
            // @spec CLI-UNI-025
            if card.kind == .stages { ForEach(card.universes, id: \.self) { line("universe", $0, $0) } }
            // @spec CLI-UI-131, CLI-UI-132
            if card.kind == .stages, let away = card.away { line("moon", "Works for up to \(away) while away", "The machine now works for up to \(away) while you are away") }
            ForEach(card.links, id: \.self) { system in
                key(Art.system(system), system.color, "Open " + system.name, "card.link." + system.rawValue) { open(system) }
            }
            ForEach(card.branches, id: \.self) { name in key("tree", nil, "\(name.capitalized) skills", "card.branch") { tree() } }
            if card.kind == .newRules { Text(card.text).font(.pixel(21)) }
            else {
                if let paid = card.insights { line("gem", "+" + Words.insights(paid), "You received " + Words.insights(paid)) }
                Text(card.prices).font(.pixel(21)).foregroundStyle(Color.faint)
            }
            Button("Continue", action: close).buttonStyle(ArcadeKey(color: .sea, wide: true)).accessibilityIdentifier("card.close")
        }.accessibilityElement(children: .contain).accessibilityIdentifier("card.details")
    }
    private func key(_ art: String, _ hue: Color?, _ text: String, _ id: String, _ work: @escaping () -> Void) -> some View {
        Button(action: work) { HStack(spacing: 8) { Sprite(art, 21, tint: hue); Text(text); Spacer(minLength: 0); Sprite("arrow", 16) } }.buttonStyle(ArcadeKey(color: hue ?? .violet, filled: false, wide: true)).accessibilityIdentifier(id)
    }
    private func line(_ icon: String, _ text: String, _ spoken: String) -> some View {
        HStack(spacing: 8) { Sprite(icon, 21); Text(text) }.accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityAddTraits(.isStaticText)
    }
}
/// Automatic research with one project or, from Computer on, with several. Nothing changes until it is saved.
// @spec CLI-UI-023, CLI-UI-024, CLI-UI-025, CLI-UI-044, CLI-LAB-013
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
    private let choices: [String], running: Bool, several: Bool
    /// The skill without which a plan that is turned off stays off.
    private let needs: String?
    private let dismiss: () -> Void

    init(projects: [Research], plan: PlanPanel?, committed: MachineState.Plan?, close: @escaping () -> Void, tap: @escaping (Tap, MachineState.Plan?) async -> TapOutcome) {
        self.committed = committed; dismiss = close
        _baseline = State(initialValue:committed)
        self.projects = projects; self.tap = tap; running = plan?.order.isEmpty == false; several = plan?.several != false; needs = plan?.needs?.name
        let open = projects.filter { $0.price != nil }, dearest = open.compactMap(\.price?.exact).max { !Digits.atLeast($0, $1) } ?? "1"
        choices = Self.steps(dearest, plan?.ceiling?.exact)
        current = PlanDraft(plan, projects, ceiling: choices[1])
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
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    title(several ? "Order" : "Project")
                    if draft.order.isEmpty { Text("Auto research · Off" + (needs.map { " until \($0)" } ?? "")).card() }
                    if several {
                        ForEach(draft.order, id: \.self) { p in row(p) }
                        let rest = projects.filter { $0.price != nil && !draft.order.contains($0.feature) }
                        ForEach(rest, id: \.feature) { p in
                            Button { draft.add(p.feature) } label: { HStack { Sprite("plus", 21); Text(p.name); Spacer(minLength: 0) } }
                                .buttonStyle(ArcadeKey(color: .sky, filled: false, wide: true)).accessibilityLabel("Add \(p.name)").accessibilityIdentifier("plan.add.\(p.feature)")
                        }
                    } else {
                        ForEach(projects.filter { $0.price != nil }, id: \.feature) { p in
                            let on = draft.order == [p.feature]
                            Button { draft.choose(p.feature) } label: { HStack(spacing: 4) { Sprite(Art.symbol(p.feature), 21); Text(p.name) } }
                                .buttonStyle(Chip(on: on, color: .sea)).accessibilityLabel(p.name).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("plan.only.\(p.feature)")
                        }
                    }
                    title("Price limit")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 6), count: 3), spacing: 6) {
                        ForEach(choices, id: \.self) { c in
                            Button(Amount(c).short) { draft.ceiling = c }.buttonStyle(Chip(on: c == draft.ceiling, color: .sea))
                                .accessibilityLabel("\(Words.grouped(c)) Cycles").accessibilityAddTraits(c == draft.ceiling ? .isSelected : [])
                        }
                    }
                    if running { Button("Turn off") { submit(.stopPlan) }.buttonStyle(ArcadeKey(color: .danger, filled: false, wide: true)).accessibilityLabel("Turn automatic research off").padding(.top, 8).accessibilityIdentifier("plan.off") }
                }.page()
            }.scrollBounceBehavior(.basedOnSize)
            .feedback(failure, id: "plan.error") { failure = nil }
            // What changed meanwhile stands under the list, so the rows stay where they are.
            if needsReview || !invalid.isEmpty { changes }
        }
        .onChange(of:committed) {
            if !saving && (draft == initial || draft == current) { reload() }
        }
        .allowsHitTesting(!saving)
        .ask("Discard changes?", $discarding, [Answer("Keep editing", "keepEditing"), Answer("Discard", "discard", .danger) { dismiss() }])
    }
    private func title(_ text: String) -> some View { Text(text).font(.pixel(24)).foregroundStyle(Color.gold).accessibilityAddTraits(.isHeader) }
    // @spec CLI-EDIT-011, CLI-EDIT-013, CLI-LAY-019
    private var changes: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if needsReview {
                    Text("The saved plan changed.").foregroundStyle(Color.gold)
                    Text("Saved · " + (running ? description(current) : "Off")).accessibilityIdentifier("plan.current")
                    Text("Yours · " + description(draft)).accessibilityIdentifier("plan.proposed")
                }
                ForEach(invalid,id:\.self) { id in
                    Text(Words.name(id) + " is unavailable").accessibilityIdentifier("invalid."+id)
                }
                if invalid.isEmpty { Button("Use saved plan") { reload() }.buttonStyle(ArcadeKey(color: .sky, wide: true)).accessibilityIdentifier("plan.useCurrent") }
                else { Button("Reload plan") { reload() }.buttonStyle(ArcadeKey(color: .sky, wide: true)).accessibilityIdentifier("plan.reload") }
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
        return names.joined(separator:", then ") + " · up to " + Amount(value.ceiling).short
    }
    private func submit(_ decision: Tap) {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            switch await tap(decision,committed) {
            case .saved: dismiss()
            case .refused(let why): failure = why
            case .notSaved: failure = Brief.notSaved
            case .priceChanged: failure = "The plan changed."
            }
        }
    }
    private func row(_ p: String) -> some View {
        let name = projects.first { $0.feature == p }?.name ?? Words.name(p)
        return Ends {
            HStack(spacing: 4) { Sprite(Art.symbol(p), 21); Text(name).accessibilityIdentifier("plan.row.\(p)") }
        } end: {
            HStack(spacing: 4) {
            tool("Move \(name) earlier", -90, "plan.earlier.\(p)", off: p == draft.order.first) { draft.moveUp(p) }
            tool("Move \(name) later", 90, "plan.later.\(p)", off: p == draft.order.last) { draft.moveDown(p) }
            tool("Remove \(name)", nil, "plan.remove.\(p)", off: false) { draft.remove(p) }
            }
        }.padding(.leading, 10).padding(.vertical, 4).padding(.trailing, 4).background(Color.deck).border(Color.edge, width: 2)
    }
    private func tool(_ title: String, _ turn: Double?, _ id: String, off: Bool, _ work: @escaping () -> Void) -> some View {
        Button(action: work) { Sprite(turn == nil ? "cross" : "arrow", 21).rotationEffect(.degrees(turn ?? 0)).opacity(off ? 0.35 : 1) }
            .buttonStyle(ArcadeKey(color: .ink, filled: false)).disabled(off).accessibilityLabel(title).accessibilityIdentifier(id)
    }
}
#endif

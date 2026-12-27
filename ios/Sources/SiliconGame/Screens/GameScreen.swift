#if os(iOS)
import SwiftUI

/// The main screen. It opens on the machine and keeps every question beside it, never over it.
public struct GameScreen: View {
    let game: Game, calm: Bool?
    @State private var sheet: Sheet?
    @State private var refusal: String?
    @State private var summaryClosed: ReturnSummary?
    @SwiftUI.Environment(\.accessibilityReduceMotion) private var reduceMotion
    @SwiftUI.Environment(\.dynamicTypeSize) private var textSize
    @SwiftUI.Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @SwiftUI.Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @SwiftUI.Environment(\.scenePhase) private var phase
    @State private var live = LiveMachine()
    @State private var alone = false
    /// The whole window, and the part of it below the top row.
    @State private var window = CGSize(width: 390, height: 844)
    @State private var page = CGRect(x: 0, y: 100, width: 390, height: 710)
    @State private var sight = Sight()
    enum Sheet: Identifiable { case review, settings, plan, skills; var id: Self { self } }

    /// `calm` forces reduced motion on or off for tests.
    public init(game: Game, calm: Bool? = nil) { self.game = game; self.calm = calm }
    private var s: Screen { game.screen }
    private var motion: PictureMotion { PhoneState.shared.motion(reduceMotion: calm ?? reduceMotion) }
    private var strip: Bool { PictureLayout.showsStrip(seen: sight.left, window: window.height, largeText: textSize.isAccessibilitySize, assisted: voiceOver || switchControl) }
    private var drawn: PictureLayout.Drawn { PictureLayout.drawn(seen: sight.any ? 1 : 0, strip: strip, hidden: sheet != nil || alone || phase == .background) }
    /// How much of the picture can be seen. Only what matters is kept, so scrolling does not draw the page again at every step.
    struct Sight: Equatable {
        /// The height of the picture below the top row, either none or enough to do without the strip.
        var left = Double.infinity, any = true, half = true
        init() {}
        init(_ picture: CGRect, in page: CGRect) {
            let seen = min(picture.maxY, page.maxY) - max(picture.minY, page.minY)
            left = picture.maxY - page.minY > PictureLayout.stripHeight ? .infinity : 0; any = seen > 0; half = seen >= picture.height / 2
        }
    }

    public var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    messages
                    output
                    away
                    picture
                    // A long card leaves the player far down the page, so closing it goes back to the machine.
                    if let card = s.card { StageCard(card: card) { game.closeCard(); reader.scrollTo("machine", anchor: .top) } } // @spec CLI-PIC-051
                    progress
                    wallet
                    upgrades
                    overclock
                    if let r = s.panel.research { ResearchRow(research: r, tap: tap) }
                    if let plan = s.panel.plan { ResearchRows(projects: s.panel.projects, running: s.panel.running, plan: plan, tap: tap) { sheet = .plan } }
                    if !s.panel.unlocks.isEmpty { unlocks }
                }
                .padding(.horizontal, 20).padding(.bottom, 32).frame(maxWidth: 640).frame(maxWidth: .infinity).id("machine")
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { page = $0 }
            .overlay(alignment: .top) { if strip { Strip(game: game, motion: motion, drawn: drawn == .strip) { withAnimation { reader.scrollTo("machine", anchor: .top) } } } }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // The save status and an open review stay in reach wherever the player scrolls.
            HStack { status; Spacer(); Button("Settings", systemImage: "gearshape") { sheet = .settings }.labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(Rectangle()) }
                .padding(.horizontal, 20).frame(maxWidth: 640).frame(maxWidth: .infinity).background(Color.wafer)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Below the scrolling part, so the buttons do not move under the player's finger.
            if s.held != nil { HeldRow().padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity).background(Color.wafer) }
            else if let refusal {
                Label(refusal, systemImage: "exclamationmark.triangle").font(.callout).accessibilityIdentifier("refusal")
                    .padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity).background(Color.wafer)
            }
        }
        .foregroundStyle(Color.ink).tint(Layer.metal.line).background { Color.wafer.ignoresSafeArea().onGeometryChange(for: CGSize.self) { $0.size } action: { window = $0 } }
        .sheet(item: $sheet, onDismiss: { if s.tree != nil { Task { await game.closeSkills() } } }) { which in switch which { case .review: ReviewSheet(game: game); case .settings: SettingsSheet(game: game); case .plan: PlanSheet(projects: s.panel.projects, plan: s.panel.plan, tap: tap); case .skills: SkillSheet(game: game) } }
        .fullScreenCover(isPresented: $alone) { MachineAlone(game: game, motion: motion) }
        .onChange(of: Watched(s, motion, drawn == .picture && sight.half ? 1 : 0), initial: true) { _, now in live.update(game.screen, large: true, seen: now.seen, motion) { stage in Task { await game.pictured(stage) } } }
        .onChange(of: game.arrived) { if let a = game.arrived { live.add(a.target, seen: drawn == .picture) } }
    }

    // MARK: Parts, from top to bottom

    // @spec CLI-REV-001, CLI-REV-002, CLI-REV-003, CLI-REV-011
    private var status: some View {
        let icon = switch s.status { case .onDevice: "iphone"; case .synced: "checkmark.icloud"; case .review: "arrow.triangle.branch"; case .recovering: "arrow.clockwise.icloud" }
        return Button { sheet = s.status == .review ? .review : .settings } label: { Label(s.status.rawValue, systemImage: icon).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading).frame(minHeight: 44) }
            .foregroundStyle(Color.ink).accessibilityIdentifier("status").accessibilityLabel(s.panel.spoken["status"]!)
    }
    @ViewBuilder private var messages: some View {
        if let summary = s.summary, summary.awaySeconds >= 60, summary != summaryClosed { ReturnCard(summary: summary) { summaryClosed = summary } }
        ForEach(Array(s.notices.enumerated()), id: \.offset) { _, n in NoticeRow(notice: n) }
        OfferRows(game: game)
    }
    private var output: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Figure(amount: s.panel.rate, style: .largeTitle)
            Text("Operations per second").font(.subheadline).foregroundStyle(Color.faint)
        }
        .modifier(Said(id: "rate", text: s.panel.spoken["rate"]!))
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    // @spec CLI-UI-065
    @ViewBuilder private var away: some View {
        if let a = s.panel.away { Text(a.text).font(.subheadline).foregroundStyle(Color.faint).multilineTextAlignment(.trailing).modifier(Said(id: "away", text: s.panel.spoken["away"]!)).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, -14) }
    }
    // @spec CLI-PIC-026, CLI-PIC-032, CLI-PIC-034
    @ViewBuilder private var picture: some View {
        if let p = s.panel.picture {
            // The full width of the page, beyond the margins of the text.
            let height = PictureLayout.height(width: min(page.width, 640), room: window.height - page.minY)
            VStack(alignment: .leading, spacing: 10) {
                Button { alone = true } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        MachineView(live: live, picture: p, width: height * Picture.width / Picture.height, drawn: drawn == .picture, motion: motion).frame(height: height)
                            .onGeometryChange(for: Sight.self) { [page] in Sight($0.frame(in: .global), in: page) } action: { sight = $0 }
                            .frame(maxWidth: .infinity).padding(.horizontal, -20)
                        Marks(live: live, marks: p.marks, drawn: drawn == .picture)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(Still()).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityIdentifier("picture").accessibilityLabel(s.panel.spoken["picture"] ?? "")
                .accessibilityValue(motion.moves ? "" : "still").accessibilityAction { alone = true }.accessibilityAction(named: "Show only the machine") { alone = true }
                Voice(live: live, messages: s.messages)
            }
        }
    }
    // @spec CLI-UI-001, CLI-UI-013, CLI-UI-077, CLI-UI-078, CLI-UI-079
    private var progress: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let text = s.panel.limitingText, let shape = s.panel.limitingShape { Label(text, systemImage: shape).font(.headline) }
            if let stage = s.panel.stage { Text(stage.text).font(.headline) }
            if let p = s.panel.progress {
                Rectangle().strokeBorder(Color.ink, lineWidth: 1).overlay(alignment: .leading) { GeometryReader { g in Rectangle().fill(Layer.output.fill).frame(width: g.size.width * p.share) } }.frame(height: 10).padding(.vertical, 4)
            }
            Text(s.panel.progress.map { "Next: \($0.text)" } ?? s.panel.spoken["nextMilestone"]!).font(.subheadline).foregroundStyle(Color.faint)
            if let later = s.panel.nextStage { Text(later).font(.subheadline).foregroundStyle(Color.faint) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel((s.panel.stage.map { "\($0.spoken). " } ?? "") + (s.panel.limitingText.map { "\($0). " } ?? "") + s.panel.spoken["nextMilestone"]! + (s.panel.nextStage.map { ". \($0)" } ?? "")).accessibilityIdentifier("progress")
    }
    private var wallet: some View {
        let row = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 24))
        return row {
            total(s.panel.cycles, "Cycles to spend", "cycles")
            total(s.panel.operations, "Operations in total", "operations")
        }
    }
    private func total(_ a: Amount, _ name: String, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Figure(amount: a, style: .title2)
            Text(name).font(.subheadline).foregroundStyle(Color.faint)
        }
        .modifier(Said(id: id, text: s.panel.spoken[id]!))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    // @spec CLI-UI-033, CLI-UI-034, CLI-UI-035, CLI-UI-036, CLI-UI-037, CLI-UI-052, CLI-UI-053
    @ViewBuilder private var upgrades: some View {
        if s.panel.sections.isEmpty {
            VStack(spacing: 12) {
                pair
                if let d = s.panel.designs { DesignRows(panel: SectionPanel(section: .designs, share: 0, affordable: false, rows: d.rows, closed: d.closed), buy: buy) }
            }
        } else {
            VStack(spacing: 12) {
                VStack(spacing: 8) {
                    (textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) { ForEach(s.panel.sections.filter { $0.section != .designs }, id: \.section, content: tab) }
                    ForEach(s.panel.sections.filter { $0.section == .designs }, id: \.section, content: tab)
                    if let row = s.panel.skills { SkillsTab(row: row) { game.openSkills(); sheet = .skills } }
                }
                if let p = s.panel.sections.first(where: { $0.section == s.section }) {
                    // One control for every section, in the same place, although a design is always bought once.
                    if !s.panel.batches.isEmpty { BatchPicker(choices: s.panel.batches, chosen: s.batch) { game.buy($0) } }
                    if p.section == .designs { DesignRows(panel: p, buy: buy) } else { ForEach(p.rows, id: \.item) { u in UpgradeRow(upgrade: u, group: p.section, batch: s.batch) { buy(u) } } }
                }
            }
        }
    }
    private func tab(_ p: SectionPanel) -> some View { SectionTab(panel: p, open: p.section == s.section) { game.show(p.section) } }
    private func buy(_ u: Upgrade) { if let p = u.price { tap(.buy(u.item, levels: u.levels, quoted: p.exact)) } else { refusal = "\(u.name) is at its highest level." } }
    private var pair: some View {
        let pair = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return pair { ForEach(s.panel.upgrades, id: \.item) { u in
            UpgradeButton(upgrade: u) { buy(u) }
        } }
    }
    private var overclock: some View {
        let o = s.panel.overclock
        return Button { tap(.overclock) } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Overclock").font(.headline)
                    Spacer(minLength: 12)
                    Text(o.active ? "\(fineSpan(o.seconds)) left" + (o.ready ? ", start again" : "") : o.ready ? "Start" : "Ready in \(fineSpan(o.seconds))").font(.figure(.subheadline)).multilineTextAlignment(.trailing)
                }
                Text(o.text).font(.subheadline)
            }
        }
        .buttonStyle(Slab(layer: .gate, enabled: o.ready)).accessibilityIdentifier("overclock").accessibilityLabel(s.panel.spoken["overclock"]!)
    }
    // @spec CLI-UI-007
    private var unlocks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Unlocked").font(.headline)
            ForEach(s.panel.unlocks, id: \.feature) { u in
                VStack(alignment: .leading, spacing: 0) { Text(Words.name(u.feature)); Text(u.source).font(.subheadline).foregroundStyle(Color.faint) }.accessibilityElement(children: .combine)
            }
        }
    }
    // @spec CLI-SAVE-002, CLI-SAVE-003, CLI-UI-008
    private func tap(_ t: Tap) {
        Task {
            switch await game.tap(t) {
            case .saved: refusal = nil
            case .priceChanged(let price): refusal = "The price is now \(Words.grouped(price)) Cycles. Nothing was spent. Tap again to buy."
            case .refused(let why): refusal = why
            case .notSaved: refusal = "This was not saved. Free some space on this device, then try again."
            }
            if let refusal { AccessibilityNotification.Announcement(refusal).post() }
        }
    }
}

/// A number that shows all its digits while it is tapped on.
// @spec CLI-UI-003
struct Figure: View {
    let amount: Amount, style: Font.TextStyle
    @State private var exact = false
    var body: some View {
        Text(exact ? Words.grouped(amount.exact) : amount.short).font(.figure(style)).fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle()).onTapGesture { exact.toggle() }.accessibilityRemoveTraits(.isButton)
    }
}
/// The picture does not fade under a finger, because it moves by itself.
struct Still: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label } }
/// A solid block in one layer color. An action that is not possible yet is only outlined, and still says why when tapped.
struct Slab: ButtonStyle {
    let layer: Layer, enabled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.multilineTextAlignment(.leading).padding(14).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .foregroundStyle(enabled ? Color.white : Color.ink)
            .background { if enabled { Rectangle().fill(layer.fill) } else { Rectangle().strokeBorder(layer.line, lineWidth: 1.5) } }
            .contentShape(Rectangle()).opacity(configuration.isPressed ? 0.75 : 1)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, now in now }
    }
}
// @spec CLI-UI-002
struct UpgradeButton: View {
    let upgrade: Upgrade, buy: () -> Void
    var body: some View {
        Button(action: buy) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(upgrade.name), level \(upgrade.level)").font(.headline)
                if let p = upgrade.price { Text("\(p.short) Cycles").font(.figure(.subheadline)) } else { Text("Highest level").font(.subheadline) }
                Text(upgrade.change.exact == "0" ? "Adds nothing yet" : "Adds \(upgrade.change.short) per second").font(.subheadline)
                if let doubling = upgrade.doubles { DoublingBar(doubling: doubling) }
            }
        }
        .buttonStyle(Slab(layer: Layer(upgrade.item), enabled: upgrade.available))
        .accessibilityIdentifier("buy.\(upgrade.item.rawValue)").accessibilityLabel(upgrade.spoken)
    }
}
struct ResearchRow: View {
    let research: Research, tap: (Tap) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { if let p = research.price { tap(.research(quoted: p.exact)) } } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Research \(research.name), level \(research.level)").font(.headline)
                    if let left = research.running { Text("Next level in \(span(left))").font(.subheadline) }
                    else if let p = research.price { Text("\(p.short) Cycles for \(research.bonus)").font(.subheadline) }
                    else { Text("Highest level reached").font(.subheadline) }
                }
            }
            .buttonStyle(Slab(layer: .output, enabled: research.available)).accessibilityIdentifier("research")
            if let price = research.price {
                Menu {
                    ForEach([1, 2, 5, 10], id: \.self) { times in
                        if let p = Int(price.exact) { Button("While a level costs at most \(Words.grouped(String(p * times))) Cycles") { tap(.repeatOn(ceiling: String(p * times))) } }
                    }
                    if research.repeating != nil { Button("Stop repeating") { tap(.repeatOff) } }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "repeat"); Text(research.repeating.map { "Repeats up to \(Words.grouped($0)) Cycles" } ?? "Repeat automatically"); Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.ink).contentShape(Rectangle())
                }
                .frame(minHeight: 44).accessibilityIdentifier("repeat")
            }
        }
    }
}
// @spec CLI-TIME-011, CLI-TIME-021, CLI-TIME-022, CLI-TIME-023
struct ReturnCard: View {
    let summary: ReturnSummary, close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("You were away for \(span(summary.awaySeconds))").font(.title3.weight(.semibold))
            line("Earned while away", summary.awayOperations)
            if let limit = summary.limit { Text(limit).font(.subheadline) }
            if summary.activeSeconds > 0 { line("Earned in the \(span(summary.activeSeconds)) before", summary.activeOperations) }
            if let steps = summary.steps { Label(steps, systemImage: "checkmark").font(.subheadline).accessibilityLabel(Words.aloud(steps)) }
            ForEach(summary.completed + summary.orders + (summary.overclocks.map { [$0] } ?? []), id: \.self) { Label($0, systemImage: "checkmark").font(.subheadline) }
            Button("Continue", action: close).buttonStyle(Slab(layer: .metal, enabled: true)).font(.headline).fixedSize().padding(.top, 4)
        }
        .padding(.vertical, 12)
    }
    private func line(_ name: String, _ amount: String) -> some View { Text("\(name): \(Amount(amount).short) Operations").font(.subheadline).accessibilityLabel("\(name): \(Words.grouped(amount)) Operations") }
}
struct NoticeRow: View {
    let notice: Notice
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch notice {
            case .timeRemoved(let s): text("\(span(s)) was removed", "The server saw less time pass than this device did. Everything you bought is kept.")
            case .rulesChanged(let what): text("The rules changed", what.joined(separator: "\n"))
            case .connectToRestoreAwayTime: text("Time away could not be counted", "This device's clock moved back. Connect once and the missing time is added.")
            case .cannotSync: text("This save cannot sync", "You can keep playing it on this device.")
            case .stepReached(let what): Text(what).font(.headline).accessibilityLabel(Words.aloud(what)) // @spec CLI-UI-100
            case .updateRequired: text("An update is needed to sync", "Update SILICON in the App Store. You can keep playing until then.")
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func text(_ title: String, _ detail: String) -> some View { Text(title).font(.headline); Text(detail).font(.subheadline).foregroundStyle(Color.faint) }
}
/// A number and its caption are one thing to VoiceOver, read as one sentence.
private struct Said: ViewModifier {
    let id: String, text: String
    func body(content: Content) -> some View { content.accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText).accessibilityLabel(text).accessibilityIdentifier(id) }
}
#endif

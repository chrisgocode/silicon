#if os(iOS)
import AuthenticationServices
import SwiftUI

/// Runs an action, keeps the button from being tapped twice and shows what went wrong.
struct ActionButton: View {
    let title: String, work: () async throws -> Void
    @State private var attempt = Attempt()
    init(_ title: String, _ work: @escaping () async throws -> Void) { self.title = title; self.work = work }
    var body: some View { Button(title) { attempt.start(work) }.disabled(attempt.working).problem(attempt.problem, id: "action.error") }
}
/// Apple's own sign-in button.
struct AppleButton: UIViewRepresentable {
    let action: () -> Void
    func makeCoordinator() -> Target { Target(action) }
    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let b = ASAuthorizationAppleIDButton(type: .signIn, style: .white); b.cornerRadius = 0
        b.addTarget(context.coordinator, action: #selector(Target.tapped), for: .touchUpInside); return b
    }
    func updateUIView(_ v: ASAuthorizationAppleIDButton, context: Context) { context.coordinator.action = action }
    @MainActor final class Target: NSObject { var action: () -> Void; init(_ a: @escaping () -> Void) { action = a }; @objc func tapped() { action() } }
}

/// Everything the player can decide now. Nothing happens until they choose.
// @spec CLI-REC-003, CLI-REC-004, CLI-REC-005, CLI-SAVE-005, CLI-SAVE-011, CLI-SYNC-014, CLI-SYNC-028, CLI-REV-013
struct OfferRows: View {
    let game: Game
    @State private var losing: String?
    private func has(_ o: Offer) -> Bool { game.screen.offers.contains(o) }
    var body: some View {
        if has(.retrySaving) { row("Last action not saved", "Free some storage. Everything before it is safe.", [("Try again", .retrySaving)]) }
        if has(.replaceDamagedSave) { row("This save is damaged", "The file is kept.", [("Start a new machine", .replaceDamagedSave)]) }
        if let r = game.screen.recovery, has(.restoreRecovered) {
            row("Save from \(Words.plain(r.date.formatted(date: .abbreviated, time: .shortened)))", "\(Amount(r.operations).short) Ops · \(Amount(r.cycles).short) Cycles. \(r.warning)", [("Restore this save", .restoreRecovered)] + (has(.playSeparately) ? [("Start a new machine", .playSeparately)] : []), later: !has(.playSeparately))
        } else if has(.loadCloudSave) && has(.playSeparately) { row("You have a cloud save", "Load it, or start a new machine beside it.", [("Load cloud save", .loadCloudSave), ("Start a new machine", .playSeparately)]) }
        else if has(.loadCloudSave) { row("Recent play was not accepted", "It is sent again after the next update. Or load your cloud save. This machine stays in Old saves.", [("Load cloud save", .loadCloudSave)], later: false) }
        if has(.signInWithApple) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Sign in to sync").font(.pixel(24)).foregroundStyle(Color.gold)
                AppleRow { try await game.accept(.signInWithApple) }
                if has(.playSeparately) && !has(.loadCloudSave) { ActionButton("Start a new machine") { try await game.accept(.playSeparately) }.buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true)) }
            }.card()
        }
        if has(.syncWithoutAppCheck) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Only on this device").font(.pixel(24)).foregroundStyle(Color.gold)
                Text("The App Store has not confirmed when you got SILICON.").font(.pixel(21)).foregroundStyle(Color.faint)
                ActionButton("Ask the App Store again") { try await game.accept(.retryAppCheck) }.buttonStyle(ArcadeKey(color: .sky, wide: true))
                ActionButton("Sync without it") { if case .needsConfirmation(let text) = try await game.syncWithoutAppCheck(confirmed: false) { losing = text } }.buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true))
            }.card()
            .ask("Sync without the App Store?", Binding { losing != nil } set: { if !$0 { losing = nil } }, detail: losing, [
                Answer("Sync now", "sync.confirm") { Task { _ = try? await game.syncWithoutAppCheck(confirmed: true) } }, Answer("Cancel", "cancel", .other)
            ])
        } else if has(.retryAppCheck) { row("Only on this device", "The App Store confirms SILICON once before the first sync.", [("Confirm now", .retryAppCheck)]) }
    }
    private func row(_ title: String, _ detail: String, _ choices: [(String, Offer)], later: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.pixel(24)).foregroundStyle(Color.gold)
            Text(detail).font(.pixel(21)).foregroundStyle(Color.faint)
            ForEach(choices, id: \.0) { name, offer in ActionButton(name) { try await game.accept(offer) }.buttonStyle(ArcadeKey(color: name == choices[0].0 ? .sky : .ink, filled: name == choices[0].0, wide: true)) }
            if later { Button("Not now") { for c in choices { game.dismiss(c.1) } }.buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true)) }
        }.card()
    }
}
// @spec CLI-UI-012
struct AppleRow: View {
    let work: () async throws -> Void
    @State private var attempt = Attempt()
    var body: some View {
        AppleButton { attempt.start(work) }.frame(height: 50).frame(maxWidth: .infinity).disabled(attempt.working).opacity(attempt.working ? 0.5 : 1)
            .overlay { if attempt.working { Loader().padding(8).background(Color.deck) } }
            .problem(attempt.problem, id: "signIn.error")
    }
}

// @spec CLI-REV-004, CLI-REV-005, CLI-REV-006, CLI-REV-007, CLI-REV-008
struct ReviewSheet: View {
    let game: Game, close: () -> Void
    @State private var review: Review?
    @State private var submitting = false
    @State private var resolved = false
    @State private var problem: String?
    @State private var note: String?
    var body: some View {
        VStack(spacing: 0) {
            PageBar("Two saves", leave: "Later", id: "decideLater") { game.postponeReview(); close() } action: { if review == nil && !resolved && problem == nil { Loader() } }
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    if resolved {
                        Text("Decided on another device. The other save is in Old saves.").accessibilityLabel("Decided on another device. The other save stays recoverable in Old saves.")
                            .accessibilityIdentifier("resolved").card()
                    } else if let r = review {
                        Text(r.recommended == nil && r.timeAdjustment > 0 ? "This clock ran \(span(r.timeAdjustment)) ahead." : "Which save do you keep?").accessibilityLabel(r.why ?? "Which save do you keep?")
                        VStack(alignment: .leading, spacing: 2) {
                            if let d = r.lastSharedSync {
                                Text("Last sync · " + Words.plain(d.formatted(date:.abbreviated,time:.shortened)) + marker(r,"lastSyncAt")).accessibilityIdentifier("lastSync")
                            } else if r.changed.contains("lastSyncAt") { Text("Last sync unknown") }
                            if r.changed.contains("timeAdjustment") || r.timeAdjustment > 0 && r.recommended != nil {
                                Text("Clock " + span(r.timeAdjustment) + " ahead" + marker(r,"timeAdjustment"))
                            }
                            if r.changed.contains("choices") { Text("The choices changed").foregroundStyle(Color.gold) }
                            ForEach(r.removed,id:\.self) { role in Text(name(role) + " is gone") }
                        }.font(.pixel(21)).foregroundStyle(Color.faint)
                        ForEach(r.versions,id:\.choice) { version($0,r) }
                        if r.choices.contains(.recheck) {
                            ActionButton("Check the time again") { try await choose(.recheck) }.buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true)).accessibilityIdentifier("recheck")
                        }
                        Text("The other save stays in Old saves for 90 days.").font(.pixel(21)).foregroundStyle(Color.faint)
                    } else if let problem {
                        Text(problem).accessibilityIdentifier("review.error").card()
                        ActionButton("Try again") { await load() }.buttonStyle(ArcadeKey(color: .sky, wide: true)).accessibilityIdentifier("review.retry")
                    }
                }.page()
            }.scrollBounceBehavior(.basedOnSize).allowsHitTesting(!submitting)
            .showsProblems()
            .feedback(note, id: "comparison.changed") { note = nil }
        }
        .task { await load() }
        // @spec CLI-REV-025
        .onChange(of:game.screen.status) {
            if game.screen.status != .review && !submitting {
                resolved = true
                review = nil
            }
        }
    }
    private func name(_ c: Choice) -> String { switch c { case .cloud: "Cloud"; case .bounded: "Adjusted save"; default: "This save" } }
    // @spec CLI-REV-020, CLI-REV-022, CLI-REV-023
    private func title(_ v: SaveVersion, _ r: Review) -> String {
        switch v.choice { case .cloud: "Cloud"; case .bounded: "\(v.deviceName) −\(span(r.timeAdjustment))"; default: v.deviceName }
    }
    private func spoken(_ v: SaveVersion) -> String {
        switch v.choice { case .cloud: "the cloud save from \(v.deviceName)"; case .bounded: "the adjusted save from \(v.deviceName)"; default: "the proposed save from \(v.deviceName)" }
    }
    private func marker(_ r: Review, _ key:String) -> String { r.changed.contains(key) ? " · Changed" : "" }

    /// Operations and Cycles always, and every other value only where the saves differ.
    // @spec CLI-REV-004, CLI-REV-016, CLI-REV-023
    private func version(_ v: SaveVersion, _ r: Review) -> some View {
        let changed = r.byRole[v.choice] ?? []
        let differs = { (value: (SaveVersion) -> String?) in Set(r.versions.map { value($0) ?? "" }).count > 1 }
        let jobs = { (v: SaveVersion) in v.jobs.isEmpty ? "None" : v.jobs.joined(separator:", ") }
        let all: [(String, String?, String, Bool)] = [
            ("Operations",Amount(v.operations).short,"operations",true),
            ("Cycles",Amount(v.cycles).short,"cycles",true),
            ("Purchases",String(v.purchases),"purchases",differs { String($0.purchases) }),
            ("Lab",jobs(v),"jobs",differs(jobs)),
            ("Insights",v.insights.map(String.init),"insights",differs { $0.insights.map(String.init) }),
            ("Skills",v.skills.map(String.init),"skills",differs { $0.skills.map(String.init) }),
            ("Rules",v.olderRules == nil ? nil : "Older","rules",v.olderRules != nil)
        ]
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(title(v,r)).font(.pixel(26)).foregroundStyle(Color.sky).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if r.recommended == v.choice { Text("Suggested").font(.pixel(19)).foregroundStyle(Color.sea) }
            }
            if changed.contains("deviceName") { Text("Device changed").foregroundStyle(Color.gold) }
            ForEach(all.filter { $0.3 || changed.contains($0.2) },id:\.2) { name, value, key, _ in
                Ends { Text(name).foregroundStyle(Color.faint) } end: {
                    Text(value ?? "Unknown").foregroundStyle(changed.contains(key) ? Color.gold : Color.ink).multilineTextAlignment(.trailing)
                }.font(.pixel(21)).accessibilityElement(children: .combine).accessibilityValue(changed.contains(key) ? "Changed" : "")
            }
            if let older = v.olderRules { Text("Grows with the new rules").font(.pixel(19)).foregroundStyle(Color.faint).accessibilityLabel(older) }
            if r.choices.contains(v.choice) {
                ActionButton("Keep") { try await choose(v.choice) }.buttonStyle(ArcadeKey(color: .sky, filled: r.recommended == v.choice, wide: true))
                    .accessibilityLabel("Keep " + spoken(v) + (r.recommended == v.choice ? ", recommended" : "")).accessibilityIdentifier("keep." + v.choice.rawValue)
            }
        }.card()
    }
    // @spec CLI-REV-024, CLI-REV-026
    private func load() async {
        do {
            let current = try await game.openReview()
            if let review, review.comparisonId != current.comparisonId {
                note = "The saves changed"
                AccessibilityNotification.Announcement(note!).post()
            }
            review = current
            problem = nil
        } catch { review = nil; problem = Attempt.words(error) }
    }
    private func choose(_ c: Choice) async throws {
        guard !submitting, !resolved else { return }
        submitting = true
        defer { submitting = false }
        switch try await game.choose(c) {
        case .accepted where c == .recheck: note = "Time checked"; await load()
        case .accepted: close()
        case .alreadyResolved: resolved = true; review = nil
        case .chooseAgain: note = "The saves changed. Choose again."; await load()
        }
    }
}

/// Everything the machine has said, the last one first, with the stage it belongs to.
// @spec CLI-MSG-005
struct MessageList: View {
    let messages: [Message]
    var notices: [Notice] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(notices.reversed().enumerated()), id: \.offset) { _, notice in NoticeRow(notice: notice).card(.gold) }
            ForEach(Array(messages.reversed().enumerated()), id: \.offset) { i, m in
                VStack(alignment: .leading, spacing: 0) {
                    Text(Words.name(m.stage.rawValue)).font(.pixel(18)).foregroundStyle(Color.sea)
                    Text(m.text).font(.pixel(21)).accessibilityIdentifier("message.\(i)")
                }.card()
            }
        }
    }
}
#endif

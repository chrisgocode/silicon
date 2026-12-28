#if os(iOS)
import AuthenticationServices
import SwiftUI

/// Runs an action, keeps the button from being tapped twice and shows what went wrong.
struct ActionButton: View {
    let title: String, role: ButtonRole?, work: () async throws -> Void
    @State private var attempt = Attempt()
    init(_ title: String, role: ButtonRole? = nil, _ work: @escaping () async throws -> Void) { self.title = title; self.role = role; self.work = work }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Apple's red is too dark on this background.
            Button(role: role) { attempt.start(work) } label: { if role == .destructive { Text(title).foregroundStyle(Color.danger) } else { Text(title) } }.disabled(attempt.working).frame(minHeight: 44)
            if let problem = attempt.problem { Text(problem).font(.subheadline).foregroundStyle(Color.ink) }
        }
    }
}
/// The first choice is filled and the others are outlined, so none looks like the text above it.
struct ChoiceStyle: ButtonStyle {
    let main: Bool
    @SwiftUI.Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).multilineTextAlignment(.leading).foregroundStyle(main ? Color.white : Color.ink)
            .padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 44)
            .background(main ? Layer.metal.fill : Color.clear).overlay { Rectangle().strokeBorder(main ? Color.clear : Color.ink, lineWidth: 1.5) }
            .contentShape(Rectangle()).opacity(!enabled ? 0.5 : configuration.isPressed ? 0.75 : 1)
    }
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
        if has(.retrySaving) { row("Your last action was not saved", "Free some space on this device. Everything before it is safe.", [("Try again", .retrySaving)]) }
        if has(.replaceDamagedSave) { row("This save is damaged", "The damaged file is kept. You can start a new machine now.", [("Start a new machine", .replaceDamagedSave)]) }
        if has(.confirmDeletionAgain) { Text("Your account was not deleted. Choose Delete account below to review the request again.") }
        if let r = game.screen.recovery, has(.restoreRecovered) {
            row("A save from \(r.date.formatted(date: .abbreviated, time: .shortened)) can be restored", "It has \(Amount(r.operations).short) Operations, \(Amount(r.cycles).short) Cycles and \(r.upgrades) upgrades. \(r.warning)", [("Restore this save", .restoreRecovered)] + (has(.playSeparately) ? [("Start a new machine", .playSeparately)] : []), later: !has(.playSeparately))
        } else if has(.loadCloudSave) && has(.playSeparately) { row("You have a cloud save", "Load it here, or start a new machine beside it.", [("Load cloud save", .loadCloudSave), ("Start a new machine", .playSeparately)]) }
        else if has(.loadCloudSave) { row("The server did not accept some recent play", "Keep playing and it is sent again after the next app update, or load your cloud save. This machine stays recoverable.", [("Load cloud save", .loadCloudSave)], later: false) }
        if has(.signInWithApple) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Sign in to sync").font(.headline)
                Text("This machine stays playable without an account.").font(.subheadline).foregroundStyle(Color.faint)
                AppleRow { try await game.accept(.signInWithApple) }
                if has(.playSeparately) && !has(.loadCloudSave) { ActionButton("Start a new machine") { try await game.accept(.playSeparately) }.buttonStyle(ChoiceStyle(main: false)) }
            }
        }
        if has(.syncWithoutAppCheck) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your progress is only on this device").font(.headline)
                Text("You played before this device first connected, and the App Store has not confirmed when you got SILICON. Ask it again, or see what syncing without it would change.").font(.subheadline).foregroundStyle(Color.faint)
                ActionButton("Ask the App Store again") { try await game.accept(.retryAppCheck) }.buttonStyle(ChoiceStyle(main: true)).padding(.top, 4)
                ActionButton("Sync without it") { if case .needsConfirmation(let text) = try await game.syncWithoutAppCheck(confirmed: false) { losing = text } }.buttonStyle(ChoiceStyle(main: false)).padding(.top, 4)
            }
            .alert("Sync without the App Store?", isPresented: Binding { losing != nil } set: { if !$0 { losing = nil } }, presenting: losing) { _ in
                Button("Sync now") { Task { _ = try? await game.syncWithoutAppCheck(confirmed: true) } }; Button("Cancel", role: .cancel) {}
            } message: { Text($0) }
        } else if has(.retryAppCheck) { row("Your progress is only on this device", "The App Store has to confirm this app once before the first sync. It may ask you to sign in.", [("Confirm now", .retryAppCheck)]) }
    }
    private func row(_ title: String, _ detail: String, _ choices: [(String, Offer)], later: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(Color.faint)
            ForEach(choices, id: \.0) { name, offer in ActionButton(name) { try await game.accept(offer) }.buttonStyle(ChoiceStyle(main: name == choices[0].0)).padding(.top, 4) }
            if later { Button("Not now") { for c in choices { game.dismiss(c.1) } }.buttonStyle(ChoiceStyle(main: false)).padding(.top, 4) }
        }
    }
}
// @spec CLI-UI-012
struct AppleRow: View {
    let work: () async throws -> Void
    @State private var attempt = Attempt()
    var body: some View {
        AppleButton { attempt.start(work) }.frame(height: 50).frame(maxWidth: 360).disabled(attempt.working).opacity(attempt.working ? 0.5 : 1)
        if attempt.working { HStack(spacing: 8) { ProgressView(); Text("Connecting. This can take a moment on a slow connection.").font(.subheadline) }.accessibilityElement(children: .combine) }
        else if let problem = attempt.problem { Text(problem).font(.subheadline) }
    }
}

// @spec CLI-REV-004, CLI-REV-005, CLI-REV-006, CLI-REV-007, CLI-REV-008
struct ReviewSheet: View {
    let game: Game
    @State private var review: Review?
    @State private var submitting = false
    @State private var resolved = false
    @State private var problem: String?
    @State private var note: String?
    @SwiftUI.Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    if resolved {
                        Text("This comparison was resolved on another device. Find retained play in Recoverable saves.")
                            .accessibilityIdentifier("resolved")
                    } else if let r = review {
                        if let note { Text(note).foregroundStyle(Color.gold).accessibilityIdentifier("comparison.changed") }
                        Text(r.why ?? "")
                        if let d = r.lastSharedSync {
                            Text("Last shared sync · " + d.formatted(date:.abbreviated,time:.shortened) + marker(r,"lastSyncAt")).accessibilityIdentifier("lastSync")
                        } else if r.changed.contains("lastSyncAt") { Text("Last shared sync no longer reported") }
                        if r.timeAdjustment > 0 || r.changed.contains("timeAdjustment") {
                            Text(span(r.timeAdjustment) + " unconfirmed" + marker(r,"timeAdjustment"))
                        }
                        if r.changed.contains("choices") { Text("Available actions changed").foregroundStyle(Color.gold) }
                        ForEach(r.removed,id:\.self) { role in
                            Text((role == .bounded ? "Adjusted" : role.rawValue.capitalized) + " save no longer listed")
                        }
                        if r.choices.contains(.recheck) {
                            ActionButton("Check the time again") { try await choose(.recheck) }.accessibilityIdentifier("recheck")
                        }
                        ForEach(r.versions,id:\.choice) { v in
                            VStack(alignment:.leading,spacing:5) {
                                Text(title(v,r)).font(.pixel(24)).foregroundStyle(Color.sky)
                                version(v,r)
                            }.padding(10).frame(maxWidth:.infinity,alignment:.leading).background(Color.deck)
                        }
                        Text("The save you do not choose stays recoverable for 90 days. You can also decide later and keep playing.")
                    } else if let problem {
                        Text(problem).accessibilityIdentifier("review.error")
                        ActionButton("Try again") { await load() }.accessibilityIdentifier("review.retry")
                    } else { ProgressView("Loading both saves") }
                }.frame(maxWidth:560,alignment:.leading).padding()
            }.onWafer()
            .disabled(submitting)
            .navigationTitle("Review two saves").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Decide later") { game.postponeReview(); dismiss() }.accessibilityIdentifier("decideLater") } }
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
    // @spec CLI-REV-020, CLI-REV-022, CLI-REV-023
    private func title(_ v: SaveVersion, _ r: Review) -> String {
        let name = switch v.choice { case .cloud: "In the cloud, from \(v.deviceName)"; case .proposed: "Proposed save from \(v.deviceName)"; default: "Adjusted save from \(v.deviceName)" }
        return r.recommended == v.choice ? name + " (recommended)" : name
    }
    private func marker(_ r: Review, _ key:String) -> String { r.changed.contains(key) ? " · Changed" : "" }

    // @spec CLI-REV-004, CLI-REV-023
    @ViewBuilder private func version(_ v: SaveVersion, _ r: Review) -> some View {
        let changed = r.byRole[v.choice] ?? []
        if changed.contains("deviceName") { Text("Device changed").foregroundStyle(Color.gold) }
        let fields = [
            ("Operations",Words.grouped(v.operations),"operations"),
            ("Cycles",Words.grouped(v.cycles),"cycles"),
            ("Purchases",String(v.purchases),"purchases"),
            ("Research",v.jobs.isEmpty ? "None" : v.jobs.joined(separator:", "),"jobs"),
            ("Insights",v.insights.map(String.init),"insights"),
            ("Skills",v.skills.map(String.init),"skills"),
            ("Rules",v.olderRules,"rules")
        ]
        ForEach(fields,id:\.2) { name, value, key in
            if value != nil || changed.contains(key) {
                LabeledContent(name + (changed.contains(key) ? " · Changed" : ""),value:value ?? "No longer reported")
                    .font(.callout).monospacedDigit()
            }
        }
        if r.choices.contains(v.choice) { ActionButton("Keep " + title(v,r)) { try await choose(v.choice) }.accessibilityIdentifier("keep." + v.choice.rawValue) }
    }
    // @spec CLI-REV-024, CLI-REV-026
    private func load() async {
        do {
            let current = try await game.openReview()
            if let review, review.comparisonId != current.comparisonId {
                note = "The saves changed. Review the current choices."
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
        case .accepted where c == .recheck: note = "The time was checked again."; await load()
        case .accepted: dismiss()
        case .alreadyResolved: resolved = true; review = nil
        case .chooseAgain: note = "One of the saves has changed since. Please choose again."; await load()
        }
    }
}

/// Everything the machine has said, the last one first.
// @spec CLI-MSG-005
struct MessageList: View {
    let messages: [Message]
    var body: some View {
        Rows { ForEach(Array(messages.reversed().enumerated()), id: \.offset) { i, m in Text(m.text).font(.voice).foregroundStyle(Color.ink).accessibilityIdentifier("message.\(i)") } }
            .navigationTitle("Messages").navigationBarTitleDisplayMode(.inline)
    }
}
#endif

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
        if has(.confirmDeletionAgain) { row("Your account was not deleted", "The server needs you to confirm it again.", [("Delete account", .confirmDeletionAgain)]) }
        if has(.eraseLocalSave) { row("Your account is deleted", "This save is still on this device. It will not be uploaded again.", [("Erase this save", .eraseLocalSave)]) }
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
    @State private var problem: String?
    @State private var note: String?
    @SwiftUI.Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Rows {
                if let r = review {
                    Section { if let note { Text(note).font(.headline) }; Text(r.why ?? ""); if let d = r.lastSharedSync { Text("Both saves were last the same on \(d.formatted(date: .abbreviated, time: .shortened)).") }; if r.timeAdjustment > 0 { Text("\(span(r.timeAdjustment)) on this device could not be confirmed.") } }
                    ForEach(r.versions, id: \.choice) { v in Part(title(v, r)) { version(v, r) } }
                    if r.choices.contains(.recheck) { Section { ActionButton("Check the time again") { try await choose(.recheck) } } }
                    Section { Text("The save you do not choose stays recoverable for 90 days. You can also decide later and keep playing.") }
                } else if let problem { Text(problem); ActionButton("Try again") { await load() } } else { ProgressView("Loading both saves") }
            }
            .navigationTitle("Review two saves").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Decide later") { game.postponeReview(); dismiss() } } }
        }
        .task { await load() }
    }
    private func title(_ v: SaveVersion, _ r: Review) -> String {
        let name = switch v.choice { case .cloud: "In the cloud, from \(v.deviceName)"; case .proposed: "From \(v.deviceName)"; default: "From \(v.deviceName), with confirmed time only" }
        return r.recommended == v.choice ? name + " (recommended)" : name
    }
    @ViewBuilder private func version(_ v: SaveVersion, _ r: Review) -> some View {
        ForEach([("Operations", Words.grouped(v.operations), "operations"), ("Cycles", Words.grouped(v.cycles), "cycles"), ("Purchases", String(v.purchases), "purchases"), ("Research running", v.jobs.isEmpty ? "None" : v.jobs.joined(separator: ", "), "jobs")], id: \.0) { name, value, field in
            LabeledContent(name) { HStack { if r.changed.contains(field) { Text("Changed").font(.subheadline.weight(.semibold)) }; Text(value).monospacedDigit() }.foregroundStyle(Color.faint) }
        }
        if let insights = v.insights, let skills = v.skills { LabeledContent("Insights earned") { Text(String(insights)).foregroundStyle(Color.faint) }; LabeledContent("Skills learned") { Text(String(skills)).foregroundStyle(Color.faint) } } // @spec CLI-REV-017
        if let older = v.olderRules { Text(older) }
        if r.choices.contains(v.choice) { ActionButton("Keep this save") { try await choose(v.choice) } }
    }
    private func load() async { do { review = try await game.openReview(); problem = nil } catch { problem = Attempt.words(error) } }
    private func choose(_ c: Choice) async throws {
        switch try await game.choose(c) {
        case .accepted where c == .recheck: note = "The time was checked again."; await load()
        case .accepted, .alreadyResolved: dismiss()
        case .chooseAgain: note = "One of the saves has changed since. Please choose again."; await load()
        }
    }
}

// @spec CLI-REV-010, CLI-ACCT-001, CLI-ACCT-002, CLI-ACCT-003, CLI-ACCT-004, CLI-SYNC-003, CLI-SYNC-029
struct SettingsSheet: View {
    let game: Game
    @State private var saves: [RecoverableSave] = []
    @State private var local: [String] = []
    @State private var question: Question?
    @State private var wifiOnly = false
    @SwiftUI.Environment(\.dismiss) private var dismiss
    /// Something that needs a second, informed tap.
    struct Question { var title: String, losing: String, action: String, work: () async throws -> Void }

    var body: some View {
        NavigationStack {
            Rows {
                Part("Save") {
                    LabeledContent("Status") { Text(game.screen.status.rawValue).foregroundStyle(Color.faint) }
                    if game.screen.offers.isDisjoint(with: [.signInWithApple, .eraseLocalSave]) { ActionButton("Sync now") { try await game.syncNow() } }
                    Toggle("Sync over Wi-Fi only", isOn: $wifiOnly).onChange(of: wifiOnly) { game.wifiOnly = wifiOnly; Task { await game.connectionChanged() } }
                }
                Section { NavigationLink("Messages") { MessageList(messages: game.screen.messages) }.accessibilityIdentifier("messages") }
                Part("Account") {
                    if game.accountOffers.contains(.linkApple) { Text("Link an Apple Account to open this machine on your other devices."); AppleRow { try await game.accept(.linkApple) } }
                    if game.accountOffers.contains(.signInWithApple) { Text("Sign in to sync this machine."); AppleRow { try await game.signInWithApple() } }
                    if game.screen.status != .onDevice || game.accountOffers.isEmpty {
                        guarded("Sign out", "Sign out") { try await game.signOut(confirmed: $0) }
                        guarded("Delete account", "Delete account") { try await game.deleteAccount(confirmed: $0) }
                    }
                }
                Part("Recoverable saves") {
                    if saves.isEmpty { Text("None. When two saves disagree, the one you do not choose is kept here.") }
                    ForEach(saves, id: \.id) { s in
                        VStack(alignment: .leading) {
                            Text("\(s.deviceName), \(Amount(s.operations).short) Operations, \(Amount(s.cycles).short) Cycles")
                            Text(s.expires.map { "Kept until \($0.formatted(date: .abbreviated, time: .omitted))" } ?? "Kept on this device").font(.subheadline)
                            guarded("Restore", "Restore this save") { try await game.restore(s.id, confirmed: $0) }
                        }
                    }
                }
                Part("Machines on this device") {
                    ForEach(Array(local.enumerated()), id: \.element) { i, id in
                        if id == game.screen.saveId { Text("Machine \(i + 1), open now") } else { ActionButton("Open machine \(i + 1)") { try await game.open(save: id); await load() } }
                    }
                    guarded("Erase this machine from this device", "Erase") { try await game.eraseLocalSave(confirmed: $0) }
                }
                if game.offersMeasuring { Part("Test build") { NavigationLink("Measure the picture") { MeasurePage(build: game.environment.build) }.accessibilityIdentifier("measure") } } // @spec CLI-PIC-044
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert(question?.title ?? "", isPresented: Binding { question != nil } set: { if !$0 { question = nil } }, presenting: question) { q in
                Button(q.action, role: .destructive) { Task { try? await q.work(); await load() } }; Button("Cancel", role: .cancel) {}
            } message: { Text($0.losing) }
        }
        .task { wifiOnly = game.wifiOnly; await load() }
    }
    private func load() async { local = ((try? game.savesOnDevice()) ?? []).sorted(); saves = (try? await game.recoverableSaves()) ?? [] }
    private func guarded(_ title: String, _ action: String, _ run: @escaping (Bool) async throws -> Guarded) -> some View {
        ActionButton(title, role: action == "Restore this save" ? nil : .destructive) {
            if case .needsConfirmation(let losing) = try await run(false) { question = Question(title: title + "?", losing: losing, action: action) { _ = try await run(true) } } else { await load() }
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

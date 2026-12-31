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

struct MessageList: View {
    let messages: [Message]
    var notices: [Notice] = []
    /// Plays the ending again, on every device once the machine has reached it.
    // @spec CLI-UNI-028
    var again: (() -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let again { Button(action: again) { HStack(spacing: 8) { Sprite("universe", 21, tint: .lime); Text("Play the ending"); Spacer(minLength: 0); Sprite("arrow", 16) } }.buttonStyle(ArcadeKey(color: .ink, filled: false, wide: true)).accessibilityIdentifier("ending.again") }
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

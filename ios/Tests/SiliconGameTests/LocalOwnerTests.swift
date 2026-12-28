import Foundation
import Testing
@testable import SiliconGame

/// Read the durable side of a profile independently of its SwiftUI presentation.
/// These names describe the proposed SQLite layout. Adapt just this reader if
/// storage uses different names. Never create a missing database as a side effect.
@MainActor private struct OwnerRecords {
    struct Binding: Equatable {
        let key: String
        let revision: Int
        let number: Int
    }
    private let db: Database
    init(_ p: Phone) throws {
        let file = p.directory.appendingPathComponent("profiles.sqlite")
        try #require(FileManager.default.fileExists(atPath: file.path), "Missing private profile store")
        db = try Database(file)
        try db.rows("pragma query_only = on")
    }
    func binding(_ save: String) throws -> Binding {
        let matches = try db.rows("""
            select b.owner, b.number, a.revision from binding b
            join appearance a on a.owner = b.owner where b.save = ?
            """, save)
        try #require(matches.count == 1)
        let row = matches[0]
        return Binding(key: try #require(row["owner"] as? String), revision: try #require(row["revision"] as? Int),
                       number: try #require(row["number"] as? Int))
    }
    func contains(_ key: String) throws -> Bool {
        try !db.rows("select 1 from appearance where owner = ?", key).isEmpty
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct LocalOwnerTests {
    // @spec CLI-OWN-001, CLI-OWN-002, CLI-OWN-003, CLI-OWN-026
    @Test func offlineGuestsCannotInheritAnErasedAppearance() async throws {
        let p = Phone(online: false), original = try await p.launch()
        let save = original.screen.saveId
        let first = try OwnerRecords(p).binding(save)
        #expect(!first.key.isEmpty && first.key != save)
        let reopened = try await p.launch()
        #expect(try OwnerRecords(p).binding(save) == first)
        #expect(try await reopened.eraseLocalSave(confirmed: true) == .done)
        let next = try OwnerRecords(p)
        #expect(try !next.contains(first.key))
        #expect(try next.binding(reopened.screen.saveId).key != first.key)
        let again = try await p.launch()
        #expect(again.screen.saveId != save)
        #expect(try !OwnerRecords(p).contains(first.key))
    }

    // Pins Access guest linking and the signed checkpoint continuation supplied by Machine.
    // @spec CLI-OWN-006, CLI-OWN-024, CLI-OWN-004
    @Test(arguments: [true, false]) func identitySurvivesLinkOrGuestRecovery(_ link: Bool) async throws {
        let p = Phone(online: false), g = try await p.launch()
        let original = try OwnerRecords(p).binding(g.screen.saveId)
        await p.play(g, 5)
        #expect(await g.tap(core) == .saved)
        await p.connect(g)
        #expect(try OwnerRecords(p).binding(g.screen.saveId).key == original.key)
        if link {
            try await g.signInWithApple()
            await p.sync(g)
            #expect(p.save.linked == "ada")
            _ = try await g.signOut(confirmed: true)
        } else {
            p.cloud.revoke()
            #expect(await g.tap(memory) == .saved)
            await p.connect(g)
            p.clock.advance(61)
            await g.idle()
            #expect(!p.cloud.requests("POST /v1/saves/import").isEmpty)
        }
        #expect(try OwnerRecords(p).binding(g.screen.saveId).key == original.key)
        for request in p.cloud.sent {
            #expect(!request.path.contains(original.key) && request.bytes?.contains(original.key) != true)
        }
        for file in p.files where file.path.contains("/saves/") {
            #expect(try !Data(contentsOf: file).contains(original.key))
        }
    }

    // Pins the existing-account result of Access. A failed link proves no shared ownership.
    // @spec CLI-OWN-007, CLI-OWN-008, CLI-SET-005
    @Test func sameAppleNameAfterFailedLinkCannotMergeLocalPlayers() async throws {
        let (p, g) = try await Phone.synced(), guest = g.screen.saveId
        let one = try OwnerRecords(p).binding(guest)
        p.cloud.create("apple-ada", linked: "ada")
        try? await g.signInWithApple()
        await p.sync(g)
        #expect(try OwnerRecords(p).binding(guest) == one)
        try await g.accept(.signInWithApple)
        await p.sync(g)
        let other = g.screen.saveId
        let two = try OwnerRecords(p).binding(other)
        #expect(two.key != one.key && two.number != one.number)
        try await g.open(save: guest)
        #expect(try OwnerRecords(p).binding(guest) == one)
        #expect(try OwnerRecords(p).binding(other) == two)
    }
}

@MainActor struct AppearanceTransactions {
    // @spec CLI-OWN-012, CLI-OWN-013, CLI-OWN-014, CLI-OWN-017, CLI-OWN-019, CLI-OWN-020, CLI-OWN-022, CLI-OWN-025, CLI-OWN-026, CLI-OWN-027, CLI-OWN-034
    @Test func consolidationIsAtomicAndStaleEditorsStayRetired() async throws {
        let p = Phone(online:false), g = try await p.launch()
        let db = try #require(g.profiles)
        let a = g.screen.saveId
        let ada = try db.write(Appearance(name:"Ada"),for:db.open(a,verified:"player"))
        let grace = try db.write(Appearance(name:"Grace"),for:db.open("b",verified:nil))
        let pending = try db.open("b",verified:"player")
        #expect(pending.owner == ada.owner && pending.number != ada.number)
        #expect(pending.choices.map(\.value.name) == ["Ada","Grace"])
        #expect(throws:NotNow.self) { try db.write(.init(),for:ada) }
        #expect(throws:NotNow.self) { try db.write(.init(),for:grace) }
        for name in ["Grace","Lin"] {
            _ = try db.write(.init(name:name),for:db.open(name,verified:nil))
            _ = try db.open(name,verified:"player")
        }
        #expect(throws:NotNow.self) { try db.write(grace.value,for:pending,choosing:true) }
        try db.remove("b",entire:false)
        let reopened = try Profiles(p.directory)
        let updated = try reopened.open(a,verified:"player")
        #expect(updated.choices.map(\.value.name) == ["Ada","Grace","Lin"])
        #expect(updated.choices[1].number == nil)
        let final = try reopened.write(grace.value,for:updated,choosing:true)
        #expect(try db.read("Lin")?.value == grace.value)
        #expect(try db.read("Grace")?.choices.isEmpty == true)
        try db.remove("Lin",entire:true)
        #expect(try reopened.closedNumber(a) == ada.number)
        #expect(try reopened.closedNumber("b") == nil)
        #expect(throws:NotNow.self) { try reopened.write(.init(),for:final) }
        #expect(throws:NotNow.self) { try reopened.open(a,verified:"player") }
        #expect(try reopened.open("new",verified:"player").value == Appearance())
    }

    // @spec CLI-OWN-026, CLI-OWN-028, CLI-DEL-008, CLI-DEL-016
    @Test func aRetainedSiblingKeepsOnlyItsPrivateNumberUntilErased() async throws {
        let p = Phone(online:false), g = try await p.launch()
        let db = try #require(g.profiles)
        let id = g.screen.saveId
        try await g.store.change { $0.profileId = "one" }
        await g.show()
        let original = try #require(g.profile)
        _ = try db.write(.init(name:"Private"),for:original)
        _ = try db.open("other",verified:"one")
        try db.remove("other",entire:true)
        let restarted = try await p.launch()
        #expect(restarted.closedAccount && restarted.profile == nil)
        #expect(restarted.closedNumber == original.number)
        #expect(try await restarted.machineLabels().first?.number == original.number)
        #expect(try db.read(id) == nil)
        _ = try await restarted.eraseLocalSave(confirmed:true)
        #expect(try db.closedNumber(id) == nil)
        #expect(restarted.profile?.number != original.number)
    }

    // @spec CLI-OWN-015, CLI-OWN-016, CLI-OWN-032, CLI-PROF-008, CLI-PROF-009, CLI-PROF-018
    @Test func explicitDefaultsAndPreviewCountAsEdits() async throws {
        let p = Phone(online:false), g = try await p.launch()
        let db = try #require(g.profiles)
        let first = try db.open(g.screen.saveId,verified:"p")
        let draft = Appearance(name:"\u{2002}**Ada**\u{00a0}")
        #expect(draft.normalized == "**Ada**")
        let valid = String(repeating:"👩🏾‍💻",count:14)
        #expect(Appearance(name:valid).normalized == valid)
        for invalid in ["","  ","\u{200B}","a\nb","a\u{2029}b","a\u{1}b","a\u{202E}b",valid+"x"] {
            #expect(throws:NotNow.self) { try db.write(.init(name:invalid),for:first) }
        }
        let preview = Appearance(showStage:true)
        for save in ["second","third"] {
            _ = try db.write(preview,for:db.open(save,verified:nil))
            let joined = try db.open(save,verified:"p")
            #expect(joined.edited && joined.choices.isEmpty && joined.value == preview)
        }
        _ = try db.write(.init(),for:db.open("fourth",verified:nil))
        #expect(try db.open("fourth",verified:"p").choices.map(\.value) == [preview,Appearance()])
    }
}

extension AppearanceTransactions {
    // @spec CLI-OWN-011, CLI-OWN-033
    @Test func resetOfUnreadableAppearanceRequiresTheOriginalRevision() async throws {
        let p = Phone(online:false), g = try await p.launch()
        let db = try #require(g.profiles), save = g.screen.saveId
        try db.db.rows("update appearance set value=?",Data("bad".utf8))
        g.reloadProfile()
        #expect(g.profile == nil)
        try db.db.rows("update appearance set revision=revision+1")
        #expect(throws:NotNow.self) { try g.resetProfile() }
        #expect(throws:DecodingError.self) { try db.read(save) }
        g.reloadProfile()
        try g.resetProfile()
        #expect(g.profile?.value == Appearance() && g.profile?.edited == true)
        #expect(g.screen.saveId == save)
    }
}

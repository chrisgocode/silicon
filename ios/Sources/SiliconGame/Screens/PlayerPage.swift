#if os(iOS)
import SwiftUI

struct PlayerPage: View {
    let game: Game, system: Bool, account: Bool, close: () -> Void
    enum Page: String {
        case profile = "Profile", edit = "Edit profile", choose = "Choose profile", log = "Machine log", measure = "Measure the picture"
        case account = "Saves & account", machines = "Machines", archives = "Old saves", remove = "Erase & delete"
    }
    @AppStorage("reduceMotion") var motion = false
    @State private var path: [Page] = []
    @State private var original: Profiles.Card?
    @State private var draft = Appearance()
    @FocusState private var naming: Bool
    @State private var stored = false
    @State private var failure: String?
    @State private var question: Question?
    @State private var wifi = false
    @State private var localCopies: [RecoverableSave] = []
    @State private var cloudCopies: [RecoverableSave] = []
    @State private var remoteIssue: String?
    @State private var readingLocal = true
    @State private var localFailure = false
    @State private var localReady = false
    @State private var checking = false
    /// Nothing is said about the cloud before its first answer.
    @State private var checked = false
    @State private var loadRevision = 0
    @State private var restored = false
    @SwiftUI.Environment(\.scenePhase) private var scene
    @State private var machines: [Game.MachineLabel] = []
    @State private var busy: String?
    @State private var discarding = false
    @State private var stale = false
    @State private var resetting = false
    @State private var resetFailed = false
    @State private var measuring: Measuring?
    /// Asked in the game's own window over the page, which stays as it is.
    struct Question {
        let title: String, label: String, warning: String?, id: String, source: String
        var danger = true
        let execute: () async throws -> Void
    }
    var value: Appearance { game.profile?.value ?? Appearance() }
    var stage: String { Words.name(MachineStage(of:game.screen.state).rawValue) }
    var page: Page { path.last ?? (account ? .account : .profile) }
    var machine: String { (game.profile?.number ?? game.closedNumber).map { "Machine \($0)" } ?? "This machine" }
    // @spec CLI-EDIT-002, CLI-EDIT-003, CLI-EDIT-004
    func back() {
        guard busy == nil else { return }
        failure = nil; question = nil; stored = false
        if page == .edit, draft != original?.value { discarding = true; return }
        if path.isEmpty { close() } else { path.removeLast() }
    }
    func route(_ name: String, _ icon: String, _ id: String, _ next: Page) -> some View {
        Button { path.append(next); stored = false; failure = nil } label: {
            HStack { Sprite(icon); Text(name); Spacer(minLength: 0); Sprite("arrow",16) }
        }.buttonStyle(ArcadeKey(color:.ink,filled:false,wide:true)).accessibilityIdentifier(id)
    }
    // @spec CLI-PROF-003, CLI-PROF-004, CLI-LAY-004, CLI-LAY-010, CLI-OWN-027, CLI-OWN-028
    var body: some View {
        VStack(spacing:0) {
            // Work in progress shows in the bar, so the page below it stays where it is.
            PageBar(page.rawValue, back: back) { if let busy { Loader().accessibilityIdentifier(busy) } }
            ScrollView {
                VStack(alignment:.leading,spacing:8) { contents }.page()
            }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).id(page).allowsHitTesting(busy == nil)
            .showsProblems()
            .feedback(feedbackText, id: feedbackID) {
                stored = false
                failure = nil
                restored = false
                resetFailed = false
            }
            if page == .edit && !game.closedAccount {
                Button("Save") { save() }.buttonStyle(ArcadeKey(color:.sea,wide:true)).padding(8)
                    .disabled(stale || draft.normalized == nil).accessibilityIdentifier("profile.save")
            }
        }
        .task(id:page) { await load() }
        .onChange(of:game.connectivityRevision) { if page == .archives { Task { await load() } } }
        .onChange(of:scene) { if scene == .active && page == .archives { Task { await load() } } }
        .onChange(of:game.closedAccount) { if game.closedAccount { draft = Appearance(); original = nil; path = []; question = nil } }
        .ask("Discard changes?", $discarding, [Answer("Keep editing", "keepEditing"), Answer("Discard", "discard", .danger) { path.removeLast() }])
        .ask(question?.title ?? "", Binding { question != nil } set: { if !$0 { question = nil } }, detail: question?.warning, detailID: question?.id == "restore.confirm" ? "restore.summary" : "consequences",
             question.map { q in [Answer(q.label, q.id, q.danger ? .danger : .main) { answer(q) }, Answer("Cancel", "cancel", .other)] } ?? [])
    }
    private func answer(_ q: Question) {
        run(q.id == "restore.confirm" ? "restore.pending" : q.id == "switch.confirm" ? "switch.loading" : q.id) {
            guard q.source == game.screen.saveId else { throw NotNow.gone }
            try await q.execute()
        }
    }
    // @spec CLI-LAY-019, CLI-PROF-009
    private var feedbackText: String? {
        if let failure { return failure }
        if page == .profile && resetFailed { return "Reset failed. Try again." }
        if page == .profile && stored { return "Saved on this device" }
        if page == .archives && restored { return "Machine restored" }
        return nil
    }
    private var feedbackID: String {
        if failure != nil {
            if page == .edit && stale { return "profile.changed" }
            if page == .choose { return "choice.changed" }
            if page == .machines { return "switch.failed" }
            return "problem"
        }
        if restored { return "restore.success" }
        return resetFailed ? "reset.failed" : "profile.saved"
    }
    @ViewBuilder var contents: some View {
        switch page {
        case .profile: profile
        case .edit: edit
        case .choose: choose
        case .account: access
        case .machines: local
        case .archives: archives
        case .remove: remove
        case .log: MessageList(messages: game.screen.messages, notices: game.screen.notices)
        case .measure: MeasurePage(build:game.environment.build,measuring:$measuring)
        }
    }
    // @spec CLI-PROF-010, CLI-OWN-009, CLI-OWN-010, CLI-OWN-011
    func banner(_ a:Appearance,_ id:String) -> some View {
        let known = Appearance.portraits.indices.contains(a.portrait) && Sprite.available("p"+String(a.portrait))
        return HStack(spacing:14) {
            Sprite("p"+String(known ? a.portrait : 0),85).accessibilityElement()
                .accessibilityLabel(known ? Appearance.portraits[a.portrait] : "Relay")
                .accessibilityIdentifier(!known || game.closedAccount ? "profile.defaultPortrait" : a.portrait == 0 ? id+".portrait" : id+".portrait.\(a.portrait)")
            VStack(alignment:.leading) {
                Text(verbatim:a.name).font(.pixel(30)).lineLimit(id == "draft" ? 1 : nil).accessibilityIdentifier(id+".name")
                if a.title > 0, Appearance.titles.indices.contains(a.title) {
                    Text(Appearance.titles[a.title]).font(.pixel()).foregroundStyle(Color.gold)
                        .accessibilityIdentifier(id+".title.\(a.title)")
                }
                // @spec CLI-PROF-014
                if id == "profile", a.showStage { Text(stage).foregroundStyle(Color.sea).accessibilityIdentifier("profile.stage") }
            }
        }.card()
    }
    @ViewBuilder var profile: some View {
        banner(value,"profile")
        if game.closedAccount { Text("Account closed").accessibilityIdentifier("account.closed") }
        else if game.profile == nil {
            Button("Retry") { game.reloadProfile() }.buttonStyle(ArcadeKey(color:.sky,wide:true)).accessibilityIdentifier("profile.retry")
            Button("Reset profile") { resetting = true }.buttonStyle(ArcadeKey(color:.danger,filled:false,wide:true)).accessibilityIdentifier("profile.reset")
                .ask("Reset profile?", $resetting, [Answer("Reset", "reset.confirm", .danger) { reset() }, Answer("Cancel", "cancel", .other)])
        }
        Ends {
            Text("\(game.screen.state.designs.count) designs · \(game.screen.state.skills.count) skills").font(.pixel(21)).foregroundStyle(Color.sea).accessibilityIdentifier("profile.stats")
        } end: {
            Button("Edit") {
                original = game.profile; draft = value; stale = false; path.append(.edit); stored = false
                #if DEBUG
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-uiTest"), let at = args.firstIndex(of:"-uiTestDraft64"), args.indices.contains(at+1),
                   let data = Data(base64Encoded:args[at+1]) { draft.name = String(decoding:data,as:UTF8.self) }
                #endif
            }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityLabel("Edit profile").accessibilityIdentifier("profile.edit")
                .disabled(game.profile?.choices.isEmpty != true)
        }
        if !game.screen.hub.season.medals.isEmpty { Medals(all: game.screen.hub.season.medals) }
        if game.profile?.choices.isEmpty == false { route("Choose profile","bot","profile.choose",.choose) }
        // @spec CLI-PROF-013, CLI-PROF-014, CLI-PROF-015, CLI-SET-002, CLI-SET-016
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Show stage",isOn:Binding(get:{ value.showStage },set:{ on in
                guard let original = game.profile else { return }
                var change = value; change.showStage = on
                do { try game.saveProfile(change,original:original) } catch { failure = Brief.notSaved }
            })).disabled(game.profile?.choices.isEmpty != true).accessibilityIdentifier("profile.showStage")
            Toggle("Reduce motion",isOn:$motion).accessibilityIdentifier("motion")
            if system { Text("Already on in iOS").font(.pixel(19)).foregroundStyle(Color.faint).accessibilityIdentifier("motion.system") }
            Toggle("Sync on Wi-Fi only",isOn:$wifi).accessibilityIdentifier("wifiOnly")
                .onChange(of:wifi) { game.wifiOnly = wifi; Task { await game.connectionChanged() } }
        }.toggleStyle(PixelToggle()).card()
        route("Machine log","book","messages",.log)
        route("Saves & account","save","account",.account)
        if game.offersMeasuring { route("Measure the picture","target","measure",.measure) }
    }
    // @spec CLI-PROF-006, CLI-PROF-007, CLI-PROF-009, CLI-PROF-011, CLI-PROF-012, CLI-EDIT-010
    @ViewBuilder var edit: some View {
        banner(draft,"draft")
        HStack {
            TextField("Display name",text:$draft.name).font(.pixel()).textFieldStyle(.plain).padding(8).frame(minHeight:44).background(Color.raised).border(naming ? Color.sea : Color.edge,width:2).focused($naming).tint(Color.sea).autocorrectionDisabled().accessibilityValue(Text(verbatim:draft.name)).accessibilityIdentifier("name")
            if stale {
                Button("Reload") { game.reloadProfile(); draft = value; original = game.profile; stale = false; failure = nil }
                    .buttonStyle(ArcadeKey(color:.sky)).accessibilityIdentifier("profile.reload")
            } else {
                Button("Clear") { draft.name = "" }.buttonStyle(ArcadeKey(color:.ink,filled:false)).accessibilityIdentifier("name.clear")
            }
        }
        // Measure the full hint even when it is invisible. Invalid input stays editable.
        Text("1 to 14 characters")
            .font(.pixel(19)).foregroundStyle(Color.gold)
            .opacity(draft.normalized == nil ? 1 : 0)
            .accessibilityHidden(draft.normalized != nil).accessibilityIdentifier("name.error")
        Text("Portrait").font(.pixel(24)).foregroundStyle(Color.gold)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8), count: 4), spacing: 8) {
            ForEach(0..<4,id:\.self) { i in
                Button { draft.portrait = i } label: { Sprite("p\(i)",64).padding(6).frame(maxWidth: .infinity).background(Color.deck).border(draft.portrait == i ? Color.sea : Color.edge,width:draft.portrait == i ? 4 : 2) }
                    .accessibilityLabel(Appearance.portraits[i]).accessibilityAddTraits(draft.portrait == i ? .isSelected : []).accessibilityIdentifier("portrait.\(i)")
            }
        }
        Text("Title").font(.pixel(24)).foregroundStyle(Color.gold)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 8), count: 2), spacing: 8) {
            ForEach(0..<4,id:\.self) { i in
                Button(Appearance.titles[i]) { draft.title = i }.buttonStyle(Chip(on: draft.title == i, color: .sea)).accessibilityAddTraits(draft.title == i ? .isSelected : []).accessibilityIdentifier("title.\(i)")
            }
        }
    }
    func save() {
        guard let original else { return }
        do { try game.saveProfile(draft,original:original); path.removeLast(); stored = true; failure = nil }
        catch {
            stale = (try? game.profiles?.read(original.save)) != original
            failure = stale ? "This profile changed. Reload it." : Brief.notSaved
        }
    }
    func reset() {
        resetting = false
        do { try game.resetProfile(); resetFailed = false } catch { resetFailed = true }
    }
    // @spec CLI-OWN-018, CLI-OWN-020, CLI-OWN-030
    @ViewBuilder var choose: some View {
        if let c = game.profile {
            ForEach(Array(c.choices.enumerated()),id:\.offset) { i,option in
                let a = option.value
                let label = (option.number.map { "Machine \($0)" } ?? "Local profile") + " · " + a.name
                Button {
                    question = Question(title:"Use \(a.name)?",label:"Use " + a.name,warning:"The other profiles are removed.",id:"choice.confirm",source:c.save,danger:false) {
                        try game.saveProfile(a,original:c,choosing:true); path.removeLast()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) { Text(label).font(.pixel(21)).foregroundStyle(Color.faint); banner(a,"candidate") }.contentShape(Rectangle())
                }.accessibilityLabel([label, Appearance.portraits.indices.contains(a.portrait) ? Appearance.portraits[a.portrait] : "Relay", Appearance.titles.indices.contains(a.title) ? Appearance.titles[a.title] : "No title", a.showStage ? "Stage visible" : "Stage hidden"].joined(separator:", ")).accessibilityIdentifier("candidate.\(i+1)")
            }
            Button("Decide later") { back() }.buttonStyle(ArcadeKey(color:.sky,wide:true)).accessibilityIdentifier("decideLater")
        }
    }
    /// The rows above the notices are always the same and always in the same place.
    // @spec CLI-SET-004, CLI-DEL-008, CLI-DEL-016, CLI-LAY-019
    @ViewBuilder var access: some View {
        Ends {
            VStack(alignment: .leading, spacing: 2) {
                Text(machine).font(.pixel(28)).foregroundStyle(Color.gold).accessibilityIdentifier("activeMachine")
                if game.closedAccount { Text("Account closed").accessibilityIdentifier("deletion.status") }
                else { Text(game.screen.status.rawValue).foregroundStyle(Color.faint).accessibilityIdentifier("syncState") }
            }
        } end: {
            if !game.closedAccount { ActionButton("Sync now") { try await game.syncNow() }.buttonStyle(ArcadeKey(color:.sky)).accessibilityIdentifier("syncNow") }
        }.card()
        if !game.closedAccount {
            route("Machines","chip","machines",.machines)
            route("Old saves","clock","archives",.archives)
        }
        route(removable ? "Erase & delete" : "Erase","cross","account.remove",.remove)
        if !game.closedAccount {
            OfferRows(game:game)
            if game.accountOffers.contains(.linkApple) { AppleRow { try await game.accept(.linkApple) } }
            else if game.accountOffers.contains(.signInWithApple) && !game.screen.offers.contains(.signInWithApple) { AppleRow { try await game.signInWithApple() } }
            else if removable { guarded("Sign out","account.signOut",game.signOut) }
            if game.screen.status == .recovering { Text("Your save here is safe. Keep playing and sync again later.").accessibilityIdentifier("recovery.options") }
            if game.screen.offers.contains(.confirmDeletionAgain) { Text("Your account was not deleted. Try again.").accessibilityIdentifier("deletion.again") }
        }
    }
    /// Whether there is an account to sign out of or to delete.
    private var removable: Bool { !game.closedAccount && (game.accountOffers.isEmpty || game.screen.status == .synced || game.screen.offers.contains(.confirmDeletionAgain)) }
    // @spec CLI-SET-009, CLI-SET-010
    @ViewBuilder var remove: some View {
        guarded("Erase \(machine)","local.erase",game.eraseLocalSave,danger:true)
        if removable { guarded("Delete account","account.delete",game.deleteAccount,danger:true) }
    }
    // @spec CLI-SET-005
    @ViewBuilder var local: some View {
        ForEach(machines) { item in
            Button {
                run("preparing") {
                    await game.courier.handOver()
                    let n = await game.store.decisions()
                    question = Question(title:"Switch to Machine \(item.number)?",label:"Switch",warning:Brief.leave(unsent:n),id:"switch.confirm",source:game.screen.saveId,danger:false) {
                        try await game.open(save:item.id); close()
                    }
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Machine \(item.number) · \(item.stage)")
                        Text(Words.plain(item.last.formatted(date:.abbreviated,time:.shortened))).font(.pixel(19)).foregroundStyle(Color.faint)
                    }
                    Spacer(minLength: 0)
                    Sprite(item.id == game.screen.saveId ? "check" : "arrow", 16)
                }
            }.buttonStyle(ArcadeKey(color:.ink,filled:false,wide:true)).accessibilityLabel("Machine \(item.number) · \(item.stage) · last played \(Words.plain(item.last.formatted()))")
                .accessibilityAddTraits(item.id == game.screen.saveId ? .isSelected : []).accessibilityIdentifier("machine.\(item.number)").disabled(item.id == game.screen.saveId)
        }
    }
    // @spec CLI-REV-010, CLI-REV-027, CLI-REV-028, CLI-REV-029
    // @spec CLI-REV-030, CLI-REV-031, CLI-REV-032
    @ViewBuilder var archives: some View {
        // Both headings are always there, and what they say about a source stands below its entries.
        heading("On this device", loading: readingLocal, "local.checking")
        copies(localCopies,device:true)
        if localFailure {
            Ends {
                Text("Can’t read these saves").accessibilityIdentifier("local.failed")
            } end: {
                Button("Retry") { Task { await load() } }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("local.retry")
            }
        } else if localCopies.isEmpty, !readingLocal { Text("None").foregroundStyle(Color.faint).accessibilityIdentifier("local.empty") }
        heading("In the cloud", loading: checking, "remote.checking")
        copies(cloudCopies,device:false)
        if !checking {
            if let remoteIssue {
                if !cloudCopies.isEmpty { Text("This list may be incomplete").foregroundStyle(Color.faint).accessibilityIdentifier("remote.incomplete") }
                Ends {
                    Text(remoteIssue).accessibilityIdentifier("remote.unavailable")
                } end: {
                    Button("Retry") { Task { await load() } }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("remote.retry")
                }
            } else if checked && cloudCopies.isEmpty { Text("None").foregroundStyle(Color.faint).accessibilityIdentifier(localCopies.isEmpty && !readingLocal && !localFailure ? "archives.empty" : "remote.empty") }
        }
    }
    private func heading(_ text: String, loading: Bool, _ id: String) -> some View {
        HStack {
            Text(text).font(.pixel(24)).foregroundStyle(Color.gold).accessibilityAddTraits(.isHeader)
            if loading { Loader().accessibilityLabel("Checking").accessibilityIdentifier(id) }
        }.frame(minHeight: 32)
    }
    func copies(_ entries:[RecoverableSave],device:Bool) -> some View {
        ForEach(Array(entries.enumerated()),id:\.element.id) { i,save in
            let stale = device ? readingLocal || localFailure : checking || remoteIssue != nil
            Ends {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(save.deviceName) · \(Amount(save.operations).short) Ops")
                        .accessibilityLabel("\(save.deviceName) · \(Words.grouped(save.operations)) Operations" + (stale ? " · last checked" : "")).accessibilityIdentifier((device ? "local." : "archive.") + String(i+1))
                    if let end = save.expires { Text("Until \(Words.plain(end.formatted(date:.abbreviated,time:.omitted)))").font(.pixel(19)).foregroundStyle(Color.faint) }
                }
            } end: {
                guarded("Restore",(device ? "local.restore." : "restore.") + String(i+1)) { try await game.restore(save.id,confirmed:$0) }
                    .disabled(stale || game.screen.status == .recovering || game.screen.status == .review || (device && !localReady))
            }.card()
        }
    }
    // @spec CLI-SET-006, CLI-SET-009, CLI-SET-010, CLI-SET-011, CLI-SET-012, CLI-SET-013, CLI-SET-014, CLI-SET-015, CLI-SET-017
    func guarded(_ label:String,_ id:String,_ work:@escaping (Bool) async throws -> Guarded,danger:Bool = false) -> some View {
        Button(label) {
            run(id.contains("restore.") ? "upload.pending" : "preparing") {
                let source = game.screen.saveId, restoring = id.contains("restore.")
                if !restoring && id != "account.delete" { await game.courier.handOver() }
                var summary: String?
                if restoring {
                    guard case let .needsConfirmation(losing:text) = try await work(false) else { return }
                    summary = text
                }
                let count = await game.store.decisions(), record = await game.store.record
                let stage = restoring ? game.restoreStage : nil
                let warning = switch id {
                case "local.erase": Brief.erase(cloud: record.linked && !record.closed, unsent: count)
                case "account.signOut": Brief.signOut(unsent: count)
                case "account.delete": Brief.delete(unsent: count)
                default: summary
                }
                let title = switch id { case "local.erase": "Erase \(machine)?"; case "account.delete": "Delete account?"; case "account.signOut": "Sign out?"; default: "Restore \(stage ?? "this save")?" }
                question = Question(title:title,label:stage.map { "Restore " + $0 } ?? label,warning:warning,id:restoring ? "restore.confirm" : "confirm",source:source,danger:danger) {
                    guard await game.store.decisions() == count else { throw NotNow.gone }
                    guard case .done = try await work(true) else { throw NotNow.gone }
                    if restoring && source == game.screen.saveId {
                        restored = true
                        await load()
                    } else { close() }
                }
            }
        }.buttonStyle(ArcadeKey(color:danger ? .danger : .sky,filled:false,wide:!id.contains("restore."))).accessibilityIdentifier(id)
    }
    func run(_ progress:String,_ work:@escaping () async throws -> Void) {
        guard busy == nil else { return }
        busy = progress; failure = nil
        Task {
            defer { busy = nil }
            do { try await work() } catch {
                if page == .archives {
                    await load()
                    failure = "Not restored. Check your connection."
                } else {
                    failure = page == .choose ? "Not saved. Choose again." : "That didn’t work. Try again."
                    game.reloadProfile()
                }
            }
        }
    }
    func load() async {
        wifi = game.wifiOnly
        do {
            // Read on the page before, so the list opens complete.
            if page == .machines || page == .account { machines = try await game.machineLabels() }
            if page == .archives {
                loadRevision += 1
                let ticket = loadRevision, source = game.screen.saveId
                func current() -> Bool {
                    ticket == loadRevision && page == .archives && source == game.screen.saveId && !Task.isCancelled
                }
                checking = true
                readingLocal = true
                failure = nil
                let local = try? await game.deviceCopies()
                guard current() else { return }
                localFailure = local == nil
                localReady = local?.ready == true
                if let local { localCopies = local.items }
                readingLocal = false
                let remote = try? await game.cloudCopies()
                guard current() else { return }
                checking = false
                guard let remote else { remoteIssue = "Can’t reach the cloud. Check your connection."; checked = true; return }
                remoteIssue = remote.issue
                checked = true
                if remote.issue == nil || !remote.items.isEmpty { cloudCopies = remote.items }
            }
        } catch { failure = "Can’t read saves. Try again." }
    }
}
#endif

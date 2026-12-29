#if os(iOS)
import SwiftUI

struct PlayerPage: View {
    let game: Game, system: Bool, account: Bool
    enum Page: String {
        case profile = "Player profile", edit = "Edit profile", card = "Player card", settings = "Settings", preferences = "Game preferences"
        case account = "Saves & account", machines = "Local machines", archives = "Recoverable saves", log = "Machine log", choose = "Choose profile"
    }
    @SwiftUI.Environment(\.dismiss) var dismiss
    @AppStorage("reduceMotion") var motion = false
    @State private var path: [Page] = []
    @State private var original: Profiles.Card?
    @State private var draft = Appearance()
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
    struct Question {
        let label: String, warning: String, id: String, source: String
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
        if path.isEmpty { dismiss() } else { path.removeLast() }
    }
    func route(_ name: String, _ icon: String, _ id: String, _ next: Page) -> some View {
        Button { path.append(next); stored = false; failure = nil } label: {
            HStack { Sprite(icon); Text(name); Spacer(); Sprite("arrow",18) }
        }.buttonStyle(ArcadeKey(color:.ink,filled:false)).accessibilityIdentifier(id)
    }
    // @spec CLI-PROF-003, CLI-PROF-004, CLI-LAY-004, CLI-LAY-010, CLI-OWN-027, CLI-OWN-028
    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                HStack {
                    Button("‹ Back",action:back).buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("back")
                    Text(page.rawValue).font(.pixel(28)).foregroundStyle(Color.gold)
                    Spacer()
                }.padding(8).background(Color.deck)
                ScrollView {
                    VStack(alignment:.leading,spacing:10) {
                        if let q = question {
                            Text(q.warning).accessibilityIdentifier(q.id == "restore.confirm" ? "restore.summary" : "consequences")
                            Button(q.label) { question = nil; run(q.id == "restore.confirm" ? "restore.pending" : q.id == "switch.confirm" ? "switch.loading" : q.id) { guard q.source == game.screen.saveId else { throw NotNow.gone }; try await q.execute() } }
                                .buttonStyle(ArcadeKey()).accessibilityIdentifier(q.id)
                            Button("Cancel") { question = nil }.buttonStyle(ArcadeKey(filled:false)).accessibilityIdentifier("cancel")
                        } else if let busy {
                            ProgressView("Working…").accessibilityIdentifier(busy)
                        } else { contents }
                    }.frame(maxWidth:560,alignment:.leading).padding(14).frame(maxWidth:.infinity)
                }.scrollDismissesKeyboard(.interactively)
                .feedback(feedbackText, id: feedbackID) {
                    stored = false
                    failure = nil
                    restored = false
                    resetFailed = false
                }
                if page == .edit && !game.closedAccount {
                    Button("Save profile") { save() }.buttonStyle(ArcadeKey(color:.sea))
                        .disabled(stale || draft.normalized == nil).accessibilityIdentifier("profile.save")
                }
            }.background(Color.wafer.ignoresSafeArea()).toolbar(.hidden,for:.navigationBar)
            .task(id:page) { await load() }
            .onChange(of:game.connectivityRevision) { if page == .archives { Task { await load() } } }
            .onChange(of:scene) { if scene == .active && page == .archives { Task { await load() } } }
            .onChange(of:game.closedAccount) { if game.closedAccount { draft = Appearance(); original = nil; path = []; question = nil } }
            .confirmationDialog("Discard your changes?",isPresented:$discarding) {
                Button("Discard",role:.destructive) { path.removeLast() }.accessibilityIdentifier("discard")
                Button("Keep editing",role:.cancel) {}.accessibilityIdentifier("keepEditing")
            }
        }
    }
    // @spec CLI-LAY-019, CLI-PROF-009
    private var feedbackText: String? {
        if let failure { return failure }
        if page == .profile && resetFailed { return "Reset failed. Retry to check this profile." }
        if page == .profile && stored { return "Saved on this device." }
        if page == .archives && restored { return "Machine restored." }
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
        case .card: card
        case .choose: choose
        case .settings: settings
        case .account: access
        case .machines: local
        case .archives: archives
        case .log:
            ForEach(Array(game.screen.messages.reversed().enumerated()),id:\.offset) { i,m in
                Text(Words.name(m.stage.rawValue)).foregroundStyle(Color.sea).font(.pixel())
                Text(m.text).accessibilityIdentifier("message.\(i)")
            }
        case .preferences:
            Toggle("Reduce Motion",isOn:$motion).accessibilityIdentifier("motion")
            if system { Text("Reduce Motion is active in iOS.").accessibilityIdentifier("motion.system") }
            Toggle("Sync over Wi-Fi only",isOn:$wifi).accessibilityIdentifier("wifiOnly")
                .onChange(of:wifi) { game.wifiOnly = wifi; Task { await game.connectionChanged() } }
        }
    }
    // @spec CLI-PROF-010, CLI-OWN-009, CLI-OWN-010, CLI-OWN-011
    func banner(_ a:Appearance,_ id:String) -> some View {
        let known = Appearance.portraits.indices.contains(a.portrait) && Sprite.available("p"+String(a.portrait))
        return HStack(spacing:14) {
            Sprite("p"+String(known ? a.portrait : 0),80).accessibilityElement()
                .accessibilityLabel(known ? Appearance.portraits[a.portrait] : "Relay")
                .accessibilityIdentifier(!known || game.closedAccount ? "profile.defaultPortrait" : id == "card" || a.portrait == 0 ? id+".portrait" : id+".portrait.\(a.portrait)")
            VStack(alignment:.leading) {
                Text(verbatim:a.name).font(.pixel(30)).lineLimit(id == "draft" ? 1 : nil).accessibilityIdentifier(id+".name")
                if a.title > 0, Appearance.titles.indices.contains(a.title) {
                    Text(Appearance.titles[a.title]).font(.pixel()).foregroundStyle(Color.gold)
                        .accessibilityIdentifier(id == "card" ? "card.title" : id+".title.\(a.title)")
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(Color.deck).border(Color.edge,width:2)
    }
    @ViewBuilder var profile: some View {
        banner(value,"profile")
        if game.closedAccount { Text("Account closed").accessibilityIdentifier("account.closed") }
        else if game.profile == nil {
            Button("Retry") { game.reloadProfile() }.accessibilityIdentifier("profile.retry")
            Button("Reset local profile") { resetting = true }.accessibilityIdentifier("profile.reset")
                .confirmationDialog("Reset local profile?", isPresented: $resetting) {
                    Button("Confirm reset", role: .destructive) { reset() }.accessibilityIdentifier("reset.confirm")
                }

        }
        HStack {
            Text(stage).accessibilityIdentifier("profile.stage")
            Spacer()
            Text("\(game.screen.state.designs.count) designs · \(game.screen.state.skills.count) skills").accessibilityIdentifier("profile.stats")
        }.font(.pixel(20)).foregroundStyle(Color.sea)
        Button {
            original = game.profile; draft = value; stale = false; path.append(.edit); stored = false
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-uiTest"), let at = args.firstIndex(of:"-uiTestDraft64"), args.indices.contains(at+1),
               let data = Data(base64Encoded:args[at+1]) { draft.name = String(decoding:data,as:UTF8.self) }
            #endif
        } label: { Text("Edit profile").frame(maxWidth:.infinity) }.buttonStyle(ArcadeKey()).accessibilityIdentifier("profile.edit")
            .disabled(game.profile?.choices.isEmpty != true)
        if game.profile?.choices.isEmpty == false { route("Choose profile","bot","profile.choose",.choose) }
        route("Machine log","book","messages",.log)
        route("Player card","pilot","playerCard",.card)
        route("Settings","gear","settings",.settings)
    }
    // @spec CLI-PROF-006, CLI-PROF-007, CLI-PROF-009, CLI-PROF-011, CLI-PROF-012, CLI-EDIT-010
    @ViewBuilder var edit: some View {
        banner(draft,"draft")
        HStack {
            TextField("Display name",text:$draft.name).font(.pixel()).textFieldStyle(.plain).padding(8).frame(minHeight:44).background(Color.raised).border(Color.edge,width:2).autocorrectionDisabled().accessibilityValue(Text(verbatim:draft.name)).accessibilityIdentifier("name")
            if stale {
                Button("Reload") { game.reloadProfile(); draft = value; original = game.profile; stale = false; failure = nil }
                    .buttonStyle(ArcadeKey()).accessibilityIdentifier("profile.reload")
            } else {
                Button("Clear") { draft.name = "" }.buttonStyle(ArcadeKey(filled:false)).accessibilityIdentifier("name.clear")
            }
        }
        // Measure the full hint even when it is invisible. Invalid input stays editable.
        Text("Use 1–14 visible characters on one line.")
            .font(.pixel(19)).foregroundStyle(Color.gold)
            .opacity(draft.normalized == nil ? 1 : 0)
            .accessibilityHidden(draft.normalized != nil).accessibilityIdentifier("name.error")
        Text("Portrait").font(.pixel(26))
        HStack {
            ForEach(0..<4,id:\.self) { i in
                Button { draft.portrait = i } label: { Sprite("p\(i)",48).padding(4).border(draft.portrait == i ? Color.gold : Color.edge,width:3) }
                    .accessibilityLabel(Appearance.portraits[i]).accessibilityIdentifier("portrait.\(i)")
            }
        }
        Text("Title").font(.pixel(26))
        ForEach(0..<4,id:\.self) { i in
            Button(Appearance.titles[i]) { draft.title = i }.buttonStyle(ArcadeKey(color:.violet,filled:draft.title == i)).accessibilityIdentifier("title.\(i)")
        }
    }
    func save() {
        guard let original else { return }
        do { try game.saveProfile(draft,original:original); path.removeLast(); stored = true; failure = nil }
        catch {
            stale = (try? game.profiles?.read(original.save)) != original
            failure = stale ? "This profile changed. Reload to see the current version." : "Not saved. Check storage and try again."
        }
    }
    func reset() {
        resetting = false
        do { try game.resetProfile(); resetFailed = false } catch { resetFailed = true }
    }
    // @spec CLI-PROF-013, CLI-PROF-014, CLI-PROF-015, CLI-PROF-016, CLI-PROF-017
    @ViewBuilder var card: some View {
        banner(value,"card")
        Text("Only you can see this").accessibilityIdentifier("card.privacy")
        if value.showStage { Text(stage).accessibilityIdentifier("card.stage") }
        Toggle("Show stage",isOn:Binding(get:{ value.showStage },set:{ on in
            guard let original = game.profile else { return }
            var change = value; change.showStage = on
            do { try game.saveProfile(change,original:original) } catch { failure = "Couldn’t save. Try again." }
        })).disabled(game.profile?.choices.isEmpty != true).accessibilityIdentifier("card.showStage")
    }
    // @spec CLI-OWN-018, CLI-OWN-020, CLI-OWN-030
    @ViewBuilder var choose: some View {
        if let c = game.profile {
            ForEach(Array(c.choices.enumerated()),id:\.offset) { i,option in
                let a = option.value
                let label = (option.number.map { "Machine \($0)" } ?? "Local profile") + " · " + a.name
                Button {
                    question = Question(label:"Use " + a.name,warning:"Keep this profile and remove the other appearances?",id:"choice.confirm",source:c.save) {
                        try game.saveProfile(a,original:c,choosing:true); path.removeLast()
                    }
                } label: {
                    VStack { Text(label); banner(a,"candidate"); Text(a.showStage ? "Stage visible" : "Stage hidden") }
                }.accessibilityLabel([label, Appearance.portraits.indices.contains(a.portrait) ? Appearance.portraits[a.portrait] : "Relay", Appearance.titles.indices.contains(a.title) ? Appearance.titles[a.title] : "No title", a.showStage ? "Stage visible" : "Stage hidden"].joined(separator:", ")).accessibilityIdentifier("candidate.\(i+1)")
            }
            Button("Decide later") { back() }.buttonStyle(ArcadeKey()).accessibilityIdentifier("decideLater")
        }
    }
    // @spec CLI-SET-001, CLI-SET-002, CLI-SET-003, CLI-SET-016, CLI-PIC-044
    @ViewBuilder var settings: some View {
        route("Game preferences","tune","preferences",.preferences)
        route("Machine log","book","messages",.log)
        route("Player card","pilot","playerCard",.card)
        route("Saves & account","save","account",.account)
        if game.offersMeasuring {
            NavigationLink("Measure the picture") { MeasurePage(build:game.environment.build,measuring:$measuring).toolbar(.visible,for:.navigationBar) }
                .buttonStyle(ArcadeKey()).accessibilityIdentifier("measure")
        }
    }
    // @spec CLI-SET-004, CLI-DEL-008, CLI-DEL-016
    @ViewBuilder var access: some View {
        Text(machine).font(.pixel(28)).accessibilityIdentifier("activeMachine")
        if game.closedAccount {
            Text("Account closed. This machine stays on this device.").accessibilityIdentifier("deletion.status")
        } else {
            Text(game.screen.status.rawValue).accessibilityIdentifier("syncState")
            if game.screen.status == .recovering {
                Text("Your device copy is safe. You can keep playing while the cloud save is checked. Sync again to check for recovery options.")
                    .accessibilityIdentifier("recovery.options")
            }
            ActionButton("Sync now") { try await game.syncNow() }.accessibilityIdentifier("syncNow")
            OfferRows(game:game)
            if game.accountOffers.contains(.linkApple) { AppleRow { try await game.accept(.linkApple) } }
            else if game.accountOffers.contains(.signInWithApple) && !game.screen.offers.contains(.signInWithApple) { AppleRow { try await game.signInWithApple() } }
            route("Local machines","chip","machines",.machines)
            route("Recoverable saves","save","archives",.archives)
            if game.accountOffers.isEmpty || game.screen.status == .synced || game.screen.offers.contains(.confirmDeletionAgain) {
                guarded("Sign out","account.signOut",game.signOut)
                guarded("Delete account","account.delete",game.deleteAccount)
            }
        }
        guarded("Erase local machine","local.erase",game.eraseLocalSave)
    }
    @ViewBuilder var local: some View {
        ForEach(machines) { item in
            Button("Machine \(item.number) · \(item.stage) · last played \(item.last.formatted())") {
                run("preparing") {
                    await game.courier.handOver()
                    let n = await game.store.decisions()
                    question = Question(label:"Switch to Machine \(item.number)",warning:"\(n) unsent decisions stay on this device.",id:"switch.confirm",source:game.screen.saveId) {
                        try await game.open(save:item.id); dismiss()
                    }
                }
            }.buttonStyle(ArcadeKey(color:.sky,filled:false)).accessibilityIdentifier("machine.\(item.number)").disabled(item.id == game.screen.saveId)
        }
    }
    // @spec CLI-REV-010, CLI-REV-027, CLI-REV-028, CLI-REV-029
    // @spec CLI-REV-030, CLI-REV-031, CLI-REV-032
    @ViewBuilder var archives: some View {
        // Refresh and retry states follow the entries, so a failure cannot move Restore.
        copies(localCopies,device:true)
        copies(cloudCopies,device:false)
        if readingLocal { ProgressView("Checking this device…").accessibilityIdentifier("local.checking") }
        else if localFailure {
            Text("Couldn’t read this device’s saves.").accessibilityIdentifier("local.failed")
            Button("Retry device check") { Task { await load() } }.accessibilityIdentifier("local.retry")
        } else if localCopies.isEmpty { Text("No device copies").accessibilityIdentifier("local.empty") }
        if checking { ProgressView("Checking cloud saves…").accessibilityIdentifier("remote.checking") }
        else if let remoteIssue {
            if !cloudCopies.isEmpty {
                Text("Cloud list incomplete. Last checked entries are read-only.").accessibilityIdentifier("remote.incomplete")
            }
            Text(remoteIssue).accessibilityIdentifier("remote.unavailable")
            Button("Retry") { Task { await load() } }.accessibilityIdentifier("remote.retry")
        } else if cloudCopies.isEmpty {
            if !readingLocal && !localFailure && localCopies.isEmpty {
                Text("No recoverable saves").accessibilityIdentifier("archives.empty")
            } else { Text("No cloud copies").accessibilityIdentifier("remote.empty") }
        }
    }
    func copies(_ entries:[RecoverableSave],device:Bool) -> some View {
        ForEach(Array(entries.enumerated()),id:\.element.id) { i,save in
            let stale = device ? readingLocal || localFailure : checking || remoteIssue != nil
            Text("\(save.deviceName) · \(save.operations) Operations" + (stale ? " · last checked" : ""))
                .accessibilityIdentifier((device ? "local." : "archive.") + String(i+1))
            Text(save.expires.map { "Kept until \($0.formatted())" } ?? "On this device").font(.pixel(19))
            guarded("Restore",(device ? "local.restore." : "restore.") + String(i+1)) { try await game.restore(save.id,confirmed:$0) }
                .disabled(stale || game.screen.status == .recovering || game.screen.status == .review || (device && !localReady))
        }
    }
    // @spec CLI-SET-006, CLI-SET-009, CLI-SET-010, CLI-SET-011, CLI-SET-012, CLI-SET-013, CLI-SET-014, CLI-SET-015, CLI-SET-017
    func guarded(_ label:String,_ id:String,_ work:@escaping (Bool) async throws -> Guarded) -> some View {
        Button(label) {
            run(id.hasPrefix("restore.") ? "upload.pending" : "preparing") {
                let source = game.screen.saveId
                let result: Guarded
                if id == "local.erase" || id == "account.signOut" {
                    await game.courier.handOver()
                    let n = await game.store.decisions()
                    let warning = id == "local.erase" ? "Erase this machine from the device? Unsent play will be lost. Cloud access requires a linked account." : "Sign out on this device? Unsent play stays here. Cloud access requires your linked account."
                    result = .needsConfirmation(losing:"\(warning) \(n) unsent decisions.")
                } else { result = try await work(false) }
                guard case let .needsConfirmation(losing:warning) = result else { return }
                let count = await game.store.decisions()
                let detail = id == "account.delete" ? warning + " \(count) unsent decisions remain local." : warning
                let action = id.hasPrefix("restore.") ? game.restoreStage.map { "Restore " + $0 } ?? label : label
                question = Question(label:action+" · "+machine,warning:detail,id:id.contains("restore.") ? "restore.confirm" : "confirm",source:source) {
                    guard await game.store.decisions() == count else { throw NotNow.gone }
                    guard case .done = try await work(true) else { throw NotNow.gone }
                    if id.contains("restore.") && source == game.screen.saveId {
                        restored = true
                        await load()
                    } else { dismiss() }
                }
            }
        }.buttonStyle(ArcadeKey(color:.gold,filled:false)).accessibilityIdentifier(id)
    }
    func run(_ progress:String,_ work:@escaping () async throws -> Void) {
        guard busy == nil else { return }
        busy = progress; failure = nil
        Task {
            defer { busy = nil }
            do { try await work() } catch {
                if page == .archives {
                    await load()
                    failure = "Restore couldn’t finish. Check your connection and resolve any save warning before trying again. You can keep playing."
                } else {
                    failure = page == .choose ? "Profile choice not saved. Check the available profiles and try again." : "Couldn’t finish. Check the current save and try again."
                    game.reloadProfile()
                }
            }
        }
    }
    func load() async {
        wifi = game.wifiOnly
        do {
            if page == .machines { machines = try await game.machineLabels() }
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
                guard let remote else { remoteIssue = "Unable to check cloud saves. Try again."; return }
                remoteIssue = remote.issue
                if remote.issue == nil || !remote.items.isEmpty { cloudCopies = remote.items }
            }
        } catch { failure = "Unable to read saves. Please try again." }
    }
}
#endif

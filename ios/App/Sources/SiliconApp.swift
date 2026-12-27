import SiliconGame
import SwiftUI

@main struct SiliconApp: App {
    @State private var opened: Result<Game, any Error>?
    @SwiftUI.Environment(\.scenePhase) private var phase
    private let network = NetworkWatch(), arguments = ProcessInfo.processInfo.arguments

    var body: some Scene {
        WindowGroup {
            Group {
                switch opened {
                case .success(let game): GameScreen(game: game, calm: arguments.contains("-uiTestReduceMotion") ? true : nil).task(id: phase) { await run(game) }
                case .failure: ContentUnavailableView { Label("SILICON cannot open", systemImage: "externaldrive.badge.exclamationmark") } description: { Text("Your save was not changed. Free some space on this device and try again.") } actions: { Button("Try again") { Task { await open() } } }
                case nil: Color.clear
                }
            }
            .task { await open() }
        }
    }
    private func open() async {
        do {
            let info = Bundle.main.infoDictionary ?? [:], address = (info["SiliconServer"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) }
            let build = info["CFBundleVersion"] as? String
            var environment = try SiliconGame.Environment.live(server: address, network: network, build: SiliconGame.Environment.build(build), deviceName: UIDevice.current.name)
            if arguments.contains("-uiTest") { // A new offline machine for every test.
                environment.connection = { .none }
                environment.directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                // The machine passes every stage up to the named one in its first second. The later ones stay out of reach.
                // `-uiTestNext 120` puts the stage after that at 120 Operations.
                if let stage = value("-uiTestStage") ?? (value("-uiTestNext") == nil ? nil : "transistor") { environment.catalogs = { [next = value("-uiTestNext")] in try [quick(Catalog.bundled().last!, to: stage, next: next)] } }
                if value("-uiTestOrigin") == "xcode" { environment.origin = { .xcode } }
            }
            let game = try await Game.launch(environment)
            opened = .success(game)
            for await _ in network.changes { await game.connectionChanged() }
        } catch { opened = .failure(error) }
    }
    private func value(_ name: String) -> String? { arguments.firstIndex(of: name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } }
    /// Counts time once a second while the app is open. Leaving the app ends the active time.
    private func run(_ game: Game) async {
        if arguments.contains("-trace") { print("SILICON phase", phase, "status", game.screen.status.rawValue, "Wi-Fi only", game.wifiOnly) }
        switch phase {
        case .active:
            await game.enterForeground()
            while !Task.isCancelled { await game.refresh(); try? await Task.sleep(for: .seconds(1)) }
        case .background:
            let work = UIApplication.shared.beginBackgroundTask()
            await Task { await game.enterBackground(); await game.idle() }.value
            UIApplication.shared.endBackgroundTask(work)
        default: break
        }
    }
}

/// The published rules with the first thresholds lowered, for tests of the screen only.
private func quick(_ catalog: Data, to stage: String, next later: String?) throws -> Data {
    var rules = try JSONSerialization.jsonObject(with: catalog) as! [String: Any], stages = rules["stages"] as! [[String: Any]]
    let last = stages.firstIndex { $0["feature"] as? String == stage } ?? -1
    var goal = 0
    func next() -> String { goal += 1; return String(goal) }
    for i in stages.indices where i <= last {
        stages[i]["operations"] = next()
        // The steps of the named stage stay out of reach too.
        if i < last, let steps = stages[i]["steps"] as? [[String: Any]] { stages[i]["steps"] = steps.map { step in var step = step; step["operations"] = next(); return step } }
    }
    if let later, stages.indices.contains(last + 1) { stages[last + 1]["operations"] = later }
    rules["stages"] = stages
    return try JSONSerialization.data(withJSONObject: rules, options: [.sortedKeys, .withoutEscapingSlashes])
}

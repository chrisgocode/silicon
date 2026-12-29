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
            .font(.pixel())
            .task { await open() }
        }
    }
    private func open() async {
        do {
            let info = Bundle.main.infoDictionary ?? [:], address = (info["SiliconServer"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) }
            let build = info["CFBundleVersion"] as? String
            var environment = try SiliconGame.Environment.live(server: address, network: network, build: SiliconGame.Environment.build(build), deviceName: UIDevice.current.name)
            #if DEBUG
            if arguments.contains("-uiTest") {
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("silicon-ui-test", isDirectory: true)
                if !arguments.contains("-uiTestResume"), FileManager.default.fileExists(atPath: directory.path) {
                    try FileManager.default.removeItem(at: directory)
                }
                environment.directory = directory
                environment.secrets = TemporarySecrets()
                environment.transport = OfflineTransport()
                environment.connection = { .none }
                environment.origin = { .unknown }
                if let scenario = value("-uiTestScenario") {
                    try environment.prepareJourney(scenario)
                    try scenario.write(to:directory.appendingPathComponent("journey"), atomically:true, encoding:.utf8)
                } else if let scenario = try? String(contentsOf:directory.appendingPathComponent("journey"),encoding:.utf8) {
                    try environment.prepareJourney(scenario)
                }
                // The machine passes every stage up to the named one in its first second. The later ones stay out of reach.
                // `-uiTestNext 120` puts the stage after that at 120 Operations.
                if let stage = value("-uiTestStage") ?? (value("-uiTestNext") == nil ? nil : "transistor") { environment.catalogs = { [next = value("-uiTestNext")] in try [quick(Catalog.bundled().last!, to: stage, next: next)] } }
                if value("-uiTestOrigin") == "xcode" { environment.origin = { .xcode } }
            }
            #endif
            let game = try await Game.launch(environment)
            #if DEBUG
            if arguments.contains("-uiTest"), let scenario = value("-uiTestScenario") {
                try await game.seedJourney(scenario)
            }
            #endif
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

#if DEBUG
private struct OfflineTransport: Transport {
    func send(_ request: Request) async throws -> Response { throw URLError(.notConnectedToInternet) }
}
private final class TemporarySecrets: SecretStore, @unchecked Sendable {
    private let lock = NSLock()
    private var data = [String: Data]()
    func read(_ name: String) -> Data? { lock.withLock { data[name] } }
    func write(_ name: String, _ bytes: Data) { lock.withLock { data[name] = bytes } }
    func delete(_ name: String) { lock.withLock { data[name] = nil } }
}
#endif

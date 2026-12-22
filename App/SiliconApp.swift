import SwiftUI
import SiliconCore

@main
struct SiliconApp: App {
    @State private var game = GameSession()
    var body: some Scene {
        WindowGroup { Console(game: game) }
    }
}

private struct Console: View {
    let game: GameSession
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.05, blue: 0.085).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack {
                        Text("SILICON").tracking(4).font(.headline)
                        Spacer()
                        Text("LOCAL  /  01").foregroundStyle(.secondary)
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        if let m = game.projection() {
                            machinePanel(m)
                        } else {
                            ContentUnavailableView("Waiting for the machine", systemImage: "cpu",
                                description: Text("Start the development server on this Mac."))
                        }
                    }
                    HStack {
                        Circle().fill(game.connected ? Color.mint : Color.orange).frame(width: 8, height: 8)
                        Text(game.status).font(.footnote).foregroundStyle(.secondary)
                        Spacer()
                        Button("Sync") { Task { await game.submit() } }.disabled(game.busy)
                    }
                }
                .padding(24).frame(maxWidth: 580)
            }
        }
        .preferredColorScheme(.dark).tint(.mint)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await game.submit()
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
    }

    @ViewBuilder private func machinePanel(_ m: Machine) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("OPERATIONS").font(.caption).foregroundStyle(.secondary)
            Text(m.operations.formatted()).font(.system(size: 44, weight: .medium, design: .rounded))
                .minimumScaleFactor(0.4).lineLimit(1)
            Text("\(m.opsPerSecond) ops/s  ·  \(m.cycles) cycles").foregroundStyle(.mint)
        }
        .monospacedDigit()
        VStack(alignment: .leading, spacing: 12) {
            ForEach([Action.addCore, Action.addMemory], id: \.rawValue) { action in
                let core = action == .addCore
                let capacity = core ? m.computeCapacity : m.memoryCapacity
                let title = core ? "Compute" : "Memory"
                HStack {
                    Text(title)
                    Spacer()
                    Text("\(capacity) ops/s").monospacedDigit()
                }
                ProgressView(value: Double(capacity), total: Double(max(m.computeCapacity, m.memoryCapacity)))
                    .tint(capacity == m.baseRate ? .orange : .mint)
            }
            Text(m.computeCapacity == m.memoryCapacity ? "Balanced capacities" :
                (m.computeCapacity < m.memoryCapacity ? "Limited by compute" : "Limited by memory"))
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(18).background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 16))
        VStack(spacing: 12) {
            ForEach(Action.allCases, id: \.rawValue) { action in
                let blocked = action == .overclock && m.readyAt > m.asOf
                let label = switch action {
                case .addCore: "Core · Lv \(m.cores)"
                case .addMemory: "Memory · Lv \(m.memory)"
                case .overclock: m.boostEnds > m.asOf ? "Overclock active" : "Overclock"
                }
                let detail = action == .overclock
                    ? (blocked ? "\(m.readyAt - m.asOf)s" : "3× · 10s")
                    : "\(m.price(action)) cycles"
                Button { Task { await game.submit(action) } } label: {
                    HStack { Text(label); Spacer(); Text(detail).monospacedDigit() }.padding(8)
                }
                .buttonStyle(.bordered)
                .disabled(!game.canBuy || blocked || m.cycles < m.price(action))
            }
        }
    }
}

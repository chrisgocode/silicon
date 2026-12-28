#if os(iOS)
import SwiftUI

/// Draws the busiest picture for ten minutes and shows how the phone kept up. Only test builds offer it. It touches no save and sends nothing.
// @spec CLI-PIC-042, CLI-PIC-043, CLI-PIC-045, CLI-PIC-046, CLI-PIC-047, CLI-PIC-048
struct MeasurePage: View {
    let build: Int
    @Binding var measuring: Measuring?
    @State private var live = LiveMachine()
    @State private var frames = Frames()
    @State private var touched: Date?
    @SwiftUI.Environment(\.scenePhase) private var phase
    private var state: PhoneState { .shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let m = measuring {
                    switch m.phase {
                    case .tapping(let left):
                        busiest
                        Text("Tap the button until the count is done. Then leave the phone alone.").font(.subheadline)
                        Button("Tap, \(left) left") { frames.pending = touched ?? .now; touched = nil }
                            .buttonStyle(Slab(layer: .metal, enabled: true)).font(.headline).accessibilityIdentifier("measure.tap")
                            .simultaneousGesture(DragGesture(minimumDistance: 0).onEnded { touched = $0.time })
                    case .watching:
                        busiest
                        Text("\(span(Int(m.remaining.rounded(.up)))) left").font(.figure(.title2))
                        Text("Keep this page open. The screen stays on.").font(.subheadline).foregroundStyle(Color.faint)
                    case .done(let r):
                        VStack(alignment: .leading, spacing: 8) { ForEach(r.lines, id: \.self) { Text($0) } }.textSelection(.enabled).accessibilityElement(children: .combine).accessibilityIdentifier("measure.result")
                        start("Measure again")
                    case .left: Text("Measurement interrupted. Start a new run.").accessibilityIdentifier("measure.interrupted"); start("Restart")
                    }
                } else { start("Start") }
            }
            .padding(20).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .onWafer().foregroundStyle(Color.ink).navigationTitle("Measure the picture").navigationBarTitleDisplayMode(.inline)
        .onChange(of: phase) { if phase == .background { end() } }
        .onChange(of: [state.heat.rawValue, state.lowPower ? 1 : 0]) { notice() }
        .onChange(of: measuring?.keepsScreenOn ?? false) { _, on in UIApplication.shared.isIdleTimerDisabled = on; if !on { frames.stop() } }
        .onDisappear { end() }
    }
    private var busiest: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in MachineView(live: live, picture: .busiest, width: g.size.width, drawn: true, motion: state.motion(reduceMotion: false)) }.aspectRatio(Picture.width / Picture.height, contentMode: .fit).padding(.horizontal, -20)
            Marks(live: live, marks: Picture.busiest.marks, drawn: true)
        }
    }
    // @spec CLI-PIC-060
    private func start(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The largest machine is drawn for ten minutes, after 20 taps. For a fair result, unplug the phone, turn Low Power Mode off and let it cool down first.").font(.subheadline)
            Button(title) { begin() }.buttonStyle(Slab(layer: .metal, enabled: true)).font(.headline).accessibilityIdentifier(title == "Restart" ? "measure.restart" : "measure.start")
        }
    }
    private var battery: Double? { let level = UIDevice.current.batteryLevel; return level < 0 ? nil : Double(level) }
    private func begin() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        live.hold(.busiest); measuring = Measuring(model: Self.model, build: build, lowPower: state.lowPower, heat: state.heat, battery: battery)
        frames.start { shown, tap in
            if let tap { measuring?.answered(after: tap) }
            measuring?.frame(at: shown)
            if case .watching = measuring?.phase { notice() }
        }
    }
    private func notice() { measuring?.notice(heat: state.heat, lowPower: state.lowPower, battery: battery); frames.slow(state.lowPower) }
    private func end() { frames.stop(); measuring?.leave(); UIApplication.shared.isIdleTimerDisabled = false; UIDevice.current.isBatteryMonitoringEnabled = false }
    /// Such as iPhone18,1.
    private static var model: String {
        var info = utsname(); uname(&info)
        return withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
/// Tells when frames appear, and how long the last tap waited for the first one after it.
@MainActor private final class Frames: NSObject {
    var pending: Date?
    private var link: CADisplayLink?, told: (Double, Double?) -> Void = { _, _ in }
    func start(_ told: @escaping (Double, Double?) -> Void) {
        stop(); self.told = told
        let link = CADisplayLink(target: self, selector: #selector(tick)); link.add(to: .main, forMode: .common); self.link = link
        slow(ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
    func slow(_ slow: Bool) { let rate: Float = slow ? 30 : 60; link?.preferredFrameRateRange = CAFrameRateRange(minimum: rate, maximum: rate, preferred: rate) }
    func stop() { link?.invalidate(); link = nil; pending = nil }
    @objc private func tick(_ link: CADisplayLink) {
        let tap = pending.map { max(0, Date.now.timeIntervalSince($0) + link.targetTimestamp - CACurrentMediaTime()) }; pending = nil
        told(link.timestamp, tap)
    }
}
#endif

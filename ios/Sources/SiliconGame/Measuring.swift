/// Where the app was installed from.
public enum Origin: Sendable, CaseIterable { case appStore, testFlight, xcode, unknown
    // @spec CLI-PIC-044
    var isTest: Bool { self == .testFlight || self == .xcode }
}
/// The measurement of the busiest picture: 20 taps, then ten minutes. It is a value beside the game and touches neither the save nor the network.
// @spec CLI-PIC-048
public struct Measuring: Sendable, Equatable {
    public static let taps = 20, seconds = 600.0
    public enum Phase: Sendable, Equatable { case tapping(left: Int), watching, done(Result), left }
    public struct Result: Sendable, Equatable {
        /// `late` is the share of frames that came late. `answered` is the time in which 95 of 100 taps were answered.
        public var late: Double, startHeat: Heat, highestHeat: Heat, battery: Double?, answered: Double, model: String, build: Int, lowPower: Bool
        // @spec CLI-PIC-046
        public var lines: [String] {
            ["\(model), build \(build)", "\((late * 1000).rounded() / 10)% of the frames came late", "95 of 100 taps were answered within \(Int((answered * 1000).rounded())) ms", "Heat: \(startHeat) at the start, \(highestHeat) at its highest",
             battery.map { "\(Int(($0 * 100).rounded()))% of the battery used" } ?? "This device does not say how much battery it used", "Low Power Mode was \(lowPower ? "on" : "off")"]
        }
    }
    public private(set) var phase = Phase.tapping(left: taps)
    private let model: String, build: Int, startHeat: Heat, startBattery: Double?
    private var highestHeat: Heat, battery: Double?, everLowPower: Bool, lowPower: Bool
    private var times: [Double] = [], first: Double?, last = 0.0, due = 0, missed = 0

    /// `battery` goes from 0 to 1 and is missing if the phone does not say.
    public init(model: String, build: Int, lowPower: Bool, heat: Heat, battery: Double?) {
        self.model = model; self.build = build; startHeat = heat; highestHeat = heat; startBattery = battery; self.battery = battery; everLowPower = lowPower; self.lowPower = lowPower
    }
    // @spec CLI-PIC-045
    public var keepsScreenOn: Bool { switch phase { case .tapping, .watching: true; case .done, .left: false } }
    /// Seconds still to watch.
    public var remaining: Double { Self.seconds - (first.map { last - $0 } ?? 0) }
    // @spec CLI-PIC-043
    public mutating func answered(after seconds: Double) {
        guard case .tapping(let left) = phase else { return }
        times.append(seconds); phase = left > 1 ? .tapping(left: left - 1) : .watching
    }
    /// A frame has appeared. A pause counts as all the frames that should have appeared in it.
    // @spec CLI-PIC-042, CLI-PIC-046
    public mutating func frame(at time: Double) {
        guard phase == .watching else { return }
        guard let first else { first = time; last = time; return }
        let frames = max(1, Int(((time - last) * (lowPower ? 30 : 60)).rounded())); due += frames; missed += frames - 1; last = time
        guard time - first >= Self.seconds else { return }
        let used = startBattery.flatMap { start in battery.map { max(0, start - $0) } }, answered = times.sorted()[Int((Double(times.count) * 0.95).rounded(.up)) - 1]
        phase = .done(Result(late: Double(missed) / Double(due), startHeat: startHeat, highestHeat: highestHeat, battery: used, answered: answered, model: model, build: build, lowPower: everLowPower))
    }
    public mutating func notice(heat: Heat, lowPower: Bool, battery: Double?) {
        guard keepsScreenOn else { return }
        highestHeat = max(highestHeat, heat); self.lowPower = lowPower; everLowPower = everLowPower || lowPower; self.battery = battery ?? self.battery
    }
    // @spec CLI-PIC-047
    public mutating func leave() { if keepsScreenOn { phase = .left } }
}

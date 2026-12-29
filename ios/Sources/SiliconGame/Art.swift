import Foundation

/// The symbol of everything the machine can have. Two entries that stand on one page never share a symbol, except designs, which show what they raise.
// @spec CLI-LAY-023
enum Art {
    private static let own = [
        "core": "chip", "memory": "ram", "supply": "plug", "clock": "clock", "branch": "fork", "vector": "twin", "balancing": "scale", "bandwidth": "fast", "prefetch": "fetch", "cache": "stack", "correction": "shield",
        "regulator": "gear", "cooler": "fan", "capacitor": "plates", "voltage": "pulse", "standby": "moon", "hotswap": "loop",
        "parallelism": "lanes", "lithography": "mask", "lowPower": "leaf", "pipelining": "pipe", "cooling": "snow", "distributed": "nodes"
    ]
    private static let raised = [
        "core": "chip", "memory": "ram", "supply": "plug", "production": "up", "operations": "wave", "cycles": "coin", "away": "moon", "awaySeconds": "moon", "overclock": "bolt", "overclockSeconds": "bolt", "overclockLength": "bolt",
        "partPrices": "hammer", "researchTime": "flask", "levels": "plus"
    ]
    /// An entry that this app has never heard of shows what it raises.
    static func symbol(_ id: String, raises: String = "") -> String { own[id] ?? raised[raises] ?? "grid" }
}

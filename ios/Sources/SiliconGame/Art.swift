import Foundation

/// The symbol of everything the machine can have. Two entries that stand on one page never share a symbol, except designs, which show what they raise.
// @spec CLI-LAY-023
enum Art {
    private static let own = [
        "core": "chip", "memory": "ram", "supply": "plug", "link": "link", "clock": "clock", "branch": "fork", "vector": "twin", "balancing": "scale", "bandwidth": "fast", "prefetch": "fetch", "cache": "stack", "correction": "shield",
        "regulator": "gear", "cooler": "fan", "capacitor": "plates", "voltage": "pulse", "standby": "moon", "hotswap": "loop",
        "fiber": "wave", "hypervisor": "grid", "routing": "lanes", "edgeCache": "save", "smartGrid": "nodes", "decoding": "tune", "learningRate": "up", "neurons": "neuron", "deepLearning": "layers", "context": "page", "fusionPower": "sun", "robots": "arm", "lasers": "laser", "planetaryClock": "globe",
        "vacuumChips": "bulb", "moonGlass": "crystal", "phasedArrays": "dish", "sunTracking": "target", "starlight": "star", "wasteHeat": "fire", "lightSails": "sail",
        "parallelism": "lanes", "lithography": "mask", "lowPower": "leaf", "pipelining": "pipe", "cooling": "snow", "distributed": "nodes", "networkTheory": "link", "quantumAlgorithms": "crystal",
        "learningTheory": "book", "reasoningTheory": "bulb", "robotics": "bot", "geoengineering": "peak",
        "orbitalMechanics": "orbit", "solarPhysics": "sun", "starEngineering": "star", "relativity": "clock",
        "starLanes": "comet", "frozenTime": "snow", "bentLight": "bend", "worldHeat": "planet", "finerGrain": "grain", "ripples": "ripple", "worldSeeds": "seed", "mirrors": "mirror",
        "galacticHistory": "spiral", "timeStudies": "hourglass", "worldBuilding": "globe", "firstCauses": "fork"
    ]
    private static let raised = [
        "core": "chip", "memory": "ram", "supply": "plug", "link": "link", "production": "up", "operations": "wave", "cycles": "coin", "away": "moon", "awaySeconds": "moon", "overclock": "bolt", "overclockSeconds": "bolt", "overclockLength": "bolt",
        "partPrices": "hammer", "researchTime": "flask", "levels": "plus"
    ]
    // @spec CLI-LAY-023, CLI-JOB-007, CLI-TREE-022
    private static let hub: [HubSystem: String] = [.jobs: "stack", .challenge: "star", .breakthroughs: "crystal", .automation: "loop", .companions: "mates", .outposts: "orbit", .universes: "universe", .daily: "calendar", .season: "season"]
    private static let learned = [
        "dense": "chip", "wide": "grid", "planes": "ram", "masks": "up", "twin": "twin", "scaling": "wave", "longBurst": "clock", "hotBurst": "fire", "nightMode": "moon", "recovery": "battery", "deepSleep": "night", "redline": "bolt",
        "labs": "flask", "notes": "book", "refinement": "lab", "secondLab": "tune", "quick": "fast", "thorough": "crystal", "orders": "bot", "autoclock": "loop", "tuning": "link", "rhythm": "gear", "autopilot": "target", "teamwork": "star",
        "lanes": "lanes", "secondJob": "stack", "reputation": "shield", "autoJobs": "autojob", "bundles": "bundle", "priority": "pulse",
        "rewriting": "page", "foresight": "dish", "manyEyes": "eye", "longPatience": "hourglass", "oneThought": "bulb", "everyThought": "neuron",
        "fullCrates": "skillCrates", "headStart": "plus", "tallStacks": "layers", "openingParty": "skillPopper", "roundNumbers": "skillTwice", "perfectChip": "skillWafer", "slowBurn": "skillCandle", "brightSparks": "skillEmbers", "tripleTime": "skillFlames",
        "firstHour": "skillHour", "coldAir": "fan", "freeEnergy": "plug", "greatAnswers": "skillPeak", "newPhysics": "bend", "twoSteps": "skillStairs", "busyMinds": "nodes", "thirdLab": "skillFlasks", "deepThought": "spiral",
        "warmWelcome": "skillDoor", "smartSpending": "skillCoin", "perpetualMotion": "skillEight", "shoppingList": "check", "quickErrands": "fetch", "selfMade": "arm", "stampCard": "skillStamps", "thirdJob": "skillCases", "handPicked": "skillHand",
        "regulars": "chart", "expressJobs": "pilot", "everywhere": "globe", "earlyDawn": "skillSunrise", "youngWorlds": "seed", "threeWorlds": "skillWorlds", "fullSky": "skillJar", "thirdLaw": "skillPoints", "allWorlds": "universe",
        "goodCompany": "mates", "sharedLunch": "skillSandwich", "duet": "note", "bothWays": "fork", "quickLearners": "skillCap", "family": "skillHomeheart", "yourPick": "talk", "oldFriends": "skillPhoto", "bestFriends": "skillHeart",
        "betterRockets": "skillRocket", "tailwind": "sail", "sunnySide": "sun", "carePackages": "skillParcel", "homeTeam": "skillTent", "growthRings": "ripple", "starCharts": "skillTelescope", "freeTrade": "scale", "newHome": "planet"
    ]
    private static let work = ["weather": "leaf", "traffic": "lanes", "search": "target", "proteins": "nodes", "crash": "shield", "speech": "wave", "primes": "grid", "galaxies": "star", "medicine": "flask", "photonic": "link", "stacked": "grid", "errorFree": "shield",
        "translation": "talk", "robotWalk": "bot", "climate": "snow", "harmony": "note", "joinedMinds": "mates", "starMap": "chart", "asteroids": "comet", "exoplanets": "planet", "lightBridges": "laser",
        "hotStart": "fire", "coldRooms": "snow", "goodGuess": "target", "wildIdeas": "bulb", "massProduction": "hammer", "fullSpeed": "fast", "inTime": "clock", "encore": "coin",
        "starNames": "spiral", "oldLight": "dish", "smallWorlds": "globe", "perfectCopies": "twin"]
    static func system(_ s: HubSystem) -> String { hub[s]! }
    static func skill(_ id: String) -> String { learned[id] ?? "grid" }
    private static let perks = ["perkOperations": "wave", "perkCycles": "coin", "perkParts": "layers", "perkOverclock": "bolt", "perkAway": "moon", "perkResearch": "flask", "perkJobs": "stack", "perkCompanions": "mates", "perkOutposts": "orbit", "perkUniverses": "universe"]
    private static let asked = ["parts": "chip", "overclocks": "bolt", "projects": "flask", "steps": "chart", "spend": "coin", "tasks": "stack", "upgrades": "up", "operations": "wave", "companions": "mates", "climbs": "orbit"]
    // @spec CLI-DAILY-004, CLI-DAILY-017
    static func goal(_ kind: String) -> String { asked[kind] ?? "target" }
    /// Nil for a perk that this app has never heard of.
    // @spec CLI-PERK-012
    static func perk(_ id: String) -> String? { perks[id] }
    /// The face of a companion, on the pages and as a small figure in the scene, and the outline of one who is still to come. One that this app does not know has the symbol of all of them.
    // @spec CLI-MATE-015
    static func face(_ companion: Item, small: Bool = false, line: Bool = false) -> String {
        let id = companion.rawValue
        return Words.lines[id] == nil ? "mates" : "mate" + id.prefix(1).uppercased() + id.dropFirst() + (line ? "Line" : small ? "Small" : "")
    }
    /// A place for an outpost, on the map and small in a row.
    // @spec CLI-POST-001, CLI-JOB-024
    static func place(_ p: Item, small: Bool = false) -> String { OutpostSpot.all.contains { $0.item == p } ? "place" + p.rawValue.prefix(1).uppercased() + p.rawValue.dropFirst() + (small ? "Small" : "") : "orbit" }
    /// One of the six laws of universes.
    // @spec CLI-UNI-001
    static func law(_ l: Item) -> String { Words.worlds[l.rawValue] == nil ? "universe" : l.rawValue }
    /// A job, a Breakthrough or the result of a pair.
    static func work(_ id: String) -> String { work[id] ?? "grid" }
    /// An entry that this app has never heard of shows what it raises.
    static func symbol(_ id: String, raises: String = "") -> String { own[id] ?? raised[raises] ?? "grid" }
}

import Foundation

extension Words {
    /// What only a skill of rule 10 raises: a few words for the screen and a whole sentence. Missing for every other word.
    // @spec CLI-TREE-043
    static func skill(_ raises: String, _ n: Int) -> (brief: String, about: String)? {
        let more = percent(n), times = "×\(factor(n + 10_000))", two = n == 10_000, hours = span(n)
        return switch raises {
        case "boosted": (n < 10_000 ? "Overclock +\(more)" : "Overclock \(times)", "Everything makes \(n < 10_000 ? more + " more" : factor(n + 10_000) + " times as much") while Overclock runs")
        case "freeParts": two ? ("Buy a part, get one free", "Each part you buy brings another one free") : ("+\(more) parts, free", "The parts you buy bring \(more) more of them free")
        case "freeLevels": ("Upgrades: +\(n) free \(n == 1 ? "level" : "levels")", "Every upgrade gets \(n == 1 ? "one free level" : "\(n) free levels")")
        case "partyPay": ("A doubled part pays \(hours) of Cycles", "Each time a part doubles, it pays the Cycles of \(hours)")
        case "firstHour": ("First hour away +\(more)", "The first hour away pays \(more) more")
        case "burn": ("Overclock heats up: +\(percent(3 * n))", "Overclock gets \(more) stronger after 10, 20 and 30 minutes without a break")
        case "overclockWork": ("Overclock ×\(n + 2) for jobs and universes", "Overclock counts \(n + 2) times for jobs, Grand Challenges and universes")
        case "projectLevels": ("Every project: +\(n) levels", "Every project that has a last level gets \(n) more")
        case "orderNow": ("Buy for me, with one key", "A key on the machine buys everything for you at once")
        case "smartOrders": ("Orders bring \(more) more parts", "The parts that automatic orders buy bring \(more) more of them free")
        case "welcome": ("Starts when you return", "Overclock starts by itself when you return")
        case "stampPay": ("Every \(ordinal(n)) job pays double", "Every \(ordinal(n)) job pays double")
        case "chosenPay": ("Jobs you pick pay \(times)", "Jobs that you choose yourself pay \(factor(n + 10_000)) times as much")
        case "alsoTrains": ("Jobs train one more companion", "Each job also trains the companion who is furthest behind")
        case "ownTasks": ("Chorus: \(n + 1) jobs at once", "Chorus does \(n + 1) jobs at once")
        case "lessonStep": ("Companions learn faster", "Companions need fewer lessons for every level, and level up now")
        case "lessons": ("Jobs teach +\(more)", "Jobs teach \(more) more")
        case "anyFace": ("You pick who goes", "You can send any companion on any job")
        case "bothResults": ("Pairs: the other half too, \(more)", "Each pair also gives \(more) of the result that you did not choose")
        case "headStart": ("Outposts climb \(n == 1 ? "a stage" : "\(n) stages") now", "Every outpost climbs \(n == 1 ? "one stage" : "\(n) stages") at once, also one that you open later")
        case "climbSpeed": ("Outposts climb +\(more) faster", "Outposts climb \(more) faster")
        case "outpostWork": ("Overclock ×\(n + 2) for outposts", "Outposts climb \(n + 2) times as fast while Overclock runs")
        case "homeLeaders": ("All at home lead too, \(more)", "Every companion without an outpost gives \(more) of what it would give as a leader")
        case "climbPay": ("Each climb pays \(hours) of Cycles", "Each stage that an outpost climbs pays the Cycles of \(hours)")
        case "dawn": ("Universes start \(more) done", "Every universe starts with \(more) of its work done")
        case "youngLaws": ("Growing universes give their laws", "A universe that still grows already gives its two laws")
        case "worldPlaces": ("+\(n) universe at once", "\(n == 1 ? "One more universe grows" : "\(n) more universes grow") at the same time")
        case "weakLaw": ("Universes lift your weakest law", "Every complete universe also raises your weakest law")
        case "laws": ("All laws +\(more)", "All six laws give \(more) more")
        default: nil
        }
    }
    /// Those that do something at a certain moment. The numbers of a quote say nothing about them, so their words always stand.
    static let events: Set<String> = ["freeParts", "partyPay", "firstHour", "burn", "overclockWork", "projectLevels", "orderNow", "smartOrders", "welcome", "stampPay", "chosenPay", "alsoTrains", "ownTasks", "lessonStep", "lessons", "anyFace", "headStart", "climbSpeed", "outpostWork", "climbPay", "dawn", "worldPlaces", "weakLaw", "boosted"]
    static func ordinal(_ n: Int) -> String { [2: "second", 3: "third", 4: "fourth", 5: "fifth", 6: "sixth", 7: "seventh", 8: "eighth", 9: "ninth", 10: "tenth"][n] ?? "\(n)th" }
    /// What a crown multiplies, and the product of all its levels.
    // @spec CLI-TREE-047
    static func multiplied(_ raises: String) -> String {
        ["production": "production", "operations": "Operations", "cycles": "Cycles", "away": "while away", "taskPay": "job pay", "companions": "companions", "laws": "laws"][raises] ?? "Overclock"
    }
    static func power(_ bonus: Int, _ levels: Int) -> String {
        let n = min(pow(1 + Double(bonus) / 10_000, Double(levels)), .greatestFiniteMagnitude)
        return n < 10 ? factor(Int((n * 100).rounded()) * 100) : n < 1000 ? factor(Int((n * 10).rounded()) * 1000) : Amount(String(format: "%.0f", n)).short
    }
}

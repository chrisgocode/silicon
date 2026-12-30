import Foundation

// What companions are called and say. The catalog gives their names and the engine every number.
extension Words {
    /// What a companion does, and its number from the points that the engine gives, with everything that raises them.
    // @spec CLI-MATE-003
    static func companion(_ e: SkillsCatalog.Effect) -> (about: String, value: (Int) -> String) {
        let times = { (points: Int) in "×" + factor(tidy(points) + 10_000) }, part = { (points: Int) in percent(tidy(points)) }
        return switch (e.raises, e.grows?.with) {
        case ("production", nil): ("Everything runs faster", times)
        case ("production", "coolers"?): ("Every cooler adds speed", times)
        case ("production", "newDesigns"?): ("Every new design adds speed", times)
        case ("production", "newSteps"?): ("Every new step adds speed", times)
        case ("cycles", "running"?): ("Running research adds Cycles", times)
        case ("overclockLabs", _): ("Overclock speeds up the labs", part)
        case ("ownTask", _): ("Runs one extra job. It pays more", times)
        case ("refunds", _): ("Upgrades give Cycles back", part)
        case ("taskPay", _): ("Every job pays again", part)
        default: (Brief.about(e.raises, e.bonus, e.grows), times)
        }
    }
    /// The first words, a second line from level 5 on, and a third once its pair has a result. Void has no partner and says its third from level 9 on.
    // @spec CLI-MATE-010
    static func says(_ companion: String, level: Int, paired: Bool) -> String {
        guard let own = lines[companion] else { return "" }
        return own[paired || companion == "void" && level >= 9 ? 2 : level >= 5 ? 1 : 0]
    }
    static let lines = [
        "dynamo": ["That was a trillion. Next.", "Counted twice. Still enormous.", "Atlas holds. I push."],
        "frost": ["Cool. Quiet. Good.", "Everything melts. Not today.", "Pulse runs hot. I am ready."],
        "pulse": ["Now. Now. And rest.", "Ready. Steady. Already done.", "Frost says slow down. No."],
        "hunch": ["Seven in ten says it works.", "Wrong twice. Getting warmer.", "Quirk had the idea. I had the odds."],
        "chorus": ["We agree. Some of us twice.", "We took a vote. It was a tie. We like ties.", "Echo said it first. We all said it next."],
        "quirk": ["Turned the plan upside down. Better.", "This circuit looks like a giraffe. It works.", "Hunch gives it nine in ten."],
        "atlas": ["It will hold. It was measured.", "Half the screws. Same bridge.", "Dynamo made it loud. I made it last."],
        "echo": ["It is still here. Still here.", "The first transistor says hello. Hello.", "Chorus sings it. I keep it. Keep it."],
        "void": ["Nothing is missing. It is over here.", "There is plenty of room in zero.", "Every step leaves a little more room."]
    ]
}

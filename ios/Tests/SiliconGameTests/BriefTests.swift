import Foundation
import Testing
@testable import SiliconGame

/// What stands on the screen is short. The full sentences for VoiceOver are tested where they are made.
@Suite struct ShortWords {
    private let nbsp = "\u{A0}"
    // @spec CLI-UI-013, CLI-UI-077
    @Test func aGoalIsANameAndANumber() {
        var p = Progress(stage: "server", threshold: Amount("90" + String(repeating: "0", count: 36)), share: 0.12, text: "")
        #expect(Brief.goal(p) == "Server · 90\(nbsp)Ud")
        p.step = 2
        #expect(Brief.goal(p) == "Server II · 90\(nbsp)Ud")
        #expect(Brief.goal(Progress(stage: "register", threshold: Amount("10000"), share: 0, text: "")) == "Register · 10,000")
    }
    // @spec CLI-UI-063, CLI-UI-066, CLI-LAY-022
    @Test func anEffectFitsOnATile() {
        #expect(Brief.about("core", 20_000) == "Cores ×3" && Brief.about("operations", 500) == "+5% Ops/s" && Brief.about("partPrices", 1000) == "−10% part prices")
        #expect(Brief.about("awaySeconds", 1800) == "+30 min away" && Brief.about("labs", 1) == "+1 Lab slot" && Brief.about("orders", 3600) == "Buys every 1 hr while away")
        let c = skills
        var all: [String] = c.designs.map { Brief.about($0.raises, $0.bonus, $0.grows) }
        all += c.upgrades.map { Brief.about($0.raises, $0.bonus) }
        all += c.research.map { Brief.about($0.raises, $0.bonusBps) }
        for skill in c.tree.flatMap(\.places).joined() { all.append(skill.effects.map { Brief.about($0.raises, $0.bonus, $0.grows) }.joined(separator: ", ")) }
        for text in all { #expect(text.count <= 48 && text != "Improves the machine", "\(text)") }
    }
    // @spec CLI-UI-062
    @Test func aChangeNamesBothValues() {
        #expect(Brief.effect(.strength(before: 30_000, after: 32_400)) == "Overclock ×3 to ×3.24")
        #expect(Brief.effect(.researchTime(before: 900_000, after: 855_000)) == "Lab time 90% to 85.5%")
        #expect(Brief.effect(.awayRate(before: Amount("3000"), after: Amount("4000"))) == "Away 3\(nbsp)K/s to 4\(nbsp)K/s")
        #expect(Brief.away(AwayLine(rate: Amount("3000"), seconds: 7200, text: "")) == "Away 3\(nbsp)K/s · max \(span(7200))")
    }
    // @spec CLI-SET-006, CLI-SET-009
    @Test func whatIsLostIsSaidBeforeAnythingIsErased() {
        #expect(Brief.erase(cloud: false, unsent: 0).contains("gone for good") && Brief.erase(cloud: false, unsent: 3).contains("gone for good"))
        #expect(Brief.erase(cloud: true, unsent: 0) == "Your cloud save stays." && Brief.erase(cloud: true, unsent: 2) == "Your cloud save stays. 2 unsent decisions are lost.")
        #expect(Brief.signOut(unsent: 0) == "Your progress stays on this device." && Brief.signOut(unsent: 1).contains("1 unsent decision goes to the cloud"))
        #expect(!Brief.delete(unsent: 0).contains("ranking") && Brief.delete(unsent: 2).contains("2 unsent decisions"))
        #expect(Brief.leave(unsent: 0) == nil && Brief.leave(unsent: 1) == "1 unsent decision stays on this device.")
    }
    // @spec CLI-UI-026
    @Test func thePlanSaysWhatStartsNext() {
        let r = Research(name: "Pipelining", level: 3, price: Amount("10"), running: nil, bonus: "", available: true, repeating: nil, feature: "pipelining")
        #expect(Brief.plan(PlanPanel(order: [], ceiling: nil, several: true, text: "", next: nil, missing: []), [r]) == "Auto research · Off")
        #expect(Brief.plan(PlanPanel(order: ["pipelining"], ceiling: nil, several: true, text: "", next: "pipelining", missing: []), [r]) == "Next · Pipelining 4")
        #expect(Brief.plan(PlanPanel(order: ["pipelining"], ceiling: nil, several: true, text: "", next: nil, missing: []), [r]).contains("price limit"))
    }
    // @spec CLI-UI-088, CLI-UI-091, CLI-UI-093, CLI-UI-096
    @Test func aSkillSaysWhatItLocks() {
        var row = SkillRow(item: Item("twin"), name: "Twin", about: "", cost: 4, standing: .available, status: "", changes: [], forfeited: [Item("scaling")], spoken: "")
        #expect(Brief.state(row) { $0.rawValue } == "Instead of scaling")
        row.standing = .notChosen
        #expect(Brief.state(row) { $0.rawValue } == "Locked by scaling")
        row.swap = Swap(replaces: Item("scaling"), name: "Scaling", skills: [], cost: 0, ready: true, next: nil)
        #expect(Brief.state(row) { $0.rawValue } == "Replaces Scaling")
        row.swap = Swap(replaces: Item("scaling"), name: "Scaling", skills: [], cost: 0, ready: false, next: "Server")
        #expect(Brief.state(row) { $0.rawValue } == "Next swap at Server")
        row.standing = .missing(insights: 2)
        #expect(Brief.state(row) { $0.rawValue } == "Needs 2 Insights more")
        row.standing = .learned
        #expect(Brief.state(row) { $0.rawValue } == nil)
    }
}

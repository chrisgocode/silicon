import XCTest

// The scenarios begin with a machine on the newest rules, tree.1. `hub.mates` stands at the second step of General Intelligence with Dynamo and Frost and has Pulse to meet, `hub.at.<stage>` has met everybody. `hub.jobs` has reached Edge Network and has two job slots and no job, `hub.closed` stands one step after
// Data Center, `hub.choice` can choose its first Breakthrough, `hub.stage` reaches Compute Grid at once, and `hub.skills` has every branch open with 200 Insights and nothing learned.
// `hub.outposts` stands in Lunar Grid with an outpost in Orbit and the Moon still to open, `hub.leaders` in Dyson Swarm with two outposts and a free change.
// `hub.universes` can start its first universe, `hub.worlds` has six complete lines and two universes under way, `hub.star` has to choose a law for its first full star, and `hub.ending` reaches the last step at once.
// These tests hold on every supported phone. Run them on one with 375 by 667 points as well as on the usual one.

@MainActor private extension XCTestCase {
    static let systems = ["jobs", "challenge", "breakthroughs", "automation", "companions", "outposts", "universes"]
    /// The part of the screen between the counters and the tabs.
    func room(_ app: XCUIApplication) -> CGRect {
        let top = app.element("cycles").frame.maxY, bottom = app.buttons["tab.hub"].frame.minY
        return CGRect(x: 0, y: top, width: app.frame.width, height: bottom - top)
    }
    /// The whole element can be seen without scrolling, and nothing cuts its text.
    func assertWhole(_ id: String, in app: XCUIApplication, line: UInt = #line) {
        app.show(id, line: line); let f = app.element(id).frame
        XCTAssertTrue(room(app).insetBy(dx: 0, dy: -1).contains(f), "\(id) \(f) is not whole in \(room(app))", line: line)
        XCTAssertTrue(app.element(id).isHittable, "\(id) is covered", line: line)
    }
}

@MainActor final class HubJourneyTests: XCTestCase {
    // @spec CLI-HUB-001, CLI-HUB-002, CLI-HUB-010, CLI-HUB-012, CLI-RANK-001
    func testTheTilesFitAndTheTabAlwaysOpensThem() {
        let app = scenario("hub.jobs"); app.go("tab.hub")
        assertWhole("hub.goal", in: app)
        for s in Self.systems { assertWhole("hub.tile.\(s)", in: app) }
        let f = Self.systems.map { app.element("hub.tile.\($0)").frame }
        XCTAssertEqual(f[0].minY, f[1].minY, accuracy: 1); XCTAssertEqual(f[2].minY, f[3].minY, accuracy: 1); XCTAssertLessThan(f[0].maxY, f[2].minY)
        XCTAssertEqual(f[0].minX, f[2].minX, accuracy: 1); XCTAssertLessThan(f[0].maxX, f[1].minX); XCTAssertEqual(f[0].width, f[1].width, accuracy: 1)
        XCTAssertLessThan(f[2].maxY, f[4].minY); XCTAssertEqual(f[4].minX, f[0].minX, accuracy: 1); XCTAssertEqual(f[4].minY, f[5].minY, accuracy: 1); XCTAssertEqual(f[5].maxX, f[1].maxX, accuracy: 1)
        XCTAssertLessThan(f[4].maxY, f[6].minY); XCTAssertEqual(f[6].minX, f[0].minX, accuracy: 1); XCTAssertEqual(f[6].maxX, f[0].maxX, accuracy: 1)
        assertWhole("hub.ranking", in: app); let key = app.element("hub.ranking").frame
        XCTAssertEqual(key.minY, f[6].minY, accuracy: 1); XCTAssertEqual(key.height, f[6].height, accuracy: 1); XCTAssertEqual(key.maxX, f[1].maxX, accuracy: 1, "the ranking shares the last row")
        for s in Self.systems {
            app.go("hub.tile.\(s)"); app.show("hub.page.\(s)"); app.absent("hub.goal")
            app.go("hub.back"); app.show("hub.goal")
        }
        app.go("hub.tile.jobs", "tab.lab", "tab.hub"); app.show("hub.goal"); app.absent("hub.page.jobs")
    }
    // @spec CLI-HUB-010, CLI-HUB-003
    func testAClosedSystemSaysOnItsPageWhatOpensIt() {
        let app = scenario("hub.closed"); app.go("tab.hub")
        for (s, opens) in [("jobs", "Edge Network"), ("challenge", "Quantum Computer"), ("breakthroughs", "Challenge"), ("companions", "Artificial Intelligence"), ("outposts", "Orbital Computer"), ("universes", "Galactic Intelligence")] {
            app.says("hub.tile.\(s)", opens); app.go("hub.tile.\(s)"); app.says("hub.closed", opens); app.go("hub.back")
        }
    }
    // @spec CLI-UI-134
    func testAStageSaysThatPricesStayTheSame() {
        let app = scenario("hub.stage"); app.go("card"); app.show("card.details")
        for words in ["Compute Grid", "Prices stay the same"] { XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.waitForExistence(timeout: 3), words) }
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'grew together'")).firstMatch.exists)
    }
    // @spec CLI-HUB-011
    func testTheGoalLeadsToTheListOfStages() {
        let app = scenario("hub.closed"); app.go("tab.hub"); app.says("hub.goal", "Data Center step 2", "Networking")
        app.go("hub.goal"); app.show("page", "goal")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Edge Network'")).firstMatch.exists)
    }
    // @spec CLI-HUB-009, CLI-HUB-008
    func testAJobChangesNoTilesPlace() {
        let app = scenario("hub.jobs"); app.go("tab.hub"); app.says("hub.tile.jobs", "ready")
        let before = Self.systems.map { app.element("hub.tile.\($0)").frame }
        app.go("hub.tile.jobs", "job.start.weather"); app.show("job.running.weather"); app.go("hub.back")
        XCTAssertEqual(Self.systems.map { app.element("hub.tile.\($0)").frame }, before)
    }
    // @spec CLI-JOB-018, CLI-JOB-004
    func testADoubleTapStartsOneJob() {
        let app = scenario("hub.jobs"); app.go("tab.hub", "hub.tile.jobs")
        let running = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'job.running.'")), starts = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'job.start.'"))
        let places = starts.allElementsBoundByIndex.map(\.frame); XCTAssertEqual(places.count, 3)
        for p in places { XCTAssertLessThan(p.height, 52, "the word on the key stays on one line") }
        app.element("job.start.weather").doubleTap(); app.show("job.running.weather")
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.7)); XCTAssertEqual(running.count, 1)
        XCTAssertEqual(starts.allElementsBoundByIndex.map(\.frame), places, "offers keep their places")
        starts.firstMatch.tap(); XCTAssertTrue(running.element(boundBy: 1).waitForExistence(timeout: 3))
        for i in 0..<3 { XCTAssertFalse(starts.element(boundBy: i).isEnabled) }
    }
    // @spec CLI-JOB-013
    func testABreakthroughAsksOnce() {
        let app = scenario("hub.choice"); app.go("tab.hub"); app.says("hub.tile.breakthroughs", "ready"); app.go("hub.tile.breakthroughs", "breakthrough.choose.photonic")
        app.says("breakthrough.question", "stays for good"); app.go("breakthrough.cancel"); app.absent("breakthrough.question"); app.show("breakthrough.choose.photonic")
        app.go("breakthrough.choose.photonic", "breakthrough.confirm"); app.show("breakthrough.chosen.photonic"); app.absent("breakthrough.choose.stacked")
    }
    // @spec CLI-AUTO-001, CLI-AUTO-005, CLI-AUTO-011
    func testALearnedSkillLeadsToItsSetting() {
        let app = scenario("hub.skills"); app.go("tab.hub", "hub.tile.automation"); app.says("hub.closed", "by itself"); app.absent("automation.idle")
        app.go("automation.skill.orders"); XCTAssertTrue(app.element("skill.orders").isSelected)
        app.absent("orders.edit"); app.go("learn.orders", "skill.settings"); app.show("hub.page.automation", "automation.parts"); app.absent("automation.idle", "hub.closed")
        app.go("automation.parts"); XCTAssertEqual(app.element("automation.parts").value as? String, "Off")
        app.go("automation.upgrades", "automation.designs"); app.says("automation.idle", "nothing by itself")
    }
    // @spec CLI-HUB-012, CLI-HUB-010
    func testLargestTextStandsInOneColumn() {
        let app = scenario("hub.jobs", largestText); app.go("tab.hub")
        let f = Self.systems.map { bring("hub.tile.\($0)", in: app).frame }
        for one in f { XCTAssertEqual(one.minX, f[0].minX, accuracy: 1); XCTAssertGreaterThan(one.width, app.frame.width * 0.8) }
        bring("hub.tile.automation", in: app).tap(); app.show("hub.page.automation", "hub.back")
    }
}

@MainActor final class CompanionsJourneyTests: XCTestCase {
    private func starts(_ app: XCUIApplication) -> [XCUIElement] { app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'job.start.'")).allElementsBoundByIndex }
    // @spec CLI-MATE-001, CLI-MATE-003, CLI-MATE-004, CLI-MATE-005, CLI-MATE-014, CLI-HUB-014
    func testSomebodyNewIsMetOnAPageThatFits() {
        let app = scenario("hub.mates"); app.says("hub.shortcut", "Meet Pulse"); app.go("hub.shortcut"); app.show("hub.page.companions")
        app.says("companion.card", "Pulse", "level 2"); app.says("companion.line", "Now. Now.")
        for id in ["companion.pulse", "companion.frost", "companion.dynamo", "companion.next", "companion.card", "companion.line", "pair.result.hotStart", "pair.result.coldRooms", "pair.choose.coldRooms"] { assertWhole(id, in: app) }
        let places = ["pulse", "frost", "dynamo"].map { app.element("companion.\($0)").frame }
        app.go("companion.dynamo"); app.says("companion.card", "Dynamo"); app.absent("pair.result.hotStart")
        XCTAssertEqual(["pulse", "frost", "dynamo"].map { app.element("companion.\($0)").frame }, places)
        app.go("hub.back"); XCTAssertFalse(app.element("hub.tile.companions").label.contains("Meet"))
    }
    // @spec CLI-MATE-006, CLI-MATE-007, CLI-MATE-008
    func testAPairAsksOnce() {
        let app = scenario("hub.mates"); app.go("hub.shortcut", "pair.choose.coldRooms"); app.says("pair.question", "new stage")
        app.go("pair.cancel"); app.show("pair.choose.hotStart"); app.go("pair.choose.coldRooms", "pair.confirm")
        app.absent("pair.choose.coldRooms", "pair.choose.hotStart", "pair.result.hotStart"); app.says("pair.result.coldRooms", "Chosen")
        app.go("companion.frost"); app.says("pair.result.coldRooms", "Chosen")
    }
    // @spec CLI-JOB-020, CLI-JOB-021
    func testWhileEverySlotIsBusyTheNextJobIsChosen() {
        let app = scenario("hub.at.generalIntelligence"); app.go("tab.hub", "hub.tile.jobs")
        let before = starts(app).map(\.frame); XCTAssertEqual(before.count, 3)
        for i in 0..<2 { let count = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'job.running.'")); starts(app)[i].tap(); XCTAssertTrue(count.element(boundBy: i).waitForExistence(timeout: 3)); RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.7)) }
        for one in starts(app) { XCTAssertTrue(one.isEnabled); XCTAssertTrue(one.label.contains("next free slot"), one.label) }
        starts(app)[2].tap()
        let waits = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'It starts next'")).firstMatch; XCTAssertTrue(waits.waitForExistence(timeout: 3))
        XCTAssertEqual(starts(app).map(\.frame.minY), before.map(\.minY), "offers keep their places")
    }
    // @spec CLI-MATE-014
    func testLargestTextKeepsAPairTogether() {
        let app = scenario("hub.mates", largestText); bring("hub.shortcut", in: app).tap(); app.show("hub.page.companions")
        let a = app.element("companion.pulse").frame, b = app.element("companion.frost").frame
        XCTAssertEqual(a.minX, b.minX, accuracy: 1); XCTAssertGreaterThan(b.minY, a.minY); XCTAssertGreaterThan(a.width, app.frame.width * 0.8)
        XCTAssertTrue(bring("companion.card", in: app).exists)
    }
    // @spec CLI-PIC-065, CLI-PIC-067, CLI-PIC-074
    func testTheLastStageShowsItsPictureAndItsGuests() {
        let app = scenario("hub.at.planetaryComputer"); for id in ["stage", "progress", "picture", "message", "overclock", "lab.shortcut", "hub.shortcut"] { assertWhole(id, in: app) }
        app.go("tab.hub", "hub.tile.companions"); for one in ["dynamo", "frost", "pulse", "hunch", "chorus", "quirk", "atlas", "echo", "void"] { assertWhole("companion.\(one)", in: app) }
        app.absent("companion.next"); assertWhole("companion.card", in: app)
    }
}

@MainActor final class OutpostsJourneyTests: XCTestCase {
    private static let places = ["orbit", "moon", "sun", "jupiter", "proxima"], faces = ["dynamo", "frost", "pulse", "hunch", "chorus", "quirk", "atlas", "echo", "void"]
    // @spec CLI-POST-001, CLI-POST-003, CLI-POST-004, CLI-POST-005, CLI-POST-010, CLI-POST-011, CLI-POST-017, CLI-HUB-014
    func testTheMoonIsOpenedWithTwoTapsOnPagesThatFit() {
        let app = scenario("hub.outposts"); app.says("hub.shortcut", "Open the Moon"); app.go("hub.shortcut"); app.show("hub.page.outposts")
        for p in Self.places { assertWhole("outpost.place.\(p)", in: app) }
        assertWhole("outpost.card", in: app); assertWhole("outpost.open", in: app)
        let map = Self.places.map { app.element("outpost.place.\($0)").frame }, card = app.element("outpost.card").frame
        for f in map { XCTAssertGreaterThanOrEqual(min(f.width, f.height), 44) }
        app.go("outpost.place.orbit"); app.says("outpost.now", "Orbit", "Data Center", "Echo leads it"); app.show("outpost.line"); app.absent("outpost.change")
        app.go("outpost.place.sun"); app.absent("outpost.now", "outpost.open")
        XCTAssertEqual(Self.places.map { app.element("outpost.place.\($0)").frame }, map); XCTAssertEqual(app.element("outpost.card").frame, card, "the card keeps its height")
        app.go("outpost.place.moon", "outpost.open"); app.says("leader.question", "Who leads the Moon")
        for f in Self.faces { assertWhole("leader.\(f)", in: app) }
        assertWhole("leader.card", in: app); app.go("leader.echo"); XCTAssertFalse(app.buttons["leader.send"].exists, "Echo leads Orbit")
        app.go("hub.back"); app.show("outpost.place.moon", "outpost.open"); app.go("outpost.open", "leader.frost"); app.says("leader.send", "Send Frost"); app.go("leader.send")
        app.says("outpost.now", "Moon", "Frost leads it"); app.show("outpost.line"); app.absent("outpost.open", "leader.question")
        app.go("hub.back"); app.show("hub.tile.outposts", "hub.goal"); app.go("hub.tile.jobs"); app.show("hub.page.jobs")
    }
    // @spec CLI-POST-012, CLI-POST-007, CLI-POST-009
    func testTwoLeadersSwap() {
        let app = scenario("hub.leaders"); app.go("tab.hub", "hub.tile.outposts", "outpost.place.orbit"); app.says("outpost.now", "Planetary Computer", "Complete"); app.go("outpost.change", "leader.dynamo")
        app.says("leader.dynamo", "Orbit", "Moon"); app.says("leader.send", "Swap"); app.go("leader.send")
        app.says("outpost.now", "Dynamo leads it"); app.absent("outpost.change"); app.go("outpost.place.moon"); app.says("outpost.now", "Echo leads it")
    }
    // @spec CLI-POST-017, CLI-POST-018
    func testLargestTextMakesTheMapAList() {
        let app = scenario("hub.outposts", largestText); bring("hub.shortcut", in: app).tap(); app.show("hub.page.outposts")
        let f = Self.places.map { bring("outpost.place.\($0)", in: app).frame }; for one in f { XCTAssertGreaterThan(one.width, app.frame.width * 0.8) }
        XCTAssertTrue(bring("outpost.card", in: app).exists); bring("outpost.open", in: app).tap(); app.show("leader.question"); XCTAssertTrue(bring("leader.send", in: app).exists)
    }
    // @spec CLI-PIC-065, CLI-PIC-076, CLI-POST-001
    func testTheLastStageShowsEveryOutpost() {
        let app = scenario("hub.at.interstellarNetwork"); for id in ["stage", "progress", "picture", "message", "overclock", "lab.shortcut", "hub.shortcut"] { assertWhole(id, in: app) }
        app.says("picture", "Orbit at Data Center with Echo", "Proxima"); app.go("tab.hub", "hub.tile.outposts")
        for p in Self.places { assertWhole("outpost.place.\(p)", in: app); app.go("outpost.place.\(p)"); app.show("outpost.now") }
    }
}

@MainActor final class UniversesJourneyTests: XCTestCase {
    private static let laws = ["lowGravity", "twoSuns", "manyMoons", "giantAnimals", "longNights", "richGround"]
    // @spec CLI-UNI-001, CLI-UNI-010, CLI-UNI-020, CLI-HUB-008, CLI-HUB-014
    func testTheFirstUniverseStartsWithTwoTouches() {
        let app = scenario("hub.universes"); app.says("hub.shortcut", "Start a universe"); app.go("hub.shortcut"); app.show("hub.page.universes")
        for law in Self.laws { assertWhole("universe.point.\(law)", in: app); let f = app.element("universe.point.\(law)").frame; XCTAssertGreaterThanOrEqual(min(f.width, f.height), 44) }
        assertWhole("universe.start", in: app); let star = Self.laws.map { app.element("universe.point.\($0)").frame }, card = app.element("universe.card").frame
        app.absent("universe.row.0"); app.go("universe.point.manyMoons"); app.go("universe.start")
        app.show("universe.row.0"); app.absent("universe.start"); app.says("universe.row.0", "Many moons")
        XCTAssertEqual(Self.laws.map { app.element("universe.point.\($0)").frame }, star, "the star stays where it is"); XCTAssertEqual(app.element("universe.card").frame, card, "the card keeps its height"); assertWhole("universe.card", in: app)
    }
    // @spec CLI-UNI-002, CLI-UNI-005, CLI-UNI-008, CLI-UNI-020, CLI-UNI-022
    func testATouchedPairIsTheNextOne() {
        let app = scenario("hub.worlds"); app.go("tab.hub"); app.says("hub.tile.universes", "Cities"); app.go("hub.tile.universes")
        app.says("universes.title", "6 of 15"); for law in Self.laws { assertWhole("universe.point.\(law)", in: app) }
        assertWhole("universe.card", in: app); app.says("universe.row.0", "Low gravity", "Giant animals", "Cities"); app.says("universe.row.1", "Two suns", "Rich ground")
        let card = app.element("universe.card").frame; app.go("universe.point.twoSuns", "universe.point.longNights"); app.says("universe.next", "Two suns", "Long nights")
        app.go("universe.point.richGround"); app.says("universe.next", "Long nights", "Rich ground"); XCTAssertEqual(app.element("universe.card").frame, card, "the card keeps its height")
    }
    // @spec CLI-UNI-014, CLI-UNI-015, CLI-UNI-020
    func testAFullStarIsGivenToOneLaw() {
        let app = scenario("hub.star"); app.go("tab.hub"); app.says("hub.goal", "Star 1", "Choose one"); app.says("hub.tile.universes", "Choose one"); app.go("hub.tile.universes"); app.show("universe.gift", "universe.choose"); app.disabled("universe.choose")
        for id in Self.laws.map({ "universe.point." + $0 }) + ["universe.gift", "universe.choose"] { assertWhole(id, in: app) }
        app.go("universe.point.richGround"); app.says("universe.gift", "Rich ground"); app.says("universe.choose", "Rich ground"); app.go("universe.choose", "universe.cancel"); app.show("universe.choose")
        app.go("universe.choose", "universe.confirm"); app.show("universe.next"); app.absent("universe.gift", "universe.choose"); app.says("universes.title", "Star 2")
    }
    // @spec CLI-UNI-027, CLI-UNI-029
    func testTheEndingIsShownOnce() {
        let app = scenario("hub.ending"); XCTAssertTrue(app.element("ending").waitForExistence(timeout: 15)); app.element("ending").tap(); app.element("ending").tap(); app.absent("ending")
        assertWhole("picture", in: app); app.says("progress", "Star 1"); app.go("tab.hub"); app.show("hub.goal"); app.go("tab.hub"); app.show("picture"); XCTAssertFalse(app.element("ending").waitForExistence(timeout: 3), "only once")
    }
    // @spec CLI-UNI-020
    func testLargestTextMakesTheStarAList() {
        let app = scenario("hub.worlds", largestText); app.go("tab.hub"); bring("hub.tile.universes", in: app).tap(); app.show("hub.page.universes")
        for law in Self.laws { XCTAssertGreaterThan(bring("universe.point.\(law)", in: app).frame.width, app.frame.width * 0.8) }
        XCTAssertTrue(bring("universe.row.1", in: app).exists)
    }
    // @spec CLI-PIC-070, CLI-PIC-072, CLI-PIC-075, CLI-HUB-014
    func testTheFiveLastStagesFitTheScreen() {
        for stage in ["galacticIntelligence", "blackHoleComputer", "realitySimulator", "universeEngine", "digitalSingularity"] {
            let app = scenario("hub.at." + stage); for id in ["stage", "progress", "picture", "message", "overclock", "lab.shortcut", "hub.shortcut"] { assertWhole(id, in: app) }; app.terminate()
        }
    }
}

@MainActor final class NetworksOnThePhoneTests: XCTestCase {
    // @spec CLI-HUB-014, CLI-HUB-015
    func testMachineShowsEverythingWithoutScrolling() {
        let app = scenario("hub.jobs")
        for id in ["stage", "progress", "picture", "message", "overclock", "lab.shortcut", "hub.shortcut"] { assertWhole(id, in: app) }
        let lab = app.element("lab.shortcut").frame, hub = app.element("hub.shortcut").frame
        XCTAssertEqual(lab.minY, hub.minY, accuracy: 1); XCTAssertEqual(lab.width, hub.width, accuracy: 1); XCTAssertEqual(lab.height, hub.height, accuracy: 1)
        app.says("hub.shortcut", "Choose a job"); app.go("hub.shortcut"); app.show("hub.page.jobs")
    }
    // @spec CLI-UI-128, CLI-UI-127
    func testFourSectionsStandInOneRow() {
        let app = scenario("hub.jobs"); app.go("tab.build")
        let f = ["compute", "memory", "power", "network"].map { id -> CGRect in assertWhole("section.\(id)", in: app); app.says("section.\(id)", id, "%"); return app.element("section.\(id)").frame }
        for (a, b) in zip(f, f.dropFirst()) { XCTAssertEqual(a.minY, b.minY, accuracy: 1); XCTAssertLessThanOrEqual(a.maxX, b.minX + 1); XCTAssertEqual(a.width, b.width, accuracy: 2) }
        app.go("section.network"); app.show("buy.link")
    }
    // @spec CLI-NAV-002, CLI-NAV-032, CLI-HUB-001
    func testFiveTabsStandForEverySave() {
        for name in ["hub.jobs", "hub.closed", "oldRules.1", "threeInsights"] {
            let app = scenario(name), tabs = ["build", "designs", "hub", "lab", "skills"].map { app.buttons["tab.\($0)"] }
            for (t, title) in zip(tabs, ["Build", "Designs", "Hub", "Lab", "Skills"]) { XCTAssertTrue(t.exists && t.isHittable, "\(name) \(title)"); XCTAssertTrue(t.label.contains(title)) }
            XCTAssertEqual(tabs.map(\.frame.minX), tabs.map(\.frame.minX).sorted()); app.terminate()
        }
        let app = scenario("hub.jobs"); app.go("tab.hub", "hub.tile.jobs", "tab.hub"); app.show("message"); app.absent("hub.page.jobs", "hub.goal")
    }
    // @spec CLI-UI-133
    func testDesignsOfOldRulesSayWhatIsMissing() {
        for version in 1...2 {
            let app = scenario("oldRules.\(version)"); app.go("tab.designs"); app.says("designs.rules", "newer game rules", "offline"); app.absent("designs.empty")
            app.go("designs.sync"); app.absent("designs.rules"); app.terminate()
        }
    }
    // @spec CLI-PIC-065, CLI-PIC-067
    func testNothingCoversTheScreenInTheScene() {
        let app = scenario("hub.jobs")
        for tab in ["machine", "tab.build", "tab.designs"] {
            if tab != "machine" { app.go(tab) }
            app.show("picture", "picture.screen"); let screen = app.element("picture.screen").frame, scene = app.element("picture").frame.intersection(room(app))
            XCTAssertTrue(scene.insetBy(dx: -1, dy: -1).contains(screen), "\(tab): \(screen) in \(scene)"); XCTAssertGreaterThan(screen.width, 100)
            for other in app.buttons.allElementsBoundByIndex where other.exists && !["picture", "picture.screen"].contains(other.identifier) { XCTAssertFalse(other.frame.insetBy(dx: 1, dy: 1).intersects(screen), "\(tab): \(other.identifier) covers the screen") }
        }
    }
}

// `hub.skills` stands in Edge Network with 200 Insights and nothing learned, `hub.tree.mid` in Planetary Network with the first new skills, and `hub.tree.late` at the ending with two crowns.
@MainActor final class TreeJourneyTests: XCTestCase {
    private func picture(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
    private func skills(_ app: XCUIApplication) -> [String] { app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'skill.' AND NOT identifier IN {'skill.detail', 'skill.toward', 'skill.next', 'skill.settings'}")).allElementsBoundByIndex.map(\.identifier) }
    private func middle(_ id: String, _ app: XCUIApplication) -> CGPoint { let f = app.element(id).frame; return CGPoint(x: f.midX, y: f.midY) }
    // @spec CLI-TREE-033, CLI-TREE-043, CLI-TREE-051, CLI-TREE-052
    func testTheWholeTreeStandsAboveOneCard() {
        let app = scenario("hub.skills"); app.go("tab.skills"); assertWhole("tree.board", in: app); assertWhole("tree.zoom", in: app); app.says("tree.learned", "0 skills"); picture("tree start")
        let all = skills(app), board = app.element("tree.board").frame, card = app.element("skill.detail").frame, balance = app.element("insights").label
        XCTAssertEqual(all.count, 90); XCTAssertGreaterThanOrEqual(card.minY, board.maxY - 1)
        for id in stride(from: 0, to: 90, by: 4).map({ all[$0] }) {
            XCTAssertTrue(board.insetBy(dx: 8, dy: 8).contains(middle(id, app)), id); app.go(id)
            XCTAssertTrue(app.element(id).isSelected, id); XCTAssertEqual(app.element("skill.detail").frame, card, id); assertWhole("skill.detail", in: app)
        }
        XCTAssertEqual(app.element("insights").label, balance); XCTAssertEqual(app.element("tree.board").frame, board)
    }
    // @spec CLI-TREE-044, CLI-TREE-045, CLI-TREE-046
    func testTheWayToAFarSkillBeginsWithOneThatCanBeLearned() {
        let app = scenario("hub.skills"); app.go("tab.skills", "skill.priority"); app.says("skill.detail", "3 skills", "59 Insights"); picture("tree way")
        let balance = app.element("insights").label
        app.go("skill.toward"); XCTAssertTrue(app.element("skill.lanes").isSelected); XCTAssertEqual(app.element("insights").label, balance); app.absent("skill.next")
        app.go("learn.lanes"); app.show("skill.next"); app.says("tree.learned", "1 skill"); app.go("skill.next"); XCTAssertFalse(app.element("skill.lanes").isSelected)
        app.go("tab.lab", "tab.skills"); XCTAssertFalse(app.element("skill.lanes").isSelected, "the selection stays")
    }
    // @spec CLI-TREE-038, CLI-TREE-039, CLI-TREE-040, CLI-TREE-041, CLI-TREE-042
    func testTheBoardGrowsAndStaysInPlace() {
        let app = scenario("hub.tree.mid"); app.go("tab.skills"); picture("tree mid")
        func wide() -> CGFloat { let a = middle("skill.dense", app), b = middle("skill.wide", app); return hypot(a.x - b.x, a.y - b.y) }
        let whole = wide(), board = app.element("tree.board").frame
        app.go("tree.zoom"); app.says("tree.zoom", "Whole tree"); RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4)); picture("tree large"); XCTAssertEqual(wide() / whole, 2 / min(1, whole / 40), accuracy: 0.15)
        XCTAssertEqual(app.element("tree.board").frame, board)
        let chosen = app.element("skill.detail").label, before = middle("skill.dense", app), edge = app.element("tree.board")
        edge.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: edge.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3)))
        XCTAssertNotEqual(middle("skill.dense", app).x, before.x, accuracy: 5); XCTAssertEqual(app.element("skill.detail").label, chosen, "a finger that drags selects nothing")
        app.go("tree.zoom"); app.says("tree.zoom", "Zoom in"); RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.4)); XCTAssertEqual(wide(), whole, accuracy: 1)
        edge.pinch(withScale: 1.8, velocity: 2); app.says("tree.zoom", "Whole tree"); XCTAssertGreaterThan(wide(), whole * 1.3)
        edge.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap(); app.says("tree.zoom", "Zoom in")
    }
    // @spec CLI-TREE-047, CLI-TREE-036
    func testACrownCanBeLearnedAgain() {
        let app = scenario("hub.tree.late"); app.go("tab.skills", "skill.perfectChip"); app.says("skill.detail", "Level 1", "1,250"); picture("tree late")
        app.go("learn.perfectChip"); app.says("skill.detail", "Level 2", "1,560"); app.disabled("learn.perfectChip")
        app.go("skill.deepThought"); app.says("skill.detail", "Level 3", "27"); app.go("skill.scaling"); app.says("skill.detail", "You chose Twin machine"); picture("tree crown")
    }
    /// Every page that the far skills change, with all of them learned.
    // @spec CLI-NEW-001, CLI-NEW-002, CLI-NEW-005, CLI-NEW-006, CLI-NEW-007, CLI-NEW-008, CLI-NEW-010, CLI-NEW-012, CLI-NEW-013
    func testTheFarSkillsFitTheirPages() {
        let app = scenario("hub.tree.late"); app.go("tab.build"); app.show("order.now", "free.clock"); for id in ["order.now", "overclock"] { XCTAssertFalse(app.element(id).frame.insetBy(dx: 1, dy: 1).intersects(app.element("picture.screen").frame), id) }; picture("far build")
        app.go("overclock", "order.now"); picture("far order")
        app.go("tab.lab"); for i in 1...3 { assertWhole("slot.\(i)", in: app) }; picture("far lab")
        app.go("tab.hub", "hub.tile.jobs"); app.show("jobs.stamps"); for i in 1...3 { assertWhole("job.slot.\(i)", in: app) }; picture("far jobs")
        let pick = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'job.pick.'")).firstMatch, offer = pick.identifier.replacingOccurrences(of: "job.pick.", with: "")
        pick.tap(); app.show("job.face.echo"); picture("far faces"); app.go("job.face.echo"); XCTAssertTrue(app.element("job.start." + offer).label.contains("Echo"))
        app.go("job.start." + offer); app.show("job.running." + offer); picture("far job")
        app.go("hub.back", "hub.tile.outposts"); assertWhole("outposts.home", in: app); assertWhole("outpost.card", in: app); picture("far outposts")
        app.go("hub.back", "hub.tile.companions"); picture("far companions")
        app.go("hub.back", "hub.tile.universes"); assertWhole("universe.card", in: app); picture("far universes")
        let points = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'universe.point.'")).allElementsBoundByIndex.map(\.frame); XCTAssertEqual(points.count, 6)
        for (i, a) in points.enumerated() { for b in points[(i + 1)...] { XCTAssertFalse(a.insetBy(dx: 1, dy: 1).intersects(b.insetBy(dx: 1, dy: 1)), "\(a) \(b)") } }
    }
    // @spec CLI-TREE-050
    func testLargeTextBringsTheList() {
        let app = scenario("hub.tree.mid", largestText); app.go("tab.skills"); app.absent("tree.board", "tree.zoom"); app.go("branch.outposts"); app.go("branch.companions", "skill.duet"); app.says("skill.detail", "Chorus"); picture("tree list")
    }
}

// `hub.perks` has just reached Neural Network and can pay for everything that is open, and `hub.perks.late` stands at the ending with every perk.
@MainActor final class PerksJourneyTests: XCTestCase {
    private func picture(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
    private func cards(_ app: XCUIApplication) -> [XCUIElement] { app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'perk.'")).allElementsBoundByIndex }
    // @spec CLI-PERK-001, CLI-PERK-002, CLI-PERK-005, CLI-PERK-010, CLI-PERK-011
    func testAPerkIsBoughtWithOneTap() {
        let app = scenario("hub.perks"); app.go("tab.skills"); app.show("tree.board"); app.says("page.perks", "Perks"); let skills = app.element("tree.learned").label; picture("perks key")
        XCTAssertEqual(app.element("page.perks").value as? String, "7 can be paid"); app.go("page.perks"); app.absent("tree.board")
        app.says("perk.perkOperations", "Level 0", "Costs 4 Insights"); app.says("perk.perkCompanions", "Opens with Artificial Intelligence"); picture("perks start")
        let places = cards(app).map(\.frame)
        app.go("perk.perkOperations"); app.says("perk.perkOperations", "Level 1", "Costs 5 Insights"); app.go("perk.perkOperations"); app.says("perk.perkOperations", "Level 2", "Next level with Artificial Intelligence"); picture("perks bought")
        for (new, old) in zip(cards(app).map(\.frame), places) { XCTAssertEqual(new.minY, old.minY, accuracy: 1); XCTAssertEqual(new.height, old.height, accuracy: 1) }
        app.go("tab.build", "tab.skills"); app.says("perk.perkOperations", "Level 2"); app.go("page.tree"); app.show("tree.board"); XCTAssertEqual(app.element("tree.learned").label, skills)
    }
    // @spec CLI-PERK-003, CLI-PERK-004, CLI-PERK-006, CLI-PERK-007
    func testAllPerksStandOnOnePage() {
        let app = scenario("hub.perks.late"); app.go("tab.skills", "page.perks"); app.says("perk.perkJobs", "Level 15", "Last level"); app.says("perk.perkUniverses", "Level 0"); picture("perks late")
        let all = cards(app); XCTAssertEqual(all.count, 10); for c in all { assertWhole(c.identifier, in: app) }
        let heights = all.map(\.frame.height); XCTAssertEqual(heights.min()!, heights.max()!, accuracy: 1); XCTAssertEqual(Set(all.map { $0.frame.minX.rounded() }).count, 2)
    }
    // @spec CLI-PERK-008, CLI-PERK-009
    func testLargeTextBringsOneColumn() {
        let app = scenario("hub.perks", largestText); app.go("tab.skills", "page.perks"); app.says("perk.perkOperations", "Operations plus 20%"); picture("perks large")
        XCTAssertEqual(Set(cards(app).map { $0.frame.minX.rounded() }).count, 1)
    }
}

// `hub.daily` stands in Compute Grid with eleven goals done this week, two of today's five finished and the prize for ten waiting.
@MainActor final class DailyJourneyTests: XCTestCase {
    private let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    /// Kept with the results, so the pages can be looked at without a Mac.
    private func picture(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
    private func goals(_ app: XCUIApplication) -> [XCUIElement] { app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'goal.'")).allElementsBoundByIndex.sorted { $0.frame.minY < $1.frame.minY } }
    private func prizes(_ app: XCUIApplication) -> [CGRect] { [1, 5, 10, 15, 20, 25, 30].map { app.element("prize.\($0)").frame } }
    // @spec CLI-DAILY-002, CLI-DAILY-004, CLI-DAILY-008, CLI-DAILY-012, CLI-HUB-002, CLI-HUB-008
    func testDailyFitsTheScreen() {
        let app = scenario("hub.daily"); app.go("tab.hub"); app.says("hub.tile.daily", "a prize is ready", "2 of 5 today"); picture("hub")
        for id in ["hub.goal", "hub.tile.universes", "hub.ranking", "hub.tile.daily"] { assertWhole(id, in: app) }
        XCTAssertGreaterThan(app.element("hub.tile.daily").frame.minY, app.element("hub.ranking").frame.maxY - 1); XCTAssertEqual(app.element("hub.tile.daily").frame.maxX, app.element("hub.ranking").frame.maxX, accuracy: 1)
        app.go("hub.tile.daily"); let all = goals(app); XCTAssertEqual(all.count, 5); app.says("goal.parts", "Buy 100 parts", "62 of 100", "Pays"); app.says("goal.overclocks", "Done"); app.says("daily.left", "New goals in", "New week in"); picture("daily")
        for one in all.map(\.identifier) + [1, 5, 10, 15, 20, 25, 30].map({ "prize.\($0)" }) { assertWhole(one, in: app) }
    }
    // @spec CLI-DAILY-006, CLI-DAILY-010, CLI-DAILY-013
    func testASwapAndAPrizeMoveNothing() {
        let app = scenario("hub.daily"); app.go("tab.hub", "hub.tile.daily"); app.says("prize.10", "ready"); let rows = goals(app).map(\.frame), squares = prizes(app)
        app.go("prize.10"); app.says("prize.10", "Taken"); picture("prize"); app.element("goal.parts").coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap(); app.absent("goal.parts"); picture("swapped")
        for (new, old) in zip(goals(app).map(\.frame) + prizes(app), rows + squares) { XCTAssertEqual(new.minY, old.minY, accuracy: 1); XCTAssertEqual(new.height, old.height, accuracy: 1) }
        app.go("hub.back"); app.says("hub.tile.daily", "2 of 5 today"); XCTAssertFalse(app.element("hub.tile.daily").label.contains("ready"))
    }
    // @spec CLI-DAILY-012
    func testTheLargestNumbersFit() {
        let app = scenario("hub.daily.late"); app.go("tab.hub"); picture("hub late"); assertWhole("hub.tile.daily", in: app); app.go("hub.tile.daily"); app.says("goal.climbs", "Climb 10 outpost stages"); app.says("prize.25", "ready"); picture("daily late"); for one in goals(app).map(\.identifier) + ["prize.1", "prize.30"] { assertWhole(one, in: app) }
    }
    // @spec CLI-DAILY-001, CLI-DAILY-003
    func testDailyStartsByItselfAndIsGrayBefore() {
        let app = scenario("hub.at.server"); app.go("tab.hub"); app.says("hub.tile.daily", "0 of 5 today"); app.go("hub.tile.daily"); app.show("goal.parts"); XCTAssertEqual(goals(app).count, 5); picture("first day")
        let early = scenario("hub.plan"); early.go("tab.hub"); early.says("hub.tile.daily", "Opens with Computer"); picture("closed"); early.go("hub.tile.daily"); early.show("hub.closed")
    }
    // @spec CLI-DAILY-012, CLI-DAILY-016
    func testLargestTextScrolls() {
        let app = scenario("hub.daily", largest); app.go("tab.hub"); _ = bring("hub.tile.daily", in: app); app.go("hub.tile.daily"); app.show("goal.parts"); picture("large"); _ = bring("prize.30", in: app); picture("large week")
    }
    // @spec CLI-PERK-001, CLI-PERK-014
    func testPerksAreNamedBeforeTheyOpen() {
        let app = scenario("hub.at.quantumComputer"); app.go("tab.skills"); app.says("page.perks", "Opens with Neural Network"); picture("perks closed key"); app.go("page.perks"); app.says("perk.perkOperations", "Opens with Neural Network"); picture("perks closed")
        XCTAssertFalse(app.element("perk.perkOperations").isSelected); app.go("page.tree"); app.show("tree.board")
    }
}

// `hub.daily` stands on level 22 of its first season with the rewards of 20, 21 and 22 waiting. `hub.daily.late` is past the last level of its second.
@MainActor final class SeasonJourneyTests: XCTestCase {
    private let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    /// Kept with the results, so the pages can be looked at without a Mac.
    private func picture(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
    // @spec CLI-PASS-001, CLI-PASS-003, CLI-PASS-004, CLI-PASS-005, CLI-PASS-006, CLI-PASS-007, CLI-PASS-010, CLI-HUB-012
    func testTheSeasonOpensAtWhatWaits() {
        let app = scenario("hub.daily"); app.go("tab.hub"); _ = bring("hub.tile.season", in: app); app.says("hub.tile.season", "a reward is ready", "Copper, level 22 of 50"); picture("hub")
        app.go("hub.tile.daily"); XCTAssertEqual(app.element("page.season").value as? String, "3 to collect"); picture("daily with keys"); app.go("page.season"); app.says("season.head", "Copper season", "Level 22 of 50", "80 XP to level 23"); picture("season")
        for id in ["season.head", "season.20", "season.21", "season.22", "season.23", "page.daily", "page.season"] { assertWhole(id, in: app) }
        XCTAssertGreaterThan(app.element("season.20").frame.minY, app.element("season.head").frame.maxY, "the first reward that waits is whole below the head"); app.says("season.20", "Insights, ready"); app.says("season.21", "Cycles, ready"); XCTAssertLessThan(app.element("season.20").frame.maxY, app.element("season.21").frame.minY + 1); XCTAssertEqual(app.element("season.20").frame.minX, app.element("season.21").frame.minX, accuracy: 1)
        XCTAssertEqual(app.element("page.daily").value as? String, "1 to collect"); app.go("page.daily"); app.show("goal.parts"); app.go("hub.back"); app.show("hub.tile.season")
    }
    // @spec CLI-PASS-008, CLI-PASS-010
    func testOneTapCollectsAllAndMovesNothing() {
        let app = scenario("hub.daily"); app.go("tab.hub"); _ = bring("hub.tile.season", in: app); app.go("hub.tile.season"); app.says("season.21", "ready"); let rows = ["season.head", "season.20", "season.21", "season.22", "season.23"], were = rows.map { app.element($0).frame }
        app.go("season.21"); app.says("season.20", "taken"); app.says("season.22", "taken"); picture("collected"); for (id, old) in zip(rows, were) { XCTAssertEqual(app.element(id).frame.minY, old.minY, accuracy: 1, id); XCTAssertEqual(app.element(id).frame.height, old.height, accuracy: 1, id) }
        app.go("hub.back"); _ = bring("hub.tile.season", in: app); XCTAssertFalse(app.element("hub.tile.season").label.contains("ready"))
    }
    // @spec CLI-PASS-006, CLI-PASS-009, CLI-PASS-013
    func testMedalsAndTheRewardsAfterTheLastLevel() {
        let app = scenario("hub.daily.late"); app.go("tab.hub"); _ = bring("hub.tile.season", in: app); app.says("hub.tile.season", "Cobalt, level 50 of 50"); app.go("hub.tile.season"); app.says("season.head", "80 XP to more Cycles"); app.says("season.49", "ready"); picture("late")
        _ = bring("season.52", in: app); app.says("season.50", "Cobalt medal, taken"); app.says("season.51", "Reward after level 50", "ready"); picture("late end")
        app.go("portrait"); _ = bring("medal.2", in: app); app.says("medal.1", "Copper medal, season 1"); app.says("medal.2", "Cobalt medal, season 2"); picture("medals")
    }
    // @spec CLI-PASS-002, CLI-PASS-003, CLI-XP-010, CLI-XP-011
    func testTheSeasonOpensAtProcessorWithoutDaily() {
        let early = scenario("hub.early"); early.go("tab.hub"); _ = bring("hub.tile.season", in: early); early.says("hub.tile.season", "Opens with Processor"); picture("closed"); early.go("hub.tile.season"); early.show("hub.closed"); early.absent("page.season"); early.terminate()
        let app = scenario("hub.plan"); app.go("tab.hub"); _ = bring("hub.tile.season", in: app); app.says("hub.tile.season", "Copper, level 0 of 50", "5 weeks left"); app.says("hub.tile.daily", "Opens with Computer"); app.go("hub.tile.season"); app.says("season.head", "200 XP to level 1"); app.absent("page.daily"); picture("before Daily")
    }
    // @spec CLI-XP-007, CLI-XP-008, CLI-XP-009
    func testTheListOfWhatEarnsXPLiesOverTheLevels() {
        let app = scenario("hub.daily"); app.go("tab.hub"); _ = bring("hub.tile.season", in: app); app.go("hub.tile.season"); app.absent("season.way.0"); assertWhole("season.ways", in: app); let were = ["season.head", "season.ways"].map { app.element($0).frame }, row = app.element("season.21").frame
        app.go("season.ways"); app.says("season.way.0", "New stage, 100 XP"); app.says("season.way.1", "New step, 40 XP"); picture("what earns XP"); XCTAssertEqual(["season.head", "season.ways"].map { app.element($0).frame }, were); XCTAssertGreaterThanOrEqual(app.element("season.way.0").frame.minY, were[1].maxY - 1)
        app.go("season.ways"); app.absent("season.way.0"); XCTAssertEqual(app.element("season.21").frame, row, "the levels did not move")
        app.go("season.ways"); app.show("season.way.0"); app.element("season.list").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97)).tap(); app.absent("season.way.0")
        app.go("season.ways"); app.show("season.way.0"); app.go("page.daily"); app.go("page.season"); app.show("season.ways"); app.absent("season.way.0")
    }
    // @spec CLI-XP-001, CLI-XP-002, CLI-XP-005
    func testXPShowsWhilePlayingAndMovesNothing() {
        let app = scenario("hub.daily"); app.show("portrait"); let ids = ["cycles", "rate", "portrait"], were = ids.map { app.element($0).frame }; picture("edge"); app.go("overclock"); picture("tag"); for (id, old) in zip(ids, were) { XCTAssertEqual(app.element(id).frame.minY, old.minY, accuracy: 1, id); XCTAssertEqual(app.element(id).frame.minX, old.minX, accuracy: 1, id) }
    }
    // @spec CLI-PASS-014, CLI-HUB-012
    func testLargestTextScrolls() {
        let app = scenario("hub.daily", largest); app.go("tab.hub"); _ = bring("hub.tile.season", in: app); picture("hub large"); app.go("hub.tile.season"); app.says("season.head", "Level 22 of 50"); picture("season large"); app.go("season.ways"); app.show("season.way.0"); picture("season large list"); app.go("season.ways"); _ = bring("season.25", in: app); picture("season large further")
    }
}

// `hub.ranking` is `hub.jobs` with a server that answers only about the ranking. The player is in place 1,204 of 9,870.
@MainActor final class RankingJourneyTests: XCTestCase {
    /// Kept with the results, so the pages can be looked at without a Mac.
    private func picture(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
    // @spec CLI-RANK-001, CLI-RANK-004, CLI-RANK-005, CLI-RANK-009, CLI-RANK-015
    func testTheRankingFitsTheScreen() {
        let app = scenario("hub.ranking"); app.go("tab.hub"); app.says("hub.ranking", "1,204 of 9,870"); picture("hub")
        app.go("hub.ranking"); app.says("ranking.card", "1,204", "9,870", "87%")
        for id in ["ranking.card", "ranking.row.1", "ranking.row.3", "ranking.row.1203", "ranking.own", "ranking.row.1205", "ranking.top", "ranking.name"] { assertWhole(id, in: app) }
        picture("ranking")
        XCTAssertGreaterThan(app.element("ranking.row.1202").frame.minY - app.element("ranking.row.3").frame.maxY, app.element("ranking.row.2").frame.minY - app.element("ranking.row.1").frame.maxY + 5, "a gap shows that places are left out")
        app.go("ranking.top"); app.show("ranking.page.top"); app.show("ranking.row.1"); picture("top")
        app.go("hub.back"); app.show("ranking.card"); app.go("hub.back"); app.show("hub.goal")
        app.go("hub.ranking", "tab.lab", "tab.hub"); app.show("hub.goal"); app.absent("ranking.card")
    }
    // @spec CLI-RANK-010, CLI-RANK-011, CLI-RANK-013
    func testANameChangesAndThePlayerCanHide() {
        let app = scenario("hub.ranking"); app.go("tab.hub", "hub.ranking", "ranking.name")
        app.says("ranking.yours", "Quiet Relay 41"); for id in ["ranking.another", "ranking.seen", "ranking.shown"] { assertWhole(id, in: app) }
        let before = app.element("ranking.shown").frame
        app.go("ranking.another"); app.says("ranking.yours", "Patient Circuit 88"); picture("name"); XCTAssertEqual(app.element("ranking.shown").frame, before)
        XCTAssertEqual(app.textFields.count, 0)
        app.go("ranking.shown", "hub.back"); app.says("ranking.card", "You are hidden"); app.absent("ranking.own"); picture("hidden")
        app.go("hub.back"); app.says("hub.ranking", "You are hidden")
        app.go("hub.ranking", "ranking.name", "ranking.shown", "hub.back"); app.says("ranking.own", "Patient Circuit 88")
    }
    // @spec CLI-RANK-007
    func testWithoutAServerThePageSaysSo() {
        let app = scenario("hub.jobs"); app.go("tab.hub"); app.says("hub.ranking", "All players")
        app.go("hub.ranking"); app.says("ranking.trouble", "reach the server"); app.go("ranking.again"); app.says("ranking.trouble", "reach the server"); picture("offline")
    }
    // @spec CLI-RANK-015
    func testLargestTextCutsNoWord() throws {
        let app = scenario("hub.ranking", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); app.go("tab.hub", "hub.ranking")
        app.says("ranking.card", "1,204"); picture("large"); _ = bring("ranking.name", in: app); app.go("ranking.name"); app.says("ranking.yours", "Quiet Relay 41")
    }
}

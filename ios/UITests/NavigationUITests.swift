import XCTest

@MainActor final class TabJourneyTests: XCTestCase {
    // @spec CLI-NAV-001, CLI-NAV-002, CLI-NAV-003, CLI-NAV-005, CLI-NAV-029, CLI-REV-018, CLI-LAY-003, CLI-LAY-008, CLI-BUY-021, CLI-UI-034
    func testFirstSessionHasFiveNamedTabsAndAPathToTheFirstPurchase() {
        let app = launch()
        app.show("picture", "stage", "message", "progress", "cycles", "rate", "portrait", "overclock")
        app.absent("sync", "cloud", "strip")
        if app.frame.width < 700 { app.absent("buy.core") }
        XCTAssertEqual(app.images["picture"].frame.midX, app.frame.midX, accuracy: 2)
        let tabs = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tab.'")).allElementsBoundByIndex
        XCTAssertEqual(tabs.map(\.identifier), ["tab.build", "tab.designs", "tab.hub", "tab.lab", "tab.skills"])
        for (button, name) in zip(tabs, ["Build", "Designs", "Hub", "Lab", "Skills"]) {
            XCTAssertTrue(button.isHittable && button.label.contains(name))
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        app.go("startingParts")
        app.show("buy.core", "buy.memory")
        app.absent("batch", "batch.max", "section.power", "section.designs", "section.network")
        app.says("buy.core", "1")
        app.resumeSave()
        app.show("picture")
        XCTAssertTrue(app.buttons["stage"].isHittable)
    }

    // @spec CLI-NAV-032, CLI-LAY-018, CLI-LAY-020
    func testBuildSharesThePhoneWithTheMachineAndTabsToggle() {
        let app = launch()
        app.go("tab.build")
        app.show("picture", "buy.core", "buy.memory")
        let first = app.element("buy.core").frame, second = app.element("buy.memory").frame
        XCTAssertLessThan(first.maxX, second.minX)
        XCTAssertEqual(first.midY, second.midY, accuracy: 2)
        if app.frame.width < 700 {
            let edge = app.images["picture"].frame.maxY, bottom = app.buttons["tab.build"].frame.minY
            XCTAssertEqual(edge, (bottom + app.element("portrait").frame.maxY) / 2, accuracy: 14)
            XCTAssertLessThanOrEqual(edge, app.element("detail.core").frame.minY)
        }
        for tab in ["tab.build", "tab.designs", "tab.hub", "tab.lab", "tab.skills"] {
            if tab != "tab.build" { app.go(tab) }
            XCTAssertTrue(app.buttons[tab].isSelected)
            app.go(tab)
            XCTAssertFalse(app.buttons[tab].isSelected)
            app.show("picture", "overclock")
        }
    }

    // @spec CLI-LAY-018
    func testDesignsUseTheSameTwoColumns() {
        let app = scenario("longBuild")
        app.go("tab.designs")
        for (filter, prefix) in [("open", "buy."), ("open", "closed."), ("built", "built.")] {
            app.go("designs." + filter)
            let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            XCTAssertTrue(appears(tiles.element(boundBy: 1), within: 4), filter)
            XCTAssertLessThan(tiles.element(boundBy: 0).frame.maxX, tiles.element(boundBy: 1).frame.minX, filter)
        }
    }

    // @spec CLI-LAY-019, CLI-LAY-021, CLI-UI-117
    func testRunningOverclockKeepsControlsStill() {
        let app = launch()
        let stage = app.buttons["stage"].frame, boost = app.buttons["overclock"]
        app.go("overclock")
        app.disabled("overclock")
        boost.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(app.buttons["stage"].frame, stage)
        app.absent("status", "refusal")
        app.go("tab.build")
        app.disabled("overclock")
        app.terminate()
        let fresh = launch()
        fresh.go("tab.build", "overclock")
        fresh.disabled("overclock")
        fresh.go("tab.build")
        fresh.disabled("overclock")
    }

    // @spec CLI-NAV-004, CLI-NAV-009, CLI-TREE-006, CLI-UI-082
    func testLockedDestinationsExplainOnlyTheReachablePrerequisite() {
        let app = launch()
        for tab in ["lab", "skills"] {
            app.go("tab." + tab)
            app.absent("tree.next", "skill.dense", "research.lowPower", "branch.automation")
            app.show("prerequisite")
            XCTAssertFalse(app.element("prerequisite").label.isEmpty)
            app.go("prerequisite")
            XCTAssertTrue(app.buttons["stage"].isHittable)
            app.show("progress")
        }
    }

    // @spec CLI-NAV-006, CLI-NAV-007, CLI-NAV-008, CLI-NAV-012, CLI-LAY-006, CLI-LAY-009, CLI-LAY-014, CLI-BUY-005, CLI-BUY-006
    func testEverySectionRemembersItsOwnReadingPosition() throws {
        let app = scenario("longBuild", largestText)
        app.go("tab.build", "section.power", "batch", "batch.max")
        let row = bring("buy.capacitor", in: app)
        let y = settledTop(row)
        for id in ["section.power", "cycles", "rate", "portrait", "tab.build"] {
            XCTAssertTrue(app.element(id).isHittable, id)
        }
        app.go("tab.designs", "designs.built")
        app.absent("batch", "batch.max")
        let built = bring("built.bus", in: app).frame.minY
        app.go("designs.open", "designs.built")
        XCTAssertEqual(app.element("built.bus").frame.minY, built, accuracy: 2)
        app.go("tab.lab", "tab.designs")
        XCTAssertTrue(app.buttons["designs.built"].isSelected)
        app.go("tab.build")
        XCTAssertTrue(app.buttons["section.power"].isSelected)
        app.go("tab.build", "tab.build")
        XCTAssertEqual(settledTop(row), y, accuracy: 2)
        XCUIDevice.shared.press(.home)
        app.activate()
        app.says("batch", "Max")
        XCTAssertEqual(settledTop(row), y, accuracy: 2)
        try audit(app, for: [.dynamicType, .textClipped])
    }

    // A short phone in landscape and a wide tablet are separate runs of this test.
    // @spec CLI-LAY-001, CLI-LAY-002, CLI-LAY-007, CLI-LAY-015, CLI-LAY-016, CLI-NAV-021, CLI-NAV-022, CLI-UI-111
    func testRotationPreservesSelectionAndDoesNotSpend() {
        let app = scenario("frozenServer")
        let portrait = app.images["picture"].frame.height
        let initial = app.element("cycles").label
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let settled = NSPredicate { _,_ in
            MainActor.assumeIsolated { app.frame.width > app.frame.height && app.images["picture"].frame.height < app.frame.height }
        }
        let rotated = XCTNSPredicateExpectation(predicate:settled,object:nil)
        XCTAssertEqual(XCTWaiter.wait(for:[rotated],timeout:5),.completed)
        let tablet = app.frame.height >= 700
        if !tablet { XCTAssertLessThan(app.images["picture"].frame.height, portrait) }
        app.go("tab.lab")
        app.show("start.lowPower")
        if tablet {
            app.show("picture", "lab.shortcut")
            XCTAssertFalse(app.images["picture"].frame.intersects(app.element("start.lowPower").frame))
            app.go("lab.shortcut")
        } else { app.absent("picture") }
        app.show("start.lowPower")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "cycles").count, 1)
        XCTAssertEqual(app.element("cycles").label, initial)
        XCUIDevice.shared.orientation = .portrait
        app.show("start.lowPower")
        XCTAssertEqual(app.element("cycles").label, initial)
    }

    // @spec CLI-NAV-023, CLI-NAV-024, CLI-NAV-025, CLI-NAV-028, CLI-NAV-031, CLI-TIME-011, CLI-BUY-024, CLI-BUY-025, CLI-UI-057
    func testReturnLinksFollowAnAutomaticallyInstalledDesign() throws {
        let app = scenario("cappedReturnWithNewCopper")
        app.says("return.summary", "Cycles", "Operations")
        app.says("return.coolers", "too hot", "Coolers")
        XCTAssertTrue(app.buttons["continue"].wait(for: \.isHittable, toEqual: true, timeout: 4))
        // The dimmed game stays visible, but only the window accepts input.
        XCTAssertEqual(app.buttons["continue"].frame.midX, app.frame.midX, accuracy: 2)
        for id in ["overclock", "tab.build", "portrait"] { XCTAssertFalse(app.buttons[id].exists && app.buttons[id].isHittable, id) }
        try audit(app)
        XCTAssertTrue(app.buttons["continue"].isHittable)
        app.absent("return.report", "return.active")
        app.go("continue")
        XCTAssertTrue(app.element("return.summary").waitForNonExistence(timeout: 4))
        app.show("overclock")
        app.go("tab.build", "tab.build")
        app.absent("continue", "return.summary")
        app.go("return.clock")
        app.show("return.summary", "continue")
        app.absent("return.active", "return.report")
        app.go("return.copper")
        XCTAssertTrue(app.buttons["designs.built"].isSelected)
        app.says("built.copper", "New")
        app.go("tab.build", "tab.designs")
        XCTAssertFalse(app.element("built.copper").label.contains("New"))
    }

    // @spec CLI-UI-005, CLI-NAV-023, CLI-NAV-024, CLI-NAV-031
    func testReturnDialogAtLargestTypeKeepsContinueReachable() {
        let app = scenario("cappedReturnWithNewCopper", largestText)
        XCTAssertTrue(app.buttons["continue"].isHittable)
        app.go("continue")
        app.absent("continue", "return.summary")
        app.show("return.clock")
    }

    // @spec CLI-NAV-023, CLI-NAV-024, CLI-NAV-031
    func testOneWelcomePerMinuteLongAbsenceAndNoneForShorterBreaks() {
        let app = scenario("returnBoundary")
        app.absent("return.summary", "return.report")
        for _ in 0..<2 {
            XCUIDevice.shared.press(.home)
            app.activate()
            app.show("return.summary")
            let credits = app.element("return.summary").label
            XCTAssertTrue(credits.contains("Cycles"))
            app.absent("return.coolers")
            app.go("continue")
            XCTAssertTrue(app.buttons["overclock"].wait(for: \.isHittable, toEqual: true, timeout: 5))
            app.show("return.clock")
        }
    }

    // @spec CLI-NAV-010, CLI-NAV-017
    func testRemovedLinkExplainsTheChangeAtItsCaller() {
        let app = scenario("removeCopperOnReportLink")
        app.go("return.copper")
        app.show("return.summary", "target.changed", "continue")
    }

    // @spec CLI-NAV-013, CLI-NAV-014, CLI-NAV-015, CLI-NAV-016, CLI-NAV-030, CLI-UI-039
    func testReplacementCatalogKeepsSurvivingAnchorsThenFallsBackInOrder() {
        // On successive foregrounds the fake server unlocks a row, removes the middle
        // anchor (between supply and cooler), then rolls back to the first stage.
        let app = scenario("powerCatalogRevisions", largestText)
        app.go("tab.build", "section.power")
        _ = bring("buy.regulator", in: app)
        for target in ["buy.regulator", "buy.cooler", "buy.core"] {
            XCUIDevice.shared.press(.home)
            app.activate()
            app.show(target)
            if target == "buy.cooler" {
                XCTAssertTrue(app.element("buy.regulator").waitForNonExistence(timeout:3))
            }
            XCTAssertTrue(app.element(target).wait(for:\.isHittable,toEqual:true,timeout:3),target)
            XCTAssertTrue(app.buttons["tab.build"].isSelected)
        }
        app.absent("section.power")
    }
}

@MainActor final class BuildJourneyTests: XCTestCase {
    // @spec CLI-BUY-001, CLI-BUY-002, CLI-BUY-003, CLI-BUY-004, CLI-BUY-017
    func testInspectingABatchIsFreeAndPriceIsTheOnlyPurchaseControl() {
        let app = scenario("frozenOverclock")
        app.go("tab.build", "section.compute", "batch.10")
        let before = app.element("cycles").label
        app.says("buy.core", "10", "Cycles", "×")
        app.says("detail.core", "Operations")
        app.go("detail.core")
        app.show("exact", "contribution", "milestone", "effect")
        app.go("back")
        XCTAssertEqual(app.element("cycles").label, before)
        let owned = app.element("owned.core").label
        app.go("buy.core")
        XCTAssertNotEqual(app.element("cycles").label, before)
        XCTAssertNotEqual(app.element("owned.core").label, owned)
        XCTAssertTrue(app.element("cycles").isHittable)
    }

    // @spec CLI-BUY-010, CLI-BUY-011, CLI-BUY-016, CLI-BUY-022
    func testLongPressCannotAuthorizeADifferentOffer() {
        for change in ["price", "target", "count", "expiry", "gainBelowDisplayPrecision", "eligibility"] {
            let app = scenario("changeDuringPress." + change)
            app.go("tab.build", "section.compute")
            let before = app.element("owned.core").label
            let price = app.element("buy.core"), y = price.frame.midY
            price.press(forDuration: 1)
            app.show("offer.changed")
            XCTAssertEqual(app.element("owned.core").label, before)
            XCTAssertEqual(price.frame.midY, y, accuracy: 1)
            app.terminate()
        }
    }

    // @spec CLI-BUY-012, CLI-BUY-026
    func testEveryQuickTapBuys() {
        let app = scenario("longBuild")
        app.go("tab.build", "section.compute")
        let owned = { () -> Int in Int(app.element("owned.core").label.filter(\.isNumber)) ?? -1 }, before = owned()
        // XCUITest sends the second of these taps 33 ms after the first, sooner than a finger can, and iOS may drop it. The others come 50 to 120 ms apart.
        app.element("buy.core").tap(withNumberOfTaps: 10, numberOfTouches: 1)
        let bought = expectation(for: NSPredicate { _, _ in owned() >= before + 9 }, evaluatedWith: nil)
        wait(for: [bought], timeout: 5)
        XCTAssertFalse(app.element("offer.changed").exists)
    }

    // @spec CLI-BUY-007, CLI-BUY-012, CLI-BUY-013, CLI-BUY-014, CLI-BUY-015, CLI-BUY-023
    func testDoubleTapCannotLandOnTheNextDesign() {
        let app = scenario("oneOpenSlowCommit")
        app.go("tab.designs", "designs.open")
        app.says("buy.copper", "Cycles")
        let button = app.element("buy.copper"), frame = button.frame
        button.doubleTap()
        app.disabled("buy.copper")
        app.show("installed.copper")
        XCTAssertEqual(app.element("installed.copper").frame.midY, frame.midY, accuracy: 1)
        XCTAssertEqual(app.element("installed.copper").frame.minY, frame.minY, accuracy: 1)
        app.go("detail.copper", "back")
        app.show("installed.copper")
        // The fixture makes another entry available on the next foreground.
        XCUIDevice.shared.press(.home)
        app.activate()
        app.show("buy.trench")
        // iOS may still be growing the app back from its icon.
        XCTAssertEqual(settledTop(app.element("installed.copper")), frame.minY, accuracy: 1)
        XCTAssertFalse(app.element("buy.trench").frame.intersects(app.element("installed.copper").frame))
        app.go("designs.built", "designs.open")
        app.absent("installed.copper")
    }

    // @spec CLI-BUY-008, CLI-BUY-009, CLI-BUY-020, CLI-NAV-009, CLI-UI-054
    func testShortageOpensThePartWithoutBuyingIt() {
        let app = launch()
        app.go("tab.designs", "designs.open")
        app.says("closed.copper", "core", "4", "1", "3")
        app.show("effect.copper")
        app.go("shortage.copper.core")
        XCTAssertTrue(app.element("buy.core").isHittable)
        app.says("owned.core", "1")
    }

    // @spec CLI-BUY-019, CLI-SET-007
    func testWriteFailureBelongsToThePurchasableRow() {
        let app = scenario("failFirstBuyCommit")
        app.go("tab.build")
        let before = app.element("buy.memory").frame
        app.go("buy.core")
        app.show("error.core", "save.warning", "retry.core")
        XCTAssertEqual(app.element("buy.memory").frame, before)
        app.go("tab.lab")
        app.show("save.warning")
        app.go("tab.build", "retry.core")
        app.says("owned.core", "2")
        app.absent("error.core")
    }
}

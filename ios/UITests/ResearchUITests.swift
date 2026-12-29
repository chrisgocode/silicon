import XCTest

@MainActor final class LabAndSkillsJourneyTests: XCTestCase {
    // Both jobs finish together, with Parallelism started first. The fixture
    // advances the clock on foreground, holding the simulation reply at zero.
    // @spec CLI-LAB-001, CLI-LAB-002, CLI-LAB-003, CLI-LAB-005, CLI-LAB-006, CLI-LAB-008, CLI-PIC-061, CLI-UI-022
    func testTheFirstFinishingJobAndAnInspectedProjectShareTheSimulationClock() {
        let app = scenario("tiedJobs", ["-uiTestReduceMotion", "YES"])
        app.says("lab.shortcut", "Parallelism", "5", "0 free")
        app.go("lab.shortcut")
        app.show("plan.summary", "job.parallelism.5", "job.lithography.1")
        app.says("lab.capacity", "2", "0 free")
        app.says("lab.scene", "still")
        let balance = app.element("cycles").label
        app.show("effect.parallelism", "time.parallelism")
        app.disabled("start.parallelism")
        app.says("start.parallelism", "level 6", "busy")
        app.element("start.parallelism").tap()
        XCTAssertEqual(app.element("cycles").label, balance)
        XCUIDevice.shared.press(.home)
        app.activate()
        let due = app.staticTexts.matching(NSPredicate(format:"identifier == 'job.parallelism.5' AND label CONTAINS '0 sec'")).firstMatch
        XCTAssertTrue(appears(due,within:3),app.element("job.parallelism.5").label)
        app.says("job.parallelism.5", "0 sec")
        app.disabled("start.parallelism")
        XCTAssertTrue(app.element("job.parallelism.5").waitForNonExistence(timeout: 8))
        app.says("lab.capacity", "2 free")
        app.says("level.parallelism", "5")
        XCTAssertTrue(app.element("start.parallelism").isEnabled)
    }

    // @spec CLI-LAB-007, CLI-UI-103, CLI-LAY-019
    func testAChangedDurationInvalidatesStartEvenAtTheSamePrice() {
        let app = scenario("durationChangesOnPress")
        app.go("tab.lab")
        app.show("start.parallelism")
        let cost = app.element("start.parallelism").label, old = app.element("time.parallelism").label
        app.element("start.parallelism").press(forDuration: 1)
        app.show("offer.changed")
        XCTAssertEqual(app.element("start.parallelism").label, cost)
        XCTAssertNotEqual(app.element("time.parallelism").label, old)
        app.absent("job.parallelism.5")
        let row = app.element("start.lowPower"), y = settledTop(row)
        app.go("start.parallelism")
        app.show("job.parallelism.5")
        XCTAssertEqual(settledTop(row), y, accuracy: 1)
    }

    // @spec CLI-LAB-010, CLI-LAB-011, CLI-LAB-012, CLI-EDIT-011, CLI-EDIT-028, CLI-EDIT-005
    func testPlanRemainsExplicitWhenAvailableProjectsChange() {
        let app = scenario("planEligibilityChanges")
        app.go("tab.lab")
        app.show("plan.edit", "slot.1")
        app.go("plan.edit")
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'plan.row.'"))
        let ids = rows.allElementsBoundByIndex.map(\.identifier)
        app.go("plan.earlier.lowPower")
        XCTAssertNotEqual(rows.allElementsBoundByIndex.map(\.identifier), ids)
        let row = app.element("plan.row.parallelism"), y = settledTop(row)
        XCUIDevice.shared.press(.home)
        app.activate()
        app.show("invalid.lowPower")
        XCTAssertEqual(settledTop(row), y, accuracy: 1)
        app.absent("plan.row.newProject")
        app.disabled("plan.save")
        app.go("plan.reload")
        XCTAssertEqual(rows.allElementsBoundByIndex.map(\.identifier), ids.filter { $0 != "plan.row.lowPower" })
    }

    // @spec CLI-TREE-001, CLI-TREE-002, CLI-TREE-003, CLI-TREE-004, CLI-TREE-005
    func testOlderRulesStayPlayableUntilSyncSuppliesSkills() {
        for version in 1...3 {
            let app = scenario("oldRules.\(version)")
            app.go("tab.skills")
            app.says("skills.rules", "newer game rules", "offline")
            app.absent("tree.board", "tree.next", "skill.dense", "skills.update")
            app.go("tab.build", "tab.skills")
            app.show("skills.rules")
            app.go("skills.sync")
            app.show("tree.board")
            XCTAssertTrue(app.buttons["tab.skills"].isSelected)
            app.absent("skills.rules")
            app.terminate()
        }
        let app = scenario("incompatibleBuild")
        app.go("tab.skills")
        app.show("skills.update")
        app.absent("skills.sync", "tree.board")
    }

    // @spec CLI-UI-081, CLI-UI-083, CLI-UI-084, CLI-UI-085, CLI-UI-087
    func testSkillTabSeparatesNewInsightsFromAffordability() {
        let app = scenario("threeInsights")
        let tab = app.buttons["tab.skills"]
        XCTAssertEqual(tab.value as? String, "3 Insights. Can learn. New")
        app.go("tab.skills")
        app.show("tree.board", "count.efficiency")
        app.go("tab.skills")
        XCTAssertEqual(tab.value as? String, "3 Insights. Can learn")
        app.go("tab.skills", "skill.dense", "learn.dense")
        app.says("insights", "1 Insight")
        XCTAssertEqual(tab.value as? String, "1 Insight")
    }

    // @spec CLI-TREE-007, CLI-TREE-010, CLI-TREE-011, CLI-TREE-012, CLI-TREE-017, CLI-NAV-006, CLI-UI-087
    func testBoardInspectionNeverSpendsAndPrerequisiteLinksOnlySelect() {
        let app = scenario("boardFits")
        app.go("tab.skills")
        app.show("tree.board", "tree.processor", "skill.dense", "skill.longBurst", "skill.labs", "skill.orders")
        let initial = app.element("insights").label
        app.go("skill.dense")
        let y = app.element("skill.detail").frame.minY
        app.go("skill.wide")
        XCTAssertEqual(app.element("skill.detail").frame.minY, y, accuracy: 1)
        app.go("prerequisite.dense")
        XCTAssertTrue(app.element("skill.dense").isSelected)
        app.go("tab.lab", "tab.skills")
        XCTAssertTrue(app.element("skill.dense").isSelected)
        XCTAssertEqual(app.element("insights").label, initial)
    }

    // @spec CLI-TREE-009, CLI-TREE-013, CLI-TREE-014, CLI-UI-086
    func testLearningInTheListUpdatesOtherBranches() {
        let app = scenario("threeInsights", largestText)
        app.go("tab.skills")
        app.absent("tree.board")
        app.go("skill.dense", "learn.dense")
        app.says("insights", "1 Insight")
        app.go("branch.efficiency", "skill.longBurst")
        app.says("skill.detail", "1 Insight missing")
    }

    // @spec CLI-TREE-020, CLI-UI-091
    func testTheForfeitedSkillIsPartOfTheQuote() {
        let app = scenario("replaceSiblingDuringConfirmation")
        app.go("tab.skills", "skill.twin", "learn.twin")
        app.says("fork.summary", "Perfect scaling", "4")
        let balance = app.element("insights").label
        app.element("fork.confirm").press(forDuration: 1)
        app.show("offer.changed")
        XCTAssertEqual(app.element("insights").label, balance)
        app.absent("fork.confirm")
    }

    // @spec CLI-UI-092, CLI-UI-093, CLI-UI-094, CLI-UI-096, CLI-UI-122, CLI-TREE-013
    func testTheOtherEndOfABranchIsSwappedOnItsCard() {
        let app = scenario("swapEnds")
        app.go("tab.skills", "skill.twin")
        app.show("learned.twin")
        app.go("skill.scaling")
        app.says("skill.detail", "Can replace Twin machine")
        let balance = app.element("insights").label
        app.go("swap.scaling")
        app.says("fork.summary", "Free", "Next swap at Supercomputer")
        app.go("cancel", "skill.twin")
        app.show("learned.twin")
        app.go("skill.scaling", "swap.scaling", "fork.confirm")
        app.show("learned.scaling")
        XCTAssertEqual(app.element("insights").label, balance)
        app.go("skill.twin")
        app.says("skill.detail", "Next swap at Supercomputer")
        XCTAssertFalse(app.element("swap.twin").isEnabled)
    }

    // @spec CLI-TREE-019
    func testAChangedSwapCannotSpendTheOldConfirmation() {
        let app = scenario("swapTakenOnConfirm")
        app.go("tab.skills", "skill.scaling", "swap.scaling", "fork.confirm")
        app.show("offer.changed")
        app.go("skill.twin")
        app.show("learned.twin")
    }
}

@MainActor final class OrderJourneyTests: XCTestCase {
    // @spec CLI-EDIT-001, CLI-EDIT-002, CLI-EDIT-003, CLI-EDIT-004, CLI-EDIT-009, CLI-EDIT-019, CLI-EDIT-021, CLI-EDIT-025
    func testKeepEditingDoesNotAuthorizeOrdersDuringAnAbsence() {
        let app = scenario("ordersOffHourAway")
        app.go("tab.skills", "orders.edit", "orders.parts", "tab.skills")
        app.show("keepEditing", "discard")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.element("keepEditing").wait(for:\.isHittable,toEqual:true,timeout:3))
        // The return window stands in front of the tab that was left.
        app.go("keepEditing")
        app.says("return.orders", "off")
        app.show("return.summary", "orders.skipped")
        app.go("continue")
        app.show("orders.parts")
        XCTAssertEqual(app.element("orders.parts").value as? String, "1")
        XCUIDevice.shared.press(.home)
        app.activate()
        app.go("continue")
        XCTAssertTrue(app.element("tab.build").wait(for:\.isHittable,toEqual:true,timeout:3))
        app.go("tab.build", "discard")
        XCTAssertTrue(app.buttons["tab.build"].isSelected)
        app.go("tab.skills", "orders.edit")
        XCTAssertEqual(app.element("orders.parts").value as? String, "0")
    }

    // @spec CLI-EDIT-013, CLI-EDIT-022, CLI-EDIT-023, CLI-EDIT-026
    func testReviewAppliesAllFourValuesOnlyAgainstTheDisplayedBase() {
        let app = scenario("twiceReplacedOrders")
        app.go("tab.skills", "orders.edit", "orders.parts", "orders.keep.2500")
        app.says("orders.reserve", "25")
        // The two remote changes arrive during Done and the first Apply, respectively.
        app.go("orders.done")
        app.says("orders.current", "10")
        app.says("orders.proposed", "25")
        app.show("discard")
        app.go("orders.apply")
        app.says("orders.current", "75")
        app.go("orders.apply")
        app.show("orders.edit")
        app.resumeSave()
        app.go("tab.skills", "orders.edit")
        app.says("orders.reserve", "25")
        for (id, value) in [("parts", "1"), ("upgrades", "0"), ("designs", "0")] {
            XCTAssertEqual(app.element("orders." + id).value as? String, value)
        }
    }

    // @spec CLI-EDIT-006, CLI-EDIT-007, CLI-EDIT-024, CLI-EDIT-027
    func testNavigationWaitsForTheWriteAndFailureLeavesTheDraftEditable() {
        let app = scenario("slowFirstOrderWriteFails")
        app.go("tab.skills", "orders.edit", "orders.parts", "orders.done")
        app.disabled("orders.done")
        app.absent("discard")
        app.go("tab.build")
        app.show("orders.error", "orders.retry")
        XCTAssertTrue(app.element("tab.skills").isSelected)
        XCTAssertEqual(app.element("orders.parts").value as? String, "1")
        app.go("orders.retry")
        app.resumeSave()
        app.go("tab.skills", "orders.edit")
        XCTAssertEqual(app.element("orders.parts").value as? String, "1")
    }
}

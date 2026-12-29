import XCTest

@MainActor final class SettingsJourneyTests: XCTestCase {
    // @spec CLI-SET-001, CLI-SET-002, CLI-SET-003, CLI-SET-016
    func testSystemMotionOverridePreservesMyChoices() {
        let app = launch(["-uiTestReduceMotion", "YES"])
        app.go("portrait")
        app.show("account", "messages")
        app.absent("measure")
        app.show("motion.system")
        XCTAssertEqual(app.element("motion").value as? String, "0")
        app.go("wifiOnly")
        XCTAssertEqual(app.element("wifiOnly").value as? String, "1")
        app.go("back")
        app.says("picture", "still")
        app.resumeSave()
        app.go("portrait")
        app.absent("motion.system")
        XCTAssertEqual(app.element("motion").value as? String, "0")
        XCTAssertEqual(app.element("wifiOnly").value as? String, "1")
    }

    // @spec CLI-SET-004, CLI-SET-005, CLI-SET-006, CLI-SET-008, CLI-SET-009, CLI-SET-010, CLI-ACCT-003
    func testAccountAttentionNeverPutsDestructiveControlsOnPlayTabs() {
        let app = scenario("signedInUnsentAccountWarning")
        app.absent("account.delete", "local.erase")
        app.go("reviewAccount")
        app.says("activeMachine", "Machine 1")
        app.says("syncState", "Saved on this device")
        app.show("syncNow", "account.signOut", "machines", "archives")
        app.go("machines")
        app.says("machine.1", "Machine 1", "Server", "last played")
        app.go("back")
        app.go("account.signOut")
        app.says("consequences", "device", "cloud", "unsent")
        app.says("confirm", "Sign out")
        app.go("cancel")
        app.says("activeMachine", "Machine 1")
        app.absent("account.delete", "local.erase")
        app.go("account.remove")
        for (action, name) in [("local.erase", "Erase Machine 1"), ("account.delete", "Delete account")] {
            app.go(action)
            app.says("consequences", "cloud", "unsent")
            app.says("confirm", name)
            app.go("cancel")
            app.show(action)
        }
    }

    // @spec CLI-NAV-018, CLI-NAV-019, CLI-NAV-020, CLI-UI-111
    func testSwitchDoesNotLeakOldIdentityOrResurrectDiscardedEdits() {
        let app = scenario("firstSwitchFailsThenSucceeds")
        app.go("tab.build", "section.power", "batch.max", "portrait", "profile.edit", "name.clear")
        app.textFields["name"].tap()
        app.textFields["name"].typeText("Discard me")
        app.go("back", "discard", "account", "machines", "machine.2", "switch.confirm")
        app.show("switch.failed")
        app.go("back", "back")
        app.says("profile.name", "Ada")
        app.go("back")
        XCTAssertTrue(app.buttons["section.power"].isSelected && app.buttons["batch.max"].isSelected)
        app.go("portrait", "account", "machines", "machine.2", "switch.confirm")
        app.show("switch.loading")
        app.absent("profile.name", "rate", "cycles", "buy.supply")
        XCTAssertFalse(app.staticTexts["Ada"].exists)
        app.show("picture")
        XCTAssertTrue(app.buttons["stage"].isHittable)
        app.go("portrait")
        app.says("profile.name", "Grace")
        app.go("back", "tab.build")
        XCTAssertTrue(app.buttons["batch.1"].isSelected)
    }

    // @spec CLI-DEL-004, CLI-DEL-008, CLI-DEL-012, CLI-DEL-016, CLI-SET-014
    func testLateDeletionBelongsToTheOriginalPlayerOnly() {
        let app = scenario("receiptForOtherPlayerOnForeground")
        app.go("tab.build", "section.memory")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["portrait"].wait(for:\.isHittable,toEqual:true,timeout:3))
        app.absent("account.closed", "local.erase", "deletion.status")
        XCTAssertTrue(app.buttons["section.memory"].isSelected)
        app.go("portrait", "account", "machines", "machine.1", "switch.confirm")
        app.go("portrait", "account")
        app.show("deletion.status", "account.remove")
        app.absent("syncNow", "account.delete", "account.signOut", "account.link")
        XCTAssertFalse(app.debugDescription.contains("fixture-status-secret"))
        app.go("account.remove")
        app.absent("account.delete")
        app.go("local.erase")
        app.says("confirm", "Erase", "Machine 1")
    }
}

@MainActor final class SaveJourneyTests: XCTestCase {
    // @spec CLI-REV-003, CLI-REV-020, CLI-REV-022, CLI-REV-024, CLI-REV-025
    func testDuplicateNamesAndAReplacedComparison() {
        let app = scenario("sameDeviceNamesWithdrawThenResolve")
        for tab in ["build", "lab", "skills", "skills"] {
            app.go("tab." + tab)
            app.show("review")
        }
        app.go("review")
        app.says("keep.cloud", "cloud", "iPhone")
        app.says("keep.proposed", "proposed", "iPhone")
        app.says("keep.bounded", "adjusted", "iPhone")
        app.show("recheck")
        app.absent("lastSync", "purchase.details")
        app.go("recheck")
        app.show("comparison.changed")
        app.absent("keep.cloud", "keep.proposed", "keep.bounded")
        XCUIDevice.shared.press(.home)
        app.activate()
        app.says("resolved", "recoverable")
        app.absent("review")
    }

    // @spec CLI-REV-026, CLI-SET-015
    func testReviewFailureCanBeRetriedOrPostponed() {
        let app = scenario("firstComparisonUnavailable")
        app.go("review")
        app.show("review.error", "review.retry", "decideLater")
        app.go("decideLater", "tab.build", "review")
        app.show("keep.cloud")
    }

    // @spec CLI-REV-027, CLI-REV-028, CLI-REV-029, CLI-REV-030, CLI-REV-031, CLI-REV-032
    func testPartialArchiveLoadDoesNotMeanEmptyOrReady() {
        let app = scenario("archivesOfflineThenPageTwoFails")
        app.go("portrait", "account", "archives")
        app.show("local.empty")
        app.says("remote.unavailable", "Wi-Fi")
        app.absent("archives.empty")
        XCUIDevice.shared.press(.home)
        app.activate()
        app.show("remote.checking")
        app.show("remote.incomplete", "remote.retry")
        app.says("archive.1", "last checked")
        app.disabled("restore.1")
        app.absent("archives.empty")
        app.go("remote.retry")
        app.show("archive.2")
        XCTAssertTrue(app.element("restore.1").isEnabled)
        app.absent("remote.incomplete", "archives.empty")
    }

    // @spec CLI-REV-019, CLI-REV-036
    func testRecoveryHoldKeepsLocalCopiesInspectable() {
        let app = scenario("serverRecoveryHold")
        app.show("recovery")
        app.absent("review")
        app.go("portrait", "account", "archives")
        app.show("local.1")
        app.disabled("local.restore.1")
        app.absent("restore.confirm")
        app.go("back", "back", "back", "recovery")
        app.show("recovery.options")
    }

    // @spec CLI-ARCH-002, CLI-ARCH-005, CLI-ARCH-010, CLI-ARCH-012, CLI-SET-013, CLI-SET-014, CLI-PROF-004
    func testRestoreWaitsForBothPendingOperationsAndPreservesTheCard() {
        let app = scenario("slowUploadThenSlowRestore")
        app.go("portrait")
        app.says("profile.name", "Ada")
        app.go("profile.showStage")
        app.says("profile.stage", "Server")
        app.go("account", "archives", "restore.1")
        app.show("upload.pending")
        app.absent("restore.confirm")
        app.show("restore.confirm")
        app.says("restore.summary", "Server", "Adder", "90 days")
        app.says("restore.confirm", "Restore", "Adder")
        app.go("restore.confirm")
        app.show("restore.pending")
        app.absent("restore.confirm", "restore.success")
        app.show("restore.success")
        app.resumeSave()
        app.go("portrait")
        app.says("profile.name", "Ada")
        app.says("profile.stage", "Adder")
        app.absent("profile.lockedTotal")
    }
}

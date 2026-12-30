import XCTest

@MainActor final class ProfileJourneyTests: XCTestCase {
    // @spec CLI-PROF-001, CLI-PROF-002, CLI-PROF-003, CLI-PROF-005, CLI-LAY-004, CLI-LAY-017, CLI-NAV-011
    func testOnePortraitReturnsToEveryCallerOffline() throws {
        let app = launch()
        for tab in ["machine", "build", "lab", "skills"] {
            if tab != "machine" { app.go("tab." + tab) }
            XCTAssertEqual(app.buttons["portrait"].label, "Player profile and settings")
            app.go("portrait")
            app.show("profile.edit", "messages", "account", "motion", "profile.portrait")
            app.says("profile.name", "Guest")
            app.absent("profile.title")
            app.behind("cycles", "rate", "tab.build", "buy.core")
            if tab == "machine" { try audit(app) }
            app.go("back")
            if tab == "machine" { app.show("stage") } else { XCTAssertTrue(app.buttons["tab." + tab].isSelected) }
        }
    }

    // The fixture starts with a second local player named **Ada**. A duplicate is legal.
    // @spec CLI-PROF-006, CLI-PROF-007, CLI-PROF-008, CLI-PROF-010, CLI-PROF-011, CLI-PROF-012, CLI-LAY-010, CLI-EDIT-010
    func testDraftIsPrivateUntilSavedAndSurvivesOnlyAfterCommit() {
        let app = scenario("duplicateNameFrozenClock", largestText)
        let rate = app.element("rate").label, money = app.element("cycles").label
        app.go("portrait", "profile.edit", "name.clear")
        app.textFields["name"].tap()
        app.textFields["name"].typeText("Unsaved")
        app.says("draft.name", "Unsaved")
        app.resumeSave()
        app.go("portrait")
        app.says("profile.name", "Guest")
        app.go("profile.edit", "portrait.2", "title.1", "name.clear")
        let field = app.textFields["name"]
        field.tap()
        field.typeText("\u{2002}**Ada**\u{00a0}")
        app.show("draft.portrait.2", "draft.title.1")
        XCTAssertTrue(field.isHittable && app.element("profile.save").isHittable)
        if app.keyboards.count > 0 {
            XCTAssertLessThanOrEqual(app.element("profile.save").frame.maxY, app.keyboards.firstMatch.frame.minY)
        }
        app.go("profile.save")
        app.says("profile.saved", "this device")
        app.resumeSave()
        XCTAssertEqual(app.element("rate").label, rate)
        XCTAssertEqual(app.element("cycles").label, money)
        app.go("portrait")
        XCTAssertEqual(app.element("profile.name").label, "**Ada**")
        app.show("profile.portrait.2", "profile.title.1")
    }

    // @spec CLI-LAY-019, CLI-LAY-020, CLI-PROF-009, CLI-EDIT-002, CLI-EDIT-003, CLI-EDIT-004
    func testNameValidationDoesNotMovePortraitChoices() {
        let app = launch()
        app.go("portrait", "profile.edit")
        let before = app.element("portrait.0").frame
        app.go("name.clear")
        app.show("name.error")
        app.disabled("profile.save")
        XCTAssertEqual(app.element("portrait.0").frame, before)
        // The question is the game's own, not Apple's sheet.
        app.go("back")
        app.show("keepEditing", "discard")
        XCTAssertEqual(app.sheets.count, 0)
        app.go("keepEditing")
        app.disabled("profile.save")
        app.go("back", "discard")
        app.show("profile.edit")
    }

    // Seed draft text through the input binding, since the software keyboard cannot
    // type every Unicode control. No filtering or validation belongs in the fixture.
    // @spec CLI-PROF-008, CLI-PROF-009, CLI-PROF-018
    func testNameBoundariesPreserveTheInput() {
        let joined = "👩🏾‍💻", valid = String(repeating: joined, count: 14)
        let invalid = ["", " \u{2002}", "\u{200B}", "a\nb", "a\u{2029}b", "a\u{1}b", "a\u{202E}b", valid + "x"]
        for name in invalid + [valid] {
            let app = scenario("prefillDraft", ["-uiTestDraft64", Data(name.utf8).base64EncodedString()])
            app.go("portrait", "profile.edit")
            if name == valid {
                app.absent("name.error")
                app.go("profile.save")
                XCTAssertEqual(app.element("profile.name").label, valid)
            } else {
                app.disabled("profile.save")
                app.show("name.error")
                XCTAssertFalse(app.element("name.error").label.isEmpty)
                if !name.isEmpty { XCTAssertEqual(app.textFields["name"].value as? String, name) }
            }
            app.terminate()
        }
    }

    // @spec CLI-PROF-013, CLI-PROF-014, CLI-PROF-015, CLI-PROF-016, CLI-PROF-017, CLI-OWN-009
    func testTheStageIsHiddenByDefaultEvenInTheAccessibilityTree() {
        let app = scenario("adaServer")
        app.go("portrait")
        app.show("profile.name", "profile.portrait.1", "profile.title.1", "profile.stats")
        app.behind("cycles", "rate")
        app.absent("profile.stage", "rank", "share", "invite", "search", "upload", "contact")
        let spoken = app.element("page").descendants(matching: .any).allElementsBoundByIndex.map {
            $0.label + " " + ($0.value as? String ?? "")
        }.joined(separator: " ")
        for secret in ["Server", "owner-secret", "machine-secret", "Insights", "Cycles", "Operations", "Ada@example.org"] {
            XCTAssertFalse(spoken.localizedCaseInsensitiveContains(secret), secret)
        }
        app.go("profile.showStage")
        app.says("profile.stage", "Server")
        app.resumeSave()
        app.go("portrait")
        app.says("profile.stage", "Server")
        app.absent("share", "upload")
    }

    // @spec CLI-OWN-005, CLI-PROF-004
    func testCloudProgressOnANewInstallCannotImportAnotherPortrait() {
        let app = scenario("recoveredServerNewDevice")
        app.go("portrait")
        app.says("profile.name", "Guest")
        app.absent("profile.title", "profile.lockedTotal", "profile.stage")
        app.go("profile.showStage")
        app.says("profile.stage", "Server")
    }

    // @spec CLI-OWN-010, CLI-OWN-011, CLI-OWN-033
    func testDamagedAppearanceDoesNotDamagePlay() {
        let app = scenario("unreadableAppearanceStaleReset")
        app.go("portrait")
        app.show("profile.retry", "profile.reset")
        app.go("profile.reset", "reset.confirm")
        app.show("reset.failed", "profile.retry")
        app.go("back", "tab.build", "buy.core")
        app.says("owned.core", "2")
        app.terminate()
        let fallback = scenario("missingArtUntilRestart")
        fallback.go("portrait")
        fallback.show("profile.defaultPortrait")
        fallback.resumeSave()
        fallback.go("portrait")
        fallback.show("profile.portrait.2")
    }

    // A second editor saves Grace after Ada began editing the same revision.
    // @spec CLI-OWN-012, CLI-OWN-022, CLI-OWN-023
    func testLateSaveCannotOverwriteANewerRevision() {
        let app = scenario("concurrentProfileSave")
        app.go("portrait", "profile.edit", "name.clear")
        app.textFields["name"].tap()
        app.textFields["name"].typeText("First")
        app.go("profile.save")
        app.show("profile.reload", "profile.changed")
        app.disabled("profile.save")
        app.go("profile.reload")
        app.says("draft.name", "Grace")
        app.resumeSave()
        app.go("portrait")
        app.says("profile.name", "Grace")
    }
}

@MainActor final class ProfileOwnershipJourneyTests: XCTestCase {
    // @spec CLI-OWN-013, CLI-OWN-014, CLI-OWN-017, CLI-OWN-018, CLI-OWN-019, CLI-OWN-020, CLI-OWN-030, CLI-OWN-031, CLI-OWN-034
    func testVerifiedMatchesPreserveMachinesAndOfferDistinctPrivateEdits() {
        let app = scenario("twoEditedMatchesThenThirdAndDuplicate")
        app.go("portrait")
        app.says("profile.name", "Ada")
        app.disabled("profile.edit")
        app.go("profile.choose")
        app.says("candidate.1", "Machine 1", "Ada", "Amber", "Engineer", "Stage hidden")
        app.says("candidate.2", "Machine 2", "Grace", "Violet", "Operator", "Stage visible")
        app.go("decideLater", "back", "tab.build", "buy.core")
        app.says("owned.core", "2")
        app.resumeSave()
        app.go("portrait")
        app.says("profile.name", "Ada")
        app.go("profile.choose")
        let candidates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'candidate.'"))
        XCTAssertEqual(candidates.count, 3)
        app.go("candidate.2", "choice.confirm")
        app.resumeSave()
        app.go("portrait")
        app.says("profile.name", "Grace")
        app.absent("profile.choose")
        app.go("account", "machines")
        app.says("machine.1", "Machine 1", "Transistor")
        app.says("machine.2", "Machine 2", "Server")
        app.go("machine.2", "switch.confirm", "portrait")
        app.says("profile.name", "Grace")
        app.says("profile.stage", "Server")
        app.absent("profile.choose")
    }

    // @spec CLI-OWN-015, CLI-OWN-016, CLI-OWN-032, CLI-OWN-035
    func testEqualEditsDefaultsAndIncompleteProof() {
        for (fixture, name, choice) in [("equalThenDifferent", "Ada", true), ("oneEdited", "Grace", false),
                                        ("explicitResetVersusEdit", "Guest", true), ("onlyPreviewEdited", "Guest", false),
                                        ("partlyVerified", "Ada", false)] {
            let app = scenario(fixture)
            app.go("portrait")
            app.says("profile.name", name)
            XCTAssertEqual(app.element("profile.choose").exists, choice)
            if fixture == "onlyPreviewEdited" {
                app.show("profile.stage")
            }
            if fixture == "partlyVerified" { app.absent("candidate.2", "machine.2") }
            if fixture == "equalThenDifferent" {
                app.go("profile.choose")
                XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'candidate.'")).count, 2)
            }
            app.terminate()
        }
    }

    // @spec CLI-OWN-021, CLI-OWN-022, CLI-OWN-025
    func testFailedChoiceAndLateThirdCandidateCannotClearAlternatives() {
        for fault in ["diskFull", "thirdMatch", "erasedMachine"] {
            let app = scenario("choice." + fault)
            app.go("portrait", "profile.choose", "candidate.2", "choice.confirm")
            app.show("choice.changed")
            app.resumeSave()
            app.go("portrait")
            app.says("profile.name", "Ada")
            app.go("profile.choose")
            app.show("candidate.1", "candidate.2")
            if fault == "thirdMatch" { app.show("candidate.3") }
            if fault == "erasedMachine" {
                XCTAssertFalse(app.element("candidate.2").label.contains("Machine 2"))
                app.says("candidate.2", "Grace")
            }
            app.terminate()
        }
    }

    // @spec CLI-OWN-026, CLI-OWN-027, CLI-OWN-028, CLI-OWN-029, CLI-DEL-011, CLI-DEL-014, CLI-EDIT-012
    func testRetirementWinsBothWriteOrdersAndRestart() {
        for ordering in ["beforeSave", "afterSave", "interruptedCleanup", "duplicateReceiptAfterConsolidation"] {
            let app = scenario("deletion." + ordering)
            app.go("portrait", "profile.edit", "name.clear")
            app.textFields["name"].tap()
            app.textFields["name"].typeText("Late")
            app.go("profile.save")
            app.show("account.closed")
            app.absent("profile.retry", "profile.save", "profile.choose")
            app.resumeSave()
            app.go("portrait")
            app.show("profile.defaultPortrait")
            app.absent("profile.choose", "profile.title", "profile.retry")
            app.disabled("profile.edit")
            XCTAssertFalse(app.element("profile.name").label.contains("Late"))
            app.terminate()
        }
    }
}

import XCTest

final class WatchAppUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Drives every tab against a real server for `perf-drive.sh`, which samples the main thread meanwhile.
    func testSpeedDrive() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let url = environment["PERF_SUPABASE_URL"], let key = environment["PERF_SUPABASE_ANON_KEY"] else {
            throw XCTSkip("Only perf-drive.sh runs this")
        }
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestCollectionCount", "12"]
        app.launch()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 8))
        app.terminate()

        app.launchArguments = ["-UITestSkipOnboarding"]
        app.launchEnvironment = ["SUPABASE_URL": url, "SUPABASE_ANON_KEY": key]
        app.launch()
        XCTAssertTrue(tabButton("Wishlist").waitForExistence(timeout: 15))
        sleep(12)
        for _ in 0..<3 {
            for tab in ["Wishlist", "Feed", "Leaderboard", "Profile", "Collection"] {
                tapTab(tab)
                app.swipeUp()
                app.swipeDown()
            }
        }
    }

    /// A scan at real speed that waits 9 s for its answer, so the inspection wait can be sampled.
    func testReelDrive() throws {
        guard ProcessInfo.processInfo.environment["PERF_REEL"] != nil else { throw XCTSkip("Only perf-reel.sh runs this") }
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestRealTime", "-UITestScan", "slow"]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
        app.buttons["add-watch-shutter"].tap()
        captureCaseback()
        sleep(18)
        XCTAssertTrue(app.staticTexts["scan-result-name"].exists)
        XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
    }

    func testOnboardingHookQuestionsAhaPaywallAndCollection() throws {
        app.launchArguments = ["-UITestMode"]
        app.launch()

        completeOnboarding(attachShots: true)

        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["notification-enable"].exists, "Free collectors are never asked about notifications")
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["collection-setup"].exists, "The empty state already asks for the first watch")
        attachScreenshot(named: "collection-after-onboarding")
    }

    func testTourLightsUpEachStopAndEndsOnCollection() throws {
        app.launchArguments = ["-UITestMode", "-UITestTour"]
        app.launch()
        completeOnboarding(attachShots: false)

        let next = app.buttons["tour-next"]
        for (index, title) in [
            "Add a watch", "No watch on you? Search", "See what others wear", "This is you"
        ].enumerated() {
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "Missing tour stop \(title)")
            attachScreenshot(named: "tour-\(index + 1)")
            next.tap()
        }
        XCTAssertTrue(next.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["collection-empty-add"].isHittable)
    }

    func testOnboardingFirstTimerTrialAndReminder() throws {
        app.launchArguments = ["-UITestMode"]
        app.launch()
        XCTAssertTrue(app.buttons["hook-apple"].waitForExistence(timeout: 5))
        app.buttons["hook-apple"].tap()
        tapOption("goal-nextGrail")
        tapOption("brand-Casio / G-Shock")
        XCTAssertTrue(app.staticTexts["brand-insight-title"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-brand-single-render")
        app.buttons["brand-insight-continue"].tap()
        scanSampleWatch { self.attachScreenshot(named: "\($0)-single") }
        tapOption("years-starting")
        let box = app.descendants(matching: .any)["size-box"]
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["size-save"].isEnabled)
        box.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.15)).tap()
        app.buttons["size-save"].tap()
        XCTAssertTrue(app.staticTexts["size-insight-percent"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-size-insight-one")
        app.buttons["size-insight-continue"].tap()
        tapOption("worth-continue")
        tapOption("frequency-rarely")
        tapOption("tracked-save")
        tapOption("price-time-continue")
        tapOption("alerts-continue")
        tapOption("community-continue")
        tapOption("ratings-continue")

        let username = app.textFields["username-field"]
        XCTAssertTrue(username.waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["name-field"].exists, "Apple already shared the name")
        XCTAssertEqual(username.value as? String, "sam.lee")
        username.clearAndType("maya.wrist")
        XCTAssertTrue(app.staticTexts["@maya.wrist is taken. Try another."].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["name-save"].isEnabled)
        attachScreenshot(named: "onboarding-username-taken")
        username.clearAndType("sam.wrist")
        app.buttons["name-save"].tap()
        enterBirthday(year: "1999")
        tapOption("goal-plan-continue")
        XCTAssertTrue(app.staticTexts["Make room for the next grail"].waitForExistence(timeout: 10))
        let trialButton = app.buttons["paywall-start-trial"].frame
        let planCard = app.buttons["paywall-monthly"].frame
        app.buttons["paywall-monthly"].tap()
        XCTAssertEqual(app.buttons["paywall-start-trial"].frame, trialButton, "Switching plans must not move the page")
        XCTAssertEqual(app.buttons["paywall-monthly"].frame.minY, planCard.minY, accuracy: 1)
        attachScreenshot(named: "onboarding-paywall-monthly")
        app.buttons["paywall-start-trial"].tap()

        XCTAssertTrue(app.buttons["notification-enable"].waitForExistence(timeout: 5))
        attachScreenshot(named: "notification-prompt")
        app.buttons["notification-enable"].tap()
        XCTAssertTrue(app.buttons["notification-enable"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-first-timer")
        XCTAssertFalse(app.buttons["collection-setup"].exists, "The empty list already asks for the first watch")
    }

    func testLogWearCountsOnWatchDetailAndPostsToFeed() throws {
        launchDemoCollection()
        app.buttons["collection-log-wear"].tap()
        XCTAssertTrue(app.staticTexts["log-wear-title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["log-wear-next"].isEnabled, "Continue needs a watch")
        let rolexTile = app.buttons["log-wear-watch-Rolex"]
        XCTAssertTrue(rolexTile.waitForExistence(timeout: 5))
        rolexTile.tap()
        XCTAssertTrue(app.buttons["log-wear-next"].isEnabled)
        app.buttons["log-wear-next"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["log-wear-photo-pick"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["log-wear-next"].tap()
        XCTAssertTrue(app.buttons["log-wear-post"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["log-wear-post"].isEnabled, "Posting a wear is allowed even while Feed is locked")
        attachScreenshot(named: "log-wear-feed-locked")
        app.buttons["log-wear-close"].tap()

        XCTAssertTrue(app.staticTexts["log-wear-title"].waitForNonExistence(timeout: 5))

        // The Feed stays locked for the rest of this journey.
        app.buttons["collection-log-wear"].tap()
        XCTAssertTrue(rolexTile.waitForExistence(timeout: 5))
        rolexTile.tap()
        attachScreenshot(named: "log-wear-watch")
        app.buttons["log-wear-next"].tap()
        XCTAssertTrue(app.buttons["log-wear-shutter"].waitForExistence(timeout: 5))
        attachScreenshot(named: "log-wear-photo")
        app.buttons["log-wear-shutter"].tap()
        XCTAssertTrue(app.images["log-wear-photo-preview"].waitForExistence(timeout: 5))
        let post = app.buttons["log-wear-post"]
        XCTAssertTrue(post.waitForExistence(timeout: 5))
        XCTAssertEqual(post.value as? String, "Not checked")
        post.tap()
        XCTAssertEqual(post.value as? String, "Checked")
        attachScreenshot(named: "log-wear-ready")
        let note = app.descendants(matching: .any)["log-wear-note"].firstMatch
        note.tap()
        note.typeText("Rainy commute.")
        attachScreenshot(named: "log-wear-keyboard")
        XCTAssertTrue(app.buttons["log-wear-save"].isHittable, "Save must stay reachable above the keyboard")
        app.buttons["log-wear-save"].tap()
        XCTAssertTrue(app.staticTexts["log-wear-title"].waitForNonExistence(timeout: 5))

        XCTAssertEqual(app.buttons["collection-log-wear"].value as? String, "Today: Submariner")
        attachScreenshot(named: "collection-worn-today")
        app.buttons["collection-log-wear"].tap()
        XCTAssertTrue(rolexTile.waitForExistence(timeout: 5))
        XCTAssertTrue(rolexTile.label.contains("worn today"))
        attachScreenshot(named: "log-wear-worn-today")
        app.buttons["log-wear-close"].tap()

        let rolex = collectionWatchRow("Rolex")
        scrollUntilClearOfTabBar(rolex)
        rolex.tap()
        let wears = app.staticTexts["watch-detail-wears"]
        XCTAssertTrue(wears.waitForExistence(timeout: 5))
        XCTAssertEqual(wears.label, "1")
        app.swipeUp()
        attachScreenshot(named: "watch-detail-wears")
        app.buttons["watch-detail-back"].tap()

        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Rainy commute."].waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-wear-post")

        tapTab("Profile")
        XCTAssertTrue(app.buttons["profile-wearing"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-wrist-shot")
    }

    func testWishlistHeartSavesAndDetailEditsTarget() throws {
        launchSkippingOnboarding()
        tapTab("Wishlist")
        let card = app.buttons["wishlist-discover-rolex-submariner-124060"]
        let heart = app.buttons["wishlist-heart-rolex-submariner-124060"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["wishlist-add"].exists)
        heart.tap()
        XCTAssertFalse(app.descendants(matching: .any)["watch-detail-name"].exists, "The heart should not open the page")
        let setTarget = app.buttons["wishlist-set-target"]
        XCTAssertTrue(setTarget.waitForExistence(timeout: 3))
        let gap = tabButton("Wishlist").frame.minY - setTarget.frame.maxY
        XCTAssertGreaterThan(gap, 0, "Toast covers the tab bar")
        XCTAssertLessThan(gap, 48, "Toast floats too far above the tab bar")
        XCTAssertTrue(heart.isSelected)
        attachScreenshot(named: "wishlist-toast-saved")

        setTarget.tap()
        let target = app.textFields["wishlist-price"]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Set target should focus the field")
        XCTAssertFalse(app.buttons["wishlist-save"].exists, "Nothing to save yet")
        target.clearAndType("9500")
        XCTAssertEqual(app.staticTexts["wishlist-target-caption"].label, "$1,350 below market value.")
        let save = app.buttons["wishlist-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertTrue(save.isHittable, "Save must stay reachable above the keyboard")
        let caption = app.staticTexts["wishlist-target-caption"]
        let clearOfDock = expectation(
            for: NSPredicate { _, _ in caption.frame.maxY <= save.frame.minY },
            evaluatedWith: nil
        )
        wait(for: [clearOfDock], timeout: 3)
        attachScreenshot(named: "wishlist-detail-editing")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        attachScreenshot(named: "wishlist-detail-saved")
        app.buttons["watch-detail-back"].tap()

        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(card.label.contains("$9,500"), card.label)
        heart.tap()
        let undo = app.buttons["wishlist-undo-remove"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        XCTAssertFalse(heart.isSelected)
        attachScreenshot(named: "wishlist-toast-removed")
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 3))
        XCTAssertTrue(card.label.contains("$9,500"), "Undo should restore the target: \(card.label)")
    }

    func testWishlistDetailSavesAnUnsavedWatch() throws {
        launchSkippingOnboarding()
        tapTab("Wishlist")
        let card = app.buttons["wishlist-discover-rolex-submariner-124060"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.staticTexts["watch-detail-name"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["wishlist-detail-heart"].isSelected, "Opening a watch should not save it")
        XCTAssertFalse(app.buttons["move-to-collection-Rolex"].exists)
        XCTAssertTrue(app.buttons["wishlist-save"].isHittable)
        attachScreenshot(named: "wishlist-detail-unsaved")
        app.swipeUp()
        attachScreenshot(named: "wishlist-detail-unsaved-fields")
        app.buttons["wishlist-save"].tap()
        XCTAssertTrue(app.buttons["move-to-collection-Rolex"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["wishlist-detail-heart"].isSelected)
        XCTAssertTrue(app.buttons["wishlist-save"].waitForNonExistence(timeout: 5))
        attachScreenshot(named: "wishlist-detail-saved-fields")
    }

    func testServerModelIsBrowsedSavedAndAddedWithoutAScan() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestServerWatches"]
        app.launch()
        tapTab("Wishlist")
        app.buttons["wishlist-search-button"].tap()
        let field = app.textFields["wishlist-search"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Timex")
        let t80 = app.buttons["wishlist-discover-timex-t80"]
        XCTAssertTrue(t80.waitForExistence(timeout: 5))
        XCTAssertTrue(t80.label.contains("$80"), t80.label)
        let marlin = app.buttons["wishlist-discover-timex-marlin"]
        XCTAssertTrue(marlin.label.contains("No estimate yet"), marlin.label)
        attachScreenshot(named: "server-watch-browse")
        t80.tap()
        XCTAssertTrue(app.staticTexts["watch-detail-name"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["watch-detail-value"].label, "$80")
        XCTAssertFalse(app.buttons["watch-range-1Y"].exists, "One price is not a history")
        attachScreenshot(named: "server-watch-detail")
        app.buttons["watch-detail-back"].tap()
        XCTAssertTrue(marlin.waitForExistence(timeout: 5))
        marlin.tap()
        XCTAssertTrue(app.staticTexts["watch-detail-no-value"].waitForExistence(timeout: 5))
        attachScreenshot(named: "server-watch-detail-unpriced")
        app.buttons["watch-detail-back"].tap()

        tapTab("Collection")
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-open-search"].waitForExistence(timeout: 5))
        app.buttons["add-watch-open-search"].tap()
        let search = app.textFields["add-watch-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Timex")
        let row = app.buttons["add-watch-catalog-timex-t80"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        attachScreenshot(named: "server-watch-search")
        row.tap()
        let next = app.buttons["scan-result-continue"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        attachScreenshot(named: "server-watch-price")
        next.tap()
        let save = app.buttons["aha-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        attachScreenshot(named: "server-watch-confirm")
        save.tap()
        XCTAssertTrue(app.descendants(matching: .any)["watch-saved"].waitForExistence(timeout: 10))
        attachScreenshot(named: "server-watch-saved")
    }

    func testScanQuestionsNarrowAChoice() throws {
        try eachAppearance("choose") { look in
            let help = app.buttons["scan-choose-help"]
            XCTAssertTrue(help.waitForExistence(timeout: 15))
            help.tap()
            let title = app.staticTexts["scan-question-title"]
            XCTAssertTrue(app.buttons["scan-answer-0"].waitForExistence(timeout: 8))
            XCTAssertEqual(title.label, "How wide is the case, without the crown?")
            attachScreenshot(named: "scan-question-\(look)")
            if look == "dark" {
                app.buttons["scan-question-skip"].tap()
                XCTAssertTrue(app.buttons["scan-option-rolex-datejust-36"].waitForExistence(timeout: 5))
                XCTAssertFalse(help.exists, "Questions run once per scan")
                return
            }
            app.buttons["scan-answer-1"].tap()
            expectation(for: NSPredicate(format: "label == %@", "Is there a second time zone on the dial?"), evaluatedWith: title)
            waitForExpectations(timeout: 8)
            app.buttons["scan-answer-unsure"].tap()
            XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["scan-result-name"].label, "Rolex Datejust 41")
        }
    }

    func testScanAsksForTheBackWhenThereIsNoModel() throws {
        try eachAppearance("back") { look in
            let type = app.buttons["scan-answer-type"]
            XCTAssertTrue(type.waitForExistence(timeout: 15))
            attachScreenshot(named: "scan-back-question-\(look)")
            if look == "dark" {
                app.buttons["scan-answer-back-photo"].tap()
                let shutter = app.buttons["scan-back-shutter"]
                XCTAssertTrue(shutter.waitForExistence(timeout: 5))
                attachScreenshot(named: "scan-back-camera")
                shutter.tap()
            } else {
                type.tap()
                let field = app.descendants(matching: .any)["scan-typed-field"]
                XCTAssertTrue(field.waitForExistence(timeout: 5))
                field.typeText("BQ2312 251105")
                attachScreenshot(named: "scan-typed-answer")
                app.buttons["scan-typed-send"].tap()
            }
            XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["scan-result-name"].label, "Rolex Datejust 41")
        }
    }

    func testScanAsksBeforeItNamesADoubtfulWatch() throws {
        try eachAppearance("doubt") { _ in
            XCTAssertTrue(app.buttons["scan-answer-unsure"].waitForExistence(timeout: 15))
            app.buttons["scan-question-skip"].tap()
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 8))
        }
    }

    func testPastedLinkFindsTheWatch() throws {
        launchSkippingOnboarding()
        tapTab("Collection")
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-source-url"].waitForExistence(timeout: 5))
        app.buttons["add-watch-source-url"].tap()
        let field = app.textFields["add-watch-url-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("example.com/nothing")
        app.buttons["add-watch-url-continue"].tap()
        XCTAssertTrue(app.staticTexts["add-watch-url-error"].waitForExistence(timeout: 5))
        attachScreenshot(named: "add-watch-url-error")
        app.buttons["add-watch-url-clear"].tap()
        field.typeText("example.com/rolex-submariner-124060")
        app.buttons["add-watch-url-continue"].tap()
        XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 15))
        attachScreenshot(named: "add-watch-url-result")
    }

    func testCameraFirstSourcesAndGalleryAdjustment() throws {
        defer { XCUIDevice.shared.appearance = .light }
        for look in ["light", "dark"] {
            XCUIDevice.shared.appearance = look == "light" ? .light : .dark
            app.terminate()
            app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "sure", "-UITestPhotoAdjustment"]
            app.launch()
            XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
            app.buttons["collection-empty-add"].tap()
            assertCameraSourceLayout()
            attachScreenshot(named: "camera-first-sources-\(look)")
            let frame = app.buttons["add-watch-reticle"]
            XCTAssertEqual(frame.value as? String, "Square")
            frame.tap()
            XCTAssertEqual(frame.value as? String, "Circle")
            assertCenteredCameraFrame()
            attachScreenshot(named: "camera-first-circle-\(look)")
            frame.tap()
            XCTAssertEqual(frame.value as? String, "Square")
            assertCenteredCameraFrame()
            frame.tap()
            app.buttons["add-watch-source-url"].tap()
            XCTAssertTrue(app.buttons["add-watch-url-back"].waitForExistence(timeout: 5))
            app.buttons["add-watch-url-back"].tap()
            XCTAssertTrue(app.buttons["add-watch-open-search"].waitForExistence(timeout: 5))
            app.buttons["add-watch-open-search"].tap()
            XCTAssertTrue(app.buttons["add-watch-search-back"].waitForExistence(timeout: 5))
            app.buttons["add-watch-search-back"].tap()
            XCTAssertTrue(app.buttons["add-watch-library"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.buttons["add-watch-reticle"].value as? String, "Circle")
            app.buttons["add-watch-library"].tap()
            XCTAssertTrue(app.buttons["scan-adjust-use"].waitForExistence(timeout: 5))
            attachScreenshot(named: "integrated-gallery-adjustment-\(look)")
            app.buttons["scan-adjust-cancel"].tap()
            XCTAssertTrue(app.buttons["add-watch-library"].waitForExistence(timeout: 5))
            app.buttons["add-watch-library"].tap()
            XCTAssertTrue(app.buttons["scan-adjust-use"].waitForExistence(timeout: 5))
            app.buttons["scan-adjust-use"].tap()
            XCTAssertTrue(app.buttons["scan-retake-front"].waitForExistence(timeout: 10))
            XCTAssertEqual(app.buttons["add-watch-reticle"].value as? String, "Circle")
            attachScreenshot(named: "integrated-gallery-caseback-\(look)")
            captureCaseback()
            XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 15))
        }
    }

    private func assertCameraSourceLayout(twoRows: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        let shutter = app.buttons["add-watch-shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertEqual(shutter.frame.midX, app.frame.midX, accuracy: 2, file: file, line: line)
        if shutter.isEnabled { assertCenteredCameraFrame(file: file, line: line) }
        var previousX: CGFloat = 0
        var rowY: CGFloat?
        for (index, id) in ["add-watch-source-url", "add-watch-library", "add-watch-open-search", "add-watch-manual"].enumerated() {
            if twoRows && index == 2 {
                XCTAssertGreaterThan(app.buttons[id].frame.minY, rowY ?? 0, file: file, line: line)
                previousX = 0
                rowY = nil
            }
            let action = app.buttons[id]
            XCTAssertTrue(action.isHittable, id, file: file, line: line)
            XCTAssertGreaterThanOrEqual(action.frame.width, 44, file: file, line: line)
            XCTAssertGreaterThanOrEqual(action.frame.height, 44, file: file, line: line)
            XCTAssertGreaterThan(action.frame.minY, shutter.frame.maxY, file: file, line: line)
            XCTAssertGreaterThan(action.frame.midX, previousX, file: file, line: line)
            if let rowY { XCTAssertEqual(action.frame.minY, rowY, accuracy: 2, file: file, line: line) }
            rowY = action.frame.minY
            previousX = action.frame.midX
        }
    }

    private func assertCenteredCameraFrame(file: StaticString = #filePath, line: UInt = #line) {
        let reticle = app.descendants(matching: .any)["add-watch-reticle"].firstMatch
        XCTAssertTrue(reticle.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertEqual(reticle.frame.midX, app.frame.midX, accuracy: 2, file: file, line: line)
        XCTAssertEqual(reticle.frame.midY, app.frame.midY, accuracy: 2, file: file, line: line)
        XCTAssertLessThan(reticle.frame.maxY, app.buttons["add-watch-shutter"].frame.minY, file: file, line: line)
    }

    func testCameraDeniedKeepsAlternateSourcesAvailable() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestCameraDenied", "-UITestPhotoAdjustment"]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.staticTexts["Camera access is off"].waitForExistence(timeout: 5))
        assertCameraSourceLayout()
        XCTAssertFalse(app.buttons["add-watch-shutter"].isEnabled)
        attachScreenshot(named: "camera-first-access-off")
        app.buttons["add-watch-library"].tap()
        XCTAssertTrue(app.buttons["scan-adjust-cancel"].waitForExistence(timeout: 5))
        app.buttons["scan-adjust-cancel"].tap()
        app.buttons["add-watch-manual"].tap()
        XCTAssertTrue(app.textFields["field-brand"].waitForExistence(timeout: 5))
    }

    func testCameraFirstAddWatchOpensSearchWithManualAdd() throws {
        launchSkippingOnboarding()
        tapTab("Collection")
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        app.buttons["collection-empty-add"].tap()
        let stage = app.descendants(matching: .any)["add-watch-camera-stage"]
        XCTAssertTrue(stage.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Center the dial"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["add-watch-shutter"].isHittable)
        XCTAssertTrue(app.buttons["add-watch-close"].isHittable)
        XCTAssertTrue(app.buttons["add-watch-manual"].isHittable)
        XCTAssertFalse(app.buttons["Browse"].exists)
        XCTAssertFalse(app.buttons["Manual"].exists)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Search'")).count, 1)
        attachScreenshot(named: "add-watch-camera")

        app.buttons["add-watch-open-search"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["add-watch-search-stage"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["add-watch-search"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["enter-manually"].isHittable)
        XCTAssertGreaterThan(app.buttons["enter-manually"].frame.minX, app.frame.midX)
        XCTAssertFalse(app.buttons["add-watch-close"].exists)
        attachScreenshot(named: "add-watch-search")
        app.buttons["add-watch-search-back"].tap()
        XCTAssertTrue(stage.waitForExistence(timeout: 5))

        app.buttons["add-watch-close"].tap()
        let dismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: stage
        )
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed, "Close did not dismiss the camera")
        XCTAssertTrue(app.buttons["collection-empty-add"].isHittable)
    }

    func testCollectionSwitchesToThreeColumnGrid() throws {
        launchDemoCollection()
        XCTAssertTrue(app.buttons["collection-sort-value"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["collection-sort-gain"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["collection-sort-recent"].waitForExistence(timeout: 3))
        // Value sort puts the Rolex card in the first grid row, above the tab bar.
        scrollUntilHittable(app.buttons["collection-sort-value"])
        app.buttons["collection-sort-value"].tap()
        let switcher = app.buttons["collection-view-switcher"]
        scrollUntilHittable(switcher)
        XCTAssertTrue(switcher.waitForExistence(timeout: 5))
        XCTAssertTrue(switcher.isHittable, "Collection view-mode switcher was not hittable")
        attachScreenshot(named: "collection-list")
        switcher.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["watch-card-Rolex"].waitForExistence(timeout: 5),
            "Two-column grid did not show the Rolex card"
        )
        attachScreenshot(named: "collection-two-column")
        switcher.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["watch-card-Rolex"].waitForExistence(timeout: 5),
            "Three-column grid did not show the Rolex card"
        )
        XCTAssertTrue(app.descendants(matching: .any)["watch-card-Omega"].waitForExistence(timeout: 3))
        attachScreenshot(named: "collection-three-column")
        switcher.tap()
        XCTAssertTrue(collectionWatchRow("Rolex").waitForExistence(timeout: 5))
    }

    func testShareStudioFitsEveryHeroLayout() throws {
        for count in [1, 6, 9, 15] {
            app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestCollectionCount", "\(count)"]
            app.launch()
            let share = app.buttons["collection-share"]
            XCTAssertTrue(share.waitForExistence(timeout: 5), "Share missing with \(count) watches")
            share.tap()
            let brand = app.descendants(matching: .any)["collection-share-brand"].firstMatch
            let total = app.staticTexts["collection-share-value"]
            let privacy = app.buttons["collection-share-privacy"]
            XCTAssertTrue(total.waitForExistence(timeout: 5), "Poster missing with \(count) watches")
            XCTAssertTrue(privacy.waitForExistence(timeout: 3))
            attachScreenshot(named: String(format: "share-studio-%02d", count))
            XCTAssertGreaterThan(brand.frame.minY, app.buttons["collection-share-close"].frame.midY, "Poster covers close with \(count) watches")
            XCTAssertLessThan(total.frame.maxY, privacy.frame.minY, "Poster covers controls with \(count) watches")
            XCTAssertLessThan(total.frame.maxX, app.frame.maxX, "Poster runs off screen with \(count) watches")
            XCTAssertEqual(app.staticTexts["collection-share-more"].exists, count > 12)
        }
    }

    func testShareCollectionPopupOpensAndDismisses() throws {
        launchDemoCollection()
        let share = app.buttons["collection-share"]
        if !share.waitForExistence(timeout: 3) || !share.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(share.waitForExistence(timeout: 5), "Share your collection missing")
        share.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["collection-share-popup"].waitForExistence(timeout: 5),
            "Share pop-up did not appear"
        )
        XCTAssertTrue(app.descendants(matching: .any)["collection-share-card"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["TimeBox"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["collection-share-privacy"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["collection-share-edit"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["collection-share-action"].waitForExistence(timeout: 3))
        attachScreenshot(named: "collection-share-popup")
        app.buttons["collection-share-edit"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["collection-share-editor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3 / 12 selected"].waitForExistence(timeout: 3))
        attachScreenshot(named: "collection-share-editor")
        app.buttons["collection-share-editor-close"].tap()
        let editor = app.descendants(matching: .any)["collection-share-editor"]
        let editorDismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: editor
        )
        XCTAssertEqual(XCTWaiter.wait(for: [editorDismissed], timeout: 5), .completed, "Share editor stayed on screen after close")
        let posterTotal = app.descendants(matching: .any)["collection-share-value"]
        XCTAssertTrue(posterTotal.waitForExistence(timeout: 3), "Share poster total missing before hide values")
        XCTAssertEqual(posterTotal.label, "$20,900")
        let privacy = app.buttons["collection-share-privacy"]
        XCTAssertTrue(privacy.waitForExistence(timeout: 3))
        XCTAssertTrue(privacy.isHittable, "Hide values was not hittable")
        privacy.tap()
        XCTAssertTrue(app.buttons["Show values"].waitForExistence(timeout: 3) || app.staticTexts["Show values"].waitForExistence(timeout: 3))
        XCTAssertFalse(posterTotal.exists, "Share poster total stayed visible after Hide values")
        attachScreenshot(named: "collection-share-hidden-values")
        app.buttons["collection-share-close"].tap()
        let popup = app.descendants(matching: .any)["collection-share-popup"]
        let dismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: popup
        )
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed, "Share pop-up stayed on screen after close")
        XCTAssertTrue(app.buttons["collection-add"].waitForExistence(timeout: 3))
        attachScreenshot(named: "collection-share-dismissed")
    }

    func testWatchDetailAndEdit() throws {
        launchDemoCollection()
        let rolex = collectionWatchRow("Rolex")
        scrollUntilClearOfTabBar(rolex)
        XCTAssertTrue(rolex.waitForExistence(timeout: 5))
        XCTAssertTrue(rolex.isHittable, "Rolex collection row was not hittable")
        rolex.tap()
        XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["watch-detail-wears"].label, "0")
        XCTAssertFalse(app.staticTexts["Value over time"].exists)
        XCTAssertFalse(app.navigationBars["Watch"].exists)
        XCTAssertFalse(app.staticTexts["Estimated market value"].exists)
        XCTAssertFalse(app.staticTexts["Gain / loss"].exists)
        XCTAssertFalse(app.staticTexts["Return"].exists)
        let chart = app.descendants(matching: .any)["watch-valuation-chart"].firstMatch
        XCTAssertTrue(chart.waitForExistence(timeout: 3), "Watch value chart missing")
        XCTAssertEqual(chart.frame.width, app.frame.width, accuracy: 3, "Chart should span the sheet")
        XCTAssertGreaterThan(
            chart.frame.minY,
            app.descendants(matching: .any)["watch-detail-value"].firstMatch.frame.maxY,
            "Chart should sit below the price"
        )
        attachScreenshot(named: "watch-detail")
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).press(
            forDuration: 0.2,
            thenDragTo: chart.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)),
            withVelocity: .slow,
            thenHoldForDuration: 2
        )
        app.buttons["watch-range-ALL"].tap()
        XCTAssertTrue(app.buttons["watch-range-ALL"].isSelected)
        let name = app.descendants(matching: .any)["watch-detail-name"].firstMatch
        let restingY = name.frame.minY
        let chartCenter = chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        chartCenter.press(
            forDuration: 0.02,
            thenDragTo: chartCenter.withOffset(CGVector(dx: 0, dy: -320)),
            withVelocity: .default,
            thenHoldForDuration: 0
        )
        XCTAssertLessThan(name.frame.minY, restingY - 100, "A drag up from the chart should scroll the page")
        XCTAssertFalse(
            app.descendants(matching: .any)["watch-chart-selection"].exists,
            "A scroll that starts on the chart should not leave a stale price"
        )
        attachScreenshot(named: "watch-detail-scrolled")

        app.buttons["watch-detail-cost"].tap()
        let cost = app.textFields["cost-field"]
        XCTAssertTrue(cost.waitForExistence(timeout: 5), "Cost basis should open its own tray")
        cost.clearAndType("9000")
        XCTAssertTrue(app.staticTexts["cost-gain"].label.contains("since you bought it"))
        attachScreenshot(named: "watch-cost-tray")
        app.buttons["cost-save"].tap()
        XCTAssertTrue(cost.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["watch-detail-cost"].value as? String, "$9,000")

        XCTAssertTrue(app.buttons["watch-delete"].isHittable, "Delete icon should sit in the header")
        let edit = app.buttons["watch-edit"]
        XCTAssertTrue(edit.isHittable, "Edit icon should sit in the header")
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "Edit Watch button missing")
        edit.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["edit-watch-popup"].waitForExistence(timeout: 5),
            "Edit Watch pop-up did not appear"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["edit-watch-title"].waitForExistence(timeout: 3)
                || app.staticTexts["Edit Watch"].waitForExistence(timeout: 2)
                || app.navigationBars["Edit Watch"].waitForExistence(timeout: 1),
            "Edit Watch title missing"
        )
        XCTAssertTrue(app.buttons["edit-watch-save"].waitForExistence(timeout: 3))
        attachScreenshot(named: "edit-watch")
        XCTAssertTrue(app.buttons["edit-condition-excellent"].exists)
        app.buttons["edit-condition-good"].tap()
        XCTAssertTrue(app.buttons["edit-condition-good"].isSelected)
        let notes = app.descendants(matching: .any)["edit-notes"].firstMatch
        XCTAssertTrue(notes.waitForExistence(timeout: 3))
        notes.tap()
        notes.typeText("Weekend watch")
        XCTAssertLessThan(
            notes.frame.maxY,
            app.buttons["edit-watch-save"].frame.minY + 1,
            "Notes must stay above Save while the keyboard is open"
        )
        attachScreenshot(named: "edit-watch-keyboard")
        app.buttons["edit-watch-save"].tap()
        XCTAssertTrue(app.staticTexts["Weekend watch"].waitForExistence(timeout: 5))
        attachScreenshot(named: "watch-detail-edited")
    }

    func testWishlistAddAndMoveToCollection() throws {
        launchSkippingOnboarding()
        tapTab("Wishlist")
        XCTAssertTrue(tabHeader("Wishlist").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["wishlist-tab-For-you"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["wishlist-discover-rolex-submariner-124060"].waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-for-you")

        addGrandSeikoFromWishlistCatalog()
        XCTAssertTrue(app.buttons["wishlist-tab-Saved"].waitForExistence(timeout: 5))
        tapWishlistTab("wishlist-tab-Saved")
        XCTAssertTrue(wishlistWatchRow("Grand Seiko").waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-saved")

        wishlistWatchRow("Grand Seiko").tap()
        XCTAssertTrue(app.staticTexts["watch-detail-name"].waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-detail")
        tapMoveToCollection("Grand Seiko")
        XCTAssertTrue(app.buttons["move-confirm"].waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-move-popup")
        app.buttons["move-confirm"].tap()

        XCTAssertTrue(app.buttons["wishlist-tab-For-you"].waitForExistence(timeout: 5))
        tapTab("Collection")
        XCTAssertTrue(collectionWatchRow("Grand Seiko").waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-after-move")
    }

    func testLockedFeedStopsAtTheWallAndUnlocksFromTheTray() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
        let title = app.staticTexts["Unlock the Feed"]

        for visit in 1...3 {
            XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
            XCTAssertFalse(title.exists, "The tray opened before any scroll on visit \(visit)")
            revealLockedFeedInviteOverlay()
            app.buttons["feed-invite-close"].tap()
            XCTAssertTrue(title.waitForNonExistence(timeout: 5))
            if visit == 1 {
                attachScreenshot(named: "feed-wall")
                XCTAssertTrue(app.buttons["feed-gate-invite"].isHittable, "The wall should rest above the tab bar")
                app.swipeUp()
                XCTAssertTrue(title.waitForExistence(timeout: 5), "Pulling past the wall should reopen the tray")
                app.buttons["feed-invite-close"].tap()
                XCTAssertTrue(title.waitForNonExistence(timeout: 5))
            }
            tapTab("Collection")
            tapTab("Feed")
        }

        revealLockedFeedInviteOverlay()
        let join = app.buttons["tester-simulate-friend"]
        join.tap()
        join.tap()
        attachScreenshot(named: "feed-tray-two-joined")
        join.tap()
        attachScreenshot(named: "feed-tray-unlocked")
        XCTAssertTrue(
            app.descendants(matching: .any)["feed-invite-overlay"].waitForNonExistence(timeout: 5),
            "The tray should close itself after the third friend joins"
        )
        XCTAssertTrue(app.buttons["feed-compose"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["feed-gate-invite"].exists)
        attachScreenshot(named: "feed-unlocked-from-tray")
    }

    func testCommentReplyMentionAndCollectorProfile() throws {
        launchSkippingOnboarding()
        tapTab("Feed")

        let post = app.buttons["feed-post-@maya.wrist"]
        XCTAssertTrue(post.waitForExistence(timeout: 5))
        post.tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["post-detail-unlock"].waitForExistence(timeout: 3), "A locked Feed is read-only")
        XCTAssertFalse(app.buttons["comment-reply-@julian.collects"].exists)
        attachScreenshot(named: "post-detail-locked")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        unlockFeedFromProfile()
        tapTab("Feed")
        app.buttons["feed-comment-@maya.wrist"].tap()
        let composer = commentComposer()
        composer.tap()
        composer.typeText("Ask @no")
        let noah = app.buttons["mention-suggestion-@noah.keeps"]
        XCTAssertTrue(noah.waitForExistence(timeout: 3))
        attachScreenshot(named: "comment-mention-suggestions")
        noah.tap()
        app.buttons["comment-composer-send"].tap()
        XCTAssertTrue(commentBody(containing: "Ask @noah.keeps").waitForExistence(timeout: 5))
        attachScreenshot(named: "comment-posted")

        let julianComment = commentBody(containing: "No date is the right call")
        for _ in 0..<6 where !julianComment.isHittable { app.swipeDown() }
        XCTAssertTrue(julianComment.waitForExistence(timeout: 3), "Julian's root comment should scroll into view")
        let reply = app.buttons["comment-reply-@julian.collects"].firstMatch
        for _ in 0..<4 where !reply.isHittable { app.swipeDown() }
        reply.tap()
        XCTAssertTrue(app.staticTexts["comment-reply-banner"].waitForExistence(timeout: 3))
        composer.typeText("half links help.")
        attachScreenshot(named: "comment-replying")
        app.buttons["comment-composer-send"].tap()
        XCTAssertTrue(commentBody(containing: "@julian.collects half links help.").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["comment-more-replies"].exists, "Your reply should open its thread")
        attachScreenshot(named: "comment-thread")

        let author = app.buttons["comment-author-@noah.keeps"].firstMatch
        for _ in 0..<4 where !author.isHittable { app.swipeUp() }
        author.tap()
        XCTAssertTrue(app.staticTexts["collector-name"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["collector-handle"].label, "@noah.keeps")
        attachScreenshot(named: "collector-profile-collection")
        app.buttons["collector-watch"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["collector-watch-owner"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["collector-watch-owner"].label, "In Noah Alvarez\u{2019}s collection")
        XCTAssertFalse(app.descendants(matching: .any)["watch-valuation-chart"].exists, "Another collector's watch shows no value")
        app.buttons["collector-watch-heart"].tap()
        XCTAssertTrue(app.buttons["collector-watch-heart"].label.hasPrefix("Remove"))
        attachScreenshot(named: "collector-watch")
        app.buttons["watch-detail-back"].tap()
        app.buttons["collector-tab-wishlist"].tap()
        attachScreenshot(named: "collector-profile-wishlist")
        app.buttons["collector-watch"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["collector-watch-owner"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["collector-watch-owner"].label, "On Noah Alvarez\u{2019}s wishlist")
        app.buttons["watch-detail-back"].tap()
        app.buttons["collector-tab-posts"].tap()
        attachScreenshot(named: "collector-profile-posts")

        app.buttons["collector-menu"].tap()
        XCTAssertTrue(app.buttons["Report Profile"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["Block User"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["Block User"].firstMatch.waitForExistence(timeout: 3))
        app.alerts.buttons["Block User"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5), "Blocking should leave the profile")
        XCTAssertFalse(app.buttons["comment-author-@noah.keeps"].exists)
    }

    func testNotificationsBellOpensTheComment() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
        app.buttons["feed-notifications"].tap()
        XCTAssertTrue(app.staticTexts["No notifications yet"].waitForExistence(timeout: 5))
        attachScreenshot(named: "notifications-empty")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openSettings()
        let simulate = app.buttons["tester-feed-activity"]
        scrollUntilHittable(simulate)
        simulate.tap()
        XCTAssertTrue(app.staticTexts["tester-feed-activity-result"].waitForExistence(timeout: 3))
        leaveSettings()

        tapTab("Feed")
        let bell = app.buttons["feed-notifications"]
        XCTAssertEqual(bell.label, "Notifications, unread")
        attachScreenshot(named: "feed-bell-unread")
        bell.tap()
        let mention = app.buttons["notification-mention"].firstMatch
        XCTAssertTrue(mention.waitForExistence(timeout: 5))
        attachScreenshot(named: "notifications")
        mention.tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5))
        XCTAssertTrue(commentBody(containing: "you would like this one").waitForExistence(timeout: 5))
        attachScreenshot(named: "notification-comment")

        let mentionBody = commentBody(containing: "@julian.collects Settled in")
        XCTAssertTrue(mentionBody.isHittable)
        mentionBody.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: 40, dy: 10))
            .tap()
        XCTAssertTrue(app.staticTexts["collector-handle"].waitForExistence(timeout: 5), "@username should open a profile")
        XCTAssertEqual(app.staticTexts["collector-handle"].label, "@julian.collects")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Notifications"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(bell.waitForExistence(timeout: 5))
        XCTAssertEqual(bell.label, "Notifications")

        tapTab("Leaderboard")
        XCTAssertTrue(tabHeader("Leaderboard").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["leaderboard-my-rank"].label, "Not ranked")
        attachScreenshot(named: "leaderboard-unranked")
        let board = app.scrollViews.containing(.other, identifier: "leaderboard-row-@maya.wrist").firstMatch
        let row = board.buttons.matching(NSPredicate(format: "label CONTAINS %@", "@maya.wrist")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["collector-name"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(tabHeader("Leaderboard").waitForExistence(timeout: 5))
    }

    func testNotificationsListLikesCommentsAndReplies() throws {
        launchSkippingOnboarding()
        loadDemoAndUnlockFeed()

        tapTab("Feed")
        app.buttons["feed-compose"].tap()
        pickFirstComposeWatch()
        let caption = app.descendants(matching: .any)["feed-compose-caption"].firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 3))
        caption.tap()
        caption.typeText("Night shot after the unlock.")
        app.buttons["feed-compose-publish"].tap()

        let text = app.staticTexts["Night shot after the unlock."]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        scrollUntilClearOfTabBar(text)
        text.tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5), "Tapping a caption should open the post")
        let composer = commentComposer()
        composer.tap()
        composer.typeText("Lume shot next.")
        app.buttons["comment-composer-send"].tap()
        XCTAssertTrue(commentBody(containing: "Lume shot next.").waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openSettings()
        let simulate = app.buttons["tester-feed-activity"]
        scrollUntilHittable(simulate)
        simulate.tap()
        leaveSettings()

        tapTab("Feed")
        app.buttons["feed-notifications"].tap()
        for kind in ["like", "comment", "reply"] {
            XCTAssertTrue(app.buttons["notification-\(kind)"].firstMatch.waitForExistence(timeout: 5), "Missing \(kind)")
        }
        attachScreenshot(named: "notifications-all-kinds")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tapTab("Leaderboard")
        let rank = app.staticTexts["leaderboard-my-rank"]
        XCTAssertTrue(rank.waitForExistence(timeout: 5))
        XCTAssertTrue(rank.label.hasPrefix("#"))
        attachScreenshot(named: "leaderboard")
        tapTab("Feed")
        app.buttons["feed-notifications"].tap()
        let actor = app.buttons["notification-actor-reply"].firstMatch
        let actorName = actor.label
        // First the name, then the picture to its left.
        for offset in [CGVector(dx: 10, dy: 8), CGVector(dx: -30, dy: 12)] {
            actor.coordinate(withNormalizedOffset: .zero).withOffset(offset).tap()
            XCTAssertTrue(app.staticTexts["collector-name"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["collector-name"].label, actorName)
            XCTAssertTrue(app.staticTexts["collector-value"].exists)
            attachScreenshot(named: "notification-actor-profile")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.navigationBars["Notifications"].waitForExistence(timeout: 5))
        }
        app.buttons["notification-reply"].firstMatch.tap()
        XCTAssertTrue(commentBody(containing: "That is the one I would keep").waitForExistence(timeout: 5))
        attachScreenshot(named: "notification-reply-target")
    }

    func testDoubleTapLikesWithoutOpeningThePost() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
        let post = app.buttons["feed-post-@maya.wrist"]
        XCTAssertTrue(post.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Unlike"].exists)
        post.doubleTap()
        XCTAssertTrue(app.buttons["Unlike"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.navigationBars["Post"].waitForExistence(timeout: 1), "A double tap should not open the post")
        attachScreenshot(named: "feed-double-tap-liked")
        post.doubleTap()
        XCTAssertTrue(app.buttons["Unlike"].waitForExistence(timeout: 2), "A second double tap should keep the like")
        post.tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5))
    }

    func testComposeFromGalleryWristShotAndWishlist() throws {
        launchSkippingOnboarding()
        tapTab("Wishlist")
        let heart = app.buttons["wishlist-heart-rolex-submariner-124060"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        heart.tap()
        unlockFeedFromProfile()
        tapTab("Feed")
        app.buttons["feed-compose"].tap()

        let publish = app.buttons["feed-compose-publish"]
        XCTAssertTrue(publish.waitForExistence(timeout: 5))
        publish.tap()
        XCTAssertTrue(app.staticTexts["feed-compose-media-error"].waitForExistence(timeout: 3))
        attachScreenshot(named: "compose-errors")

        app.buttons["feed-compose-watches"].tap()
        XCTAssertTrue(app.staticTexts["Choose a watch"].waitForExistence(timeout: 3))
        app.buttons["feed-compose-source-wishlist"].tap()
        attachScreenshot(named: "compose-wishlist")
        composeWatchCards.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["From your wishlist"].waitForExistence(timeout: 3))

        publish.tap()
        let captionError = app.staticTexts["feed-compose-caption-error"]
        let caption = app.descendants(matching: .any)["feed-compose-caption"].firstMatch
        XCTAssertTrue(captionError.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(captionError.frame.minY, caption.frame.maxY, "The error belongs under the caption")
        XCTAssertLessThan(captionError.frame.minY - caption.frame.maxY, 40)
        XCTAssertTrue(captionError.isHittable)
        attachScreenshot(named: "compose-caption-error")
        caption.typeText("Next one on the list.")
        attachScreenshot(named: "compose-keyboard")
        XCTAssertTrue(captionError.waitForNonExistence(timeout: 3))

        app.buttons["feed-compose-camera"].tap()
        XCTAssertTrue(app.buttons["feed-compose-shutter"].waitForExistence(timeout: 5))
        attachScreenshot(named: "compose-camera")
        app.buttons["feed-compose-shutter"].tap()
        XCTAssertTrue(app.buttons["feed-compose-remove"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["feed-compose-remove"].label, "Remove photo")

        app.buttons["feed-compose-gallery"].tap()
        let galleryPhoto = galleryPickerPhoto()
        XCTAssertTrue(galleryPhoto.waitForExistence(timeout: 15), "The gallery should list photos")
        attachScreenshot(named: "compose-gallery")
        // The system picker runs out of process, so its cells never report as hittable.
        galleryPhoto.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let selectedGallery = NSPredicate(format: "isSelected == true")
        wait(for: [expectation(for: selectedGallery, evaluatedWith: app.buttons["feed-compose-gallery"])], timeout: 10)
        attachScreenshot(named: "compose-photo-and-watch")

        XCTAssertFalse(app.staticTexts["feed-compose-rating-value"].exists, "A rating starts off")
        let addRating = app.buttons["feed-compose-rating-add"]
        for _ in 0..<4 where addRating.frame.maxY > publish.frame.minY {
            app.swipeUp()
        }
        attachScreenshot(named: "compose-before-rating")
        addRating.tap()
        XCTAssertTrue(app.staticTexts["feed-compose-rating-value"].waitForExistence(timeout: 3))
        attachScreenshot(named: "compose-rating")
        app.buttons["feed-compose-rating-remove"].tap()
        XCTAssertTrue(addRating.waitForExistence(timeout: 3))

        publish.tap()
        XCTAssertTrue(app.staticTexts["Next one on the list."].waitForExistence(timeout: 5))
        attachScreenshot(named: "compose-published-unrated")
    }

    private var composeWatchCards: XCUIElementQuery {
        app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH 'feed-compose-watch-'"
        ))
    }

    private func pickFirstComposeWatch() {
        let open = app.buttons["feed-compose-watches"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        XCTAssertTrue(composeWatchCards.firstMatch.waitForExistence(timeout: 5))
        composeWatchCards.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["feed-compose-subject"].waitForExistence(timeout: 3))
    }

    func testPublicProfileFromProfileTab() throws {
        launchSkippingOnboarding()
        openSettings()
        app.buttons["profile-public"].tap()
        XCTAssertTrue(app.staticTexts["collector-name"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["collector-menu"].exists, "You cannot report yourself")
        attachScreenshot(named: "public-profile-mine")
        app.buttons["collector-edit"].tap()
        let handle = app.textFields["profile-edit-handle"]
        XCTAssertTrue(handle.waitForExistence(timeout: 5))
        handle.tap()
        handle.clearAndType("@maya.wrist")
        app.buttons["profile-save"].tap()
        XCTAssertTrue(app.staticTexts["profile-edit-handle-error"].waitForExistence(timeout: 3))
        attachScreenshot(named: "profile-handle-taken")
    }

    func testEditAndDeleteOwnPost() throws {
        launchSkippingOnboarding()
        loadDemoAndUnlockFeed()
        tapTab("Feed")
        app.buttons["feed-compose"].tap()
        pickFirstComposeWatch()
        let caption = app.descendants(matching: .any)["feed-compose-caption"].firstMatch
        focus(caption)
        caption.typeText("First draft.")
        app.buttons["feed-compose-publish"].tap()
        XCTAssertTrue(app.staticTexts["First draft."].waitForExistence(timeout: 5))

        app.buttons["feed-post-menu-@collector"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Edit Post"].firstMatch.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Report Post"].exists, "You cannot report your own post")
        attachScreenshot(named: "own-post-menu")
        app.buttons["Edit Post"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Edit post"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["feed-compose-subject"].exists, "The edited post keeps its watch")
        focus(caption)
        caption.typeText(" Now edited.")
        XCTAssertLessThan(
            caption.frame.maxY,
            app.buttons["feed-compose-publish"].frame.minY + 1,
            "The caption must stay above Save while the keyboard is open"
        )
        attachScreenshot(named: "edit-post")
        app.buttons["feed-compose-publish"].tap()
        let edited = NSPredicate(format: "label CONTAINS 'Now edited.'")
        XCTAssertTrue(app.staticTexts.matching(edited).firstMatch.waitForExistence(timeout: 5))

        tapTab("Profile")
        app.buttons["profile-tab-posts"].tap()
        let menu = app.buttons["profile-post-menu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-posts")
        app.buttons["collector-post"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Post"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        app.buttons["Delete Post"].firstMatch.tap()
        let confirm = app.alerts.buttons["Delete Post"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        attachScreenshot(named: "delete-post-confirm")
        confirm.tap()
        XCTAssertTrue(menu.waitForNonExistence(timeout: 5))
        tapTab("Feed")
        XCTAssertFalse(app.staticTexts.matching(edited).firstMatch.exists)
    }

    func testFollowCollectorAndSeeFollowLists() throws {
        launchDemoCollection()
        tapTab("Wishlist")
        let heart = app.buttons["wishlist-heart-rolex-submariner-124060"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        heart.tap()

        tapTab("Feed")
        app.buttons["feed-author-@maya.wrist"].tap()
        let follow = app.buttons["collector-follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
        attachScreenshot(named: "collector-not-followed")
        follow.tap()
        XCTAssertTrue(app.buttons["Unfollow Maya Chen"].waitForExistence(timeout: 3))
        attachScreenshot(named: "collector-followed")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["feed-tab-following"].tap()
        XCTAssertTrue(app.buttons["feed-author-@julian.collects"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-author-@maya.wrist"].exists)
        attachScreenshot(named: "feed-following")
        app.buttons["feed-tab-for-you"].tap()
        XCTAssertTrue(app.buttons["feed-author-@julian.collects"].waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-for-you")

        openSettings()
        let addFollower = app.buttons["tester-add-follower"]
        scrollUntilHittable(addFollower)
        addFollower.tap()
        XCTAssertTrue(app.staticTexts["tester-add-follower-result"].waitForExistence(timeout: 3))
        attachScreenshot(named: "settings-tester")
        leaveSettings()
        attachScreenshot(named: "profile-collection")

        let profileWatch = app.buttons["profile-watch"].firstMatch
        scrollUntilClearOfTabBar(profileWatch)
        profileWatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
        app.buttons["watch-detail-back"].tap()
        app.buttons["profile-tab-wishlist"].tap()
        XCTAssertTrue(app.buttons["profile-wishlist-watch"].firstMatch.waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-wishlist")
        let wishlistWatch = app.buttons["profile-wishlist-watch"].firstMatch
        scrollUntilClearOfTabBar(wishlistWatch)
        wishlistWatch.tap()
        XCTAssertTrue(app.buttons["wishlist-detail-heart"].waitForExistence(timeout: 5))
        app.buttons["watch-detail-back"].tap()

        app.buttons["profile-log-wear"].tap()
        XCTAssertTrue(app.staticTexts["log-wear-title"].waitForExistence(timeout: 5))
        app.buttons["log-wear-watch-Rolex"].tap()
        app.buttons["log-wear-next"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["log-wear-photo-pick"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["log-wear-next"].tap()
        XCTAssertTrue(app.buttons["log-wear-save"].waitForExistence(timeout: 5))
        app.buttons["log-wear-save"].tap()
        let wearing = app.buttons["profile-wearing"]
        XCTAssertTrue(wearing.waitForExistence(timeout: 5))
        XCTAssertTrue(wearing.label.contains("Submariner"))
        attachScreenshot(named: "profile-wearing")
        wearing.tap()
        XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
        app.buttons["watch-detail-back"].tap()

        app.buttons["profile-rank"].tap()
        XCTAssertTrue(tabHeader("Leaderboard").waitForExistence(timeout: 5))
        let leaderboard = app.scrollViews.containing(.other, identifier: "leaderboard-row-@elena.daily").firstMatch
        let elena = leaderboard.buttons.matching(NSPredicate(format: "label CONTAINS %@", "@elena.daily")).firstMatch
        scrollUntilClearOfTabBar(elena)
        elena.tap()
        XCTAssertTrue(app.staticTexts["collector-no-wear"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["collector-log-wear"].exists)
        attachScreenshot(named: "collector-no-wear")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(tabHeader("Leaderboard").waitForExistence(timeout: 5))
        tapTab("Profile")

        XCTAssertEqual(app.buttons["profile-followers"].label, "1, follower")
        app.buttons["profile-following"].tap()
        XCTAssertTrue(app.buttons["follow-row-@maya.wrist"].waitForExistence(timeout: 5))
        attachScreenshot(named: "following-list")
        app.buttons["follow-@maya.wrist"].tap()
        XCTAssertTrue(app.staticTexts["follow-list-empty"].waitForExistence(timeout: 3))
        app.buttons["follow-tab-followers"].tap()
        XCTAssertTrue(app.buttons["Follow Maya Chen"].waitForExistence(timeout: 3))
        attachScreenshot(named: "followers-list")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        tapTab("Feed")
        app.buttons["feed-tab-following"].tap()
        let findCollectors = app.buttons["feed-find-collectors"]
        XCTAssertTrue(findCollectors.waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-following-empty")
        findCollectors.tap()
        XCTAssertTrue(tabHeader("Leaderboard").waitForExistence(timeout: 5))
        tapTab("Feed")
        app.buttons["feed-notifications"].tap()
        let row = app.buttons["notification-follow"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        attachScreenshot(named: "notification-follow")
        row.tap()
        XCTAssertTrue(app.staticTexts["collector-name"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Notifications"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openSettings()
        scrollUntilHittable(app.buttons["profile-appearance"])
        app.buttons["profile-appearance"].tap()
        app.buttons["profile-appearance-dark"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        leaveSettings()
        attachScreenshot(named: "profile-dark")
        app.buttons["profile-followers"].tap()
        XCTAssertTrue(app.buttons["follow-row-@maya.wrist"].waitForExistence(timeout: 5))
        attachScreenshot(named: "followers-dark")
        app.buttons["follow-row-@maya.wrist"].tap()
        XCTAssertTrue(app.buttons["collector-wearing"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collector-dark")
        app.buttons["collector-rank"].tap()
        XCTAssertTrue(tabHeader("Leaderboard").waitForExistence(timeout: 5))
        attachScreenshot(named: "leaderboard-dark")
    }

    private func commentComposer() -> XCUIElement {
        let field = app.textFields["comment-composer-input"]
        if field.waitForExistence(timeout: 5) { return field }
        return app.textViews["comment-composer-input"]
    }

    private func commentBody(containing text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'comment-body' AND label CONTAINS %@", text))
            .firstMatch
    }

    /// PhotosPicker cells use `PXGGridLayout-Info`. Compose also has a
    /// `photo.on.rectangle` glyph whose label can begin with Photo, so the
    /// grid identifier keeps the journey from tapping the source button.
    private func galleryPickerPhoto() -> XCUIElement {
        let gridPhoto = app.images["PXGGridLayout-Info"].firstMatch
        if gridPhoto.waitForExistence(timeout: 15) {
            return gridPhoto
        }
        return app.images.matching(
            NSPredicate(format: "label BEGINSWITH 'Photo' AND identifier != 'photo.on.rectangle'")
        ).firstMatch
    }

    func testMessagesInboxAndSendFromFeedPost() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-messages"].waitForExistence(timeout: 5), "Messages icon missing on locked Feed")
        attachScreenshot(named: "feed-locked-messages")

        app.buttons["feed-messages"].tap()
        XCTAssertTrue(app.navigationBars["Messages"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Julian Park"].exists)
        attachScreenshot(named: "messages-inbox")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        unlockFeedFromProfile()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        let messageMaya = app.buttons["feed-message-@maya.wrist"]
        if !messageMaya.waitForExistence(timeout: 3) || !messageMaya.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(messageMaya.waitForExistence(timeout: 5), "Message button missing on Maya's post")
        attachScreenshot(named: "feed-unlocked-message-action")
        messageMaya.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["message-thread-header"].waitForExistence(timeout: 5)
                || app.staticTexts["Maya Chen"].waitForExistence(timeout: 2)
        )
        XCTAssertFalse(app.descendants(matching: .any)["message-watch-context"].exists)
        attachScreenshot(named: "message-thread-maya")

        let composerField = app.textFields["message-composer-input"]
        let composerView = app.textViews["message-composer-input"]
        let composer: XCUIElement
        if composerField.waitForExistence(timeout: 3) {
            composer = composerField
        } else {
            XCTAssertTrue(composerView.waitForExistence(timeout: 3), "Composer input missing")
            composer = composerView
        }
        composer.tap()
        composer.typeText("Happy to compare clasps this weekend.")
        let send = app.buttons["message-composer-send"]
        XCTAssertTrue(send.waitForExistence(timeout: 3))
        XCTAssertTrue(send.isEnabled, "Send should enable once the composer has text")
        send.tap()
        let sentMessage = "Happy to compare clasps this weekend."
        XCTAssertTrue(
            app.staticTexts[sentMessage].waitForExistence(timeout: 5)
                || app.descendants(matching: .any)["message-bubble-outgoing"].waitForExistence(timeout: 2)
                || app.buttons[sentMessage].waitForExistence(timeout: 1),
            "Sent message did not appear in the thread"
        )
        let outgoing = app.descendants(matching: .any)["message-bubble-outgoing"].firstMatch
        if outgoing.waitForExistence(timeout: 3) {
            outgoing.tap()
            let react = app.buttons["message-react-🔥"]
            if react.waitForExistence(timeout: 3) {
                react.tap()
                XCTAssertTrue(app.descendants(matching: .any)["message-reaction-summary"].waitForExistence(timeout: 3))
            }
        }
        attachScreenshot(named: "message-thread-sent")
    }

    func testMessagingReportFailureAndWatchContext() throws {
        defer { XCUIDevice.shared.appearance = .light }
        for (look, appearance) in [("light", XCUIDevice.Appearance.light), ("dark", .dark)] {
            XCUIDevice.shared.appearance = appearance
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))

            app.terminate()
            launchSkippingOnboarding()
            XCTAssertEqual(
                XCUIDevice.shared.appearance,
                appearance,
                "Simulator stayed in the wrong appearance for \(look)"
            )
            openInboxThread(handle: "@maya.wrist", name: "Maya Chen")
            app.buttons["message-thread-menu"].tap()
            XCTAssertTrue(app.buttons["message-report"].waitForExistence(timeout: 5))
            app.buttons["message-report"].tap()
            XCTAssertTrue(app.buttons["feed-report-submit"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["Choose a reason. Our team reviews every report."].waitForExistence(timeout: 3))
            attachScreenshot(named: "message-report-\(look)")
            app.buttons["feed-report-close"].tap()

            app.terminate()
            app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestMessagingSendFails"]
            app.launch()
            openInboxThread(handle: "@maya.wrist", name: "Maya Chen")
            typeAndSend("This one should fail.")
            XCTAssertTrue(app.buttons["message-retry"].waitForExistence(timeout: 5), "Failed send should offer retry")
            attachScreenshot(named: "message-send-failed-\(look)")
            app.buttons["message-retry"].tap()
            XCTAssertTrue(app.buttons["message-retry"].waitForNonExistence(timeout: 5))

            app.terminate()
            launchSkippingOnboarding()
            openInboxThread(handle: "@julian.collects", name: "Julian Park")
            XCTAssertTrue(
                app.descendants(matching: .any)["message-watch-context"].waitForExistence(timeout: 5),
                "Julian's thread should show the seeded watch card"
            )
            let watchCard = app.descendants(matching: .any)["message-watch-context"]
            XCTAssertTrue(
                watchCard.label.contains("Omega Speedmaster Professional"),
                "Watch card should keep the full model name for VoiceOver"
            )
            attachScreenshot(named: "message-watch-context-\(look)")
        }
    }

    func testFeedUnlockComposeReportAndBlock() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        revealLockedFeedInviteOverlay()
        XCTAssertTrue(app.staticTexts["Unlock the Feed"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-copy-invite"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["feed-redeem"].exists)
        attachScreenshot(named: "feed-locked")
        app.buttons["feed-invite-close"].tap()
        XCTAssertFalse(
            app.staticTexts["Unlock the Feed"].waitForExistence(timeout: 2),
            "Invite overlay stayed on screen after close"
        )

        tapTab("Profile")
        loadDemoAndUnlockFeed()

        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["tab-header-feed"].waitForExistence(timeout: 3))
        attachScreenshot(named: "feed-unlocked")

        app.buttons["feed-compose"].tap()
        XCTAssertTrue(app.staticTexts["New post"].waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-compose")
        pickFirstComposeWatch()
        let caption = app.descendants(matching: .any)["feed-compose-caption"].firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 3))
        caption.tap()
        caption.typeText("Night shot after the unlock.")
        let publish = app.buttons["feed-compose-publish"]
        XCTAssertTrue(publish.waitForExistence(timeout: 3))
        XCTAssertTrue(publish.isHittable, "Publish must stay reachable while the keyboard is open")
        publish.tap()
        XCTAssertTrue(app.staticTexts["Night shot after the unlock."].waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-composed-post")

        let mayaMenu = app.buttons["feed-post-menu-@maya.wrist"]
        if !mayaMenu.waitForExistence(timeout: 3) || !mayaMenu.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(mayaMenu.waitForExistence(timeout: 5))
        mayaMenu.tap()
        XCTAssertTrue(app.buttons["Report Post"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["Report Post"].firstMatch.tap()
        XCTAssertTrue(app.buttons["feed-report-submit"].waitForExistence(timeout: 5))
        app.buttons["feed-report-reason-Spam or scam"].tap()
        app.buttons["feed-report-submit"].tap()
        XCTAssertTrue(app.staticTexts["Report received"].waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-report-confirmation")
        app.buttons["feed-report-done"].tap()

        let julianMenu = app.buttons["feed-post-menu-@julian.collects"]
        if !julianMenu.waitForExistence(timeout: 3) || !julianMenu.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(julianMenu.waitForExistence(timeout: 5))
        julianMenu.tap()
        XCTAssertTrue(app.buttons["Block User"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["Block User"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["Block User"].firstMatch.waitForExistence(timeout: 3) || app.buttons["feed-block-confirm"].firstMatch.waitForExistence(timeout: 2))
        if app.alerts.buttons["Block User"].firstMatch.exists {
            app.alerts.buttons["Block User"].firstMatch.tap()
        } else {
            app.buttons["feed-block-confirm"].firstMatch.tap()
        }
        attachScreenshot(named: "feed-after-block")
        XCTAssertTrue(tabHeader("Feed").waitForExistence(timeout: 5))
    }

    func testProfileStatsEditAndDeleteAccount() throws {
        launchSkippingOnboarding()
        tapTab("Profile")
        XCTAssertTrue(tabHeader("Profile").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Collector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["profile-stat-value"].waitForExistence(timeout: 3))
        for tab in ["collection", "wishlist", "posts"] {
            XCTAssertTrue(app.buttons["profile-tab-\(tab)"].exists, "Missing \(tab) tab")
        }
        attachScreenshot(named: "profile-home")

        app.buttons["profile-log-wear"].tap()
        XCTAssertTrue(app.buttons["add-watch-close"].waitForExistence(timeout: 5), "With no watches, a wrist check starts at Add Watch")
        app.buttons["add-watch-close"].tap()

        XCTAssertTrue(app.buttons["profile-edit"].waitForExistence(timeout: 5))
        app.buttons["profile-edit"].tap()
        XCTAssertTrue(
            app.staticTexts["Edit Profile"].waitForExistence(timeout: 5)
                || app.descendants(matching: .any)["profile-edit-title"].waitForExistence(timeout: 2)
        )
        XCTAssertTrue(app.buttons["profile-edit-close"].waitForExistence(timeout: 3))
        app.buttons["profile-edit-photo"].tap()
        let photo = galleryPickerPhoto()
        XCTAssertTrue(photo.waitForExistence(timeout: 15), "The picker should list photos")
        // The system picker runs out of process, so its cells never report as hittable.
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["profile-edit-photo-remove"].waitForExistence(timeout: 10))
        attachScreenshot(named: "profile-edit-photo")
        let name = app.textFields["profile-edit-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.clearAndType("Justin Guo")
        let handle = app.textFields["profile-edit-handle"]
        handle.tap()
        handle.clearAndType("justin.collects")
        let showsValue = app.switches["profile-edit-show-value"]
        XCTAssertEqual(showsValue.value as? String, "1")
        scrollUntilHittable(showsValue)
        showsValue.switches.firstMatch.tap()
        XCTAssertEqual(showsValue.value as? String, "0")
        attachScreenshot(named: "profile-edit-value-off")
        app.buttons["profile-save"].tap()
        XCTAssertTrue(app.images["Hidden from others"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Justin Guo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["@justin.collects"].waitForExistence(timeout: 3))
        attachScreenshot(named: "profile-edited")
        app.buttons["profile-edit"].tap()
        XCTAssertTrue(app.buttons["profile-edit-photo-remove"].waitForExistence(timeout: 5), "The saved photo should load")
        app.buttons["profile-edit-close"].tap()

        openSettings()
        XCTAssertTrue(app.staticTexts["Free plan · up to 10 watches"].exists)
        attachScreenshot(named: "settings")
        scrollUntilHittable(app.buttons["profile-font-licenses"])
        app.buttons["profile-font-licenses"].tap()
        XCTAssertTrue(app.staticTexts["font-licenses-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["font-licenses-body"].waitForExistence(timeout: 3))
        attachScreenshot(named: "settings-font-licenses")
        app.buttons["font-licenses-close"].tap()
        XCTAssertTrue(app.buttons["font-licenses-close"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        scrollUntilHittable(app.buttons["profile-appearance"])
        app.buttons["profile-appearance"].tap()
        XCTAssertTrue(app.buttons["profile-appearance-dark"].waitForExistence(timeout: 5))
        app.buttons["profile-appearance-dark"].tap()
        attachScreenshot(named: "settings-appearance-dark")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        attachScreenshot(named: "settings-dark")
        app.buttons["profile-blocked-users"].tap()
        XCTAssertTrue(app.staticTexts["No blocked collectors"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        scrollUntilHittable(app.buttons["profile-delete-account"])
        app.buttons["profile-delete-account"].tap()
        XCTAssertTrue(app.alerts["Delete account?"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-delete-confirm")
        app.alerts.buttons["profile-delete-continue"].firstMatch.tap()
        XCTAssertTrue(app.alerts["Delete everything?"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-delete-final")
        app.alerts.buttons["profile-delete-confirm"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Every watch you own, in one place"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-after-delete")
    }

    func testEmptyCollectionAndWishlistShowPrompts() throws {
        launchSkippingOnboarding()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5), "The empty list should ask for the first watch")
        XCTAssertFalse(app.buttons["collection-share"].isEnabled)
        attachScreenshot(named: "collection-empty")

        tapTab("Wishlist")
        XCTAssertTrue(app.buttons["wishlist-tab-For-you"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["wishlist-discover-omega-speedmaster-professional"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["wishlist-tab-Saved"].exists)
        attachScreenshot(named: "wishlist-for-you-browse")
    }

    func testConfirmWatchKeepsMatchedIdentityReadOnly() throws {
        launchSkippingOnboarding()
        enablePaidPlanForScanVerification()
        tapTab("Collection")
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        app.buttons["collection-empty-add"].tap()
        selectWatchFromCameraFirstSearch(referenceID: "rolex-submariner-124060", query: "124060")
        XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 12))
        attachScreenshot(named: "add-watch-scan-result")
        continuePastScanResultIfNeeded()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["Your first watch"].exists)
        XCTAssertEqual(app.staticTexts["aha-watch-value"].label, "Add it to see your gain or loss.")
        XCTAssertFalse(app.staticTexts["aha-estimate"].exists, "The page before already gave the price")
        XCTAssertTrue(app.staticTexts["Rolex"].waitForExistence(timeout: 3) || app.descendants(matching: .any)["field-brand"].exists)
        XCTAssertFalse(app.textFields["field-brand"].exists)
        XCTAssertFalse(app.textFields["field-model"].exists)
        XCTAssertFalse(app.textFields["field-reference"].exists)
        XCTAssertFalse(app.textFields["field-value"].exists)
        XCTAssertTrue(app.textFields["field-cost"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["aha-story"].waitForExistence(timeout: 3))
        attachScreenshot(named: "confirm-watch-readonly")
        app.textFields["field-cost"].tap()
        app.textFields["field-cost"].typeText("9000")
        XCTAssertTrue(app.staticTexts["aha-watch-value"].label.contains("+$1,850"))
        attachScreenshot(named: "confirm-watch-typing")

        app.swipeUp()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "A swipe puts the keyboard away")
        reach(app.buttons["condition-excellent"])
        app.buttons["condition-good"].tap()
        app.buttons["condition-excellent"].tap()
        XCTAssertTrue(app.buttons["condition-excellent"].isSelected)
        XCTAssertFalse(app.buttons["condition-good"].isSelected, "A watch has one condition")
        let box = app.buttons["field-box"]
        reach(box)
        box.tap()
        XCTAssertTrue(box.isSelected)
        XCTAssertFalse(app.buttons["field-papers"].isSelected)
        attachScreenshot(named: "confirm-watch-condition")

        reach(app.buttons["aha-story"])
        app.buttons["aha-story"].tap()
        XCTAssertTrue(app.staticTexts["story-title"].waitForExistence(timeout: 5))
        app.buttons["note-Never polished"].tap()
        app.buttons["note-Bought new"].tap()
        app.buttons["note-Chrono24"].tap()
        XCTAssertTrue(app.buttons["note-Chrono24"].isSelected)
        attachScreenshot(named: "confirm-watch-origin")
        app.swipeUp()
        app.buttons["note-Grail"].tap()
        XCTAssertTrue(app.buttons["note-Grail"].isSelected)
        app.buttons["note-new"].tap()
        XCTAssertTrue(app.textFields["note-new-field"].waitForExistence(timeout: 3))
        app.textFields["note-new-field"].typeText("From Dad")
        attachScreenshot(named: "confirm-watch-new-tag")
        app.buttons["note-new-add"].tap()
        XCTAssertTrue(app.buttons["note-From Dad"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["note-From Dad"].isSelected)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        attachScreenshot(named: "confirm-watch-tags")
        app.buttons["story-done"].tap()
        XCTAssertTrue(app.staticTexts["story-title"].waitForNonExistence(timeout: 5))
        app.buttons["aha-save"].tap()
        XCTAssertTrue(app.buttons["saved-done"].waitForExistence(timeout: 8))
        attachScreenshot(named: "confirm-watch-saved-box")
        app.buttons["saved-done"].tap()
        openSavedWatch("Rolex", screenshot: "confirm-watch-saved")
        let saved = app.descendants(matching: .any)["watch-detail-condition"]
        for _ in 0..<4 where !saved.exists { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["Excellent"].exists, "The condition picked while adding shows on the watch")
    }

    /// Scrolls the form a little at a time until a control is clear of the pinned button.
    private func reach(_ element: XCUIElement) {
        for _ in 0..<8 {
            if element.exists, element.isHittable, element.frame.maxY < app.buttons["aha-save"].frame.minY { return }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.65))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.4)))
        }
        XCTFail("Could not reach \(element)")
    }

    func testScanAnswersWithModelPictureAndSaves() throws {
        try eachAppearance("sure") { look in
            let fact = app.staticTexts["scan-result-fun-fact"]
            XCTAssertTrue(fact.waitForExistence(timeout: 15))
            XCTAssertEqual(fact.label, "Rolex launched the Datejust in 1945 as the first self-winding watch with a date window.")
            XCTAssertTrue(fact.isHittable, "The watch fact is visible without opening a disclosure")
            XCTAssertGreaterThan(fact.frame.minY, app.staticTexts["scan-result-name"].frame.maxY)
            XCTAssertFalse(app.buttons["scan-result-history"].exists, "Identification does not repeat the inline fact in a disclosure")
            requestScanPrice(screenshot: "scan-identified-\(look)")
            XCTAssertTrue(app.staticTexts["scan-result-value"].waitForExistence(timeout: 15))
            XCTAssertEqual(app.staticTexts["scan-result-name"].label, "Rolex Datejust 41")
            let value = app.staticTexts["scan-result-value"], basis = app.staticTexts["scan-result-basis"]
            XCTAssertEqual(value.label, "$9,800 to $13,400")
            XCTAssertEqual(basis.label, "Estimated from similar watches")
            XCTAssertEqual(app.staticTexts["scan-result-sample"].label, "based on 18 listings")
            XCTAssertFalse(app.staticTexts["scan-result-rationale"].exists)
            app.buttons["scan-result-details"].tap()
            XCTAssertTrue(app.staticTexts["scan-result-rationale"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["scan-result-rationale"].label, "The green dial, fluted bezel, and steel bracelet match a Datejust 41.")
            attachScreenshot(named: "gallery-match-evidence-\(look)")
            app.buttons["scan-details-close"].tap()
            XCTAssertTrue(app.buttons["scan-details-close"].waitForNonExistence(timeout: 5))
            app.buttons["scan-result-history"].tap()
            XCTAssertTrue(app.staticTexts["scan-result-fun-fact"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["scan-result-fun-fact"].label, "Rolex launched the Datejust in 1945 as the first self-winding watch with a date window.")
            app.buttons["scan-history-close"].tap()
            XCTAssertTrue(app.buttons["scan-history-close"].waitForNonExistence(timeout: 5))
            attachScreenshot(named: "scan-sure-\(look)")
            openPriceReport(screenshot: "price-report-sure-\(look)")
            enterReference("126334")
            XCTAssertTrue(app.staticTexts["scan-reference-note"].waitForExistence(timeout: 5))
            XCTAssertEqual(value.label, "$9,800 to $13,400", "A reference with no price keeps the one from similar watches")
            attachScreenshot(named: "scan-reference-no-price-\(look)")
            enterReference("126300")
            expectation(for: NSPredicate(format: "label == %@", "$8,650"), evaluatedWith: value)
            waitForExpectations(timeout: 5)
            XCTAssertEqual(basis.label, "Estimate for 126300")
            attachScreenshot(named: "scan-reference-price-\(look)")
            if look == "light" { enterReference("") }
            app.buttons["scan-result-continue"].tap()

            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["field-reference"].exists, look == "dark")
            XCTAssertFalse(app.staticTexts["aha-estimate"].exists, "The page before already gave the price")
            attachScreenshot(named: "scan-confirm-\(look)")
            app.buttons["aha-save"].tap()
            openSavedWatch("Rolex", screenshot: "scan-saved-\(look)")
            XCTAssertTrue(app.staticTexts["watch-detail-value"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["watch-detail-value"].label, look == "dark" ? "$8,650" : "$11,200")
            attachScreenshot(named: "scan-saved-detail-\(look)")
        }
    }

    func testScanWrongAnswerIsOneTapFromSearch() throws {
        try eachAppearance("sure") { _ in
            XCTAssertTrue(app.buttons["scan-result-details"].waitForExistence(timeout: 15))
            app.buttons["scan-result-details"].tap()
            XCTAssertTrue(app.buttons["scan-result-fix"].waitForExistence(timeout: 5))
            app.buttons["scan-result-fix"].tap()
            XCTAssertTrue(app.textFields["add-watch-search"].waitForExistence(timeout: 5))
        }
    }

    private func enterReference(_ text: String) {
        if app.buttons["scan-result-details"].exists {
            app.buttons["scan-result-details"].tap()
        }
        XCTAssertTrue(app.buttons["scan-result-reference"].waitForExistence(timeout: 5))
        app.buttons["scan-result-reference"].tap()
        let field = app.textFields["reference-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        if let old = field.value as? String, old.range(of: #"\d"#, options: .regularExpression) != nil {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        }
        if !text.isEmpty { field.typeText(text) }
        attachScreenshot(named: "scan-reference-tray")
        app.buttons["reference-save"].tap()
        XCTAssertTrue(app.staticTexts["reference-title"].waitForNonExistence(timeout: 5))
    }

    func testScanShowsOwnPhotoWhilePictureIsPending() throws {
        try eachAppearance("pending") { look in
            let button = app.buttons["scan-result-continue"]
            XCTAssertTrue(button.waitForExistence(timeout: 15))
            XCTAssertFalse(button.isEnabled)
            XCTAssertEqual(button.label, "Creating image…")
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            XCTAssertFalse(app.buttons["aha-save"].exists)
            attachScreenshot(named: "scan-image-pending-\(look)")
            app.buttons["add-watch-close"].tap()
            XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        }
    }

    func testScanImageFinishesBeforeOpeningPricePaywall() throws {
        try eachAppearance("slow-artwork") { look in
            let button = app.buttons["scan-result-continue"]
            XCTAssertTrue(button.waitForExistence(timeout: 15))
            XCTAssertEqual(button.label, "Creating image…")
            XCTAssertFalse(button.isEnabled)
            XCTAssertFalse(app.buttons["paywall-close"].exists)
            attachScreenshot(named: "scan-image-generating-\(look)")
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: button)
            waitForExpectations(timeout: 20)
            XCTAssertEqual(button.label, "Find the price")
            XCTAssertFalse(app.buttons["scan-result-save"].exists)
            attachScreenshot(named: "scan-image-ready-\(look)")
            button.tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
            app.buttons["paywall-close"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
            assertScanSaveBelowPrice()
            XCTAssertTrue(button.isEnabled)
        }
    }

    func testScanImageFailureOffersRetryWithoutAdvancing() throws {
        try eachAppearance("artwork-failure") { look in
            let retry = app.buttons["scan-image-retry"]
            XCTAssertTrue(retry.waitForExistence(timeout: 15))
            XCTAssertTrue(app.staticTexts["scan-image-error"].exists)
            XCTAssertFalse(app.buttons["scan-result-continue"].exists)
            retry.tap()
            XCTAssertTrue(retry.waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["paywall-close"].exists)
            XCTAssertFalse(app.buttons["aha-save"].exists)
            attachScreenshot(named: "scan-image-failed-\(look)")
            app.buttons["add-watch-close"].tap()
            XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
        }
    }

    func testScanWithoutAnEstimateNeverShowsZero() throws {
        try eachAppearance("no-estimate") { look in
            requestScanPrice(screenshot: "scan-identified-\(look)")
            XCTAssertTrue(app.staticTexts["scan-result-value"].waitForExistence(timeout: 15))
            XCTAssertEqual(app.staticTexts["scan-result-value"].label, "No estimate yet")
            attachScreenshot(named: "scan-no-estimate-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
            attachScreenshot(named: "scan-no-estimate-confirm-\(look)")
            app.buttons["aha-save"].tap()
            dismissSavedIfNeeded()
            XCTAssertTrue(app.staticTexts["portfolio-value"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["portfolio-value"].label, "No estimate yet")
            openSavedWatch("Rolex", screenshot: "scan-no-estimate-saved-\(look)")
            XCTAssertTrue(app.descendants(matching: .any)["watch-detail-no-value"].waitForExistence(timeout: 5))
            attachScreenshot(named: "scan-no-estimate-detail-\(look)")
        }
    }

    func testScanOffersAChoiceBetweenModels() throws {
        try eachAppearance("choose") { look in
            let option = app.buttons["scan-option-rolex-datejust-36"]
            XCTAssertTrue(option.waitForExistence(timeout: 15))
            attachScreenshot(named: "scan-choose-\(look)")
            option.tap()
            XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["scan-result-name"].label, "Rolex Datejust 36")
        }
    }

    func testScanOfAnUnlistedWatchSavesItsNameAndPrice() throws {
        try eachAppearance("unlisted") { look in
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
            XCTAssertFalse(app.staticTexts["scan-result-fun-fact"].exists, "No fact is invented when the scan has none")
            requestScanPrice(screenshot: "scan-identified-\(look)")
            XCTAssertEqual(app.staticTexts["scan-result-name"].label, "Baltic Aquascaphe")
            XCTAssertTrue(app.descendants(matching: .any)["price-sources"].exists)
            openPriceReport(screenshot: "price-report-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.staticTexts["aha-unlisted-note"].waitForExistence(timeout: 15))
            XCTAssertEqual(app.textFields["field-brand"].value as? String, "Baltic")
            XCTAssertEqual(app.textFields["field-model"].value as? String, "Aquascaphe")
            XCTAssertFalse(app.staticTexts["aha-estimate"].exists)
            attachScreenshot(named: "scan-unlisted-\(look)")
            app.buttons["aha-save"].tap()
            openSavedWatch("Baltic", screenshot: "scan-unlisted-saved-\(look)")
            XCTAssertTrue(app.staticTexts["watch-detail-value"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.descendants(matching: .any)["price-sources"].exists)
            attachScreenshot(named: "scan-unlisted-detail-\(look)")
        }
    }

    func testScanDatesAnOldPrice() throws {
        try eachAppearance("old-price") { look in
            requestScanPrice(screenshot: "scan-identified-\(look)")
            let sources = app.descendants(matching: .any)["price-sources"]
            XCTAssertTrue(sources.waitForExistence(timeout: 15))
            XCTAssertEqual(sources.label, "Based on asking prices at ebay.com on Mar 5, 2026.")
            attachScreenshot(named: "scan-old-price-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
            app.buttons["aha-save"].tap()
            openSavedWatch("Rolex", screenshot: "scan-old-price-saved-\(look)")
            XCTAssertTrue(sources.waitForExistence(timeout: 5))
            XCTAssertEqual(sources.label, "Based on asking prices at ebay.com on Mar 5, 2026.")
            attachScreenshot(named: "scan-old-price-detail-\(look)")
        }
    }

    func testScanSaysWhenItIsStillLookingForAPrice() throws {
        try eachAppearance("pricing") { look in
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.staticTexts["scan-price-search-title"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            XCTAssertFalse(app.buttons["aha-save"].exists)
            XCTAssertFalse(app.buttons["scan-result-continue"].exists)
            attachScreenshot(named: "scan-pricing-\(look)")
            app.buttons["scan-price-cancel"].tap()
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.buttons["scan-result-continue"].label, "Continue without a price")
            XCTAssertEqual(app.staticTexts["scan-result-name"].label, "Rolex Datejust 41")
            app.buttons["scan-price-retry"].tap()
            XCTAssertTrue(app.staticTexts["scan-price-search-title"].waitForExistence(timeout: 5))
            app.buttons["scan-price-back"].tap()
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 5))
            attachScreenshot(named: "scan-pricing-cancelled-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
            XCTAssertFalse(app.staticTexts["aha-watch-value"].exists)
            attachScreenshot(named: "scan-pricing-confirm-\(look)")
            app.buttons["aha-save"].tap()
            dismissSavedIfNeeded()
            XCTAssertEqual(app.staticTexts["portfolio-value"].label, "No estimate yet")
        }
    }

    func testScanPriceSearchCompletesBeforeOwnership() throws {
        try eachAppearance("price-ready") { look in
            XCTAssertTrue(app.staticTexts["building-title"].waitForExistence(timeout: 3))
            attachScreenshot(named: "atelier-reading-\(look)")
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
            XCTAssertTrue(app.staticTexts["scan-result-fun-fact"].exists)
            attachScreenshot(named: "atelier-reveal-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.staticTexts["scan-price-search-title"].waitForExistence(timeout: 3))
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            XCTAssertFalse(app.buttons["aha-save"].exists)
            attachScreenshot(named: "atelier-price-search-\(look)")
            XCTAssertTrue(app.staticTexts["scan-result-value"].waitForExistence(timeout: 15))
            XCTAssertTrue(app.staticTexts["scan-price-search-title"].waitForNonExistence(timeout: 3))
            XCTAssertEqual(app.buttons["scan-result-continue"].label, "Continue")
            XCTAssertLessThanOrEqual(app.buttons["scan-result-history"].frame.maxY + 8, app.buttons["scan-result-continue"].frame.minY,
                                     "The last detail row stays clear of the pinned action")
            attachScreenshot(named: "atelier-price-result-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
            attachScreenshot(named: "atelier-ownership-\(look)")
            app.buttons["aha-save"].tap()
            XCTAssertTrue(app.buttons["saved-done"].waitForExistence(timeout: 8))
            attachScreenshot(named: "atelier-saved-\(look)")
        }
    }

    func testScanWaitingHeadersRotateDuringRealMotion() throws {
        app.launchArguments = ["-UITestMode", "-UITestRealTime", "-UITestSkipOnboarding", "-UITestScan", "price-ready"]
        app.launch()
        enablePaidPlanForScanVerification()
        scrollUntilClearOfTabBar(app.buttons["collection-empty-add"])
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
        app.buttons["add-watch-shutter"].tap()
        captureCaseback()
        let reading = app.staticTexts["building-title"]
        XCTAssertTrue(reading.waitForExistence(timeout: 3))
        let first = reading.value as? String
        attachScreenshot(named: "scan-motion-reading-first")
        XCTAssertTrue(waitUntil(timeout: 5) { reading.exists && reading.value as? String != first })
        XCTAssertTrue((reading.value as? String)?.hasSuffix("…") == true)
        attachScreenshot(named: "scan-motion-reading-rotated")
        XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
        app.buttons["scan-result-continue"].tap()
        let pricing = app.staticTexts["scan-price-search-title"]
        XCTAssertTrue(pricing.waitForExistence(timeout: 3))
        let priceFirst = pricing.value as? String
        attachScreenshot(named: "scan-motion-price-first")
        XCTAssertTrue(waitUntil(timeout: 5) { pricing.exists && pricing.value as? String != priceFirst })
        XCTAssertTrue((pricing.value as? String)?.hasSuffix("…") == true)
        attachScreenshot(named: "scan-motion-price-rotated")
        XCTAssertTrue(app.staticTexts["scan-result-value"].waitForExistence(timeout: 15))
    }

    func testScanPriceAccessFailureOpensPaywall() throws {
        try eachAppearance("price-access") { look in
            XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 9))
            XCTAssertTrue(app.descendants(matching: .any)["paywall-scan-watch"].exists)
            attachScreenshot(named: "scan-price-access-paywall-\(look)")
            app.buttons["paywall-close"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
            XCTAssertFalse(app.buttons["rescue-open"].exists)
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            assertScanSaveBelowPrice()
            attachScreenshot(named: "scan-price-access-dismissed-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
            app.buttons["paywall-close"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
            assertScanSaveBelowPrice()
            app.buttons["scan-result-save"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
            app.buttons["aha-save"].tap()
            XCTAssertTrue(app.staticTexts["saved-collection-total"].waitForExistence(timeout: 8))
            XCTAssertEqual(app.staticTexts["saved-collection-total"].label, "Your watch and its details are saved.")
        }
    }

    func testScanPricePurchaseWithDelayedAccessDoesNotReopenPaywall() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "price-access"]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        app.buttons["collection-empty-add"].tap()
        app.buttons["add-watch-shutter"].tap()
        captureCaseback()
        XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
        app.buttons["scan-result-continue"].tap()
        XCTAssertTrue(app.buttons["paywall-start-trial"].waitForExistence(timeout: 5))
        app.buttons["paywall-start-trial"].tap()
        if app.buttons["notification-not-now"].waitForExistence(timeout: 5) {
            app.buttons["notification-not-now"].tap()
        }
        XCTAssertTrue(app.staticTexts["scan-result-value"].waitForExistence(timeout: 9))
        XCTAssertEqual(app.staticTexts["scan-result-value"].label, "Price access isn’t ready")
        XCTAssertFalse(app.buttons["paywall-close"].exists)
        XCTAssertTrue(app.buttons["scan-price-retry"].exists)
        attachScreenshot(named: "scan-price-purchase-awaiting-access")
        app.buttons["scan-result-continue"].tap()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
    }

    func testScanPriceJourneyAtLargeText() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "price-ready",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        enablePaidPlanForScanVerification()
        scrollUntilClearOfTabBar(app.buttons["collection-empty-add"])
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
        app.buttons["add-watch-shutter"].tap()
        captureCaseback()
        XCTAssertTrue(app.staticTexts["building-title"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["scan-reading-cancel"].isHittable)
        attachScreenshot(named: "atelier-reading-large-text")
        XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["scan-result-continue"].isHittable)
        attachScreenshot(named: "atelier-reveal-large-text")
        app.buttons["scan-result-continue"].tap()
        XCTAssertTrue(app.staticTexts["scan-price-search-title"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["scan-price-cancel"].isHittable)
        attachScreenshot(named: "atelier-price-search-large-text")
        XCTAssertTrue(app.buttons["scan-result-continue"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["scan-result-continue"].isHittable)
        scrollUntilHittable(app.staticTexts["scan-result-value"])
        for _ in 0..<4 where app.staticTexts["scan-result-value"].frame.maxY > app.buttons["scan-result-continue"].frame.minY - 8 { app.swipeUp() }
        attachScreenshot(named: "atelier-price-result-large-text")
        app.buttons["scan-result-continue"].tap()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
        reach(app.buttons["condition-good"])
        app.buttons["condition-good"].tap()
        reach(app.buttons["field-box"])
        app.buttons["field-box"].tap()
        reach(app.buttons["field-papers"])
        app.buttons["field-papers"].tap()
        XCTAssertGreaterThan(app.buttons["field-papers"].frame.minY, app.buttons["field-box"].frame.maxY,
                             "Extras stack at accessibility sizes so their labels stay whole")
        attachScreenshot(named: "atelier-ownership-large-text")
        app.buttons["aha-save"].tap()
        XCTAssertTrue(app.buttons["saved-done"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["saved-done"].isHittable)
        attachScreenshot(named: "atelier-saved-large-text")
        scrollUntilHittable(app.staticTexts["saved-collection-total"])
        attachScreenshot(named: "atelier-saved-value-large-text")
    }

    func testScanThatCannotAnswerOffersAWayForward() throws {
        for (scan, title) in [
            ("unknown", "We can’t tell which watch this is"),
            ("offline", "You’re offline"),
            ("daily-limit", "You’ve used today’s scans")
        ] {
            try eachAppearance(scan) { look in
                XCTAssertTrue(app.staticTexts["scan-prompt-title"].waitForExistence(timeout: 15))
                XCTAssertEqual(app.staticTexts["scan-prompt-title"].label, title)
                XCTAssertTrue(app.buttons["scan-prompt-search"].isHittable)
                XCTAssertTrue(app.buttons["scan-prompt-manual"].isHittable)
                attachScreenshot(named: "scan-\(scan)-\(look)")
                if look == "light" {
                    app.buttons["scan-prompt-search"].tap()
                    XCTAssertTrue(app.textFields["add-watch-search"].waitForExistence(timeout: 5))
                } else {
                    app.buttons["scan-prompt-manual"].tap()
                    XCTAssertTrue(app.textFields["field-brand"].waitForExistence(timeout: 5))
                }
            }
        }
    }

    func testScanWarnsAboutGlareAndBlurBeforeItRuns() throws {
        for (scan, title) in [("glare", "Tilt slightly to cut glare"), ("blur", "Hold steady for a sharper dial")] {
            try eachAppearance(scan) { look in
                XCTAssertTrue(app.staticTexts["scan-prompt-title"].waitForExistence(timeout: 15))
                XCTAssertEqual(app.staticTexts["scan-prompt-title"].label, title)
                attachScreenshot(named: "scan-\(scan)-\(look)")
                if look == "light" {
                    app.buttons["scan-prompt-retake"].tap()
                    XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
                } else {
                    app.buttons["scan-prompt-use-anyway"].tap()
                    captureCaseback()
                    XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 15))
                }
            }
        }
    }

    func testManualConfirmWatchKeepsIdentityEditable() throws {
        defer { XCUIDevice.shared.appearance = .light }
        for (look, appearance) in [("light", XCUIDevice.Appearance.light), ("dark", .dark)] {
            XCUIDevice.shared.appearance = appearance
            launchSkippingOnboarding()
            openManualEntry()
            XCTAssertFalse(app.buttons["manual-continue"].isEnabled)
            XCTAssertFalse(app.textFields["field-cost"].exists)
            attachScreenshot(named: "manual-entry-empty-\(look)")
            app.textFields["field-brand"].tap()
            app.textFields["field-brand"].typeText("Baltic\n")
            app.textFields["field-model"].typeText("Aquascaphe")
            app.buttons["manual-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.textFields["field-cost"].exists)
            XCTAssertFalse(app.textFields["field-brand"].exists)
            attachScreenshot(named: "manual-ownership-\(look)")
            app.buttons["manual-edit-identity"].tap()
            XCTAssertTrue(app.textFields["field-brand"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.textFields["field-model"].value as? String, "Aquascaphe")
            app.buttons["manual-back"].tap()
            XCTAssertTrue(app.buttons["add-watch-manual"].waitForExistence(timeout: 5))
            app.buttons["add-watch-manual"].tap()
            XCTAssertTrue(app.textFields["field-model"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.textFields["field-model"].value as? String, "Aquascaphe")
            app.buttons["add-watch-close"].tap()
            XCTAssertTrue(app.buttons["manual-keep-editing"].waitForExistence(timeout: 5))
            attachScreenshot(named: "manual-unsaved-\(look)")
            app.buttons["manual-keep-editing"].tap()
            XCTAssertTrue(app.buttons["manual-keep-editing"].waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.buttons["manual-continue"].waitForExistence(timeout: 5))
            app.buttons["manual-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
            app.buttons["aha-save"].tap()
            XCTAssertTrue(app.staticTexts["saved-watch-title"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["saved-watch-title"].label, "Baltic Aquascaphe")
            XCTAssertEqual(app.staticTexts["saved-collection-total"].label, "Your watch and its details are saved.")
            attachScreenshot(named: "manual-saved-\(look)")
            openSavedWatch("Baltic", screenshot: "manual-collection-\(look)")
            XCTAssertTrue(app.descendants(matching: .any)["watch-detail-no-value"].exists)
            attachScreenshot(named: "manual-detail-\(look)")
        }
    }

    func testManualSuggestionsPreserveOwnershipAndExactValue() throws {
        launchSkippingOnboarding()
        enablePaidPlanForScanVerification()
        openManualEntry()
        app.buttons["manual-brand-Rolex"].tap()
        app.textFields["field-model"].typeText("Submariner\n")
        let suggestion = app.buttons["manual-suggestion-rolex-submariner-124060"]
        scrollManualControl(suggestion)
        attachScreenshot(named: "manual-catalog-suggestions")
        suggestion.tap()
        XCTAssertEqual(app.textFields["field-reference"].value as? String, "124060")
        attachScreenshot(named: "manual-catalog-filled")
        app.buttons["manual-continue"].tap()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
        app.textFields["field-cost"].tap()
        app.textFields["field-cost"].typeText("8000.25")
        app.swipeUp()
        scrollManualControl(app.buttons["manual-add-value"])
        app.buttons["manual-add-value"].tap()
        let value = app.textFields["field-value"]
        scrollManualControl(value)
        value.tap()
        value.typeText("9000.75")
        app.swipeDown()
        scrollManualControl(app.buttons["condition-good"])
        app.buttons["condition-good"].tap()
        XCTAssertTrue(app.buttons["condition-good"].isSelected)
        scrollManualControl(app.buttons["field-box"])
        app.buttons["field-box"].tap()
        scrollManualControl(app.buttons["manual-edit-identity"])
        app.buttons["manual-edit-identity"].tap()
        app.textFields["field-model"].tap()
        app.textFields["field-model"].clearAndType("Custom diver\n")
        XCTAssertFalse(app.descendants(matching: .any)["manual-catalog-selected"].exists)
        app.buttons["manual-continue"].tap()
        XCTAssertEqual(app.textFields["field-cost"].value as? String, "8,000.25")
        scrollManualControl(value)
        XCTAssertEqual(value.value as? String, "9,000.75")
        attachScreenshot(named: "manual-ownership-valued")
        app.buttons["aha-save"].tap()
        XCTAssertTrue(app.staticTexts["saved-collection-total"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["saved-collection-total"].label, "$9,000.75", "A collector's valuation is not multiplied by condition or extras")
        openSavedWatch("Rolex", screenshot: "manual-valued-collection")
        XCTAssertEqual(app.staticTexts["watch-detail-name"].label, "Rolex Custom diver")
        XCTAssertEqual(app.staticTexts["watch-detail-value"].label, "$9,000.75")
    }

    func testManualEntryAtLargeTextAndDiscard() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        openManualEntry()
        attachScreenshot(named: "manual-entry-large-text")
        scrollManualControl(app.textFields["field-brand"])
        app.textFields["field-brand"].tap()
        app.textFields["field-brand"].typeText("Audemars Piguet\n")
        app.textFields["field-model"].typeText("Royal Oak Offshore Chronograph\n")
        XCTAssertTrue(app.buttons["manual-continue"].isHittable)
        app.buttons["manual-continue"].tap()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["aha-save"].isHittable)
        attachScreenshot(named: "manual-ownership-large-text")
        scrollManualControl(app.buttons["condition-excellent"])
        app.buttons["condition-excellent"].tap()
        XCTAssertTrue(app.buttons["condition-excellent"].isSelected)
        attachScreenshot(named: "manual-condition-large-text")
        app.buttons["add-watch-close"].tap()
        XCTAssertTrue(app.buttons["manual-discard"].waitForExistence(timeout: 5))
        app.buttons["manual-discard"].tap()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 5))
    }

    func testManualPhotoAndInvalidAmount() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestPhotoAdjustment"]
        app.launch()
        openManualEntry()
        app.buttons["manual-photo"].tap()
        XCTAssertTrue(app.buttons["manual-photo-remove"].waitForExistence(timeout: 10))
        app.textFields["field-brand"].tap()
        app.textFields["field-brand"].typeText("Baltic\n")
        app.textFields["field-model"].typeText("Aquascaphe\n")
        attachScreenshot(named: "manual-personal-photo")
        app.buttons["manual-continue"].tap()
        let cost = app.textFields["field-cost"]
        XCTAssertTrue(cost.waitForExistence(timeout: 5))
        cost.tap()
        cost.typeText("12.345")
        XCTAssertFalse(app.buttons["aha-save"].isEnabled)
        cost.clearAndType("12.34")
        XCTAssertTrue(app.buttons["aha-save"].isEnabled)
        app.swipeDown()
        scrollManualControl(app.buttons["manual-edit-identity"])
        app.buttons["manual-edit-identity"].tap()
        XCTAssertTrue(app.buttons["manual-photo-remove"].waitForExistence(timeout: 5))
        app.buttons["manual-photo-remove"].tap()
        XCTAssertFalse(app.buttons["manual-photo-remove"].exists)
        app.buttons["manual-photo"].tap()
        XCTAssertTrue(app.buttons["manual-photo-remove"].waitForExistence(timeout: 10))
        app.buttons["manual-continue"].tap()
        app.buttons["aha-save"].tap()
        XCTAssertTrue(app.staticTexts["saved-watch-title"].waitForExistence(timeout: 5))
        attachScreenshot(named: "manual-personal-photo-saved")
        XCTAssertEqual(app.buttons["saved-scan-another"].label, "Add another by hand")
        app.buttons["saved-scan-another"].tap()
        XCTAssertTrue(app.textFields["field-brand"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["manual-continue"].isEnabled)
        XCTAssertFalse(app.buttons["manual-photo-remove"].exists)
    }

    private func openManualEntry() {
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        scrollUntilClearOfTabBar(app.buttons["collection-empty-add"])
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-manual"].waitForExistence(timeout: 5))
        app.buttons["add-watch-manual"].tap()
        XCTAssertTrue(app.textFields["field-brand"].waitForExistence(timeout: 5))
    }

    /// Keep form controls above the sticky action, including with the keyboard or large text.
    private func scrollManualControl(_ element: XCUIElement) {
        for _ in 0..<12 {
            let footer = app.buttons["aha-save"].exists ? app.buttons["aha-save"] : app.buttons["manual-continue"]
            let progress = app.staticTexts["manual-progress"]
            let bottom = min(footer.frame.minY - 40, progress.exists ? progress.frame.minY - 16 : app.frame.maxY)
            if element.exists, element.frame.minY >= 110, element.frame.maxY < bottom, element.isHittable { return }
            let startY = min(bottom - 20, app.frame.height * 0.7)
            let endY = max(140, startY - 230)
            let lower = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * 0.5, dy: startY))
            let upper = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * 0.5, dy: endY))
            if element.exists, element.frame.minY < 110 {
                upper.press(forDuration: 0.05, thenDragTo: lower)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper)
            }
        }
        XCTFail("Manual control stayed outside the visible form: \(element.identifier)")
    }

    func testFreeCapOpensPaywallOnAddWatch() throws {
        launchOnFreePlan(ownedWatches: 9)
        addOwnedWatchFromSearch(referenceID: "tudor-black-bay-58", query: "Black Bay 58")
        tapTab("Collection")
        XCTAssertTrue(app.buttons["collection-add"].waitForExistence(timeout: 5))
        app.buttons["collection-add"].tap()
        XCTAssertTrue(app.staticTexts["Room for the whole collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Free holds 10 watches. Upgrade to add another watch to your collection."].waitForExistence(timeout: 3))
        attachScreenshot(named: "paywall-free-cap-add")
        continueFreeThroughRescuePaywall()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 5))
        XCTAssertTrue(collectionWatchRow("Rolex").waitForExistence(timeout: 5))
    }

    func testFreeCapOnWishlistMoveKeepsItem() throws {
        launchOnFreePlan(ownedWatches: 10)
        tapTab("Wishlist")
        XCTAssertTrue(app.buttons["wishlist-tab-For-you"].waitForExistence(timeout: 5))
        // The ten-watch fixture already owns a Snowflake; choose a watch outside that fixture.
        tapWishlistTab("wishlist-tab-Panerai")
        let heart = app.buttons["wishlist-heart-panerai-luminor"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        heart.tap()
        tapWishlistTab("wishlist-tab-Saved")
        XCTAssertTrue(wishlistWatchRow("Panerai").waitForExistence(timeout: 5))

        wishlistWatchRow("Panerai").tap()
        tapMoveToCollection("Panerai")
        XCTAssertTrue(app.buttons["move-confirm"].waitForExistence(timeout: 5))
        app.buttons["move-confirm"].tap()
        XCTAssertTrue(app.staticTexts["Free holds 10 watches. Upgrade to add another watch to your collection."].waitForExistence(timeout: 5))
        attachScreenshot(named: "paywall-free-cap-wishlist")
        continueFreeThroughRescuePaywall()

        app.buttons["watch-detail-back"].tap()
        tapWishlistTab("wishlist-tab-Saved")
        XCTAssertTrue(wishlistWatchRow("Panerai").waitForExistence(timeout: 5))
        tapTab("Collection")
        XCTAssertFalse(collectionWatchRow("Panerai").waitForExistence(timeout: 2))
        XCTAssertTrue(collectionWatchRow("Rolex").waitForExistence(timeout: 5))
    }

    func testFeedEmptyWhenAllAuthorsBlockedOffersBlockedUsers() throws {
        launchSkippingOnboarding()
        unlockFeedFromProfile()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))

        for handle in ["@maya.wrist", "@julian.collects", "@elena.daily", "@noah.keeps"] {
            blockAuthor(handle: handle)
        }

        XCTAssertTrue(app.staticTexts["Your feed is quiet"].waitForExistence(timeout: 5))
        let manageBlocked = app.buttons["feed-manage-blocked"].exists
            ? app.buttons["feed-manage-blocked"]
            : app.buttons["Manage Blocked Users"]
        XCTAssertTrue(manageBlocked.waitForExistence(timeout: 3))
        attachScreenshot(named: "feed-empty-blocked")
        manageBlocked.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["feed-blocked-popup"].waitForExistence(timeout: 5)
                || app.navigationBars["Blocked Users"].waitForExistence(timeout: 2)
                || app.staticTexts["Blocked Users"].waitForExistence(timeout: 2),
            "Blocked Users pop-up did not appear"
        )
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 3))
        attachScreenshot(named: "feed-blocked-users-sheet")
    }

    func testPrimaryPaywallDismissOpensTheGiftAndXKeepsFree() throws {
        launchSkippingOnboarding()
        openSettings()
        XCTAssertTrue(app.buttons["profile-upgrade"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["profile-upgrade"].isHittable)
        app.buttons["profile-upgrade"].tap()

        XCTAssertTrue(app.staticTexts["Room for the whole collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Annual"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["$4.16/mo"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Billed $49.99/year"].exists)
        XCTAssertTrue(app.buttons["paywall-annual"].exists)
        XCTAssertTrue(app.buttons["paywall-monthly"].exists)
        XCTAssertTrue(app.buttons["paywall-lifetime"].exists)
        XCTAssertTrue(app.buttons["paywall-monthly"].isHittable, "Monthly stays fully visible above the trial CTA")
        XCTAssertTrue(app.buttons["paywall-lifetime"].isHittable, "Lifetime stays fully visible above the trial CTA")
        XCTAssertLessThan(
            app.buttons["paywall-lifetime"].frame.maxY,
            app.buttons["paywall-start-trial"].frame.minY,
            "All three plan cards sit above the sticky trial CTA"
        )
        attachScreenshot(named: "paywall-primary-annual")

        XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
        app.buttons["paywall-close"].tap()
        XCTAssertTrue(app.staticTexts["Before you go"].waitForExistence(timeout: 5))
        attachScreenshot(named: "paywall-rescue-wrapped")
        openRescueGift()
        XCTAssertTrue(app.staticTexts["50% off"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["A welcome gift for your collection"].exists)
        XCTAssertTrue(app.staticTexts["$24.99/year"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["rescue-annual-monthly"].firstMatch.label.contains("$2.08/mo"))
        XCTAssertFalse(app.buttons["rescue-continue-free"].exists)
        attachScreenshot(named: "paywall-rescue-annual")

        app.buttons["rescue-close"].tap()
        XCTAssertTrue(app.staticTexts["Free plan · up to 10 watches"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-after-rescue")
    }

    func testRescuePaywallClaimRecordsDiscountedStandard() throws {
        launchSkippingOnboarding()
        openSettings()
        XCTAssertTrue(app.buttons["profile-upgrade"].waitForExistence(timeout: 5))
        app.buttons["profile-upgrade"].tap()
        XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
        app.buttons["paywall-close"].tap()
        openRescueGift()
        XCTAssertTrue(app.buttons["rescue-claim"].waitForExistence(timeout: 5))
        attachScreenshot(named: "paywall-rescue-claim")
        app.buttons["rescue-claim"].tap()

        XCTAssertTrue(app.staticTexts["Annual plan rescue"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-annual-rescue")
    }

    func testLifetimePlanHidesTheSettingsUpgradePill() throws {
        launchSkippingOnboarding()
        openSettings()
        let lifetime = app.buttons["tester-tier-lifetime"]
        for _ in 0..<6 where !lifetime.isHittable { app.swipeUp() }
        XCTAssertTrue(lifetime.waitForExistence(timeout: 5))
        lifetime.tap()
        XCTAssertTrue(app.staticTexts["Lifetime plan"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["profile-upgrade"].exists, "Lifetime is the top tier, so Settings hides Upgrade")
        attachScreenshot(named: "settings-lifetime-no-upgrade")
    }

    func testFirstWatchRevealShowsTotalThenPaywallOnce() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestFreePlan"]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        app.buttons["collection-empty-add"].tap()
        selectWatchFromCameraFirstSearch(referenceID: "rolex-submariner-124060", query: "124060")
        continuePastScanResultIfNeeded()
        let save = app.buttons["aha-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 8))
        if !save.isHittable { app.swipeUp() }
        save.tap()

        let total = app.staticTexts["saved-collection-total"]
        XCTAssertTrue(total.waitForExistence(timeout: 8), "The one-time reveal shows the collection total")
        XCTAssertTrue(total.label.contains("$"), "The reveal total stays unblurred")
        attachScreenshot(named: "first-watch-reveal-total")
        app.buttons["saved-done"].tap()

        XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 8), "See my collection opens the paywall once")
        attachScreenshot(named: "first-watch-reveal-paywall")
        continueFreeThroughRescuePaywall()

        let collection = app.scrollViews.containing(.other, identifier: "watch-row-Rolex").firstMatch
        let lock = collection.buttons["price-unlock"]
        XCTAssertTrue(lock.waitForExistence(timeout: 5), "After the reveal, free prices lock")
        XCTAssertEqual(lock.label, "Locked, unlock with Pro")
        XCTAssertFalse(app.buttons["Unlock"].exists, "Locked prices use a quiet lock, not an Unlock pill")
        attachScreenshot(named: "collection-prices-locked")
        let row = collectionWatchRow("Rolex")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The locked row keeps its watch-row identifier")
        let leakedPrice = collection.staticTexts.matching(NSPredicate(format: "label MATCHES %@", #"\$[0-9,]+"#)).firstMatch
        XCTAssertFalse(leakedPrice.exists, "A locked Collection must not expose dollar amounts")
        row.tap()
        XCTAssertTrue(app.staticTexts["watch-detail-name"].waitForExistence(timeout: 5), "A row tap opens the watch")
        app.buttons["watch-detail-back"].tap()

        tapTab("Wishlist")
        tapTab("Collection")
        XCTAssertFalse(app.buttons["paywall-close"].waitForExistence(timeout: 2), "The reveal paywall does not open a second time")
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Unlock"].exists)
    }

    func testCaptureTenCoreScreens() throws {
        app.launchArguments = ["-UITestMode"]
        app.launch()
        completeOnboarding(attachShots: false)

        app.terminate()
        app.launchArguments = ["-UITestMode", "-UITestDemoCollection"]
        app.launch()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 5))
        XCTAssertTrue(collectionWatchRow("Rolex").waitForExistence(timeout: 5))
        attachScreenshot(named: "04-collection-portfolio")

        let rolex = collectionWatchRow("Rolex")
        scrollUntilClearOfTabBar(rolex)
        XCTAssertTrue(rolex.isHittable, "Rolex collection row was not hittable")
        rolex.tap()
        XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
        attachScreenshot(named: "05-watch-detail")
        app.buttons["watch-detail-back"].tap()

        tapTab("Wishlist")
        XCTAssertTrue(app.buttons["wishlist-tab-For-you"].waitForExistence(timeout: 5))
        addGrandSeikoFromWishlistCatalog()
        tapWishlistTab("wishlist-tab-Saved")
        XCTAssertTrue(wishlistWatchRow("Grand Seiko").waitForExistence(timeout: 5))
        attachScreenshot(named: "06-wishlist")

        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        revealLockedFeedInviteOverlay()
        XCTAssertTrue(app.staticTexts["Unlock the Feed"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-redeem"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["feed-redeem"].isHittable)
        attachScreenshot(named: "07-feed-locked")
        app.buttons["feed-invite-close"].tap()
        XCTAssertFalse(
            app.staticTexts["Unlock the Feed"].waitForExistence(timeout: 2),
            "Invite overlay stayed on screen after close"
        )

        unlockFeedFromProfile()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        attachScreenshot(named: "08-feed-unlocked")
        app.buttons["feed-compose"].tap()
        XCTAssertTrue(app.staticTexts["New post"].waitForExistence(timeout: 5))
        attachScreenshot(named: "09-feed-compose")
        app.buttons["feed-compose-close"].tap()

        tapTab("Profile")
        XCTAssertTrue(tabHeader("Profile").waitForExistence(timeout: 5))
        for _ in 0..<4 {
            app.swipeDown()
        }
        XCTAssertTrue(app.staticTexts["Collector"].waitForExistence(timeout: 5))
        attachScreenshot(named: "10-profile")

        // Shared Gallery tokens must stay legible on the evening canvas too.
        defer { XCUIDevice.shared.appearance = .light }
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestCollectionCount", "3"]
        app.launch()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 8))
        attachScreenshot(named: "gallery-collection-dark")
        let darkWatch = collectionWatchRow("Rolex")
        scrollUntilClearOfTabBar(darkWatch)
        darkWatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["watch-detail-name"].waitForExistence(timeout: 5))
        attachScreenshot(named: "gallery-watch-detail-dark")
        app.buttons["watch-detail-back"].tap()
        for tab in ["Wishlist", "Feed", "Leaderboard", "Profile"] {
            tapTab(tab)
            attachScreenshot(named: "gallery-\(tab.lowercased())-dark")
        }
        openSettings()
        attachScreenshot(named: "gallery-settings-dark")
    }

    private func openRescueGift() {
        let open = app.buttons["rescue-open"]
        XCTAssertTrue(open.waitForExistence(timeout: 5), "The gift did not land")
        open.tap()
        XCTAssertTrue(app.buttons["rescue-claim"].waitForExistence(timeout: 5), "The gift did not open")
    }

    private func continueFreeThroughRescuePaywall() {
        let close = app.buttons["paywall-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5), "Primary paywall close button missing")
        close.tap()
        let rescueClose = app.buttons["rescue-close"]
        XCTAssertTrue(rescueClose.waitForExistence(timeout: 5), "Rescue paywall close button missing")
        rescueClose.tap()
        XCTAssertTrue(rescueClose.waitForNonExistence(timeout: 5), "Rescue paywall did not close")
    }

    /// Hook to an empty Free Collection.
    private func completeOnboarding(attachShots: Bool) {
        func shot(_ name: String) {
            if attachShots { attachScreenshot(named: name) }
        }
        XCTAssertTrue(app.staticTexts["Every watch you own, in one place"].waitForExistence(timeout: 5))
        shot("onboarding-hook")
        XCTAssertFalse(app.buttons["hook-get-started"].exists, "Apple is the only way in")
        app.buttons["hook-apple"].tap()

        XCTAssertTrue(app.staticTexts["What do you want help with?"].waitForExistence(timeout: 5))
        shot("onboarding-goal")
        tapOption("goal-trackValue")

        XCTAssertTrue(app.staticTexts["What’s your favorite brand?"].waitForExistence(timeout: 5))
        shot("onboarding-brand")
        tapOption("brand-Rolex")

        XCTAssertTrue(app.staticTexts["Rolex is up 6.4% in a year"].waitForExistence(timeout: 5))
        shot("onboarding-brand-insight")
        app.buttons["brand-insight-continue"].tap()

        scanSampleWatch(shot: shot)
        XCTAssertTrue(app.buttons["years-several"].waitForExistence(timeout: 5))
        shot("onboarding-years")
        tapOption("years-several")

        let box = app.descendants(matching: .any)["size-box"]
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        box.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1))
            .press(forDuration: 0.1, thenDragTo: box.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
        XCTAssertEqual(app.staticTexts["size-count"].label, "8")
        shot("onboarding-size")
        app.buttons["size-save"].tap()

        XCTAssertTrue(app.staticTexts["size-insight-percent"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["size-insight-percent"].label, "Top 1.6%")
        shot("onboarding-size-insight")
        app.buttons["size-insight-continue"].tap()

        XCTAssertTrue(app.staticTexts["worth-total"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["worth-total"].label, "$10,850")
        app.buttons["worth-omega-speedmaster-professional"].tap()
        XCTAssertEqual(app.staticTexts["worth-total"].label, "$17,250")
        shot("onboarding-worth")
        app.buttons["worth-continue"].tap()

        XCTAssertTrue(app.buttons["frequency-weekly"].waitForExistence(timeout: 5))
        shot("onboarding-frequency")
        tapOption("frequency-weekly")

        let dial = app.descendants(matching: .any)["tracked-dial"]
        XCTAssertTrue(dial.waitForExistence(timeout: 5))
        dial.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08))
            .press(forDuration: 0.1, thenDragTo: dial.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)))
        XCTAssertGreaterThan(Int(dial.value as? String ?? "") ?? 0, 5, "Turning the bezel clockwise adds prices")
        shot("onboarding-tracked")
        app.buttons["tracked-save"].tap()

        XCTAssertTrue(app.staticTexts["price-time-amount"].waitForExistence(timeout: 5))
        shot("onboarding-price-time")
        app.buttons["price-time-continue"].tap()

        XCTAssertTrue(app.buttons["alerts-sell"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["alerts-sell"].isSelected, "The goal picks the first example")
        shot("onboarding-alerts")
        app.buttons["alerts-buy"].tap()
        app.buttons["alerts-continue"].tap()

        XCTAssertTrue(app.buttons["community-like"].firstMatch.waitForExistence(timeout: 5))
        shot("onboarding-community")
        app.buttons["community-continue"].tap()

        XCTAssertTrue(app.staticTexts["ratings-title"].waitForExistence(timeout: 5))
        shot("onboarding-ratings")
        app.buttons["ratings-continue"].tap()

        XCTAssertTrue(app.textFields["username-field"].waitForExistence(timeout: 5))
        shot("onboarding-name")
        app.buttons["name-save"].tap()

        enterBirthday(year: "1976", shot: shot)

        XCTAssertTrue(app.staticTexts["goal-plan-title"].waitForExistence(timeout: 5))
        shot("onboarding-goal-plan")
        app.buttons["goal-plan-continue"].tap()

        XCTAssertTrue(app.staticTexts["personalizing-title"].waitForExistence(timeout: 5))
        shot("onboarding-personalizing")

        XCTAssertTrue(app.staticTexts["Know what every watch is worth"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["$4.16/mo"].exists)
        XCTAssertTrue(app.staticTexts["Billed $49.99/year"].exists)
        XCTAssertTrue(app.staticTexts["$9.99/mo"].exists)
        XCTAssertTrue(app.staticTexts["Billed monthly"].exists)
        XCTAssertTrue(app.staticTexts["Save 58%"].exists)
        XCTAssertTrue(app.staticTexts["$149.99"].exists)
        shot("onboarding-paywall")
        continueFreeThroughRescuePaywall()
    }

    private func scanSampleWatch(shot: (String) -> Void = { _ in }) {
        XCTAssertTrue(app.buttons["scan-start"].waitForExistence(timeout: 5))
        shot("onboarding-scan")
        app.buttons["scan-start"].tap()
        XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 10))
        shot("onboarding-scan-result")
        app.buttons["scan-result-continue"].tap()
    }

    private func enterBirthday(year: String, shot: (String) -> Void = { _ in }) {
        XCTAssertTrue(app.staticTexts["birthday-title"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["birthday-save"].isEnabled, "The starting date is not an answer")
        app.pickerWheels.element(boundBy: 2).adjust(toPickerWheelValue: year)
        shot("onboarding-birthday")
        app.buttons["birthday-save"].tap()
        XCTAssertTrue(app.staticTexts["birth-year"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["birth-year"].label, year)
        shot("onboarding-birth-year")
        app.buttons["birth-year-continue"].tap()
    }

    private func tapOption(_ identifier: String) {
        let button = app.buttons[identifier]
        if !button.waitForExistence(timeout: 2) || !button.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing option \(identifier)")
        button.tap()
    }

    func testScanCasebackWarningKeepsTheFrontPhoto() throws {
        try eachAppearance("caseback-glare") { look in
            XCTAssertTrue(app.staticTexts["scan-prompt-title"].waitForExistence(timeout: 10))
            attachScreenshot(named: "scan-caseback-glare-\(look)")
            app.buttons["scan-prompt-retake"].tap()
            captureCaseback()
            XCTAssertTrue(app.buttons["scan-prompt-use-anyway"].waitForExistence(timeout: 10))
            app.buttons["scan-prompt-use-anyway"].tap()
            XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 15))
        }
    }

    func testScanObservedReferenceUsesItsOwnPrice() throws {
        try eachAppearance("caseback-reference") { look in
            requestScanPrice(screenshot: "scan-identified-\(look)")
            let value = app.staticTexts["scan-result-value"]
            XCTAssertTrue(value.waitForExistence(timeout: 15))
            let priced = NSPredicate(format: "label CONTAINS %@", "8,650")
            expectation(for: priced, evaluatedWith: value)
            waitForExpectations(timeout: 10)
            attachScreenshot(named: "scan-caseback-reference-\(look)")
            app.buttons["scan-result-continue"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
        }
    }

    private func captureCaseback(screenshot: String? = nil) {
        XCTAssertTrue(app.staticTexts["scan-photo-step"].waitForExistence(timeout: 8))
        let step = app.staticTexts["scan-photo-step"]
        let second = NSPredicate(format: "label == %@", "2 of 2 · Caseback")
        expectation(for: second, evaluatedWith: step)
        waitForExpectations(timeout: 10)
        XCTAssertFalse(app.staticTexts["scan-result-name"].exists)
        XCTAssertTrue(app.buttons["scan-retake-front"].isHittable)
        assertCenteredCameraFrame()
        if let screenshot { attachScreenshot(named: screenshot) }
        app.buttons["add-watch-shutter"].tap()
    }

    func testScanCasebackAtLargeText() throws {
        app.launchArguments = [
            "-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "sure", "-UITestPhotoAdjustment",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        scrollUntilClearOfTabBar(app.buttons["collection-empty-add"])
        attachScreenshot(named: "gallery-empty-collection-large-text")
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
        assertCameraSourceLayout(twoRows: true)
        attachScreenshot(named: "camera-first-large-text")
        app.buttons["add-watch-library"].tap()
        XCTAssertTrue(app.buttons["scan-adjust-use"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["scan-adjust-use"].isHittable)
        XCTAssertTrue(app.buttons["scan-adjust-cancel"].isHittable)
        attachScreenshot(named: "scan-adjust-large-text")
        app.buttons["scan-adjust-cancel"].tap()
        app.buttons["add-watch-shutter"].tap()
        captureCaseback(screenshot: "scan-caseback-large-text")
        XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 15))
        let next = app.buttons["scan-result-continue"]
        XCTAssertTrue(next.isHittable)
        attachScreenshot(named: "gallery-identification-large-text")
        next.tap()
        XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["paywall-start-trial"].isHittable)
        attachScreenshot(named: "gallery-paywall-large-text")
        scrollUntilHittable(app.buttons["paywall-annual"])
        XCTAssertTrue(app.buttons["paywall-annual"].isHittable)
        scrollUntilHittable(app.buttons["paywall-privacy"])
        XCTAssertTrue(app.buttons["paywall-restore"].isHittable)
        XCTAssertTrue(app.staticTexts["paywall-billing-disclosure"].exists)
        attachScreenshot(named: "gallery-paywall-large-text-details")
        app.buttons["paywall-close"].tap()
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        assertScanSaveBelowPrice()
        attachScreenshot(named: "scan-save-below-price-large-text")
        app.buttons["scan-result-save"].tap()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 5))
    }

    func testScanRequiresCasebackAndCanRetakeFront() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "sure"]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        app.buttons["collection-empty-add"].tap()
        XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
        attachScreenshot(named: "scan-front-step")
        app.buttons["add-watch-shutter"].tap()
        XCTAssertTrue(app.buttons["scan-retake-front"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["scan-result-name"].exists)
        app.buttons["scan-retake-front"].tap()
        XCTAssertTrue(app.buttons["add-watch-open-search"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["scan-photo-step"].label, "1 of 2 · Front")
        app.buttons["add-watch-shutter"].tap()
        captureCaseback(screenshot: "scan-required-caseback")
        XCTAssertTrue(app.staticTexts["scan-result-name"].waitForExistence(timeout: 15))
    }

    func testScanLibraryAdjustmentAndPhotoEvidence() throws {
        defer { XCUIDevice.shared.appearance = .light }
        for look in ["light", "dark"] {
            XCUIDevice.shared.appearance = look == "light" ? .light : .dark
            app.terminate()
            app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "slow", "-UITestPhotoAdjustment"]
            app.launch()
            XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
            app.buttons["collection-empty-add"].tap()
            XCTAssertTrue(app.buttons["add-watch-library"].waitForExistence(timeout: 5))
            attachScreenshot(named: "scan-framing-shade-\(look)")
            app.buttons["add-watch-library"].tap()
            XCTAssertTrue(app.buttons["scan-adjust-use"].waitForExistence(timeout: 5))
            app.buttons["scan-adjust-rotate"].tap()
            app.sliders["scan-adjust-zoom"].adjust(toNormalizedSliderPosition: 0.2)
            app.images["scan-adjust-preview"].swipeRight()
            attachScreenshot(named: "scan-photo-adjustment-\(look)")
            app.buttons["scan-adjust-reset"].tap()
            app.buttons["scan-adjust-use"].tap()
            XCTAssertTrue(app.buttons["scan-retake-front"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["scan-front-captured"].exists)
            attachScreenshot(named: "scan-front-thumbnail-\(look)")
            app.buttons["add-watch-library"].tap()
            XCTAssertTrue(app.buttons["scan-adjust-cancel"].waitForExistence(timeout: 5))
            app.buttons["scan-adjust-cancel"].tap()
            XCTAssertTrue(app.buttons["scan-retake-front"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["scan-front-captured"].exists)
            app.buttons["add-watch-library"].tap()
            XCTAssertTrue(app.buttons["scan-adjust-use"].waitForExistence(timeout: 5))
            app.buttons["scan-adjust-use"].tap()
            XCTAssertTrue(app.staticTexts["building-title"].waitForExistence(timeout: 10))
            XCTAssertEqual(app.staticTexts["building-title"].label, "Identifying your watch")
            attachScreenshot(named: "scan-photo-inspection-\(look)")
            XCTAssertTrue(app.staticTexts["scan-identification-status"].waitForExistence(timeout: 20))
            XCTAssertEqual(app.staticTexts["scan-identification-status"].label, "Model identified · Reference unconfirmed")
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            app.buttons["scan-result-details"].tap()
            XCTAssertTrue(app.buttons["scan-evidence-front"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["scan-evidence-caseback"].exists)
            attachScreenshot(named: "scan-photo-evidence-\(look)")
            app.buttons["scan-evidence-caseback"].tap()
            XCTAssertTrue(app.buttons["scan-evidence-close"].waitForExistence(timeout: 5))
            let evidence = app.images["scan-evidence-image"]
            XCTAssertTrue(evidence.waitForExistence(timeout: 5))
            XCTAssertGreaterThan(evidence.frame.height, 200)
            XCTAssertGreaterThan(evidence.frame.width, 200)
            app.sliders["scan-evidence-zoom"].adjust(toNormalizedSliderPosition: 0.2)
            attachScreenshot(named: "scan-caseback-inspection-\(look)")
            app.buttons["scan-evidence-close"].tap()
        }
    }

    private func eachAppearance(_ scan: String, _ body: (String) throws -> Void) throws {
        defer { XCUIDevice.shared.appearance = .light }
        for (look, appearance) in [("light", XCUIDevice.Appearance.light), ("dark", .dark)] {
            XCUIDevice.shared.appearance = appearance
            app.terminate()
            app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", scan]
            app.launch()
            if ["sure", "price-ready", "price-access", "unlisted", "old-price", "no-estimate", "pending", "pricing", "caseback-reference"].contains(scan) {
                enablePaidPlanForScanVerification()
            }
            XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
            app.buttons["collection-empty-add"].tap()
            XCTAssertTrue(app.buttons["add-watch-shutter"].waitForExistence(timeout: 5))
            app.buttons["add-watch-shutter"].tap()
            if scan != "glare" && scan != "blur" { captureCaseback(screenshot: "scan-caseback-\(look)") }
            try body(look)
        }
    }

    private func requestScanPrice(screenshot: String) {
        let button = app.buttons["scan-result-continue"]
        XCTAssertTrue(button.waitForExistence(timeout: 15))
        XCTAssertEqual(button.label, "Find the price")
        XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
        attachScreenshot(named: screenshot)
        button.tap()
        XCTAssertTrue(app.staticTexts["scan-result-value"].waitForExistence(timeout: 8))
        XCTAssertTrue(["Continue", "Continue without a price"].contains(button.label))
    }

    private func assertScanSaveBelowPrice(file: StaticString = #filePath, line: UInt = #line) {
        let price = app.buttons["scan-result-continue"]
        let save = app.buttons["scan-result-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertEqual(price.label, "Find the price", file: file, line: line)
        XCTAssertEqual(save.label, "Save to collection", file: file, line: line)
        XCTAssertTrue(price.isHittable, file: file, line: line)
        XCTAssertTrue(save.isHittable, file: file, line: line)
        XCTAssertGreaterThan(save.frame.minY, price.frame.maxY, file: file, line: line)
        XCTAssertFalse(app.staticTexts["scan-result-value"].exists, file: file, line: line)
        XCTAssertFalse(app.buttons["scan-price-retry"].exists, file: file, line: line)
    }

    func testScanPricePaywallDismissalSavesWithoutValuation() throws {
        defer { XCUIDevice.shared.appearance = .light }
        for (look, appearance) in [("light", XCUIDevice.Appearance.light), ("dark", .dark)] {
            XCUIDevice.shared.appearance = appearance
            app.terminate()
            app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "sure"]
            app.launch()
            XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
            app.buttons["collection-empty-add"].tap()
            app.buttons["add-watch-shutter"].tap()
            captureCaseback(screenshot: "scan-free-caseback-\(look)")
            let button = app.buttons["scan-result-continue"]
            XCTAssertTrue(button.waitForExistence(timeout: 15))
            XCTAssertEqual(button.label, "Find the price")
            XCTAssertFalse(app.buttons["scan-result-save"].exists)
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            XCTAssertFalse(app.staticTexts["scan-result-rationale"].exists)
            XCTAssertTrue(app.buttons["scan-result-details"].exists)
            attachScreenshot(named: "scan-free-identification-\(look)")
            // Reference corrections are identification, and must not unlock price fetching.
            enterReference("126300")
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            button.tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.descendants(matching: .any)["paywall-scan-watch"].exists)
            attachScreenshot(named: "scan-price-paywall-\(look)")
            app.buttons["paywall-close"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
            XCTAssertFalse(app.buttons["rescue-open"].exists)
            assertScanSaveBelowPrice()
            XCTAssertFalse(app.staticTexts["scan-result-value"].exists)
            attachScreenshot(named: "scan-save-without-price-\(look)")
            button.tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForExistence(timeout: 5))
            app.buttons["paywall-close"].tap()
            XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
            assertScanSaveBelowPrice()
            app.buttons["scan-result-save"].tap()
            XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
            app.buttons["aha-save"].tap()
            let savedTotal = app.staticTexts["saved-collection-total"]
            XCTAssertTrue(savedTotal.waitForExistence(timeout: 8))
            XCTAssertEqual(savedTotal.label, "Your watch and its details are saved.")
            attachScreenshot(named: "scan-saved-without-valuation-\(look)")
            dismissSavedIfNeeded()
            XCTAssertFalse(app.buttons["paywall-close"].exists)
            XCTAssertEqual(app.staticTexts["portfolio-value"].label, "No estimate yet")
            openSavedWatch("Rolex", screenshot: "scan-free-saved-\(look)")
            XCTAssertTrue(app.descendants(matching: .any)["watch-detail-no-value"].waitForExistence(timeout: 5))
        }
    }

    func testScanPricePurchaseContinuesToEstimate() throws {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding", "-UITestScan", "sure", "-UITestPurchaseDelay"]
        app.launch()
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 8))
        app.buttons["collection-empty-add"].tap()
        app.buttons["add-watch-shutter"].tap()
        captureCaseback()
        let button = app.buttons["scan-result-continue"]
        XCTAssertTrue(button.waitForExistence(timeout: 15))
        button.tap()
        XCTAssertTrue(app.buttons["paywall-start-trial"].waitForExistence(timeout: 5))
        let purchaseButton = app.buttons["paywall-start-trial"]
        let idleHeight = purchaseButton.frame.height
        purchaseButton.tap()
        expectation(for: NSPredicate(format: "label == %@", "Completing purchase…"), evaluatedWith: purchaseButton)
        waitForExpectations(timeout: 3)
        XCTAssertFalse(purchaseButton.isEnabled, "Busy buttons must reject repeat purchases")
        XCTAssertEqual(purchaseButton.value as? String, "Loading")
        XCTAssertEqual(purchaseButton.frame.height, idleHeight, accuracy: 1, "Busy feedback keeps the action's layout stable")
        attachScreenshot(named: "paywall-purchase-loading")
        if app.buttons["notification-not-now"].waitForExistence(timeout: 5) {
            app.buttons["notification-not-now"].tap()
        }
        XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
        let value = app.staticTexts["scan-result-value"]
        XCTAssertTrue(value.waitForExistence(timeout: 8))
        XCTAssertEqual(value.label, "$9,800 to $13,400")
        XCTAssertEqual(button.label, "Continue")
        attachScreenshot(named: "scan-price-after-purchase")
    }

    private func openPriceReport(screenshot: String) {
        if app.buttons["scan-result-details"].exists {
            app.buttons["scan-result-details"].tap()
        }
        let link = app.buttons["price-report-open"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        if !link.isHittable { app.swipeUp() }
        link.tap()
        XCTAssertTrue(app.staticTexts["price-report-title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["price-report-dial"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["price-report-dial"].label, "Green")
        attachScreenshot(named: screenshot)
        app.swipeUp()
        attachScreenshot(named: "\(screenshot)-listings")
        app.buttons["price-report-close"].tap()
        XCTAssertTrue(app.staticTexts["price-report-title"].waitForNonExistence(timeout: 5))
    }

    private func dismissSavedIfNeeded() {
        let done = app.buttons["saved-done"]
        if done.waitForExistence(timeout: 6) {
            done.tap()
        }
    }

    /// Price persistence is tested with paid access; Free's reveal/paywall has its own journey.
    private func enablePaidPlanForScanVerification() {
        openSettings()
        let annual = app.buttons["tester-tier-annual"]
        scrollUntilHittable(annual)
        XCTAssertTrue(annual.isHittable)
        annual.tap()
        leaveSettings()
        tapTab("Collection")
    }

    private func openSavedWatch(_ brand: String, screenshot: String) {
        dismissSavedIfNeeded()
        let row = collectionWatchRow(brand)
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        scrollUntilClearOfTabBar(row)
        attachScreenshot(named: screenshot)
        row.tap()
        XCTAssertTrue(app.staticTexts["watch-detail-name"].waitForExistence(timeout: 5))
    }

    private func launchSkippingOnboarding() {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding"]
        app.launch()
    }

    private func openInboxThread(handle: String, name: String) {
        tapTab("Feed")
        XCTAssertTrue(app.buttons["feed-messages"].waitForExistence(timeout: 5))
        app.buttons["feed-messages"].tap()
        XCTAssertTrue(app.navigationBars["Messages"].waitForExistence(timeout: 5))
        let row = app.descendants(matching: .any)["message-thread-\(handle)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Missing inbox row for \(name)")
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["message-thread-header"].waitForExistence(timeout: 5))
    }

    private func typeAndSend(_ text: String) {
        let composerField = app.textFields["message-composer-input"]
        let composerView = app.textViews["message-composer-input"]
        let composer: XCUIElement
        if composerField.waitForExistence(timeout: 3) {
            composer = composerField
        } else {
            XCTAssertTrue(composerView.waitForExistence(timeout: 3), "Composer input missing")
            composer = composerView
        }
        composer.tap()
        composer.typeText(text)
        let send = app.buttons["message-composer-send"]
        XCTAssertTrue(send.waitForExistence(timeout: 3))
        send.tap()
    }

    private func launchOnFreePlan(ownedWatches: Int) {
        app.launchArguments = [
            "-UITestMode", "-UITestSkipOnboarding", "-UITestFreePlan", "-UITestCollectionCount", "\(ownedWatches)"
        ]
        app.launch()
    }

    private func tabHeader(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["tab-header-\(name.lowercased())"]
    }

    private func collectionLanding() -> XCUIElement {
        let add = app.buttons["collection-add"]
        if add.waitForExistence(timeout: 2) { return add }
        let empty = app.buttons["collection-empty-add"]
        if empty.waitForExistence(timeout: 2) { return empty }
        return app.descendants(matching: .any)["portfolio-value"]
    }

    private func collectionWatchRow(_ brand: String) -> XCUIElement {
        // Scope to Collection: the mounted Profile tab also exposes the same watch name.
        // watch-row-* is a 1×1 marker, so tap the title within its ScrollView instead.
        let list = app.scrollViews.containing(.other, identifier: "watch-row-\(brand)").firstMatch
        return list.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[cd] %@", brand + " ")).firstMatch
    }

    private func wishlistWatchRow(_ brand: String) -> XCUIElement {
        app.descendants(matching: .any)["wishlist-row-\(brand)"]
    }

    private func tapMoveToCollection(_ brand: String) {
        let move = app.buttons["move-to-collection-\(brand)"]
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        scrollUntilHittable(move)
        move.tap()
    }

    private func addGrandSeikoFromWishlistCatalog() {
        tapWishlistTab("wishlist-tab-Grand-Seiko")
        let snowflake = app.buttons["wishlist-heart-grand-seiko-snowflake"]
        XCTAssertTrue(snowflake.waitForExistence(timeout: 5), "Grand Seiko Snowflake discovery card missing")
        if !snowflake.isHittable {
            app.swipeUp()
        }
        snowflake.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["wishlist-toast"].waitForExistence(timeout: 5)
                || app.buttons["wishlist-tab-Saved"].waitForExistence(timeout: 2)
        )
    }

    /// The first tap on a field can land while its screen still moves, and then no keyboard comes up.
    private func focus(_ field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        for _ in 0..<3 {
            field.tap()
            if app.keyboards.firstMatch.waitForExistence(timeout: 2) { return }
        }
        XCTFail("The keyboard never came up")
    }

    private func tapWishlistTab(_ identifier: String) {
        let tab = app.buttons[identifier]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "Missing wishlist tab \(identifier)")
        let strip = app.descendants(matching: .any)["wishlist-discovery-tabs"]
        XCTAssertTrue(strip.waitForExistence(timeout: 3), "Wishlist discovery tabs missing")

        func tabIsOnScreen() -> Bool {
            let tabFrame = tab.frame
            return !tabFrame.isEmpty
                && tabFrame.minX >= 8
                && tabFrame.maxX <= app.frame.width - 8
        }

        for _ in 0..<16 {
            if tabIsOnScreen() { break }
            let tabFrame = tab.frame
            let rail = app.scrollViews.containing(.button, identifier: identifier).firstMatch
            XCTAssertTrue(rail.exists, "Wishlist tab rail missing")
            let offLeft = !tabFrame.isEmpty && tabFrame.minX < 8
            if offLeft {
                rail.swipeRight(velocity: .slow)
            } else {
                rail.swipeLeft(velocity: .slow)
            }
        }

        XCTAssertTrue(tab.exists, "Wishlist tab \(identifier) disappeared")
        XCTAssertTrue(tabIsOnScreen(), "Wishlist tab \(identifier) stayed off-screen")
        tab.tap()
    }

    private func tabButton(_ name: String) -> XCUIElement {
        app.buttons["tab-\(name.lowercased())"]
    }

    private func tapTab(_ name: String) {
        let button = tabButton(name)
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing \(name) tab")
        button.tap()
    }

    private func addOwnedWatchFromSearch(referenceID: String, query: String) {
        tapTab("Collection")
        let addBar = app.buttons["collection-add"]
        let emptyAdd = app.buttons["collection-empty-add"]
        if addBar.waitForExistence(timeout: 3) {
            addBar.tap()
        } else {
            XCTAssertTrue(emptyAdd.waitForExistence(timeout: 5), "Add Watch control missing")
            emptyAdd.tap()
        }
        selectWatchFromCameraFirstSearch(referenceID: referenceID, query: query)
        continuePastScanResultIfNeeded()
        let save = app.buttons["aha-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 8), "Save to collection missing")
        if !save.isHittable {
            app.swipeUp()
        }
        save.tap()
        dismissSavedIfNeeded()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 5))
    }

    private func continuePastScanResultIfNeeded() {
        let continueButton = app.buttons["scan-result-continue"]
        if continueButton.waitForExistence(timeout: 8) {
            if !continueButton.isHittable {
                app.swipeUp()
            }
            if continueButton.label == "Find the price" {
                continueButton.tap()
                if app.buttons["paywall-close"].waitForExistence(timeout: 2) {
                    app.buttons["paywall-close"].tap()
                    XCTAssertTrue(app.buttons["paywall-close"].waitForNonExistence(timeout: 5))
                }
                XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
            }
            continueButton.tap()
        }
    }

    private func selectWatchFromCameraFirstSearch(referenceID: String, query: String) {
        XCTAssertTrue(
            app.descendants(matching: .any)["add-watch-camera-stage"].waitForExistence(timeout: 5),
            "Add Watch did not open camera-first"
        )
        app.buttons["add-watch-open-search"].tap()
        let search = app.textFields["add-watch-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText(query)
        let reference = app.buttons["add-watch-catalog-\(referenceID)"]
        XCTAssertTrue(reference.waitForExistence(timeout: 5), "Missing search result \(referenceID)")
        reference.tap()
    }

    private func revealLockedFeedInviteOverlay() {
        let inviteTitle = app.staticTexts["Unlock the Feed"]
        for _ in 0..<8 {
            if inviteTitle.exists { return }
            app.swipeUp()
        }
        XCTAssertTrue(inviteTitle.waitForExistence(timeout: 5), "Invite overlay did not appear after scrolling past the preview posts")
    }

    private func unlockFeedFromProfile() {
        openSettings()
        scrollToTesterControls()
        app.buttons["tester-feed-3"].tap()
        leaveSettings()
    }

    private func loadDemoAndUnlockFeed() {
        openSettings()
        let load = app.buttons["tester-load-demo"]
        scrollUntilHittable(load)
        load.tap()
        app.buttons["tester-feed-3"].tap()
        leaveSettings()
    }

    private func openSettings() {
        tapTab("Profile")
        let gear = app.buttons["profile-settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 5))
        gear.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }

    /// Settings hides the tab bar, so a journey must leave it before changing tabs.
    private func leaveSettings() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["profile-settings"].waitForExistence(timeout: 5))
    }

    private func blockAuthor(handle: String) {
        let menu = app.buttons["feed-post-menu-\(handle)"]
        scrollUntilHittable(menu)
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "Missing menu for \(handle)")
        menu.tap()
        XCTAssertTrue(app.buttons["Block User"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["Block User"].firstMatch.tap()
        XCTAssertTrue(
            app.alerts.buttons["Block User"].firstMatch.waitForExistence(timeout: 3)
                || app.buttons["feed-block-confirm"].firstMatch.waitForExistence(timeout: 2)
        )
        if app.alerts.buttons["Block User"].firstMatch.exists {
            app.alerts.buttons["Block User"].firstMatch.tap()
        } else {
            app.buttons["feed-block-confirm"].firstMatch.tap()
        }
    }

    private func scrollUntilHittable(_ element: XCUIElement) {
        // iOS can report an invalid activation point for a partially clipped control.
        // Bring its whole frame into the viewport before asking XCTest to hit-test it.
        func fullyVisible() -> Bool {
            guard element.exists else { return false }
            let frame = element.frame
            return !frame.isEmpty && frame.minY >= 90 && frame.maxY <= app.frame.maxY - 24
                && frame.minX >= 0 && frame.maxX <= app.frame.maxX
        }
        for _ in 0..<8 {
            if element.waitForExistence(timeout: 1), fullyVisible(), element.isHittable { return }
            if element.exists && element.frame.minY < 90 {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
        }
    }

    /// `isHittable` can be true for a sliver sitting behind `FloatingIconTabBar`.
    /// Keep Collection rows comfortably above that bar before tapping.
    private func scrollUntilClearOfTabBar(_ element: XCUIElement) {
        let tabBarClearance: CGFloat = 140
        for _ in 0..<8 {
            if element.waitForExistence(timeout: 1),
               element.isHittable,
               element.frame.maxY < app.frame.height - tabBarClearance {
                return
            }
            // Start beside the watch list. A swipe through the portfolio chart scrubs it instead of scrolling.
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.78))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.35))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(
            element.exists && element.frame.maxY < app.frame.height - tabBarClearance,
            "Collection row stayed behind the floating tab bar"
        )
    }

    private func launchDemoCollection() {
        app.launchArguments = ["-UITestMode", "-UITestDemoCollection"]
        app.launch()
        XCTAssertTrue(collectionLanding().waitForExistence(timeout: 5))
        XCTAssertTrue(collectionWatchRow("Rolex").waitForExistence(timeout: 5))
    }

    private func waitUntil(timeout: TimeInterval, _ condition: @escaping () -> Bool) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func scrollToTesterControls() {
        let tester = app.buttons["tester-feed-3"]
        if tester.waitForExistence(timeout: 2), tester.isHittable {
            return
        }
        for _ in 0..<6 {
            app.swipeUp()
            if tester.waitForExistence(timeout: 1), tester.isHittable {
                return
            }
        }
    }
}

private extension XCUIElement {
    /// Shadows XCTest's version, which waits about 1 s before its first check even when the
    /// element is already on screen. A tap on a pop-up or slide that is still moving gets lost,
    /// so this also waits until the frame holds still for 0.3 s.
    func waitForExistence(timeout: TimeInterval) -> Bool {
        let deadline = Date(timeIntervalSinceNow: timeout)
        var lastFrame: CGRect?
        var stillSince = Date()
        while true {
            let current = exists ? firstMatch.frame : nil
            if current == nil || current != lastFrame { stillSince = Date() }
            if current != nil, Date().timeIntervalSince(stillSince) >= 0.3 { return true }
            guard Date() < deadline else { return current != nil }
            lastFrame = current
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }

    func clearAndType(_ text: String) {
        guard let current = value as? String else {
            typeText(text)
            return
        }
        let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)
        typeText(deletes + text)
    }
}

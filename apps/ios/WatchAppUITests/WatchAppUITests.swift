import XCTest

final class WatchAppUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testEachTabShowsItsNavigationTitle() throws {
        launchSkippingOnboarding()
        for tab in ["Collection", "Wishlist", "Feed", "Profile"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(
                app.navigationBars[tab].waitForExistence(timeout: 5),
                "\(tab) navigation bar did not appear"
            )
            attachScreenshot(named: "tab-\(tab)")
        }
    }

    func testFeedShowsInviteGateWithNoFriendsJoined() throws {
        launchSkippingOnboarding()
        app.tabBars.buttons["Feed"].tap()
        XCTAssertTrue(
            app.staticTexts["0 of 3 friends joined"].waitForExistence(timeout: 5),
            "Invite gate progress label missing"
        )
        XCTAssertTrue(app.staticTexts["Invite 3 friends to unlock the feed"].exists)
        attachScreenshot(named: "feed-invite-gate")
    }

    func testOnboardingHookQuestionsAhaPaywallAndCollection() throws {
        app.launchArguments = ["-UITestMode"]
        app.launch()

        XCTAssertTrue(app.staticTexts["See what your collection is worth"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-hook")

        app.buttons["hook-get-started"].tap()
        XCTAssertTrue(app.staticTexts["How many watches do you own?"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-questions")
        app.buttons["option-2–5"].tap()
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["What is your typical price range?"].waitForExistence(timeout: 5))
        app.buttons["option-$5,000 – $15,000"].tap()
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["What makers are your favorite?"].waitForExistence(timeout: 5))
        app.buttons["maker-Rolex"].tap()
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["Add your first watch"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-add-watch")
        app.buttons["sample-rolex-submariner-124060"].tap()

        XCTAssertTrue(app.staticTexts["Your first watch"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-aha")
        app.buttons["aha-save"].tap()

        XCTAssertTrue(app.staticTexts["Keep the full collection in view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["$120 / year"].exists)
        XCTAssertTrue(app.staticTexts["$360 / year"].exists)
        attachScreenshot(named: "onboarding-paywall")
        app.buttons["paywall-continue-free"].tap()

        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))

        if app.buttons["notification-not-now"].waitForExistence(timeout: 3) {
            attachScreenshot(named: "notification-prompt")
            app.buttons["notification-not-now"].tap()
        }

        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-first-win")
        XCTAssertTrue(app.tabBars.buttons["Collection"].waitForExistence(timeout: 5))
    }

    func testExploreDemoCollectionLandsOnCollection() throws {
        app.launchArguments = ["-UITestMode"]
        app.launch()
        XCTAssertTrue(app.buttons["hook-explore-demo"].waitForExistence(timeout: 5))
        app.buttons["hook-explore-demo"].tap()
        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        attachScreenshot(named: "demo-collection")
    }

    func testCollectionChartRangeSwitching() throws {
        launchDemoCollection()
        XCTAssertTrue(app.otherElements["portfolio-chart"].waitForExistence(timeout: 5)
            || app.descendants(matching: .any)["portfolio-chart"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-chart")

        for range in ["1M", "3M", "6M", "1Y", "ALL"] {
            let button = app.buttons["portfolio-range-\(range)"]
            XCTAssertTrue(button.waitForExistence(timeout: 3), "Missing range \(range)")
            button.tap()
        }
        XCTAssertTrue(app.buttons["portfolio-range-ALL"].waitForExistence(timeout: 2))
        attachScreenshot(named: "collection-range-all")
    }

    func testWatchDetailWearLogAndEdit() throws {
        launchDemoCollection()
        let rolex = app.staticTexts["Rolex Submariner"].firstMatch
        if !rolex.waitForExistence(timeout: 3) || !rolex.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(rolex.waitForExistence(timeout: 5))
        rolex.tap()
        XCTAssertTrue(app.navigationBars["Watch"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Wear log"].waitForExistence(timeout: 5))
        attachScreenshot(named: "watch-detail")

        app.buttons["log-wear-today"].tap()
        let wearCount = app.descendants(matching: .any)["wear-count"]
        XCTAssertTrue(wearCount.waitForExistence(timeout: 3))
        XCTAssertEqual(wearCount.label, "1")
        attachScreenshot(named: "watch-wear-logged")

        app.buttons["watch-edit"].tap()
        XCTAssertTrue(app.navigationBars["Edit Watch"].waitForExistence(timeout: 5))
        let notes = app.textViews["edit-notes"]
        XCTAssertTrue(notes.waitForExistence(timeout: 3))
        notes.tap()
        notes.typeText("Weekend watch")
        app.buttons["edit-watch-save"].tap()
        XCTAssertTrue(app.staticTexts["Weekend watch"].waitForExistence(timeout: 5))
        attachScreenshot(named: "watch-detail-edited")
    }

    func testWishlistAddAndMoveToCollection() throws {
        launchSkippingOnboarding()
        app.tabBars.buttons["Wishlist"].tap()
        XCTAssertTrue(app.navigationBars["Wishlist"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Collect the watches you want"].waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-empty")

        app.buttons["wishlist-add"].tap()
        XCTAssertTrue(app.navigationBars["Add Wishlist Item"].waitForExistence(timeout: 5))
        app.buttons["wishlist-catalog-grand-seiko-snowflake"].tap()
        app.buttons["wishlist-save"].tap()
        XCTAssertTrue(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-ranked")

        app.buttons["move-to-collection-Grand Seiko"].tap()
        XCTAssertTrue(app.navigationBars["Move to Collection"].waitForExistence(timeout: 5))
        attachScreenshot(named: "wishlist-move-sheet")
        app.buttons["move-confirm"].tap()

        XCTAssertTrue(app.staticTexts["Collect the watches you want"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Collection"].tap()
        XCTAssertTrue(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-after-move")
    }

    func testFeedUnlockComposeReportAndBlock() throws {
        launchSkippingOnboarding()
        app.tabBars.buttons["Feed"].tap()
        XCTAssertTrue(app.staticTexts["0 of 3 friends joined"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-copy-invite"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["feed-redeem"].exists)
        attachScreenshot(named: "feed-locked")

        app.tabBars.buttons["Profile"].tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        scrollToTesterControls()
        app.buttons["tester-load-demo"].tap()
        app.buttons["tester-feed-3"].tap()

        app.tabBars.buttons["Feed"].tap()
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Wrist shots from people you follow"].exists)
        attachScreenshot(named: "feed-unlocked")

        app.buttons["feed-compose"].tap()
        XCTAssertTrue(app.navigationBars["Compose"].waitForExistence(timeout: 5))
        attachScreenshot(named: "feed-compose")
        let caption = app.textViews["feed-compose-caption"]
        if !caption.waitForExistence(timeout: 3) || !caption.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(caption.waitForExistence(timeout: 3))
        caption.tap()
        caption.typeText("Night shot after the unlock.")
        app.buttons["feed-compose-publish"].tap()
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
        XCTAssertTrue(app.navigationBars["Feed"].waitForExistence(timeout: 5))
    }

    func testProfileStatsEditAndDeleteAccount() throws {
        launchSkippingOnboarding()
        app.tabBars.buttons["Profile"].tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Collector"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["profile-stat-watches"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Free · up to 3 watches"].exists)
        attachScreenshot(named: "profile-home")

        app.buttons["profile-edit"].tap()
        XCTAssertTrue(app.navigationBars["Edit Profile"].waitForExistence(timeout: 5))
        let name = app.textFields["profile-edit-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.clearAndType("Justin Guo")
        let handle = app.textFields["profile-edit-handle"]
        handle.tap()
        handle.clearAndType("justin.collects")
        app.buttons["profile-save"].tap()
        XCTAssertTrue(app.staticTexts["Justin Guo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["@justin.collects"].waitForExistence(timeout: 3))
        attachScreenshot(named: "profile-edited")

        app.swipeUp()
        app.buttons["profile-delete-account"].tap()
        XCTAssertTrue(app.alerts["Delete account?"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-delete-confirm")
        app.alerts.buttons["profile-delete-continue"].firstMatch.tap()
        XCTAssertTrue(app.alerts["Delete everything?"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-delete-final")
        app.alerts.buttons["profile-delete-confirm"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["See what your collection is worth"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-after-delete")
    }

    private func launchSkippingOnboarding() {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding"]
        app.launch()
    }

    private func launchDemoCollection() {
        app.launchArguments = ["-UITestMode"]
        app.launch()
        XCTAssertTrue(app.buttons["hook-explore-demo"].waitForExistence(timeout: 5))
        app.buttons["hook-explore-demo"].tap()
        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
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
    func clearAndType(_ text: String) {
        guard let current = value as? String else {
            typeText(text)
            return
        }
        let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)
        typeText(deletes + text)
    }
}

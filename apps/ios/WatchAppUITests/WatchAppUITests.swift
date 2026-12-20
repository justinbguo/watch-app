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
}

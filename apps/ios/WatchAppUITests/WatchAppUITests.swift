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

    private func launchSkippingOnboarding() {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding"]
        app.launch()
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

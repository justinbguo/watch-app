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
            tapTab(tab)
            XCTAssertTrue(
                app.navigationBars[tab].waitForExistence(timeout: 5),
                "\(tab) navigation bar did not appear"
            )
            attachScreenshot(named: "tab-\(tab)")
        }
    }

    func testFeedShowsInviteGateWithNoFriendsJoined() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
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
        completeOnboardingQuestions(attachValidationShots: true)

        XCTAssertTrue(app.staticTexts["Add your first watch"].waitForExistence(timeout: 8))
        attachScreenshot(named: "onboarding-add-watch")
        app.buttons["sample-rolex-submariner-124060"].tap()

        XCTAssertTrue(app.staticTexts["Your first watch"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        attachScreenshot(named: "onboarding-aha")
        if !app.buttons["aha-save"].isHittable {
            app.swipeUp()
        }
        app.buttons["aha-save"].tap()

        XCTAssertTrue(app.staticTexts["Keep the full collection in view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["$10/mo"].exists)
        XCTAssertTrue(app.staticTexts["Billed $120/year"].exists)
        XCTAssertTrue(app.staticTexts["$30/mo"].exists)
        XCTAssertTrue(app.staticTexts["Billed $360/year"].exists)
        attachScreenshot(named: "onboarding-paywall")
        continueFreeThroughRescuePaywall()

        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))

        if app.buttons["notification-not-now"].waitForExistence(timeout: 3) {
            attachScreenshot(named: "notification-prompt")
            app.buttons["notification-not-now"].tap()
        }

        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-first-win")
        XCTAssertTrue(tabButton("Collection").waitForExistence(timeout: 5))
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
        XCTAssertTrue(app.descendants(matching: .any)["portfolio-value"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Past year"].waitForExistence(timeout: 3))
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
        tapTab("Wishlist")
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
        tapTab("Collection")
        XCTAssertTrue(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 5))
        attachScreenshot(named: "collection-after-move")
    }

    func testFeedUnlockComposeReportAndBlock() throws {
        launchSkippingOnboarding()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["0 of 3 friends joined"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-copy-invite"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["feed-redeem"].exists)
        attachScreenshot(named: "feed-locked")

        tapTab("Profile")
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        scrollToTesterControls()
        app.buttons["tester-load-demo"].tap()
        app.buttons["tester-feed-3"].tap()

        tapTab("Feed")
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
        tapTab("Profile")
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

    func testEmptyCollectionAndWishlistShowPrompts() throws {
        launchSkippingOnboarding()
        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["See what your collection is worth"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["collection-empty-add"].waitForExistence(timeout: 3))
        attachScreenshot(named: "collection-empty")

        tapTab("Wishlist")
        XCTAssertTrue(app.staticTexts["Collect the watches you want"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["wishlist-empty-add"].waitForExistence(timeout: 3))
        attachScreenshot(named: "wishlist-empty-centered")
    }

    func testFreeCapOpensPaywallOnAddWatch() throws {
        launchSkippingOnboarding()
        loadDemoCollectionFromProfile()
        tapTab("Collection")
        XCTAssertTrue(app.buttons["collection-add"].waitForExistence(timeout: 5))
        app.buttons["collection-add"].tap()
        XCTAssertTrue(app.staticTexts["Keep the full collection in view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Free holds 3 watches. Upgrade to add another watch to your collection."].waitForExistence(timeout: 3))
        attachScreenshot(named: "paywall-free-cap-add")
        continueFreeThroughRescuePaywall()
        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
    }

    func testFreeCapOnWishlistMoveKeepsItem() throws {
        launchSkippingOnboarding()
        loadDemoCollectionFromProfile()
        tapTab("Wishlist")
        XCTAssertTrue(app.buttons["wishlist-add"].waitForExistence(timeout: 5))
        app.buttons["wishlist-add"].tap()
        XCTAssertTrue(app.buttons["wishlist-catalog-grand-seiko-snowflake"].waitForExistence(timeout: 5))
        app.buttons["wishlist-catalog-grand-seiko-snowflake"].tap()
        app.buttons["wishlist-save"].tap()
        XCTAssertTrue(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 5))

        app.buttons["move-to-collection-Grand Seiko"].tap()
        XCTAssertTrue(app.buttons["move-confirm"].waitForExistence(timeout: 5))
        app.buttons["move-confirm"].tap()
        XCTAssertTrue(app.staticTexts["Free holds 3 watches. Upgrade to add another watch to your collection."].waitForExistence(timeout: 5))
        attachScreenshot(named: "paywall-free-cap-wishlist")
        continueFreeThroughRescuePaywall()

        XCTAssertTrue(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 5))
        tapTab("Collection")
        XCTAssertFalse(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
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
        XCTAssertTrue(app.navigationBars["Blocked Users"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 3))
        attachScreenshot(named: "feed-blocked-users-sheet")
    }

    func testPrimaryPaywallDismissShowsRescueThenContinueFree() throws {
        launchSkippingOnboarding()
        tapTab("Profile")
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        scrollUntilHittable(app.buttons["profile-upgrade"])
        XCTAssertTrue(app.buttons["profile-upgrade"].waitForExistence(timeout: 5))
        app.buttons["profile-upgrade"].tap()

        XCTAssertTrue(app.staticTexts["Keep the full collection in view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["$10/mo"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Billed $120/year"].exists)
        attachScreenshot(named: "paywall-primary-monthly")

        scrollUntilHittable(app.buttons["paywall-not-now"])
        app.buttons["paywall-not-now"].tap()
        XCTAssertTrue(app.staticTexts["Save 35%"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Keep the first year for less"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["$6.50/mo"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Billed $78/year"].exists)
        attachScreenshot(named: "paywall-rescue-standard")

        app.buttons["rescue-premium"].tap()
        XCTAssertTrue(app.staticTexts["$19.50/mo"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Billed $234/year"].exists)
        attachScreenshot(named: "paywall-rescue-premium")

        scrollUntilHittable(app.buttons["rescue-continue-free"])
        app.buttons["rescue-continue-free"].tap()
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Free · up to 3 watches"].waitForExistence(timeout: 5))
        attachScreenshot(named: "profile-after-rescue-continue-free")
    }

    func testRescuePaywallClaimRecordsDiscountedStandard() throws {
        launchSkippingOnboarding()
        tapTab("Profile")
        scrollUntilHittable(app.buttons["profile-upgrade"])
        XCTAssertTrue(app.buttons["profile-upgrade"].waitForExistence(timeout: 5))
        app.buttons["profile-upgrade"].tap()
        scrollUntilHittable(app.buttons["paywall-not-now"])
        XCTAssertTrue(app.buttons["paywall-not-now"].waitForExistence(timeout: 5))
        app.buttons["paywall-not-now"].tap()
        scrollUntilHittable(app.buttons["rescue-claim"])
        XCTAssertTrue(app.buttons["rescue-claim"].waitForExistence(timeout: 5))
        attachScreenshot(named: "paywall-rescue-claim")
        app.buttons["rescue-claim"].tap()

        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            app.staticTexts["Standard rescue · $6.50/mo · billed $78/year · up to 10 watches"]
                .waitForExistence(timeout: 5)
        )
        attachScreenshot(named: "profile-standard-rescue")
    }

    func testCaptureTenCoreScreens() throws {
        app.launchArguments = ["-UITestMode"]
        app.launch()
        XCTAssertTrue(app.staticTexts["See what your collection is worth"].waitForExistence(timeout: 5))
        attachScreenshot(named: "01-onboarding-hook")

        app.buttons["hook-get-started"].tap()
        completeOnboardingQuestions(attachValidationShots: false)
        XCTAssertTrue(app.staticTexts["Add your first watch"].waitForExistence(timeout: 8))
        attachScreenshot(named: "02-onboarding-identification")
        app.buttons["sample-rolex-submariner-124060"].tap()
        XCTAssertTrue(app.buttons["aha-save"].waitForExistence(timeout: 8))
        if !app.buttons["aha-save"].isHittable {
            app.swipeUp()
        }
        app.buttons["aha-save"].tap()
        XCTAssertTrue(app.staticTexts["Keep the full collection in view"].waitForExistence(timeout: 5))
        attachScreenshot(named: "03-paywall")
        continueFreeThroughRescuePaywall()
        if app.buttons["notification-not-now"].waitForExistence(timeout: 3) {
            app.buttons["notification-not-now"].tap()
        }

        app.terminate()
        app.launchArguments = ["-UITestMode"]
        app.launch()
        XCTAssertTrue(app.buttons["hook-explore-demo"].waitForExistence(timeout: 5))
        app.buttons["hook-explore-demo"].tap()
        XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Rolex Submariner"].waitForExistence(timeout: 5))
        attachScreenshot(named: "04-collection-portfolio")

        let rolex = app.staticTexts["Rolex Submariner"].firstMatch
        if !rolex.isHittable {
            app.swipeUp()
        }
        rolex.tap()
        XCTAssertTrue(app.navigationBars["Watch"].waitForExistence(timeout: 5))
        attachScreenshot(named: "05-watch-detail")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        tapTab("Wishlist")
        XCTAssertTrue(app.buttons["wishlist-add"].waitForExistence(timeout: 5))
        app.buttons["wishlist-add"].tap()
        XCTAssertTrue(app.buttons["wishlist-catalog-grand-seiko-snowflake"].waitForExistence(timeout: 5))
        app.buttons["wishlist-catalog-grand-seiko-snowflake"].tap()
        app.buttons["wishlist-save"].tap()
        XCTAssertTrue(app.staticTexts["Grand Seiko Snowflake"].waitForExistence(timeout: 5))
        attachScreenshot(named: "06-wishlist")

        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["0 of 3 friends joined"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["feed-redeem"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["feed-redeem"].isHittable)
        attachScreenshot(named: "07-feed-locked")

        unlockFeedFromProfile()
        tapTab("Feed")
        XCTAssertTrue(app.staticTexts["Maya Chen"].waitForExistence(timeout: 5))
        attachScreenshot(named: "08-feed-unlocked")
        app.buttons["feed-compose"].tap()
        XCTAssertTrue(app.navigationBars["Compose"].waitForExistence(timeout: 5))
        attachScreenshot(named: "09-feed-compose")
        app.buttons["feed-compose-close"].tap()

        tapTab("Profile")
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        for _ in 0..<4 {
            app.swipeDown()
        }
        XCTAssertTrue(app.staticTexts["Collector"].waitForExistence(timeout: 5))
        attachScreenshot(named: "10-profile")
    }

    private func continueFreeThroughRescuePaywall() {
        let notNow = app.buttons["paywall-not-now"]
        if !notNow.waitForExistence(timeout: 3) || !notNow.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(notNow.waitForExistence(timeout: 5), "Primary paywall Not now button missing")
        notNow.tap()
        XCTAssertTrue(app.staticTexts["Save 35%"].waitForExistence(timeout: 5), "Rescue paywall did not appear")
        let continueFree = app.buttons["rescue-continue-free"]
        if !continueFree.waitForExistence(timeout: 3) || !continueFree.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(continueFree.waitForExistence(timeout: 5), "Rescue Continue free button missing")
        continueFree.tap()
    }

    private func completeOnboardingQuestions(attachValidationShots: Bool) {
        XCTAssertTrue(app.staticTexts["How many watches do you own?"].waitForExistence(timeout: 5))
        tapOption("option-2–5")
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["What frustrates you about watch collecting?"].waitForExistence(timeout: 5))
        tapOption("option-Tracking what my watches are worth")
        tapOption("option-Knowing if a price is fair")
        if attachValidationShots {
            attachScreenshot(named: "onboarding-frustrations")
        }
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.buttons["validation-continue"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Value should stay attached to the watch"].waitForExistence(timeout: 5))
        if attachValidationShots {
            attachScreenshot(named: "onboarding-validation-frustration")
        }
        app.buttons["validation-continue"].tap()

        XCTAssertTrue(app.staticTexts["Where do you normally buy your watches"].waitForExistence(timeout: 5))
        tapOption("option-Authorized dealer")
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["How often do you buy a watch"].waitForExistence(timeout: 5))
        tapOption("option-A few times a year")
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.buttons["validation-continue"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Keep dealer buys easy to verify"].waitForExistence(timeout: 5))
        if attachValidationShots {
            attachScreenshot(named: "onboarding-validation-buying")
        }
        app.buttons["validation-continue"].tap()

        XCTAssertTrue(app.staticTexts["What is your typical price range?"].waitForExistence(timeout: 5))
        tapOption("option-$5,000 – $15,000")
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["What makers are your favorite?"].waitForExistence(timeout: 5))
        tapOption("maker-Rolex")
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.staticTexts["How many watches do you want to collect this year?"].waitForExistence(timeout: 5))
        tapOption("option-2–3 watches")
        app.buttons["question-continue"].tap()

        XCTAssertTrue(app.buttons["validation-continue"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["A plan for 2–3 watches"].waitForExistence(timeout: 5))
        if attachValidationShots {
            attachScreenshot(named: "onboarding-validation-yearly")
        }
        app.buttons["validation-continue"].tap()

        XCTAssertTrue(app.staticTexts["Personalizing your experience"].waitForExistence(timeout: 5))
        if attachValidationShots {
            attachScreenshot(named: "onboarding-personalizing")
        }
    }

    private func tapOption(_ identifier: String) {
        let button = app.buttons[identifier]
        if !button.waitForExistence(timeout: 2) || !button.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing option \(identifier)")
        button.tap()
    }

    private func launchSkippingOnboarding() {
        app.launchArguments = ["-UITestMode", "-UITestSkipOnboarding"]
        app.launch()
    }

    private func tabButton(_ name: String) -> XCUIElement {
        app.buttons["tab-\(name.lowercased())"]
    }

    private func tapTab(_ name: String) {
        let button = tabButton(name)
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing \(name) tab")
        button.tap()
    }

    private func loadDemoCollectionFromProfile() {
        tapTab("Profile")
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        scrollUntilHittable(app.buttons["tester-load-demo"])
        app.buttons["tester-load-demo"].tap()
    }

    private func unlockFeedFromProfile() {
        tapTab("Profile")
        XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 5))
        scrollToTesterControls()
        app.buttons["tester-feed-3"].tap()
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
        if element.waitForExistence(timeout: 2), element.isHittable {
            return
        }
        for _ in 0..<8 {
            app.swipeUp()
            if element.waitForExistence(timeout: 1), element.isHittable {
                return
            }
        }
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

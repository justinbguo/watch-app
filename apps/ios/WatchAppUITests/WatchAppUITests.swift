import XCTest

final class WatchAppUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testEachTabShowsItsNavigationTitle() throws {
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
        app.tabBars.buttons["Feed"].tap()
        XCTAssertTrue(
            app.staticTexts["0 of 3 friends joined"].waitForExistence(timeout: 5),
            "Invite gate progress label missing"
        )
        XCTAssertTrue(app.staticTexts["Invite 3 friends to unlock the feed"].exists)
        attachScreenshot(named: "feed-invite-gate")
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

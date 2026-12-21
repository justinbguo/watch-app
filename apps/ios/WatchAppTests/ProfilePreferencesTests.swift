import XCTest
@testable import WatchApp

final class ProfilePreferencesTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppProfile-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testDefaultPreferencesAndPlanLabels() {
        let service = LocalWatchAppService(directory: directory)
        let snapshot = service.loadSnapshot()
        XCTAssertTrue(snapshot.preferences.hapticsEnabled)
        XCTAssertEqual(snapshot.preferences.currencyCode, "USD")
        XCTAssertEqual(snapshot.preferences.appearance, .system)
        XCTAssertFalse(snapshot.preferences.signedInWithApple)
        XCTAssertFalse(snapshot.preferences.signedInWithGoogle)
        XCTAssertEqual(snapshot.entitlementState.plan.profilePlanLabel, "Free plan")
    }

    func testPreferencesAndMockSignInPersistAcrossReinit() {
        let first = LocalWatchAppService(directory: directory)
        var preferences = first.loadSnapshot().preferences
        preferences.hapticsEnabled = false
        preferences.appearance = .dark
        preferences.signedInWithApple = true
        preferences.signedInWithGoogle = true
        first.updatePreferences(preferences)

        let second = LocalWatchAppService(directory: directory)
        let restored = second.loadSnapshot().preferences
        XCTAssertFalse(restored.hapticsEnabled)
        XCTAssertEqual(restored.appearance, .dark)
        XCTAssertTrue(restored.signedInWithApple)
        XCTAssertTrue(restored.signedInWithGoogle)
        XCTAssertEqual(restored.currencyCode, "USD")
    }

    func testMonthlyAndAnnualTesterPlansPersist() {
        let service = LocalWatchAppService(directory: directory)
        service.setTesterPlan(.standardMonthly, offer: .listPrice)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan, .standardMonthly)
        XCTAssertEqual(service.loadSnapshot().entitlementState.plan.profilePlanLabel, "Monthly plan")
        XCTAssertEqual(service.loadSnapshot().entitlement.tier, .standard)

        service.setTesterPlan(.standardAnnual, offer: .rescue)
        let annual = service.loadSnapshot().entitlementState
        XCTAssertEqual(annual.plan, .standardAnnual)
        XCTAssertEqual(annual.plan.profilePlanLabel, "Annual plan")
        XCTAssertTrue(annual.isRescueOffer)
        XCTAssertTrue(annual.membershipCopy.contains("$6.49/mo"))
    }

    func testLegacyStoreDecodesWithoutPreferences() throws {
        let json = """
        {
          "hapticsEnabled": false
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(CollectorPreferences.self, from: json)
        XCTAssertFalse(decoded.hapticsEnabled)
        XCTAssertEqual(decoded.currencyCode, "USD")
        XCTAssertEqual(decoded.appearance, .system)
        XCTAssertFalse(decoded.signedInWithApple)
    }

    func testProfilePresentsEditSheetThroughASingleItemRoute() {
        XCTAssertEqual(ProfilePresentedSheet.editProfile.id, "editProfile")
        XCTAssertEqual(ProfilePresentedSheet.editProfile, .editProfile)
    }
}

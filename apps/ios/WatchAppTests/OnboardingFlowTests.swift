import XCTest
@testable import WatchApp

final class OnboardingFlowTests: XCTestCase {
    func testStepOrderingIncludesRequiredQuestionsValidationAndPersonalizing() {
        let persisted = OnboardingFlow.steps.map(\.persistedStep)
        XCTAssertEqual(
            persisted,
            [
                .hook,
                .watchCount,
                .frustrations,
                .validationFrustration,
                .buyLocation,
                .buyFrequency,
                .validationBuying,
                .priceRange,
                .makers,
                .yearlyTarget,
                .validationYearly,
                .personalizing,
                .addWatch,
                .building,
                .aha,
                .paywall,
                .done
            ]
        )

        let titles = OnboardingFlow.steps.compactMap(\.question?.title)
        XCTAssertTrue(titles.contains("What frustrates you about watch collecting?"))
        XCTAssertTrue(titles.contains("Where do you normally buy your watches"))
        XCTAssertTrue(titles.contains("How often do you buy a watch"))
        XCTAssertTrue(titles.contains("How many watches do you want to collect this year?"))

        XCTAssertEqual(OnboardingFlow.next(after: .hook), .watchCount)
        XCTAssertEqual(OnboardingFlow.next(after: .frustrations), .validationFrustration)
        XCTAssertEqual(OnboardingFlow.next(after: .validationYearly), .personalizing)
        XCTAssertEqual(OnboardingFlow.next(after: .personalizing), .addWatch)
        XCTAssertGreaterThan(OnboardingFlow.progress(for: .addWatch), OnboardingFlow.progress(for: .watchCount))
        XCTAssertEqual(OnboardingFlow.progress(for: .addWatch), 1)
    }

    func testQuestionSelectionAndContinueRules() {
        guard let frustrations = OnboardingFlow.step(for: .frustrations).question,
              let makers = OnboardingFlow.step(for: .makers).question,
              let yearly = OnboardingFlow.step(for: .yearlyTarget).question
        else {
            return XCTFail("Expected data-driven questions")
        }

        var answers = OnboardingAnswers.empty
        XCTAssertFalse(OnboardingFlow.canContinue(question: frustrations, answers: answers))
        answers = OnboardingFlow.applyingSelection(
            "Tracking what my watches are worth",
            question: frustrations,
            to: answers
        )
        answers = OnboardingFlow.applyingSelection(
            "Knowing if a price is fair",
            question: frustrations,
            to: answers
        )
        XCTAssertEqual(answers.frustrations.count, 2)
        XCTAssertTrue(OnboardingFlow.canContinue(question: frustrations, answers: answers))

        answers = OnboardingFlow.applyingSelection("Rolex", question: makers, to: answers)
        answers = OnboardingFlow.applyingSelection("Omega", question: makers, to: answers)
        XCTAssertEqual(Set(answers.favoriteMakers), ["Rolex", "Omega"])

        answers = OnboardingFlow.applyingSelection("2–3 watches", question: yearly, to: answers)
        XCTAssertEqual(answers.yearlyCollectTarget, "2–3 watches")
        XCTAssertTrue(OnboardingFlow.canContinue(question: yearly, answers: answers))
    }

    func testValidationContentReflectsCollectorAnswers() {
        var answers = OnboardingAnswers.empty
        answers.frustrations = ["Tracking what my watches are worth"]
        answers.buyLocation = "Authorized dealer"
        answers.buyFrequency = "A few times a year"
        answers.yearlyCollectTarget = "2–3 watches"
        answers.favoriteMakers = ["Rolex"]
        answers.priceRange = "$5,000 – $15,000"
        answers.watchCount = "2–5"

        let frustration = OnboardingValidation.content(for: .frustration, answers: answers)
        XCTAssertEqual(frustration.title, "Value should stay attached to the watch")
        XCTAssertTrue(frustration.cards.contains(where: { $0.title == "Tracking what my watches are worth" }))
        XCTAssertEqual(frustration.sampleID, SampleWatchCatalog.rolexSubmariner.id)

        let buying = OnboardingValidation.content(for: .buying, answers: answers)
        XCTAssertEqual(buying.title, "Keep dealer buys easy to verify")
        XCTAssertTrue(buying.body.contains("authorized dealer"))
        XCTAssertTrue(buying.body.contains("a few times a year"))

        let yearly = OnboardingValidation.content(for: .yearly, answers: answers)
        XCTAssertEqual(yearly.title, "A plan for 2–3 watches")
        XCTAssertTrue(yearly.body.contains("Rolex"))

        let stages = OnboardingValidation.personalizingStages(for: answers)
        XCTAssertEqual(stages.count, 4)
        XCTAssertTrue(stages[0].title.contains("2–3 watches"))
        XCTAssertTrue(stages[1].title.contains("2–5"))
        XCTAssertTrue(stages[2].title.contains("authorized dealer"))
        XCTAssertTrue(stages[3].title.contains("tracking what my watches are worth"))
    }

    func testOnboardingAnswersPersistAcrossServiceReinit() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppOnboarding-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = LocalWatchAppService(directory: directory)
        var snapshot = first.loadSnapshot()
        snapshot.onboarding.currentStep = .yearlyTarget
        snapshot.onboarding.answers = OnboardingAnswers(
            watchCount: "2–5",
            frustrations: ["Tracking what my watches are worth", "Finding the next watch"],
            buyLocation: "Grey market",
            buyFrequency: "About once a year",
            priceRange: "$1,000 – $5,000",
            favoriteMakers: ["Tudor", "Seiko"],
            yearlyCollectTarget: "4–6 watches"
        )
        first.persistOnboarding(snapshot.onboarding, profile: snapshot.profile)

        let second = LocalWatchAppService(directory: directory)
        let restored = second.loadSnapshot().onboarding
        XCTAssertEqual(restored.currentStep, .yearlyTarget)
        XCTAssertEqual(restored.answers.watchCount, "2–5")
        XCTAssertEqual(restored.answers.frustrations, ["Tracking what my watches are worth", "Finding the next watch"])
        XCTAssertEqual(restored.answers.buyLocation, "Grey market")
        XCTAssertEqual(restored.answers.buyFrequency, "About once a year")
        XCTAssertEqual(restored.answers.priceRange, "$1,000 – $5,000")
        XCTAssertEqual(restored.answers.favoriteMakers, ["Tudor", "Seiko"])
        XCTAssertEqual(restored.answers.yearlyCollectTarget, "4–6 watches")
        XCTAssertEqual(restored.watchCountAnswer, "2–5")
        XCTAssertEqual(restored.favoriteMakers, ["Tudor", "Seiko"])
    }

    func testLegacyOnboardingStateDecodesWithoutNewAnswerFields() throws {
        let json = """
        {
          "completed": false,
          "currentStep": "makers",
          "watchCountAnswer": "1",
          "priceRangeAnswer": "Under $1,000",
          "favoriteMakers": ["Omega"],
          "notificationPromptShown": false,
          "usedDemoCollection": false
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(OnboardingState.self, from: json)
        XCTAssertEqual(decoded.currentStep, .makers)
        XCTAssertEqual(decoded.answers.watchCount, "1")
        XCTAssertEqual(decoded.answers.priceRange, "Under $1,000")
        XCTAssertEqual(decoded.answers.favoriteMakers, ["Omega"])
        XCTAssertTrue(decoded.answers.frustrations.isEmpty)
        XCTAssertNil(decoded.answers.yearlyCollectTarget)
    }
}

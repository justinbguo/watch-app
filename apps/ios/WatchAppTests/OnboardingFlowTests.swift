import UIKit
import XCTest
@testable import WatchApp

final class OnboardingFlowTests: XCTestCase {
    private func answers() -> OnboardingAnswers {
        var answers = OnboardingAnswers.empty
        answers.collectorGoal = CollectorGoal.trackValue.rawValue
        answers.selectFavoriteBrand("Omega")
        return answers
    }

    func testTheBrandLeadsToItsScanAndTheLoaderLeadsToThePaywall() {
        let steps = OnboardingFlow.steps
        XCTAssertEqual(Array(steps.prefix(6)), [.hook, .collectorGoal, .favoriteBrand, .brandInsight, .scanTry, .scanResult])
        XCTAssertEqual(Array(steps.suffix(3)), [.personalizing, .paywall, .done])
        XCTAssertEqual(Set(steps).count, steps.count)
        XCTAssertEqual(OnboardingFlow.next(after: .priceTimeInsight), .priceAlerts)
        XCTAssertEqual(OnboardingFlow.next(after: .birthYear), .goalPlan)
        XCTAssertEqual(OnboardingFlow.previous(before: .name), .ratings)
        XCTAssertEqual(OnboardingFlow.previous(before: .ratings), .community)
        XCTAssertNil(OnboardingFlow.previous(before: .hook))
        XCTAssertNil(OnboardingFlow.previous(before: .personalizing))
        XCTAssertNil(OnboardingFlow.previous(before: .paywall))
        XCTAssertEqual(OnboardingFlow.progress(for: .goalPlan), 1)
        XCTAssertLessThan(OnboardingFlow.progress(for: .brandInsight), OnboardingFlow.progress(for: .scanTry))
    }

    func testRatingsShowOnlyWhenThereAreSome() {
        XCTAssertFalse(OnboardingFlow.steps(showsRatings: false).contains(.ratings))
        XCTAssertTrue(AppRatings.sample.isSample)
        if let published = AppRatings.published {
            XCTAssertFalse(published.isSample, "Samples must never ship as App Store ratings")
        }
    }

    func testBirthdayKeepsItsDayAndTheYoungestIsThirteen() throws {
        let birthday = Birthday(year: 1990, month: 1, day: 1)
        XCTAssertEqual(Birthday(try XCTUnwrap(birthday.date())), birthday)
        let now = try XCTUnwrap(Birthday(year: 2026, month: 12, day: 25).date())
        XCTAssertEqual(Birthday(Birthday.allowed(asOf: now).upperBound), Birthday(year: 2013, month: 12, day: 25))
        XCTAssertEqual(OnboardingFlow.resumeStep(.birthYear, answers: answers()), .birthday)
    }

    func testEveryBirthYearHasItsOwnFactAndImage() throws {
        for year in 1966...2013 {
            let fact = try XCTUnwrap(BirthYearFact.byYear[year], "\(year)")
            XCTAssertNotNil(UIImage(named: fact.imageName), fact.imageName)
            XCTAssertFalse(fact.text.isEmpty)
        }
        let oldest = try XCTUnwrap(BirthYearFact.forYear(Birthday.oldestYear))
        XCTAssertNotNil(UIImage(named: oldest.imageName))
        XCTAssertEqual(BirthYearFact.forYear(1965)?.title, oldest.title)
    }

    func testABirthYearWithNoFactSkipsThePage() {
        var answers = answers()
        answers.birthday = Birthday(year: 2050, month: 1, day: 1)
        XCTAssertEqual(OnboardingFlow.next(after: .birthday, answers: answers), .goalPlan)
        XCTAssertEqual(OnboardingFlow.previous(before: .goalPlan, answers: answers), .birthday)
        XCTAssertEqual(OnboardingFlow.resumeStep(.birthYear, answers: answers), .birthday)
        answers.birthday = Birthday(year: 1976, month: 1, day: 1)
        XCTAssertEqual(OnboardingFlow.next(after: .birthday, answers: answers), .birthYear)
    }

    func testNoteTagsToggleAndDropTheirOpposite() {
        XCTAssertEqual(WatchNoteTag.toggling("Gift", in: ""), "Gift")
        XCTAssertEqual(WatchNoteTag.toggling("Pre-owned", in: "Bought new, from Dad"), "from Dad, Pre-owned")
        XCTAssertEqual(WatchNoteTag.toggling("Gift", in: "Gift, Vintage"), "Vintage")
        XCTAssertEqual(WatchNoteTag.toggling("eBay", in: "Chrono24, Gift"), "Gift, eBay", "A watch comes from one place")
        XCTAssertEqual(WatchNoteTag.cleaned("  Dad,  1998 "), "Dad 1998")
        XCTAssertEqual(WatchNoteTag.existing("grail", custom: []), "Grail")
        XCTAssertNil(WatchNoteTag.existing("Dad 1998", custom: []))
    }

    func testRelaunchResumesOnAStepThatCanBeAnswered() {
        XCTAssertEqual(OnboardingFlow.resumeStep(.collectorGoal, answers: answers()), .collectorGoal)
        XCTAssertEqual(OnboardingFlow.resumeStep(.favoriteBrand, answers: .empty), .collectorGoal)
        XCTAssertEqual(OnboardingFlow.resumeStep(.collectorGoal, answers: .empty), .collectorGoal)
        var goalOnly = OnboardingAnswers.empty
        goalOnly.collectorGoal = CollectorGoal.nextGrail.rawValue
        for step in [OnboardingState.Step.brandInsight, .scanTry, .personalizing] {
            XCTAssertEqual(OnboardingFlow.resumeStep(step, answers: goalOnly), .favoriteBrand, step.rawValue)
        }
        for legacy in [OnboardingState.Step.plan, .pickWatch, .reveal, .purchasePrice, .makers, .done] {
            XCTAssertEqual(OnboardingFlow.resumeStep(legacy, answers: answers()), .hook, legacy.rawValue)
        }
    }

    func testAnswersRoundTripAndPersonalizeTheLoader() throws {
        var answers = answers()
        answers.name = "Sam Lee"
        answers.hasAppleName = true
        answers.birthday = Birthday(year: 1990, month: 6, day: 15)
        answers.watchCount = CollectionSize.answer(20)
        answers.trackedPriceCount = 12
        let decoded = try JSONDecoder().decode(OnboardingAnswers.self, from: JSONEncoder().encode(answers))
        XCTAssertEqual(decoded, answers)
        XCTAssertEqual(CollectionSize.count(from: decoded.watchCount), 20)
        XCTAssertEqual(OnboardingCopy.readyTitle(name: answers.name), "You’re all set, Sam")
        XCTAssertEqual(OnboardingCopy.readyTitle(name: nil), "You’re all set")
        XCTAssertEqual(
            OnboardingCopy.personalizingFacts(answers: answers, handle: "@sam.lee"),
            ["@sam.lee", "Omega", "20+ watches", "12 prices", CollectorGoal.trackValue.rawValue]
        )
        XCTAssertEqual(OnboardingCopy.personalizingFacts(answers: .empty, handle: nil), [])
        XCTAssertEqual(OnboardingCopy.personalizingStages(answers: .empty), ["Saving your answers", "Lining up your first steps"])
        XCTAssertEqual(OnboardingFlow.resumeStep(.watchCountInsight, answers: .empty), .collectorGoal)
        XCTAssertEqual(OnboardingFlow.resumeStep(.watchCountInsight, answers: self.answers()), .watchCount)
        XCTAssertNil(AppleSignInButton.displayName(PersonNameComponents()))
    }

    func testOwnershipRanksFollowTheSurveyAndTheCurve() {
        XCTAssertEqual((2...6).map { OwnershipRank(watches: $0).percent }, ["43.1%", "18.7%", "8.7%", "5.4%", "3.0%"])
        XCTAssertEqual((7...10).map { OwnershipRank(watches: $0).percent }, ["2.1%", "1.6%", "1.2%", "0.95%"])
        XCTAssertEqual(OwnershipRank(watches: 20).percent, "0.20%")
        XCTAssertEqual(
            OwnershipRank(watches: 5).title,
            "5 or more watches puts you in the top 5.4% of watch collectors"
        )
        XCTAssertEqual(OwnershipRank(watches: 1).percent, "43.1%")
        let shares = (2...CollectionSize.slots).map { OwnershipRank(watches: $0).share }
        XCTAssertEqual(shares, shares.sorted(by: >), "More watches always rank higher")
    }

    func testPriceLookupsAssumeTwiceAWeekAtFiveMinutes() throws {
        var answers = answers()
        XCTAssertNil(PriceCheckTime(answers: answers))
        XCTAssertEqual(OnboardingFlow.resumeStep(.priceTimeInsight, answers: answers), .trackedPrices)
        answers.trackedPriceCount = 12
        let time = try XCTUnwrap(PriceCheckTime(answers: answers))
        XCTAssertEqual(time.title, "You spend 104 hours a year checking prices")
        XCTAssertEqual(time.lookupsLabel, "1,248")
        XCTAssertEqual(OnboardingFlow.next(after: .trackedPrices, answers: answers), .priceTimeInsight)
        answers.trackedPriceCount = 0
        XCTAssertEqual(OnboardingFlow.next(after: .trackedPrices, answers: answers), .priceAlerts)
    }

    func testEveryGoalGetsThreeStepsFromTheChecklist() throws {
        XCTAssertEqual(OnboardingFlow.resumeStep(.goalPlan, answers: .empty), .collectorGoal)
        for goal in CollectorGoal.allCases {
            var answers = answers()
            answers.collectorGoal = goal.rawValue
            answers.watchCount = "1"
            let plan = try XCTUnwrap(GoalPlan(answers: answers))
            XCTAssertEqual(plan.steps.count, 3, goal.rawValue)
            XCTAssertFalse(plan.steps.contains { $0.step == .addSecondWatch })
        }
    }

    func testUsernamesAreCleanedAndSuggestedFromTheName() {
        XCTAssertEqual(Username.suggestion(for: "Zoë  Kim"), "zoe.kim")
        XCTAssertEqual(Username.cleaned("@Alex Kim!"), "alexkim")
        XCTAssertEqual(Username.cleaned(String(repeating: "a", count: 40)).count, 20)
        XCTAssertEqual(OnboardingCopy.usernameNote("maya.wrist", isTaken: true), "@maya.wrist is taken. Try another.")
        XCTAssertEqual(OnboardingCopy.usernameNote("al", isTaken: false), "Use at least 3 characters.")
    }

    func testEveryMakerHasAHeadlineAnAverageAndArtwork() {
        XCTAssertEqual(OnboardingCopy.brandHeadline("Rolex", tenths: 64), "Rolex is up 6.4% in a year")
        XCTAssertEqual(OnboardingCopy.brandHeadline("Panerai", tenths: -12), "Panerai is down 1.2% in a year")
        for brand in WatchmakerBrand.withCatalogWatches {
            XCTAssertFalse(brand.renderedWatches.isEmpty, brand.displayName)
            XCTAssertGreaterThan(brand.averagePriceCents, 0, brand.displayName)
        }
        XCTAssertGreaterThanOrEqual(WatchmakerBrand.rolex.renderedWatches.count, 4)
        XCTAssertEqual(answers().favoriteSample?.brand, "Omega")
    }

    func testBezelTurnsTheShortWayAcrossTheSeam() {
        XCTAssertEqual(TrackedPrices.turn(from: 170, to: -170), 20)
        XCTAssertEqual(TrackedPrices.turn(from: -170, to: 170), -20)
        XCTAssertEqual(TrackedPrices.turn(from: 10, to: 30), 20)
        XCTAssertEqual(TrackedPrices.label(50), "50+")
    }

    func testEveryMakerTileLeadsToAWatch() {
        XCTAssertEqual(WatchmakerBrand.withCatalogWatches.count, 14)
        XCTAssertFalse(WatchmakerBrand.withCatalogWatches.contains(.hamilton))
        for brand in WatchmakerBrand.withCatalogWatches {
            XCTAssertFalse(brand.catalogWatches.isEmpty, brand.displayName)
        }
        for goal in CollectorGoal.allCases {
            XCTAssertNotNil(UIImage(systemName: goal.symbolName), goal.symbolName)
        }
    }

    func testChecklistReadsRealProgress() {
        func make(_ intent: WatchIntent, _ goal: CollectorGoal?, _ progress: SetupChecklist.Progress) -> SetupChecklist {
            SetupChecklist.make(intent: intent, goal: goal, progress: progress)
        }
        let start = make(.own, .trackValue, .init(ownedCount: 1))
        XCTAssertEqual(start.doneCount, 1)
        XCTAssertEqual(make(.own, .trackValue, .init()).next?.step, .addOwnedWatch)
        XCTAssertEqual(make(.want, nil, .init()).next?.step, .saveWishlistWatch)
        XCTAssertEqual(start.next?.step, .addCost)
        XCTAssertEqual(make(.own, .trackValue, .init(ownedCount: 1, hasCost: true)).next?.step, .addSecondWatch)
        XCTAssertEqual(make(.own, .nextGrail, .init(ownedCount: 1)).next?.step, .saveWishlistWatch)
        XCTAssertEqual(make(.own, .boxAndPapers, .init(ownedCount: 1)).next?.step, .addBoxAndPapers)
        XCTAssertEqual(make(.want, nil, .init(savedCount: 1)).next?.step, .setTargetPrice)
        XCTAssertNil(make(.own, .trackValue, .init(ownedCount: 2, hasCost: true, wearCount: 1)).next)
    }

    func testTrialReminderFiresTwoDaysBeforeTheFirstCharge() throws {
        let start = Date(timeIntervalSince1970: 1_766_600_000)
        var state = EntitlementState.free(now: start)
        XCTAssertNil(TrialReminder.body(for: state))
        state.startTrial(plan: .standardAnnual, now: start)
        let endsAt = try XCTUnwrap(state.trialEndsAt)
        let fireDate = try XCTUnwrap(TrialReminder.fireDate(trialEndsAt: endsAt))
        XCTAssertEqual(Calendar.current.dateComponents([.day], from: start, to: fireDate).day, 5)
        XCTAssertTrue(try XCTUnwrap(TrialReminder.body(for: state)).contains("$119.88/year"))
        state.startTrial(plan: .standardAnnual, offer: .rescue, now: start)
        XCTAssertTrue(try XCTUnwrap(TrialReminder.body(for: state)).contains("$77.88/year"))
        state.startTrial(plan: .standardMonthly, now: start)
        XCTAssertTrue(try XCTUnwrap(TrialReminder.body(for: state)).contains("$19.99/mo"))
    }

    func testOnboardingAnswersPersistAcrossServiceReinit() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAppOnboarding-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = LocalWatchAppService(directory: directory)
        var snapshot = first.loadSnapshot()
        snapshot.onboarding.currentStep = .priceCheckFrequency
        var answers = OnboardingAnswers.empty
        answers.collectorGoal = "Know if a price is fair"
        answers.selectFavoriteBrand("Grand Seiko")
        answers.collectionYears = "10+ years"
        answers.priceCheckFrequency = "Monthly"
        snapshot.onboarding.answers = answers
        first.persistOnboarding(snapshot.onboarding, profile: snapshot.profile)

        let second = LocalWatchAppService(directory: directory)
        let restored = second.loadSnapshot().onboarding
        XCTAssertEqual(restored.currentStep, .priceCheckFrequency)
        XCTAssertEqual(restored.answers.collectorGoal, "Know if a price is fair")
        XCTAssertEqual(restored.answers.favoriteBrand, "Grand Seiko")
        XCTAssertEqual(restored.answers.favoriteMakers, ["Grand Seiko"])
        XCTAssertEqual(restored.answers.collectionYears, "10+ years")
        XCTAssertEqual(restored.answers.priceCheckFrequency, "Monthly")
        XCTAssertEqual(restored.favoriteMakers, ["Grand Seiko"])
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
        XCTAssertEqual(OnboardingFlow.resumeStep(decoded.currentStep, answers: decoded.answers), .hook)
        XCTAssertEqual(decoded.answers.watchCount, "1")
        XCTAssertEqual(decoded.answers.priceRange, "Under $1,000")
        XCTAssertEqual(decoded.answers.favoriteMakers, ["Omega"])
        XCTAssertEqual(decoded.answers.favoriteBrand, "Omega")
        XCTAssertTrue(decoded.answers.frustrations.isEmpty)
        XCTAssertNil(decoded.answers.yearlyCollectTarget)
        XCTAssertNil(decoded.answers.collectorGoal)
    }

    func testFavoriteBrandTilesStayCompactAndLegible() {
        XCTAssertEqual(AppTheme.Layout.brandPickerLogo, 56)
        XCTAssertEqual(AppTheme.Layout.brandPickerCardHeight, 104)
        XCTAssertLessThan(AppTheme.Layout.brandPickerCardHeight, 124)
        XCTAssertGreaterThan(AppTheme.Layout.brandPickerLogo, 52)
    }
}

final class WatchScanFlowTests: XCTestCase {
    func testIdentifyStepsAdvanceInOrderAndFinish() {
        XCTAssertEqual(
            WatchScanIdentifyProgress.steps.map(\.title),
            ["Analyzing image", "Identifying the watch", "Estimating its value"]
        )
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .analyzingImage, completedCount: 0), .active)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .identifyingWatch, completedCount: 0), .pending)
        XCTAssertEqual(WatchScanIdentifyProgress.advancing(completedCount: 0), 1)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .analyzingImage, completedCount: 1), .done)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .identifyingWatch, completedCount: 1), .active)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .estimatingValue, completedCount: 2), .active)
        XCTAssertEqual(WatchScanIdentifyProgress.advancing(completedCount: 2), 3)
        XCTAssertTrue(WatchScanIdentifyProgress.isComplete(3))
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .estimatingValue, completedCount: 3), .done)
        XCTAssertEqual(WatchScanIdentifyProgress.advancing(completedCount: 9), 3)
    }

    func testIdentifyingStagesLandNearTwoSeconds() {
        let total = LaunchConfiguration.scanIdentifyingStageDelayNanoseconds * 3
        XCTAssertEqual(total, LaunchConfiguration.isUITestMode ? 480_000_000 : 2_160_000_000)
        XCTAssertEqual(WatchScanOdometer.duration, 0.65, accuracy: 0.001)
    }

    func testOdometerStartsAtZeroLandsOnTargetAndNeverOvershoots() {
        let target = 1_085_000
        XCTAssertEqual(WatchScanOdometer.displayedCents(progress: 0, targetCents: target), 0)
        XCTAssertEqual(WatchScanOdometer.displayedCents(progress: 1, targetCents: target), target)
        XCTAssertEqual(WatchScanOdometer.displayedCents(progress: 1.4, targetCents: target), target)
        XCTAssertEqual(WatchScanOdometer.displayedCents(progress: -0.2, targetCents: target), 0)

        var previous = 0
        for step in 0...20 {
            let value = WatchScanOdometer.displayedCents(progress: Double(step) / 20, targetCents: target)
            XCTAssertEqual(value % 100, 0, "Cents never show while the number rolls")
            XCTAssertGreaterThanOrEqual(value, previous)
            XCTAssertLessThanOrEqual(value, target)
            previous = value
        }
        XCTAssertEqual(previous, target)
    }

    func testOdometerClampsNegativeTargetsAndFormatsUSD() {
        XCTAssertEqual(WatchScanOdometer.clampedTarget(-400), 0)
        XCTAssertEqual(WatchScanOdometer.displayedCents(progress: 1, targetCents: -50), 0)
        XCTAssertEqual(WatchScanOdometer.formattedUSD(cents: 690_000), "$6,900")
        XCTAssertEqual(WatchScanOdometer.formattedUSD(cents: 1_085_000), "$10,850")
        XCTAssertEqual(WatchScanOdometer.formattedUSD(cents: 0), "$0")
    }

    func testEveryScanFactBelongsToACatalogWatch() {
        for id in WatchScanCatalog.knownFacts.keys {
            XCTAssertNotNil(WatchCatalog.reference(id: id), id)
        }
    }

    func testScanResultCarriesTheFactsItsLabelsNeed() {
        let result = WatchScanCatalog.result(from: SampleWatchCatalog.jlcReverso)
        XCTAssertEqual(
            result.attributes.map(\.kind),
            [.reference, .movement, .caseSize, .year, .dialMaterial]
        )
        XCTAssertEqual(result.attributes.first { $0.kind == .reference }?.value, "Q2548440")
        XCTAssertEqual(result.attributes.first { $0.kind == .movement }?.value, "Calibre 822")
        XCTAssertEqual(result.attributes.first { $0.kind == .caseSize }?.value, "24 mm")
        XCTAssertEqual(result.lowCents % 100, 0)
        XCTAssertLessThan(result.lowCents, result.estimatedMarketValueCents)
        XCTAssertGreaterThan(result.highCents, result.estimatedMarketValueCents)
        XCTAssertEqual(result.displayName, "Jaeger-LeCoultre Reverso Classic")
    }

    func testAddWatchIdentifyAdvancesThroughResultReveal() {
        XCTAssertEqual(AddWatchFlow.stageAfterCapture(), .building)
        XCTAssertEqual(AddWatchFlow.stageAfterIdentification(), .result)
        XCTAssertEqual(AddWatchFlow.stageAfterResult(), .confirm)
        XCTAssertTrue(AddWatchStage.allCases.contains(.result))
    }

    func testContainerAccessibilityIdentifiersUseOnePointMarkers() throws {
        var root = URL(fileURLWithPath: #filePath)
        var watchApp: URL?
        while root.path != "/" {
            let candidate = root.appendingPathComponent("apps/ios/WatchApp")
            if FileManager.default.fileExists(atPath: candidate.path) {
                watchApp = candidate
                break
            }
            root.deleteLastPathComponent()
        }
        let resolved = try XCTUnwrap(watchApp)
        let files = try FileManager.default.subpathsOfDirectory(atPath: resolved.path)
            .filter { $0.hasSuffix(".swift") }
        XCTAssertFalse(files.isEmpty)

        let containerIDs = [
            "collection-root",
            "add-watch-camera-stage",
            "add-watch-viewfinder",
            "wishlist-discovery-tabs",
            "wishlist-saved-grid",
            "wishlist-all-grouped",
            "wishlist-toast",
            "feed-scroll",
            "message-thread",
            "messages-inbox",
            "tab-header-profile",
            "paywall-timeline",
            "floating-icon-tab-bar"
        ]

        var violations: [String] = []
        for relative in files {
            let url = resolved.appendingPathComponent(relative)
            let source = try String(contentsOf: url, encoding: .utf8)
            for identifier in containerIDs {
                let needle = ".accessibilityIdentifier(\"\(identifier)\")"
                guard source.contains(needle) else { continue }
                let marker = "AccessibilityStageMarker(identifier: \"\(identifier)\")"
                if !source.contains(marker) {
                    violations.append("\(relative) puts \(identifier) on a container instead of a 1×1 marker")
                }
            }
        }
        XCTAssertTrue(violations.isEmpty, violations.joined(separator: "\n"))
    }

    func testEveryScrollViewAndListHidesVisibleIndicators() throws {
        var root = URL(fileURLWithPath: #filePath)
        var watchApp: URL?
        while root.path != "/" {
            let candidate = root.appendingPathComponent("apps/ios/WatchApp")
            if FileManager.default.fileExists(atPath: candidate.path) {
                watchApp = candidate
                break
            }
            root.deleteLastPathComponent()
        }
        let resolved = try XCTUnwrap(watchApp)
        let files = try FileManager.default.subpathsOfDirectory(atPath: resolved.path)
            .filter { $0.hasSuffix(".swift") }
        XCTAssertFalse(files.isEmpty)

        var missing: [String] = []
        for relative in files {
            let url = resolved.appendingPathComponent(relative)
            let source = try String(contentsOf: url, encoding: .utf8)
            let constructors = scrollConstructors(in: source)
            guard constructors > 0 else { continue }
            let hidden = source.components(separatedBy: ".scrollIndicators(.hidden)").count - 1
            if hidden < constructors {
                missing.append("\(relative): \(constructors) scroll views, \(hidden) hidden indicators")
            }
        }
        XCTAssertTrue(missing.isEmpty, missing.joined(separator: "\n"))
    }

    private func scrollConstructors(in source: String) -> Int {
        var count = 0
        let patterns = ["ScrollView {", "ScrollView(", "List {"]
        for pattern in patterns {
            var search = source.startIndex
            while let range = source.range(of: pattern, range: search..<source.endIndex) {
                let lineStart = source[..<range.lowerBound].lastIndex(of: "\n").map { source.index(after: $0) } ?? source.startIndex
                let prefix = source[lineStart..<range.lowerBound]
                if !prefix.contains("//") {
                    count += 1
                }
                search = range.upperBound
            }
        }
        return count
    }
}

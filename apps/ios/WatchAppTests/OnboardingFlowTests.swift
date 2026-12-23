import XCTest
@testable import WatchApp

final class OnboardingFlowTests: XCTestCase {
    func testStepOrderingIncludesGoalBrandScanSocialProofAndPersonalizing() {
        let persisted = OnboardingFlow.steps.map(\.persistedStep)
        XCTAssertEqual(
            persisted,
            [
                .hook,
                .collectorGoal,
                .favoriteBrand,
                .collectionYears,
                .priceCheckFrequency,
                .buyLocation,
                .scanTry,
                .scanIdentifying,
                .scanResult,
                .socialProof,
                .personalizing,
                .paywall,
                .done
            ]
        )

        let titles = OnboardingFlow.steps.compactMap(\.question?.title)
        XCTAssertTrue(titles.contains("What brings you to TimeBox?"))
        XCTAssertTrue(titles.contains("Choose your favorite brand"))
        XCTAssertTrue(titles.contains("How long have you collected?"))
        XCTAssertTrue(titles.contains("How often do you check prices?"))
        XCTAssertTrue(titles.contains("Where do you normally buy your watches?"))

        XCTAssertEqual(OnboardingFlow.next(after: .hook), .collectorGoal)
        XCTAssertEqual(OnboardingFlow.next(after: .buyLocation), .scanTry)
        XCTAssertEqual(OnboardingFlow.next(after: .scanResult), .socialProof)
        XCTAssertEqual(OnboardingFlow.next(after: .socialProof), .personalizing)
        XCTAssertEqual(OnboardingFlow.next(after: .personalizing), .paywall)
        XCTAssertGreaterThan(OnboardingFlow.progress(for: .personalizing), OnboardingFlow.progress(for: .collectorGoal))
        XCTAssertEqual(OnboardingFlow.progress(for: .personalizing), 1)
    }

    func testBackNavigationWalksToThePreviousStep() {
        XCTAssertNil(OnboardingFlow.previous(before: .hook))
        XCTAssertEqual(OnboardingFlow.previous(before: .collectorGoal), .hook)
        XCTAssertEqual(OnboardingFlow.previous(before: .favoriteBrand), .collectorGoal)
        XCTAssertEqual(OnboardingFlow.previous(before: .scanTry), .buyLocation)
        XCTAssertEqual(OnboardingFlow.previous(before: .scanIdentifying), .scanTry)
        XCTAssertEqual(OnboardingFlow.previous(before: .scanResult), .scanIdentifying)
        XCTAssertEqual(OnboardingFlow.previous(before: .personalizing), .socialProof)
        XCTAssertEqual(OnboardingFlow.previous(before: .paywall), .personalizing)
        XCTAssertEqual(OnboardingFlow.resolvedStep(.watchCount), .hook)
        XCTAssertEqual(OnboardingFlow.resolvedStep(.makers), .hook)
    }

    func testQuestionSelectionAndContinueRules() {
        guard let goal = OnboardingFlow.step(for: .collectorGoal).question,
              let brand = OnboardingFlow.step(for: .favoriteBrand).question,
              let years = OnboardingFlow.step(for: .collectionYears).question,
              let frequency = OnboardingFlow.step(for: .priceCheckFrequency).question,
              let location = OnboardingFlow.step(for: .buyLocation).question
        else {
            return XCTFail("Expected data-driven questions")
        }

        var answers = OnboardingAnswers.empty
        XCTAssertFalse(OnboardingFlow.canContinue(question: goal, answers: answers))
        answers = OnboardingFlow.applyingSelection(
            "Track what my collection is worth",
            question: goal,
            to: answers
        )
        XCTAssertEqual(answers.collectorGoal, "Track what my collection is worth")
        XCTAssertTrue(OnboardingFlow.canContinue(question: goal, answers: answers))

        answers = OnboardingFlow.applyingSelection("Omega", question: brand, to: answers)
        XCTAssertEqual(answers.favoriteBrand, "Omega")
        XCTAssertEqual(answers.favoriteMakers, ["Omega"])
        XCTAssertTrue(OnboardingFlow.canContinue(question: brand, answers: answers))

        answers = OnboardingFlow.applyingSelection("3–10 years", question: years, to: answers)
        XCTAssertEqual(answers.collectionYears, "3–10 years")

        answers = OnboardingFlow.applyingSelection("Daily", question: frequency, to: answers)
        XCTAssertEqual(answers.priceCheckFrequency, "Daily")

        XCTAssertEqual(location.mode, .multiple)
        answers = OnboardingFlow.applyingSelection("Chrono24", question: location, to: answers)
        answers = OnboardingFlow.applyingSelection("Authorized Dealer", question: location, to: answers)
        XCTAssertEqual(Set(answers.buyLocations), ["Chrono24", "Authorized Dealer"])
        XCTAssertTrue(OnboardingFlow.canContinue(question: location, answers: answers))
        answers = OnboardingFlow.applyingSelection("Chrono24", question: location, to: answers)
        XCTAssertEqual(answers.buyLocations, ["Authorized Dealer"])
    }

    func testNewOnboardingCatalogsBrandsAndMarketplaceLogos() {
        XCTAssertEqual(WatchmakerBrand.allCases.count, 18)
        XCTAssertEqual(OnboardingAnswers.makers.count, 18)
        XCTAssertEqual(
            OnboardingAnswers.collectionYearOptions,
            ["Just getting started", "1–3 years", "3–10 years", "10+ years"]
        )
        XCTAssertEqual(
            OnboardingAnswers.priceCheckFrequencies,
            ["Daily", "A few times a week", "Monthly", "Only when buying or selling"]
        )
        XCTAssertEqual(
            OnboardingAnswers.buyLocationsCatalog,
            [
                "Chrono24",
                "eBay",
                "Bezel",
                "Grailzee",
                "The 1916 Company",
                "Whatnot",
                "Reddit",
                "Authorized Dealer"
            ]
        )
        XCTAssertEqual(MarketplaceBrand.allCases.count, 8)
        for location in OnboardingAnswers.buyLocationsCatalog {
            XCTAssertNotNil(OnboardingOptionCatalog.marketplace(for: location), location)
            XCTAssertFalse(OnboardingOptionCatalog.marketplace(for: location)?.logoAssetName.isEmpty ?? true)
        }
        XCTAssertEqual(OnboardingOptionCatalog.marketplace(for: "Reddit r/watchexchange"), .redditWatchExchange)
        for option in OnboardingAnswers.collectorGoals {
            XCTAssertNotNil(OnboardingOptionCatalog.styleIconName(for: .collectorGoal, option: option), option)
        }
        for option in OnboardingAnswers.collectionYearOptions {
            XCTAssertNotNil(OnboardingOptionCatalog.styleIconName(for: .collectionYears, option: option), option)
        }
        for option in OnboardingAnswers.priceCheckFrequencies {
            XCTAssertNotNil(OnboardingOptionCatalog.styleIconName(for: .priceCheckFrequency, option: option), option)
        }
        for brand in WatchmakerBrand.allCases {
            XCTAssertFalse(brand.logoAssetName.isEmpty, brand.displayName)
        }
    }

    func testPersonalizingStagesReflectPass3BAnswers() {
        var answers = OnboardingAnswers.empty
        answers.collectorGoal = "Find the next grail"
        answers.selectFavoriteBrand("Tudor")
        answers.collectionYears = "1–3 years"
        answers.priceCheckFrequency = "A few times a week"
        answers.toggleBuyLocation("Reddit")

        let stages = OnboardingValidation.personalizingStages(for: answers)
        XCTAssertEqual(stages.count, 4)
        XCTAssertTrue(stages[0].title.contains("Tudor"))
        XCTAssertTrue(stages[1].title.contains("1–3 years"))
        XCTAssertTrue(stages[2].title.contains("a few times a week"))
        XCTAssertTrue(stages[3].title.contains("Reddit"))
    }

    func testPersonalizingDurationStaysObservableInUITestMode() {
        let uiTest = LaunchConfiguration.personalizingDurationNanoseconds
        XCTAssertGreaterThanOrEqual(LaunchConfiguration.personalizingStageDelayNanoseconds, 1)
        if LaunchConfiguration.isUITestMode {
            XCTAssertGreaterThanOrEqual(uiTest, 1_400_000_000)
            XCTAssertLessThanOrEqual(uiTest, 1_800_000_000)
        } else {
            XCTAssertGreaterThanOrEqual(uiTest, 3_600_000_000)
            XCTAssertLessThanOrEqual(uiTest, 4_000_000_000)
        }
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
        answers.toggleBuyLocation("Chrono24")
        answers.toggleBuyLocation("Bezel")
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
        XCTAssertEqual(restored.answers.buyLocations, ["Chrono24", "Bezel"])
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
        XCTAssertEqual(OnboardingFlow.resolvedStep(decoded.currentStep), .hook)
        XCTAssertEqual(decoded.answers.watchCount, "1")
        XCTAssertEqual(decoded.answers.priceRange, "Under $1,000")
        XCTAssertEqual(decoded.answers.favoriteMakers, ["Omega"])
        XCTAssertEqual(decoded.answers.favoriteBrand, "Omega")
        XCTAssertTrue(decoded.answers.frustrations.isEmpty)
        XCTAssertNil(decoded.answers.yearlyCollectTarget)
        XCTAssertNil(decoded.answers.collectorGoal)
    }

    func testOnboardingChoiceIconsStayDistinctWithinEachStep() {
        assertUniqueIcons(OnboardingAnswers.collectorGoals) {
            OnboardingOptionCatalog.styleIconName(for: .collectorGoal, option: $0)
        }
        assertUniqueIcons(OnboardingAnswers.collectionYearOptions) {
            OnboardingOptionCatalog.styleIconName(for: .collectionYears, option: $0)
        }
        assertUniqueIcons(OnboardingAnswers.priceCheckFrequencies) {
            OnboardingOptionCatalog.styleIconName(for: .priceCheckFrequency, option: $0)
        }
        XCTAssertEqual(
            OnboardingOptionCatalog.styleIconName(for: .collectionYears, option: "1–3 years"),
            StyleAIconName.clockFrequency
        )
        XCTAssertEqual(
            OnboardingOptionCatalog.styleIconName(for: .collectionYears, option: "3–10 years"),
            StyleAIconName.calendarYears
        )
        XCTAssertNotEqual(
            OnboardingOptionCatalog.styleIconName(for: .collectionYears, option: "1–3 years"),
            OnboardingOptionCatalog.styleIconName(for: .collectionYears, option: "3–10 years")
        )
    }

    func testWelcomeShowcaseFitsNarrowPhoneWithoutHardcodedScreenWidth() {
        XCTAssertEqual(SampleWatchCatalog.showcaseSamples.count, 6)
        XCTAssertEqual(AppTheme.Space.screenHorizontal, AppTheme.Space.md)
        XCTAssertEqual(AppTheme.Layout.onboardingHero, 132)
        XCTAssertLessThan(AppTheme.Layout.onboardingHero, AppTheme.Layout.watchDetailHero)

        let thumbs = SampleWatchCatalog.showcaseSamples.dropFirst().count
        XCTAssertEqual(thumbs, 5)
        let available = 375 - (AppTheme.Space.screenHorizontal * 2)
        let minimumThumb: CGFloat = 44
        let needed = (minimumThumb * CGFloat(thumbs)) + (AppTheme.Space.xs * CGFloat(thumbs - 1))
        XCTAssertLessThanOrEqual(needed, available)
    }

    func testFavoriteBrandTilesStayCompactAndLegible() {
        XCTAssertEqual(AppTheme.Layout.brandPickerLogo, 56)
        XCTAssertEqual(AppTheme.Layout.brandPickerCardHeight, 104)
        XCTAssertLessThan(AppTheme.Layout.brandPickerCardHeight, 124)
        XCTAssertGreaterThan(AppTheme.Layout.brandPickerLogo, 52)
    }

    private func assertUniqueIcons(_ options: [String], icon: (String) -> String?) {
        let names = options.compactMap(icon)
        XCTAssertEqual(names.count, options.count)
        XCTAssertEqual(Set(names).count, names.count, "Each option needs a distinct icon: \(names)")
    }
}

final class WatchScanFlowTests: XCTestCase {
    func testIdentifyStepsAdvanceInOrderAndFinish() {
        XCTAssertEqual(
            WatchScanIdentifyProgress.steps.map(\.title),
            ["Analyzing image", "Identifying the watch", "Pulling live prices"]
        )
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .analyzingImage, completedCount: 0), .active)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .identifyingWatch, completedCount: 0), .pending)
        XCTAssertEqual(WatchScanIdentifyProgress.advancing(completedCount: 0), 1)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .analyzingImage, completedCount: 1), .done)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .identifyingWatch, completedCount: 1), .active)
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .pullingLivePrices, completedCount: 2), .active)
        XCTAssertEqual(WatchScanIdentifyProgress.advancing(completedCount: 2), 3)
        XCTAssertTrue(WatchScanIdentifyProgress.isComplete(3))
        XCTAssertEqual(WatchScanIdentifyProgress.phase(for: .pullingLivePrices, completedCount: 3), .done)
        XCTAssertEqual(WatchScanIdentifyProgress.advancing(completedCount: 9), 3)
    }

    func testIdentifyDurationLandsNearTwoPointFourSeconds() {
        if LaunchConfiguration.isUITestMode {
            XCTAssertLessThan(LaunchConfiguration.scanIdentifyingDurationNanoseconds, 1_000_000_000)
        } else {
            XCTAssertEqual(LaunchConfiguration.scanIdentifyingDurationNanoseconds, 2_400_000_000)
        }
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

    func testScanLayoutTokensKeepChartSlotAndHeroUncropped() {
        XCTAssertEqual(AppTheme.Layout.scanChartHeight, 168)
        XCTAssertEqual(AppTheme.Layout.scanTryHero, 228)
        XCTAssertEqual(AppTheme.Layout.scanResultHero, 196)
        XCTAssertGreaterThan(AppTheme.Layout.scanResultHero, AppTheme.Layout.confirmWatchArtwork)
        XCTAssertGreaterThanOrEqual(AppTheme.Layout.scanTryHero, AppTheme.Layout.scanResultHero)
        XCTAssertEqual(AppTheme.Layout.scanIdentifyThumb, 52)
        XCTAssertEqual(AppTheme.Layout.scanAttributePillHeight, 64)
        XCTAssertLessThan(AppTheme.Layout.scanAttributePillHeight, 96)
        XCTAssertEqual(AppTheme.Layout.scanAttributeValueSize, 15)
        XCTAssertLessThan(AppTheme.Layout.scanChartHeight, AppTheme.Layout.portfolioChartHeight)
    }

    func testAttributePillsCoverRequiredFactsWithMatchedValueSize() {
        let result = WatchScanCatalog.result(from: SampleWatchCatalog.jlcReverso)
        XCTAssertEqual(
            result.attributes.map(\.kind),
            [.reference, .movement, .caseSize, .year, .dialMaterial, .condition]
        )
        XCTAssertEqual(result.attributes.first { $0.kind == .reference }?.value, "Q2548440")
        XCTAssertEqual(result.attributes.first { $0.kind == .movement }?.value, "Calibre 822")
        XCTAssertEqual(result.attributes.first { $0.kind == .caseSize }?.value, "24 mm")
        XCTAssertEqual(result.attributes.first { $0.kind == .movement }?.usesMono, false)
        XCTAssertEqual(result.attributes.first { $0.kind == .caseSize }?.usesMono, true)
        XCTAssertEqual(result.priceTiers.map(\.title), ["Full Set", "Watch Only", "Market Range"])
        XCTAssertGreaterThan(result.priceTiers[0].valueCents, result.priceTiers[1].valueCents)
        XCTAssertFalse(result.about.isEmpty)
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
            "brand-segment-tabs",
            "watch-catalog-browser",
            "paywall-value-bullets",
            "onboarding-watch-showcase",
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

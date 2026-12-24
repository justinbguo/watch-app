import UIKit
import XCTest
@testable import WatchApp

final class TypographyTrackingTests: XCTestCase {
    func testTrackingTokensStayTightAndEditorial() {
        XCTAssertEqual(AppTheme.Tracking.hero, -1.1, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.title, -0.6, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.numeric, -0.4, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.headline, -0.3, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Tracking.tight, -0.2, accuracy: 0.001)
        XCTAssertLessThan(AppTheme.Tracking.hero, AppTheme.Tracking.title)
        XCTAssertLessThan(AppTheme.Tracking.title, AppTheme.Tracking.numeric)
        XCTAssertLessThan(AppTheme.Tracking.numeric, AppTheme.Tracking.headline)
        XCTAssertLessThan(AppTheme.Tracking.headline, 0)
        XCTAssertGreaterThanOrEqual(AppTheme.Tracking.title, -0.8)
        XCTAssertLessThanOrEqual(AppTheme.Tracking.title, -0.5)
    }

    func testTabBarClearanceLeavesRoomAboveTheFloatingBar() {
        XCTAssertGreaterThanOrEqual(AppTheme.Layout.tabBarClearance, 160)
        XCTAssertGreaterThan(AppTheme.Layout.tabBarClearance, AppTheme.Layout.tabBarHeight)
    }

    func testPass4LayoutTokensStayCompactAndUniform() {
        XCTAssertEqual(AppTheme.Layout.filterPillHeight, 28)
        XCTAssertEqual(AppTheme.Layout.watchRowArtwork, 84)
        XCTAssertEqual(AppTheme.Layout.watchRowVerticalPadding, 10)
        XCTAssertEqual(AppTheme.Layout.catalogLineArtwork, 148)
        XCTAssertEqual(AppTheme.Layout.confirmWatchArtwork, 108)
        XCTAssertEqual(AppTheme.Layout.watchDetailHero, 200)
        XCTAssertGreaterThan(AppTheme.Layout.watchRowArtwork, 72)
        XCTAssertEqual(AppTheme.Layout.bottomDockButton, 44)
        XCTAssertEqual(AppTheme.Layout.collectionThreeColumnArtwork, 100)
        XCTAssertEqual(AppTheme.Layout.collectionThreeColumnCardHeight, 168)
        XCTAssertEqual(AppTheme.Layout.collectionTwoColumnTileHeight, 190)
        XCTAssertGreaterThan(AppTheme.Layout.collectionTwoColumnArtwork, AppTheme.Layout.collectionThreeColumnArtwork)
        XCTAssertEqual(AppTheme.Layout.collectionShareCardWidth, 390)
        XCTAssertEqual(AppTheme.Layout.collectionSharePosterHeight, 693)
        XCTAssertEqual(AppTheme.TapTarget.collectionAction, 45)
        XCTAssertEqual(AppTheme.TapTarget.feedMessage, 32)
        XCTAssertEqual(AppTheme.TapTarget.sharePosterAction, 49)
        XCTAssertEqual(AppTheme.Layout.cameraViewfinder, 348)
        XCTAssertEqual(AppTheme.Layout.cameraShutter, 72)
        XCTAssertEqual(AppTheme.Layout.cameraShutterInner, 58)
        XCTAssertEqual(AppTheme.Layout.cameraReticle, 236)
        XCTAssertEqual(AppTheme.Layout.cameraReticleStroke, 1)
        XCTAssertGreaterThan(AppTheme.Layout.cameraSearchGlyph, AppTheme.Layout.cameraHUDGlyph)
        XCTAssertLessThan(AppTheme.Layout.cameraSearchGlyph, AppTheme.TapTarget.minimum)
        XCTAssertGreaterThan(AppTheme.Layout.cameraShutter, AppTheme.Layout.cameraShutterInner)
        XCTAssertEqual(AppTheme.Layout.feedPostWatchArtwork, 220)
        XCTAssertEqual(AppTheme.Layout.onboardingHero, 132)
        XCTAssertEqual(AppTheme.Layout.onboardingBenefitIcon, 28)
        XCTAssertEqual(AppTheme.Layout.collectionShareActionWidthRatio, 0.26, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Layout.profileBioCharacterLimit, 160)
        XCTAssertEqual(AppTheme.Layout.buildingWatchArtwork, 196)
        XCTAssertEqual(AppTheme.Layout.catalogAllArtwork, 156)
        XCTAssertEqual(AppTheme.Layout.paywallHeroCenter, 160)
        XCTAssertEqual(AppTheme.Layout.paywallHeroFlank, 124)
        XCTAssertGreaterThan(AppTheme.Layout.paywallHeroCenter, AppTheme.Layout.paywallHeroFlank)
        XCTAssertEqual(AppTheme.Layout.paywallFooterSize, 11)
        XCTAssertEqual(AppTheme.Layout.customPopupCardInset, 24)
        XCTAssertEqual(AppTheme.Layout.collectionShareHeroArtwork, 220)
        XCTAssertEqual(AppTheme.Layout.collectionShareTrioArtwork, 202)
        XCTAssertGreaterThan(AppTheme.Layout.collectionShareHeroArtwork, AppTheme.Layout.collectionShareTrioArtwork)
        XCTAssertGreaterThan(AppTheme.Layout.collectionShareTrioArtwork, AppTheme.Layout.collectionSharePairArtwork)
        XCTAssertEqual(AppTheme.Layout.wishlistDiscoverArtwork, 168)
        XCTAssertEqual(AppTheme.Layout.wishlistDiscoverTileHeight, 190)
        XCTAssertEqual(AppTheme.Layout.wishlistCardTitleHeight, 36)
        XCTAssertEqual(AppTheme.Layout.wishlistDiscoverCardHeight, 236)
        XCTAssertEqual(AppTheme.Space.screenHorizontal, 16)
        XCTAssertEqual(AppTheme.Layout.onboardingHero, 132)
        XCTAssertEqual(AppTheme.Layout.onboardingShowcaseThumb, 72)
        XCTAssertEqual(AppTheme.Layout.brandPickerCardHeight, 104)
        XCTAssertEqual(AppTheme.Layout.scanChartHeight, 168)
        XCTAssertEqual(AppTheme.Layout.scanResultHero, 196)
        XCTAssertEqual(AppTheme.Layout.scanAttributePillHeight, 64)
    }

    func testPass5MotionTokensStaySnappyAndInterruptible() {
        XCTAssertNotNil(AppTheme.Motion.snappy)
        XCTAssertNotNil(AppTheme.Motion.morph)
        XCTAssertNotNil(AppTheme.Motion.reveal)
        XCTAssertNotNil(AppTheme.Motion.press)
        XCTAssertNotNil(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: true))
        XCTAssertNotNil(AppTheme.Motion.resolved(AppTheme.Motion.reveal, reduceMotion: false))
    }

    func testMonoFontNamesMatchBundledJetBrainsCuts() {
        XCTAssertEqual(AppTheme.Typography.jetBrainsMonoMediumName, "JetBrainsMono-Medium")
        XCTAssertEqual(AppTheme.Typography.jetBrainsMonoBoldName, "JetBrainsMono-Bold")
        XCTAssertTrue(AppTheme.Typography.isCustomMonoAvailable(weight: .medium))
        XCTAssertTrue(AppTheme.Typography.isCustomMonoAvailable(weight: .bold))
        XCTAssertNotNil(UIFont(name: "JetBrainsMono-Medium", size: 16))
        XCTAssertNotNil(UIFont(name: "JetBrainsMono-Bold", size: 16))
    }

    func testInterFontNamesMatchBundledCuts() {
        XCTAssertEqual(AppTheme.Typography.interRegularName, "Inter-Regular")
        XCTAssertEqual(AppTheme.Typography.interMediumName, "Inter-Medium")
        XCTAssertEqual(AppTheme.Typography.interSemiBoldName, "Inter-SemiBold")
        XCTAssertEqual(AppTheme.Typography.interBoldName, "Inter-Bold")
        XCTAssertEqual(AppTheme.Typography.interName(for: .regular), "Inter-Regular")
        XCTAssertEqual(AppTheme.Typography.interName(for: .medium), "Inter-Medium")
        XCTAssertEqual(AppTheme.Typography.interName(for: .semibold), "Inter-SemiBold")
        XCTAssertEqual(AppTheme.Typography.interName(for: .bold), "Inter-Bold")
        for weight: AppTheme.Typography.Weight in [.regular, .medium, .semibold, .bold] {
            XCTAssertTrue(AppTheme.Typography.isCustomInterAvailable(weight: weight))
            XCTAssertNotNil(UIFont(name: AppTheme.Typography.interName(for: weight), size: 16))
        }
    }

    func testInterHelperReturnsAFontForEveryWeight() {
        for weight: AppTheme.Typography.Weight in [.regular, .medium, .semibold, .bold] {
            let font = AppTheme.Typography.inter(size: 18, weight: weight, relativeTo: .body)
            XCTAssertNotNil(font)
        }
        XCTAssertNotNil(AppTheme.Typography.display)
        XCTAssertNotNil(AppTheme.Typography.body)
        XCTAssertNotNil(AppTheme.Typography.editorialCardTitle)
        XCTAssertNotNil(AppTheme.Typography.feedCaption)
    }

    func testMonoHelperReturnsAFontForEveryWeight() {
        for weight: AppTheme.Typography.Weight in [.regular, .medium, .semibold, .bold] {
            let font = AppTheme.Typography.mono(size: 18, weight: weight)
            XCTAssertNotNil(font)
        }
        XCTAssertNotNil(AppTheme.Typography.moneyLarge)
        XCTAssertNotNil(AppTheme.Typography.moneyCaption)
    }

    func testBundledFontFilesAndLicenseShipWithTheAppTarget() throws {
        let fonts = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("WatchApp/Resources/Fonts")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("JetBrainsMono-Medium.ttf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("JetBrainsMono-Bold.ttf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("Inter-Regular.ttf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("Inter-Medium.ttf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("Inter-SemiBold.ttf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fonts.appendingPathComponent("Inter-Bold.ttf").path))
        let license = try String(contentsOf: fonts.appendingPathComponent("OFL.txt"), encoding: .utf8)
        XCTAssertTrue(license.contains("SIL OPEN FONT LICENSE"))
        XCTAssertTrue(license.contains("JetBrains Mono"))
        let interLicense = try String(contentsOf: fonts.appendingPathComponent("Inter-OFL.txt"), encoding: .utf8)
        XCTAssertTrue(interLicense.contains("SIL OPEN FONT LICENSE"))
        XCTAssertTrue(interLicense.contains("The Inter Project Authors"))
    }

    func testInfoPlistRegistersInterAndJetBrainsCutsUsedByAppTheme() throws {
        let plistURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("WatchApp/Resources/Info.plist")
        let plist = try XCTUnwrap(NSDictionary(contentsOf: plistURL))
        let fonts = try XCTUnwrap(plist["UIAppFonts"] as? [String])
        let expected = [
            "Inter-Regular.ttf",
            "Inter-Medium.ttf",
            "Inter-SemiBold.ttf",
            "Inter-Bold.ttf",
            "JetBrainsMono-Medium.ttf",
            "JetBrainsMono-Bold.ttf"
        ]
        XCTAssertEqual(Set(fonts), Set(expected))
        XCTAssertEqual(AppTheme.Typography.interRegularName, "Inter-Regular")
        XCTAssertEqual(AppTheme.Typography.interMediumName, "Inter-Medium")
        XCTAssertEqual(AppTheme.Typography.interSemiBoldName, "Inter-SemiBold")
        XCTAssertEqual(AppTheme.Typography.interBoldName, "Inter-Bold")
        XCTAssertTrue(fonts.contains("\(AppTheme.Typography.interRegularName).ttf"))
        XCTAssertTrue(fonts.contains("\(AppTheme.Typography.interMediumName).ttf"))
        XCTAssertTrue(fonts.contains("\(AppTheme.Typography.interSemiBoldName).ttf"))
        XCTAssertTrue(fonts.contains("\(AppTheme.Typography.interBoldName).ttf"))
        XCTAssertTrue(fonts.contains("\(AppTheme.Typography.jetBrainsMonoMediumName).ttf"))
        XCTAssertTrue(fonts.contains("\(AppTheme.Typography.jetBrainsMonoBoldName).ttf"))
    }
}

final class BrushedSteelButtonTests: XCTestCase {
    func testBrushedSteelTokensMatchTheAddWatchBoard() {
        XCTAssertEqual(AppTheme.BrushedSteel.topLightHex, 0xFBFBF9)
        XCTAssertEqual(AppTheme.BrushedSteel.bottomLightHex, 0xECEFE9)
        XCTAssertEqual(AppTheme.BrushedSteel.topDarkHex, 0x25302A)
        XCTAssertEqual(AppTheme.BrushedSteel.bottomDarkHex, 0x19221D)
        XCTAssertEqual(AppTheme.BrushedSteel.cornerRadius, 14)
        XCTAssertEqual(AppTheme.BrushedSteel.lightStrokeOpacity, 0.14, accuracy: 0.001)
        XCTAssertEqual(AppTheme.BrushedSteel.darkStrokeOpacity, 0.16, accuracy: 0.001)
    }

    func testBrushedSteelIsNeutralChromeNotEmeraldEnamel() {
        XCTAssertNotEqual(AppTheme.BrushedSteel.topLightHex, AppTheme.SoftEnamel.emeraldTopHex)
        XCTAssertNotEqual(AppTheme.BrushedSteel.bottomLightHex, AppTheme.SoftEnamel.emeraldBottomHex)
        XCTAssertGreaterThan(AppTheme.BrushedSteel.topLightHex, AppTheme.BrushedSteel.bottomLightHex)
        XCTAssertGreaterThan(AppTheme.BrushedSteel.topDarkHex, AppTheme.BrushedSteel.bottomDarkHex)
    }

    func testBrushedSteelPressSinksAndShrinksShadow() {
        XCTAssertLessThan(AppTheme.BrushedSteel.shadowPressedRadius, AppTheme.BrushedSteel.shadowRadius)
        XCTAssertLessThan(AppTheme.BrushedSteel.shadowPressedY, AppTheme.BrushedSteel.shadowY)
        XCTAssertEqual(AppTheme.SoftEnamel.pressedScale, 0.97, accuracy: 0.001)
    }
}

final class SoftEnamelButtonTests: XCTestCase {
    func testEmeraldEnamelTokensMatchTheSoftEnamelBevelBoard() {
        XCTAssertEqual(AppTheme.SoftEnamel.emeraldTopHex, 0x0D7A4E)
        XCTAssertEqual(AppTheme.SoftEnamel.emeraldBottomHex, 0x005130)
        XCTAssertEqual(AppTheme.SoftEnamel.emeraldPressedTopHex, 0x0A6842)
        XCTAssertEqual(AppTheme.SoftEnamel.emeraldPressedBottomHex, 0x003D24)
        XCTAssertEqual(AppTheme.SoftEnamel.emeraldDarkTopHex, 0x14945E)
        XCTAssertEqual(AppTheme.SoftEnamel.emeraldDarkBottomHex, 0x006039)
    }

    func testPorcelainEnamelTokensStayWarmInLightAndSlateInDark() {
        XCTAssertEqual(AppTheme.SoftEnamel.porcelainLightTopHex, 0xFFFFFF)
        XCTAssertEqual(AppTheme.SoftEnamel.porcelainLightBottomHex, 0xEEF3F0)
        XCTAssertEqual(AppTheme.SoftEnamel.porcelainDarkTopHex, 0x24332C)
        XCTAssertEqual(AppTheme.SoftEnamel.porcelainDarkBottomHex, 0x17241E)
        XCTAssertGreaterThan(AppTheme.SoftEnamel.porcelainLightTopHex, AppTheme.SoftEnamel.porcelainLightBottomHex)
        XCTAssertGreaterThan(AppTheme.SoftEnamel.porcelainDarkTopHex, AppTheme.SoftEnamel.porcelainDarkBottomHex)
    }

    func testPressPhysicsStayTactileAndCompact() {
        XCTAssertEqual(AppTheme.SoftEnamel.pressedScale, 0.97, accuracy: 0.001)
        XCTAssertEqual(AppTheme.SoftEnamel.pressedSettle, 1, accuracy: 0.001)
        XCTAssertEqual(AppTheme.SoftEnamel.disabledOpacity, 0.45, accuracy: 0.001)
        XCTAssertLessThan(AppTheme.SoftEnamel.emeraldGlowPressedRadius, AppTheme.SoftEnamel.emeraldGlowRadius)
        XCTAssertLessThan(AppTheme.SoftEnamel.porcelainShadowPressedRadius, AppTheme.SoftEnamel.porcelainShadowRadius)
    }

    func testButtonHitTargetsStayAtLeastFortyFourPoints() {
        XCTAssertEqual(AppTheme.TapTarget.minimum, 44)
        XCTAssertEqual(AppTheme.TapTarget.button, 54)
        XCTAssertEqual(AppTheme.Layout.filterPillHeight, 28)
        XCTAssertEqual(AppTheme.Layout.headerPillHeight, 36)
        XCTAssertEqual(AppTheme.Layout.bottomDockButton, 44)
        XCTAssertEqual(AppTheme.Layout.tabSelectedHeight, 44)
        XCTAssertGreaterThan(AppTheme.TapTarget.minimum, AppTheme.Layout.filterPillHeight)
        XCTAssertGreaterThan(AppTheme.TapTarget.minimum, AppTheme.Layout.headerPillHeight)
    }

    func testCompactFilterPillsUseATighterGlowThanPrimaryButtons() {
        XCTAssertLessThan(AppTheme.SoftEnamel.emeraldGlowCompactRadius, AppTheme.SoftEnamel.emeraldGlowRadius)
        XCTAssertLessThan(AppTheme.SoftEnamel.porcelainShadowCompactRadius, AppTheme.SoftEnamel.porcelainShadowRadius)
        XCTAssertLessThanOrEqual(AppTheme.SoftEnamel.emeraldGlowCompactY, AppTheme.SoftEnamel.emeraldGlowY)
    }

    func testContentConfigurationsCoverTextIconAndBareIconLabelPairs() {
        XCTAssertEqual(SoftEnamelContent.text("Add Watch").title, "Add Watch")
        XCTAssertNil(SoftEnamelContent.text("Add Watch").systemImage)
        XCTAssertFalse(SoftEnamelContent.text("Continue").usesBareIcon)

        XCTAssertEqual(SoftEnamelContent.icon("xmark").systemImage, "xmark")
        XCTAssertNil(SoftEnamelContent.icon("xmark").title)
        XCTAssertTrue(SoftEnamelContent.icon("plus").usesBareIcon)

        let pair = SoftEnamelContent.iconAndText(icon: "plus", title: "Add Watch")
        XCTAssertEqual(pair.systemImage, "plus")
        XCTAssertEqual(pair.title, "Add Watch")
        XCTAssertTrue(pair.usesBareIcon)

        let edit = SoftEnamelContent.iconAndText(icon: "pencil", title: "Edit Watch")
        XCTAssertTrue(edit.usesBareIcon)
        XCTAssertFalse(edit.usesIconWell)
        XCTAssertFalse(SoftEnamelContent.isBareAddGlyph("pencil"))
        let hide = SoftEnamelContent.iconAndText(icon: "eye.slash", title: "Hide values")
        XCTAssertTrue(hide.usesBareIcon)
        XCTAssertFalse(hide.usesIconWell)
        let share = SoftEnamelContent.iconAndText(icon: "square.and.arrow.up", title: "Share")
        XCTAssertTrue(share.usesBareIcon)
        XCTAssertFalse(share.usesIconWell)
        let message = SoftEnamelContent.iconAndText(icon: "bubble.left", title: "Message")
        XCTAssertTrue(message.usesBareIcon)
        XCTAssertFalse(message.usesIconWell)
    }

    func testOpticalOffsetsNudgeAsymmetricGlyphsWithoutMovingHitTargets() {
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "chevron.left"), CGSize(width: -1, height: 0))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "chevron.right"), CGSize(width: 1, height: 0))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "arrow.up"), CGSize(width: 0, height: -0.5))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "paperplane.fill"), CGSize(width: 1, height: -0.5))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "magnifyingglass"), CGSize(width: -0.5, height: -0.5))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "camera"), CGSize(width: 0, height: 0.5))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "pencil"), CGSize(width: 0.5, height: -0.5))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "trash"), CGSize(width: 0, height: 0.5))
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "plus"), .zero)
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "xmark"), .zero)
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "watch.analog"), .zero)
    }

    func testDestructiveSecondarySharesPorcelainGeometry() {
        XCTAssertNotEqual(SoftEnamelKind.porcelain, SoftEnamelKind.porcelainDestructive)
        XCTAssertNotEqual(SoftEnamelKind.porcelain, SoftEnamelKind.porcelainNeutral)
        XCTAssertEqual(SoftEnamelGlyph.labelColor(kind: .porcelainDestructive), AppTheme.Color.enamelDestructive)
        XCTAssertEqual(SoftEnamelGlyph.labelColor(kind: .emerald), AppTheme.Color.buttonLabel)
        XCTAssertEqual(SoftEnamelGlyph.labelColor(kind: .porcelainNeutral), AppTheme.Color.textPrimary)
    }
}

final class HairlineGhostButtonTests: XCTestCase {
    func testHairlineGhostTokensMatchOptionTwoSpec() {
        XCTAssertEqual(AppTheme.HairlineGhost.fillOpacity, 0.02, accuracy: 0.0001)
        XCTAssertEqual(AppTheme.HairlineGhost.strokeOpacity, 0.14, accuracy: 0.0001)
        XCTAssertEqual(AppTheme.HairlineGhost.strokeWidth, 1, accuracy: 0.001)
        XCTAssertEqual(AppTheme.HairlineGhost.cornerRadius, 12, accuracy: 0.001)
        XCTAssertEqual(AppTheme.Radius.hairlineGhost, 12, accuracy: 0.001)
        XCTAssertEqual(AppTheme.HairlineGhost.pressedOpacity, 0.75, accuracy: 0.0001)
        XCTAssertEqual(AppTheme.HairlineGhost.pressedFillOpacity, 0.06, accuracy: 0.0001)
        XCTAssertEqual(AppTheme.HairlineGhost.darkLabelHex, 0xE6EAE7)
        XCTAssertEqual(AppTheme.HairlineGhost.lightLabelHex, 0x102018)
        XCTAssertEqual(AppTheme.HairlineGhost.compactHeight, 32, accuracy: 0.001)
        XCTAssertEqual(AppTheme.TapTarget.feedMessage, AppTheme.HairlineGhost.compactHeight)
        XCTAssertGreaterThanOrEqual(AppTheme.TapTarget.minimum, AppTheme.HairlineGhost.compactHeight)
    }

    func testHairlineGhostShapesCoverRoundedAndCapsule() {
        XCTAssertEqual(HairlineGhostShape.standard, .rounded(12))
        XCTAssertNotEqual(HairlineGhostShape.standard, .capsule)
        XCTAssertEqual(HairlineGhostShape.rounded(12), .rounded(AppTheme.HairlineGhost.cornerRadius))
    }

    func testHairlineGhostPressStaysQuietWithoutBounce() {
        XCTAssertLessThan(AppTheme.HairlineGhost.pressedOpacity, 1)
        XCTAssertGreaterThan(AppTheme.HairlineGhost.pressedFillOpacity, AppTheme.HairlineGhost.fillOpacity)
        XCTAssertEqual(AppTheme.SoftEnamel.pressedScale, 0.97, accuracy: 0.001)
        XCTAssertNotNil(AppTheme.Motion.quick)
    }

    func testHairlineGhostLabelsUseInterMediumAndBareIcons() {
        XCTAssertEqual(AppTheme.Typography.interName(for: .medium), "Inter-Medium")
        XCTAssertEqual(HairlineGhostSize.standard.iconPointSize, 15)
        XCTAssertEqual(HairlineGhostSize.compact.iconPointSize, 12)
        let share = SoftEnamelContent.iconAndText(icon: "square.and.arrow.up", title: "Share")
        XCTAssertTrue(share.usesBareIcon)
        XCTAssertFalse(share.usesIconWell)
        let message = SoftEnamelContent.iconAndText(icon: "bubble.left", title: "Message")
        XCTAssertTrue(message.usesBareIcon)
        XCTAssertFalse(message.usesIconWell)
        let edit = SoftEnamelContent.iconAndText(icon: "pencil", title: "Edit")
        XCTAssertTrue(edit.usesBareIcon)
        XCTAssertFalse(edit.usesIconWell)
    }

    func testDestructiveTertiaryStaysASeparateMutedAction() {
        XCTAssertNotEqual(SoftEnamelKind.emerald, SoftEnamelKind.porcelainDestructive)
        let remove = SoftEnamelContent.iconAndText(icon: "trash", title: "Remove from collection")
        XCTAssertTrue(remove.usesBareIcon)
        XCTAssertFalse(remove.usesIconWell)
        XCTAssertEqual(SoftEnamelGlyph.opticalOffset(for: "trash"), CGSize(width: 0, height: 0.5))
        XCTAssertEqual(AppTheme.HairlineGhost.strokeWidth, AppTheme.Stroke.hairline)
    }
}

final class StudioWatchTileProportionTests: XCTestCase {
    func testTwoColumnStudioTilesStayPortraitSquareOnAStandardPhone() {
        XCTAssertEqual(AppTheme.Layout.studioTilePortraitAspect, 1 / 1.08, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(1 / AppTheme.Layout.studioTilePortraitAspect, 1.05)
        XCTAssertLessThanOrEqual(1 / AppTheme.Layout.studioTilePortraitAspect, 1.10)
        XCTAssertGreaterThanOrEqual(AppTheme.Layout.collectionTwoColumnTileHeight, 185)
        XCTAssertLessThanOrEqual(AppTheme.Layout.collectionTwoColumnTileHeight, 200)
        XCTAssertEqual(AppTheme.Layout.wishlistDiscoverTileHeight, AppTheme.Layout.collectionTwoColumnTileHeight)
        XCTAssertEqual(StudioWatchTileShape.portrait.aspectRatio, AppTheme.Layout.studioTilePortraitAspect)
    }

    func testStudioArtworkFillsMostOfTheTileWithTightPadding() {
        XCTAssertEqual(AppTheme.Layout.studioTileVerticalPadding, 3)
        XCTAssertGreaterThanOrEqual(AppTheme.Layout.studioTileVerticalPadding, 3)
        XCTAssertLessThanOrEqual(AppTheme.Layout.studioTileVerticalPadding, 4)
        XCTAssertEqual(AppTheme.Layout.studioTileHorizontalPadding, 8)
        XCTAssertGreaterThanOrEqual(AppTheme.Layout.studioTileArtworkFill, 0.94)
        XCTAssertLessThanOrEqual(AppTheme.Layout.studioTileArtworkFill, 0.96)
        XCTAssertEqual(AppTheme.Layout.studioTileHeartPadding, 10)
        let filled = AppTheme.Layout.collectionTwoColumnTileHeight * AppTheme.Layout.studioTileArtworkFill
        XCTAssertGreaterThan(
            filled,
            AppTheme.Layout.collectionTwoColumnTileHeight - (AppTheme.Layout.studioTileVerticalPadding * 2) - 4
        )
        XCTAssertGreaterThan(AppTheme.Layout.collectionTwoColumnArtwork, 140)
        XCTAssertGreaterThan(AppTheme.Layout.wishlistDiscoverArtwork, 140)
    }

    func testStudioTilesKeepMinimalVerticalPaddingForHighFill() {
        let twoColumnAvailable = AppTheme.Layout.collectionTwoColumnTileHeight
            - (AppTheme.Layout.studioTileVerticalPadding * 2)
        XCTAssertGreaterThanOrEqual(
            twoColumnAvailable / AppTheme.Layout.collectionTwoColumnTileHeight,
            0.96
        )
        let threeColumnAvailable = AppTheme.Layout.collectionThreeColumnTileHeight
            - (AppTheme.Layout.studioTileVerticalPadding * 2)
        XCTAssertGreaterThanOrEqual(
            threeColumnAvailable / AppTheme.Layout.collectionThreeColumnTileHeight,
            0.94
        )
        XCTAssertGreaterThan(
            AppTheme.Layout.studioTileHorizontalPadding,
            AppTheme.Layout.studioTileVerticalPadding
        )
    }

    func testThreeColumnAndCatalogThumbnailsScaleUpWithTheGrid() {
        XCTAssertEqual(StudioWatchTileShape.square.aspectRatio, 1, accuracy: 0.0001)
        XCTAssertEqual(AppTheme.Layout.studioTileSquareAspect, 1, accuracy: 0.0001)
        XCTAssertGreaterThan(AppTheme.Layout.collectionThreeColumnArtwork, 78)
        XCTAssertGreaterThan(AppTheme.Layout.collectionThreeColumnTileHeight, 108)
        XCTAssertGreaterThan(AppTheme.Layout.watchRowArtwork, 72)
        XCTAssertGreaterThan(AppTheme.Layout.catalogLineArtwork, 120)
        XCTAssertGreaterThan(AppTheme.Layout.catalogAllArtwork, 132)
        XCTAssertGreaterThan(AppTheme.Layout.collectionTwoColumnCardHeight, AppTheme.Layout.collectionTwoColumnTileHeight)
        XCTAssertGreaterThan(AppTheme.Layout.wishlistDiscoverCardHeight, AppTheme.Layout.wishlistDiscoverTileHeight)
    }
}

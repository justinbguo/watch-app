#!/usr/bin/env python3
"""Print the xcodebuild -only-testing targets a diff can affect.

Screen files map straight to UI journeys through SCREENS. Shared files are traced:
changed line -> owning symbol -> files that use it -> ... -> screens.
Targets go to stdout, reasons to stderr. Anything untraceable, or that reaches most screens, selects SMOKE.
"""
import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
APP = "apps/ios/WatchApp/"
UI_FILE = "apps/ios/WatchAppUITests/WatchAppUITests.swift"
UI_TARGET = "WatchAppUITests/WatchAppUITests/"
UNIT_TARGET = "WatchAppTests"

ONBOARDING = [
    "testOnboardingHookQuestionsAhaPaywallAndCollection",
    "testOnboardingFirstTimerTrialAndReminder",
]
TOUR = ["testTourLightsUpEachStopAndEndsOnCollection"]
SCAN = [
    "testScanQuestionsNarrowAChoice",
    "testScanAsksForTheBackWhenThereIsNoModel",
    "testScanAsksBeforeItNamesADoubtfulWatch",
    "testScanLibraryAdjustmentAndPhotoEvidence",
    "testScanImageFinishesBeforeOpeningPricePaywall",
    "testScanImageFailureOffersRetryWithoutAdvancing",
    "testScanPricePurchaseContinuesToEstimate",
    "testScanPricePaywallDismissalSavesWithoutValuation",
    "testScanCasebackAtLargeText",
    "testScanCasebackWarningKeepsTheFrontPhoto",
    "testScanObservedReferenceUsesItsOwnPrice",
    "testScanRequiresCasebackAndCanRetakeFront",
    "testScanAnswersWithModelPictureAndSaves",
    "testScanWrongAnswerIsOneTapFromSearch",
    "testScanShowsOwnPhotoWhilePictureIsPending",
    "testScanWithoutAnEstimateNeverShowsZero",
    "testScanOffersAChoiceBetweenModels",
    "testScanOfAnUnlistedWatchSavesItsNameAndPrice",
    "testScanDatesAnOldPrice",
    "testScanSaysWhenItIsStillLookingForAPrice",
    "testScanPriceSearchCompletesBeforeOwnership",
    "testScanWaitingHeadersRotateDuringRealMotion",
    "testScanPriceAccessFailureOpensPaywall",
    "testScanPricePurchaseWithDelayedAccessDoesNotReopenPaywall",
    "testScanPriceJourneyAtLargeText",
    "testScanThatCannotAnswerOffersAWayForward",
    "testScanWarnsAboutGlareAndBlurBeforeItRuns",
]
MANUAL = ["testManualConfirmWatchKeepsIdentityEditable", "testManualSuggestionsPreserveOwnershipAndExactValue", "testManualEntryAtLargeTextAndDiscard", "testManualPhotoAndInvalidAmount"]
ADD_WATCH = SCAN + MANUAL + [
    "testCameraFirstSourcesAndGalleryAdjustment",
    "testCameraDeniedKeepsAlternateSourcesAvailable",
    "testPastedLinkFindsTheWatch",
    "testServerModelIsBrowsedSavedAndAddedWithoutAScan",
    "testCameraFirstAddWatchOpensSearchWithManualAdd",
    "testConfirmWatchKeepsMatchedIdentityReadOnly",
    "testFreeCapOpensPaywallOnAddWatch",
]
CONFIRM = SCAN + MANUAL + ["testConfirmWatchKeepsMatchedIdentityReadOnly"]
GRID = ["testCollectionSwitchesToThreeColumnGrid", "testFirstWatchRevealShowsTotalThenPaywallOnce"]
SHARE = ["testShareCollectionPopupOpensAndDismisses", "testShareStudioFitsEveryHeroLayout", "testFirstWatchRevealShowsTotalThenPaywallOnce"]
LOG_WEAR = ["testLogWearCountsOnWatchDetailAndPostsToFeed"]
DETAIL = ["testWatchDetailAndEdit"] + LOG_WEAR
WISHLIST = [
    "testServerModelIsBrowsedSavedAndAddedWithoutAScan",
    "testWishlistAddAndMoveToCollection",
    "testEmptyCollectionAndWishlistShowPrompts",
    "testWishlistHeartSavesAndDetailEditsTarget",
    "testWishlistDetailSavesAnUnsavedWatch",
]
FEED = ["testFeedUnlockComposeReportAndBlock", "testFeedEmptyWhenAllAuthorsBlockedOffersBlockedUsers"]
GATE = ["testLockedFeedStopsAtTheWallAndUnlocksFromTheTray"]
COMPOSE = FEED[:1] + ["testComposeFromGalleryWristShotAndWishlist"]
DOUBLE_TAP = ["testDoubleTapLikesWithoutOpeningThePost"]
SOCIAL = ["testCommentReplyMentionAndCollectorProfile"]
BELL = ["testNotificationsBellOpensTheComment", "testNotificationsListLikesCommentsAndReplies"]
PUBLIC_PROFILE = ["testPublicProfileFromProfileTab"]
MESSAGES = ["testMessagesInboxAndSendFromFeedPost", "testMessagingReportFailureAndWatchContext"]
PROFILE = ["testProfileStatsEditAndDeleteAccount"]
OWN_POST = ["testEditAndDeleteOwnPost"]
FOLLOW = ["testFollowCollectorAndSeeFollowLists"]
PAYWALL = [
    "testScanPriceAccessFailureOpensPaywall",
    "testScanPricePurchaseWithDelayedAccessDoesNotReopenPaywall",
    "testScanPricePaywallDismissalSavesWithoutValuation",
    "testScanPricePurchaseContinuesToEstimate",
    "testPrimaryPaywallDismissOpensTheGiftAndXKeepsFree",
    "testRescuePaywallClaimRecordsDiscountedStandard",
    "testLifetimePlanHidesTheSettingsUpgradePill",
]
CORE_SCREENS = ["testCaptureTenCoreScreens"]
# One pass over the app, for a change that reaches most screens. `--all` before a release covers the rest.
SMOKE = CORE_SCREENS + ["testScanAnswersWithModelPictureAndSaves", "testScanPricePaywallDismissalSavesWithoutValuation", "testWatchDetailAndEdit"]

# Every file under Features/ belongs here. A trailing "/" covers a folder; exact files win.
SCREENS = {
    "Features/Collection/AddWatchSheet.swift": ADD_WATCH,
    "Features/Collection/ManualWatchEntryView.swift": MANUAL,
    "Features/Collection/ScanFollowUpViews.swift": SCAN,
    "Features/Collection/ScanExperienceViews.swift": CONFIRM + ONBOARDING,
    "Features/Collection/ScanPhotoAdjustment.swift": ["testScanLibraryAdjustmentAndPhotoEvidence", "testScanCasebackAtLargeText"],
    "Features/Collection/ScanEvidencePhotos.swift": ["testScanLibraryAdjustmentAndPhotoEvidence"],
    "Features/Collection/ScanViewfinderShade.swift": ["testCameraFirstSourcesAndGalleryAdjustment", "testScanLibraryAdjustmentAndPhotoEvidence", "testScanCasebackAtLargeText"],
    "Features/Collection/PriceReportTray.swift": ["testScanAnswersWithModelPictureAndSaves", "testScanOfAnUnlistedWatchSavesItsNameAndPrice"],
    "Features/Collection/EmptyCollectionGuide.swift": ["testEmptyCollectionAndWishlistShowPrompts", "testScanCasebackAtLargeText"] + ONBOARDING + TOUR,
    "Features/Collection/CollectionShareCardView.swift": SHARE,
    "Features/Collection/CollectionShareRenderer.swift": SHARE,
    "Features/Collection/CollectionWatchGrid.swift": GRID,
    "Features/Collection/WatchProfileView.swift": DETAIL,
    "Features/Collection/EditWatchSheet.swift": DETAIL[:1],
    "Features/Collection/CostBasisTray.swift": DETAIL[:1],
    "Features/Collection/LogWearSheet.swift": LOG_WEAR,
    "Features/Collection/CollectionView.swift": GRID + [
        "testEmptyCollectionAndWishlistShowPrompts",
        "testCameraFirstAddWatchOpensSearchWithManualAdd",
    ] + SHARE + LOG_WEAR + ONBOARDING + TOUR,
    "Features/Wishlist/MoveToCollectionSheet.swift": ["testWishlistAddAndMoveToCollection", "testFreeCapOnWishlistMoveKeepsItem"],
    "Features/Wishlist/": WISHLIST,
    "Features/Feed/FeedUnlockGateView.swift": GATE,
    "Features/Feed/RedeemInviteSheet.swift": GATE,
    "Features/Feed/MessagesInboxView.swift": MESSAGES,
    "Features/Feed/MessageThreadView.swift": MESSAGES,
    "Features/Feed/ComposePostSheet.swift": COMPOSE + OWN_POST,
    "Features/Feed/ComposeWatchPicker.swift": COMPOSE + OWN_POST,
    "Features/Feed/ReportContentSheet.swift": FEED[:1] + ["testMessagingReportFailureAndWatchContext"],
    "Features/Feed/FeedPostCard.swift": FEED + SOCIAL + DOUBLE_TAP,
    "Features/Feed/PostDetailView.swift": SOCIAL + BELL,
    "Features/Feed/CommentViews.swift": SOCIAL + BELL,
    "Features/Feed/MentionText.swift": SOCIAL,
    "Features/Feed/CollectorProfileView.swift": SOCIAL + PUBLIC_PROFILE + FOLLOW,
    "Features/Feed/CollectorSections.swift": SOCIAL + PUBLIC_PROFILE + FOLLOW + OWN_POST,
    "Features/Feed/CollectorWatchView.swift": SOCIAL,
    "Features/Feed/FollowListView.swift": FOLLOW,
    "Features/Feed/LeaderboardView.swift": BELL + FOLLOW + ["testFirstWatchRevealShowsTotalThenPaywallOnce"],
    "Features/Feed/NotificationsView.swift": BELL + FOLLOW,
    "Features/Feed/SocialRouter.swift": FEED + GATE + MESSAGES + SOCIAL + BELL + PUBLIC_PROFILE + OWN_POST + FOLLOW,
    "Features/Feed/": FEED + GATE + SOCIAL + DOUBLE_TAP,
    "Features/Profile/BlockedUsersView.swift": FEED[1:] + PROFILE,
    "Features/Profile/ProfileView.swift": PROFILE + PUBLIC_PROFILE + OWN_POST + FOLLOW,
    "Features/Profile/SettingsView.swift": PROFILE + PUBLIC_PROFILE + PAYWALL,
    "Features/Profile/TesterControls.swift": BELL + FOLLOW,
    "Features/Profile/": PROFILE + PUBLIC_PROFILE,
    "Features/Paywall/": PAYWALL + ONBOARDING,
    "Features/Onboarding/AhaMomentView.swift": CONFIRM,
    "Features/Onboarding/BuildingCollectionView.swift": CONFIRM,
    "Features/Onboarding/WatchNoteTagPicker.swift": CONFIRM,
    "Features/Onboarding/ScanDemoViews.swift": CONFIRM + ONBOARDING,
    "Features/Onboarding/OnboardingComponents.swift": ONBOARDING + CONFIRM,
    "Features/Onboarding/": ONBOARDING,
}

# The app shell and build settings can break any screen.
EVERYTHING = {
    APP + "WatchAppApp.swift",
    APP + "App/RootView.swift",
    APP + "App/RootTabView.swift",
    APP + "Resources/Info.plist",
    "apps/ios/project.yml",
}

# SwiftUI calls these itself, so a change belongs to the enclosing type.
IMPLICIT = {"body", "makeBody", "path", "makeUIView", "updateUIView", "makeCoordinator"}
TYPES = {"struct", "class", "enum", "protocol", "extension", "actor"}
DECL = re.compile(
    r"^(?P<indent>\s*)(?:@\w+(?:\([^)]*\))?\s+)*"
    r"(?P<mods>(?:(?:private|fileprivate|public|internal|static|final|override|mutating|"
    r"nonisolated|lazy|weak|indirect|class)(?:\(set\))?\s+)*)"
    r"(?P<kind>struct|class|enum|protocol|extension|actor|func|let|var|case|typealias|init)\b"
    r"\s*(?P<name>\w+)?"
)


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)


def read(path):
    file = ROOT / path
    return file.read_text(encoding="utf-8").splitlines() if file.is_file() else []


def is_code(line):
    text = line.strip()
    return bool(text) and not text.startswith("//") and bool(re.search(r"\w", text))


def owner(lines, index):
    """(symbol, qualifier, type) for a line. Private and implicit members belong to their type."""
    chain = []
    limit = None
    for i in range(index, -1, -1):
        if not is_code(lines[i]):
            continue
        indent = len(lines[i]) - len(lines[i].lstrip())
        if limit is not None and indent >= limit:
            continue
        match = DECL.match(lines[i])
        if match:
            chain.append(match)
        limit = indent
        if indent == 0:
            break
    holder = None
    for match in reversed(chain):
        if match["kind"] in TYPES:
            holder = match["name"]
            continue
        name, mods = match["name"], match["mods"]
        if match["kind"] == "init" or not name or name in IMPLICIT or "private" in mods:
            break
        return (name, holder if "static" in mods else None, holder)
    return (holder, None, None) if holder else None


def changes(base):
    """{path: (old changed line indexes, new changed line indexes)}"""
    result = {}
    path = None
    for line in git("diff", "--no-renames", "--no-ext-diff", "-U0", base).stdout.splitlines():
        if line.startswith("diff --git "):
            path = line.split(" b/", 1)[1]
            result[path] = ([], [])
            continue
        hunk = re.match(r"@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", line)
        if hunk and path:
            for side, (start, count) in enumerate([(hunk[1], hunk[2]), (hunk[3], hunk[4])]):
                first, size = int(start), int(count or 1)
                result[path][side].extend(range(first - 1, first - 1 + size))
    for new in git("ls-files", "--others", "--exclude-standard").stdout.splitlines():
        lines = read(new) if new.endswith(".swift") else []
        result[new] = ([], list(range(len(lines))))
    return result


def changed_symbols(path, sides, base):
    """Owning symbols of every changed code line, and whether each one resolved."""
    found, resolved = set(), True
    old = git("show", f"{base}:{path}").stdout.splitlines() if sides[0] else []
    new = read(path)
    declared = {m["name"] for m in map(DECL.match, new) if m}
    for lines, indexes in ((old, sides[0]), (new, sides[1])):
        for index in indexes:
            if index >= len(lines) or not is_code(lines[index]) or lines[index].startswith("import "):
                continue
            symbol = owner(lines, index)
            if not symbol:
                resolved = False
            # The build proves a deleted declaration has no users left.
            elif symbol[0] in declared:
                found.add(symbol)
    return found, resolved


def screen_tests(path):
    relative = path[len(APP):]
    if relative in SCREENS:
        return SCREENS[relative]
    folders = [key for key in SCREENS if key.endswith("/") and relative.startswith(key)]
    return SCREENS[max(folders, key=len)] if folders else None


def index_words(sources):
    """{word: {path: [indexes of the code lines that contain it]}}"""
    index = {}
    for path, lines in sources.items():
        for i, line in enumerate(lines):
            if is_code(line):
                for word in set(re.findall(r"\w+", line)):
                    index.setdefault(word, {}).setdefault(path, []).append(i)
    return index


def trace(symbols, origin, sources, index, owners):
    """Follow symbols through shared files until they reach mapped screens."""
    screens, queue, seen = set(), [(s, origin) for s in symbols], set()
    while queue:
        (name, qualifier, holder), home = queue.pop()
        if (name, qualifier, holder) in seen:
            continue
        seen.add((name, qualifier, holder))
        called = False
        # Static members are read as `Type.name`, or `.name` when the type is inferred.
        used = re.compile(rf"(?:\b{re.escape(qualifier)}|(?<![\w)\]?]))\.{re.escape(name)}\b") if qualifier else None
        for path, hits in index.get(name, {}).items():
            lines = sources[path]
            if used and path != home:
                hits = [i for i in hits if used.search(lines[i])]
            hits = [i for i in hits if not ((m := DECL.match(lines[i])) and m["name"] == name)]
            if not hits:
                continue
            called = True
            if path in EVERYTHING or screen_tests(path) is not None:
                screens.add(path)
                continue
            for i in hits:
                if (path, i) not in owners:
                    owners[path, i] = owner(lines, i)
                if owners[path, i]:
                    queue.append((owners[path, i], path))
        # Protocol witnesses can have no visible caller, so follow the type instead.
        if not called and holder:
            queue.append(((holder, None, None), home))
    return screens


def ui_file_tests(sides, base, all_tests):
    """Changed journeys, plus every journey that calls a changed helper."""
    lines = read(UI_FILE)
    functions, current = {}, None
    for i, line in enumerate(lines):
        match = re.match(r"    (?:private )?func (\w+)|^    private var (\w+)", line)
        if match:
            current = match[1] or match[2]
        elif line == "}":
            current = None
        if current:
            functions.setdefault(current, []).append(i)
    touched = {name for name, body in functions.items() if set(body) & set(sides[1])}
    if any(is_code(lines[i]) for i in sides[1] if not any(i in body for body in functions.values())):
        return set(all_tests)
    while True:
        callers = {
            name for name, body in functions.items()
            if name not in touched
            and any(re.search(rf"\b{t}\b", lines[i]) for i in body for t in touched if t not in all_tests)
        }
        if not callers:
            return touched & set(all_tests)
        touched |= callers


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", help="compare with the merge base of this ref, for committed work")
    args = parser.parse_args()
    base = "HEAD"
    if args.base:
        merge = git("merge-base", args.base, "HEAD")
        if merge.returncode:
            sys.exit(f"Unknown base ref: {args.base}")
        base = merge.stdout.strip()

    all_tests = re.findall(r"func (test\w+)", "\n".join(read(UI_FILE)))
    stale = {t for tests in SCREENS.values() for t in tests} | set(SMOKE)
    stale -= set(all_tests)
    if stale:
        sys.exit(f"SCREENS names missing UI tests: {', '.join(sorted(stale))}")

    sources = {
        str(p.relative_to(ROOT)): p.read_text(encoding="utf-8").splitlines()
        for p in sorted((ROOT / APP).rglob("*.swift"))
    }
    index, owners = index_words(sources), {}
    selected, contracts, unit = set(), set(), False

    def select(tests, reason):
        selected.update(tests)
        print(f"  {reason} -> {len(set(tests))} UI", file=sys.stderr)

    for path, sides in sorted(changes(base).items()):
        name = path.rsplit("/", 1)[-1]
        if path in EVERYTHING:
            unit = True
            select(SMOKE, f"{name}: app shell or build settings")
        elif path == UI_FILE:
            select(ui_file_tests(sides, base, all_tests), f"{name}: changed journeys")
        elif path.startswith(APP + "Resources/"):
            unit = True
            select(CORE_SCREENS + ONBOARDING, f"{name}: bundled resource")
        elif path.startswith(APP) and path.endswith(".swift"):
            unit = True
            direct = screen_tests(path)
            if direct is not None:
                select(direct, f"{name}: screen")
                continue
            symbols, resolved = changed_symbols(path, sides, base)
            if not resolved:
                select(SMOKE, f"{name}: change outside any symbol")
                continue
            tests, users = set(), sorted(trace(symbols, path, sources, index, owners))
            for user in users:
                tests.update(all_tests if user in EVERYTHING else screen_tests(user))
            names = ", ".join(sorted({s[0] for s in symbols})) or "comments only"
            # Common names such as `id` lead everywhere, so a trace this wide says nothing about risk.
            if len(tests) > len(all_tests) / 3:
                select(SMOKE, f"{name}: reaches most screens")
                continue
            via = ", ".join(u.rsplit("/", 1)[-1] for u in users) or "no screens"
            select(tests, f"{name} [{names}] used by {via}")
        elif path.startswith("supabase/migrations/"):
            contracts.add("SchemaContractTests")
        elif path.startswith("supabase/functions/"):
            contracts.add("WatchScanTests")
        elif path.startswith("apps/ios/") and not path.endswith(".md"):
            unit = True

    if unit or selected:
        print(UNIT_TARGET)
    else:
        for name in sorted(contracts):
            print(f"{UNIT_TARGET}/{name}")
    for test in all_tests:
        if test in selected:
            print(UI_TARGET + test)
    print(f"Selected {len(selected)} of {len(all_tests)} UI journeys.", file=sys.stderr)


if __name__ == "__main__":
    main()

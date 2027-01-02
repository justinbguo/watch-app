# 0100: Neutral secondary buttons and readable loading

Status: Accepted
Date: 2027-01-01

## Decision

Apply the approved button-color mockup through shared components. Primary actions use deep emerald `#006039` and white labels. Secondary actions use stone `#E8E6DF` / ink `#18261E` in Light and charcoal `#292C2A` / ink `#F4F3E9` in Dark, without an outline. Full-width actions share a 52 pt minimum height, 16 pt continuous corners and 16 pt Inter SemiBold labels. Accessibility text can grow the control. Compact actions remain capsules with 44 pt targets; text links remain unfilled.

`AppTheme.FlatButton` and the existing `HairlineGhost` tokens own these values. Retaining the legacy secondary type names avoids changing callers while updating the app consistently. Custom poster ink overrides preserve the poster's backdrop-aware fill/stroke. White onboarding buttons and specialized rescue/poster CTAs keep their context.

Loading blocks repeat taps without reducing contrast. A spinner appears beside the original or contextual action text, with the idle label retained invisibly for layout. The control exposes its pending label and Loading value to VoiceOver. Purchase, identification and reminder permission supply contextual copy. Completion follows the operation; synchronous collection saving stays immediate. Saved presents `See my collection` as primary and `Scan another` as secondary, separated by 12 pt. Existing actions and analytics remain unchanged.

## Verification

Run `WatchAppTests` plus the core screenshots, scan/save, free-price-paywall dismissal, paid-price purchase, large-text caseback and watch-detail/edit journeys. The existing paid-purchase journey uses a UI-test-only stub delay to verify readable pending copy, disabled interaction, stable button height and completion. Inspect screenshots in both appearances. No dependency, backend or production changes are required for this button revision.

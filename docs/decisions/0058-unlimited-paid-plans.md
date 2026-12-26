# 0058: No watch limit on paid plans

Date: 2026-12-25

## Context

Monthly and Annual held 10 watches. Onboarding lets a collector answer up to 20+, so the largest collections did not fit a plan they could buy.

## Decision

- Monthly and Annual have no watch limit. Free still holds 3. Prices do not change.
- The paywall says "Add every watch you own and see what they’re all worth. Free holds 3."
- Ask for the goal right after Welcome. It picks the first price alert example, the plan, and the paywall title.

This replaces the 10-watch limit in decisions 0008, 0044, and 0054.

## Consequences

- Premium, a tester-only plan, no longer differs from Annual on watch count.
- Update the App Store subscription descriptions if they mention 10 watches.
- Photo storage and price lookups per paid collector have no ceiling. Set a fair-use number once server costs are known.

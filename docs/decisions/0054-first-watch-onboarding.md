# 0054: First-watch onboarding

Date: 2026-12-25

Status: the flow and Apple entitlement are superseded by `0055-interactive-onboarding.md`. The reminder, paywall, and no-cost gain rules still apply.

## Context

The old flow showed a value on screen 9, for a watch the collector did not choose, then saved it as owned. Four of its questions changed nothing. It used a timed "Personalizing" loader, an invented 4.7 rating, and invented reviews. The notification prompt promised value alerts the app never sent.

## Decision

- The collector picks their own watch and sees its value on screen 4, before any question about them.
- Keep a question only when its answer changes a later screen.
- Collectors who own nothing pick a watch they want. It goes to the Wishlist.
- Sign in with Apple leads the welcome screen, with `Continue without an account` below it. App Review guideline 5.1.1 does not allow a forced login for features that work without one.
- Name and an optional age range come after the value.
- Save the watch once, when the plan screen closes.
- Ask for notifications only after a trial starts, and send the reminder the paywall timeline promises.
- The paywall sells the one real paid difference: 10 watches instead of 3.
- A watch with no cost shows no gain. It used to show its full value as gain.
- Closing the paywall keeps an existing paid plan.

The camera stays out of onboarding because identification is still a placeholder. A mock scan that returns a watch the collector does not own is worse than three taps.

## Consequences

- Apple sign-in saves a flag and a name on the device. No server verifies the credential until Supabase Auth ships.
- The App ID needs the Sign in with Apple capability.
- Saved states from the old flow restart at the welcome screen.
- Catalog coverage limits the flow. `onboarding_watch_not_listed` ranks what to add.
- `docs/onboarding.md` holds the full screen spec and copy.

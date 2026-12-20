# WatchApp features

Feature map for onboarding and the four tabs in `apps/ios/WatchApp/App/RootTabView.swift`. Each file covers one journey, from the user's point of view.

| Feature | Tab | File | Covered by a test today |
|---|---|---|---|
| Onboarding (hook to first win) | — | `collection.md` | Yes: hook, questions, sample ID, paywall, Collection |
| Collection (portfolio, add watch) | Collection | `collection.md` | Tab title, first-win landing |
| Wishlist | Wishlist | `wishlist.md` | Tab title only |
| Feed (invite gate) | Feed | `feed.md` | Yes: gate label and tab title |
| Profile | Profile | `profile.md` | Tab title only |

Start every journey from a fresh launch with `-UITestMode`. Tab tests also pass `-UITestSkipOnboarding`. A fresh store starts with zero watches, zero wishlist items, and zero accepted invites.

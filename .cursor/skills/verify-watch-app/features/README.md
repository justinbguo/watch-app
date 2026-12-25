# WatchApp features

Feature map for onboarding and the five tabs in `apps/ios/WatchApp/App/RootTabView.swift`. Wishlist, Feed, and Leaderboard tab roots use `tab-header-*` identifiers. Profile keeps `tab-header-profile` on the avatar row with no `Your Profile` title. Collection has no title header and lands on `portfolio-value` or `collection-empty-add`. Each file covers one journey, from the user's point of view.

| Feature | Tab | File | Covered by a test today |
|---|---|---|---|
| Onboarding (hook to first win) | — | `collection.md` | Yes: hook showcase, goal / brand / years / price-check / buy-location questions, mock scan, social proof, personalizing, Monthly vs Annual paywall, 35%-off rescue, Collection |
| Collection (portfolio chart, sort, view modes, Log Wear, share, detail, Confirm Watch) | Collection | `collection.md` | Yes: empty state, range switching, three-column grid, Log Wear, share pop-up, watch detail, edit, Confirm Watch read-only / manual, Free cap paywall |
| Wishlist (For you discovery, brand tabs, heart to save, detail page, Move to Collection) | Wishlist | `wishlist.md` | Yes: For you grid, heart save, toast, target edit, Undo, detail page, move into Collection, Free cap keeps the item |
| Feed (invite gate, compose, report, block, messages) | Feed | `feed.md` | Yes: three-post preview then locked gate, tester unlock, compose, report, block, quiet empty state when every author is blocked, inbox, send from a post |
| Profile (watches, posts, follows, Settings) | Profile | `profile.md` | Yes: tabs, value, follow lists, Edit Profile, Settings, Delete Account back to onboarding |

Start every journey from a fresh launch with `-UITestMode`. Tab tests also pass `-UITestSkipOnboarding`. A fresh store starts with zero watches, zero wishlist items, and zero accepted invites.

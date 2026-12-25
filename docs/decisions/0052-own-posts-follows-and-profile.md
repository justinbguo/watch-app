# 0052. Edit and delete posts, follows, a profile-first Profile tab, and Settings

Date: 2026-12-25

## Status

Proposed. Extends 0047 and 0048.

## Context

You could not change or remove your own post, and its menu offered `Report Post`. The Profile tab was a list of settings, so it showed none of your watches or posts. Nobody could follow anyone.

## Decision

**Your posts**

- The post menu offers `Edit Post` and `Delete Post` on your own posts, in Feed, on the post page, and on Profile.
- Editing reuses the composer, keeps likes, comments, and the post date, and works while the Feed is locked.
- Deleting asks first. It removes the post, its comments, and its notifications. The photo file goes too, unless a wear or watch still uses it.
- A post made from a wear stays in step with that wear. Editing the post updates the wear's note and photo. Deleting the post keeps the wear.
- A post whose watch has left both lists keeps its name and artwork as `No longer in your lists`.

**Follows**

- `Follow` is one directed edge. Following needs no approval and works while the Feed is locked.
- Blocking ends the follow in both directions. Unblocking does not restore it.
- Sample collectors follow each other. None follows you until you tap `Add a follower` in the tester controls, so a new account shows zero.

**Feed sections**

- The Feed has `For you` (every post) and `Following` (posts by collectors you follow, not your own). Publishing returns you to `For you`.
- The invite gate applies before the filter, so `Following` never shows a post the locked Feed hides.
- An empty `Following` links to the Leaderboard tab.

**Profile tab**

- It leads with identity, collection total, stat tiles, and `Edit Profile`, then `Collection`, `Wishlist`, and `Posts`.
- Collection value and prices show only on your own tab. `CollectorProfileView` gains Wishlist but still shows no price, target price, note, or value.
- A watch on another profile opens `CollectorWatchView` with the same limits. Its heart saves the watch to your own Wishlist.

**Stat tiles**

- Every profile shows five neutral tiles: U.S. rank and posts, then followers and following, beside a tall `Today` tile. Rank switches to the Leaderboard tab. A hidden or empty collection shows `–` and `not ranked`.
- The tall tile shows the watch logged today. It resets at midnight, and it is public.
- With no wear today, your own tile says `Log a wrist check` and opens Log Wear, or Add Watch if you own none. On other profiles it says `No wrist check today`, because you cannot log for someone else.
- Tinted tiles were tried and dropped. Only today's watch has a color backdrop.

- Your own `Today` tile shows today's wrist shot when the wear has one.

**No sample-data labels**

- The app no longer says `Sample data`, `Sample value`, or `Sample ranking`. The `Demo` pill stays, because it explains why watches you never added are there.
- Prices and the U.S. rank are still placeholders. A licensed price source and synced accounts must land before release.

**Settings**

- A `gearshape` icon at the top right opens `SettingsView`. It holds the plan, account, sign-in, preferences, Delete Account, and tester controls.
- Currency is a plain row, because USD is the only choice.

**Edit trays and buttons**

- Edit Watch, Edit Profile, and Move to Collection share one bottom tray, `EditTray`. It replaces a floating card and two full cards that each laid out the same fields differently.
- Condition is now a choice of Unworn, Excellent, Good, or Fair. A saved value outside that list keeps its own chip.
- Primary buttons are flat `#006039` capsules. The Soft Enamel gradient, rim, and glow are gone, and secondary buttons are capsules to match.

**Profile picture**

- You pick it from the photo library. The app crops it to a 512 px square JPEG, which also drops location metadata.
- `Profile.avatar_url` holds the local file name. Uploading to the `avatars` bucket waits for the backend.

**Collection total and notifications**

- The collection total sits at the top right beside the name on every profile. It is public by default, and `Show collection value` in Edit Profile hides it from others. You still see your own, with a lock.
- Older stores hold a `false` that no one chose, so they switch to public once.
- `profiles.show_collection_value` still defaults to false in SQL, and its policy exposes each watch's valuation. Settle both before sync ships.
- In Notifications, the name and picture open that collector's profile. The rest of the row opens the post.
- Leaderboard is a tab (`globe`) between Feed and Profile. `LeaderboardView` shows your rank in the U.S., then collectors by public collection value, each with their handle and watch count. A hidden total does not rank. The ranking covers the seeded collectors and you. A real U.S. rank needs synced accounts and a country on the profile. Tapping a row opens that collector's profile.

## Consequences

- Follows live in the local JSON store. `0001_initial_schema.sql` has no table for them. Shared follows need a migration with RLS.
- The Upgrade pill is now one tap deeper. Watch paywall views from `settings_upgrade`.
- `For you` is not ranked yet. It shows every post, newest first.

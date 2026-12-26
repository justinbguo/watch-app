# Onboarding spec

Goal: the collector sees what the app does, learns what a watch of theirs is worth, and reaches the paywall believing the app could make or save them money. `OnboardingCopy` holds the exact copy. Reasons are in `docs/decisions/0056-brand-figures-gift-and-tour.md`.

## Flow

| # | Screen | Message | Interaction |
|---|---|---|---|
| 1 | Welcome | "Every watch you own, in one place" | Drag to tilt the watch, tap for the next, then Sign in with Apple |
| 2 | Brand | "What’s your favorite brand?" | One tap |
| 3 | Brand figures | "Rolex is up 6.4% in a year", 1 year, 5 years, average price | Swipe through the brand's watches |
| 4 | Scan | "Scan a watch", with up to five from that brand | Swipe to pick one, then scan with rising ticks |
| 5 | Scan result | Labeled watch and price, then value, trend, usual range, and facts | Plays on its own; tap to skip ahead |
| 6 | Years | "How long have you been collecting?" | One tap |
| 7 | Size | "How big is your collection?" | Slide across a 20-slot walnut box |
| 8 | Size insight | "You’re in the top X% of collectors" | Tap any tier bar to compare, then continue |
| 9 | Worth | "There’s money sitting in your watch box" | Tap watches to add them up |
| 9 | Alerts | "Buy low. Sell high. Catch the deals." | Switch between buy, sell, and deal examples |
| 10 | Frequency | "How often do you check watch prices?" | One tap |
| 11 | Tracked prices | "How many prices do you usually track?" | Turn a bezel, one tick per price |
| 12 | Community | "Meet people who get it" | Swipe a carousel and like sample posts |
| 13 | Ratings | "What collectors say" | Stars fill one at a time, then three reviews land |
| 14 | Username | "Claim your username" | Suggested from the name |
| 15 | Birthday | "When’s your birthday?" | Spin the date wheels; ages 13 and up |
| 16 | Birth year | A watch from that year and one fact, such as "Patek Philippe Nautilus" for 1976 | The year rolls back, then the watch lands |
| 17 | Goal | "What matters most right now?" | One tap of seven; sets the paywall title and next step |
| 18 | Personalizing | "Personalizing your TimeBox" | A bezel lights up as the answers land |
| 19 | Paywall | Title follows the goal | Trial, or `X` to the gift |
| 20 | Tour | Add a watch, search in the camera, Feed, Profile | `Next`, or `X` to leave |

- Every question needs an answer. The size question starts at one watch.
- Onboarding saves no watch. The brand's best-known watch is artwork only.
- When Apple shares a name, screen 14 asks only for the username.
- A relaunch resumes on the last step that can still be answered. Steps from older versions restart at Welcome.
- `docs/birth-year-facts.md` holds the source for every birth year. Years before 1966 share one fact. A year with no fact skips screen 16. Analytics get the birth year, never the full birthday.
- Reduce Motion stops the tilt, slides, and drawn lines.

## Money framing

Say what the collector could do with a price: sell at the right time, buy below market, or insure for the right amount. Never promise a gain. Every price is labeled a sample until a licensed source ships. The market figure is BCG, "Luxury Preowned Watches, Your Time Has Come", March 2023.

## Paywall

- Placement: right after personalizing. The feature gate and Settings reuse it.
- Benefit: "Hold 10 watches instead of 3, and know what all of them are worth."
- Timeline with real dates: today, the reminder on day 5, and the charge on day 7.
- Annual is preselected at $9.99/mo with "Billed $119.88/year". Monthly is $19.99/mo. `PricingCatalog` owns the amounts.
- The `X` shows at once. The paywall drops away and a gift lands, once per session. Opening it shows 35% off the first year. Its `X` keeps Free. There is no countdown, because the offer has no deadline.

Notification permission is asked only after a trial starts. `TrialReminder` sends one notification two days before the charge.

## Events

| Event | When | Properties |
|---|---|---|
| `onboarding_step` | Each step appears | `step` |
| `onboarding_step_completed` | Each step is answered | `step`, `choice` |
| `account_sign_in` | The Apple button succeeds | `provider`, `signed_in` |
| `first_value_seen` | Scan result, once | `catalog_id`, `intent`, `seconds` |
| `paywall_viewed` | Paywall appears | `placement` |
| `rescue_paywall_viewed`, `rescue_offer_declined` | Rescue offer | `placement` |
| `trial_started` | Trial starts | plan, offer |
| `notification_prompt`, `trial_reminder_scheduled` | Reminder ask and result | `action` |
| `onboarding_completed` | Collection opens, once | `path`: `owner`, `first_time` |
| `tour_started`, `tour_finished` | First-run tour | `completed`, `last_stop` |
| `setup_step_opened`, `setup_dismissed` | Next-step card | `step` |

## Before release

1. Build price alerts, or remove screen 9.
2. Replace sample prices and `BrandInsight` with a licensed source.
3. Replace the local Apple button with real Sign in with Apple. App Review guideline 5.1.1 can reject a sign-in or a birthday question that the app does not need, so decide whether both stay required.
4. Check usernames on a server.
5. Set `AppRatings.published` from real App Store ratings and reviews. Release builds skip screen 13 until then.

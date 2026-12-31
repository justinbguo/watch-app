# Onboarding spec

Goal: the collector sees what the app does, learns what a watch of theirs is worth, and reaches the paywall believing the app could make or save them money. `OnboardingCopy` holds the exact copy. Reasons are in `docs/decisions/0056-brand-figures-gift-and-tour.md`.

## Flow

| # | Screen | Message | Interaction |
|---|---|---|---|
| 1 | Welcome | "Every watch you own, in one place" | Drag to tilt the watch, tap for the next, then Sign in with Apple |
| 2 | Goal | "What do you want help with?" | One tap of seven; sets the plan, paywall title, and next step |
| 3 | Brand | "What’s your favorite brand?" | One tap |
| 4 | Brand figures | "Rolex is up 6.4% in a year", 1 year, 5 years, average price | Swipe through the brand's watches |
| 5 | Scan | "Scan a watch to see its price", with up to five from that brand | Swipe to pick one, then scan with rising ticks |
| 6 | Scan result | One green page: a large labeled watch, then its name, price, and usual range | Labels land on their own; Continue works at once |
| 7 | Years | "How long have you been collecting?" | One tap; a dial fills up the scale |
| 8 | Size | "How many watches do you own?" | Slide across a 20-slot walnut box |
| 9 | Size insight | "5 or more watches puts you in the top 5.4% of watch collectors" | None. 100 plain circles light up |
| 10 | Worth | "You could be sitting on thousands" | Tap watches to add them up |
| 11 | Frequency | "How often do you check watch prices?" | One tap |
| 12 | Tracked prices | "How many watch prices do you track?" | Turn a bezel, one tick per price |
| 13 | Price time | "You spend 104 hours a year checking prices", for 12 prices | None. The dial winds over the lookup count |
| 14 | Alerts | "We send you price alerts", "So you know when to buy, sell, and get deals." | Switch between buy, sell, and deal examples. The goal picks the first example. A tall chart fills the page |
| 15 | Community | "Connect with other serious collectors" | Swipe a carousel and like sample posts |
| 16 | Ratings | "What collectors say about TimeBox" | Stars fill one at a time, then three reviews land |
| 17 | Username | "Claim your username" | Suggested from the name |
| 18 | Birthday | "When’s your birthday?" | Spin the date wheels; ages 13 and up |
| 19 | Birth year | "You and this watch are the same age" | The year rolls back, then the watch lands |
| 20 | Goal plan | Title follows the goal, such as "See your gain before you sell" | Three first steps land one by one |
| 21 | Personalizing | "Setting up your TimeBox" | A bezel lights up as the answers land |
| 22 | Paywall | Title follows the goal | Trial, or `X` to the gift |
| 23 | Tour | Add a watch, search in the camera, Feed, Profile | `Next`, or `X` to leave |

- Every question needs an answer. The size question starts at one watch.
- Onboarding saves no watch. The brand's best-known watch is artwork only.
- When Apple shares a name, screen 17 asks only for the username.
- A relaunch resumes on the last step that can still be answered. Steps from older versions restart at Welcome.
- `docs/birth-year-facts.md` holds the source for every birth year. Years before 1966 share one fact. A year with no fact skips screen 19. Analytics get the birth year, never the full birthday.
- Reduce Motion stops the tilt, slides, and drawn lines.

## Layout

The headline and subtitle sit at the top left of the green stage, under the progress bar. The visual fills the middle and the button sits at the bottom. Two pages keep a bottom sheet: Welcome holds its headline, subtitle, and Apple button there, and the paywall holds details. Every page is on the green stage. Onboarding is dark in both appearance modes, and its main buttons are white with black text. The gift keeps its gold button.

## Answer slides

These follow an answer and take no input beyond Continue.

- Size insight: Asmarq, "Wristwatch Survey (2025 Edition)", https://asmarq.co.jp/data/survey_watch_2025. A web survey of 1,000 people in Japan, ages 10 to 59, October 2025, smartwatches included. 631 own a watch. Survey values cover 2 to 6 watches and 10. The survey groups 6 to 9, and 10 or more, so 7 to 9 and 11 to 20 are estimates from a power curve through the 6 and 10 points. About 6 people own 10 or more, so the estimates above 10 are weak. The slide says "watch collectors" and shows no source, by product choice; the data covers watch owners.
- One watch shows where a second one lands, top 43.1%, because everyone owns at least one.
- Price time: prices × 2 a week × 52 weeks × 5 minutes. The slide prints these assumptions. The same rate applies whatever the frequency answer was. Zero prices skips it.
- Goal plan: the first three steps from `SetupChecklist`, the same ones Collection shows.
- Years has no slide of its own. No sourced figure was found for it.

## Money framing

Say what the collector could do with a price: sell at the right time, buy below market, or insure for the right amount. Never promise a gain. Every price is labeled a sample until a licensed source ships. The market figure is BCG, "Luxury Preowned Watches, Your Time Has Come", March 2023.

## Paywall

- Placement: right after personalizing. The feature gate and Settings reuse it.
- Benefit: "See live prices for every watch you own. Unlimited watches are included." Paid plans have no watch limit.
- Timeline with real dates: today, the reminder on day 5, and the charge on day 7.
- Annual is preselected at $4.16/mo with "Billed $49.99/year". Monthly is $9.99/mo. Lifetime is $149.99 once. `PricingCatalog` owns the amounts.
- The `X` shows at once. The paywall drops away and a gift lands, once per session. Opening it shows 50% off the first year. Its `X` keeps Free. There is no countdown, because the offer has no deadline.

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

1. Build price alerts, or remove screen 14. It says "We send you price alerts".
2. Replace sample prices and `BrandInsight` with a licensed source.
3. Replace the local Apple button with real Sign in with Apple. App Review guideline 5.1.1 can reject a sign-in or a birthday question that the app does not need, so decide whether both stay required.
4. Check usernames on a server.
5. Set `AppRatings.published` from real App Store ratings and reviews. Release builds skip screen 16 until then.
6. Decide whether screen 9 should say "watch owners" and cite its survey, because its numbers don't come from collectors.

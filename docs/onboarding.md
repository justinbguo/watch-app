# Onboarding spec

Goal: the collector sees what the app does, learns what a watch of theirs is worth, and reaches the paywall believing the app could make or save them money. `OnboardingCopy` holds the exact copy. Reasons are in `docs/decisions/0055-interactive-onboarding.md`.

## Flow

| # | Screen | Message | Interaction |
|---|---|---|---|
| 1 | Welcome | "Every watch you own, in one place" | Drag to tilt the watch, tap for the next |
| 2 | Scan | "Scan a watch" | Swipe to a sample, then scan with rising ticks |
| 3 | Scan result | Value, one-year chart, details, about | Drag the chart |
| 4 | Years | "How long have you been collecting?" | One tap |
| 5 | Size | "How big is your collection?" | Slide across a 20-slot watch box |
| 6 | Maker | "Who made your favorite?" | One tap |
| 7 | Watch | "Which Rolex is it?" | One tap |
| 8 | Value | "$10,850", "Up $136 in a year" | Drag the chart, save the watch |
| 9 | Worth | "You could be sitting on more value than you think" | Tap watches to add them up |
| 10 | Alerts | "Buy low. Sell high. Catch the deals." | Switch between buy, sell, and deal examples |
| 11 | Frequency | "How often do you check watch prices?" | One tap |
| 12 | Tracked prices | "How many prices would you track?" | Turn a bezel, one tick per price |
| 13 | Community | "Meet people who get it" | Swipe and like sample posts |
| 14 | Username | "Claim your username" | Suggested from the name |
| 15 | Age | "How old are you?" | One tap, or `Prefer not to say` |
| 16 | Goal | "What matters most right now?" | One tap; sets the paywall title and next step |
| 17 | Personalizing | "Personalizing your TimeBox" | Ring with ticks; saves the watch |
| 18 | Paywall | Title follows the goal | Trial, or `X` to the rescue offer |

- `I don’t own a watch yet` on size or maker switches to a wanted watch. It is saved to the Wishlist. For a buyer, a falling price reads "$620 cheaper than a year ago".
- When Apple shares a name, screen 14 asks only for the username.
- A relaunch resumes on the last step that can still be answered. Steps from older versions restart at Welcome.
- Reduce Motion stops the tilt, slides, and drawn lines.

## Money framing

Say what the collector could do with a price: sell at the right time, buy below market, or insure for the right amount. Never promise a gain. Every price is labeled a sample until a licensed source ships. The market figure is BCG, "Luxury Preowned Watches, Your Time Has Come", March 2023.

## Paywall

- Placement: right after personalizing. The feature gate and Settings reuse it.
- Benefits: "Hold 10 watches instead of 3", "Know what all of them are worth before you sell or trade".
- Timeline with real dates: today, the reminder on day 5, and the charge on day 7.
- Annual is preselected at $9.99/mo with "Billed $119.88/year". Monthly is $19.99/mo. `PricingCatalog` owns the amounts.
- The `X` shows at once and opens the 35% rescue offer once per session. `Continue free` is a full-size button.

Notification permission is asked only after a trial starts. `TrialReminder` sends one notification two days before the charge.

## Events

| Event | When | Properties |
|---|---|---|
| `onboarding_step` | Each step appears | `step` |
| `onboarding_step_completed` | Each step is answered | `step`, `choice` |
| `account_sign_in` | The Apple button succeeds | `provider`, `signed_in` |
| `onboarding_watch_not_listed` | `Mine isn’t listed` | `brand` |
| `first_value_seen` | Value screen, once | `catalog_id`, `intent`, `seconds` |
| `paywall_viewed` | Paywall appears | `placement` |
| `rescue_paywall_viewed`, `rescue_offer_declined` | Rescue offer | `placement` |
| `trial_started` | Trial starts | plan, offer |
| `notification_prompt`, `trial_reminder_scheduled` | Reminder ask and result | `action` |
| `onboarding_completed` | Collection opens, once | `path`: `first_watch`, `first_wish`, `demo` |
| `setup_step_opened`, `setup_dismissed` | Next-step card | `step` |

## Before release

1. Build price alerts, or remove screen 10.
2. Replace sample prices with a licensed source.
3. Replace the local Apple button with real Sign in with Apple.
4. Check usernames on a server.

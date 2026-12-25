# Onboarding spec

First useful result: the collector sees an estimated value and a one-year chart for a watch they own or want.

## A. Archetype

Hybrid of value-first and a short quiz. A price is the reason people open TimeBox, so it comes before any question about the collector. A long quiz would delay it and collect answers the app cannot use.

- First value: screen 4, after 3 taps.
- Paywall: screen 10 for an owned watch, screen 8 for a wanted one. One fewer when Apple shares a name.
- Apple sign-in leads the first screen. The app also works without an account. Notifications are asked for only after a trial starts.

## B. Flow

| # | Screen | Job |
|---|---|---|
| 1 | Welcome | Show a value, offer Apple sign-in |
| 2 | Maker | Start with an easy tap |
| 3 | Watch | Find the exact reference |
| 4 | Value | Deliver the first useful result |
| 5 | Price paid (owned only) | Turn value into gain |
| 6 | Goal (owned only) | Choose the next step |
| 7 | Name (unless Apple shared it) | Put a name on the profile |
| 8 | Age | Learn who collects |
| 9 | Plan | Show progress, announce the paywall |
| 10 | Paywall | Offer more watch slots |
| 11 | Trial reminder (trial only) | Ask to send one notification |
| 12 | Collection | Show the watch and next step |

## C. Screens

Every step uses the same skeleton: back and progress, a 28 pt left-aligned title, content, and a pinned footer. Steps slide 48 pt in the direction of travel on `snappy`. Reduce Motion turns the slide off.

**1. Welcome.** "What’s your watch worth?" / "Pick it and see its value in seconds." Apple's own `Sign in with Apple` button, then `Continue without an account`; link `Look around with sample watches`. A watch and its price sit on the green stage and roll to the next watch every 2.4 s. The price rolling over is the memorable touch. It stays still under Reduce Motion. It shows the product's output, so no feature list is needed.

**2. Maker.** "Who made your watch?" 14 maker tiles; one tap selects, holds 140 ms, and advances. Link `I don’t own a watch yet` switches to "Whose watch do you want?". Only makers with a catalog watch appear, so no tile dead-ends.

**3. Watch.** "Which Rolex is it?" Rows show model, reference, and size. Link `Mine isn’t listed` leads to "We don’t have yours yet. You can add it by hand later. For now, pick one you want." The miss is logged to rank catalog gaps.

**4. Value.** Watch name, value counting up in 0.65 s, "Sample estimate, not a live price.", and a scrubbable one-year chart. Success haptic. CTA `Add to my Collection` or `Save to my Wishlist`. Watches with no render show the maker logo.

**5. Price paid.** "What did you pay for it?" / "Only you see this. It shows your gain or loss." Number pad. The line below updates while typing: "Up $2,350 since you bought it". CTA `Save price`; link `I’ll add it later`.

**6. Goal.** "What matters most right now?" / "Your answer sets your next step." `Track what my collection is worth`, `Know if a price is fair`, `Find the next grail`, `Keep box and papers organized`. The answer picks the second checklist item and the paywall title.

**7. Name.** "What should we call you?" / "It shows on your profile. You can change it later." CTA `Save name`; link `Skip`. Skipped when Apple shares a name, because App Review rejects apps that ask again.

**8. Age.** "How old are you?" / "It helps us learn who collects. It never shows on your profile." Six ranges, one tap; link `Prefer not to say`. No birth date is stored. The answer changes no screen yet.

**9. Plan.** "Alex, your collection is started" or "Alex, your first pick is saved", without the name when it was skipped, the watch with value and gain, then "Your first week" with four steps, one or two already done. "Paid plans are next. Free holds 3 watches." CTA `See plans`. The watch is saved once, when this screen closes.

## D. Paywall

- Placement: after the plan. The feature gate and Settings reuse it.
- Title by goal: "Know what every watch is worth", "Know the value of every watch you buy", "Make room for the next grail", "Keep papers for every watch you own". Without a goal: "Room for the whole collection".
- Benefits: "Hold 10 watches instead of 3", "One total value and gain for all of them". Paid plans add nothing else today.
- Timeline with real dates: Today, "All 10 slots open. You pay nothing."; day 5, "We remind you, if you allow notifications."; day 7, "$119.88/year starts unless you cancel." The amount follows the selected plan.
- Plans: Annual preselected at $9.99/mo with "Billed $119.88/year" in primary text; Monthly at $19.99/mo.
- CTA `Start 7-day free trial`. Price, renewal, Restore, Terms, and Privacy stay on screen.
- Close: the `X` shows at once. It opens the 35% rescue offer once per session, which states the trial, the first-year price, and the renewal price. `Continue free` is a full-size button.
- Closing the paywall never drops a plan the collector already has.

## E. Permissions

| Permission | When | Copy |
|---|---|---|
| Notifications | After a trial starts | "Get a reminder before you’re billed" / "One notification on Dec 30. Your trial ends Jan 1." `Remind me`, `Not now` |
| Notifications, denied | After a denial | "Notifications are off" / "Turn them on in Settings to get the reminder. Your trial ends Jan 1 either way." `Open Settings` |
| Apple account | Welcome | Apple's sheet. On failure: "Apple sign-in didn’t work. Try again, or continue without an account." |
| Camera | First camera use in Add Watch | System prompt, unchanged |

`TrialReminder` schedules the notification two days before the charge. It is cancelled when the trial ends early, and rescheduled if the collector turns notifications on in Settings. Free collectors are never asked.

## F. Day 2

Collection opens on the collector's own watch, not sample data. A card shows one next step and progress, such as "Add a second watch, 2 of 4 done". It disappears when finished or dismissed. A collector who wants a watch gets "Set your target price". `Log Wear` is the daily reason to return.

## G. Events

| Event | When | Properties |
|---|---|---|
| `onboarding_step` | Each step appears | `step` |
| `onboarding_step_completed` | Each step is answered | `step`, `choice` (never the price) |
| `account_sign_in` | Apple sign-in succeeds | `provider`, `signed_in` |
| `onboarding_watch_not_listed` | `Mine isn’t listed` | `brand` |
| `first_value_seen` | Value screen, once | `catalog_id`, `intent`, `seconds` |
| `paywall_viewed` | Paywall appears | `placement` |
| `rescue_paywall_viewed`, `rescue_offer_declined` | Rescue offer | `placement` |
| `trial_started` | Trial starts | plan, offer |
| `notification_prompt`, `trial_reminder_scheduled` | Reminder ask and result | `action` |
| `onboarding_completed` | Collection opens, once | `path`: `first_watch`, `first_wish`, `demo` |
| `setup_step_opened`, `setup_dismissed` | Next-step card | `step` |

`purchase` waits for StoreKit and Superwall. Judge the flow by paid conversion and day-7 retention per install, not by completion.

## H. Self-critique

| Item | Score | Failures left |
|---|---|---|
| Time to first value | 4 | The 4.5 s splash runs before the first screen |
| No forced signup or cold permissions | 4 | Apple sign-in comes before value, but can be skipped |
| Every screen changes something | 4 | Age is only used for analytics |
| Welcome shows the outcome | 5 | None |
| Paywall after value, clear terms | 4 | The rescue offer adds one screen between `X` and Free |
| No dark patterns or fake personalization | 4 | Values are sample data, labeled as such |
| Visual quality | 4 | Most catalog watches have no render and fall back to a logo |
| Copy about the collector's outcome | 4 | Paid value is only "more slots" |
| Motion | 5 | None found; Reduce Motion is handled in code, not screenshotted |
| Reason to return tomorrow | 3 | Sample prices do not move, so only logging wear changes daily |
| Would Flighty or Cal AI ship it | 3 | Not until prices are live and the camera identifies real watches |

Fixed during review: an invented "typical range", a paywall that hid its `X` at large text sizes, a price that moved when a plan was selected, and mismatched paywall margins.

## I. First A/B tests

1. **Camera first.** Once identification is real, open the camera from the welcome screen instead of the maker grid. Hypothesis: a photo feels like the product and lifts trial starts. Metric: trial starts per install; guardrail: `first_value_seen` rate.
2. **Paywall after the second watch.** Hypothesis: a collector with two saved watches understands the 3-watch limit. Metric: paid conversion per install at day 14; guardrail: day-7 retention.
3. **No rescue offer.** Hypothesis: the offer teaches people to close the paywall and cuts revenue more than it adds. Metric: revenue per install at day 30.

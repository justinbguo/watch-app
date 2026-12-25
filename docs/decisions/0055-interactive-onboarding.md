# 0055: Interactive onboarding

Date: 2026-12-25

## Context

0054 cut onboarding to the shortest path to a price. It sold one thing, price tracking, and learned little about the collector. The product also covers the collection and other collectors, and the pitch should say how the app can help a collector make money.

## Decision

- Show the product first: scan a sample watch, then see its value, one-year chart, and details.
- Alternate pitch screens with questions, and make each one something to touch: fill a watch box, turn a bezel, tap watches to add up a total, swipe posts.
- Frame value as money: "You could be sitting on more value than you think", "Buy low. Sell high." Copy says what could happen. It never promises a profit.
- Use a cited market figure as social proof. TimeBox has no reviews or user counts to quote.
- Ask for a username with the name.
- Go from the personalizing screen straight to the paywall. The ring paces real work, saving the first watch, over about 5 seconds.
- Remove the price-paid step and the plan screen. The next-step card on Collection asks for the price paid.
- Remove the Sign in with Apple entitlement. Personal teams cannot sign it. The button marks the collector signed in on the device without contacting Apple.

## Consequences

- Before release: build price alerts or remove their screen, replace sample prices, and restore real Apple sign-in.
- The flow is longer than 0054. Watch `onboarding_step` drop-off by screen.
- Years, size, price-check frequency, tracked prices, and age are stored but change no screen yet.
- Usernames are checked only against the sample collectors until accounts have a server.

# 0041. Watch Detail splits the watch and its value chart

Date: 2026-12-24

## Status

Superseded in layout by 0045. Supersedes the Watch Detail caption in 0030 and the Watch Detail button placement in 0034.

## Context

Watch Detail stacked a 248 pt watch over a static sparkline. The chart gave no price or date. Details repeated the gain and return shown under the price. Edit and Remove sat below the Details rows, off the first screen.

## Decision

- Put the watch and the chart side by side in one 200 pt row, below the name, price, and gain and above Details.
- Reuse `PortfolioChartView` so scrubbing and haptics match Collection. Price and date show above the chart while a finger is down.
- Keep the readout slot laid out when hidden so the chart does not jump.
- Remove the `Estimated market value` caption and the `Gain / loss` and `Return` rows.
- Move edit and delete to bare `pencil` and `trash` icons at the top right. Delete keeps its confirmation alert.

## Consequences

- Watch Detail no longer states on screen that the price is an estimate.
- `SparklineView` remains only in the onboarding aha screen.

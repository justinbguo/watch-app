# 0045. Watch Detail puts the watch on a stage

Date: 2026-12-24

## Status

Accepted. Supersedes the split row in 0041. Header icons and removed captions from 0041 stay.

## Context

The split row gave the watch and the chart half the width each. The Details table took the most space, often with `Unknown` values. The maker logo did not appear.

## Decision

- Set the watch on a fixed deep green stage, the same in Light and Dark.
- Place a sheet below the 280 pt watch and scroll both together. The sheet never covers the watch. Keep the header pinned so its light icons never sit on the sheet.
- Show the maker logo beside the name. Show nothing for makers without a bundled logo.
- Give the chart the full width and the Collection timeframes. Gain stays measured from cost, not from the selected timeframe.
- In every `PortfolioChartView`, scrub on a horizontal drag or a 0.15 s hold. Vertical drags scroll the page. The old gesture claimed every touch.

## Consequences

- Watch Detail is the only pushed screen with a dark stage in Light mode.
- Detail rows start lower on the screen.

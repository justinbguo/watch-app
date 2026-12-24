# 0044. Content-height share poster and mockup script

Date: 2026-12-24

## Status

Accepted. Replaces the fixed 9:16 height in `0036-share-collection-story-poster.md` and the 6-watch cap in `0032-editorial-ui-and-share-poster-editor.md`.

## Context

The fixed 9:16 card left a large gap below the watches in small collections. With four to six watches, the two hero rows overlapped and crowded the header.

## Decision

- The poster height follows its content. The gap between the watches and the list is 20 pt.
- Four to six watches use 112 pt artwork, a 12 pt row gap, and a centered short row.
- The cap is 12 watches. Seven or eight use 104 pt artwork four across; nine to twelve use 84 pt artwork in three balanced rows.
- From seven watches up, the list has two columns. It shows model, brand, and price, and drops the reference to fit.
- `share-mockups.sh` exports the shipping poster for 1-15 watches. `--open N` launches the app with N watches through `-UITestCollectionCount`.

## Consequences

Exported images no longer have a 9:16 ratio, so a Story shows background around the card. Monthly and Annual hold 10 watches, so only the unlimited plan can fill 12.

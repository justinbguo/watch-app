# 0098: Failed scans leave evidence

Status: proposed January 1, 2027. Changes 0080 and adds to 0095. Production needs separate approval.

## Context

Two staging scans ended with no model on January 1. One had no brand and a `name_confidence` of 0.00. Three different causes log that same score: no watch, no readable name, or no score from the AI. The photo of an `unknown` scan was never stored, and the image search's page titles were never saved, so nobody could tell whether the reader, the search or the photo was at fault.

A second read that found only a brand was also thrown away, because a name counted only when a page held the model.

## Decision

- **A failed scan says why.** The `ai_call` event gets `failure`: `no_watch`, `brand_unreadable` or `model_unknown`. `score_missing` is separate, because it can happen on any scan.
- **The image search is saved.** When a search answers, `watch_scan_evidence` gets a `match` row with the page titles, the lookup result, and the match before and after.
- **A brand alone can count.** When the first read had no brand, the second read's brand is kept if the dial text or a page with the same photo shows it. Similar pages do not count. The unproven model, variant and references are dropped. The lookup result is `brand_only`.
- **A project can keep failed photos.** `SCAN_KEEP_FAILED_PHOTOS=true` keeps the photo of a `brand_unreadable` or `model_unknown` scan, even after its picture is drawn. It is off by default. A photo with no watch is never kept. The existing sweep deletes kept photos after a day.

## Consequences

- Leave the setting off in production until the privacy policy covers it.
- The one-day limit holds only if the daily sweep is scheduled. Without it, photos wait for a later scan to sweep them.
- `no_watch` is the reader's opinion. If it misses a real watch, that photo is still lost.
- The dial text comes from the same AI read as the brand, so a misread dial can still give a wrong brand.

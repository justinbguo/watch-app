# 0102: Wait for the scan image before progressing

Status: Accepted
Date: 2027-01-01

## Decision

Keep the identification result visible while artwork is being created, but disable the primary action and label it `Creating image…`. Enable Find the price or Continue to ownership only after the exact bundled cutout is available, or generation and image download/decoding have succeeded. Enforce the same guard in the result continuation handler so an action cannot open paid pricing, its paywall or confirmation early. Unlisted photo scans follow the same rule.

`ScanPictureState` models generating, ready and failed. `ScanProgressStore` owns transient failures alongside resolved pictures; no database or Codable schema changes are required. `AppState.requestPicture` handles initially ready URLs as well as pending generation, publishes readiness only after `WatchPictureStore` has loaded the image, and retains the in-flight request through the download to prevent duplicate work. Reset/deletion cancellation must not publish stale readiness or clear a newer request.

The bounded polling window still applies. A timeout, unavailable generation or failed download shows a plain explanation and Try image again. Retrying repeats the existing artwork request/loading path and logs `scan_picture_retried`; Close and correction tools remain usable. `watch_picture_resolved` includes failure reason generation/timeout/download. No success is inferred from an image URL alone, and failure never permits progression with a placeholder.

Artwork remains independent of paid pricing. Catalog/manual entry and onboarding samples keep their existing behavior. Previously saved watches with pending artwork still resume in the background. No backend deployment, pricing change or new vendor is involved.

## Verification

Unit tests cover a pending download, failed-download retry and generation polling timeout followed by recovery, alongside legacy saved-picture persistence and schema contracts. UI tests cover indefinite generation, delayed success before the free price paywall, generation failure and retry, ordinary scan/save and unlisted results. Inspect Light and Dark captures of the pending, ready and error states. Add the new journeys to the scan test-selection map.

# 0085: Saves write scan feedback, and uploads shrink to 1024 px

Status: proposed December 31, 2026. Prepares TB-45. Not deployed.

## Decision

- On Add Watch save, the app calls `record_scan_feedback` with the scan id, the confirmed brand, model, and reference, whether the collector corrected the scan, and client timings.
- `watch_scan_feedback` is owner-readable. Writes go through the RPC, which checks the scan belongs to the caller.
- `watch_scan_accuracy_weekly` is a service-role view: saves, corrections, and the share that stayed uncorrected.
- Scan uploads use `PhotoCheckLimits.longestSide = 1024` and JPEG quality `0.78`. The scan-lab flags from 0081 can still benchmark other sizes. Eval photos live on a Mac, so this default is the planned size until that bench runs.

## Consequences

- A save without a scan writes no feedback.
- Weekly accuracy is a correction rate, not a price-relevant error. The lab metric in 0081 still owns that.

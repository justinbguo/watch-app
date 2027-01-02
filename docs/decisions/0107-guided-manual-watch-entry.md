# 0107 — Guided manual watch entry

## Decision

Replace the blank all-in-one manual confirmation with two focused steps. `ManualWatchEntryView` asks for brand and model/watch name; optional reference and a personal photo help the collector describe their watch. Existing cached catalog data provides brand and watch suggestions. Selecting one fills editable identity fields only. Custom watches need no catalog match or network access.

Continue opens the existing ownership confirmation with an Edit watch details action. Purchase price, condition, box, papers, story and an optionally disclosed personal valuation remain optional. Returning to identity retains those values. Both pages have pinned actions, progress copy, Gallery surfaces and accessible fields. Conditions stack for accessibility text. Closing a populated draft asks whether to keep editing or discard. Camera, search and failed-scan manual entry share this path.

## Integrity

`ManualWatchEntry` trims required names, filters suggestions against all entered identity fields, and invalidates an explicit selection when identity changes. Suggestions never copy sample estimates or fabricated history. Manual saves remain manual identifications. An explicitly selected matching reference can provide exact artwork; a personal photo takes priority. Unknown/edited watches use their own photo or the existing neutral placeholder, never a stale selected cutout.

Personal pictures use PhotosPicker, are limited to 20 MB before preparation, and use the existing on-device photo preparation with the complete image preserved. There is no photo identification, AI artwork request or paid-price request. Decode/preparation errors keep the previous picture. A photo persistence failure keeps the draft open.

USD amounts are optional, nonnegative, bounded to the database's numeric(12,2), and preserve cents. Invalid amounts disable saving with recovery copy. Blank values remain unknown; zero remains an explicit zero. A collector-entered valuation is stored as entered, without owner-condition or box/papers multipliers. The existing service boundary, Free watch cap, local-first save and analytics remain in force. No schema changes, dependencies or vendors.

## Events

`manual_watch_started`, `manual_watch_brand_selected`, `manual_watch_suggestion_selected`, `manual_watch_photo_added`, `manual_watch_photo_removed`, `manual_watch_details_opened`, `manual_watch_discarded`, and `manual_watch_saved` cover the flow. Names, notes and money inputs are not added to these event properties. Existing source-selection and watch-added events remain.

## Verification

Run `WatchAppTests`, the four manual-entry journeys in `MANUAL` in affected-tests.py, matched scan/catalog confirmation and camera-denied manual entry. Inspect Light/Dark, long-name and accessibility XXXL screenshots, including the optional-photo and saved screens. The Debug UI fixture bypasses only the system photo selector; preparation, preview, removal and persistence use the real implementation. Real library/iCloud selection remains a device check.

After a manual save, `Add another by hand` opens a clean manual draft directly, retaining the watch already saved. Photo scans keep `Scan another`. The photo/amount manual journey also verifies this repeat-add path.

## Verified result

WatchAppTests (including schema contracts) and all manual journeys passed on iPhone 16e. Light/Dark, accessibility XXXL, exact cents, photo handling and repeat-add screenshots were reviewed. Matched catalog confirmation, camera-denied entry, unlisted scans and scans without estimates passed their focused regressions. The screenshot critique found and corrected keyboard visibility, long-name compression, and background bleed-through; the opaque shared studio background was also inspected in the running build. The system photo selector/iCloud path remains a physical-device check.

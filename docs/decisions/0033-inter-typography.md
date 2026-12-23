# 0033. Inter typography with JetBrains Mono metrics

Date: 2026-12-23

## Status

Accepted

## Context

TimeBox language previously used system Helvetica, with Regular and Bold cuts only. Medium and semibold tokens therefore collapsed onto `Helvetica-Bold`. Collectors picked a modern social sans pairing: Inter for prose and JetBrains Mono for numbers.

## Decision

- Bundle official Inter 4.1 static TTFs in `apps/ios/WatchApp/Resources/Fonts/`: `Inter-Regular.ttf`, `Inter-Medium.ttf`, `Inter-SemiBold.ttf`, and `Inter-Bold.ttf`. PostScript names match those filenames.
- Register the Inter files in `UIAppFonts` beside the existing JetBrains Mono cuts, and copy them into the WatchApp target resources.
- Route headings, titles, labels, captions, buttons, and Feed text through `AppTheme.Typography.inter(size:weight:relativeTo:)`. Keep JetBrains Mono for prices, references, dates/ratings, and numeric metrics.
- Keep watch listing card titles unbolded `Inter-Regular` at 13–14 pt, single-line with tail truncation, and keep mono prices at 13–14 pt `JetBrainsMono-Medium`.
- Keep Social Feed captions regular and airy, with generous line spacing and softened secondary weights. Header titles stay crisp with the existing negative tracking on Inter Bold / SemiBold.
- This decision supersedes the Helvetica type choices in `0003-adaptive-app-theme.md` and `0007-pass-2a-design-foundation.md`.

## Consequences

- `WatchAppTests` grows from 164 to 167 with Inter PostScript-name, bundle, license, and `UIAppFonts` coverage in `TypographyTrackingTests`.
- `DESIGN.md`, agent rules, and living docs now treat Inter + JetBrains Mono as the single type source of truth.
- SF Symbols stay on the system symbol face. They are not Inter text.

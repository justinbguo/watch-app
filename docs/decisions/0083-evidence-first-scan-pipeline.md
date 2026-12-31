# 0083: Scan matching is an evidence-first pipeline

Status: proposed December 31, 2026. Adds to 0072. Not deployed.

## Decision

- `ExtractEvidence` turns one vision read into dial text, caseback-like lines, and modified / aftermarket / homage flags when the text supports them.
- `ScoreCandidates` is pure code around `matchModel`, so listing titles can reuse it later.
- `ValueGate` keeps `sure` when sibling values sit within 10%. When they differ, the match stays API-compatible and `needs_caseback` is true.
- The four API states stay `sure`, `choose`, `unlisted`, and `unknown`.

## Consequences

- iOS can ignore the new optional fields until a later screen uses them.
- A caseback photo is a hint, not a new match kind.

# 0043: Scoped UI verification

## Status

Accepted

## Context

A one-screen change ran all 23 UI journeys. That was slow and mostly checked screens the change could not reach.

## Decision

`run-ui-tests.sh` runs `WatchAppTests` plus the UI journeys that `affected-tests.py` selects from the diff.

- Screen files map to journeys in `SCREENS`.
- Shared files are traced from the changed symbol, through its users, to mapped screens.
- The app shell, build settings, and untraceable changes select every journey.
- `--base <ref>` covers committed work, `--list` previews, and `--all` runs everything.

## Consequences

- New screens and journeys must be added to `SCREENS`. The script fails if `SCREENS` names a missing test.
- Tracing matches names in text, not compiled references. Common names select too much. Behavior that passes through stored data with no shared symbol can be missed.
- Run `--all` before a release to cover that gap.

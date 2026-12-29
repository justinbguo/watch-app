# 0069: Test what a change can break

Date: December 28, 2026

## Context

One edit to a shared file selected all 46 UI journeys, about 30 seconds each. The picker follows a changed name to every screen that uses it, and names such as `id` and `price` lead everywhere. Many unit tests repeated a constant from the source, so they failed only when someone changed that constant on purpose.

## Decision

- A screen change runs that screen's journeys.
- A shared change that reaches more than a third of the journeys runs `SMOKE`: the ten core screens, one scan and save, and one edit. App-shell and build changes do the same.
- A migration runs `SchemaContractTests`. An Edge Function runs `WatchScanTests`.
- `--all` runs every journey, before a release.
- A test must fail when the app breaks. Do not add a test that restates a constant, searches source text for copy, or repeats another test.

## Consequences

- A shared change can break a screen that `SMOKE` does not open. That shows up at the next change to that screen or at the release run.
- A branch that changes many screens still runs many journeys.

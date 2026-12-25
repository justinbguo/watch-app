# 0051. Run pull request unit tests on Mac Catalyst

Date: 2026-12-24

## Status

Proposed.

## Context

In three sampled `ios-ci` runs, 99-291 s of a 268-414 s job passed in silence between the end of the build and the app launch. That gap is the simulator boot. The 217 tests took 13-62 s.

`WatchAppTests` needs UIKit, SwiftUI, and the asset catalog. It does not need an iPhone.

## Decision

- Pull requests run `WatchAppTests` on Mac Catalyst, on `macos-26` with its default Xcode 26.
- Pushes to `main` keep the simulator run, on `macos-15` with Xcode 16.4.
- `SUPPORTS_MACCATALYST` is on for Debug only. The Release build stays iOS only.

## Consequences

- An iOS-only compile error, or code inside `#if targetEnvironment(simulator)`, is not checked until the merge to `main`.
- Debug code must compile for Catalyst. An API that Catalyst lacks fails the pull request check.
- UI journeys still run on the simulator through `run-ui-tests.sh`.

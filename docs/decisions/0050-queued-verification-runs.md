# 0050. Queue local verification and rerun only what failed

Date: 2026-12-24

## Status

Accepted. Extends the scoped verification from 0043.

## Context

Agents in separate worktrees ran `xcodebuild` at the same time on the same simulator. That caused a locked build database, runs cut off when another run shut down the simulator, and polling loops. The helper could not rerun one test, so agents wrote raw `xcodebuild` commands that repeated the unit tests and, in one session, deleted DerivedData.

The 217 unit tests take 4 seconds. A run takes 21-24 seconds when it boots the simulator and 8-10 seconds when the simulator is already booted.

## Decision

- `run-ui-tests.sh` and `share-mockups.sh` hold `/tmp/watch-app-verify.lock` while they build and test. Other runs wait.
- `--only` runs named journeys or test targets.
- `--keep` leaves the simulator booted for the next run. It is off by default, because a booted simulator holds memory and about 245 processes.

## Consequences

- Two verifications take turns, so the second one waits.
- A raw `xcodebuild` or an Xcode run does not take the lock.

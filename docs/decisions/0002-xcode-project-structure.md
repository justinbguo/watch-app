# 0002. Generate the Xcode project from project.yml

Date: 2026-12-19

## Status

Accepted

## Context

Phase 1 added many Swift files. Each addition required a hand edit of `apps/ios/WatchApp.xcodeproj/project.pbxproj`. That XML file is a merge-conflict hotspot for parallel agents: two branches that add unrelated files still collide on file references, build phases, and UUIDs.

The project also had no unit-test target in the original scaffold scheme, then gained `WatchAppTests` by another manual pbxproj edit. Agents cannot reliably keep that file in sync.

## Decision

Use **XcodeGen**. `apps/ios/project.yml` is the single source of truth for `apps/ios/WatchApp.xcodeproj`.

- Source folders `WatchApp`, `WatchAppTests`, and `WatchAppUITests` are auto-discovered. Adding a `.swift` file does not require a pbxproj edit.
- Bundle IDs stay `app.watchcollection.WatchApp`, `app.watchcollection.WatchAppTests`, and `app.watchcollection.WatchAppUITests`.
- Deployment target stays iOS 17.0.
- Asset catalogs and `WatchApp/Resources/Info.plist` stay wired as they are today.
- The shared `WatchApp` scheme keeps both `WatchAppTests` and `WatchAppUITests` test actions.
- Regenerate with `apps/ios/scripts/generate-project.sh` after changing `project.yml` or after adding files if Xcode has not picked them up.
- Commit both `project.yml` and the generated `.xcodeproj` so Xcode opens out of the box. Agents never hand-edit `project.pbxproj`.

`xcodegen` ran on the build VM (`xcodegen` 2.49.0), so the local Swift Package fallback (`apps/ios/Packages/WatchAppCore`) was not used.

## Consequences

- Parallel work lands as new files under the target folders plus a regenerated project, which merges cleanly.
- `project.yml` changes still need a regenerate-and-commit step. CI runs tests against the committed project.
- A future split of models and services into a Swift package remains possible, but it is no longer required to avoid pbxproj conflicts.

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

### Local Debug backend configuration — 2027-01-01

Debug builds optionally include the gitignored `apps/ios/Secrets.xcconfig` through `Configuration/Debug.xcconfig`. The checked-in example documents the server URL and public anon key. Info.plist expands those build settings, so the connection survives opening the app outside Xcode. Release explicitly clears both settings and does not include the local file. XCTest and `-UITestMode` ignore the bundled connection to keep verification offline. Profile → Settings → Tester controls shows the selected server on normal Debug launches.

StoreKit uses Swift framework autolinking; the generator no longer restores the explicit dependency removed from the local Xcode project.

Verification: the built Debug Info.plist resolves to `timebox-staging` with a nonempty public app key; the generated Release configuration has no local config include and clears both settings. `WatchAppTests` ran 344 tests with two skips and no failures. The scan/save journey (light and dark) and detail/edit journey passed. The core-screen journey failed because XCTest could not tap `wishlist-tab-Saved`; that broader UI check remains unresolved. Evidence: `/tmp/watch-app-verify/20270101-130917`.

- Parallel work lands as new files under the target folders plus a regenerated project, which merges cleanly.
- `project.yml` changes still need a regenerate-and-commit step. CI runs tests against the committed project.
- A future split of models and services into a Swift package remains possible, but it is no longer required to avoid pbxproj conflicts.

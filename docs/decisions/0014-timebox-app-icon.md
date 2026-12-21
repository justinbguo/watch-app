# 0014. TimeBox app icon

Date: 2026-12-21

## Status

Accepted

## Context

The home-screen icon slot `AppIcon.appiconset` shipped as an empty universal iOS `1024x1024` entry. Collectors saw the default blank icon under the TimeBox display name. The product now has a finalized mark: a white 30° isometric `TB` cube on Rolex green `#006039`, with a cupped watch on the top face.

The first shipped cube used full-depth top and `B` faces. The locked-in refinement is Soft Tuck: the top plane is shortened to 91% depth, the `B` face is tucked to 95% depth, and the cupped watch is recentered on the shortened top. Three subtle straight-line cuts sit on the right edge of the `B` face so the letter reads as a beveled isometric form at home-screen size.

In-app surfaces do not render a TimeBox logo. Onboarding uses the watch showcase, paywall uses `PaywallWatchHero`, and Profile uses collector identity. Those screens stay as they are.

## Decision

- Ship the opaque `1024×1024` RGB PNG `timebox-appicon-1024.png` in `apps/ios/WatchApp/Resources/Assets.xcassets/AppIcon.appiconset`. The file has no alpha channel so App Store Connect validation stays clean.
- Keep the universal iOS 1024 slot in `Contents.json`. Dark and tinted slots stay unset until dedicated appearance artwork exists.
- Keep the vector master at `docs/brand/timebox-appicon.svg` (`viewBox="0 0 1024 1024"`).
- Use Soft Tuck geometry on both masters: top plane at 91% depth, `B` face at 95% depth, watch recentered on the shortened top.
- Align the shortened top plane dead-flush with the `B` face's top-right bevel.
- Cut three subtle straight-line notches into the right edge of the `B` face: a top-right chamfer, a middle waist V-notch, and a bottom-right chamfer.
- `project.yml` continues to set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. The asset catalog is a folder reference, so the generated Xcode project does not list the PNG by name.

## Consequences

- The home screen and App Store listing use the Soft Tuck TimeBox mark.
- Living docs (`DESIGN.md`, `AGENTS.md`, `CLAUDE.md`, `docs/brief.md`, `README.md`) record the icon, the PNG path, and the SVG master.
- Future dark or tinted icons need their own artwork before those `Contents.json` slots are added.

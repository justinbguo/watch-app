# 0023. Harmonized SwiftUI design-craft skill

Date: 2026-12-22

## Status

Accepted

## Context

Agents polishing TimeBox SwiftUI needed one native craft skill. Three public references informed the pass: Impeccable (`pbakaus/impeccable`, Apache-2.0), Emil Design Engineering (`emilkowalski/skills`, MIT), and Make Interfaces Feel Better (`jakubkrehel/make-interfaces-feel-better`, MIT). Those sources mix useful native craft with web, CSS, hover, and HIG defaults that TimeBox already locked differently in `DESIGN.md`.

## Decision

- Add `.cursor/skills/swiftui-design-craft/SKILL.md` as a single additive craft skill. `DESIGN.md` and `.cursor/rules/watchapp-design-and-engineering.mdc` always win.
- Adapt principles; do not vendor the third-party repos or copy web/CSS/hover boilerplate. Record attribution in `.cursor/skills/swiftui-design-craft/NOTICE.md`.
- Keep TimeBox winners where the sources disagree:
  - In-app modals stay on `CustomPopupOverlay`. Keep `ShareLink`, `PhotosPicker`, alerts, and confirmation dialogs only where iOS requires the system surface.
  - Chrome stays on `FloatingIconTabBar`, tight headers, no Collection or Profile title, and no collapsing portfolio header.
  - Type and color stay Helvetica, JetBrains Mono for numbers and refs, and `AppTheme` adaptive tokens.
  - Resting cards stay borderless. Inputs stay white-with-shadow `watchInputField()`. Transparent watch PNGs stay unoutlined.
  - Motion stays on shipped `AppTheme.Motion` springs. Press scale is `0.97`. Scale-in starts at `0.95`–`0.97`. Stagger is `30`–`80` ms and only for rare first-run or success moments.
  - Equal-height Collection watch cards, the onboarding brand grid, and the Collection portfolio hero stay. Generic feature-card grids stay out.
  - Emoji never stand in as UI icons. Tap-to-react emoji in Messaging remains user content.
  - Expressive motion stays inside TimeBox's delight budget. High-frequency tabs stay immediate.

## Consequences

- UI work reads `DESIGN.md` first, then this skill for additive craft, then runs the existing `DESIGN.md` pre-merge critique.
- Living docs point at the skill as subordinate to `DESIGN.md`.
- Decision 0011 remains the record that `DESIGN.md` is the visual source of truth.

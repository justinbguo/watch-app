# 0011. DESIGN.md as the visual source of truth

Date: 2026-12-20

## Status

Accepted

## Context

Pass 1–3 visual rules lived in `.cursor/rules/watchapp-design-and-engineering.mdc` and were restated across `AGENTS.md`, `CLAUDE.md`, and `docs/brief.md`. Agents also needed a persistent iOS design system, tactile motion guidance, and a pre-merge critique pass. Four public references informed the craft: animation restraint and springs, optical alignment and press feel, structured UI critique, and the DESIGN.md format. Watch App's existing tokens and Pass 1–3 invariants stay authoritative wherever a reference disagrees.

## Decision

- Add repo-root `DESIGN.md` in the DESIGN.md format, tailored to SwiftUI. It is the single canonical source for visual identity, exact tokens, UI invariants, tactile motion and haptics, and the pre-merge UI critique.
- `AppTheme` and `Assets.xcassets` remain the runtime implementation. Token edits update `DESIGN.md` and `AppTheme` together.
- `.cursor/rules/watchapp-design-and-engineering.mdc` keeps engineering, testing, verification, and documentation rules, and points at `DESIGN.md` for visual, motion, and critique rules.
- Adopted craft, translated to SwiftUI: frequency-gated motion, interruptible springs, press-in feedback, optical alignment, concentric radii, restrained haptics, and a native critique checklist covering hierarchy, rhythm, contrast, copy, states, and slop.
- Skipped web-only material: CSS, Tailwind, hover, `prefers-reduced-motion` media queries as written, shadow-as-border recipes, photo outlines on transparent watches, SF Pro as the required UI face, large titles on tab roots, and a system `UITabBar`.

## Consequences

- UI PRs read `DESIGN.md` before changing a screen and run its critique against simulator screenshots.
- Living docs point at `DESIGN.md` instead of restating the visual invariant list.
- Decision records 0003 and 0007–0010 remain the historical record of how the current tokens and chrome landed.

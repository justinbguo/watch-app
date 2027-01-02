# 0112 — Establish the integrated branch foundation

Date: 2027-01-02

## Context

Several agents edited `ai-scan-2` directly while older worktrees retained overlapping implementations. Git ancestry alone cannot distinguish missing features from changes already integrated by hand. Reapplying those branches would restore superseded screens and could discard the paid-pricing gate, paired-photo flow, or newer manual entry.

## Decision

Use the current `ai-scan-2` checkout as the authorized integration baseline. Preserve its Gallery design, camera-first paired capture, server catalog, follow-up questions, guided manual entry, separate paid price search, model stories, and price-access paywall recovery. Retain Exa/Grailzee experiments as local tools; do not connect them to runtime pricing.

Integrate the isolated agent-workflow work from decision 0111 by reviewing its changes against this checkout. Shared documentation and the HTTP harness require a semantic merge; never copy older versions over current behavior. `AGENTS.md` owns agent rules, `CLAUDE.md` imports it, `docs/brief.md` owns product behavior, and `DESIGN.md` owns visuals. Decision records describe history; they are not instructions to restore old screens.

Close the remaining resource-lock gap in the diagnostic performance scripts: all three hold the simulator lock; live drive/idle measurements hold the backend lock first. Regression checks use temporary locks and a fake simulator command to prove they queue until the resource is released.

Record each sibling worktree's disposition in the foundation audit. Preserve uncommitted worktrees and parked catalog-import research. No worktree removal, production operation, remote deployment, or phone-data reset is part of consolidation.

Future work that depends on this foundation starts from its committed revision, records that base in its task brief, and uses a separate worktree. One integration owner reconciles shared files and reruns the combined checks. Do not start dependent work from `origin/main` while the foundation is absent there.

## Verification

See [the foundation audit](../audits/2027-01-02-branch-foundation.md) for the worktree inventory, resolved conflicts, current checks, and remaining limitations. The combined branch must pass iOS unit/schema tests, its affected UI journeys, backend type/unit checks, scan-lab tests, a local migration reset, SQL access-policy tests, and the local HTTP suite.

# Task: reconcile the integrated branch

- Goal: reconcile agent work and leave a verified foundation on the user-selected `ai-scan-2` branch.
- Base: `407cb22a081cea41a13099360940b82e0d9cf2a7` plus the existing pending feature work explicitly included by the consolidation request.
- Owner / integration owner: this reconciliation task. Other implementation agents are completed or isolated; the workflow task owns its separate worktree only.
- Owned paths: integration of the existing pending app/backend/lab changes; semantic merge of workflow tooling, shared docs and verification scripts; foundation audit and decision 0112.
- Dependencies: workflow decision 0111, Gallery/scan/manual decisions 0095–0110. No dependency on the parked Timepiecepedia importer or old source-tray UI.
- Done when: combined iOS/backend checks pass, conflicting instructions are reconciled, a reviewed foundation checkpoint exists, and future dependent work has an explicit committed base.
- Verification: affected iOS journeys with unit/schema tests; backend and lab type/unit tests; local migration reset, seed replay, SQL and HTTP checks; workflow regression tests; generated-project reproducibility and diff hygiene.
- Handoff: see [the foundation audit](../audits/2027-01-02-branch-foundation.md). Existing dirty worktrees remain intact. No production changes, remote deployment, phone install, branch deletion, or dependency addition.

# 0111. Shared agent workflow and coordinated local backend checks

Date: 2027-01-02

## Status

Accepted. Extends decisions 0002, 0043, and 0050.

## Context

The worktree rules lived only in Cursor configuration. Claude imported `AGENTS.md` and then repeated substantial product history. Mandatory edits to six documentation locations created overlapping ownership even for independent features. The PR template referenced by the workflow was missing. iOS checks queued across worktrees, but local Supabase commands shared a container and ports without equivalent coordination.

## Decision

- Make `AGENTS.md` the shared workflow entry point, `CLAUDE.md` a single import, and Cursor's workflow file a pointer. Current product/design details belong in focused canonical docs; earlier passes remain in decision records and git history.
- Require one branch/worktree and a file-ownership brief per parallel implementation task. Dependent tasks name a committed base. An integration owner coordinates shared files and retests combined changes; a human merges draft PRs.
- Replace the six-file documentation update rule with updating every affected canonical source. This change updates the prior six locations to establish that policy consistently.
- Add Make/Bash entry points over the existing component tools, without new packages or vendors. Setup preserves local configuration. Check scopes are explicit.
- Use Python's standard-library `fcntl.flock` for a per-user local backend lock on macOS and Linux. Hold it across reset, seed replay, SQL checks and HTTP checks. Direct verification scripts reuse an inherited descriptor. The kernel retains the lock while any holder is alive; cancellation is forwarded to the child command group.
- Add regression checks using fake commands and an isolated test lock, and run them on macOS and Linux in CI. Keep real backend integration in Supabase CI.
- Document staging and a human-run TestFlight procedure. Do not introduce automated uploads or production changes.

## Consequences

Source isolation does not imply resource isolation. Raw CLI commands, old worktrees, and live app sessions require coordination. Local database checks reset local data; the owner must agree before starting them. Long-lived local function serving blocks other locked operations until stopped. No new workflow alters the current app or backend deployment.

Pending changes in other checkouts must be integrated deliberately; they are not imported into a fresh worktree. Large historical agent-guide edits may conflict with this consolidation. Preserve their implementation guidance in the appropriate canonical documents when resolving those conflicts.

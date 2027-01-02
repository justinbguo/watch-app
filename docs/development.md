# Developing TimeBox with agents

`AGENTS.md` contains the shared rules. `CLAUDE.md` imports it; Cursor's workflow rule points to it. Keep one current description per subject instead of appending each implementation pass to all three.

## Start a task

Inspect `git status --short --branch` and `git worktree list` before doing anything that writes. Existing worktrees may be active; their presence does not mean they are disposable.

```bash
git fetch origin
git worktree add ../watch-app-example -b feat/example origin/main
cd ../watch-app-example
git rev-parse HEAD
```

Use a writable worktree location. Do not reuse a branch or directory owned by another task. A new worktree contains committed files only. If a task depends on unfinished changes, first have their owner establish a reviewed commit, then record that exact base and dependent PR. Do not silently copy a dirty checkout or commit its changes on someone else's behalf. A user-requested existing branch is an exception to the default.

For parallel implementation, create a short `docs/tasks/<task>.md` from [the template](tasks/TEMPLATE.md). Agree on goal, acceptance criteria, owners, file boundaries, dependency commits, and integration order before starting writers. One agent may own several files; two simultaneous agents must not own the same file. Read-only reviewers can share a checkout. Sub-agents are used only when requested or required by the applicable task instructions.

Shared code and docs need a named owner. In particular, coordinate `AppState.swift`, `Primitives.swift`, `project.yml`, generated project files, migration numbers, and decision numbers. Have one integration owner regenerate the combined Xcode project after source changes. That owner also reruns the affected checks against the integrated commit; green individual branches do not prove the combined result.

## Prepare a fresh worktree

Existing tools: Git, Bash, Make, Python 3; Xcode and XcodeGen for iOS; Deno, Supabase CLI and Docker for the backend; Node and npm for admin. Use the versions in CI when reproducing a CI failure. Setup reports missing tools instead of installing new tools or vendors.

| Task | Setup | Daily check |
|---|---|---|
| iOS logic/models | `make setup` | `make check` |
| iOS screens | `make setup SCOPE=ios` | `make check SCOPE=ui BASE=origin/main` |
| Edge Functions / scan lab | `make setup SCOPE=backend` | `make check SCOPE=backend` |
| SQL / HTTP integration | Backend setup, then `make backend-start` | `make check SCOPE=db` |
| Admin | `make setup SCOPE=admin` | `make check SCOPE=admin` |
| Workflow scripts | Python 3 and Bash | `make check SCOPE=workflow` |

`make help` lists entry points. `make check` defaults to iOS unit/schema tests. It does not silently run every component. UI checks include committed and pending changes relative to `BASE`, defaulting to `origin/main`; use a task's dependency base when appropriate. UI selections already include unit tests, so no separate unit run is necessary. Keep using the existing harness's `--only`, `--list`, and `--keep` for focused reruns.

Setup only installs the admin's already-declared npm dependencies, generates the iOS project, or checks backend tools, according to scope. It preserves existing `.env` and `.env.local` files. It never copies another worktree's credentials. Local iOS fixtures build without keys. Configure live access using the instructions for the checked-out revision in `apps/ios/README.md` and decision 0002; only public URL/anon settings belong in the client.

## Shared local resources

Worktrees isolate source files, not the simulator, Docker containers, ports, or cloud projects. iOS harnesses already queue with their shared verification lock (decision 0050). Performance scripts also acquire the simulator lock. The live `perf-drive.sh` and `perf-idle.sh` acquire the backend lock first, then the simulator lock, for the whole sample. Keep this order for operations that need both resources. Raw Xcode runs do not participate; coordinate them with the active test owner.

Local Supabase uses one `watch-app` project and fixed ports. Use `make backend-start`, `make backend-stop`, `make backend-reset`, and `make backend-serve`. These acquire a per-user machine-wide lock at `/tmp/timebox-local-backend-<uid>.lock`. A long-running serve command holds the lock until it exits: stop it before running integration checks.

`make check SCOPE=db` requires a running local stack and **deletes its local data**, applies this worktree's migrations, replays the seed to check idempotence, and runs SQL and live HTTP tests under one lock. Coordinate the reset with the current backend owner first. The database and HTTP test scripts also lock when invoked directly, and reuse an inherited lock inside the full suite. Use `python3 scripts/with-backend-lock.py <command> ...` for another local operation that needs the same resource. No wrapper targets staging or production.

The kernel releases the lock when holders exit; do not delete its file to unblock a wait. Raw Supabase commands and old worktrees without these wrappers bypass the lock. Stop or coordinate those before using the new workflow. Live browser/app sessions against local Supabase also need coordination around resets. A lock cannot protect external clients from a deliberate reset.

Workflow regression tests use temporary fake tools and a separate test lock. They verify concurrency, nested calls, cancellation, failure propagation, dispatch, and environment preservation without resetting a real database. Supabase CI separately exercises the real reset, seed, SQL and HTTP suite.

## Handoff and cleanup

Stage only the task's paths, inspect the staged diff, then make a Conventional Commit. Push the task branch and open a draft PR with the `AI` label and the repository template. Include the tested commit, commands/results, screenshots for UI, known limitations, and dependency PRs. Update the task brief with the handoff. Keep the PR draft for human review and merge.

After a human merges it, confirm the worktree is clean and no process/agent still uses it before `git worktree remove <path>`. Never force removal or delete a branch just because it appears old. An active registry can be reconstructed from `git worktree list`, each task brief, and its PR; do not make every agent edit a shared status file.

The [release runbook](releasing.md) covers staging and human-run TestFlight delivery.

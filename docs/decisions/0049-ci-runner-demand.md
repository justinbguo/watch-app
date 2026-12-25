# 0049. Run iOS CI only on app pull requests

Date: 2026-12-24

## Status

Accepted.

## Context

GitHub could not supply enough macOS arm64 runners. Of 144 `ios-ci` jobs, 52 ended with no steps run, some because a newer push replaced them. 25 runs failed after about 15 minutes. The three we read all say "The job was not acquired by Runner of type hosted".

Pushes to `main` used 148 of 398 runner minutes. They never found a test failure: all 7 failures inside a job were on pull requests.

## Decision

- Run on pull requests that change `apps/ios`, `supabase/migrations`, or the workflow. Markdown changes do not count.
- Do not run on pushes to `main`. The pull request run already tests the merge with `main`.
- Allow manual runs with `workflow_dispatch`.

## Consequences

- Two pull requests that pass alone but break together are not caught until the next pull request runs. Run the workflow on `main` by hand after merging overlapping pull requests.
- If `WatchAppTests` becomes a required check, replace the path filter with a job that always reports. A skipped workflow leaves a required check pending.

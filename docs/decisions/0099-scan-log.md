# 0099: A log of every scan step

Status: proposed January 1, 2027. Adds to 0098. Production needs separate approval.

## Context

A scan passes through up to three functions, two AI reads, an image search and a price search. `ai_calls` and `events` carry no scan id, and only the final answer was saved. A failed scan could not be explained afterwards.

## Decision

- **`scan_log` has one row per step:** the scan id, request id, function, step, `ok` / `skipped` / `failed`, time taken, and what the step saw or decided.
- **It covers the whole scan:** the request and the phone's text, quota, each AI read, the match, why the image search ran or not, its page titles, the result, the picture and the price. Early exits and crashes are logged too.
- **The scan id is set before the first read,** so a scan that fails before it is saved still has one.
- **Steps are saved once, after the response.** A scan does not wait for its log. If the save fails, the steps go to the function log.
- **Only the server can read it.** `supabase/scripts/scan-log.sh 5 <project ref>` prints the latest scans.

## Consequences

- The log holds dial text, answers to questions and page titles. It never holds the photo. Rows are deleted with the account.
- Rows older than 30 days are deleted by the same sweep as scan photos, so the limit is only as prompt as that sweep.
- A function that is killed mid-scan loses its steps.
- Requests refused before sign-in, and price polls that are still waiting, are not logged.
- The privacy policy must cover the log before production.

# 0095: Questions that narrow the model, and evidence for a reference

Status: accepted for staging, December 31, 2026. Production needs separate approval. Adds to 0072, 0078 and 0080.

## Context

One photo often leaves two or three models possible, and the app could only offer a list. A wrong version can also move the price by more than 10%, yet the app never said that the caseback number would settle it. Only the last answer was kept, so nothing showed how a reference became known.

## Decision

- **The AI writes a question for the watch in hand.** It sees the same photo and every earlier answer. A scan asks at most 3 questions with 2 to 4 options each. `Not sure` and `Skip questions` are always there.
- **Questions appear only in doubt.** An unlisted name the reader doubts, or a family name such as Seamaster, asks before the result. A choice between models keeps its list and adds `Help me decide`.
- **An answer never weakens the match.** A failed or slow follow-up (15 seconds) keeps the best answer so far.
- **A follow-up costs no scan.** It takes a `look` slot in the daily spend cap, at most 6 per scan within 24 hours. The app sends the photo again, and the server checks its hash, so no photo is stored for this.
- **The result page asks for the caseback number when it matters:** priced versions differ by more than 10%, or too few are priced and the AI's guesses name different versions. Color alone does not count. Continue always works.
- **A reference has a status, not a percentage.** Typed or picked is `user_confirmed`. Read from a photo is `supported`. No reference is `unknown`. `Documented` waits for papers or service records. A version the app guessed stays hidden.
- **Evidence is append-only.** `watch_scan_evidence` keeps each question, answer, match and reference. A correction adds a row.

## Consequences

- A doubtful scan takes one more AI read before its result, and each answer takes another.
- `supported` rests on text the phone read and the app reported. The server does not see that photo.
- Staging has few priced versions, so there the disagreeing guesses will trigger most caseback requests.
- We do not know yet how often a question settles the model. `scan_follow_up` and `scan_questions_skipped` will show it.

# 0100: Look for clues before guessing a model

Status: proposed January 1, 2027. Adds to 0080, 0095, 0098 and 0099. Production needs separate approval.

## Context

The log of three failed scans (Power, Castleton, Fossil) showed the same pattern. The image search returned only titles such as "Analog watch", and the second read that followed changed nothing. The AI then asked questions it could not use. It asked whether the caseback had a code and never asked which one. It asked for water resistance after reading "100 METERS". None of the three brands had a model on our list.

## Decision

- **The back comes first.** With no model, or an unlisted name the reader doubts, the first question is ours: "What's on the back of the watch?" A photo or typed text answers it. It is asked at once, with no AI call, because the scan has just read the same photo.
- **People can write their own answer** to any question, up to 120 characters. The prompt marks it as untrusted data.
- **The reader returns all visible text,** including the strap and caseback, in `other_visible_text`.
- **The words are searched on the web.** `text_search.ts` sends the brand, the telling words, typed answers and the look. It keeps only pages that the search really opened. It runs only when there are such words, and only after the question about the back, so a clear scan is as fast as before. It gets 15 seconds: in the first staging run 9 was too few for two of three searches.
- **Search results are weak evidence.** They show which models exist. An unlisted name that comes with them is dropped when the reader's confidence is under 0.5.
- **No second read without a lead.** When no page title says more than the brand and words such as "analog watch", the read is skipped and logged as `no_leads`.
- **No question the photo answers.** A question is dropped when an option with a number is already printed on the watch.
- **The log holds the AI's reasons:** `evidence` for its name and what is `missing`.
- **One function decides whether a failed photo stays.** `identify-watch` stores `watch_scans.keeps_failed_photo`, and `watch-artwork` reads it. Before, each read the setting by itself, and one photo was deleted that should have stayed.

## Consequences

- The app sends `can_type`. An older build never gets the question about the back, because it could not answer it.
- The photo of the back is read and never stored. The app sends it again with each later answer.
- A follow-up can now run a search and two reads, so the app waits 30 seconds instead of 15. Each search and extra read takes a `look` slot in the daily spend cap.
- A model number on the back names a watch only when the web has a page about it.
- Typed answers and text from the back are in the log. The privacy policy must cover them before production.

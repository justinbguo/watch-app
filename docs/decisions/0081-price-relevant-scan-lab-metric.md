# 0081: Scan lab scores price-relevant identity error

Status: proposed December 31, 2026. Adds to the scan-lab tools. Not a product change.

## Context

`score.ts` and `final.ts` measure brand and sure-right. A wrong Submariner version can still be "right" as a model while the price moves more than 10%. The lab also could not benchmark Gemini or a smaller upload without editing code.

## Decision

- A pick is a **price-relevant error** when its reference value differs from the true reference by more than 10%.
- `bench.ts score --prices <file>` prints that share. The price file is a map of reference to USD.
- `bench.ts read --reader`, `--max-side`, and `--quality` benchmark another reader and a smaller JPEG. Upload re-encoding uses macOS `sips` or ImageMagick `magick`.
- Eval photos stay in gitignored `data/`. Unit tests use `tools/scan-lab/fixtures/price-error.json`.

## Local commands

See `tools/scan-lab/README.md`.

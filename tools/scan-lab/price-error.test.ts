import { parseLabFlags, uploadNote } from "./flags.ts";
import { priceErrorSummary, scorePriceError, valuesDifferByMoreThan } from "./price-error.ts";
import fixture from "./fixtures/price-error.json" with { type: "json" };
import type { Match, Traits } from "../../supabase/functions/_shared/scan/types.ts";

function eq(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`expected ${expected}, got ${actual}`);
}

Deno.test("a pick more than 10% off the true reference is a price-relevant error", () => {
  eq(valuesDifferByMoreThan(1000, 1100), false);
  eq(valuesDifferByMoreThan(1000, 1101), true);
  const scores = fixture.cases.map((row) =>
    scorePriceError({
      file: row.file,
      truthReference: row.truthReference,
      match: row.match as Match,
      traits: row.traits as Traits,
    }, fixture.prices)
  );
  eq(scores[0]?.off, false);
  eq(scores[1]?.off, true); // 12800 / 10850 ≈ 1.18
  eq(scores[2]?.off, true);
  eq(scores[3]?.scored, false);
  eq(priceErrorSummary(scores), "price-relevant error 2/3 (67%), skipped 1 with no price");
});

Deno.test("lab flags keep positional args and record upload size in the save note", () => {
  const flags = parseLabFlags(["read", "labels", "gpt-6.2-sol", "--reader", "google/gemini-4-hydrogen", "--max-side", "1024", "--quality", "0.78", "--prices", "fixtures/price-error.json"]);
  eq(flags.rest.join(" "), "read labels gpt-6.2-sol");
  eq(flags.reader, "google/gemini-4-hydrogen");
  eq(flags.maxSide, 1024);
  eq(flags.quality, 0.78);
  eq(uploadNote(flags), "1024px-q78");
  eq(uploadNote(flags, "rated"), "rated-1024px-q78");
});

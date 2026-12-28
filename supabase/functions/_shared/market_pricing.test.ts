import { assertEquals } from "@std/assert";
import {
  buildDailyCurve,
  EMA_ALPHA,
  flagCompQuality,
  isRefreshDue,
  parseGroundedComps,
  PriceComp,
  selectCompWindow,
  trimmedMedian,
  trimmedPrices,
} from "./market_pricing.ts";

function day(offset: number, price: number, flags: Partial<PriceComp> = {}): PriceComp {
  const observedAt = new Date("2026-12-20T00:00:00Z");
  observedAt.setUTCDate(observedAt.getUTCDate() - offset);
  return { priceUsd: price, observedAt, ...flags };
}

Deno.test("trimmed median drops IQR outliers and ignores flagged comps", () => {
  const prices = [100, 102, 101, 99, 100, 98, 400];
  assertEquals(trimmedPrices(prices).includes(400), false);
  assertEquals(trimmedMedian(prices), 100);

  const flagged = flagCompQuality([
    day(1, 100),
    day(2, 101),
    day(3, 99),
    day(4, 100),
    day(5, 102),
    day(6, 900, { source: "web_search" }),
    day(1, 100, { source: "web_search" }),
    day(1, 100, { source: "web_search" }),
  ]);
  assertEquals(flagged.some((comp) => comp.isOutlier), true);
  assertEquals(flagged.filter((comp) => comp.isDuplicate).length >= 1, true);
});

Deno.test("EMA-30 uses alpha 0.06 and carries the last median forward", () => {
  const comps = new Map<string, PriceComp[]>([
    ["ref", [day(0, 100), day(3, 100), day(6, 100), day(9, 100), day(12, 100), day(15, 110)]],
  ]);
  const parents = new Map<string, string | null>([["ref", null]]);
  const curve = buildDailyCurve({
    referenceId: "ref",
    from: "2026-12-18",
    to: "2026-12-22",
    compsByReference: comps,
    parentByReference: parents,
  });
  assertEquals(curve.length, 5);
  const first = curve[0];
  const last = curve[curve.length - 1];
  if (!first || !last) throw new Error("expected curve");
  assertEquals(first.smoothedUsd, first.medianUsd);
  const expected = Math.round((EMA_ALPHA * last.medianUsd + (1 - EMA_ALPHA) * (curve[3]?.smoothedUsd ?? 0)) * 100) / 100;
  assertEquals(last.smoothedUsd, expected);
  // Gap days keep a median instead of dropping out of the series.
  assertEquals(curve.every((point) => point.medianUsd > 0), true);
});

Deno.test("low-volume variants roll up to the parent reference", () => {
  const comps = new Map<string, PriceComp[]>([
    ["child", [day(1, 5000)]],
    ["parent", [day(1, 10000), day(2, 10100), day(3, 9900), day(4, 10050), day(5, 10020), day(6, 9980)]],
  ]);
  const parents = new Map<string, string | null>([
    ["child", "parent"],
    ["parent", null],
  ]);
  const window = selectCompWindow({
    referenceId: "child",
    asOf: "2026-12-20",
    compsByReference: comps,
    parentByReference: parents,
  });
  assertEquals(window.rolledUpFrom, "child");
  assertEquals(window.sourceReferenceId, "parent");
  assertEquals(window.prices.length >= 5, true);
});

Deno.test("refresh cadence follows liquidity tier", () => {
  const now = new Date("2026-12-28T00:00:00Z");
  assertEquals(isRefreshDue(null, "high", now), true);
  assertEquals(isRefreshDue("2026-12-27T12:00:00Z", "high", now), false);
  assertEquals(isRefreshDue("2026-12-24T00:00:00Z", "medium", now), true);
  assertEquals(isRefreshDue("2026-12-22T00:00:00Z", "low", now), false);
});

Deno.test("parseGroundedComps reads fenced JSON and skips junk rows", () => {
  const parsed = parseGroundedComps(
    '```json\n{"comps":[{"price_usd":10850,"observed_at":"2026-12-01","comp_type":"confirmed_sold"},{"price_usd":-1}]}\n```',
  );
  assertEquals(parsed.length, 1);
  assertEquals(parsed[0]?.priceUsd, 10850);
});

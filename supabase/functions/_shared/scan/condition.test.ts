import { assertEquals } from "@std/assert";
import { applyOwnerMultipliers, boxPapersMultiplier, conditionMultiplier } from "./condition.ts";

Deno.test("condition multipliers keep Excellent as the baseline", () => {
  assertEquals(conditionMultiplier("Excellent"), 1);
  assertEquals(conditionMultiplier("Unworn"), 1.08);
  assertEquals(conditionMultiplier("Good"), 0.92);
  assertEquals(conditionMultiplier("Fair"), 0.82);
  assertEquals(conditionMultiplier("mint"), 1);
  assertEquals(conditionMultiplier(null), 1);
});

Deno.test("box and papers multipliers stack only when both are present", () => {
  assertEquals(boxPapersMultiplier(false, false), 1);
  assertEquals(boxPapersMultiplier(true, false), 1.03);
  assertEquals(boxPapersMultiplier(false, true), 1.04);
  assertEquals(boxPapersMultiplier(true, true), 1.08);
  assertEquals(boxPapersMultiplier(null, null), 1);
});

Deno.test("owner multipliers round to the nearest cent", () => {
  assertEquals(applyOwnerMultipliers(10_000, "Good", true, true), 9_936);
  assertEquals(applyOwnerMultipliers(10_000, "Excellent", false, false), 10_000);
});

import { assertEquals } from "@std/assert";
import { MODELS } from "./models.ts";
import { extractEvidence, runPipeline, scoreCandidates, valueGate } from "./pipeline.ts";
import type { Traits } from "./types.ts";

const traits = (over: Partial<Traits> = {}): Traits => ({
  brand: "Rolex", model_family: "Submariner", variant: "", dial_color: "black", bezel_type: "dive",
  bezel_color: "black", complications: [], case_shape: "round", case_material: "steel",
  strap_type: "metal_bracelet", visible_dial_text: ["ROLEX", "SUBMARINER"], optional_candidate_refs: ["124060"],
  ...over,
});

Deno.test("extractEvidence flags homage, aftermarket, and modified only from text", () => {
  assertEquals(extractEvidence(traits()).homage, false);
  assertEquals(extractEvidence(traits({ model_family: "Submariner homage" })).homage, true);
  assertEquals(extractEvidence(traits({ variant: "custom dial" })).aftermarket, true);
  assertEquals(extractEvidence(traits(), ["modified caseback 124060"]).modified, true);
  assertEquals(extractEvidence(traits(), ["124060"]).casebackText, ["124060"]);
});

Deno.test("scoreCandidates keeps the four API match kinds", () => {
  const sure = scoreCandidates(extractEvidence(traits()), MODELS, []);
  assertEquals(sure.match.kind, "sure");
  const unknown = scoreCandidates(extractEvidence(traits({ brand: "", model_family: "" })), MODELS, []);
  assertEquals(unknown.match.kind, "unknown");
});

Deno.test("valueGate asks for a caseback when sibling values differ by more than 10%", () => {
  const match = scoreCandidates(extractEvidence(traits()), MODELS, []).match;
  assertEquals(valueGate(match, [1000, 1050]), { match, needsCaseback: false });
  assertEquals(valueGate(match, [1000, 1200]).needsCaseback, true);
  const done = runPipeline(traits(), MODELS, [], [10850, 12800]);
  assertEquals(done.step, "value");
  assertEquals(done.match.kind, "sure");
  assertEquals(done.needsCaseback, true);
});

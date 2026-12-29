import { assert, assertEquals } from "@std/assert";
import { matchModel } from "./match.ts";
import { MODELS } from "./models.ts";
import type { KnownReference, Match, Traits } from "./types.ts";

const traits = (over: Partial<Traits>): Traits => ({
  brand: "Rolex", model_family: "", variant: "", dial_color: "unknown", bezel_type: "unknown", bezel_color: "unknown",
  complications: [], case_shape: "unknown", case_material: "unknown", strap_type: "unknown",
  visible_dial_text: [], optional_candidate_refs: [], ...over,
});
const ref = (model_id: string, reference: string, over: Partial<KnownReference> = {}): KnownReference => ({
  id: `${model_id}/${reference}`, model_id, reference, dial_color: "unknown", case_material: "unknown",
  size_mm: null, years: "", ...over,
});
const REFS = [
  ref("rolex-submariner", "116610LN", { dial_color: "black", case_material: "steel", size_mm: 40, years: "2010 - 2020" }),
  ref("rolex-submariner", "116610LV", { dial_color: "green", case_material: "steel", size_mm: 40, years: "2010 - 2020" }),
  ref("rolex-submariner", "116618LB", { dial_color: "blue", case_material: "yellow_gold", size_mm: 40 }),
  ref("rolex-submariner", "14060", { dial_color: "black", case_material: "steel", size_mm: 40 }),
  ref("rolex-sea-dweller", "126600", { dial_color: "black", case_material: "steel", size_mm: 43 }),
  ref("rolex-explorer", "124270", { dial_color: "black", case_material: "steel", size_mm: 36 }),
  ref("rolex-explorer", "224270", { dial_color: "black", case_material: "steel", size_mm: 40 }),
];
const run = (over: Partial<Traits>, refs = REFS) => matchModel(traits(over), MODELS, refs);
const answer = (m: Match) =>
  m.kind === "sure" ? m.model.id : m.kind === "choose" ? m.options.map((o) => o.model_id).join(" or ") : m.kind;

Deno.test("the longest and most specific name wins", () => {
  const cases: [string, string, string][] = [
    ["Rolex", "Oyster Perpetual Air-King", "rolex-air-king"],
    ["Rolex", "GMT-Master II", "rolex-gmt-master-ii"],
    ["Rolex", "GMT Master 2", "rolex-gmt-master-ii"],
    ["Rolex", "GMT-Master", "rolex-gmt-master"],
    ["Rolex", "Day-Date 40", "rolex-day-date"],
    ["Rolex", "Oyster Perpetual Datejust 41", "rolex-datejust"],
    ["Casio", "Duro", "casio-mdv-106"],
    ["IWC", "Portuguese", "iwc-portugieser"],
    ["AP", "Royal Oak Offshore", "audemars-piguet-royal-oak-offshore"],
  ];
  for (const [brand, model_family, id] of cases) assertEquals(answer(run({ brand, model_family })), id, model_family);
});

Deno.test("names match on whole words", () => {
  assertEquals(run({ model_family: "Datejustice" }).kind, "unlisted");
});

Deno.test("the variant and the dial make a broad name exact", () => {
  assertEquals(answer(run({ model_family: "GMT-Master", variant: "II Batman" })), "rolex-gmt-master-ii");
  assertEquals(answer(run({ model_family: "Oyster Perpetual", visible_dial_text: ["ROLEX", "AIR-KING"] })), "rolex-air-king");
  assertEquals(answer(run({ model_family: "Datejust", variant: "Explorer dial, President bracelet" })), "rolex-datejust");
});

Deno.test("reference guesses agree, decide, or ask", () => {
  assertEquals(answer(run({ model_family: "Submariner", optional_candidate_refs: ["116610LN"] })), "rolex-submariner");
  assertEquals(
    answer(run({ model_family: "Submariner", optional_candidate_refs: ["126600"] })), "rolex-submariner or rolex-sea-dweller",
  );
  assertEquals(answer(run({ model_family: "", optional_candidate_refs: ["116610LN", "14060"] })), "rolex-submariner");
  assertEquals(answer(run({ model_family: "", optional_candidate_refs: ["116610LN"] })), "unlisted");
});

Deno.test("a guess nobody has on file says nothing", () => {
  assertEquals(answer(run({ model_family: "Submariner", optional_candidate_refs: ["99999"] })), "rolex-submariner");
});

Deno.test("no brand is unknown, and a new name is unlisted", () => {
  assertEquals(run({ brand: "", model_family: "Submariner" }), { kind: "unknown" });
  assertEquals(run({ model_family: "Moonwalker" }), { kind: "unlisted", brand: "Rolex", name: "Moonwalker" });
  assertEquals(run({ brand: "Benjamin James", model_family: "Scarifour" }), { kind: "unlisted", brand: "Benjamin James", name: "Scarifour" });
});

Deno.test("close matches follow the photo and state only recorded differences", () => {
  const m = run({ model_family: "Submariner", dial_color: "green", case_material: "steel" });
  assert(m.kind === "sure");
  assertEquals(m.refine[0]?.reference, "116610LV");
  assert(m.refine.length === 2 || m.refine.length === 3);
  assert(m.refine[0]?.difference.toLowerCase().includes("green dial"));
  assert(!m.refine[0]?.difference.includes("mm"), "every size is 40 mm, so size is not a difference");
});

Deno.test("a difference in size alone is said to be invisible", () => {
  const m = run({ model_family: "Explorer" });
  assert(m.kind === "sure");
  assertEquals(m.refine.map((r) => r.difference), [
    "36 mm. This cannot be seen in the photo.", "40 mm. This cannot be seen in the photo.",
  ]);
});

Deno.test("no difference on file is said, not invented", () => {
  const m = run({ model_family: "Explorer" }, [ref("rolex-explorer", "1016"), ref("rolex-explorer", "14270")]);
  assert(m.kind === "sure");
  for (const r of m.refine) assertEquals(r.difference, "We have no recorded difference for this one.");
  const one = run({ model_family: "Explorer" }, [ref("rolex-explorer", "1016")]);
  assert(one.kind === "sure");
  assertEquals(one.refine, []);
});

Deno.test("never more than three options", () => {
  const m = run({
    model_family: "Submariner", optional_candidate_refs: ["126600", "124270", "9"], visible_dial_text: ["Milgauss"],
  });
  assert(m.kind === "choose");
  assertEquals(m.options.length, 3);
});

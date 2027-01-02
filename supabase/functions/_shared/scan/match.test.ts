import { assert, assertEquals } from "@std/assert";
import { matchCaseback, matchModel } from "./match.ts";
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

Deno.test("never more than three options", () => {
  const m = run({
    model_family: "Submariner", optional_candidate_refs: ["126600", "124270", "9"], visible_dial_text: ["Milgauss"],
  });
  assert(m.kind === "choose");
  assertEquals(m.options.length, 3);
});

Deno.test("a Grand Seiko filed under Seiko is matched and named as a Grand Seiko", () => {
  const snowflake = { id: "grand-seiko-snowflake", brand: "Grand Seiko", name: "Snowflake", aliases: [], rank: 1 as const };
  const read = (over: Partial<Traits>) => matchModel(traits({ brand: "Seiko", ...over }), [...MODELS, snowflake], []);
  assertEquals(answer(read({ model_family: "Grand Seiko Snowflake" })), "grand-seiko-snowflake");
  assertEquals(answer(read({ model_family: "Snowflake", visible_dial_text: ["GRAND SEIKO", "SPRING DRIVE"] })), "grand-seiko-snowflake");
  const other = read({ model_family: "Grand Seiko Automatic" });
  assertEquals(other.kind === "unlisted" && other.brand, "Grand Seiko");
});

Deno.test("Panerai 3-digit and short PAM references match without matching longer numbers", () => {
  const pamRefs = [
    ref("panerai-luminor-marina", "PAM00111"),
    ref("panerai-luminor-marina", "PAM00312"),
    ref("panerai-submersible", "PAM00024"),
    ref("panerai-radiomir", "PAM01110"),
  ];
  assertEquals(
    answer(run({ brand: "Panerai", model_family: "", optional_candidate_refs: ["PAM111", "PAM00312"] }, pamRefs)),
    "panerai-luminor-marina",
  );
  assertEquals(
    answer(run({ brand: "Panerai", model_family: "Luminor Marina", optional_candidate_refs: ["PAM00111"] }, pamRefs)),
    "panerai-luminor-marina",
  );
  // PAM00111 must not match PAM01110 (Radiomir).
  assertEquals(
    answer(run({ brand: "Panerai", model_family: "Radiomir", optional_candidate_refs: ["PAM01110"] }, pamRefs)),
    "panerai-radiomir",
  );
  assertEquals(
    answer(run({ brand: "Panerai", model_family: "Submersible", optional_candidate_refs: ["PAM24"] }, pamRefs)),
    "panerai-submersible",
  );
  // Bare two-digit noise without PAM prefix does not match PAM00024.
  assertEquals(
    answer(run({ brand: "Panerai", model_family: "Luminor Marina", optional_candidate_refs: ["24"] }, pamRefs)),
    "panerai-luminor-marina",
  );
});

Deno.test("one clear name is sure, and nothing read stays unknown", () => {
  assertEquals(answer(run({ model_family: "Submariner" })), "rolex-submariner");
  assertEquals(run({ brand: "" }).kind, "unknown");
});


Deno.test("a complete caseback reference needs phone OCR and compatible front evidence", () => {
  const resolve = (observed: string, ocr: string[], over: Partial<Traits> = {}) =>
    matchCaseback(traits({ model_family: "Submariner", ...over }), MODELS, REFS, observed, ocr);
  assertEquals(resolve("14060", ["ROLEX", "Ref. 14060"]).reference, "14060");
  assertEquals(resolve("116610-LN", ["116610LN"]).reference, "116610LN");
  for (const [observed, ocr] of [
    ["14060", []], ["14060", ["991406099"]], ["14060", ["Serial 14060"]],
    ["14060", ["Calibre 14060"]], ["14060", ["Serial number:", "14060"]], ["116610", ["116610"]], ["99999", ["99999"]],
    ["", ["14060"]],
  ] as [string, string[]][]) assertEquals(resolve(observed, ocr).reference, null);
  assertEquals(resolve("116610LV", ["116610LV"], { dial_color: "black" }).reference, null);
  assertEquals(resolve("116618LB", ["116618LB"], { case_material: "steel" }).reference, null);
  assertEquals(resolve("14060", ["14060"], { brand: "Tudor" }).reference, null);
  const conflict = resolve("124270", ["124270"]);
  assertEquals(conflict.reference, null);
  assertEquals(conflict.match.kind, "choose");
  const unknownName = resolve("14060", ["14060"], { model_family: "Automatic" });
  assertEquals(unknownName.reference, "14060");
  assertEquals(answer(unknownName.match), "rolex-submariner");
  assertEquals(matchCaseback(traits({}), MODELS, REFS, "14060", ["14060"], false), {
    match: { kind: "unknown" }, reference: null,
  });
});

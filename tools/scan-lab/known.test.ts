import { buildKnown, caseMaterial, type StoredWatch } from "./known.ts";

function eq(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`expected ${expected}, got ${actual}`);
}
const watch = (brand: string, model: string, reference: string, over: Partial<StoredWatch> = {}): StoredWatch => ({
  id: `${brand}/${reference}`, brand, model, reference, dial: "black", name: model, material: "Stainless Steel",
  size: "41.00", year: "2020", ...over,
});
const modelOf = (w: StoredWatch) => buildKnown([w]).refs[0]?.model_id;

Deno.test("dataset names land on one model", () => {
  eq(modelOf(watch("Rolex", "Datejust 41", "126334-0001")), "rolex-datejust");
  eq(modelOf(watch("Rolex", "GMT-Master", "126710BLNR", { name: "GMT-Master II Steel / BLNR / Jubilee" })), "rolex-gmt-master-ii");
  eq(modelOf(watch("Hublot", "Big Bang 44", "301.SX")), "hublot-big-bang");
  eq(modelOf(watch("Doxa", "SUB 300", "821.10")), "doxa-sub-300");
});

Deno.test("a name in brackets does not claim the model it rules out", () => {
  const id = modelOf(watch("Omega", "Speedmaster (Non-Moonwatch)", "1", { name: "Speedmaster Steel" }));
  eq(id, "omega-speedmaster");
});

Deno.test("a watch that fits no model is counted, not guessed", () => {
  const k = buildKnown([watch("Rolex", "Wristwatch", "1"), watch("Sinn", "Diving Watches", "2")]);
  eq(k.unmapped, 2);
  eq(k.refs.length, 0);
});

Deno.test("case metal comes from the listed materials", () => {
  for (
    const [listed, metal] of [
      ["Stainless Steel", "steel"], ["Yellow Gold, Stainless Steel", "two_tone"], ["Stainless Steel, Everose Gold", "two_tone"],
      ["White Gold, Stainless Steel", "steel"], ["Ceramic, Stainless Steel", "steel"], ["Sedna Gold", "rose_gold"],
      ["Titanium, Ceramic", "titanium"], ["Ceramic", "ceramic"], ["Titanium, Carbotech", "titanium"],
      ["Mother of Pearl", "unknown"], ["", "unknown"],
    ]
  ) eq(`${listed}: ${caseMaterial(listed)}`, `${listed}: ${metal}`);
});

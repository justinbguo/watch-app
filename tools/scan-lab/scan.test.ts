import { lookKey } from "../../supabase/functions/_shared/scan/artwork.ts";
import type { Traits } from "../../supabase/functions/_shared/scan/types.ts";
import { Jobs } from "./jobs.ts";
import { buildKnown } from "./known.ts";
import { checkModel } from "./model-check.ts";
import { savedRow } from "./eval.ts";
import { cutoutFor, isOtherWatch, lookFor, type Scan, subjectOf } from "./scan.ts";
import { type Label, scoreRow, truthOf } from "./score.ts";
import { matchModel } from "../../supabase/functions/_shared/scan/match.ts";

function eq(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`expected ${expected}, got ${actual}`);
}
const stored = (brand: string, model: string, reference: string, material: string) => ({
  id: `${brand}/${reference}`, brand, model, reference, dial: "black", name: model, material, size: "40", year: "2020",
});
const known = buildKnown([
  stored("Rolex", "Submariner", "124060", "Stainless Steel"), stored("Rolex", "Submariner", "126618LN", "Yellow Gold"),
  stored("Rolex", "Daytona", "126500LN", "Stainless Steel"),
]);
const traits: Traits = {
  brand: "Rolex", model_family: "Submariner", variant: "", dial_color: "black", bezel_type: "dive", bezel_color: "black", complications: [],
  case_shape: "round", case_material: "steel", strap_type: "metal_bracelet", visible_dial_text: [], optional_candidate_refs: [],
};
const scanOf = (t: Traits, over: Partial<Scan> = {}): Scan => ({
  id: "s", hash: "h", at: "", source: "", model: "m", usd: 0, ms: 0, traits: t, match: matchModel(t, known.models, known.refs), ...over,
});

Deno.test("what the person saved beats their pick, which beats the scan", () => {
  const picked = { brand: "Rolex", model: "Submariner", reference: "124060" }, truth = { brand: "Rolex", model: "Daytona", reference: "" };
  eq(subjectOf(scanOf(traits), known)?.known.id, "rolex-submariner");
  eq(subjectOf(scanOf(traits, { picked }), known)?.reference, "124060");
  eq(subjectOf(scanOf(traits, { picked, truth }), known)?.known.id, "rolex-daytona");
});

Deno.test("an open choice has no answer yet, so nothing is priced or drawn", () => {
  const s = scanOf({ ...traits, optional_candidate_refs: ["126500LN"] });
  eq(s.match?.kind, "choose");
  eq(subjectOf(s, known), undefined);
});

Deno.test("scans from before this flow still show their watch, with no look to draw", () => {
  const s = { ...scanOf(traits), traits: undefined, match: undefined, answers: { ai: { brand: "Rolex", model: "GMT-Master II", reference: "126711CHNR" } } };
  const w = subjectOf(s, known)!;
  eq(w.known.id, "rolex-gmt-master-ii");
  eq(lookFor(s, w), undefined);
  const misfiled = { ...s, answers: { both: { brand: "Rolex", model: "Submariner", reference: "126500LN" } } };
  eq(subjectOf(misfiled, known)?.model, "Daytona");
});

Deno.test("a bundled cutout needs the same model, dial, metal and bezel color", () => {
  const cutout = (over: Partial<Traits>) => {
    const s = scanOf({ ...traits, ...over });
    return cutoutFor(lookFor(s, subjectOf(s, known)!)!, known);
  };
  eq(cutout({}), "rolex-submariner-124060");
  eq(cutout({ dial_color: "green" }), undefined);
  eq(cutout({ case_material: "yellow_gold" }), undefined);
  eq(cutout({ case_material: "unknown" }), undefined);
  eq(cutout({ bezel_color: "green" }), undefined);
  eq(cutout({ bezel_color: "unknown" }), undefined);
  const gmt: Partial<Traits> = { model_family: "GMT-Master II", bezel_type: "gmt" };
  eq(cutout({ ...gmt, bezel_color: "blue" }), "rolex-gmt-master-ii-126710blnr");
  eq(cutout({ ...gmt, bezel_color: "multicolor" }), undefined);
});

Deno.test("a scan or answer saved before bezel color counts as unknown", () => {
  const { bezel_color: _, ...old } = traits;
  const s = scanOf(old as Traits), look = lookFor(s, subjectOf(s, known)!)!;
  eq(lookKey(look), "rolex-submariner.black.steel.dive.unknown.metal_bracelet");
  eq(cutoutFor(look, known), undefined);
  eq(savedRow({ file: "f", run: 1, traits: old, usd: 0, ms: 0 }).traits.bezel_color, "unknown");
  eq(savedRow({ file: "f", run: 1, traits, usd: 0, ms: 0 }).traits.bezel_color, "black");
});

Deno.test("a listing for another model or metal does not count toward the value", () => {
  const w = subjectOf(scanOf(traits), known)!;
  eq(isOtherWatch("124060", w, "steel", known), false);
  eq(isOtherWatch("126500LN", w, "steel", known), true);
  eq(isOtherWatch("126618LN", w, "steel", known), true);
  eq(isOtherWatch("never seen", w, "steel", known), false);
});

const search = (exists: boolean, pages: string[], opened: string[]) => (() =>
  Promise.resolve(Response.json({
    output: [
      { type: "web_search_call", action: { type: "search", sources: opened.map((url) => ({ url })) } },
      { type: "message", content: [{ text: JSON.stringify({ exists, pages }) }] },
    ],
    usage: { input_tokens: 1000, output_tokens: 100 },
  }))) as unknown as typeof fetch;
const check = (exists: boolean, pages: string[], opened = pages) =>
  checkModel({ model: "gpt-6-luna", key: "k", fetchFn: search(exists, pages, opened) }, "Benjamin James", "Scarifour");

Deno.test("a model is confirmed only by a page the search really opened", async () => {
  eq((await check(true, ["https://benjaminjames.com/scarifour"])).status, "found");
  eq((await check(true, ["https://made-up.com/x"], ["https://other.com/y"])).status, "not_found");
  eq((await check(true, ["https://www.ebay.com/itm/1"])).status, "not_found");
  eq((await check(false, ["https://benjaminjames.com/scarifour"])).status, "not_found");
  eq((await check(true, ["https://a.com/x"])).usd, .01 + (1000 * .1 + 100 * .5) / 1e6);
});

Deno.test("the same job is not paid for twice, and a failure can be tried again", async () => {
  const jobs = new Jobs();
  let runs = 0, fail = (_: Error) => {};
  const first = jobs.start("a", () => { runs++; return new Promise((_, no) => fail = no); });
  jobs.start("a", () => { runs++; return Promise.resolve(); });
  eq(jobs.state("a")?.status, "pending");
  fail(new Error("no credits"));
  await first;
  eq(JSON.stringify(jobs.state("a")), '{"status":"failed","error":"no credits"}');
  await jobs.start("a", () => { runs++; return Promise.resolve(); });
  eq(jobs.state("a"), undefined);
  eq(runs, 2);
});

Deno.test("the right answer comes from the label's reference before its name", () => {
  const label: Label = { file: "f", brand: "Rolex", model: "Oyster Perpetual", reference: "124060" };
  eq(truthOf(label, known)?.id, "rolex-submariner");
  eq(truthOf({ ...label, reference: "9999" }, known)?.id, "rolex-oyster-perpetual");
  const score = (t: Traits) => scoreRow({ file: "f", run: 1, traits: t, usd: 0, ms: 0 }, label, known, matchModel(t, known.models, known.refs)).result;
  eq(score(traits), "right");
  eq(score({ ...traits, optional_candidate_refs: ["126500LN"] }), "offered");
  eq(score({ ...traits, model_family: "Daytona" }), "wrong");
});

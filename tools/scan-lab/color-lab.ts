// deno run --env-file=../../.env --allow-env --allow-read --allow-net=api.ebay.com color-lab.ts <folder with the old scan code>
// Compares two versions of the pricing code on the same eBay answers. Listings stay in memory. One run took about 330 eBay calls.
import * as now from "../../supabase/functions/_shared/scan/price.ts";
import type { CaseMaterial, DialColor } from "../../supabase/functions/_shared/scan/types.ts";
import type { Result } from "./bench.ts";

const before: typeof now = await import(`file://${Deno.args[0]}/price.ts`);
const clientId = Deno.env.get("EBAY_CLIENT_ID")!, clientSecret = Deno.env.get("EBAY_CLIENT_SECRET")!;
const pages = new Map<string, Promise<unknown>>();
const fetchFor = (asked: Set<string>) => (async (input: string, init?: RequestInit) => {
  if (!input.includes("/item_summary/search")) return await fetch(input, init);
  asked.add(input);
  if (!pages.has(input)) pages.set(input, (async () => {
    for (let attempt = 0; attempt < 3; attempt++) {
      const r = await fetch(input, init);
      if (r.ok) return await r.json();
      await r.body?.cancel();
      if (r.status === 429) throw new Error("eBay has no calls left");
      await new Promise((done) => setTimeout(done, 1000));
    }
    throw new Error("eBay did not answer");
  })());
  return Response.json(await pages.get(input));
}) as typeof fetch;

interface Job { set: string; subject: now.PriceSubject; truth: now.PriceSubject }
// Inexpensive watches with a known version. The AI often reads only the name, so no version is guessed.
const CHEAP: [string, string, DialColor, CaseMaterial, string][] = [
  ["Casio", "F-91W", "grey", "resin", "F91W-1"], ["Casio", "A158W", "silver", "steel", "A158WA-1"], ["Casio", "A168W", "silver", "steel", "A168WA-1"],
  ["Casio", "Duro", "black", "steel", "MDV106-1A"], ["Seiko", "Seiko 5", "black", "steel", "SNK809"], ["Seiko", "Seiko 5", "green", "steel", "SNK805"],
  ["Citizen", "Promaster Diver", "black", "steel", "BN0150-28E"], ["Citizen", "Promaster Diver", "blue", "steel", "BN0151-09L"],
  ["Citizen", "Garrison", "black", "steel", "BM8180-03E"], ["Invicta", "Pro Diver", "black", "steel", "8926OB"], ["Invicta", "Pro Diver", "blue", "two_tone", "8928OB"],
  ["Bulova", "Lunar Pilot", "black", "steel", "96B258"], ["Timex", "Marlin", "silver", "steel", "TW2R47900"], ["Timex", "Q Timex", "blue", "steel", "TW2T80700"],
  ["Timex", "Easy Reader", "white", "unknown", "T2H281"], ["Timex", "T80", "black", "unknown", "TW2R67000"],
  ["Tissot", "PRX", "blue", "steel", "T137.410.11.041.00"], ["Tissot", "PRX", "silver", "steel", "T137.410.11.031.00"], ["Tissot", "PRX", "black", "steel", "T137.410.11.051.00"],
  ["Orient", "Bambino", "black", "steel", "FAC00004B0"], ["Hamilton", "Khaki Field Mechanical", "black", "steel", "H69439931"], ["Swatch", "Sistem51", "blue", "unknown", "YIS401"],
];
const jobs: Job[] = CHEAP.map(([brand, name, dial_color, case_material, reference]) => ({
  set: "inexpensive", subject: { brand, name, dial_color, case_material, isBroad: true }, truth: { brand, name, case_material, reference },
}));
const rows: { label: { brand: string; models: string[]; reference: string }; result: Result }[] = JSON.parse(await Deno.readTextFile("data/eval/final-studied.json"));
for (const { label, result: { match: m, traits: t } } of rows) {
  const [brand, name] = m.kind === "sure" ? [m.model.brand, m.model.name] : m.kind === "choose" ? [t.brand, m.options[0]!.model] : m.kind === "unlisted" ? [m.brand, m.name] : ["", ""];
  if (name) jobs.push({
    set: m.kind === "unlisted" ? "studied, unlisted" : "studied, listed",
    subject: { brand, name, case_material: t.case_material, dial_color: t.dial_color, isBroad: true, guesses: t.optional_candidate_refs.slice(0, 3) },
    truth: { brand: label.brand, name: label.models[0] ?? name, case_material: t.case_material, reference: label.reference },
  });
}
interface Score { set: string; way: string; priced: boolean; near: boolean | null; inside: boolean | null; calls: number; mixed: boolean }
const scores: Score[] = [], changes: string[] = [];
await Promise.all(Array.from({ length: 5 }, async () => {
  for (let job = jobs.shift(); job; job = jobs.shift()) {
    const { set, subject, truth } = job;
    const ask = async (code: typeof now, s: now.PriceSubject) => {
      const asked = new Set<string>();
      const { estimate: e } = await code.findPrice(s, { model: "none", openaiKey: "", ebay: { clientId, clientSecret, fetchFn: fetchFor(asked) } }, 0);
      return { e, calls: asked.size };
    };
    const real = truth.reference ? (await ask(before, truth)).e : null;
    // The old code gave an unlisted watch one search by name, with no color and no guess.
    const old = await ask(before, set === "studied, listed" ? subject : { brand: subject.brand, name: subject.name, case_material: subject.case_material });
    const both = [["before", old], ["now", await ask(now, subject)]] as const;
    for (const [way, { e, calls }] of both) scores.push({
      set, way, calls, priced: Boolean(e), mixed: Boolean(e?.has_other_colors),
      near: real && Boolean(e && Math.abs(e.value_cents / real.value_cents - 1) <= .25),
      inside: real && Boolean(e && real.value_cents >= e.low_cents && real.value_cents <= e.high_cents),
    });
    const [a, b] = both.map(([, { e }]) => e);
    if (a?.value_cents !== b?.value_cents) {
      const show = (e: typeof a) => e ? `$${e.value_cents / 100} (${e.low_cents / 100}-${e.high_cents / 100})${e.has_other_colors ? " mixed" : ""}` : "none";
      changes.push(`${set}: ${subject.brand} ${subject.name} ${subject.dial_color} | true ${show(real ?? undefined)} | ${show(a)} -> ${show(b)}`);
    }
  }
}));
for (const set of new Set(scores.map((s) => s.set))) for (const way of ["before", "now"]) {
  const r = scores.filter((s) => s.set === set && s.way === way), known = r.filter((s) => s.near !== null);
  const count = (f: (s: Score) => unknown) => r.filter(f).length;
  console.log(`${set.padEnd(18)} ${way.padEnd(7)} watches ${r.length}, priced ${count((s) => s.priced)}, within 25% ${count((s) => s.near)}/${known.length}, in range ${count((s) => s.inside)}/${known.length}, other colors ${count((s) => s.mixed)}, calls each ${(r.reduce((n, s) => n + s.calls, 0) / r.length).toFixed(2)}`);
}
console.log(`eBay calls sent ${pages.size}. Asking prices, not sold prices.\n${changes.sort().join("\n")}`);

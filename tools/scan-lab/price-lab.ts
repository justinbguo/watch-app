// deno run --env-file=../../.env --allow-env --allow-read --allow-net price-lab.ts [reader model]
// Loads eBay answers for every studied watch with a known version into memory only, then waits on http://localhost:8791/<n>.
// Each request reloads price-ways.ts and scores its rules on the same listings, so rules are compared on equal terms. Nothing is stored.
import { encodeBase64 } from "@std/encoding/base64";
import { findPrice, type FoundPrice } from "../../supabase/functions/_shared/scan/price.ts";
import type { Traits } from "../../supabase/functions/_shared/scan/types.ts";
import { type BenchLabel, knownList, labelsOf, savedAnswers, savedPath, scoreOne } from "./bench.ts";

export interface Item { id: string; title: string; price: number; currency: string; condition: number; seller: string; url: string }
export interface Aspects { [name: string]: { value: string; count: number }[] }
export interface Case {
  group: string; label: BenchLabel; traits: Traits; name: string; isSure: boolean; truth: FoundPrice;
  /** What sellers of the true version say it is. Used only to act out a person's answer. */
  trueFacts: Record<string, string>;
  pools: Record<string, Item[]>; aspects: Aspects; image: Item[];
}
const MODEL = Deno.args[0] ?? "gpt-6.2-sol";
const id = Deno.env.get("EBAY_CLIENT_ID")!, secret = Deno.env.get("EBAY_CLIENT_SECRET")!;
const tokenReply = await fetch("https://api.ebay.com/identity/v1/oauth2/token", {
  method: "POST", headers: { authorization: `Basic ${btoa(`${id}:${secret}`)}`, "content-type": "application/x-www-form-urlencoded" },
  body: new URLSearchParams({ grant_type: "client_credentials", scope: "https://api.ebay.com/oauth/api_scope" }),
});
const token = (await tokenReply.json()).access_token;
let calls = 0, failures = 0;
// deno-lint-ignore no-explicit-any
async function ebay(path: string, init: RequestInit = {}): Promise<any> {
  for (let i = 0; i < 3; i++) {
    calls++;
    try {
      const r = await fetch(`https://api.ebay.com/buy/browse/v1/${path}`, { ...init, headers: { authorization: `Bearer ${token}`, "x-ebay-c-marketplace-id": "EBAY_US", "content-type": "application/json" }, signal: AbortSignal.timeout(15000) });
      if (r.ok) return await r.json();
      await r.body?.cancel();
    } catch { /* tried again below */ }
  }
  failures++;
  return {};
}
// deno-lint-ignore no-explicit-any
const items = (r: any): Item[] => (r.itemSummaries ?? []).flatMap((i: any) => i.price && i.seller?.username && i.itemWebUrl
  ? [{ id: i.itemId, title: i.title ?? "", price: Number(i.price.value), currency: i.price.currency, condition: Number(i.conditionId), seller: `ebay:${i.seller.username}`, url: i.itemWebUrl }] : []);
const search = async (q: string, aspects: string[] = [], extra: Record<string, string> = {}) => {
  const p = new URLSearchParams({ q, category_ids: "31387", limit: "200", ...extra });
  if (aspects.length) p.set("aspect_filter", ["categoryId:31387", ...aspects].join(","));
  return await ebay(`item_summary/search?${p}`);
};
export const METAL: Record<string, string> = { steel: "Stainless Steel", yellow_gold: "Yellow Gold", rose_gold: "Rose Gold", white_gold: "White Gold", platinum: "Platinum", titanium: "Titanium", ceramic: "Ceramic", bronze: "Bronze", resin: "Resin" };
export const DIAL: Record<string, string> = { grey: "Gray", cream: "Cream|Ivory|Beige", white: "White", silver: "Silver", black: "Black", blue: "Blue", green: "Green", champagne: "Champagne|Gold", purple: "Purple", orange: "Orange", red: "Red", brown: "Brown", yellow: "Yellow", pink: "Pink", salmon: "Salmon" };

const known = knownList(), cases: Case[] = [], jobs: (() => Promise<void>)[] = [], seen = new Set<string>();
const FOLDER: Record<string, string> = { labels: "phone-photos/", fresh: "phone-fresh/", held: "phone-held/", practice: "phone-practice/" };
const versions = new Map((JSON.parse(await Deno.readTextFile("data/eval/held-versions.json")) as BenchLabel[]).map((l) => [l.file, l.reference]));
let noModel = 0, noTruth = 0;
for (const set of ["labels", "fresh", "held", "practice"]) {
  const strong = await savedAnswers(savedPath(set, MODEL));
  for (const l of await labelsOf(set, known)) {
    const label = set === "held" ? { ...l, reference: versions.get(l.file) ?? "" } : l, read = strong.find((r) => r.file === l.file);
    const key = label.brand + label.reference;
    if (!label.reference || !read || seen.has(key)) continue;
    seen.add(key);
    jobs.push(async () => {
      const r = scoreOne(label, read, null, known, false), m = r.match, t = r.traits;
      const name = m.kind === "sure" ? m.model.name : m.kind === "choose" ? m.options[0]!.model : m.kind === "unlisted" ? m.name : "";
      if (!name) { noModel++; return; }
      const truth = await findPrice({ brand: label.brand, name, reference: label.reference, case_material: t.case_material }, { model: "none", openaiKey: "unused", ebay: { clientId: id, clientSecret: secret } }, 0);
      if (!truth.estimate) { noTruth++; return; }
      const metal = METAL[t.case_material] ? [`Case Material:{${METAL[t.case_material]}}`] : [], dial = DIAL[t.dial_color] ? [`Dial Color:{${DIAL[t.dial_color]}}`] : [];
      const word = t.case_material.includes("gold") ? " gold" : t.case_material === "platinum" ? " platinum" : "", q = `${label.brand} ${name}`;
      const refs = t.optional_candidate_refs.slice(0, 3);
      const photo = await Deno.readFile(`data/eval/${FOLDER[set]}${label.file}`);
      const [broad, m1, d1, md, variant, image, ...byRef] = await Promise.all([
        search(q + word, [], { fieldgroups: "ASPECT_REFINEMENTS,MATCHING_ITEMS" }), search(q, metal), search(q + word, dial), search(q, [...metal, ...dial]),
        search(`${q} ${t.variant}`.trim()), ebay("item_summary/search_by_image?category_ids=31387&limit=100", { method: "POST", body: JSON.stringify({ image: encodeBase64(photo) }) }),
        ...refs.map((x) => search(`${label.brand} ${x}`)),
      ]);
      const trueFacts: Record<string, string> = {}, tally: Record<string, Record<string, number>> = {};
      for (const l of truth.listings.slice(0, 3)) {
        const itemId = l.url.match(/itm\/(\d+)/)?.[1];
        const d = itemId ? await ebay(`item/${encodeURIComponent(`v1|${itemId}|0`)}`) : {};
        for (const a of d.localizedAspects ?? []) (tally[a.name] ??= {})[a.value] = (tally[a.name]![a.value] ?? 0) + 1;
      }
      for (const [k, v] of Object.entries(tally)) trueFacts[k] = Object.entries(v).sort((a, b) => b[1] - a[1])[0]![0];
      const aspects: Aspects = {};
      for (const a of broad.refinement?.aspectDistributions ?? []) aspects[a.localizedAspectName] = (a.aspectValueDistributions ?? []).map((v: { localizedAspectValue: string; matchCount: number }) => ({ value: v.localizedAspectValue, count: v.matchCount }));
      const pools: Record<string, Item[]> = { broad: items(broad), metal: metal.length ? items(m1) : [], dial: dial.length ? items(d1) : [], both: metal.length && dial.length ? items(md) : [], variant: items(variant) };
      refs.forEach((_, i) => pools[`ref${i}`] = items(byRef[i]));
      cases.push({ group: set, label, traits: t, name, isSure: m.kind === "sure", truth, trueFacts, pools, aspects, image: items(image) });
    });
  }
}
await Promise.all(Array.from({ length: 5 }, async () => { for (let j = jobs.shift(); j; j = jobs.shift()) await j(); }));
console.log(`versions ${seen.size}, no model ${noModel}, no version price ${noTruth}, ready ${cases.length}, eBay calls ${calls}, failed ${failures}`);
Deno.serve({ port: 8791, hostname: "127.0.0.1" }, async (req) => {
  try {
    const { run } = await import(`./price-ways.ts?v=${new URL(req.url).pathname.slice(1)}-${Date.now()}`);
    return new Response(await run(cases, { search, items, ebay }) + "\n");
  } catch (e) { return new Response(String((e as Error).stack ?? e) + "\n"); }
});

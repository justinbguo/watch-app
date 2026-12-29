// deno run --env-file=../../.env --allow-env --allow-read --allow-net=api.ebay.com price-check.ts [held]
// Live eBay prices for the labeled watches: the typical range by name, then the price of the true reference. No paid search, nothing stored.
import { findPrice, type PriceSubject } from "../../supabase/functions/_shared/scan/price.ts";

const DIR = "data/eval/";
const clientId = Deno.env.get("EBAY_CLIENT_ID"), clientSecret = Deno.env.get("EBAY_CLIENT_SECRET");
if (!clientId || !clientSecret) throw new Error("Set EBAY_CLIENT_ID and EBAY_CLIENT_SECRET.");
const cfg = { model: "none", openaiKey: "unused", ebay: { clientId, clientSecret } };
const lines = async (f: string) => (await Deno.readTextFile(DIR + f)).trim().split("\n").map((l) => JSON.parse(l));

const seen = new Set<string>();
let typical = 0, exact = 0, both = 0, inside = 0, moved = 0;
for (const [labels, saved] of Deno.args[0] === "held" ? [["held-versions.json", "phone-held-gpt-6.1-terra.jsonl"]] as const : [
  ["labels.json", "phone-all-gpt-6.1-terra.jsonl"],
  ["fresh.json", "phone-fresh-gpt-6.1-terra.jsonl"],
] as const) {
  const read = new Map((await lines(saved)).filter((r) => r.run === 1 && r.traits).map((r) => [r.file, r.traits]));
  for (const label of JSON.parse(await Deno.readTextFile(DIR + labels))) {
    const traits = read.get(label.file);
    if (label.skip || !label.reference || !traits?.model_family || seen.has(label.brand + label.reference)) continue;
    seen.add(label.brand + label.reference);
    const base: PriceSubject = { brand: label.brand, name: traits.model_family, case_material: traits.case_material };
    const [wide, one] = await Promise.all([
      findPrice({ ...base, isBroad: true }, cfg, 0), findPrice({ ...base, reference: label.reference }, cfg, 0),
    ]);
    const w = wide.estimate, o = one.estimate, usd = (c: number) => `$${Math.round(c / 100)}`;
    if (w) typical++;
    if (o) exact++;
    if (w && o) {
      both++;
      if (o.value_cents >= w.low_cents && o.value_cents <= w.high_cents) inside++;
      if (Math.abs(o.value_cents / w.value_cents - 1) > 0.25) moved++;
    }
    console.log(`${label.brand} ${base.name} ${label.reference} | ${w ? `${usd(w.low_cents)}-${usd(w.value_cents)}-${usd(w.high_cents)}` : "none"} | ${o ? `${usd(o.low_cents)}-${usd(o.value_cents)}-${usd(o.high_cents)}` : "none"} (${one.listings.length})`);
  }
}
console.log(`\nwatches ${seen.size}, typical price ${typical}, version price ${exact}, both ${both}
version price inside the typical range ${inside}/${both}, more than 25% from the typical price ${moved}/${both}`);

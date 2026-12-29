// deno run --env-file=../../.env --allow-env --allow-read --allow-net=api.ebay.com filter-check.ts
// Does filtering eBay by the metal and dial the photo shows bring the typical price closer to the true version's? Nothing stored.
import { type FoundPrice, findPrice, type PriceSubject } from "../../supabase/functions/_shared/scan/price.ts";

const DIR = "data/eval/";
const clientId = Deno.env.get("EBAY_CLIENT_ID"), clientSecret = Deno.env.get("EBAY_CLIENT_SECRET");
if (!clientId || !clientSecret) throw new Error("Set EBAY_CLIENT_ID and EBAY_CLIENT_SECRET.");

const METAL: Record<string, string> = {
  steel: "Stainless Steel", yellow_gold: "Yellow Gold", rose_gold: "Rose Gold", white_gold: "White Gold",
  platinum: "Platinum", titanium: "Titanium", ceramic: "Ceramic", bronze: "Bronze", resin: "Resin",
};
const DIAL: Record<string, string> = {
  grey: "Gray", cream: "Cream|Ivory|Beige", white: "White", silver: "Silver", black: "Black", blue: "Blue", green: "Green",
  champagne: "Champagne|Gold", purple: "Purple", orange: "Orange", red: "Red", brown: "Brown", yellow: "Yellow", pink: "Pink", salmon: "Salmon",
};
const ANY_DIAL = [...new Set(Object.values(DIAL).flatMap((v) => v.split("|")))].join("|");
// Each way, with the searches it falls back to when too few listings are left.
const WAYS = [["today", [0]], ["metal", [1, 0]], ["metal+dial", [2, 1, 0]], ["dial", [3, 0]], ["any dial", [4, 0]]] as const;
const PRECIOUS = new Set(["yellow_gold", "rose_gold", "white_gold", "platinum"]);

const priced = (subject: PriceSubject, aspects: string[]): Promise<FoundPrice> =>
  findPrice(subject, {
    model: "none",
    openaiKey: "unused",
    ebay: {
      clientId,
      clientSecret,
      fetchFn: (url, init) => {
        const u = new URL(String(url));
        if (aspects.length && u.pathname.endsWith("/item_summary/search")) {
          u.searchParams.set("aspect_filter", ["categoryId:31387", ...aspects].join(","));
        }
        return fetch(u, init);
      },
    },
  }, 0);

const lines = async (f: string) => (await Deno.readTextFile(DIR + f)).trim().split("\n").map((l) => JSON.parse(l));
const usd = (c: number) => `$${Math.round(c / 100)}`;
const rows: { group: string; precious: boolean; truth: number; ways: { value: number; low: number; high: number; used: number }[] }[] = [];
const seen = new Set<string>();
let noTruth = 0, noTypical = 0;
for (const [group, labels, saved] of [
  ["tuning", "labels.json", "phone-all"], ["tuning", "fresh.json", "phone-fresh"], ["held", "held-versions.json", "phone-held"],
] as const) {
  const read = new Map((await lines(`${saved}-gpt-6.1-terra.jsonl`)).filter((r) => r.run === 1 && r.traits).map((r) => [r.file, r.traits]));
  for (const label of JSON.parse(await Deno.readTextFile(DIR + labels))) {
    const traits = read.get(label.file);
    if (label.skip || !label.reference || !traits?.model_family || seen.has(label.brand + label.reference)) continue;
    seen.add(label.brand + label.reference);
    const base: PriceSubject = { brand: label.brand, name: traits.model_family, case_material: traits.case_material };
    const metal = METAL[traits.case_material] ? [`Case Material:{${METAL[traits.case_material]}}`] : [];
    const dial = DIAL[traits.dial_color] ? [`Dial Color:{${DIAL[traits.dial_color]}}`] : [];
    const [one, ...wide] = await Promise.all([
      priced({ ...base, reference: label.reference }, []),
      ...[[], metal, [...metal, ...dial], dial, dial.length ? [`Dial Color:{${ANY_DIAL}}`] : []]
        .map((aspects) => priced({ ...base, isBroad: true }, aspects)),
    ]);
    if (!one!.estimate) { noTruth++; continue; }
    if (!wide[0]!.estimate) { noTypical++; continue; }
    const ways = WAYS.map(([, tries]) => {
      const used = tries.find((i) => wide[i]!.estimate)!;
      const e = wide[used]!.estimate!;
      return { value: e.value_cents, low: e.low_cents, high: e.high_cents, used };
    });
    rows.push({ group, precious: PRECIOUS.has(traits.case_material), truth: one!.estimate.value_cents, ways });
    console.log(`${label.brand} ${base.name} ${label.reference} [${traits.case_material}, ${traits.dial_color}] true ${usd(one!.estimate.value_cents)} | ${ways.map((w) => `${usd(w.low)}-${usd(w.value)}-${usd(w.high)}`).join(" | ")}`);
  }
}
const median = (xs: number[]) => xs.sort((a, b) => a - b)[Math.floor(xs.length / 2)] ?? NaN;
console.log(`\nwatches ${seen.size}, no version price ${noTruth}, no typical price ${noTypical}, compared ${rows.length}`);
for (const [name, set] of [
  ["all", rows], ["tuning", rows.filter((r) => r.group === "tuning")], ["held", rows.filter((r) => r.group === "held")], ["precious", rows.filter((r) => r.precious)],
] as const) {
  WAYS.forEach(([way], i) => {
    const of = (f: (r: typeof rows[number], w: typeof rows[number]["ways"][number]) => boolean) => set.filter((r) => f(r, r.ways[i]!)).length;
    const err = median(set.map((r) => Math.abs(r.ways[i]!.value / r.truth - 1)));
    console.log(`${name.padEnd(8)} ${way.padEnd(10)} within 25% ${of((r, w) => Math.abs(w.value / r.truth - 1) <= .25)}/${set.length}, inside range ${of((r, w) => r.truth >= w.low && r.truth <= w.high)}/${set.length}, too low ${of((r, w) => w.value < r.truth * .75)}, too high ${of((r, w) => w.value > r.truth * 1.25)}, median error ${Math.round(err * 100)}%, range width ${median(set.map((r) => r.ways[i]!.high / r.ways[i]!.low)).toFixed(1)}x`);
  });
}

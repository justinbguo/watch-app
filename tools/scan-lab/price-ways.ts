// The price rules that price-lab.ts compares. Reloaded on every request.
import { findPrice, type Listing, priceFrom, type PriceSubject } from "../../supabase/functions/_shared/scan/price.ts";
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";
import type { Case, Item } from "./price-lab.ts";

export interface Guess { value: number; low: number; high: number }
const BAD = /\b(for parts|parts only|not working|for repair|(box|dial|case|strap|band|bracelet|movement|manual) only|homage|replica)\b/i;
const PRECIOUS = /\b(9|10|14|18)\s?(k|kt|ct)\b|\bsolid gold\b|\bplatinum\b/i;
export const listings = (c: Case, items: Item[]): Listing[] => items.filter((i) => i.condition !== 7000 && !BAD.test(i.title) && !(c.traits.case_material === "steel" && PRECIOUS.test(i.title)))
  .map((i) => ({ url: i.url, title: i.title, price: i.price, currency: i.currency, seller: i.seller, condition: !i.condition ? "unknown" : i.condition < 2000 ? "new" : "used" }));
const subject = (c: Case): PriceSubject => ({ brand: c.label.brand, name: c.name, case_material: c.traits.case_material, isBroad: true });
export const price = (c: Case, items: Item[], s: PriceSubject = subject(c)): Guess | null => {
  const ls = listings(c, items), e = priceFrom(s, ls, ls.map((l) => l.url)).estimate;
  return e && { value: e.value_cents, low: e.low_cents, high: e.high_cents };
};
const first = (...g: (() => Guess | null)[]) => { for (const f of g) { const r = f(); if (r) return r; } return null; };
const top = (n: string) => (c: Case) => c.pools[n]?.slice(0, 50) ?? [];

export const today = (c: Case) => price(c, top("broad")(c));
export const both = (c: Case) => first(() => price(c, top("both")(c)), () => price(c, top("metal")(c)), () => today(c));
const both200 = (c: Case) => first(() => price(c, c.pools.both!), () => price(c, c.pools.metal!), () => price(c, c.pools.broad!));
const image = (c: Case) => first(() => price(c, c.image), () => both(c));
const imageUnion = (c: Case) => first(() => price(c, [...c.image, ...top("both")(c)]), () => both(c));
const imageTop = (n: number) => (c: Case) => first(() => price(c, c.image.slice(0, n)), () => both(c));
const refPrice = (c: Case, i: number) => c.traits.optional_candidate_refs[i] ? price(c, c.pools[`ref${i}`] ?? [], { ...subject(c), isBroad: false, reference: c.traits.optional_candidate_refs[i] }) : null;
const guessRef = (c: Case) => first(() => refPrice(c, 0), () => both(c));
const refs3 = (c: Case) => {
  const g = [0, 1, 2].flatMap((i) => refPrice(c, i) ?? []);
  if (!g.length) return both(c);
  return { value: Math.exp(g.reduce((t, x) => t + Math.log(x.value), 0) / g.length), low: Math.min(...g.map((x) => x.low)), high: Math.max(...g.map((x) => x.high)) };
};
const blend = (...fs: ((c: Case) => Guess | null)[]) => (c: Case) => {
  const g = fs.flatMap((f) => f(c) ?? []).sort((a, b) => a.value - b.value);
  if (!g.length) return null;
  const mid = g.length % 2 ? g[g.length >> 1]!.value : Math.sqrt(g[g.length / 2]!.value * g[g.length / 2 - 1]!.value);
  return { value: mid, low: Math.min(...g.map((x) => x.low)), high: Math.max(...g.map((x) => x.high)) };
};
const sellersOf = (c: Case, ref: string, items: Item[]) => new Set(items.filter((i) => namesReference(ref, i.title)).map((i) => i.seller)).size;
const text = (c: Case) => [...c.pools.both!, ...c.pools.metal!, ...c.pools.dial!, ...c.pools.broad!, ...c.pools.variant!];
/** The guess is used only when enough sellers in independent results print it. */
const confirmed = (n: number, where: (c: Case) => Item[], back: (c: Case) => Guess | null) => (c: Case) => {
  const i = c.traits.optional_candidate_refs.slice(0, 3).findIndex((r) => sellersOf(c, r, where(c)) >= n);
  return first(() => i >= 0 ? refPrice(c, i) : null, () => back(c));
};
const img = (c: Case) => c.image;
/** Widens a one-version range by what the model's other versions cost, because the version is a guess. */
const wide = (f: (c: Case) => Guess | null, by: number) => (c: Case) => { const g = f(c); return g && { value: g.value, low: Math.min(g.low, g.value / by), high: Math.max(g.high, g.value * by) }; };
const between = (f: (c: Case) => Guess | null, o: (c: Case) => Guess | null, w: number) => (c: Case) => {
  const a = f(c), b = o(c); if (!a || !b) return a ?? b;
  return { value: Math.exp(Math.log(a.value) * w + Math.log(b.value) * (1 - w)), low: Math.min(a.low, a.value * .8), high: Math.max(a.high, a.value * 1.25) };
};
export const WAYS: Record<string, (c: Case) => Guess | null> = {
  today, both, guessRef, refs3, image20: imageTop(20),
  "guess ok by text1": confirmed(1, text, both), "guess ok by text2": confirmed(2, text, both), "guess ok by text3": confirmed(3, text, both),
  "guess ok by img1": confirmed(1, img, imageTop(20)), "guess ok by img2": confirmed(2, img, imageTop(20)), "guess ok by img3": confirmed(3, img, imageTop(20)),
  "ok img2, wide 1.25": wide(confirmed(2, img, imageTop(20)), 1.25), "ok img2, wide 1.4": wide(confirmed(2, img, imageTop(20)), 1.4),
  "ok text1, wide 1.25": wide(confirmed(1, text, both), 1.25), "ok text1, wide 1.4": wide(confirmed(1, text, both), 1.4),
  "refs3 wide 1.4": wide(refs3, 1.4), "guess.75+both": between(guessRef, both, .75), "guess.75+img20": between(guessRef, imageTop(20), .75), "guess.5+img20": between(guessRef, imageTop(20), .5),
};
const med = (xs: number[]) => xs.sort((a, b) => a - b)[xs.length >> 1] ?? NaN;
export const err = (c: Case, g: Guess | null) => g ? Math.min(Math.log(10), Math.abs(Math.log(g.value / c.truth.estimate!.value_cents))) : Math.log(10);
/** Share of resampled sets where b beats a, with the 90% interval of the gain. */
export function boot(gain: number[]): string {
  const means: number[] = []; let seed = 7;
  const rand = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < 4000; i++) { let t = 0; for (let j = 0; j < gain.length; j++) t += gain[Math.floor(rand() * gain.length)]!; means.push(t / gain.length); }
  means.sort((a, b) => a - b);
  return `[${(means[200]! * 100).toFixed(1)}, ${(means[3800]! * 100).toFixed(1)}]`;
}
export function table(cases: Case[], ways: Record<string, (c: Case) => Guess | null>, base = "both"): string {
  const out: string[] = [], g = Object.fromEntries(Object.entries(ways).map(([k, f]) => [k, cases.map(f)]));
  for (const [k, gs] of Object.entries(g)) {
    const t = (i: number) => cases[i]!.truth.estimate!.value_cents, near = gs.map((x, i) => x && Math.abs(x.value / t(i) - 1) <= .25 ? 1 : 0), inside = gs.map((x, i) => x && t(i) >= x.low && t(i) <= x.high ? 1 : 0);
    const sum = (xs: number[]) => xs.reduce((a, b) => a + b, 0);
    const bn = g[base]!.map((x, i) => x && Math.abs(x.value / t(i) - 1) <= .25 ? 1 : 0);
    out.push(`${k.padEnd(18)} within 25% ${sum(near)}/${gs.length} | in range ${sum(inside)} | none ${gs.filter((x) => !x).length} | low ${gs.filter((x, i) => x && x.value < t(i) * .75).length} high ${gs.filter((x, i) => x && x.value > t(i) * 1.25).length} | median err ${Math.round(med(gs.map((x, i) => x ? Math.abs(x.value / t(i) - 1) : 9)) * 100)}% | width ${med(gs.flatMap((x) => x ? [x.high / x.low] : [])).toFixed(1)}x | vs ${base}: within ${boot(near.map((x, i) => x - bn[i]!))} log-err gain ${boot(gs.map((x, i) => err(cases[i]!, g[base]![i]!) - err(cases[i]!, x)))}`);
  }
  return out.join("\n");
}
type Tools = { search: (q: string, aspects?: string[]) => Promise<unknown>; items: (r: unknown) => Item[] };
/** CV2010.BA0794 is CV2010 on a bracelet, and 5650G-001 is 5650G. */
const stem = (r: string) => r.replace(/[.\-\/ ](?=[^.\-\/ ]*$).*$/, "");
const saved: Record<string, Item[]> = {};
const get = async (t: Tools, q: string, aspects: string[] = []) => saved[q + aspects] ??= t.items(await t.search(q, aspects));
const byRef = (c: Case, ref: string, items: Item[]) => price(c, items, { ...subject(c), isBroad: false, reference: ref });
export async function run(cases: Case[], t: Tools): Promise<string> {
  const lines: string[] = [], extra = new Map<Case, Record<string, Guess | null>>();
  const QUESTIONS = ["Movement", "Case Size", "Department", "Year Manufactured", "Band Material"];
  const covered: Record<string, number> = {};
  await Promise.all(Array.from({ length: 6 }, async (_, w) => {
    for (let i = w; i < cases.length; i += 6) {
      const c = cases[i]!, g: Record<string, Guess | null> = {}, q = `${c.label.brand}`, r0 = c.traits.optional_candidate_refs[0];
      extra.set(c, g);
      const s = r0 ? stem(r0) : "";
      g.stem = s && s !== r0 && s.replace(/\D/g, "").length >= 3 ? byRef(c, s, await get(t, `${q} ${s}`)) : null;
      for (const name of QUESTIONS) {
        const answer = c.trueFacts[name];
        if (!answer || /[{}|,]/.test(answer)) continue;
        covered[name] = (covered[name] ?? 0) + 1;
        const f = [`${name}:{${answer}}`];
        const same = r0 ? byRef(c, r0, await get(t, `${q} ${r0}`, f)) : null;
        g[name] = same ?? price(c, await get(t, `${q} ${c.name}`, [...f, ...(METAL[c.traits.case_material] ? [`Case Material:{${METAL[c.traits.case_material]}}`] : []), ...(DIAL[c.traits.dial_color] ? [`Dial Color:{${DIAL[c.traits.dial_color]}}`] : [])]));
      }
    }
  }));
  const ebay = { clientId: Deno.env.get("EBAY_CLIENT_ID")!, clientSecret: Deno.env.get("EBAY_CLIENT_SECRET")! }, times: number[] = [];
  for (const c of cases) {
    const start = performance.now(), t = c.traits;
    const { estimate: e } = await findPrice({ ...subject(c), dial_color: t.dial_color, guesses: t.optional_candidate_refs.slice(0, 3) }, { model: "none", openaiKey: "unused", ebay }, 0);
    times.push(performance.now() - start);
    extra.get(c)!.server = e && { value: e.value_cents, low: e.low_cents, high: e.high_cents };
  }
  times.sort((a, b) => a - b);
  lines.push(`server price time: median ${Math.round(times[times.length >> 1]!)} ms, slowest 5% ${Math.round(times[Math.floor(times.length * .95)]!)} ms`);
  const x = (n: string) => (c: Case) => extra.get(c)![n] ?? null;
  const QS = Object.fromEntries(QUESTIONS.map((n) => [`ask ${n}`, (c: Case) => first(() => x(n)(c), () => guessRef(c))]));
  const ways = {
    today, both, guessRef, "server, live": x("server"), "guess, then stem": (c: Case) => first(() => refPrice(c, 0), () => x("stem")(c), () => refPrice(c, 1), () => refPrice(c, 2), () => both(c)),
    "stem first": (c: Case) => first(() => x("stem")(c), () => refPrice(c, 0), () => refPrice(c, 1), () => refPrice(c, 2), () => both(c)),
    ...QS,
  };
  lines.push(`answers known: ${JSON.stringify(covered)}`, table(cases, ways, "guessRef"));
  const near = (c: Case, g: Guess | null) => g && Math.abs(g.value / c.truth.estimate!.value_cents - 1) <= .25;
  const split = (n: string, f: (c: Case) => boolean) => { const y = cases.filter(f), z = cases.filter((c) => !f(c)); lines.push(`${n}: yes ${y.filter((c) => near(c, guessRef(c))).length}/${y.length}, no ${z.filter((c) => near(c, guessRef(c))).length}/${z.length}`); };
  const g0 = (c: Case) => c.traits.optional_candidate_refs[0] ?? "";
  split("guess priced itself", (c) => Boolean(refPrice(c, 0)));
  split("guess seen in lookalikes", (c) => Boolean(g0(c)) && sellersOf(c, g0(c), c.image) >= 2);
  split("guess price near metal+dial price (1.5x)", (c) => { const a = refPrice(c, 0), b = both(c); return Boolean(a && b && Math.max(a.value / b.value, b.value / a.value) < 1.5); });
  split("guess price near lookalike price (1.3x)", (c) => { const a = refPrice(c, 0), b = imageTop(20)(c); return Boolean(a && b && Math.max(a.value / b.value, b.value / a.value) < 1.3); });
  split("only one or two guesses", (c) => c.traits.optional_candidate_refs.length > 0 && c.traits.optional_candidate_refs.length <= 2);
  return lines.join("\n");
}
const METAL: Record<string, string> = { steel: "Stainless Steel", yellow_gold: "Yellow Gold", rose_gold: "Rose Gold", white_gold: "White Gold", platinum: "Platinum", titanium: "Titanium", ceramic: "Ceramic", bronze: "Bronze", resin: "Resin" };
const DIAL: Record<string, string> = { grey: "Gray", cream: "Cream|Ivory|Beige", white: "White", silver: "Silver", black: "Black", blue: "Blue", green: "Green", champagne: "Champagne|Gold", purple: "Purple", orange: "Orange", red: "Red", brown: "Brown", yellow: "Yellow", pink: "Pink", salmon: "Salmon" };

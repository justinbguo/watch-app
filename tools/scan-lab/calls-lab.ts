// env -u EBAY_CLIENT_ID -u EBAY_CLIENT_SECRET deno run --env-file=../../.env --allow-env --allow-read=data --allow-net=api.ebay.com calls-lab.ts
// Counts the eBay calls each search plan needs, and scores its prices, on the same listings. Run final.ts --studied first.
// Listings stay in memory and are gone when it ends. One run took 377 eBay calls.
import { ebayListings } from "../../supabase/functions/_shared/scan/ebay.ts";
import { guessesFor, type Listing, priceFrom, type PriceSubject } from "../../supabase/functions/_shared/scan/price.ts";
import type { Estimate } from "../../supabase/functions/_shared/scan/types.ts";
import type { Result } from "./bench.ts";
import { boot } from "./price-ways.ts";

const clientId = Deno.env.get("EBAY_CLIENT_ID")!, clientSecret = Deno.env.get("EBAY_CLIENT_SECRET")!;
const pages = new Map<string, Promise<unknown>>();
let sent = 0;
/** One full page per search. A plan that asks for fewer listings gets the first ones of the same page. */
const fetchFor = (size: number, asked: Set<string>) => (async (input: string, init?: RequestInit) => {
  if (!input.includes("/item_summary/search")) return await fetch(input, init);
  const url = new URL(input);
  url.searchParams.set("limit", "200");
  asked.add(url.href);
  if (!pages.has(url.href)) {
    pages.set(url.href, (async () => {
      for (let attempt = 0; attempt < 3; attempt++) {
        sent++;
        const r = await fetch(url, init);
        if (r.ok) return await r.json();
        await r.body?.cancel();
        if (r.status === 429) throw new Error("eBay has no calls left. Nothing was scored.");
        await new Promise((done) => setTimeout(done, 1000));
      }
      throw new Error("eBay did not answer. Nothing was scored.");
    })());
  }
  const page = await pages.get(url.href) as { itemSummaries?: unknown[] };
  return Response.json({ itemSummaries: (page.itemSummaries ?? []).slice(0, size) });
}) as typeof fetch;

const round = (c: number) => Math.round(c / 500) * 500;
const similar = (e: Estimate | null): Estimate | null =>
  e && { ...e, basis: "model", low_cents: Math.min(e.low_cents, round(e.value_cents / 1.25)), high_cents: Math.max(e.high_cents, round(e.value_cents * 1.25)) };
type Search = (s: PriceSubject, isFiltered?: boolean) => Promise<Listing[]>;
const priced = (s: PriceSubject, ls: Listing[]) => priceFrom(s, ls, ls.map((l) => l.url)).estimate;
const version = (s: PriceSubject, reference: string): PriceSubject => ({ ...s, reference, isBroad: false });
const noDial = (s: PriceSubject): PriceSubject => ({ ...s, dial_color: undefined });

/** Later steps ask only when no earlier one gives a price. */
async function firstPrice(...steps: (() => Promise<Estimate | null>)[]) {
  for (const step of steps) { const e = await step(); if (e) return e; }
  return null;
}
const PLANS: Record<string, { size: number; run: (s: PriceSubject, search: Search) => Promise<Estimate | null> }> = {
  "now": {
    size: 50, run: async (s, search) => {
      const [first, ...rest] = guessesFor(s);
      const ask = async (g: string) => similar(priced(version(s, g), await search(version(s, g))));
      const one = first ? await ask(first) : null;
      if (one) return one;
      const others = (await Promise.all(rest.map(ask))).find(Boolean);
      if (others) return others;
      return (await Promise.all([[s, true], [noDial(s), true], [s, false]].map(async ([x, f]) => priced(s, await search(x as PriceSubject, f as boolean))))).find(Boolean) ?? null;
    },
  },
  ...Object.fromEntries([50, 200].map((size) => [`one at a time, ${size}`, {
    size, run: (s: PriceSubject, search: Search) => firstPrice(
      ...guessesFor(s).map((g) => async () => similar(priced(version(s, g), await search(version(s, g))))),
      async () => priced(s, await search(s, true)), async () => priced(s, await search(noDial(s), true)), async () => priced(s, await search(s)),
    ),
  }])),
  "guess, then one model page": {
    size: 200, run: async (s, search) => {
      const [first, ...rest] = guessesFor(s);
      const one = first ? similar(priced(version(s, first), await search(version(s, first)))) : null;
      if (one) return one;
      const look = await search(s, true);
      for (const g of rest) { const e = similar(priced(version(s, g), look)); if (e) return e; }
      return priced(s, look) ?? priced(s, await search(s));
    },
  },
  "guess, others, one look page": {
    size: 200, run: (s, search) => firstPrice(
      ...guessesFor(s).slice(0, 2).map((g) => async () => similar(priced(version(s, g), await search(version(s, g))))),
      async () => priced(s, await search(s, true)), async () => priced(s, await search(s)),
    ),
  },
  "model page first": {
    size: 200, run: async (s, search) => {
      const all = await search(s), guesses = guessesFor(s);
      for (const g of guesses.slice(0, 1)) { const e = similar(priced(version(s, g), all)); if (e) return e; }
      const one = guesses[0] ? similar(priced(version(s, guesses[0]), await search(version(s, guesses[0])))) : null;
      if (one) return one;
      for (const g of guesses.slice(1)) { const e = similar(priced(version(s, g), all)); if (e) return e; }
      return priced(s, await search(s, true)) ?? priced(s, all);
    },
  },
};

const rows: { label: { file: string; brand: string; models: string[]; reference: string }; result: Result }[] = JSON.parse(await Deno.readTextFile("data/eval/final-studied.json"));
const searchWith = (size: number, asked: Set<string>): Search => (s, isFiltered) => ebayListings(s, { clientId, clientSecret, fetchFn: fetchFor(size, asked) }, isFiltered);
const jobs = rows.flatMap(({ label, result: { match: m, traits: t } }) => {
  const [brand, name] = m.kind === "sure" ? [m.model.brand, m.model.name] : m.kind === "choose" ? [t.brand, m.options[0]!.model] : m.kind === "unlisted" ? [m.brand, m.name] : ["", ""];
  return name ? [{ label, subject: { brand, name, case_material: t.case_material, dial_color: t.dial_color, isBroad: true, guesses: t.optional_candidate_refs.slice(0, 3) } as PriceSubject }] : [];
});
interface Score { calls: number; priced: number; near: number | null; inside: number | null }
const scores: Record<string, Score[]> = Object.fromEntries(Object.keys(PLANS).map((n) => [n, []]));
await Promise.all(Array.from({ length: 5 }, async () => {
  for (let j = jobs.shift(); j; j = jobs.shift()) {
    const { label, subject } = j, exact = version({ ...subject, brand: label.brand, name: label.models[0] ?? subject.name }, label.reference);
    const truth = priced(exact, await searchWith(50, new Set())(exact));
    for (const [name, plan] of Object.entries(PLANS)) {
      const asked = new Set<string>(), e = await plan.run(subject, searchWith(plan.size, asked));
      const isBoth = Boolean(e && truth);
      scores[name]!.push({
        calls: asked.size, priced: e ? 1 : 0,
        near: truth ? (isBoth && Math.abs(e!.value_cents / truth.value_cents - 1) <= .25 ? 1 : 0) : null,
        inside: truth ? (isBoth && truth.value_cents >= e!.low_cents && truth.value_cents <= e!.high_cents ? 1 : 0) : null,
      });
    }
  }
}));

const sum = (xs: number[]) => xs.reduce((a, b) => a + b, 0), known = (xs: (number | null)[]) => xs.filter((x) => x !== null);
const base = scores.now!;
console.log(`eBay calls sent ${sent}. Asking prices, not sold prices.`);
for (const [name, r] of Object.entries(scores)) {
  const near = known(r.map((x) => x.near)), inside = known(r.map((x) => x.inside)), most = Math.max(...r.map((x) => x.calls));
  const change = boot(near.map((x, i) => x - known(base.map((b) => b.near))[i]!));
  console.log(`${name.padEnd(30)} calls ${(sum(r.map((x) => x.calls)) / r.length).toFixed(2)} each, most ${most} | priced ${sum(r.map((x) => x.priced))}/${r.length} | within 25% ${sum(near)}/${near.length} ${change} | in range ${sum(inside)}/${inside.length} | by calls ${Array.from({ length: most }, (_, i) => r.filter((x) => x.calls === i + 1).length).join(" ")}`);
}

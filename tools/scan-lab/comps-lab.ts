// env -u EBAY_CLIENT_ID -u EBAY_CLIENT_SECRET deno run --env-file=../../.env --allow-env --allow-read --allow-net=api.ebay.com comps-lab.ts [other price.ts ...]
// Asks whether the eBay listings behind each price are the right model, using the server's own price code on saved scans.
// Pass more copies of price.ts to score them on the same listings. Listings stay in memory: only counts, model names and references are printed.
import { matchModel, modelOfReference, nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import type { Checked, FoundPrice, PriceConfig, PriceSubject } from "../../supabase/functions/_shared/scan/price.ts";
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";
import { editionIn } from "../../supabase/functions/_shared/scan/looks.ts";
import type { CanonicalModel, Match, Traits } from "../../supabase/functions/_shared/scan/types.ts";
import { type BenchLabel, knownList, labelsOf, savedAnswers, savedPath } from "./bench.ts";

type Find = (s: PriceSubject, c: PriceConfig, maxSearches: number) => Promise<FoundPrice>;
const LIVE = "../../supabase/functions/_shared/scan/price.ts";
const rules: [string, Find][] = await Promise.all([LIVE, ...Deno.args].map(async (p) => [p === LIVE ? "live" : p.split("/").pop()!, (await import(p === LIVE ? p : `file://${await Deno.realPath(p)}`)).findPrice] as [string, Find]));

const known = knownList();
// Rules under test may need the list of models.
(globalThis as unknown as { MODELS: unknown }).MODELS = known.models;
const pages = new Map<string, Promise<unknown>>();
let sent = 0;
/** Each search is sent once, so every set of rules sees the same listings. */
const fetchFn = (async (input: string, init?: RequestInit) => {
  if (!String(input).includes("/item_summary/search")) return await fetch(input, init);
  if (!pages.has(input)) {
    pages.set(input, (async () => {
      for (let attempt = 0; attempt < 3; attempt++) {
        sent++;
        const r = await fetch(input, { ...init, signal: AbortSignal.timeout(15_000) }).catch(() => null);
        if (r?.ok) return await r.json();
        await r?.body?.cancel();
        if (r?.status === 429) break;
        await new Promise((done) => setTimeout(done, 1000));
      }
      return null;
    })());
  }
  const page = await pages.get(input);
  return page ? Response.json(page) : new Response(null, { status: 503 });
}) as typeof fetch;
const config: PriceConfig = { model: "none", openaiKey: "unused", ebay: { clientId: Deno.env.get("EBAY_CLIENT_ID")!, clientSecret: Deno.env.get("EBAY_CLIENT_SECRET")!, fetchFn } };

/** Same as `priceSubject` in scan_store.ts, which needs Supabase and so cannot load here. Keep the two alike. */
function subjectOf(match: Match, t: Traits, model: CanonicalModel | null): PriceSubject | null {
  const named = match.kind === "unlisted" ? match.name ? match : null : model, edition = editionIn([t.variant, t.model_family, ...t.visible_dial_text]);
  return named && {
    brand: named.brand, name: named.name, case_material: t.case_material, isBroad: true, dial_color: t.dial_color,
    guesses: t.optional_candidate_refs.slice(0, 3), ...(edition && { edition }),
  };
}

interface Case { id: string; label: BenchLabel; traits: Traits }
const cases: Case[] = [], seen = new Set<string>();
const versions = new Map((JSON.parse(await Deno.readTextFile("data/eval/held-versions.json")) as BenchLabel[]).map((l) => [l.file, l.reference]));
for (const set of ["labels", "fresh", "held", "practice"]) {
  const saved = await savedAnswers(savedPath(set, "gpt-6.2-sol"));
  for (const l of await labelsOf(set, known)) {
    const label = set === "held" ? { ...l, reference: versions.get(l.file) ?? "" } : l, read = saved.find((r) => r.file === l.file);
    const key = `${label.brand} ${label.reference || label.models[0]}`;
    if (!read || !label.models.length || seen.has(key)) continue;
    seen.add(key);
    cases.push({ id: `${set}/${l.file}`, label, traits: read.traits });
  }
}
// The owner's own staging scans, in the same shape. The model was checked by hand.
for (const c of JSON.parse(await Deno.readTextFile("data/eval/my-scans.json").catch(() => "[]")) as Case[]) cases.push({ ...c, id: `mine/${c.id}` });

const plain = (s: string) => ` ${(s.toLowerCase().match(/[a-z0-9]+/g) ?? []).join(" ")} `;
const isWithin = (a: string, b: string) => plain(a).includes(plain(b)) || plain(b).includes(plain(a));
const isRightName = (label: BenchLabel, name: string) => label.models.some((m) => isWithin(m, name));
type Verdict = { kind: "right" | "wrong" | "unclear"; said: string; isVersion: boolean | null };
/** Judged apart from the price rules: by the model the title names, then by the model its reference belongs to. */
function judge(label: BenchLabel, title: string): Verdict {
  const codes = (title.match(/[A-Za-z0-9][A-Za-z0-9.\/-]*\d[A-Za-z0-9.\/-]*/g) ?? []).filter((w) => /\d{3}/.test(w) && !/^(19|20)\d\d$/.test(w) && !/^\d+(mm|m)$/i.test(w));
  const isVersion = label.reference ? namesReference(label.reference, title) ? true : codes.length ? false : null : null;
  if (isVersion) return { kind: "right", said: label.models[0]!, isVersion };
  const byRef = codes.flatMap((w) => modelOfReference(label.brand, w, known.models, known.refs) ?? []);
  const named = nameModel(label.brand, title, known.models);
  if (byRef.length && !byRef.some((m) => isRightName(label, m.name))) return { kind: "wrong", said: byRef[0]!.name, isVersion };
  if (label.models.some((m) => plain(title).replaceAll(" ", "").includes(plain(m).replaceAll(" ", ""))) || byRef.length || (named && isRightName(label, named.name))) return { kind: "right", said: label.models[0]!, isVersion };
  return named ? { kind: "wrong", said: named.name, isVersion } : { kind: "unclear", said: "", isVersion };
}

interface Row { c: Case; name: string; isNameRight: boolean; shown: FoundPrice["estimate"]; truth: FoundPrice["estimate"]; truthCount: number; step: string; isGuess: boolean; verdicts: Verdict[] }
const all = new Map<string, Row[]>(rules.map(([n]) => [n, []]));
let failed = 0, noName = 0;
const queue = [...cases];
await Promise.all(Array.from({ length: 5 }, async () => {
  for (let c = queue.shift(); c; c = queue.shift()) {
    const match = matchModel(c.traits, known.models, known.refs);
    const model = match.kind === "sure" ? match.model : match.kind === "choose" ? known.models.find((m) => m.id === match.options[0]!.model_id)! : null;
    const subject = subjectOf(match, c.traits, model);
    if (!subject) { noName++; continue; }
    const { label } = c;
    // The live rules set the yardstick for every set of rules.
    const truth = label.reference ? await rules[0]![1]({ brand: label.brand, name: label.models[0]!, case_material: c.traits.case_material, reference: label.reference }, config, 0) : null;
    for (const [rule, find] of rules) {
      const found = await find(subject, config, 0);
      if (found.isIncomplete || truth?.isIncomplete) { failed++; continue; }
      const used = found.estimate ? found.checked.filter((x: Checked) => !x.dropped) : [], last = found.searches.at(-1);
      all.get(rule)!.push({
        c, name: subject.name, isNameRight: isRightName(label, subject.name), shown: found.estimate, truth: truth?.estimate ?? null, truthCount: truth?.listings.length ?? 0,
        step: last?.query ?? "", isGuess: last?.is_guess ?? false, verdicts: used.map((x: Checked) => judge(label, x.listing.title)),
      });
    }
  }
}));

const usd = (e: Row["shown"]) => e ? `$${Math.round(e.value_cents / 100).toLocaleString("en-US")}` : "none";
/** Whether the search that set the price asked for the true version. */
const isRightGuess = (r: Row) => {
  const ref = r.c.label.reference, asked = r.step.slice(r.c.traits.brand.length).trim();
  return Boolean(ref) && (namesReference(ref, asked) || namesReference(asked, ref));
};
const pct = (n: number, d: number) => `${n}/${d}${d ? ` (${Math.round(100 * n / d)}%)` : ""}`;
const wrongIn = (r: Row) => r.verdicts.filter((v) => v.kind === "wrong");
const off = (r: Row) => r.shown!.value_cents / r.truth!.value_cents - 1;
console.log(`scans ${cases.length}, no name to price ${noName}, eBay did not answer ${failed}, searches sent ${sent}. Asking prices, not sold prices.`);
for (const [rule, rows] of all) {
  const priced = rows.filter((r) => r.shown), both = priced.filter((r) => r.truth), vs = (rs: Row[]) => rs.flatMap((r) => r.verdicts);
  console.log(`\n== ${rule}: priced ${pct(priced.length, rows.length)}`);
  for (const [name, rs] of [["all", priced], ["priced from a guessed reference", priced.filter((r) => r.isGuess)], ["priced from the name", priced.filter((r) => !r.isGuess)], ["guessed the right version", priced.filter((r) => r.isGuess && isRightGuess(r))], ["guessed another version", priced.filter((r) => r.isGuess && r.c.label.reference && !isRightGuess(r))], ["scan named it right", priced.filter((r) => r.isNameRight)], ["scan named it wrong", priced.filter((r) => !r.isNameRight)]] as [string, Row[]][]) {
    const v = vs(rs), wrong = v.filter((x) => x.kind === "wrong").length, b = rs.filter((r) => r.truth);
    console.log(`${name.padEnd(32)} watches ${rs.length} | listings wrong model ${pct(wrong, v.length)}, unclear ${v.filter((x) => x.kind === "unclear").length} | watches mostly wrong ${rs.filter((r) => wrongIn(r).length > r.verdicts.length / 2).length} | same version ${pct(v.filter((x) => x.isVersion).length, v.filter((x) => x.isVersion !== null).length)} | within 25% ${pct(b.filter((r) => Math.abs(off(r)) <= .25).length, b.length)} | with 8+ true listings ${pct(b.filter((r) => r.truthCount >= 8 && Math.abs(off(r)) <= .25).length, b.filter((r) => r.truthCount >= 8).length)} | off by 2x ${b.filter((r) => off(r) >= 1 || off(r) <= -.5).length}`);
  }
  if (rule === "live") console.log("worst:");
  const badness = (r: Row) => Math.max(wrongIn(r).length / (r.verdicts.length || 1), r.truth ? Math.abs(Math.log(1 + off(r))) : 0);
  for (const r of [...priced].filter((r) => r.c.id.startsWith("mine/") || badness(r) > .3).sort((a, b) => badness(b) - badness(a)).slice(0, rule === "live" ? 60 : 0)) {
    const tally = new Map<string, number>();
    for (const v of wrongIn(r)) tally.set(v.said, (tally.get(v.said) ?? 0) + 1);
    console.log(`  ${r.c.id} | is ${r.c.label.brand} ${r.c.label.models[0]} ${r.c.label.reference} | scan said ${r.name}${r.isNameRight ? "" : " (WRONG)"} | ${usd(r.shown)} vs ${usd(r.truth)} | ${r.isGuess ? "guess" : "name"}: ${r.step} | used ${r.verdicts.length}, wrong ${[...tally].map(([n, k]) => `${n} x${k}`).join(", ") || 0}`);
  }
  const live = all.get("live")!;
  for (const r of rows) {
    const was = live.find((x) => x.c === r.c);
    if (was && was.shown?.value_cents !== r.shown?.value_cents) console.log(`  changed ${r.c.id} ${r.c.label.models[0]} ${r.c.label.reference}: ${usd(was.shown)} -> ${usd(r.shown)}, true version ${usd(r.truth)} from ${r.truthCount} | now ${r.step}`);
  }
  console.log(`no price: ${rows.filter((r) => !r.shown).map((r) => `${r.c.id} ${r.name}`).join("; ")}\nwith both prices ${both.length}`);
}

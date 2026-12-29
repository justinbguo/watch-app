// deno run --env-file=../../.env --allow-env --allow-read --allow-write=data/eval --allow-net=api.ebay.com image-eval.ts [held]
// Asks eBay's image search which reference a labeled photo shows. Sends the photos to eBay. Rules are in data/eval/RULES.md.
import { encodeBase64 } from "@std/encoding/base64";
import { sameBrand } from "../../supabase/functions/_shared/scan/models.ts";
import { type Lookalike, versionsOf } from "../../supabase/functions/_shared/scan/references.ts";

const DIR = "data/eval/", API = "https://api.ebay.com", MIN_SELLERS = 2;
const id = Deno.env.get("EBAY_CLIENT_ID"), secret = Deno.env.get("EBAY_CLIENT_SECRET");
if (!id || !secret) throw new Error("Set EBAY_CLIENT_ID and EBAY_CLIENT_SECRET.");

const compact = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, "");
const same = (a: string, b: string) => {
  const [short, long] = [compact(a), compact(b)].sort((x, y) => x.length - y.length) as [string, string];
  return short.length >= 4 && long.startsWith(short);
};
/** Words with 4 or more digits that are not a year, plus codes such as SBGR051. */
const referencesIn = (title: string) =>
  [...new Set((title.match(/[A-Za-z0-9][A-Za-z0-9.\/-]*[A-Za-z0-9]/g) ?? []).filter((w) => {
    const key = compact(w), digits = key.replace(/\D/g, "").length;
    return key.length >= 4 && key.length <= 20 && digits >= 3 && !/^(18|19|20)\d\d(s|-\d+)?$/.test(key) &&
      !/^\d+(\.\d+)?(mm|m|cm|k|kt|ct|atm|bar|ft|g)$/i.test(w) && !/^(19|20)\d\d[-\/]/.test(w);
  }))];

const auth = await fetch(`${API}/identity/v1/oauth2/token`, {
  method: "POST",
  headers: { authorization: `Basic ${btoa(`${id}:${secret}`)}`, "content-type": "application/x-www-form-urlencoded" },
  body: new URLSearchParams({ grant_type: "client_credentials", scope: `${API}/oauth/api_scope` }),
});
if (!auth.ok) throw new Error(`eBay token: ${auth.status}`);
const token = (await auth.json()).access_token;

const json = async (f: string) => JSON.parse(await Deno.readTextFile(DIR + f));
const readings = async (f: string) =>
  (await Deno.readTextFile(DIR + f)).trim().split("\n").map((l) => JSON.parse(l)).filter((r) => r.run === 1 && r.traits);
const jobs = [];
const isHeld = Deno.args[0] === "held";
for (const [labels, folder, saved] of isHeld ? [["held-versions.json", "phone-held/", "phone-held-gpt-6.1-terra.jsonl"]] as const : [
  ["labels.json", "phone-photos/", "phone-all-gpt-6.1-terra.jsonl"],
  ["fresh.json", "phone-fresh/", "phone-fresh-gpt-6.1-terra.jsonl"],
] as const) {
  const read = new Map((await readings(saved)).map((r) => [r.file, r.traits]));
  for (const label of await json(labels)) {
    const traits = read.get(label.file);
    if (!label.skip && label.reference && traits) jobs.push({ label, traits, path: DIR + folder + label.file });
  }
}

interface Result {
  file: string;
  brand: string;
  truth: string;
  ms: number;
  found: number;
  ofBrand: number;
  top: { ref: string; sellers: number }[];
  brandRead: boolean;
  /** Null when there was no candidate. */
  first: boolean | null;
  inTop: boolean;
  aiFirst: boolean | null;
  aiInTop: boolean;
  either: boolean;
  agree: boolean;
  /** The buttons the app would show, from the production code. */
  offered: boolean;
}
const rows: Result[] = [];
let failed = 0;
for (const { label, traits, path } of jobs) {
  const at = performance.now();
  const res = await fetch(`${API}/buy/browse/v1/item_summary/search_by_image?category_ids=31387&limit=50`, {
    method: "POST",
    headers: { authorization: `Bearer ${token}`, "content-type": "application/json", "x-ebay-c-marketplace-id": "EBAY_US" },
    body: JSON.stringify({ image: encodeBase64(await Deno.readFile(path)) }),
    signal: AbortSignal.timeout(30_000),
  }).catch(() => null);
  if (!res?.ok) {
    failed++;
    console.log(`FAILED ${label.file} ${res?.status ?? "no answer"}`);
    await res?.body?.cancel();
    continue;
  }
  const ms = Math.round(performance.now() - at);
  const items = (await res.json()).itemSummaries ?? [];
  const brand = compact(traits.brand);
  // deno-lint-ignore no-explicit-any
  const ours = items.filter((i: any) => brand && compact(i.title ?? "").includes(brand));
  const sellers = new Map<string, Set<string>>();
  for (const i of ours) {
    for (const r of referencesIn(i.title)) {
      const key = compact(r);
      sellers.set(key, (sellers.get(key) ?? new Set()).add(i.seller?.username ?? i.itemId));
    }
  }
  // deno-lint-ignore no-explicit-any
  const lookalikes: Lookalike[] = items.map((i: any) => ({ title: i.title ?? "", seller: i.seller?.username ?? i.itemId }));
  const model = { id: "read", brand: traits.brand, name: traits.model_family, aliases: [], rank: 1 as const };
  const versions = versionsOf(model, traits, [model], [], lookalikes).map((v) => v.reference!);
  const top = [...sellers].filter(([, s]) => s.size >= MIN_SELLERS).sort((a, b) => b[1].size - a[1].size)
    .slice(0, 3).map(([ref, s]) => ({ ref, sellers: s.size }));
  const truth = [label.reference, ...label.also ?? []];
  const isRight = (r: string) => truth.some((t) => same(t, r));
  const guesses: string[] = (traits.optional_candidate_refs ?? []).slice(0, 3);
  rows.push({
    file: label.file, brand: label.brand, truth: label.reference, ms, found: items.length, ofBrand: ours.length, top,
    brandRead: sameBrand(traits.brand, label.brand),
    first: top[0] ? isRight(top[0].ref) : null, inTop: top.some((t) => isRight(t.ref)),
    aiFirst: guesses[0] ? isRight(guesses[0]) : null, aiInTop: guesses.some(isRight),
    either: top.slice(0, 2).some((t) => isRight(t.ref)) || guesses.slice(0, 1).some(isRight),
    offered: versions.some(isRight),
    agree: Boolean(top[0] && guesses[0] && same(top[0].ref, guesses[0])),
  });
  const r = rows.at(-1)!;
  console.log(`${r.offered ? "OFFERED" : "missed "} [${versions.join(", ")}] ${r.inTop ? "yes" : "no "} ai:${r.aiInTop ? "yes" : "no "} ${label.file} ${label.brand} ${label.reference} | ${ours.length}/${items.length} | ${top.map((t) => `${t.ref}(${t.sellers})`).join(" ") || "none"} | ai ${guesses.join(" ")}`);
}
await Deno.writeTextFile(`${DIR}image-search${isHeld ? "-held" : ""}.json`, JSON.stringify(rows, null, 1));
const n = rows.length, count = (f: (r: typeof rows[number]) => unknown) => rows.filter(f).length;
const share = (a: number, b: number) => `${a}/${b} (${b ? Math.round(100 * a / b) : 0}%)`;
const agreed = rows.filter((r) => r.agree), ms = rows.map((r) => r.ms).sort((a, b) => a - b);
console.log(`\nphotos ${n}, failed calls ${failed}
image search: in top 3 ${share(count((r) => r.inTop), n)}, first right when it answers ${share(count((r) => r.first), count((r) => r.first !== null))}
AI guesses:   in top 3 ${share(count((r) => r.aiInTop), n)}, first right when it answers ${share(count((r) => r.aiFirst), count((r) => r.aiFirst !== null))}
three choices, 1 from AI and 2 from eBay: ${share(count((r) => r.either), n)}
offered by the production code: ${share(count((r) => r.offered), n)}
both agree on the first: ${share(agreed.filter((r) => r.first).length, agreed.length)} right
median time ${((ms[ms.length >> 1] ?? 0) / 1000).toFixed(1)} s`);

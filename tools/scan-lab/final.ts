// deno run --env-file=../../.env --allow-env --allow-read --allow-write=data --allow-net=openrouter.ai,api.openai.com,api.ebay.com final.ts --open-the-sealed-set
// Scores the finished scan and price on the sealed photos, once. The marks are in data/eval/RULES.md.
import { readPhoto, scanAiConfig } from "../../supabase/functions/_shared/ai.ts";
import { settle } from "../../supabase/functions/_shared/scan/agree.ts";
import { findPrice, type FoundPrice } from "../../supabase/functions/_shared/scan/price.ts";
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";
import { type BenchLabel, knownList, labelsOf, type Result, scoreRead, summary } from "./bench.ts";

const OUT = "data/eval/final.json";
if (Deno.args[0] !== "--open-the-sealed-set") throw new Error("This opens the sealed photos, which can be done once. Pass --open-the-sealed-set when the rules are final.");
if (await Deno.stat(OUT).then(() => true, () => false)) throw new Error("The sealed photos were already scored. A second score would not be blind.");
const id = Deno.env.get("EBAY_CLIENT_ID")!, secret = Deno.env.get("EBAY_CLIENT_SECRET")!;
const openrouterKey = Deno.env.get("OPENROUTER_API_KEY"), openaiKey = Deno.env.get("OPENAI_API_KEY");
const base = scanAiConfig(() => undefined);
const config = openrouterKey
  ? { ...base, model: `openai/${base.model}`, fallbackModel: `openai/${base.fallbackModel}`, openrouterKey, timeoutMs: 30_000 }
  : { ...base, openaiKey };
// Both accounts must answer first, or a refused call would spend the only run.
const ready = async () => {
  const token = await (await fetch("https://api.ebay.com/identity/v1/oauth2/token", {
    method: "POST", headers: { authorization: `Basic ${btoa(`${id}:${secret}`)}`, "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "client_credentials", scope: "https://api.ebay.com/oauth/api_scope" }),
  })).json();
  const shop = await fetch("https://api.ebay.com/buy/browse/v1/item_summary/search?q=watch&limit=1", { headers: { authorization: `Bearer ${token.access_token}` } });
  const aiUrl = openrouterKey ? "https://openrouter.ai/api/v1/chat/completions" : "https://api.openai.com/v1/chat/completions";
  const ai = await fetch(aiUrl, {
    method: "POST", headers: { authorization: `Bearer ${openrouterKey ?? openaiKey}`, "content-type": "application/json" },
    body: JSON.stringify({ model: config.model, messages: [{ role: "user", content: "Say ok" }] }),
  });
  await Promise.all([shop.body?.cancel(), ai.body?.cancel()]);
  if (!shop.ok || !ai.ok) throw new Error(`Not opened: eBay answered ${shop.status}, AI answered ${ai.status}.`);
};
await ready();

const known = knownList(), labels = await labelsOf("sealed", known), dir = "data/eval/phone-sealed/";
const text = JSON.parse(await Deno.readTextFile(`${dir}text.json`));
const price = { model: "none", openaiKey: "unused", ebay: { clientId: id, clientSecret: secret } };
interface Row { label: BenchLabel; result: Result | null; error?: string; guessRight: boolean | null; priceMs: number; shown: FoundPrice["estimate"]; truth: FoundPrice["estimate"] }
const rows: Row[] = [];
for (const label of labels) {
  const start = performance.now();
  try {
    const read = await readPhoto({ mime: "image/jpeg", bytes: await Deno.readFile(dir + label.file) }, text[label.file] ?? [], config);
    const ms = Math.round(performance.now() - start), { match, traits } = settle(read.strong, read.second, known.models, known.refs);
    const result = scoreRead(label, match, traits, ms, read.usd);
    const name = match.kind === "sure" ? match.model.name : match.kind === "choose" ? match.options[0]!.model : match.kind === "unlisted" ? match.name : "";
    const { case_material, dial_color, optional_candidate_refs: guesses } = traits, subject = { brand: traits.brand, name, case_material };
    const shown = name ? (await findPrice({ ...subject, dial_color, isBroad: true, guesses: guesses.slice(0, 3) }, price, 0)).estimate : null;
    const priceMs = Math.round(performance.now() - start);
    const truth = label.reference ? (await findPrice({ brand: label.brand, name: label.models[0] ?? name, case_material, reference: label.reference }, price, 0)).estimate : null;
    rows.push({ label, result, priceMs, shown, truth, guessRight: label.reference ? Boolean(guesses[0] && (namesReference(label.reference, guesses[0]) || namesReference(guesses[0], label.reference))) : null });
  } catch (e) {
    // A failed scan is a miss for the person holding the phone, so it stays in the count.
    rows.push({ label, result: null, error: e instanceof Error ? e.message : "failed", guessRight: null, priceMs: 0, shown: null, truth: null });
  }
}
await Deno.writeTextFile(OUT, JSON.stringify(rows, null, 1));
const done = rows.flatMap((r) => r.result ?? []), both = rows.filter((r) => r.shown && r.truth);
console.log(`failed scans ${rows.length - done.length} of ${rows.length}\n${summary(done)}`);
console.log(`confident and wrong name: ${done.filter((r) => r.sure && !r.right).map((r) => r.file).join(", ") || "none"}`);
console.log(`hidden version guess right ${rows.filter((r) => r.guessRight).length}/${rows.filter((r) => r.guessRight !== null).length}`);
const off = (r: Row) => r.shown!.value_cents / r.truth!.value_cents - 1, inside = (r: Row) => r.truth!.value_cents >= r.shown!.low_cents && r.truth!.value_cents <= r.shown!.high_cents;
console.log(`asking prices, not sold prices. Priced ${rows.filter((r) => r.shown).length}/${rows.length}. With a version price ${both.length}: within 25% ${both.filter((r) => Math.abs(off(r)) <= .25).length}, inside the range ${both.filter(inside).length}`);
console.log(`outside the range: ${both.filter((r) => !inside(r)).map((r) => `${r.label.file} ${Math.round(off(r) * 100)}%`).join(", ") || "none"}`);
const times = rows.filter((r) => r.priceMs).map((r) => r.priceMs).sort((a, b) => a - b);
console.log(`photo to price: median ${times[times.length >> 1]} ms, slowest 5% ${times[Math.floor(times.length * .95)]} ms, without the app's upload`);

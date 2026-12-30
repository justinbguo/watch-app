// deno run --env-file=../../.env --allow-env --allow-read --allow-write=data --allow-net=openrouter.ai,api.openai.com,api.ebay.com final.ts --open-the-sealed-set
// Scores the finished scan and price on the sealed photos, once. The marks are in data/eval/RULES.md.
import { readPhoto, scanAiConfig } from "../../supabase/functions/_shared/ai.ts";
import { matchModel } from "../../supabase/functions/_shared/scan/match.ts";
import { findPrice, type FoundPrice } from "../../supabase/functions/_shared/scan/price.ts";
import { AiError } from "../../supabase/functions/_shared/scan/read.ts";
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";
import { type BenchLabel, knownList, labelsOf, type Result, scoreRead, summary } from "./bench.ts";

const OUT = "data/eval/final.json", PARTIAL = "data/eval/final-partial.json";
/** What the app allows. A slower answer is a failed scan there, even when OpenRouter does give one. */
const APP_LIMIT_MS = 15_000;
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
interface Row { label: BenchLabel; result: Result; guessRight: boolean | null; priceMs: number; shown: FoundPrice["estimate"]; truth: FoundPrice["estimate"] }

/** Null when a provider was down. That says nothing about the scan, so the photo is asked again on the next run. */
async function score(label: BenchLabel): Promise<Row | null> {
  const photo = { mime: "image/jpeg", bytes: await Deno.readFile(dir + label.file) };
  for (let attempt = 0; attempt < 3; attempt++) {
    const start = performance.now();
    try {
      const read = await readPhoto(photo, text[label.file] ?? [], config), ms = Math.round(performance.now() - start);
      const { traits } = read, match = matchModel(traits, known.models, known.refs), result = scoreRead(label, match, traits, ms, read.usd);
      const [brand, name] = match.kind === "sure" ? [match.model.brand, match.model.name] : match.kind === "choose" ? [traits.brand, match.options[0]!.model] : match.kind === "unlisted" ? [match.brand, match.name] : ["", ""];
      const { case_material, dial_color, optional_candidate_refs: guesses } = traits;
      const shown = name ? await findPrice({ brand, name, case_material, dial_color, isBroad: true, guesses: guesses.slice(0, 3) }, price, 0) : null;
      const priceMs = Math.round(performance.now() - start);
      const truth = label.reference ? await findPrice({ brand: label.brand, name: label.models[0] ?? name, case_material, reference: label.reference }, price, 0) : null;
      if (shown?.isIncomplete || truth?.isIncomplete) return null;
      return {
        label, result, priceMs, shown: shown?.estimate ?? null, truth: truth?.estimate ?? null,
        guessRight: label.reference ? Boolean(guesses[0] && (namesReference(label.reference, guesses[0]) || namesReference(guesses[0], label.reference))) : null,
      };
    } catch (e) {
      if (!(e instanceof AiError)) throw e;
      await new Promise((r) => setTimeout(r, (attempt + 1) * 4000));
    }
  }
  return null;
}

// No score is shown until every photo has an answer, so a stopped run gives nothing away.
const rows: Row[] = JSON.parse(await Deno.readTextFile(PARTIAL).catch(() => "[]"));
for (const label of labels.filter((l) => !rows.some((r) => r.label.file === l.file))) {
  const row = await score(label);
  if (!row) continue;
  rows.push(row);
  await Deno.writeTextFile(PARTIAL, JSON.stringify(rows));
}
if (rows.length < labels.length) {
  console.log(`${labels.length - rows.length} of ${labels.length} photos got no answer from the AI or eBay. Nothing is scored yet. Run this again to ask only those.`);
  Deno.exit(1);
}
await Deno.rename(PARTIAL, OUT);
const done = rows.map((r) => r.result), both = rows.filter((r) => r.shown && r.truth);
console.log(`slower than the app allows ${done.filter((r) => r.ms > APP_LIMIT_MS).length} of ${rows.length}\n${summary(done)}`);
console.log(`confident and wrong name: ${done.filter((r) => r.sure && !r.right).map((r) => r.file).join(", ") || "none"}`);
console.log(`hidden version guess right ${rows.filter((r) => r.guessRight).length}/${rows.filter((r) => r.guessRight !== null).length}`);
const off = (r: Row) => r.shown!.value_cents / r.truth!.value_cents - 1, inside = (r: Row) => r.truth!.value_cents >= r.shown!.low_cents && r.truth!.value_cents <= r.shown!.high_cents;
console.log(`asking prices, not sold prices. Priced ${rows.filter((r) => r.shown).length}/${rows.length}. With a version price ${both.length}: within 25% ${both.filter((r) => Math.abs(off(r)) <= .25).length}, inside the range ${both.filter(inside).length}`);
console.log(`outside the range: ${both.filter((r) => !inside(r)).map((r) => `${r.label.file} ${Math.round(off(r) * 100)}%`).join(", ") || "none"}`);
const times = rows.filter((r) => r.priceMs).map((r) => r.priceMs).sort((a, b) => a - b);
console.log(`photo to price: median ${times[times.length >> 1]} ms, slowest 5% ${times[Math.floor(times.length * .95)]} ms, without the app's upload`);

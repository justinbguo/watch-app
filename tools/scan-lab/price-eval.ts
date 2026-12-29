// deno run --env-file=.env --allow-env --allow-write=data/eval --allow-net=api.openai.com price-eval.ts <model> [runs] [first|fresh]
// Prices 20 watches with the server's own lookup. Costs money. Rules are in data/eval/RULES.md.
import { findPrice, type PriceSubject } from "../../supabase/functions/_shared/scan/price.ts";

type Row = [string, string, PriceSubject["case_material"]];
const FRESH: Row[] = [
  ["Timex", "Q Timex", "steel"], ["Seiko", "Alpinist", "steel"], ["Citizen", "Promaster Diver", "steel"], ["Hamilton", "Khaki Field Murph", "steel"],
  ["Tissot", "PRX", "steel"], ["Mido", "Ocean Star", "steel"], ["Certina", "DS Action", "steel"], ["Frederique Constant", "Highlife", "steel"],
  ["Junghans", "Max Bill", "steel"], ["Glycine", "Combat Sub", "steel"], ["Squale", "1545", "steel"], ["Lorier", "Neptune", "steel"],
  ["Blancpain", "Fifty Fathoms", "steel"], ["Girard-Perregaux", "Laureato", "steel"], ["Chopard", "Alpine Eagle", "steel"], ["Ulysse Nardin", "Diver", "steel"],
  ["Raymond Weil", "Freelancer", "steel"], ["Casio", "F-91W", "resin"], ["Garmin", "Fenix 7", "unknown"], ["Movado", "Museum Classic", "steel"],
];
const FIRST: Row[] = [
  ["Timex", "T80", "unknown"], ["Timex", "Marlin", "steel"], ["Citizen", "Tsuyosa", "steel"], ["Bulova", "Lunar Pilot", "steel"],
  ["Orient", "Bambino", "steel"], ["Oris", "Aquis", "steel"], ["Christopher Ward", "C63 Sealander", "steel"], ["Baltic", "Aquascaphe", "steel"],
  ["Nomos", "Tangente", "steel"], ["Sinn", "556", "steel"], ["Zenith", "Chronomaster Sport", "steel"], ["Hublot", "Big Bang", "steel"],
  ["Vacheron Constantin", "Overseas", "steel"], ["Bell & Ross", "BR 03-92", "steel"], ["Rado", "Captain Cook", "steel"], ["Swatch", "Sistem51", "unknown"],
  ["Casio", "A168", "unknown"], ["Doxa", "Sub 300", "steel"], ["Longines", "Spirit Zulu Time", "steel"], ["Farer", "Lander", "steel"],
];
const set = Deno.args[2] === "fresh" ? "fresh" : "first", W = set === "fresh" ? FRESH : FIRST;
const model = Deno.args[0] ?? "", runs = Number(Deno.args[1] ?? 2);
const openaiKey = Deno.env.get("OPENAI_API_KEY") ?? "";
const jobs = Array.from({ length: runs }, (_, run) => W.map((w) => ({ run, w }))).flat();
const rows: Record<string, unknown>[] = [];
await Promise.all(Array.from({ length: 4 }, async () => {
  for (let job = jobs.shift(); job; job = jobs.shift()) {
    const [brand, name, case_material] = job.w, at = performance.now();
    const row: Record<string, unknown> = { brand, name, run: job.run };
    try {
      Object.assign(row, await findPrice({ brand, name, case_material }, { model, openaiKey, timeoutMs: 90_000 }));
    } catch (e) {
      row.error = e instanceof Error ? e.message : String(e);
    }
    row.ms = Math.round(performance.now() - at);
    rows.push(row);
  }
}));
await Deno.writeTextFile(`data/eval/price-${model}${set === "fresh" ? "-fresh" : ""}.json`, JSON.stringify(rows, null, 1));

const dollars = (r?: Record<string, unknown>) => (r?.estimate as { value_cents: number } | null)?.value_cents;
let priced = 0, twice = 0, close = 0;
for (const [brand, name] of W) {
  const rs = Array.from({ length: runs }, (_, run) => rows.find((r) => r.run === run && r.brand === brand && r.name === name));
  const v = rs.map(dollars);
  if (v[0]) priced++;
  if (v[0] && v[1]) {
    twice++;
    if (Math.max(v[0], v[1]) / Math.min(v[0], v[1]) <= 1.25) close++;
  }
  console.log(`${brand} ${name}`.padEnd(32), rs.map((r, i) => r?.error ? `ERR ${r.error}` : v[i] ? `$${v[i]! / 100} (${(r!.listings as unknown[]).length})` : "none").join("  |  "));
}
const usd = rows.map((r) => Number(r.usd ?? 0)), ms = rows.map((r) => Number(r.ms)).sort((a, b) => a - b);
console.log(`\npriced in run 1: ${priced}/20 | same within 25%: ${close}/${twice} | failed calls: ${rows.filter((r) => r.error).length}`);
console.log(`cost: $${(usd.reduce((a, b) => a + b, 0) / rows.length).toFixed(4)} each, $${Math.max(...usd).toFixed(4)} most | time: ${(ms[ms.length >> 1]! / 1000).toFixed(0)} s median, ${(ms.at(-1)! / 1000).toFixed(0)} s slowest`);

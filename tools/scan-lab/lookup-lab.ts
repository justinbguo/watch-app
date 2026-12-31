// deno run --env-file=../../.env.staging --allow-env --allow-read --allow-write=data --allow-net=vision.googleapis.com,api.openai.com lookup-lab.ts run
//   Searches each studied photo on Google, then reads it again with the pages. Costs money. Saved answers are kept.
// deno run --allow-read lookup-lab.ts score
//   Names right before and after the search, and every name that changed. No network.
import { knownList, labelsOf, savedAnswers, savedPath, type Result, scoreOne } from "./bench.ts";
import { said } from "./score.ts";
import { confirmedOnPages, foundOnPages, searchByPhoto } from "../../supabase/functions/_shared/scan/lookup.ts";
import { AiError, type PhotoPages, readTraits } from "../../supabase/functions/_shared/scan/read.ts";
import type { Traits } from "../../supabase/functions/_shared/scan/types.ts";

const SETS: Record<string, string> = { practice: "phone-practice", fresh: "phone-fresh", labels: "phone-photos", held: "phone-held", unlisted: "phone-unlisted" };
const FIRST = "openai/gpt-6.2-sol", OUT = "data/eval/lookup.jsonl", known = knownList();
interface Row { set: string; file: string; pages: PhotoPages; traits: Traits; usd: number; ms: number; name_confidence: number }
const rows = async (): Promise<Row[]> =>
  (await Deno.readTextFile(OUT).catch(() => "")).split("\n").filter(Boolean).map((l) => JSON.parse(l));

async function run() {
  const done = new Set((await rows()).map((r) => `${r.set}/${r.file}`)), jobs: { set: string; file: string }[] = [];
  for (const set of Object.keys(SETS)) {
    const first = new Set((await savedAnswers(savedPath(set, FIRST, "rated"))).map((r) => r.file));
    for (const l of await labelsOf(set, known)) if (first.has(l.file) && !done.has(`${set}/${l.file}`)) jobs.push({ set, file: l.file });
  }
  console.log(`${jobs.length} photos`);
  let usd = 0, failed = 0;
  await Promise.all(Array.from({ length: 4 }, async () => {
    for (let j = jobs.shift(); j; j = jobs.shift()) {
      const dir = `data/eval/${SETS[j.set]}/`, photo = { mime: "image/jpeg", bytes: await Deno.readFile(dir + j.file) };
      const ocr = JSON.parse(await Deno.readTextFile(`${dir}text.json`))[j.file] ?? [];
      for (let attempt = 0; attempt < 3; attempt++) {
        const start = performance.now();
        try {
          const pages = await searchByPhoto(photo, { key: Deno.env.get("GOOGLE_VISION_API_KEY")!, timeoutMs: 15_000, fetchFn: fetch });
          const r = await readTraits(photo, ocr, { model: "gpt-6.2-sol", openaiKey: Deno.env.get("OPENAI_API_KEY"), timeoutMs: 30_000 }, pages);
          usd += r.usd;
          await Deno.writeTextFile(OUT, JSON.stringify({ ...j, pages, traits: r.traits, usd: r.usd, ms: Math.round(performance.now() - start), name_confidence: r.name_confidence }) + "\n", { append: true });
          break;
        } catch (e) {
          if (!(e instanceof AiError)) throw e;
          if (["rate_limited", "timeout"].includes(e.code) && attempt < 2) { await new Promise((r) => setTimeout(r, 5000 * (attempt + 1))); continue; }
          failed++;
          console.log(`${j.set}/${j.file}: ${e.message}`);
          break;
        }
      }
    }
  }));
  console.log(`AI $${usd.toFixed(2)}, ${failed} failed`);
}

async function score() {
  const after = new Map((await rows()).map((r) => [`${r.set}/${r.file}`, r]));
  const count = { photos: 0, before: 0, after: 0, tapBefore: 0, tapAfter: 0, wrongBefore: 0, wrongAfter: 0, same: 0, used: 0, skipped: 0 }, ms: number[] = [];
  const changed: string[] = [];
  for (const set of Object.keys(SETS)) {
    const saved = await savedAnswers(savedPath(set, FIRST, "rated"));
    for (const l of await labelsOf(set, known)) {
      const s = saved.find((r) => r.file === l.file), row = after.get(`${set}/${l.file}`);
      if (!s || !row || !l.models.length) continue;
      const a = scoreOne(l, s, known), second = scoreOne(l, { ...s, traits: row.traits }, known);
      const hasPages = row.pages.same.length + row.pages.similar.length > 0;
      const skip = hasPages && confirmedOnPages(s.traits, a.match, row.pages, known.models);
      const used = !skip && hasPages && foundOnPages(row.traits, row.pages, second.match, known.models);
      const b = used ? second : a;
      const unlisted = l.models[0] === "unlisted";
      const ok = (r: Result) => unlisted ? !r.sure : r.right, wrong = (r: Result) => r.sure && !r.right;
      ms.push(row.ms);
      if (row.pages.same.length) count.same++;
      if (skip) count.skipped++;
      if (used) count.used++;
      if (!unlisted) {
        count.photos++;
        count.before += +ok(a); count.after += +ok(b);
        count.tapBefore += +(a.right || a.offered); count.tapAfter += +(b.right || b.offered);
        count.wrongBefore += +wrong(a); count.wrongAfter += +wrong(b);
      }
      if (said(a.match) !== said(b.match)) changed.push(`${unlisted ? "UNLISTED" : ok(a) === ok(b) ? "SAME    " : ok(b) ? "FIXED   " : "BROKEN  "} ${set}/${l.file} ${l.brand} ${l.models[0]}: ${said(a.match)} -> ${said(b.match)} | ${row.pages.same.slice(0, 2).join(" / ")}`);
    }
  }
  ms.sort((a, b) => a - b);
  console.log(count, `search and second read: ${ms[ms.length >> 1]} ms median`);
  for (const c of changed.sort()) console.log(c);
}
await (Deno.args[0] === "run" ? run() : score());

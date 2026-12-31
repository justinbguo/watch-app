// deno run --env-file=../../.env --allow-env --allow-read --allow-write=data --allow-net=api.openai.com,openrouter.ai bench.ts read <practice|held|labels|fresh|pairs|nowatch|unlisted> <model> [note] [--reader google/gemini-4-hydrogen] [--max-side 1024] [--quality 0.78]
//   Reads the app's own crops once and saves each answer. Costs money. Saved answers are never read again.
//   --reader overrides the model. --max-side and --quality re-encode the JPEG first (needs sips or magick, plus --allow-run --allow-write=/tmp).
// deno run --allow-read --allow-write=data bench.ts score <set> <model> [note] [--quiet] [--prices fixtures/price-error.json]
//   Scores brand, model, dial and metal through the server's own rules. --prices adds the share of picks whose value is more than 10% off the true reference.
import { encodeBase64 } from "@std/encoding/base64";
import { matchModel, nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import { sameBrand } from "../../supabase/functions/_shared/scan/models.ts";
import { AiError, readTraits } from "../../supabase/functions/_shared/scan/read.ts";
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";
import type { Match, Traits } from "../../supabase/functions/_shared/scan/types.ts";
import { buildKnown, type Known, storedWatches } from "./known.ts";
import { heldLabels, type Label, said, truthOf } from "./score.ts";
import { parseLabFlags, uploadNote } from "./flags.ts";
import { priceErrorSummary, type PriceTable, scorePriceError } from "./price-error.ts";
import { prepareUpload } from "./upload.ts";

const DIR = "data/eval/";
export interface BenchLabel {
  file: string;
  brand: string;
  /** Every model name the caption supports. The first is the most exact. */
  models: string[];
  reference: string;
  dial: string;
  metal: string;
}
interface Saved { file: string; traits: Traits; usd: number; ms: number; name_confidence?: number }

export const knownList = (): Known => buildKnown(storedWatches(`${DIR}scan-lab.db`));
const json = async (f: string) => JSON.parse(await Deno.readTextFile(DIR + f));

/** The older sets in this shape, so every studied photo can be scored by one tool. */
export async function labelsOf(set: string, known: Known): Promise<BenchLabel[]> {
  const rows = await json(`${set}.json`);
  // A caption says "Seiko 5 Sports" where our list says "5 Sports".
  if (rows[0].models) return rows.map((l: BenchLabel) => ({ ...l, models: [...new Set(l.models.flatMap((n) => [n, nameModel(l.brand, n, known.models)?.name ?? n]))] }));
  const checked = set === "held" ? {} : await json("checked.json");
  const old: Label[] = set === "held" ? heldLabels(rows, known.models) : rows;
  return old.filter((l) => !l.skip).map((l) => {
    const m = checked[l.file] ? known.models.find((m) => m.id === checked[l.file].model) : truthOf(l, known);
    return { file: l.file, brand: l.brand, models: m ? [m.name] : [], reference: l.reference, dial: "", metal: "" };
  });
}
const FOLDER: Record<string, string> = { labels: "phone-photos/", fresh: "phone-fresh/", held: "phone-held/", practice: "phone-practice/", pairs: "phone-pairs/", nowatch: "phone-nowatch/", unlisted: "phone-unlisted/", sealed: "phone-sealed/" };
const OLD: Record<string, string> = { labels: "phone-all", fresh: "phone-fresh", held: "phone-held" };
export const savedPath = (set: string, model: string, note = "") => `${DIR}${OLD[set] ?? `bench-${set}`}-${model.replaceAll("/", "__")}${note && `-${note}`}.jsonl`;
export const savedAnswers = async (path: string): Promise<Saved[]> =>
  (await Deno.readTextFile(path).catch(() => "")).trim().split("\n").filter(Boolean).map((l) => JSON.parse(l)).filter((r) => !r.run || r.run === 1);

const picture = async (path: string) => `data:image/jpeg;base64,${encodeBase64(await Deno.readFile(DIR + path))}`;
/** Changes to one request, so an idea can be tested before the server's code changes. */
// deno-lint-ignore no-explicit-any
const IDEAS: Record<string, (body: any, zoom: () => Promise<string>, small: () => Promise<string>) => Promise<void> | void> = {
  again: () => {},
  // The first run in which the reader rates its own name.
  rated: () => {},
  small: async (b, _, small) => { b.messages[0].content[1].image_url.url = await small(); },
  largest: (b) => {
    const t = b.messages[0].content[0];
    t.text = t.text.replace("If there is no watch,", "If there is more than one watch, read only the one that fills most of the photo. Never mix details from two.\nIf there is no watch,");
  },
  zoom: async (b, zoom) => {
    b.messages[0].content.push({ type: "text", text: "The same photo, closer in on the dial:" }, { type: "image_url", image_url: { url: await zoom() } });
  },
  details: (b) => {
    const s = b.response_format.json_schema.schema, last = ["brand", "model_family", "variant", "optional_candidate_refs"];
    s.required = [...s.required.filter((k: string) => !last.includes(k)), ...last];
    s.properties = Object.fromEntries(s.required.map((k: string) => [k, s.properties[k]]));
  },
  think: (b) => { b.reasoning_effort = "medium"; },
  quick: (b) => { b.reasoning_effort = "low"; },
  refs: (b) => {
    b.messages[0].content[0].text = b.messages[0].content[0].text.replace("optional_candidate_refs: up to 4 real reference numbers it could be, likeliest first.",
      "optional_candidate_refs: up to 4 real reference numbers it could be, likeliest first. Compare the dial layout, markers, hands, bezel, date window, case metal, bracelet and age with each version you know, and leave out any that does not fit. Give the maker's number without a strap or bracelet code. Never give a movement number.");
  },
};
const ideaFetch = (idea: string, file: string): typeof fetch => async (url, init) => {
  const body = JSON.parse(String(init!.body));
  for (const name of idea.split("+")) await IDEAS[name]!(body, () => picture(`zoom/${file}`), () => picture(`small/${file}`));
  return await fetch(url, { ...init, body: JSON.stringify(body) });
};

async function read(
  set: string, model: string, note = "", upload: { maxSide?: number; quality?: number } = {}, idea = "",
) {
  if (set === "sealed") throw new Error("Only final.ts may read the sealed photos.");
  const path = savedPath(set, model, note), photos = DIR + FOLDER[set];
  const text = JSON.parse(await Deno.readTextFile(`${photos}text.json`));
  const done = new Set((await savedAnswers(path)).map((r) => r.file));
  const jobs = (await labelsOf(set, knownList())).filter((l) => !done.has(l.file));
  let usd = 0, failed = 0;
  await Promise.all(Array.from({ length: 2 }, async () => {
    for (let j = jobs.shift(); j; j = jobs.shift()) {
      for (let attempt = 0; attempt < 3; attempt++) {
        // Per try, so waiting for a busy provider is not counted as reading time.
        const start = performance.now();
        try {
          const bytes = await prepareUpload(await Deno.readFile(photos + j.file), upload.maxSide, upload.quality);
          const r = await readTraits({ mime: "image/jpeg", bytes }, text[j.file] ?? [], { model, openaiKey: Deno.env.get("OPENAI_API_KEY"), openrouterKey: Deno.env.get("OPENROUTER_API_KEY"), ...(idea && { fetchFn: ideaFetch(idea, j.file) }) });
          usd += r.usd;
          await Deno.writeTextFile(path, JSON.stringify({ file: j.file, traits: r.traits, name_confidence: r.name_confidence, usd: r.usd, ms: Math.round(performance.now() - start) }) + "\n", { append: true });
          break;
        } catch (e) {
          if (!(e instanceof AiError)) throw e;
          if (["rate_limited", "timeout"].includes(e.code) && attempt < 2) {
            await new Promise((r) => setTimeout(r, (attempt + 1) * 4000));
            continue;
          }
          failed++;
          console.log(`${j.file}: ${e.message}`);
          break;
        }
      }
    }
  }));
  console.log(`${model} on ${set}: spent $${usd.toFixed(4)}, ${failed} failed`);
}

const SHADES: Record<string, string[]> = { champagne: ["champagne", "yellow", "cream"], silver: ["silver", "white", "grey"], white: ["white", "silver", "cream"], grey: ["grey", "silver", "black"], rose: ["rose", "pink", "champagne", "salmon"], cream: ["cream", "white"] };
export interface Result { file: string; brand: boolean; sure: boolean; right: boolean; offered: boolean; dial: boolean | null; metal: boolean | null; ms: number; usd: number; match: Match; traits: Traits; label: BenchLabel }

export function scoreOne(label: BenchLabel, { traits, ms, usd }: Saved, known: Known): Result {
  return scoreRead(label, matchModel(traits, known.models, known.refs), traits, ms, usd);
}

export function scoreRead(label: BenchLabel, match: Match, traits: Traits, ms: number, usd: number): Result {
  const isIt = (name: string) => label.models.includes(name);
  return {
    file: label.file, label, match, traits, brand: sameBrand(traits.brand, label.brand), sure: match.kind === "sure",
    right: match.kind === "sure" && isIt(match.model.name),
    offered: match.kind === "choose" && match.options.some((o) => isIt(o.model)),
    dial: label.dial ? (SHADES[label.dial] ?? [label.dial]).includes(traits.dial_color) : null,
    metal: label.metal ? label.metal === traits.case_material : null,
    ms, usd,
  };
}

export function summary(rs: Result[]): string {
  const c = (f: (r: Result) => unknown) => rs.filter(f).length, sure = c((r) => r.sure);
  const of = (n: number, d: number) => `${n}/${d} (${d ? Math.round(100 * n / d) : 0}%)`, ms = rs.map((r) => r.ms).sort((a, b) => a - b);
  return `photos ${rs.length} | brand ${of(c((r) => r.brand), rs.length)} | sure ${of(sure, rs.length)}, right ${of(c((r) => r.right), sure)} | at most one tap ${of(c((r) => r.right || r.offered), rs.length)}
dial ${of(c((r) => r.dial), c((r) => r.dial !== null))} | metal ${of(c((r) => r.metal), c((r) => r.metal !== null))} | $${(rs.reduce((t, r) => t + r.usd, 0) / rs.length).toFixed(4)} | ${(ms[ms.length >> 1]! / 1000).toFixed(1)} s median, ${(ms[Math.floor(ms.length * .95)]! / 1000).toFixed(1)} s slowest 5%`;
}

/** Every studied photo: one reader or idea against another. Names look like gpt-6.2-sol or gpt-6.2-sol:zoom. */
async function compare(sets: string, names: string[]) {
  const known = knownList(), rows: Record<string, { near: number[]; model: number[]; tap: number[]; sure: number; ms: number[]; usd: number }> = {};
  const { boot } = await import("./price-ways.ts");
  const versions = new Map((await json("held-versions.json") as BenchLabel[]).map((l) => [l.file, l.reference]));
  // A photo one reader never answered says nothing about which is better, so only shared photos count.
  const answered = new Map<string, number>();
  for (const n of names) for (const set of sets.split(",")) {
    const [model, idea = ""] = n.split(":");
    for (const file of new Set((await savedAnswers(savedPath(set, model!, idea))).map((r) => `${set}/${r.file}`))) answered.set(file, (answered.get(file) ?? 0) + 1);
  }
  let left = 0;
  for (const n of names) {
    const [model, idea = ""] = n.split(":"), row = rows[n] = { near: [] as number[], model: [] as number[], tap: [] as number[], sure: 0, ms: [] as number[], usd: 0 };
    for (const set of sets.split(",")) {
      const saved = await savedAnswers(savedPath(set, model!, idea));
      for (const l of await labelsOf(set, known)) {
        if (answered.get(`${set}/${l.file}`) !== names.length) { left++; continue; }
        const s = saved.find((r) => r.file === l.file), reference = set === "held" ? versions.get(l.file) ?? "" : l.reference;
        const r = s && scoreOne(l, s, known);
        row.model.push(r?.right ? 1 : 0); row.tap.push(r?.right || r?.offered ? 1 : 0); row.sure += r?.sure ? 1 : 0;
        if (s) { row.ms.push(s.ms); row.usd += s.usd; }
        const guess = s?.traits.optional_candidate_refs[0] ?? "";
        if (reference) row.near.push(guess && (namesReference(reference, guess) || namesReference(guess, reference)) ? 1 : 0);
      }
    }
  }
  if (left) console.log(`left out ${left / names.length} photos that not every reader answered`);
  const sum = (x: number[]) => x.reduce((a, b) => a + b, 0), base = rows[names[0]!]!;
  for (const [n, r] of Object.entries(rows)) {
    const ms = r.ms.sort((a, b) => a - b), gain = (a: number[], b: number[]) => boot(a.map((x, i) => x - b[i]!));
    console.log(`${n.padEnd(22)} sure ${r.sure}, right ${sum(r.model)}/${r.model.length} ${gain(r.model, base.model)} | one tap ${sum(r.tap)} | version guess ${sum(r.near)}/${r.near.length} ${gain(r.near, base.near)} | ${(ms[ms.length >> 1]! / 1000).toFixed(1)} s, slowest 5% ${(ms[Math.floor(ms.length * .95)]! / 1000).toFixed(1)} s | $${(r.usd / ms.length).toFixed(4)}`);
  }
}

if (import.meta.main) {
  const isQuiet = Deno.args.includes("--quiet");
  const flags = parseLabFlags(Deno.args.filter((a) => a !== "--quiet"));
  const [verb, set, modelArg, ...rest] = flags.rest;
  const model = flags.reader ?? modelArg;
  const idea = rest[0] ?? "";
  const note = uploadNote(flags, idea);
  if (verb === "read") await read(set!, model!, note, { maxSide: flags.maxSide, quality: flags.quality }, idea);
  else if (verb === "compare") await compare(set!, [model!, ...rest]);
  else {
    const known = knownList(), labels = await labelsOf(set!, known);
    const saved = await savedAnswers(savedPath(set!, model!, note || idea));
    const rs = labels.flatMap((l) => {
      const s = saved.find((r) => r.file === l.file);
      return s ? [scoreOne(l, s, known)] : [];
    });
    if (!isQuiet) {
      for (const r of rs) {
        if (!r.right) console.log(`${r.offered ? "ASKED" : r.sure ? "WRONG" : "MISS "} ${r.file} ${r.label.brand} ${r.label.models.join("/")} | ${said(r.match)} | read ${r.traits.brand} ${r.traits.model_family} ${r.traits.variant}`);
        if (r.dial === false || r.metal === false) console.log(`   look ${r.file} dial ${r.label.dial}→${r.traits.dial_color} metal ${r.label.metal}→${r.traits.case_material}`);
      }
    }
    console.log(`${set} ${model} ${note || idea}\n${summary(rs)}`);
    if (flags.prices) {
      const raw = JSON.parse(await Deno.readTextFile(flags.prices)) as PriceTable | { prices: PriceTable };
      const prices = raw && typeof raw === "object" && "prices" in raw && raw.prices && typeof raw.prices === "object"
        ? raw.prices
        : raw as PriceTable;
      const scored = rs.map((r) => scorePriceError({
        file: r.file, truthReference: r.label.reference, match: r.match, traits: r.traits,
      }, prices));
      console.log(priceErrorSummary(scored));
    }
  }
}

// deno task eval <name> <model> <dev|holdout|all|fresh|held> [runs] [--phone]   Reads labeled photos. Costs money.
//   --phone sends the app's own crop and dial text. Make them first with phone/run.sh.
// deno task replay <result file>                                 Scores saved answers. Uses no network.
import { matchModel } from "../../supabase/functions/_shared/scan/match.ts";
import { AiError, readTraits } from "../../supabase/functions/_shared/scan/read.ts";
import { MODELS } from "../../supabase/functions/_shared/scan/models.ts";
import { DIAL_COLORS, type Traits } from "../../supabase/functions/_shared/scan/types.ts";
import { Database } from "./db.ts";
import { buildKnown, caseMaterial } from "./known.ts";
import { heldLabels, type Label, report, type Row, scoreRow } from "./score.ts";

const DIR = "data/eval/";
const labelsIn = async (file: string) => {
  const rows = JSON.parse(await Deno.readTextFile(DIR + file));
  return (file === "held.json" ? heldLabels(rows, MODELS) : rows as Label[]).filter((l) => !l.skip);
};
const linesIn = async (path: string) =>
  (await Deno.readTextFile(path)).trim().split("\n").filter(Boolean).map((l) => JSON.parse(l));

/** The old first look asked other questions, so what it did not record stays unknown. */
// deno-lint-ignore no-explicit-any
export function oldRow(r: any): Row {
  const a = r.out.answers.ai;
  const traits: Traits = {
    brand: a.brand, model_family: a.model, variant: "",
    dial_color: DIAL_COLORS.find((d) => d === a.dial) ?? "unknown",
    case_material: caseMaterial(a.bracelet ?? ""), bezel_type: "unknown", bezel_color: "unknown", case_shape: "unknown",
    strap_type: "unknown", complications: [], visible_dial_text: [],
    optional_candidate_refs: [...new Set<string>([a.reference, ...a.guesses ?? []].filter(Boolean))].slice(0, 4),
  };
  return { file: r.file, run: r.run, traits, usd: r.out.usd, ms: r.ms };
}

/** A saved answer in today's shape. The file itself is never changed. */
// deno-lint-ignore no-explicit-any
export const savedRow = (r: any): Row =>
  r.traits ? { ...r, traits: { ...r.traits, bezel_color: r.traits.bezel_color ?? "unknown" } } : oldRow(r);

function score(rows: Row[], labels: Label[]) {
  const db = new Database(`${DIR}scan-lab.db`, true);
  const known = buildKnown(db.everyWatch());
  db.close();
  const byFile = new Map(labels.map((l) => [l.file, l]));
  const scored = rows.filter((r) => byFile.has(r.file))
    .sort((a, b) => a.file.localeCompare(b.file) || a.run - b.run)
    .map((r) => scoreRow(r, byFile.get(r.file)!, known, matchModel(r.traits, known.models, known.refs)));
  console.log(`${known.models.length} models, ${known.refs.length} references, ${known.unmapped} stored watches fit no model`);
  console.log(report(scored));
}

async function replay(path: string) {
  if (/fresh/.test(path)) throw new Error("The fresh photos are held back. Do not score them here.");
  const rows = await linesIn(path);
  const usable = rows.filter((r) => r.traits || r.out?.answers?.ai);
  if (usable.length < rows.length) console.log(`${rows.length - usable.length} rows hold no first look and are skipped`);
  if (usable.some((r) => r.out)) {
    console.log("Saved by the old scan: its cost and time cover every step it took, not one reading.");
  }
  const colorless = usable.filter((r) => !r.traits?.bezel_color).length;
  if (colorless) console.log(`${colorless} of ${usable.length} saved answers have no bezel color, so it counts as unknown`);
  score(usable.map(savedRow), await labelsIn("labels.json"));
}

async function evaluate(args: string[]) {
  const isPhone = args.includes("--phone");
  const [name, model, split = "dev", runs = "1"] = args.filter((a) => a !== "--phone");
  if (!name || !model) throw new Error("Usage: deno task eval <name> <model> <dev|holdout|all|fresh|held> [runs]");
  const isOwnSet = split === "fresh" || split === "held";
  const labels = (await labelsIn(isOwnSet ? `${split}.json` : "labels.json"))
    .filter((l) => isOwnSet || split === "all" || (Number(l.file.slice(1, 3)) % 2 ? "dev" : "holdout") === split);
  const path = `${DIR}${name}.jsonl`;
  const photos = `${DIR}${isPhone ? "phone-" : ""}${isOwnSet ? split : "photos"}/`;
  const dialText: Record<string, string[]> = isPhone ? JSON.parse(await Deno.readTextFile(`${photos}text.json`)) : {};
  const rows: Row[] = await linesIn(path).catch((e) => {
    if (e instanceof Deno.errors.NotFound) return [];
    throw e;
  });
  const done = new Set(rows.map((r) => `${r.file}|${r.run}`));
  const jobs = labels.flatMap((l) => Array.from({ length: Number(runs) }, (_, i) => ({ file: l.file, run: i + 1 })))
    .filter((j) => !done.has(`${j.file}|${j.run}`));
  let failed = 0;
  await Promise.all(Array.from({ length: 4 }, async () => {
    for (let j = jobs.shift(); j; j = jobs.shift()) {
      const start = performance.now();
      try {
        const bytes = await Deno.readFile(photos + j.file);
        const { traits, usd } = await readTraits(
          { mime: "image/jpeg", bytes }, dialText[j.file] ?? [], { model, openaiKey: Deno.env.get("OPENAI_API_KEY") },
        );
        const row: Row = { ...j, traits, usd, ms: Math.round(performance.now() - start) };
        await Deno.writeTextFile(path, JSON.stringify(row) + "\n", { append: true });
        rows.push(row);
      } catch (e) {
        if (!(e instanceof AiError)) throw e;
        failed++; // Left out of the file, so a rerun tries it again.
        console.log(`${j.file} run ${j.run}: ${e.message}`);
      }
    }
  }));
  if (failed) console.log(`${failed} calls failed and are not scored`);
  score(rows, labels);
}

if (import.meta.main) {
  const [first, ...rest] = Deno.args;
  if (first === "replay") await replay(rest[0]);
  else await evaluate(Deno.args);
}

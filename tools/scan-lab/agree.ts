// deno run --allow-read --allow-write=data agree.ts [phone|held]
// Scores the server's agreement rule on saved answers. No network. "phone" and "held" use the app's own crops.
import { settle } from "../../supabase/functions/_shared/scan/agree.ts";
import { Database } from "./db.ts";
import { buildKnown } from "./known.ts";
import { heldLabels, type Label, type Row, said, truthOf } from "./score.ts";

const DIR = "data/eval/";
const isPhone = Deno.args.includes("phone");
const json = async (f: string) => JSON.parse(await Deno.readTextFile(DIR + f));
const lines = async (f: string): Promise<Row[]> =>
  (await Deno.readTextFile(`${DIR}${f}.jsonl`)).trim().split("\n").map((l) => JSON.parse(l));
const SETS = Deno.args.includes("held")
  ? [["held.json", "phone-held-gpt-6-luna", "phone-held-gpt-6.1-terra"]]
  : isPhone
  ? [["labels.json", "phone-all-gpt-6-luna", "phone-all-gpt-6.1-terra"], ["fresh.json", "phone-fresh-gpt-6-luna", "phone-fresh-gpt-6.1-terra"]]
  : [["labels.json", "agree-all-gpt-6-luna", "agree-all-gpt-6.1-terra"], ["fresh.json", "fresh-luna-v1", "agree-fresh-gpt-6.1-terra"]];

/** Labels that were too broad, each with the caption or source that says so. labels.json is never edited. */
const checked: Record<string, { model: string }> = await json("checked.json");
const db = new Database(`${DIR}scan-lab.db`, true);
const known = buildKnown(db.everyWatch());
db.close();

const n = { photos: 0, sure: 0, strict: 0, fair: 0, asked: 0, askedRight: 0, unlisted: 0, unknown: 0 };
let usd = 0;
const ms: number[] = [];
for (const [labelFile, weakFile, strongFile] of SETS) {
  const [weak, strong] = [await lines(weakFile!), await lines(strongFile!)];
  const rows = await json(labelFile!);
  const labels: Label[] = labelFile === "held.json" ? heldLabels(rows, known.models) : rows;
  for (const label of labels.filter((l) => !l.skip)) {
    const w = weak.find((r) => r.file === label.file), s = strong.find((r) => r.file === label.file);
    if (!w || !s) throw new Error(`No answer for ${label.file}`);
    const { match } = settle(s.traits, w.traits, known.models, known.refs);
    const strict = truthOf(label, known)?.id, fair = checked[label.file]?.model ?? strict;
    n.photos++;
    usd += w.usd + s.usd;
    ms.push(Math.max(w.ms, s.ms)); // Both are asked at once.
    const isRight = match.kind === "sure" && match.model.id === fair;
    if (match.kind === "sure") {
      n.sure++;
      if (match.model.id === strict) n.strict++;
      if (isRight) n.fair++;
    } else if (match.kind === "choose") {
      n.asked++;
      if (match.options.some((o) => o.model_id === fair)) n.askedRight++;
    } else n[match.kind]++;
    if (!isRight) {
      console.log(`${label.file.slice(0, 3)}  ${label.brand} ${label.model} ${label.reference}  ->  ${said(match)}`);
    }
  }
}
ms.sort((a, b) => a - b);
console.log(`
photos              ${n.photos}
said sure           ${n.sure}
  matches label     ${n.strict} of ${n.sure}
  after checking    ${n.fair} of ${n.sure}
asked               ${n.asked}, right one offered ${n.askedRight}
not on our list     ${n.unlisted}
could not tell      ${n.unknown}
average cost        $${(usd / n.photos).toFixed(5)}
time                ${(ms[ms.length >> 1]! / 1000).toFixed(1)} s median, ${(ms[Math.floor(ms.length * 0.9)]! / 1000).toFixed(1)} s for the slowest tenth`);

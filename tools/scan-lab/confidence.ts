// deno run --allow-read confidence.ts [model] [note]
// How often a name is wrong above and below each cutoff, on the studied photos. No network.
import { knownList, labelsOf, savedAnswers, savedPath, scoreOne } from "./bench.ts";
import { said } from "./score.ts";

const model = Deno.args[0] ?? "openai/gpt-6.2-sol", note = Deno.args[1] ?? "rated", known = knownList();
interface Row { set: string; file: string; sure: number; right: boolean; isNamed: boolean; line: string }
const rows: Row[] = [];
for (const set of ["practice", "fresh", "labels", "held", "unlisted"]) {
  const saved = await savedAnswers(savedPath(set, model, note));
  for (const l of await labelsOf(set, known)) {
    const s = saved.find((r) => r.file === l.file);
    if (!s || !l.models.length) continue;
    const r = scoreOne(l, s, known), m = r.match;
    // No model on our list is the right answer for a watch that is not on it.
    const right = l.models[0] === "unlisted" ? m.kind !== "sure" : r.right;
    rows.push({
      set, file: l.file, sure: s.name_confidence ?? 0, right, isNamed: m.kind !== "unknown" && !(m.kind === "unlisted" && !m.name),
      line: `${l.brand} ${l.models[0]} -> ${said(m)} [read ${r.traits.brand} ${r.traits.model_family}]`,
    });
  }
}
const listed = rows.filter((r) => r.set !== "unlisted"), wrong = listed.filter((r) => !r.right);
console.log(`${listed.length} photos of listed watches, ${wrong.length} not right`);
for (const cut of [0.5, 0.6, 0.7, 0.8, 0.85, 0.9, 0.95]) {
  const low = listed.filter((r) => !r.isNamed || r.sure < cut), caught = low.filter((r) => !r.right).length;
  console.log(`below ${cut}: looks up ${low.length} (${Math.round(100 * low.length / listed.length)}%), ${caught} of ${wrong.length} misses among them`);
}
for (const r of [...wrong, ...rows.filter((r) => r.set === "unlisted")]) console.log(`${r.sure.toFixed(2)} ${r.right ? "ok  " : "MISS"} ${r.set} ${r.file} ${r.line}`);

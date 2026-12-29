// deno run --allow-read misses.ts [model]
// Every wrong name, wrong first version guess, and mixed-up dial color or metal on the studied photos. No network.
import { knownList, labelsOf, savedAnswers, savedPath, scoreOne } from "./bench.ts";
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";

const model = Deno.args[0] ?? "gpt-6.2-sol", known = knownList(), mixed: Record<string, number> = {};
const held = new Map((JSON.parse(await Deno.readTextFile("data/eval/held-versions.json")) as { file: string; reference: string }[]).map((l) => [l.file, l.reference]));
const count = (what: string, truth: string, read: string) => mixed[`${what}: ${truth} read as ${read}`] = (mixed[`${what}: ${truth} read as ${read}`] ?? 0) + 1;
for (const set of ["labels", "fresh", "held", "practice"]) {
  const saved = await savedAnswers(savedPath(set, model));
  for (const l of await labelsOf(set, known)) {
    const s = saved.find((r) => r.file === l.file);
    if (!s) { console.log(`no answer: ${set} ${l.file}`); continue; }
    const r = scoreOne(l, s, null, known, false), t = r.traits, m = r.match;
    const got = m.kind === "sure" ? m.model.name : m.kind === "choose" ? m.options.map((o) => o.model).join(" or ") : m.kind === "unlisted" ? m.name : "";
    if (!r.right) console.log(`NAME ${set} ${l.file}: ${l.brand} ${l.models.join("/")} -> ${m.kind} ${got}${r.offered ? " (offered)" : ""} [read ${t.brand} ${t.model_family} ${t.variant}]`);
    if (r.dial === false) count("dial", l.dial, t.dial_color);
    if (r.metal === false) count("metal", l.metal, t.case_material);
    const ref = l.reference || held.get(l.file), first = t.optional_candidate_refs[0];
    if (ref && !(first && (namesReference(ref, first) || namesReference(first, ref)))) console.log(`VERSION ${set} ${l.brand} ${l.models[0]}: ${ref} -> ${t.optional_candidate_refs.join(", ") || "none"}`);
  }
}
console.log(mixed);

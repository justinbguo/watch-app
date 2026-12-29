// Lists unused Commons photos whose caption names a model. Captions only: no photo is opened and no AI is asked.
import { nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import { MODELS } from "../../supabase/functions/_shared/scan/models.ts";
const DIR = "data/eval/", json = async (f: string) => JSON.parse(await Deno.readTextFile(DIR + f));
const old = [...await json("labels.json"), ...await json("fresh.json")];
const used = new Set(old.map((l) => l.page));
const refs = old.map((l) => String(l.reference).toLowerCase().replace(/[^a-z0-9]/g, "")).filter((r) => r.length >= 4);
const brands = [...new Set(MODELS.map((m) => m.brand))].sort((a, b) => b.length - a.length);
const flat = (s: string) => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
const seen = new Set<string>(), by = new Map<string, string[]>();
const all = [...await json("found.json"), ...await json("found3.json")];
all.forEach((x, i) => {
  if (used.has(x.page) || seen.has(x.page) || Math.min(x.w, x.h) < 350) return;
  seen.add(x.page);
  const text = `${x.title.slice(5).replace(/\.\w+$/, "").replace(/_/g, " ")} ${x.desc ?? ""}`.slice(0, 260);
  if (/advert|movement|calibre? \d+ (?:movement|werk)|caseback|case back|fondello|clasp|logo|box only|building|museum|boutique|polo|race |factory|crown guard/i.test(x.title)) return;
  const brand = brands.find((b) => flat(text).includes(flat(b))) ?? (/g-?shock/i.test(text) ? "Casio" : undefined);
  const model = brand && nameModel(brand, text, MODELS);
  if (!model) return;
  const key = flat(text).replace(/[^a-z0-9]/g, "");
  if (refs.some((r) => key.includes(r))) return;
  by.set(model.id, [...by.get(model.id) ?? [], `${i} ${x.title.slice(5, 75)} | ${(x.desc ?? "").slice(0, 60)}`]);
});
console.log(`${[...by.values()].flat().length} photos, ${by.size} models`);
for (const [id, rows] of [...by].sort()) console.log(`## ${id} (${rows.length})\n${rows.slice(0, 5).join("\n")}`);

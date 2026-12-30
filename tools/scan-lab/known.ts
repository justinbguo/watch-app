// Maps the lab's stored watches onto the model list, so a reference on file can back up a name.
import { nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import { brandKey, MODELS, slug } from "../../supabase/functions/_shared/scan/models.ts";
import {
  type CanonicalModel, type CaseMaterial, DIAL_COLORS, type DialColor, type KnownReference,
} from "../../supabase/functions/_shared/scan/types.ts";
import { DatabaseSync } from "node:sqlite";

export type StoredWatch = Record<"id" | "brand" | "model" | "reference" | "dial" | "name" | "material" | "size" | "year", string>;
export interface Known {
  models: CanonicalModel[];
  refs: KnownReference[];
  /** Watches whose name fits no model. They are left out instead of guessed. */
  unmapped: number;
}

const HAND_WRITTEN = new Set(MODELS.map((m) => brandKey(m.brand)));
// These file watches by kind. Nobody would call their watch a "Miscellaneous".
const GROUPING = /\b(misc\w*|others?|various|watches|models|chronographs|collection|limited editions?|unknown|n\/a)$/i;

/** "Big Bang 44" and "Big Bang" are one model. A number that is not a case size, as in SUB 300, stays. */
const withoutSize = (name: string) => name.replace(/\s+(2[4-9]|3\d|4\d)(\.\d+)?\s*(mm)?$/i, "").trim();

export function caseMaterial(listed: string): CaseMaterial {
  const has = (re: RegExp) => re.test(listed);
  const yellow = has(/(yellow|moonshine) gold/i), rose = has(/(rose|red|pink|everose|sedna) gold|goldtech/i);
  const steel = has(/steel/i), titanium = has(/titan/i);
  if ((yellow || rose) && (steel || titanium || has(/white gold/i))) return "two_tone";
  if (yellow) return "yellow_gold";
  if (rose) return "rose_gold";
  // Steel with a white gold bezel looks like steel, and collectors sell it as steel.
  if (steel && !has(/bronze/i)) return "steel";
  if (has(/platinum/i)) return "platinum";
  if (has(/white gold/i)) return "white_gold";
  if (has(/bronze/i)) return "bronze";
  if (titanium) return "titanium";
  // Bezels are often ceramic, so ceramic counts only once every case metal is ruled out.
  if (has(/^ceramic/i)) return "ceramic";
  if (has(/carbo/i)) return "carbon";
  if (has(/^(resin|plastic)/i)) return "resin";
  return "unknown";
}

/** Every watch in the lab's database file. */
export function storedWatches(path: string): StoredWatch[] {
  const db = new DatabaseSync(path, { readOnly: true });
  const rows = db.prepare("select id, brand, model, reference, dial, name, material, size, year from watches order by id").all();
  db.close();
  return rows as StoredWatch[];
}

export function buildKnown(watches: readonly StoredWatch[]): Known {
  const models = [...MODELS], byId = new Map(models.map((m) => [m.id, m]));
  const refs: KnownReference[] = [];
  let unmapped = 0;
  for (const w of watches) {
    let model: CanonicalModel | undefined;
    if (HAND_WRITTEN.has(brandKey(w.brand))) {
      // "Speedmaster (Non-Moonwatch)" would name the very model it rules out.
      const family = w.model.replace(/\(.*?\)/g, " ");
      const named = nameModel(w.brand, w.name, models), filed = nameModel(w.brand, family, models);
      model = named && (!filed || named.rank >= filed.rank) ? named : filed;
    } else {
      const name = withoutSize(w.model.replace(/\(.*?\)/g, " ").replace(/\s+/g, " ").trim());
      if (/[a-z0-9]/i.test(name) && !GROUPING.test(name)) {
        const id = `${slug(w.brand)}-${slug(name)}`;
        model = byId.get(id);
        if (!model) {
          model = { id, brand: w.brand, name, aliases: [], rank: 1 };
          byId.set(id, model);
          models.push(model);
        }
      }
    }
    if (!model) {
      unmapped++;
      continue;
    }
    if (!/\d/.test(w.reference)) continue;
    const size = Number.parseFloat(w.size);
    refs.push({
      id: w.id, model_id: model.id, reference: w.reference,
      dial_color: DIAL_COLORS.find((d) => d === w.dial) ?? ("unknown" as DialColor),
      case_material: caseMaterial(w.material), size_mm: size > 0 ? size : null, years: w.year,
    });
  }
  return { models, refs, unmapped };
}

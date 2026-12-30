// The right answer for a labeled photo is a model on our list, found from the label.
import { modelOfReference, nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import type { CanonicalModel, Match } from "../../supabase/functions/_shared/scan/types.ts";
import type { Known } from "./known.ts";

export interface Label {
  file: string;
  brand: string;
  model: string;
  reference: string;
  /** Other numbers for the same watch, such as Omega's case and catalog numbers. */
  also?: string[];
  /** The model on our list, for sets labeled by model. */
  id?: string;
  /** Why this photo can't be scored, decided by looking at it before any run. */
  skip?: string;
}
/** Held-out labels name a model id. This gives them the shape of the older sets. */
export function heldLabels(rows: { file: string; model: string; skip?: string }[], models: readonly CanonicalModel[]): Label[] {
  return rows.map(({ file, model, skip }) => {
    const m = models.find((m) => m.id === model);
    if (!m) throw new Error(`${file}: ${model} is not on the list`);
    return { file, id: m.id, brand: m.brand, model: m.name, reference: "", skip };
  });
}

/** The label's reference says more than its name, which can be as broad as "Heritage". */
export function truthOf(l: Label, k: Known): CanonicalModel | undefined {
  if (l.id) return k.models.find((m) => m.id === l.id);
  for (const r of [l.reference, ...l.also ?? []]) {
    const m = modelOfReference(l.brand, r, k.models, k.refs);
    if (m) return m;
  }
  return nameModel(l.brand, l.model, k.models);
}

export function said(m: Match): string {
  if (m.kind === "sure") return `sure: ${m.model.name}`;
  if (m.kind === "choose") return `choose: ${m.options.map((o) => o.model).join(" / ")}`;
  return m.kind === "unlisted" ? `unlisted: ${m.name || "no name"}` : "unknown";
}

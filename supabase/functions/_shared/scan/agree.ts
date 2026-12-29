// "Sure" needs two readers that name the same model without seeing each other's answer.
// Dial text reported by the AI is not a second witness: it has "read" DATEJUST on an Air-King.
import { matchModel } from "./match.ts";
import { sameBrand } from "./models.ts";
import type { CanonicalModel, CloseMatch, KnownReference, Match, Traits } from "./types.ts";

export interface Settled {
  match: Match;
  /** From the stronger reader, whose colors and materials also pick the picture. */
  traits: Traits;
}

const optionsOf = (m: Match): CloseMatch[] =>
  m.kind === "choose"
    ? m.options
    : m.kind === "sure"
    ? [{ model_id: m.model.id, model: m.model.name, reference_id: m.reference_id ?? null, reference: null, difference: "" }]
    : [];

/** `second` is null when the other reader failed. One reader alone can suggest, never decide. */
export function settle(
  strong: Traits, second: Traits | null, models: readonly CanonicalModel[], refs: readonly KnownReference[],
): Settled {
  const a = matchModel(strong, models, refs);
  const b: Match = second ? matchModel(second, models, refs) : { kind: "unknown" };
  if (a.kind === "sure" && b.kind === "sure" && a.model.id === b.model.id) return { match: a, traits: strong };
  // A name that is not on our list is a real answer. The weaker reader would swap it for one that is.
  if (a.kind === "unlisted" && a.name) return { match: a, traits: strong };

  const seesOtherBrand = second && strong.brand && !sameBrand(strong.brand, second.brand);
  const all = [...optionsOf(a), ...(seesOtherBrand ? [] : optionsOf(b))];
  const options = all.filter((o, i) => all.findIndex((x) => x.model_id === o.model_id) === i).slice(0, 3);
  if (!options.length) return { match: a, traits: strong };
  return { match: { kind: "choose", options }, traits: strong.brand || !second ? strong : second };
}

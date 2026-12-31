// Price-relevant identity error: a wrong pick whose value is more than 10% off the true reference.
import { namesReference } from "../../supabase/functions/_shared/scan/references.ts";
import type { Match, Traits } from "../../supabase/functions/_shared/scan/types.ts";

export const PRICE_GAP = 0.10;

export type PriceTable = Record<string, number>;

export interface PriceCase {
  readonly file: string;
  readonly truthReference: string;
  readonly match: Match;
  readonly traits: Traits;
}

export interface PriceScore {
  readonly file: string;
  readonly scored: boolean;
  readonly off: boolean;
  readonly truthUsd: number | null;
  readonly pickedUsd: number | null;
  readonly picked: string;
}

const keyOf = (reference: string) => reference.toLowerCase().replace(/[^a-z0-9]/g, "");

export function priceOf(table: PriceTable, reference: string): number | null {
  if (!reference) return null;
  const direct = table[reference] ?? table[keyOf(reference)];
  if (typeof direct === "number" && direct > 0) return direct;
  for (const [ref, value] of Object.entries(table)) {
    if (value > 0 && (namesReference(ref, reference) || namesReference(reference, ref))) return value;
  }
  return null;
}

/** The version the scan would price from: the first guess, else the sure model name. */
export function pickedReference(match: Match, traits: Traits): string {
  const guess = traits.optional_candidate_refs.find(Boolean);
  if (guess) return guess;
  if (match.kind === "sure") return match.model.name;
  return "";
}

export function valuesDifferByMoreThan(a: number, b: number, gap = PRICE_GAP): boolean {
  const low = Math.min(a, b), high = Math.max(a, b);
  return low > 0 && high / low > 1 + gap;
}

export function scorePriceError(row: PriceCase, table: PriceTable): PriceScore {
  const picked = pickedReference(row.match, row.traits);
  const truthUsd = priceOf(table, row.truthReference);
  const pickedUsd = priceOf(table, picked);
  if (truthUsd === null || pickedUsd === null) {
    return { file: row.file, scored: false, off: false, truthUsd, pickedUsd, picked };
  }
  return {
    file: row.file,
    scored: true,
    off: valuesDifferByMoreThan(truthUsd, pickedUsd),
    truthUsd,
    pickedUsd,
    picked,
  };
}

export function priceErrorSummary(scores: readonly PriceScore[]): string {
  const scored = scores.filter((s) => s.scored);
  const off = scored.filter((s) => s.off);
  const pct = scored.length ? Math.round(100 * off.length / scored.length) : 0;
  return `price-relevant error ${off.length}/${scored.length} (${pct}%), skipped ${scores.length - scored.length} with no price`;
}

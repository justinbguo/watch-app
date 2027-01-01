// Evidence-first scan: extract observable traits, score candidates in pure code,
// then gate on value. The four API match kinds stay the same.
import { matchModel } from "./match.ts";
import { valuesDifferByMoreThan } from "./lookup.ts";
import type { CanonicalModel, KnownReference, Match, Traits } from "./types.ts";

export interface Evidence {
  readonly traits: Traits;
  readonly dialText: readonly string[];
  readonly casebackText: readonly string[];
  readonly modified: boolean;
  readonly aftermarket: boolean;
  readonly homage: boolean;
}

export interface ScoredCandidate {
  readonly model: CanonicalModel;
  readonly score: number;
}

export type PipelineState =
  | { readonly step: "extract"; readonly evidence: Evidence }
  | { readonly step: "score"; readonly evidence: Evidence; readonly candidates: readonly ScoredCandidate[]; readonly match: Match }
  | { readonly step: "value"; readonly evidence: Evidence; readonly match: Match; readonly needsCaseback: boolean };

const FLAG = {
  homage: /\b(homage|hommage|replica|fake|clone)\b/i,
  aftermarket: /\b(aftermarket|custom dial|diamond dial|iced)\b/i,
  modified: /\b(modified|modded|franken|aftermarket hands)\b/i,
};

const CASEBACK = /\b(ref\.?|reference|cal\.?|serial|[0-9]{4,}[a-z0-9-]*)\b/i;

/** One read's traits become structured evidence. Flags only when the text supports them. */
export function extractEvidence(traits: Traits, ocr: readonly string[] = []): Evidence {
  const lines = [...traits.visible_dial_text, ...ocr].map((s) => s.trim()).filter(Boolean);
  const blob = `${traits.brand} ${traits.model_family} ${traits.variant} ${lines.join(" ")}`;
  return {
    traits,
    dialText: traits.visible_dial_text,
    casebackText: lines.filter((line) => CASEBACK.test(line)),
    modified: FLAG.modified.test(blob),
    aftermarket: FLAG.aftermarket.test(blob),
    homage: FLAG.homage.test(blob),
  };
}

/** Pure scorer. Listing titles can reuse this later: it only needs traits, models, and refs. */
export function scoreCandidates(
  evidence: Evidence,
  models: readonly CanonicalModel[],
  refs: readonly KnownReference[],
): { match: Match; candidates: ScoredCandidate[] } {
  const match = matchModel(evidence.traits, models, refs);
  if (match.kind === "sure") return { match, candidates: [{ model: match.model, score: 1 }] };
  if (match.kind === "choose") {
    return {
      match,
      candidates: match.options.flatMap((o) => {
        const model = models.find((m) => m.id === o.model_id);
        return model ? [{ model, score: 0.5 }] : [];
      }),
    };
  }
  return { match, candidates: [] };
}

/** The number without its color letters or strap code, so 126610LN and 126610LV agree. */
const versionOf = (reference: string) =>
  reference.toLowerCase().replace(/[^a-z0-9]/g, "").replace(/(?<=\d)[a-z]+$/, "").slice(0, 6);

/** True when the AI's hidden guesses name different versions, not just different colors. */
export function guessesDisagree(guesses: readonly string[]): boolean {
  return new Set(guesses.map(versionOf).filter(Boolean)).size > 1;
}

/**
 * If the top candidates' values sit within 10%, keep sure.
 * If they differ, keep the existing choose/sure API and ask for a caseback photo
 * when a sure model's sibling versions are value-ambiguous.
 */
export function valueGate(
  match: Match, siblingValues: readonly number[], guesses: readonly string[] = [],
): { match: Match; needsCaseback: boolean } {
  if (match.kind !== "sure") return { match, needsCaseback: false };
  if (valuesDifferByMoreThan(siblingValues)) return { match, needsCaseback: true };
  // Known prices that agree settle it. Without them, guesses that disagree are the only sign.
  const isPriced = siblingValues.filter((v) => v > 0).length > 1;
  return { match, needsCaseback: !isPriced && guessesDisagree(guesses) };
}

export type PipelineResult = Extract<PipelineState, { step: "value" }>;

export function runPipeline(
  traits: Traits,
  models: readonly CanonicalModel[],
  refs: readonly KnownReference[],
  siblingValues: readonly number[],
  ocr: readonly string[] = [],
): PipelineResult {
  const evidence = extractEvidence(traits, ocr);
  const scored = scoreCandidates(evidence, models, refs);
  const gated = valueGate(scored.match, siblingValues, traits.optional_candidate_refs);
  return { step: "value", evidence, match: gated.match, needsCaseback: gated.needsCaseback };
}
